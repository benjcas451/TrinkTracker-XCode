# Trink-Tracker (iOS, nativ)

Getränke tracken für die ganze Familie — offline-fähig, mandantenneutral.
Native SwiftUI-Umsetzung der App-Spezifikation v1.2, portiert aus der
Flutter-Codebasis (`TrinkTracker-Flutter`). Gleiche Bundle-ID, gleiches
Datenmodell, gleiche Backups.

> **Mandantenneutral:** Die App enthält **keine** vordefinierte URL, keinen
> vordefinierten Key und keine vordefinierten Nutzer. Jede Familie trägt Host
> und Zugangsdaten selbst in den Einstellungen ein — auch in Debug-Builds.

## Funktionsumfang

| Bereich | Stand |
|---|---|
| Vier Verbindungsmodi (Lokal/SQLite · API-Key · mTLS · Cloudflare Access) | ✅ |
| Getrennte Base-URL-/Key-Slots je Modus, „Verbindung testen" | ✅ |
| Offline-Wrapper: Lesecache + Warteschlange ohne Doppel-Anlage | ✅ |
| Heute: Tagesmengen der Familie, Schnellwahl, klassische Größen, Rückgängig | ✅ |
| Standardnutzer je Gerät (★), Favoriten per Kontextmenü löschen | ✅ — nur in der nativen App |
| Statistik: 7-Tage-Balken, 30-Tage-Linie, Ziel-Linie (Swift Charts) | ✅ |
| Verlauf: Diagramme für 7 Tage, 30 Tage, 6 Monate, 1 Jahr je Nutzer — der Server rechnet, die App zeichnet | ✅ |
| Nutzer (eigene Unterseite): Nutzer, Tagesziele, Standardnutzer, Favoriten | ✅ |
| Einstellungen: Verbindung, Zertifikate, Backup/Export, Erklärung „Aufbau API“ und „Aufbau Datenbank“ | ✅ |
| Design „Minze & Honig 2.0“ inkl. Dark Mode, Figtree gebundelt, Dynamic Type | ✅ |
| Übernahme von Einstellungen und lokaler DB aus der Flutter-Version | ✅ |
| mTLS: `client.p12` **oder** `client.crt` + `client.key` (PEM) | ✅ — auf echtem Mandanten ungetestet |
| Watch (watchOS), Komplikationen, Apple Health | ⛔ offen — siehe unten |
| CI (GitHub Actions: Build, Unit-Tests, Bildschirmfotos) | ✅ |
| Signing/TestFlight | ⛔ offen |

## Version

**1.4.2** (Build 5) — Einstellungen erklären jetzt unter „Aufbau API“ und „Aufbau Datenbank“, wie man einen eigenen Server einrichtet. Davor **1.4.1** (Build 4) — zwei Warnungen beim Bauen behoben (Diagramme), an der Anzeige ändert sich nichts, **1.4.0** (Build 3) — neue Ansicht „Verlauf“ mit Diagrammen, **1.3.1** (Build 2) — Oberfläche auf „Minze & Honig 2.0“ umgestellt, und **1.3.0** (Build 1) — erste native Ausgabe. Gegenüber der Flutter-App 1.2.0
neu: Standardnutzer je Gerät, Favoriten per Kontextmenü löschen, p12-Import
für mTLS, Übernahme von Flutter-Daten und -Einstellungen. Major/Minor gilt
über alle Plattformen (Spec 8), Patch darf divergieren. Die Version steht als
`MARKETING_VERSION` im Target (alle drei Targets gleich), nicht in der
Info.plist. App Store Connect lehnt bekannte Versionen ab: vor jedem Upload
`MARKETING_VERSION` bzw. `CURRENT_PROJECT_VERSION` anheben.

## Voraussetzungen

* Xcode 27, iOS 17.0 oder neuer.
* Keine externen Abhängigkeiten — nur System-Frameworks (SwiftUI, Charts,
  Observation, Security, SQLite3, UniformTypeIdentifiers).

## Aufbau

