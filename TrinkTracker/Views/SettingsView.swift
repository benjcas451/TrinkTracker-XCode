import SwiftUI
import UniformTypeIdentifiers

/// Unterseite „Einstellungen“ (Spec 5): Verbindung, Backup im lokalen Modus,
/// Erklärung, Info. Jede Familie trägt Host und Key selbst ein — nichts ist
/// vorausgefüllt. Erreichbar über das Symbol im Kopf, auch ohne Verbindung.
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Unterseitenrahmen("Einstellungen") {
            ConnectionSection()
            if settings.mode == .demo {
                BackupSection().padding(.top, Mh.abstand8)
            }
            ErklaerungSection().padding(.top, Mh.abstand8)
            InfoSection().padding(.top, Mh.abstand8)
        }
    }
}

// MARK: - Verbindung

private struct ConnectionSection: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let mode = settings.mode
        VStack(alignment: .leading, spacing: 0) {
            Abschnittskopf("Verbindung")
            ForEach(Array(ConnectionKind.allCases.enumerated()), id: \.element.id) { index, kind in
                if index > 0 { MhTrennlinie() }
                AuswahlZeile(kind.label, gewaehlt: mode.kind == kind) {
                    if kind != mode.kind {
                        settings.setMode(kind == .local ? .demo : ConnectionMode.defaultAuthMode)
                    }
                }
            }

            if mode.isServer {
                Abschnittskopf("Authentifizierung").padding(.top, Mh.abstand6)
                ForEach(Array(ConnectionMode.authModes.enumerated()), id: \.element.id) { index, option in
                    if index > 0 { MhTrennlinie() }
                    AuswahlZeile(option.authLabel, gewaehlt: mode == option) { settings.setMode(option) }
                }

                ServerFields(mode: mode).padding(.top, Mh.abstand6)

                MhTrennlinie().padding(.top, Mh.abstand6)
                Toggle(isOn: Binding(
                    get: { settings.serverUserManagement },
                    set: { settings.setServerUserManagement($0) }
                )) {
                    VStack(alignment: .leading, spacing: Mh.abstand1) {
                        Text("Erweiterte Server-Actions")
                            .font(.custom(MhSchrift.medium, size: 16, relativeTo: .body))
                            .foregroundStyle(Mh.textStrong)
                        Text("Nutzer- und Favoritenverwaltung über die API. Nur einschalten, wenn der Mandant nutzer_anlegen, nutzer_umbenennen, nutzer_loeschen und favorit_loeschen installiert hat.")
                            .mhText(.small)
                            .foregroundStyle(Mh.textSecondary)
                    }
                }
                .tint(Mh.primary)
                .padding(.vertical, Mh.abstand3)
            }
        }
    }
}

/// Felder eines Server-Modus: Basis-URL, Keys, Zertifikat, Verbindungstest.
private struct ServerFields: View {
    @Environment(AppSettings.self) private var settings
    let mode: ConnectionMode

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BaseUrlField(mode: mode)

            SecretField(
                label: mode == .apiKey ? "API-Key" : "API-Key (optional)",
                helper: mode == .apiKey
                    ? "Wird als X-API-Key gesendet."
                    : "Leer lassen, wenn der Mandant keinen Key erwartet. Dann wird kein X-API-Key-Header gesendet.",
                value: settings.apiKey(for: mode),
                onSave: { settings.setApiKey(mode, $0) }
            )
            .padding(.top, Mh.abstand5)

            if mode == .cloudflare {
                SecretField(
                    label: "CF-Access-Client-Id",
                    helper: "Service Token der Access-Anwendung dieses Hosts (endet üblich auf .access).",
                    value: settings.cfAccessClientId,
                    onSave: { settings.setCfAccessClientId($0) }
                )
                .padding(.top, Mh.abstand5)
                SecretField(
                    label: "CF-Access-Client-Secret",
                    value: settings.cfAccessClientSecret,
                    onSave: { settings.setCfAccessClientSecret($0) }
                )
                .padding(.top, Mh.abstand5)
            }

            if mode == .api {
                CertSection().padding(.top, Mh.abstand5)
            }

            ConnectionTest().padding(.top, Mh.abstand6)
        }
    }
}

/// Kleiner Speichern-Knopf neben einem Feld (Haarlinie, Haken-Symbol).
private struct SpeichernKnopf: View {
    let aktion: () -> Void

