import Foundation
import Observation

/// Zustand der Ansicht „Verlauf“ (Diagramme).
///
/// Der Server rechnet (`?action=verlauf&zeitraum=…&user_id=…`), die App
/// zeichnet nur: gezeichnet wird über die Bausteine in `Theme/MhVerlauf.swift`
/// und `Theme/MhDiagramm.swift`, hier steht allein, woher die Antwort kommt.
///
///  - Server-Modi: Abruf mit demselben Schutz wie alle anderen Aufrufe. Die
///    Rohantwort wird je Zugang, Zeitraum und Nutzer zwischengespeichert;
///    fehlt die Verbindung, erscheint sie mit „Stand: …“. Eine Absage des
///    Servers (400, 401, 404 …) wird gemeldet und nie überdeckt.
///  - Lokaler Modus: Es gibt keinen Server, der rechnet. Die App zeigt die
///    mitgelieferte Beispielantwort (`trinken-<zeitraum>.json`), deutlich als
///    Beispiel gekennzeichnet — bewusst keine zweite Rechenlogik in der App.
@Observable
@MainActor
final class VerlaufModell {
    /// Liefert die Rohantwort für Zeitraum und Nutzer.
    typealias Abruf = @Sendable (_ zeitraum: String, _ userId: Int) async throws -> Data

    /// Zeiträume in der Reihenfolge des Schalters.
    nonisolated static let zeitraeume = ["7t", "30t", "6m", "1j"]
    nonisolated static let standardZeitraum = "30t"

    nonisolated static let ohneNutzer =
        "Noch kein Nutzer ausgewählt. Lege unter Nutzer jemanden an oder prüfe die Verbindung in den Einstellungen."

    let settings: AppSettings

    private(set) var zeitraum = VerlaufModell.standardZeitraum

    private(set) var zustand: VerlaufZustand = .laedt

    @ObservationIgnored private let speicher: VerlaufSpeicher
    /// Nur für Tests: ersetzt den Abruf beim Server.
    @ObservationIgnored private let abrufErsatz: Abruf?

    /// Der eigene Server-Zugang der Ansicht, passend zum Stand der
    /// Einstellungen (`AppSettings.revision`).
    @ObservationIgnored private var dienst: APIService?
    @ObservationIgnored private var dienstRevision: Int?

    /// Zählt die Abrufe, damit eine überholte Antwort nichts überschreibt.
    @ObservationIgnored private var lauf = 0
    /// Schlüssel der Antwort, die gerade zu sehen ist.
    @ObservationIgnored private var gezeigt: String?

    init(settings: AppSettings, speicher: VerlaufSpeicher = VerlaufSpeicher(), abruf: Abruf? = nil) {
        self.settings = settings
        self.speicher = speicher
        self.abrufErsatz = abruf
    }

    /// Schlüssel im Zwischenspeicher: Zugang (Modus + Basis-URL, dieselbe
    /// Kennung wie die Offline-Warteschlange), Zeitraum und Nutzer — so
    /// erscheint nie der Stand eines anderen Servers oder einer anderen Person.
    nonisolated static func schluessel(zugang: String, zeitraum: String, userId: Int) -> String {
        "trinken/\(zugang)/\(zeitraum)/\(userId)"
    }

    /// Wechselt den Zeitraum und lädt ihn.
    func waehle(zeitraum neu: String) {
        guard neu != zeitraum else { return }
        zeitraum = neu
        laden()
    }

    /// Verwirft die gezeigte Antwort. Die Ansicht ruft das beim Schließen auf:
    /// Ein Eintrag, der danach entsteht, ändert die Zahlen, also wird beim
    /// nächsten Öffnen frisch geladen statt ein alter Stand gezeigt.
    func verwerfen() {
        lauf += 1
        gezeigt = nil
        zustand = .laedt
    }

    /// Lädt Zeitraum und Nutzer (neu), ohne zu warten.
    func laden() {
        Task { await lade() }
    }

    /// Lädt den gewählten Zeitraum für den gewählten Nutzer (neu).
    func lade() async {
        lauf += 1
        let nummer = lauf
        let zeitraum = self.zeitraum

        #if DEBUG
        if let fest = Bildschirmfotodaten.verlaufZustand(zeitraum: zeitraum) {
            zeige(fest, schluessel: nil)
            return
        }
        #endif

        guard settings.mode.isServer else {
            zeige(VerlaufModell.beispiel(zeitraum: zeitraum), schluessel: nil)
            return
        }
        guard let userId = settings.selectedUserId else {
            zeige(.fehler(VerlaufModell.ohneNutzer), schluessel: nil)
            return
        }

        let schluessel = VerlaufModell.schluessel(zugang: settings.queueKey, zeitraum: zeitraum, userId: userId)
        // Beim Auffrischen derselben Auswahl bleibt der Inhalt stehen, bis die
        // neue Antwort da ist; sonst die Ladeanzeige.
        if gezeigt != schluessel { zustand = .laedt }

        let abruf = abrufErsatz ?? serverAbruf()
        let neu = await VerlaufLader.lade(
            schluessel: schluessel,
            speicher: speicher,
            istNetzfehler: { ($0 as? TrinkError)?.kind == .network },
            abruf: { try await abruf(zeitraum, userId) }
        )
        if nummer == lauf { zeige(neu, schluessel: schluessel) }
    }

    private func zeige(_ neu: VerlaufZustand, schluessel: String?) {
        zustand = neu
        if case .daten = neu { gezeigt = schluessel } else { gezeigt = nil }
    }

    /// Abruf über einen eigenen `APIService` — derselbe Aufbau wie für alle
    /// anderen Aufrufe, ohne den Offline-Wrapper (der packt die Antwort aus).
    /// Er wird neu gebaut, sobald sich an den Einstellungen etwas geändert hat.
    private func serverAbruf() -> Abruf {
        if dienst == nil || dienstRevision != settings.revision {
            if let alt = dienst {
                Task { await alt.dispose() }
            }
            dienst = createConfiguredEntryService(settings, offlineFaehig: false) as? APIService
            dienstRevision = settings.revision
        }
        guard let dienst else {
            return { _, _ in throw TrinkError(.configuration, "Der Verlauf braucht eine Server-Verbindung.") }
        }
        return { zeitraum, userId in try await dienst.verlaufRoh(zeitraum: zeitraum, userId: userId) }
    }

    /// Die fest mitgelieferte Beispielantwort für den lokalen Modus.
    nonisolated static func beispiel(zeitraum: String) -> VerlaufZustand {
        guard let url = Bundle.main.url(forResource: "trinken-\(zeitraum)", withExtension: "json"),
              let daten = try? Data(contentsOf: url),
              let antwort = try? VerlaufLeser.lesen(daten)
        else {
            return .fehler("Für diesen Zeitraum liegen keine Beispieldaten vor.")
        }
        return .daten(antwort, stand: nil, beispiel: true)
    }
}
