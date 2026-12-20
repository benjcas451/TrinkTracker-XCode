import XCTest

/// Bildschirmfotos für Pull Requests (Minze & Honig 2.0).
///
/// Läuft im Workflow „Bildschirmfotos“; hell/dunkel und Schriftgröße stellt der
/// Workflow am Simulator ein und reicht den Namen der Variante als
/// `MH_VARIANTE` durch (`TEST_RUNNER_MH_VARIANTE`). Die App startet mit
/// `-MhBildschirmfotos 1` im lokalen Modus mit erfundenen Testdaten
/// (`Bildschirmfotodaten`, nur Debug-Builds); es geht nichts an einen Server.
final class ScreenshotTests: XCTestCase {

    override func setUp() {
        continueAfterFailure = true
    }

    @MainActor
    func testAnsichten() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-MhBildschirmfotos", "1"]
        app.launch()
        _ = app.buttons["Anna"].firstMatch.waitForExistence(timeout: 15)

        foto(app, "01-heute")
        app.swipeUp()
        foto(app, "02-heute-mitte")
        app.swipeUp()
        foto(app, "03-heute-ende")

        nachOben(app)
        tippe(app.buttons["Statistik"].firstMatch)
        foto(app, "04-statistik")
        app.swipeUp()
        foto(app, "05-statistik-weiter")

        nachOben(app)
        tippe(app.buttons["Einstellungen"].firstMatch)
        foto(app, "06-einstellungen")
        app.swipeUp()
        foto(app, "07-einstellungen-weiter")
        tippe(app.buttons["Aufbau API"].firstMatch)
        foto(app, "07a-aufbau-api")
        tippe(app.buttons["Schließen"].firstMatch)