```
TrinkTracker/
  TrinkTrackerApp.swift        Einstieg, Environment (Settings, Store, Toasts)
  Models/Models.swift          Datenmodell + tolerantes JSON-Parsen
  Util/BerlinTime.swift        Europe/Berlin ohne Zeitzonen-Datenbank
  Settings/
    ConnectionMode.swift       Lokal · API-Key · mTLS · Cloudflare
    AppSettings.swift          Modus, URLs, Keys (UserDefaults + Schlüsselbund)
    KeychainStore.swift        Ersatz für flutter_secure_storage
    LegacyFlutterMigration.swift  Einmalige Übernahme der Flutter-Einstellungen
  Services/
    TrinkEntryService.swift    Protokoll über alle Modi
    APIService.swift           Server (API-Key / mTLS / Cloudflare), URLSession
    ClientCertificateStore.swift  p12 oder PEM → SecIdentity
    LocalService.swift         Lokaler Modus (SQLite-Actor) + Backup-JSON
    SQLite.swift               Dünner Wrapper um die C-API
    OfflineService.swift       Lesecache + Warteschlange
    OfflineQueue.swift         Persistente Queue je „trink:<mode>|<baseUrl>"
    ServiceFactory.swift       createConfiguredEntryService(...)
    TrinkError.swift, TrinkValidation.swift
  State/AppStore.swift         Bindeglied zur UI (@Observable, @MainActor)
  State/VerlaufModell.swift    Ansicht „Verlauf“: woher die Antwort kommt (Server,
                               Zwischenspeicher oder mitgelieferte Beispielantwort)
  Theme/MhTheme.swift          Minze & Honig 2.0: Rollen, Figtree, Abstände
  Theme/MhBausteine.swift      Bausteine des Designsystems
  Theme/MhVerlauf.swift        Ansicht „Verlauf“ (Guide-Baustein, ohne SwiftUI): Modell
                               des Verlauf-Vertrags, Leser, Maße, Speicher, Lader
  Theme/MhDiagramm.swift       Ansicht „Verlauf“ (Guide-Baustein, Swift Charts): Balken,
                               Kurve, Ring, Legende, Hinweis beim Antippen, Tabelle
  Views/                       Root · Heute · Statistik · Verlauf · Nutzer · Einstellungen · Dialoge
  Beispiele/trinken-*.json     erfundene Beispielantworten für den lokalen Modus
  Debug/                       Testdaten für Bildschirmfotos (nur Debug)
  Fonts/                       Figtree (Lizenz in licenses/)
  Assets.xcassets/             App-Icon (light/dark/tinted), Akzent, Launch, Liniensymbole
Config/TrinkTracker-Info.plist
Design/                        App-Icon-Generator + SVG-Vorschauen (nicht Teil des Builds)
docs/verlauf-vertrag.md        Datenformat der Ansicht „Verlauf“
TrinkTrackerTests/             Swift Testing: Berlin-Zeit, Modelle, Validierung,
                               Einstellungen, Offline-Queue, SQLite, PEM/DER, Verlauf,
                               Erklärtexte;
                               dazu MhVerlaufTests (XCTest, Tests des Guide-Bausteins)
TrinkTrackerUITests/           ScreenshotTests (Bildschirmfotos im Workflow)
.github/workflows/             ci.yml, screenshots.yml
```

Die Ordner `TrinkTracker/`, `TrinkTrackerTests/` und `TrinkTrackerUITests/` sind **File System
Synchronized Groups**: Neue Swift-Dateien im Ordner sind automatisch im Target,
`project.pbxproj` muss dafür nicht angefasst werden.

### Verbindungsschicht

`createConfiguredEntryService(settings)` baut aus den Einstellungen den
passenden Dienst und legt in Server-Modi den `OfflineService` darüber. Für
„Verbindung testen" wird er mit `offlineFaehig: false` aufgerufen, damit der
echte Fehler sichtbar wird statt eines Cache-Treffers.