    var body: some View {
        Button(action: aktion) {
            MhSymbol("MhCheck")
                .frame(width: Mh.touch, height: Mh.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Mh.textStrong)
        .overlay(
            RoundedRectangle(cornerRadius: Mh.radiusMd, style: .continuous)
                .stroke(Mh.borderStrong, lineWidth: 1)
        )
        .accessibilityLabel("Speichern")
    }
}

/// Basis-URL als Pflegefeld: initial leer, nur ein Formathinweis als
/// Platzhalter, Speichern ohne Neustart (Spec 3.2).
private struct BaseUrlField: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ToastCenter.self) private var toasts
    let mode: ConnectionMode

    @State private var text = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Mh.abstand2) {
            HStack(alignment: .bottom, spacing: Mh.abstand2) {
                // Ohne Modus im Text: Die gewählte Authentifizierung steht
                // direkt darüber.
                TrinkTextField(label: "Basis-URL", text: $text, placeholder: baseUrlPlaceholder, keyboard: .URL, error: error, onSubmit: save)
                SpeichernKnopf(aktion: save)
                    .padding(.bottom, error == nil ? 0 : 22)
            }
            Hinweistext("Eigenes Feld je Modus, ein Wechsel überschreibt nichts. Die Änderung wirkt sofort, die Warteschlange wechselt mit.")
        }
        .onAppear { text = settings.baseUrl(for: mode) }
        .onChange(of: mode) { _, newMode in
            text = settings.baseUrl(for: newMode)
            error = nil
        }
    }

    private func save() {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let problem = value.isEmpty ? nil : validateBaseUrl(value)
        error = problem
        if problem != nil { return }
        settings.setBaseUrl(mode, value)
        toasts.show(value.isEmpty ? "Basis-URL geleert" : "Basis-URL gespeichert")
    }
}

private struct SecretField: View {
    @Environment(ToastCenter.self) private var toasts
    let label: String
    var helper: String?
    let value: String
    let onSave: (String) -> Void

    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Mh.abstand2) {
            HStack(alignment: .bottom, spacing: Mh.abstand2) {
                TrinkTextField(label: label, text: $text, secure: true, onSubmit: save)
                SpeichernKnopf(aktion: save)
            }
            if let helper {
                Hinweistext(helper)
            }
        }
        .onAppear { text = value }
        // Je Modus ein eigener Slot: beim Wechsel den Feldinhalt nachziehen,
        // damit ein Key nie im Feld eines anderen Modus landet.
        .onChange(of: label) { _, _ in text = value }
        .onChange(of: value) { _, newValue in text = newValue }
    }

    private func save() {
        onSave(text)
        toasts.show("\(label) gespeichert")
    }
}

/// Client-Zertifikat für mTLS: p12 oder PEM-Paar in den App-Ordner übernehmen.
private struct CertSection: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ToastCenter.self) private var toasts

    @State private var status = "Zertifikatsstatus wird geprüft …"
    @State private var importing: ClientCertificateStore.FileKind?
    @State private var pendingP12: Data?
    @State private var passwordPrompt: TextPrompt?

    var body: some View {
        VStack(alignment: .leading, spacing: Mh.abstand2) {
            FeldLabel("Client-Zertifikat (mTLS)")
            Hinweistext(status)
            FlowLayout {
                Button("client.p12 wählen") { importing = .p12 }.buttonStyle(MhZweitButtonStil(klein: true))
                Button("client.crt wählen") { importing = .cert }.buttonStyle(MhZweitButtonStil(klein: true))
                Button("client.key wählen") { importing = .key }.buttonStyle(MhZweitButtonStil(klein: true))
            }
            Hinweistext("Empfohlen ist eine PKCS#12-Datei (client.p12). Alternativ PEM-Dateien; der Schlüssel muss dann ohne Passwort vorliegen. Die Dateien werden in den App-Ordner kopiert und liegen nicht im Backup der Einstellungen.")
        }
        .onAppear(perform: check)
        .fileImporter(
            isPresented: Binding(get: { importing != nil }, set: { if !$0 { importing = nil } }),
            allowedContentTypes: [.data, .item],
            allowsMultipleSelection: false
        ) { result in
            guard let kind = importing else { return }
            importing = nil
            handle(result, kind: kind)
        }
        .textPrompt($passwordPrompt)
    }

    private func check() {
        let s = ClientCertificateStore(folderPath: settings.certFolder).status()
        if s.p12 {
            status = "client.p12 gefunden in \(s.path)"
        } else if s.cert && s.key {
            status = "client.crt und client.key gefunden in \(s.path)"
        } else {
            var missing: [String] = []
            if !s.cert { missing.append("client.crt") }
            if !s.key { missing.append("client.key") }
            status = "Fehlt: \(missing.joined(separator: " und ")), oder client.p12 (gesucht in \(s.path))"
        }
    }

    private func handle(_ result: Result<[URL], Error>, kind: ClientCertificateStore.FileKind) {
        switch result {
        case .failure(let error):
            toasts.show("Auswahl fehlgeschlagen: \(error.localizedDescription)", isError: true)
        case .success(let urls):
            guard let url = urls.first, let data = readSecurityScoped(url) else {
                toasts.show("Datei konnte nicht gelesen werden.", isError: true)
                return
            }
            if kind == .p12 {
                pendingP12 = data
                passwordPrompt = TextPrompt(title: "Passwort der p12-Datei", label: "Passwort", confirmLabel: "Importieren", secure: true) { password in
                    finishImport(data, kind: .p12, password: password)
                }
            } else {
                finishImport(data, kind: kind, password: nil)
            }
        }
    }

    private func finishImport(_ data: Data, kind: ClientCertificateStore.FileKind, password: String?) {
        do {
            let folder = try ClientCertificateStore.importBytes(data, kind: kind, p12Password: password)
            settings.setCertFolder(folder)
            toasts.show("Zertifikatsdatei übernommen")
        } catch {
            toasts.show(errorText(error), isError: true)
        }
        check()
    }
}