        zurueck(app)
        tippe(app.buttons["Nutzer verwalten"].firstMatch)
        foto(app, "08-nutzer")
    }

    /// Ansicht „Verlauf“: alle vier Zeiträume mit den mitgelieferten
    /// Beispieldaten, dazu Hinweis beim Antippen, Werte als Tabelle und die
    /// Zustände leer, anderes Format, ohne Verbindung und Fehler.
    @MainActor
    func testVerlauf() throws {
        let grosseSchrift = (ProcessInfo.processInfo.environment["MH_VARIANTE"] ?? "").contains("accessibility")

        for (taste, name) in [("30 Tage", "30t"), ("7 Tage", "7t"), ("6 Monate", "6m"), ("1 Jahr", "1j")] {
            let app = starteVerlauf()
            guard oeffneVerlauf(app) else { continue }
            if name != "30t" { app.buttons[taste].firstMatch.tap() }
            foto(app, "10-verlauf-\(name)-1")
            // Große Schrift macht die Seite länger: eine Seite mehr blättern.
            let seiten = grosseSchrift ? 3 : 2
            for seite in 2...(seiten + 1) {
                app.swipeUp()
                foto(app, "10-verlauf-\(name)-\(seite)", warte: 1)
            }
            app.terminate()
        }

        // Antippen zeigt den Hinweis neben der Stelle: links getippt steht er
        // rechts davon, rechts getippt links davon.
        let app = starteVerlauf()
        if oeffneVerlauf(app) {
            let balken = app.descendants(matching: .any)["diagramm-menge"]
            if balken.waitForExistence(timeout: 5) {
                holeInsBild(balken, in: app)
                balken.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.6)).tap()
                foto(app, "20-verlauf-hinweis-links", warte: 1)
                balken.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.6)).tap()
                foto(app, "21-verlauf-hinweis-rechts", warte: 1)
            }
            let kurve = app.descendants(matching: .any)["diagramm-personen"]
            if kurve.waitForExistence(timeout: 5) {
                holeInsBild(kurve, in: app)
                kurve.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                foto(app, "22-verlauf-hinweis-kurve", warte: 1)
            }
            let tabelle = app.buttons["tabelle-getraenke"]
            if tabelle.waitForExistence(timeout: 5) {
                holeInsBild(tabelle, in: app)
                tabelle.tap()
                app.swipeUp()
                foto(app, "23-verlauf-tabelle-ring", warte: 1)
            }
        }
        app.terminate()

        let tabellenApp = starteVerlauf()
        if oeffneVerlauf(tabellenApp) {
            let tabelle = tabellenApp.buttons["tabelle-menge"]
            if tabelle.waitForExistence(timeout: 5) {
                holeInsBild(tabelle, in: tabellenApp)
                tabelle.tap()
                foto(tabellenApp, "24-verlauf-tabelle-balken", warte: 1)
            }
        }
        tabellenApp.terminate()

        // Zustände, die es im lokalen Modus sonst nicht gibt (nur Debug-Build,
        // siehe Debug/Bildschirmfotodaten.swift). Die Antworten sind erfunden.
        let leer = try beispiel("trinken-leer")
        let version2 = try beispiel("trinken-version-2")
        let zustaende: [(String, [String: String], Bool)] = [
            ("30-verlauf-leer", ["MH_VERLAUF_ANTWORT": leer], true),
            ("31-verlauf-anderes-format", ["MH_VERLAUF_ANTWORT": version2], false),
            ("32-verlauf-ohne-verbindung", ["MH_VERLAUF_OHNE_VERBINDUNG": "1"], false),
            ("33-verlauf-fehler", ["MH_VERLAUF_FEHLER": "1"], false),
        ]
        for (name, umgebung, zweiteSeite) in zustaende {
            let zustandsApp = starteVerlauf(umgebung: umgebung)
            if oeffneVerlauf(zustandsApp) {
                foto(zustandsApp, name)
                if zweiteSeite {
                    zustandsApp.swipeUp()
                    foto(zustandsApp, "\(name)-2", warte: 1)
                }
            }
            zustandsApp.terminate()
        }
    }

    /// Startet die App mit erfundenen Testdaten; `umgebung` reicht Zustände
    /// für die Ansicht „Verlauf“ herein (`MH_VERLAUF_…`, nur Debug-Build).
    @MainActor
    private func starteVerlauf(umgebung: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += [
            "-MhBildschirmfotos", "1",
            // Systemtexte, Zahlen und Uhrzeiten auf Deutsch.
            "-AppleLanguages", "(de)",
            "-AppleLocale", "de_DE",
        ]
        for (name, wert) in umgebung { app.launchEnvironment[name] = wert }
        app.launch()
        return app
    }

    /// Wechselt über den Schalter unter dem Titel in die Ansicht „Verlauf“.
    @MainActor
    private func oeffneVerlauf(_ app: XCUIApplication) -> Bool {
        _ = app.buttons["Anna"].firstMatch.waitForExistence(timeout: 15)
        let schalter = app.buttons["Verlauf"].firstMatch
        guard schalter.waitForExistence(timeout: 10) else {
            XCTFail("Schalter „Verlauf“ nicht gefunden")
            return false
        }
        schalter.tap()
        XCTAssertTrue(app.buttons["30 Tage"].firstMatch.waitForExistence(timeout: 5), "Zeitraum-Schalter fehlt")
        return true
    }

    /// Schiebt die Seite in kleinen Zügen (ohne Schwung), bis das Element ganz
    /// zu sehen ist — `coordinate.tap()` scrollt nicht selbst.
    @MainActor
    private func holeInsBild(_ element: XCUIElement, in app: XCUIApplication) {
        let fenster = app.windows.firstMatch.frame
        for _ in 0..<10 {
            let rahmen = element.frame
            let zuTief = rahmen.maxY > fenster.maxY - 60
            let zuHoch = rahmen.minY < fenster.minY + 110
            if !zuTief && !zuHoch { return }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            let ziel = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: zuTief ? 0.4 : 0.8))
            start.press(forDuration: 0.05, thenDragTo: ziel)
        }
    }

    /// Erfundene Antwort aus dem Test-Bundle (Ordner `Beispiele`).
    private func beispiel(_ name: String) throws -> String {
        let url = try XCTUnwrap(
            Bundle(for: ScreenshotTests.self).url(forResource: name, withExtension: "json"),
            "Beispiel \(name).json fehlt im Test-Bundle"
        )
        return try String(contentsOf: url, encoding: .utf8)
    }

    @MainActor
    private func zurueck(_ app: XCUIApplication) {
        let knopf = app.navigationBars.buttons.firstMatch
        if knopf.waitForExistence(timeout: 3) {
            knopf.tap()
        }
        sleep(1)
    }

    @MainActor
    private func nachOben(_ app: XCUIApplication) {
        app.swipeDown()
        app.swipeDown()
        sleep(1)
    }

    @MainActor
    private func tippe(_ element: XCUIElement) {
        if element.waitForExistence(timeout: 5) {
            element.tap()
        }
    }

    @MainActor
    private func foto(_ app: XCUIApplication, _ name: String, warte: UInt32 = 2) {
        sleep(warte)
        let variante = ProcessInfo.processInfo.environment["MH_VARIANTE"] ?? "standard"
        let anhang = XCTAttachment(screenshot: app.screenshot())
        anhang.name = "\(variante)-\(name)"
        anhang.lifetime = .keepAlways
        add(anhang)
    }
}