**Schreiben offline:** In die Warteschlange wandert eine Aktion nur, wenn sie
den Server nachweislich nie erreicht hat (`URLError`: kein Netz, Host nicht
erreichbar, DNS, TLS-Handshake). Ein Timeout oder Verbindungsabbruch *während*
der Übertragung meldet den Fehler und reiht **nicht** ein — sonst entstünde bei
einer angekommenen Anfrage eine Doppel-Anlage.

**Queue-Kennung** ist `trink:<mode>|<baseUrl>`. Modi und URLs haben damit
getrennte Warteschlangen; ein URL-Wechsel legt eine neue an und lässt die alte
unberührt, ein Rückwechsel nimmt sie wieder auf.

### Ansicht „Verlauf“ (Diagramme)

Der Segmentschalter unter dem Titel hat drei Abschnitte: **Heute | Statistik |
Verlauf**. Der Verlauf zeigt für 7 Tage, 30 Tage (Standard), 6 Monate und
1 Jahr die Kennzahlen und Diagramme, die auch die Webseite zeigt: Trinkmenge
pro Tag des gewählten Nutzers (mit Tagesziel-Linie, erreichte Tage
hervorgehoben), den Vergleich der Nutzer als Kurve und die Getränke als Ring.
Die Nutzerwahl ist dieselbe wie in „Heute“ und „Statistik“ — der dort
gewählte Nutzer gilt auch hier. Die vorhandene „Statistik“ ist unverändert.

**Der Server rechnet, die App zeichnet nur.** Sie holt
`GET <Basis-URL>?action=verlauf&zeitraum=7t|30t|6m|1j&user_id=N` (Schutz wie
bei allen anderen Aufrufen) und zeichnet, was im JSON steht — in der
Reihenfolge des Servers, mit dessen Titeln, Namen, Einheiten und Farbrollen
(`data-1` … `data-6`). Format: „Verlauf-Vertrag“, Version 1
([`docs/verlauf-vertrag.md`](docs/verlauf-vertrag.md)). In der App gibt es dafür keine Bündelung, keine
Durchschnitte und keine Zeitzonenlogik; nur die Prozentanteile im Ring, die
Summe im Hinweis und die Achsenskala entstehen in der Oberfläche. Kommt
später ein Diagramm dazu, ändert sich nur der Server. Eine unbekannte
Diagrammart wird übersprungen; bei einer anderen Vertragsversion steht ein
Hinweis, dass die App ein Update braucht.

| Betrieb | Was zu sehen ist |
|---|---|
| Server erreichbar | die frische Antwort; sie wird je Zugang (Modus + Basis-URL), Zeitraum und Nutzer im Caches-Ordner abgelegt |
| ohne Verbindung | die zuletzt geladene Antwort mit „Stand: … · ohne Verbindung“; wurde die Auswahl nie geladen, ein Satz und „Erneut versuchen“ |
| Server lehnt ab (400, 401, 404 …) | die Fehlermeldung, nie ein alter Stand |
| lokaler Modus (SQLite) | eine fest mitgelieferte, erfundene Beispielantwort, als „Beispieldaten“ gekennzeichnet — bewusst keine zweite Rechenlogik in der App |

Geladen wird, solange die Ansicht offen ist: beim Öffnen, beim Wechsel von
Zeitraum oder Nutzer, beim Herunterziehen und bei der Rückkehr in die App.
Beim Verlassen wird der Stand verworfen, damit ein neuer Eintrag beim
nächsten Öffnen sicher mitzählt.

`Theme/MhVerlauf.swift` und `Theme/MhDiagramm.swift` sind Bausteine des
Design-Guides (wie `MhTheme.swift`/`MhBausteine.swift`) und enthalten nichts
Trink-Spezifisches — dort nichts von Hand ändern. App-eigen sind
`State/VerlaufModell.swift`, `Views/VerlaufView.swift` und der Abruf
`APIService.verlaufRoh`.

### Cloudflare-Diagnose

Redirects folgt die `URLSession` bewusst nicht (`willPerformHTTPRedirection`
→ `nil`), damit die Login-Seite als 3xx sichtbar bleibt:

* Redirect auf `*.cloudflareaccess.com` → „Service Token prüfen – möglicherweise
  abgelaufen."
