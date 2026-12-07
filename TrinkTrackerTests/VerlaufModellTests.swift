import Foundation
import Testing
@testable import TrinkTracker

/// Server-Attrappe für den Abruf des Verlaufs: merkt sich die Aufrufe und
/// antwortet mit einer erfundenen Antwort oder einem Fehler.
private final class VerlaufAttrappe: @unchecked Sendable {
    private let lock = NSLock()
    private var aufrufListe: [String] = []
    private var naechsterFehler: TrinkError?
    private let antwort: Data

    init(antwort: Data) {
        self.antwort = antwort
    }

    var aufrufe: [String] {
        lock.lock()
        defer { lock.unlock() }
        return aufrufListe
    }

    func scheitere(mit fehler: TrinkError?) {
        lock.lock()
        defer { lock.unlock() }
        naechsterFehler = fehler
    }

    func abruf(zeitraum: String, userId: Int) throws -> Data {
        lock.lock()
        defer { lock.unlock() }
        aufrufListe.append("\(zeitraum)/\(userId)")
        if let naechsterFehler { throw naechsterFehler }
        return antwort
    }
}

/// Ansicht „Verlauf“: woher die Antwort kommt (Server, Zwischenspeicher,
/// Beispiel) und dass nie der Stand eines anderen Zugangs, Zeitraums oder
/// Nutzers erscheint. Alle Antworten sind erfunden.
@MainActor
struct VerlaufModellTests {
    private static let basis = "https://a.example/api.php"

    private func einstellungen(server: Bool, userId: Int? = 1) -> AppSettings {
        let settings = AppSettings(
            defaults: freshDefaults(),
            keychain: KeychainStore(service: "trinktracker.tests.\(UUID().uuidString)"),
            migrateLegacy: false
        )
        if server {
            settings.setMode(.apiKey)
            settings.setBaseUrl(.apiKey, Self.basis)
        }
        settings.setSelectedUserId(userId)
        return settings
    }

    private func speicher() -> VerlaufSpeicher {
        VerlaufSpeicher(ordner: FileManager.default.temporaryDirectory
            .appendingPathComponent("trinktracker-verlauf-\(UUID().uuidString)", isDirectory: true))
    }

    /// Die mitgelieferte Beispielantwort als Rohdaten (liegt im App-Bundle).
    private func beispielDaten(_ zeitraum: String = "30t") throws -> Data {
        let url = try #require(Bundle.main.url(forResource: "trinken-\(zeitraum)", withExtension: "json"))
        return try Data(contentsOf: url)
    }

    private func neuesModell(_ settings: AppSettings, _ attrappe: VerlaufAttrappe, _ speicher: VerlaufSpeicher) -> VerlaufModell {
        VerlaufModell(settings: settings, speicher: speicher) { zeitraum, userId in
            try attrappe.abruf(zeitraum: zeitraum, userId: userId)
        }
    }

    // MARK: Schlüssel

    @Test func schluesselTrenntZugangZeitraumUndNutzer() {
        let zugang = "trink:apiKey|\(Self.basis)"
        let schluessel = VerlaufModell.schluessel(zugang: zugang, zeitraum: "30t", userId: 2)
        #expect(schluessel == "trinken/trink:apiKey|https://a.example/api.php/30t/2")

        let andere = [
            VerlaufModell.schluessel(zugang: zugang, zeitraum: "30t", userId: 3),
            VerlaufModell.schluessel(zugang: zugang, zeitraum: "7t", userId: 2),
            VerlaufModell.schluessel(zugang: "trink:cloudflare|\(Self.basis)", zeitraum: "30t", userId: 2),
            VerlaufModell.schluessel(zugang: "trink:apiKey|https://b.example/api.php", zeitraum: "30t", userId: 2),
        ]
        let dateien = Set(([schluessel] + andere).map(VerlaufSpeicher.dateiname))
        #expect(dateien.count == 5)
    }

    // MARK: Beispiel (lokaler Modus)

    @Test func beispielantwortenLiegenImAppBundle() {
        #expect(VerlaufModell.zeitraeume == ["7t", "30t", "6m", "1j"])
        #expect(VerlaufModell.standardZeitraum == "30t")
        for zeitraum in VerlaufModell.zeitraeume {
            guard case .daten(let antwort, let stand, let beispiel) = VerlaufModell.beispiel(zeitraum: zeitraum) else {
                Issue.record("Beispiel für \(zeitraum) fehlt oder ist unlesbar")
                continue
            }
            #expect(beispiel, "als Beispiel gekennzeichnet")
            #expect(stand == nil)
            #expect(antwort.unterstuetzt)
            #expect(antwort.app == "trinken")
            #expect(antwort.zeitraum == zeitraum)
            #expect(antwort.zusammenfassung.count == 3)
            #expect(antwort.sichtbareDiagramme.map(\.art) == ["balken", "kurve", "kreis"])
            #expect(!antwort.sichtbareDiagramme.contains { VerlaufMass.istLeer($0) })
            for diagramm in antwort.sichtbareDiagramme where diagramm.art != "kreis" {
                #expect(diagramm.reihen.allSatisfy { $0.werte.count == antwort.achse.count })
            }
            // Trinkmenge der Person mit Tagesziel-Linie und erreichten Tagen.
            let menge = antwort.sichtbareDiagramme[0]
            #expect(menge.linie?.name == "Tagesziel")
            #expect(menge.reihen.first?.hervorheben?.count == antwort.achse.count)
        }
    }