func readSecurityScoped(_ url: URL) -> Data? {
    let accessed = url.startAccessingSecurityScopedResource()
    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
    return try? Data(contentsOf: url)
}

/// „Verbindung testen“ ruft `?action=users` und meldet die Anzahl Nutzer —
/// oder den Fehler samt CF-/Auth-Diagnose (Spec 3.2/3.3). Die eine
/// Hauptaktion dieser Seite in den Server-Modi.
private struct ConnectionTest: View {
    @Environment(AppSettings.self) private var settings

    @State private var busy = false
    @State private var result: String?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: Mh.abstand3) {
            Button(busy ? "Teste …" : "Verbindung testen") { Task { await test() } }
                .buttonStyle(MhHauptButtonStil(breit: true))
                .disabled(busy)
            if let result {
                MhHinweis(result, art: failed ? .fehler : .erfolg)
                    .textSelection(.enabled)
            }
        }
    }

    private func test() async {
        busy = true
        result = nil
        // Bewusst ohne Offline-Wrapper: der Test soll den echten Fehler zeigen.
        let service = createConfiguredEntryService(settings, offlineFaehig: false)
        do {
            let count = try await service.testConnection()
            result = "Verbindung in Ordnung, \(count) Nutzer gefunden."
            failed = false
        } catch {
            result = errorText(error)
            failed = true
        }
        await service.dispose()
        busy = false
    }
}

// MARK: - Backup/Export

/// JSON-Datei für „In Dateien sichern".
struct JSONBackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]

    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Backup und Export im lokalen Modus. „Exportieren“ ist hier die eine
/// Hauptaktion (der Verbindungstest gibt es nur in den Server-Modi).
private struct BackupSection: View {
    @Environment(AppStore.self) private var store
    @Environment(ToastCenter.self) private var toasts

    @State private var busy = false
    @State private var exportDocument: JSONBackupDocument?
    @State private var showImporter = false
    @State private var pendingImport: [String: Any]?
    @State private var confirmPrompt: ConfirmPrompt?

    private var exportName: String {
        "trinktracker-backup-\(String(iso8601String(Date()).prefix(10))).json"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Abschnittskopf("Backup und Export")
            Hinweistext("Alle lokalen Daten als JSON sichern oder zurückspielen, auch für den Wechsel zwischen Geräten. Das Format ist zur Flutter-Version kompatibel.")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Mh.abstand3) { knoepfe }
                VStack(spacing: Mh.abstand3) { knoepfe }
            }
            .padding(.top, Mh.abstand4)
        }
        .fileExporter(
            isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
            document: exportDocument,
            contentType: .json,
            defaultFilename: exportName
        ) { result in
            switch result {
            case .success: toasts.show("Backup gespeichert")
            case .failure(let error): toasts.show("Export fehlgeschlagen: \(error.localizedDescription)", isError: true)
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json, .data], allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .confirmPrompt($confirmPrompt)
    }

    @ViewBuilder
    private var knoepfe: some View {
        Button("Exportieren") { Task { await export() } }
            .buttonStyle(MhHauptButtonStil(breit: true))
            .disabled(busy)
        Button("Importieren") { showImporter = true }
            .buttonStyle(MhZweitButtonStil(breit: true))
            .disabled(busy)
    }

    private func export() async {
        guard let local = store.localService else { return }
        busy = true
        defer { busy = false }
        do {
            let data = try await local.exportAll()
            let json = try JSONSerialization.data(withJSONObject: data, options: [.prettyPrinted, .sortedKeys])
            exportDocument = JSONBackupDocument(data: json)
        } catch {
            toasts.show("Export fehlgeschlagen: \(errorText(error))", isError: true)
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            toasts.show("Auswahl fehlgeschlagen: \(error.localizedDescription)", isError: true)
        case .success(let urls):
            guard let url = urls.first, let data = readSecurityScoped(url),
                  let decoded = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                toasts.show("Import fehlgeschlagen: Kein JSON-Objekt.", isError: true)
                return
            }
            pendingImport = decoded
            confirmPrompt = ConfirmPrompt(
                title: "Backup einspielen?",
                message: "Der lokale Bestand wird vollständig durch das Backup ersetzt.",
                confirmLabel: "Einspielen",
                destructive: false
            ) {
                Task { await runImport() }
            }
        }
    }

    private func runImport() async {
        guard let local = store.localService, let data = pendingImport else { return }
        pendingImport = nil
        busy = true
        defer { busy = false }
        do {
            try await local.importAll(data)
            await store.refresh()
            toasts.show("Backup eingespielt")
        } catch {
            toasts.show("Import fehlgeschlagen: \(errorText(error))", isError: true)
        }
    }
}