* `403` mit `cf-ray` → „Token ist dieser Anwendung vermutlich nicht zugewiesen."

### mTLS

`ClientCertificateStore` sucht im gepflegten Ordner, sonst in
`Documents/certs` (über die Dateien-App erreichbar):

* **`client.p12`** (empfohlen): `SecPKCS12Import`, Passwort wird beim Import
  abgefragt und im Schlüsselbund gehalten.
* **`client.crt` + `client.key`** (PEM, wie in der Flutter-App): Zertifikat und
  Schlüssel werden in den Schlüsselbund gelegt und dort zu einer `SecIdentity`
  verknüpft. Unterstützt: PKCS#8, PKCS#1 (RSA) und SEC1 (EC), jeweils
  unverschlüsselt.

Beides ist gegen einen echten Mandanten noch nicht verifiziert — siehe
[`GOTO.md`](GOTO.md).

### Zeitzone

Tagesgrenzen rechnet der Server in Europe/Berlin. `Util/BerlinTime.swift`
bildet die EU-Sommerzeitregel direkt ab (letzter Sonntag im März/Oktober,
01:00 UTC) — unabhängig von der Gerätezone und 1:1 zur Flutter-Umsetzung,
damit die Tests identisch bleiben.

### Kompatibilität zur Flutter-Version

* **Lokale Datenbank:** gleiche Datei `Documents/trinktracker.db`, gleiches
  Schema, gleiches Zeitformat (`yyyy-MM-dd'T'HH:mm:ss.SSS'Z'`). Eine bestehende
  Datenbank wird ohne Migration weiterverwendet.
* **Backups:** identisches JSON (`schema`, `users`, `entries`, `favoriten`),
  in beide Richtungen einspielbar.
* **Einstellungen:** Beim ersten Start werden `flutter.trinktracker_settings.*`
  aus den UserDefaults sowie die Keys aus dem Schlüsselbund übernommen; eine
  noch nicht gesendete Flutter-Warteschlange wird ebenfalls aufgenommen.

## REST-API & Datenmodell

Die Basis-URL ist die vollständige Adresse der API-Datei (z. B. `https://example.org/trink-tracker/api.php`),
die App hängt `?action=…` an. Alle Antworten sind JSON-Objekte, Fehler kommen als `{"error": "…"}` mit
`400`, `401`, `404` oder `409`. Zeitpunkte liefert der Server in UTC ohne Zonensuffix, Tagesgrenzen gelten in
Europe/Berlin.

| Aufruf | Zweck |
|---|---|
| `GET ?action=users` | Nutzerliste `{users: [{id, name, tagesziel_ml}]}`; auch „Verbindung testen“ |
| `GET ?action=heute&user_id=N` | Tagesmenge `{ml, anzahl, tagesziel_ml, ziel_fortschritt_pct, ziel_erreicht}` |
| `GET ?action=entries&user_id=N&limit=1…500` | Einträge, neueste zuerst `{entries: [{id, getraenk, menge_ml, create_time}]}` |
| `GET ?action=favoriten&user_id=N` | Favoriten `{favoriten: [{id, getraenk, menge_ml}]}` |
| `GET ?action=stats&user_id=N` | Summen `{periods: {today, week, month}}` je `{ml, anzahl}` (heute, letzte 7, letzte 30 Tage) |
| `GET ?action=verlauf&zeitraum=7t\|30t\|6m\|1j&user_id=N` | Fertig gerechnete Antwort für die Ansicht „Verlauf“ (Verlauf-Vertrag Version 1) |
| `POST ?action=eintrag` | Eintrag anlegen `{user_id, getraenk, menge_ml, create_time}` → `201 {ok, id}` |
| `POST ?action=favorit` | Favorit anlegen `{user_id, getraenk, menge_ml}` → `201 {ok, id}`, `409` bei Duplikat |
| `POST ?action=ziel` | Tagesziel setzen `{user_id, tagesziel_ml}` (0 = aus) |
| `POST ?action=undo` | Eintrag löschen `{id}` |
| `POST ?action=undo_last` | letzten Eintrag eines Nutzers löschen `{user_id}`, `404` ohne Eintrag |