    @Test func unbekannterZeitraumOhneBeispiel() {
        guard case .fehler = VerlaufModell.beispiel(zeitraum: "alles") else {
            Issue.record("für einen Zeitraum ohne Beispiel steht ein Satz, kein Diagramm")
            return
        }
    }

    @Test func lokalerModusZeigtBeispielOhneAbruf() async throws {
        let attrappe = VerlaufAttrappe(antwort: try beispielDaten())
        let modell = neuesModell(einstellungen(server: false), attrappe, speicher())
        await modell.lade()
        guard case .daten(let antwort, let stand, let beispiel) = modell.zustand else {
            Issue.record("im lokalen Modus erscheint die Beispielantwort")
            return
        }
        #expect(beispiel)
        #expect(stand == nil)
        #expect(antwort.zeitraum == "30t")
        #expect(attrappe.aufrufe.isEmpty)
    }

    // MARK: Server-Modi

    @Test func serverModusFragtZeitraumUndNutzerAb() async throws {
        let attrappe = VerlaufAttrappe(antwort: try beispielDaten())
        let settings = einstellungen(server: true, userId: 2)
        let modell = neuesModell(settings, attrappe, speicher())

        await modell.lade()
        guard case .daten(_, let stand, let beispiel) = modell.zustand else {
            Issue.record("die Antwort des Servers wird gezeigt")
            return
        }
        #expect(!beispiel)
        #expect(stand == nil)

        modell.waehle(zeitraum: "7t")
        #expect(modell.zeitraum == "7t")
        settings.setSelectedUserId(3)
        await modell.lade()
        #expect(attrappe.aufrufe.first == "30t/2")
        #expect(attrappe.aufrufe.last == "7t/3")
    }

    @Test func ohneVerbindungErscheintNurDerEigeneStand() async throws {
        let attrappe = VerlaufAttrappe(antwort: try beispielDaten())
        let settings = einstellungen(server: true, userId: 2)
        let ablage = speicher()
        let modell = neuesModell(settings, attrappe, ablage)
        await modell.lade()

        // Netz weg: derselbe Nutzer und Zeitraum zeigt den gespeicherten Stand.
        attrappe.scheitere(mit: TrinkError(.network, "Keine Verbindung", neverSent: true))
        await modell.lade()
        guard case .daten(_, let stand, let beispiel) = modell.zustand else {
            Issue.record("ohne Verbindung erscheint die zuletzt geladene Antwort")
            return
        }
        #expect(stand != nil)
        #expect(!beispiel)

        // Ein anderer Nutzer hat keinen Stand – es erscheint nicht der fremde.
        settings.setSelectedUserId(3)
        await modell.lade()
        #expect(modell.zustand == .fehler(VerlaufLader.ohneVerbindung))

        // Ein anderer Zugang (andere Basis-URL) ebenso wenig.
        settings.setSelectedUserId(2)
        settings.setBaseUrl(.apiKey, "https://b.example/api.php")
        await modell.lade()
        #expect(modell.zustand == .fehler(VerlaufLader.ohneVerbindung))

        // Zurück beim ersten Zugang ist der Stand wieder da.
        settings.setBaseUrl(.apiKey, Self.basis)
        await modell.lade()
        guard case .daten = modell.zustand else {
            Issue.record("der Stand des ersten Zugangs bleibt erhalten")
            return
        }
    }

    @Test func absageDesServersWirdNieUeberdeckt() async throws {
        let attrappe = VerlaufAttrappe(antwort: try beispielDaten())
        let modell = neuesModell(einstellungen(server: true, userId: 2), attrappe, speicher())
        await modell.lade()

        let absagen = [
            TrinkError(.validation, "Unbekannter Zeitraum", statusCode: 400),
            TrinkError(.auth, "Nicht autorisiert (401) — API-Key prüfen.", statusCode: 401),
            TrinkError(.validation, "Unbekannte Person", statusCode: 404),
            TrinkError(.server, "Serverfehler (500).", statusCode: 500),
        ]
        for absage in absagen {
            attrappe.scheitere(mit: absage)
            await modell.lade()
            #expect(modell.zustand == .fehler(absage.message))
        }
    }

    @Test func serverModusOhneNutzerFragtNichtAb() async throws {
        let attrappe = VerlaufAttrappe(antwort: try beispielDaten())
        let modell = neuesModell(einstellungen(server: true, userId: nil), attrappe, speicher())
        await modell.lade()
        #expect(modell.zustand == .fehler(VerlaufModell.ohneNutzer))
        #expect(attrappe.aufrufe.isEmpty)
    }

    @Test func verwerfenZeigtBeimNaechstenOeffnenFrisch() async throws {
        let attrappe = VerlaufAttrappe(antwort: try beispielDaten())
        let modell = neuesModell(einstellungen(server: true), attrappe, speicher())
        await modell.lade()
        modell.verwerfen()
        #expect(modell.zustand == .laedt)
        await modell.lade()
        #expect(attrappe.aufrufe == ["30t/1", "30t/1"])
    }
}