// MARK: - Erklärung

/// Zwei Erklärtexte für alle, die einen eigenen Server einrichten wollen
/// (wie in den anderen Familien-Apps): „Aufbau API“ und „Aufbau Datenbank“.
private struct ErklaerungSection: View {
    @State private var info: InfoInhalt?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Abschnittskopf("Erklärung")
            Button {
                info = InfoInhalt(titel: "Aufbau API", text: SettingsView.apiInfoText)
            } label: {
                MhListenZeile("Aufbau API", pfeil: true)
            }
            .buttonStyle(.plain)
            MhTrennlinie()
            Button {
                info = InfoInhalt(titel: "Aufbau Datenbank", text: SettingsView.dbInfoText)
            } label: {
                MhListenZeile("Aufbau Datenbank", pfeil: true)
            }
            .buttonStyle(.plain)
        }
        .sheet(item: $info) { inhalt in
            InfoSheet(inhalt: inhalt)
        }
    }
}

private struct InfoInhalt: Identifiable {
    let titel: String
    let text: String
    var id: String { titel }
}

/// Scrollbarer Textdialog; der Text lässt sich markieren und kopieren.
private struct InfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    let inhalt: InfoInhalt

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MhKopf(inhalt.titel, hauptaktion: {
                    Button("Schließen") { dismiss() }
                        .buttonStyle(.mhText)
                })
                Text(inhalt.text)
                    .mhText(.body)
                    .foregroundStyle(Mh.text)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, Mh.rand)
            .padding(.top, Mh.abstand5)
            .padding(.bottom, Mh.abstand12)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Mh.bg.ignoresSafeArea())
    }
}

// MARK: - Info

private struct InfoSection: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Abschnittskopf("Info")
            InfoRow(label: "Modus", value: settings.mode.label)
            MhTrennlinie()
            InfoRow(
                label: "Warteschlange",
                value: settings.mode.isServer ? "\(store.pendingCount) ausstehend (\(settings.queueKey))" : "entfällt im lokalen Modus"
            )
            MhTrennlinie()
            InfoRow(label: "Zeitzone", value: "Europe/Berlin (Tagesgrenzen wie Server)")
            MhTrennlinie()
            InfoRow(label: "Version", value: Bundle.main.versionLabel)
            Hinweistext("Trink-Tracker speichert Host, Key und Zertifikate nur auf diesem Gerät. Keys liegen im Schlüsselbund des Systems.")
                .padding(.top, Mh.abstand4)
        }
    }
}

private struct InfoRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let label: String
    let value: String

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Mh.abstand3))
        layout {
            Text(label)
                .mhText(.small)
                .foregroundStyle(Mh.textSecondary)
                .frame(minWidth: typeSize.isAccessibilitySize ? nil : 110, alignment: .leading)
            Text(value)
                .mhText(.small)
                .foregroundStyle(Mh.text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, Mh.abstand3)
    }
}

extension Bundle {
    var versionLabel: String {
        let short = infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "–"
        return "\(short) (\(build))"
    }
}

// MARK: - Erklärtexte