Nur mit dem Schalter „Erweiterte Server-Actions“ ruft die App zusätzlich `nutzer_anlegen {name}` (Antwort mit
`id`), `nutzer_umbenennen {user_id, name}`, `nutzer_loeschen {user_id}` und `favorit_loeschen {id}` auf. Der
Server der Entwickler bietet diese vier nicht an; dort verwaltet die Webseite die Nutzer. Von der App nicht genutzt werden
`GET ?action=last&user_id=N` und `DELETE ?id=N`.

Lokale Tabellen (SQLite, `Documents/trinktracker.db`): `users(id, name, tagesziel_ml)`,
`entries(id, user_id, getraenk, menge_ml, create_time)`, `favoriten(id, user_id, getraenk, menge_ml)`.

### Eigenen Server einrichten

Die Server-Seite gehört nicht zu diesem Repo. Wer einen eigenen Server betreiben will, braucht HTTPS, PHP und
MariaDB/MySQL, die drei Tabellen unten und eine `api.php`, die die Aufrufe oben beantwortet und den Header
`X-API-Key` prüft (sonst `401`). Damit sich in der App Nutzer anlegen lassen, sollte sie auch die vier
Zusatz-Aufrufe beantworten. Dieselbe Anleitung mit allen Feldern und Beispielen steht in der App unter
Einstellungen → „Aufbau API“ und „Aufbau Datenbank“.

```sql
CREATE TABLE trink_users (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(50) NOT NULL UNIQUE,
  tagesziel_ml INT UNSIGNED NOT NULL DEFAULT 0,           -- 0 = kein Ziel
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE trink_entries (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  getraenk VARCHAR(60) NOT NULL,
  menge_ml INT UNSIGNED NOT NULL,                         -- 1 bis 10000
  create_time DATETIME NOT NULL,                          -- UTC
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
```

## Entwickeln

```bash
open TrinkTracker.xcodeproj
# oder auf der Kommandozeile:
xcodebuild -scheme TrinkTracker -destination 'generic/platform=iOS Simulator' build
xcodebuild -scheme TrinkTracker -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Signing: Team `2HNRMGYGMU`, Bundle-ID `org.dwarftsch.trinktracker`, automatisch.

CI (GitHub Actions): `ci.yml` baut bei jedem Pull Request und auf
`claude/**`-Branches unsigniert und lässt die Unit-Tests im iOS-Simulator
laufen; ein Lauf, in dem die Tests gar nicht ausgeführt wurden, gilt als
Fehler. `screenshots.yml` startet den UI-Test `ScreenshotTests` (hell/dunkel,
normale und große Schrift) und legt die Bilder als Artefakt „bildschirmfotos“
ab. Die App läuft dabei im Debug-Build im lokalen Modus mit erfundenen
Einträgen; für die Ansicht „Verlauf“ reicht der Test zusätzlich erfundene
Antworten herein (Leerzustand, anderes Format, Stand ohne Verbindung, Fehler)
— siehe `TrinkTracker/Debug/Bildschirmfotodaten.swift`. Einen Release- oder
Upload-Workflow gibt es nicht.

## Noch offen

* **Watch:** Jetzt nativ möglich — watchOS-Target mit `WatchConnectivity`,
  eigener Outbox und Komplikationen (Spec 6). Der `OfflineService` wird dort
  bewusst nicht wiederverwendet.
* **Apple Health** (opt-in, nur Wasser).
* **Signing:** TestFlight-Verteilung (CI für Build und Tests läuft bereits).
* **Widgets / Live Activities** für die Schnellwahl (nicht in der Spec, liegt
  aber nahe).

## Keine Geheimnisse im Repo

Basis-URLs, API-Keys, Cloudflare-Tokens, Zertifikate und Familiendaten gehören
nicht in Code, Tests, CI oder Doku. `*.p12`, `*.pem`, `*.crt`, `*.key` sind in
`.gitignore` ausgeschlossen; Keys liegen im Schlüsselbund des Systems.
