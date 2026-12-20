import Testing
@testable import TrinkTracker

/// Die Erklärtexte in den Einstellungen nennen jeden Aufruf, den die App
/// macht, und jede Tabelle. Kommt ein Aufruf dazu, gehört er hier in die Liste
/// und in den Text.
@MainActor
struct InfoTexteTests {
    @Test func aufbauApiNenntAlleAufrufeDerApp() {
        let aufrufe = [
            "users", "heute", "entries", "favoriten", "stats", "verlauf",
            "eintrag", "favorit", "ziel", "undo", "undo_last",
            "nutzer_anlegen", "nutzer_umbenennen", "nutzer_loeschen", "favorit_loeschen",
        ]
        for aufruf in aufrufe {
            #expect(SettingsView.apiInfoText.contains("action=" + aufruf), "Aufruf \(aufruf) fehlt in „Aufbau API“")
        }
    }

    @Test func aufbauDatenbankNenntAlleTabellen() {
        for tabelle in ["users", "entries", "favoriten", "trink_users", "trink_entries", "trink_favorites"] {
            #expect(SettingsView.dbInfoText.contains(tabelle), "Tabelle \(tabelle) fehlt in „Aufbau Datenbank“")
        }
    }
}