extension SettingsView {
    static let apiInfoText = """
        Kurz gesagt

        In der Verbindung "Lokal (SQLite)" bleibt alles auf diesem Gerät. Dann ist diese Seite nicht nötig.

        In der Verbindung "API" speichert die App Nutzer, Einträge und Favoriten auf einem eigenen Server, damit mehrere Geräte dieselben Daten sehen. Dafür braucht der Server eine kleine Schnittstelle (API), die die Aufrufe unten beantwortet. Diese Schnittstelle gehört nicht zur App, man richtet sie selbst ein.

        Eigenen Server einrichten

        1. Man braucht Webspace oder einen Server mit HTTPS, PHP und einer MariaDB- oder MySQL-Datenbank (so läuft auch der Server der Entwickler). Ein übliches Hosting-Paket genügt. Die App nimmt nur Adressen an, die mit https:// beginnen.
        2. In der Datenbank die drei Tabellen anlegen. Die Befehle dafür stehen unter "Aufbau Datenbank".
        3. Eine Datei api.php ablegen, zum Beispiel unter https://example.org/trink-tracker/api.php, die die Aufrufe unten beantwortet. Diese Seite enthält alles, was ein Entwickler oder eine KI braucht, um die Datei zu schreiben.
        4. Einen langen, zufälligen API-Key festlegen. Der Server antwortet nur, wenn die Anfrage ihn im Header "X-API-Key" mitbringt, sonst mit dem Status 401.
        5. Mindestens einen Nutzer anlegen. Am einfachsten beantwortet die api.php auch die vier Zusatz-Aufrufe unten, dann geht das in der App. Sonst trägt man die Nutzer direkt in die Datenbank ein, der Befehl steht unter "Aufbau Datenbank".
        6. In der App unter Einstellungen die Verbindung "API" und die Authentifizierung "API-Key" wählen. Als Basis-URL die vollständige Adresse der Datei eintragen (https://example.org/trink-tracker/api.php) und den Key hinterlegen, beides mit dem Haken speichern. "?action=..." hängt die App selbst an.
        7. Beantwortet die api.php die Zusatz-Aufrufe, den Schalter "Erweiterte Server-Actions" einschalten.
        8. "Verbindung testen" antippen. Passt alles, steht dort "Verbindung in Ordnung" und die Zahl der gefundenen Nutzer.

        Grundregeln

        • Alle Antworten sind JSON in UTF-8. Die App erwartet bei jedem Aufruf ein JSON-Objekt, auch beim Schreiben, zum Beispiel {"ok": true}.
        • Fehler kommen als {"error": "Text"} mit passendem HTTP-Status: 400 bei falscher Eingabe, 401 bei fehlendem oder falschem Key, 404 bei unbekanntem Aufruf. Den Text zeigt die App als Meldung an.
        • Lesen geht mit GET, Schreiben mit POST und einem JSON-Body. Fehlt der Body, kommt 400.
        • "user_id" ist die Nummer eines Nutzers aus action=users. Fehlt sie oder gibt es den Nutzer nicht, kommt 400 mit {"error": "Ungueltige user_id"}.
        • Grenzen: Getränk 1 bis 60 Zeichen, Menge 1 bis 10000 ml, Tagesziel 0 bis 20000 ml (0 bedeutet kein Ziel).
        • Zeitpunkte speichert der Server in UTC und liefert sie ohne Zeitzone, zum Beispiel "2026-06-10 12:30:00". Die App liest sie als UTC.
        • Was "heute" ist, rechnet der Server in deutscher Zeit (Europe/Berlin).
        • Die Adresse muss direkt antworten. Einer Weiterleitung folgt die App nicht.

        Diese Aufrufe braucht die App

        • GET <Basis-URL>?action=users
          Alle Nutzer, nach Name sortiert. Auch "Verbindung testen" nutzt diesen Aufruf.
          Antwort: {"users": [{"id": 1, "name": "Anna", "tagesziel_ml": 2000}]}

        • GET <Basis-URL>?action=heute&user_id=1
          Tagesmenge eines Nutzers für die Ansicht "Heute". Die App ruft das für jeden Nutzer einmal auf.
          Antwort: {"user_id": 1, "ml": 1250, "anzahl": 5, "tagesziel_ml": 2000, "ziel_fortschritt_pct": 63, "ziel_erreicht": false}
          "ziel_fortschritt_pct" ist der Anteil am Tagesziel in ganzen Prozent, höchstens 100. Ohne Tagesziel steht dort null.

        • GET <Basis-URL>?action=entries&user_id=1&limit=50
          Einträge eines Nutzers, die neuesten zuerst. "limit" darf 1 bis 500 sein, ohne Angabe gilt 50, bei einem anderen Wert kommt 400. Die App fragt mit 50 für die Liste unter "Heute" und mit 500 für die "Statistik".
          Antwort: {"entries": [{"id": 42, "getraenk": "Wasser", "menge_ml": 250, "create_time": "2026-06-10 12:30:00"}]}

        • GET <Basis-URL>?action=favoriten&user_id=1
          Favoriten eines Nutzers für die Schnellwahl.
          Antwort: {"favoriten": [{"id": 3, "getraenk": "Apfelschorle", "menge_ml": 330}]}

        • GET <Basis-URL>?action=stats&user_id=1
          Summen für die Ansicht "Statistik".
          Antwort: {"user_id": 1, "periods": {"today": {"ml": 1250, "anzahl": 5}, "week": {"ml": 9800, "anzahl": 41}, "month": {"ml": 40300, "anzahl": 170}}}
          "today" ist heute, "week" sind die letzten 7 Tage, "month" die letzten 30 Tage, jeweils mit heute.

        • POST <Basis-URL>?action=eintrag
          Legt einen Eintrag an.
          Body: {"user_id": 1, "getraenk": "Wasser", "menge_ml": 250, "create_time": "2026-06-10T14:30"}
          "create_time" ist der Zeitpunkt in deutscher Zeit im Format JJJJ-MM-TTThh:mm. Die App schickt ihn immer mit. Fehlt er, nimmt der Server die aktuelle Zeit. Liegt er in der Zukunft, kommt 400.
          Antwort: Status 201 und {"ok": true, "id": 42}

        • POST <Basis-URL>?action=favorit
          Legt einen Favoriten an.
          Body: {"user_id": 1, "getraenk": "Apfelschorle", "menge_ml": 330}
          Antwort: Status 201 und {"ok": true, "id": 3}. Gibt es den Favoriten schon (gleicher Nutzer, gleiches Getränk, gleiche Menge), kommt 409 mit {"error": "Favorit existiert bereits"}.

        • POST <Basis-URL>?action=ziel
          Setzt das Tagesziel eines Nutzers. 0 schaltet es aus.
          Body: {"user_id": 1, "tagesziel_ml": 2000}
          Antwort: {"ok": true, "user_id": 1, "tagesziel_ml": 2000}

        • POST <Basis-URL>?action=undo
          Löscht einen Eintrag nach ID (Papierkorb in der Liste).
          Body: {"id": 42}
          Antwort: {"ok": true, "removed": 42}. Gab es den Eintrag nicht, steht dort "ok": false.

        • POST <Basis-URL>?action=undo_last
          Löscht den letzten Eintrag eines Nutzers ("Rückgängig").
          Body: {"user_id": 1}
          Antwort: {"ok": true, "removed": 42}. Gibt es keinen Eintrag, kommt 404.

        • GET <Basis-URL>?action=verlauf&zeitraum=7t&user_id=1
          Liefert die fertig gerechneten Diagramme für die Ansicht "Verlauf". Zeiträume: 7t, 30t, 6m, 1j. Bei einem anderen Wert kommt 400, bei einem unbekannten Nutzer 404.
          Der Aufbau der Antwort steht weiter unten. Fehlt dieser Aufruf auf dem Server, zeigt nur die Ansicht "Verlauf" eine Fehlermeldung, alles andere funktioniert.

        Zusatz-Aufrufe für Nutzer und Favoriten

        Die App nutzt sie nur, wenn in den Einstellungen "Erweiterte Server-Actions" eingeschaltet ist. Dann kann man in der App Nutzer anlegen, umbenennen und löschen und Favoriten löschen. Ist der Schalter aus, blendet die App diese Knöpfe aus.

        Der Server der Entwickler beantwortet diese vier Aufrufe nicht. Dort legt man Nutzer auf der Webseite des Trink-Trackers an, der Schalter bleibt aus. Schaltet man ihn trotzdem ein, meldet die App bei diesen Aktionen "Unbekannte Aktion".

        • POST <Basis-URL>?action=nutzer_anlegen
          Body: {"name": "Anna"}
          Antwort: {"ok": true, "id": 2}. Die App braucht die "id" des neuen Nutzers.
          Ein Name hat 1 bis 50 Zeichen und kommt nur einmal vor.

        • POST <Basis-URL>?action=nutzer_umbenennen
          Body: {"user_id": 2, "name": "Anna B."}

        • POST <Basis-URL>?action=nutzer_loeschen
          Body: {"user_id": 2}
          Löscht auch alle Einträge und Favoriten dieses Nutzers.

        • POST <Basis-URL>?action=favorit_loeschen
          Body: {"id": 3}

        Bei den letzten drei genügt als Antwort {"ok": true}.

        Weitere Aufrufe des Servers

        Die App nutzt sie nicht. Sie sind praktisch für andere Programme, etwa eine Haussteuerung.

        • GET <Basis-URL>?action=last&user_id=1
          Letzter Eintrag eines Nutzers: {"entry": {"id": 42, "getraenk": "Wasser", "menge_ml": 250, "create_time": "2026-06-10 12:30:00"}}
          Ohne Einträge: {"entry": null}

        • DELETE <Basis-URL>?id=42
          Löscht einen Eintrag nach ID, wie action=undo. Antwort: {"ok": true, "removed": 42}

        Antwort von action=verlauf

        Der Server rechnet alles aus, die App zeichnet nur. Beispiel, gekürzt:

        {"version": 1, "app": "trinken", "zeitraum": "7t", "zeitzone": "Europe/Berlin",
         "von": "2026-06-04", "bis": "2026-06-10", "buendel": "tag",
         "achse": [{"von": "2026-06-04", "bis": "2026-06-04", "label": "Do", "lang": "Donnerstag, 04.06.2026", "teilweise": false}],
         "zusammenfassung": [{"name": "Ø pro Tag", "wert": 1850, "einheit": "ml"}],
         "diagramme": [{"id": "menge", "art": "balken", "titel": "Trinkmenge pro Tag", "einheit": "ml", "gestapelt": false,
           "reihen": [{"id": "menge", "name": "Anna", "farbe": "data-1", "werte": [1800, 2100, null],
             "hervorheben": [false, true, false], "hervorheben_name": "Ziel erreicht"}],
           "linie": {"wert": 2000, "name": "Tagesziel"}}]}

        • "achse" hat einen Eintrag je Balken, von alt nach neu. Bei 7t und 30t ist das ein Tag, bei 6m eine Kalenderwoche (26 Wochen), bei 1j ein Monat (12 Monate). "label" ist die kurze Beschriftung, "lang" die ausgeschriebene. "teilweise" ist wahr beim Abschnitt, der noch läuft: heute, die laufende Woche oder der laufende Monat.
        • Bei Woche und Monat stehen die Werte als Durchschnitt pro Tag.
        • "zusammenfassung" sind die Kennzahlen über den Diagrammen.
        • Jedes Diagramm hat "id", "art", "titel" und "einheit".
          art "balken": "gestapelt" (wahr oder falsch) und "reihen". Jede Reihe hat "id", "name", "farbe" und "werte" mit genau so vielen Zahlen wie "achse". null bedeutet Lücke, 0 bedeutet nichts an diesem Tag.
          art "kurve": wie Balken, als Linie gezeichnet.
          art "kreis": "segmente" mit "id", "name", "farbe" und "wert".
        • "farbe" ist ein Name von "data-1" bis "data-6", kein Farbwert.
        • Zusätzlich beim Trink-Tracker: "linie" mit "wert" und "name" zeichnet eine waagerechte Hilfslinie, hier das Tagesziel. Ohne Tagesziel steht dort null. Eine Reihe kann "hervorheben" tragen, eine gleich lange Liste aus wahr und falsch (hier: Tagesziel an diesem Tag erreicht), dazu "hervorheben_name" als Bezeichnung dafür.
        • In "zusammenfassung" darf "wert" auch ein Text sein, zum Beispiel "4 von 7".

        Der Server der Entwickler liefert für den Trink-Tracker: Balken "Trinkmenge pro Tag" des gewählten Nutzers (mit der Linie "Tagesziel" und hervorgehobenen Tagen, wenn ein Tagesziel gesetzt ist), Kurve "Vergleich" mit einer Linie je Nutzer (höchstens 6) und Kreis "Getränke" mit den fünf meistgetrunkenen Getränken und "Weitere". Die Kennzahlen sind "Heute", "Ø pro Tag" und, bei gesetztem Tagesziel in den Zeiträumen 7t und 30t, "Ziel erreicht". Die App zeichnet jedes Diagramm dieser drei Arten, das der Server schickt.

        Anmeldung

        • Die App sendet den Header "X-API-Key: <Key>" bei jeder Authentifizierung mit, sobald ein Key eingetragen ist. Ist das Feld leer, sendet sie den Header nicht.
        • "API-Key": Der Key ist der einzige Schutz.
        • "mTLS (optional + API-Key)": zusätzlich ein Client-Zertifikat, entweder client.p12 oder client.crt und client.key. Das Zertifikat prüft der Webserver, nicht die api.php. Der Server der Entwickler verlangt bei gültigem Zertifikat keinen Key mehr.
        • "Cloudflare Access": zusätzlich die Header "CF-Access-Client-Id: <ID>" und "CF-Access-Client-Secret: <Secret>". Cloudflare prüft sie, bevor die Anfrage den Server erreicht. Der Server der Entwickler verlangt den Key weiterhin.
        """

    static let dbInfoText = """
        Es gibt zwei Datenbanken, je nach Verbindung: eine auf diesem Gerät und eine auf dem eigenen Server.

        Auf diesem Gerät (Verbindung "Lokal (SQLite)")

        Die App speichert alles in der Datei trinktracker.db im Dokumente-Ordner der App. Es findet keine Synchronisation statt. Die App legt die Tabellen selbst an, man muss nichts einrichten.

        Tabelle "users":

        • id
          INTEGER, Primärschlüssel (Auto-Increment)

        • name
          TEXT, jeder Name nur einmal

        • tagesziel_ml
          INTEGER, Tagesziel in ml, 0 bedeutet kein Ziel

        Tabelle "entries":

        • id
          INTEGER, Primärschlüssel (Auto-Increment)

        • user_id
          INTEGER, verweist auf users.id

        • getraenk
          TEXT, Name des Getränks

        • menge_ml
          INTEGER, Menge in ml

        • create_time
          TEXT, Zeitpunkt in UTC, zum Beispiel 2026-06-10T12:30:00.000Z, Anzeige in deutscher Zeit

        Tabelle "favoriten":

        • id
          INTEGER, Primärschlüssel (Auto-Increment)

        • user_id
          INTEGER, verweist auf users.id

        • getraenk
          TEXT, Name des Getränks

        • menge_ml
          INTEGER, Menge in ml

        Jede Kombination aus Nutzer, Getränk und Menge gibt es bei den Favoriten nur einmal. Wird ein Nutzer gelöscht, verschwinden auch seine Einträge und Favoriten.

        "Heute" und "Statistik" rechnet die App aus diesen Einträgen. Die Ansicht "Verlauf" zeigt in dieser Verbindung nur mitgelieferte Beispieldaten, denn diese Diagramme rechnet sonst der Server.

        Sicherung & Gerätewechsel

        Unter Einstellungen, "Backup und Export", schreibt "Exportieren" alle lokalen Daten in eine JSON-Datei (trinktracker-backup-<Datum>.json). "Importieren" liest eine solche Datei ein und ersetzt dabei den gesamten lokalen Bestand. So ziehen die Daten auf ein anderes Gerät um. Diesen Abschnitt gibt es nur in der Verbindung "Lokal (SQLite)".

        Auf dem eigenen Server (Verbindung "API")

        Der Server braucht drei Tabellen. Für MariaDB oder MySQL legen diese Befehle sie an:

        CREATE TABLE trink_users (
          id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
          name VARCHAR(50) NOT NULL UNIQUE,
          tagesziel_ml INT UNSIGNED NOT NULL DEFAULT 0,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

        CREATE TABLE trink_entries (
          id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
          user_id INT UNSIGNED NOT NULL,
          getraenk VARCHAR(60) NOT NULL,
          menge_ml INT UNSIGNED NOT NULL,
          create_time DATETIME NOT NULL,
          KEY idx_trink_entries_user_time (user_id, create_time),
          KEY idx_trink_entries_time (create_time),
          FOREIGN KEY (user_id) REFERENCES trink_users (id) ON DELETE CASCADE ON UPDATE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

        CREATE TABLE trink_favorites (
          id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
          user_id INT UNSIGNED NOT NULL,
          getraenk VARCHAR(60) NOT NULL,
          menge_ml INT UNSIGNED NOT NULL,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          sort_key INT UNSIGNED NOT NULL DEFAULT 0,
          UNIQUE KEY uq_trink_favorites (user_id, getraenk, menge_ml),
          FOREIGN KEY (user_id) REFERENCES trink_users (id) ON DELETE CASCADE ON UPDATE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

        • trink_users: ein Nutzer je Zeile. name hat 1 bis 50 Zeichen und kommt nur einmal vor. tagesziel_ml ist das Tagesziel in ml, 0 bedeutet kein Ziel, höchstens 20000.
        • trink_entries: ein Getränk je Zeile. getraenk hat 1 bis 60 Zeichen, menge_ml liegt zwischen 1 und 10000, create_time ist der Zeitpunkt in UTC.
        • trink_favorites: die Schnellwahl je Nutzer. Jede Kombination aus Nutzer, Getränk und Menge gibt es nur einmal. Die Favoriten kommen nach sort_key sortiert, bei gleichem Wert nach id.
        • Wird ein Nutzer gelöscht, löscht die Datenbank seine Einträge und Favoriten mit.

        Den ersten Nutzer kann man direkt in der Datenbank anlegen, wenn der Server die Zusatz-Aufrufe nicht beantwortet:

        INSERT INTO trink_users (name) VALUES ('Anna');

        Welche Aufrufe der Server beantworten muss, steht unter "Aufbau API".
        """
}
