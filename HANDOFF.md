## 14.12.2026: bereinigte, portable Arbeitsorte

Aktueller Agent-Code inklusive neuer Sprachwahl und bestätigtem Agent-/Outlook-Neustart (1.6.0.2) liegt vollständig in diesem VM-Projekt. Add-in-Code liegt unter ~/MailNotes. Alte Codex-Arbeitskopien sind ausschließlich Rückfallmaterial im Temp-Ordner und dürfen nicht zurück über aktuelle Quellen kopiert werden.

Dauerhafte Anleitung: README-ARBEITSPLATZ.md. BuildAgent.cmd baut beide Plattformen; Scripts/BuildMacPackage.py erstellt ein frisches Mac-Bundle ohne installierte App; Setup/BuildSetup.cmd erstellt das Windows-Setup. Scripts/ExportProject.ps1 exportiert alle lokalen Änderungen, Fremdquellen, Runtime und Git-Historie. Scripts/TestLanguage.ps1 führt isolierte Tests aus. Der originale Icon-Master ist unter Resources/Artwork erhalten.

Bisherige Tests: frische Add-in-Übergabe + npm ci + TypeScript + Produktionsbuild + Browser; native Sprach-/HTTP-/Neustarttests; Agent-Export an anderen Pfad + vollständiger Win64-/OSXARM64-Build; Windows-Setup; frisches Mac-DMG. Persönliche Laufzeitdaten und installierte App wurden bei dieser Bereinigung nicht geändert. Kein Push oder Release beauftragt.

Frühere Einträge darunter sind historische Arbeitsprotokolle, keine aktuellen Build-Anweisungen.

# Übergabe – Bilder in Notizen

Stand 11. November 2026

## Umsetzungsstand

- Der Windows-Agent speichert PNG und JPEG als SQLite-BLOBs in `NoteImages`. Der Fremdschlüssel verweist auf `Note.ID`. HTTP-Aufrufe verwenden `mailNotesId` und eine pro Bild vom Client erzeugte UUID.
- Der Notiztext referenziert Bilder mit `![Alternativtext](mailnotes-image:<uuid>)`. `TDatabase.Save` speichert Notiz, Revision und neue Bilder in einer Transaktion. Fehlende Bildreferenzen oder fehlerhafte Uploads rollen den Save zurück. Bilder, die ein erfolgreicher JSON-Save aus dem Inhalt entfernt, werden aus der Datenbank gelöscht.
- Die Migration 6 → 7 legt `NoteImages` und `Note.Revision` an und erhöht die Schemaversion im selben Commit. Die mitgelieferte Vorlage steht auf Schema 7. Beim Öffnen nach einem Restore migriert der Agent auch eine Datenbank aus Schema 6.
- Der Agent meldet die Fähigkeit über `capabilities.noteImages`. Das aktuelle Add-in-Bundle enthält Capability-Abfrage, Bild-Paste und Konfliktbehandlung. Einfügen und erneutes Öffnen mit Bild sind vom Anwender in Outlook bestätigt. Der Speicherkonflikt ist bisher isoliert geprüft.

Quellcode und Schema finden sich in [uHttpServer.pas](Main/uHttpServer.pas), [uDatabase.pas](Main/uDatabase.pas) und [01_CreateSchema.sql](Data/01_CreateSchema.sql).

## Add-in-Deployment unter Windows und macOS

Am 11. November 2026 wurde das aktive Mac-Quellprojekt über die Freigabe
`Z:\MailNotes` einbezogen. `Z:\MailNotes-Git` ist eine weitere Kopie.
Die Änderungen am Buildablauf liegen im aktiven Projekt unter
`scripts/deploy-addin.js`, `scripts/addin-package.cjs`,
`webpack.config.js`, `BuildProduction.sh` und `README-PRODUCTION.txt`.

### Gemeinsames Buildpaket

- Webpack erzeugt mit `output.clean` einen vollständigen Production-Build.
  Das Postbuild erstellt `addin-build.json` mit Dateiliste, SHA-256 pro Datei
  und einer aus dieser Liste abgeleiteten Build-ID. Eine fehlgeschlagene
  Webpack-Ausführung löst das npm-Postbuild nicht aus.
- Das gemeinsame Modul `Setup/addin-package.cjs` prüft Pflichtdateien,
  lokale HTML-Referenzen, Dateiinventar und Prüfsummen. Das entsprechende
  Modul im Mac-Quellprojekt ist identisch. Finder-/Git-Metadaten werden
  beim Export ausgelassen. Einzelne HTML-, JS- oder CSS-Dateien nachträglich
  zu kopieren führt zu einem ungültigen Paket.
- Der Import kopiert zuerst in einen benachbarten Staging-Ordner, prüft
  diesen und tauscht anschließend den ganzen Ordner aus. Bei einem
  Umschaltfehler wird das bisherige Paket wiederhergestellt. Vorhandene
  Staging-/Rollback-Ordner nach einem Prozessabbruch müssen geprüft werden.

### Windows

Das fertige Paket wird vom Mac-Quellprojekt vollständig importiert.

```powershell
node Setup/addin-package.cjs deploy Z:/MailNotes/dist Resources/Addin
node Setup/addin-package.cjs validate Resources/Addin
Setup/BuildSetup.cmd
```

Alternativ importiert `Setup/BuildSetup.cmd Z:/MailNotes/dist` das Paket vor
der Setup-Erstellung. Node.js wird auf dem Buildrechner benötigt.

Das Windows-Setup liefert nach `Addin.staging`, prüft die SHA-256-Dateiliste
mit `Setup/VerifyAddin.ps1` und aktiviert den Ordner erst danach. Die vorige
Installation bleibt als `Addin.rollback` bis zum nächsten Update erhalten.
Der Installer benötigt zur Prüfung Windows PowerShell, keine Node-Laufzeit.

### macOS

`npm run build` im aktiven Add-in-Quellprojekt erstellt das Paket und
installiert es unter macOS über denselben Staging-/Rollback-Ablauf nach
`~/Library/Application Support/MailNotes/Addin`.
`BuildProduction.sh` übernimmt außerdem das vollständige Paket nach
`docs`. Ein nachträgliches Ändern des Manifests nach dem Build entfällt.

Optional exportiert Postbuild dasselbe Paket in den durch
`MAILNOTES_AGENT_ADDIN` angegebenen Agent-Ordner `Resources/Addin`.
Ohne diesen Wert erfolgt der Import ins Agent-Projekt über den obigen
Windows-Befehl.

Die festen Add-in-Dateilisten und CSS-Hashes wurden aus den Delphi-Projekt-
und Deploymentdateien entfernt. `Setup/Addin.Deploy.targets` bindet für
OSXARM64/Release rekursiv alle Paketdateien ein und prüft das Paket vor
Release-Build und Deploymentberechnung. Damit werden auch neue CSS-Namen
und zusätzliche Assets automatisch ins App-Bundle übernommen.

`TAddinDeploy.EnsureInstalled` prüft unter macOS das Buildmanifest im
App-Bundle und die kopierte Staging-Version vor dem Ordnerwechsel.
Auch zusätzliche Altdateien im Ziel lösen einen vollständigen Austausch
aus. `InstallAgentMac.sh` übernimmt das App-Bundle zunächst in einen
Staging-Ordner und behält das vorige Bundle bis zur erfolgreichen
Startprüfung als Rollback.

### Ausgeführte Deploymenttests am 11. November 2026

- Production-Webpack-Build gegen die Quellen unter `Z:\MailNotes` mit
  Windows-Node erfolgreich. Das Postbuild wurde anschließend separat
  ausgeführt und der komplette Build ins Agent-Projekt importiert.
  Wegen der Git-Eigentümerprüfung auf der Freigabe enthält dieser
  Testbuild den Git-Commitwert `unbekannt`.
- Das importierte Paket enthält 13 Nutzdateien plus Buildmanifest.
  Node-Prüfung, Windows-PowerShell-Prüfung und der mit Delphi 37 für
  Win64 kompilierte Paketprüfer akzeptieren es.
- Ein vermischtes JavaScript wurde von allen drei Prüfern abgewiesen.
  Fehlende Dateien und eine HTML-Referenz auf eine fehlende CSS-Datei
  wurden abgewiesen. Das bisherige Zielpaket blieb gültig.
- Ein Fixture mit geändertem CSS-Dateinamen wurde vollständig übernommen,
  einschließlich angepasstem HTML. Die vorige CSS-Datei wurde entfernt.
- Ein injizierter Fehler beim Umbenennen des Staging-Ordners stellte
  den vorherigen Zielordner wieder her.
- MSBuild-Auswertung für OSXARM64/Release enthält alle 14 Paketdateien
  mit korrekten Zielpfaden, einschließlich des aktuellen CSS-Namens.
  Der MSBuild-Validierungsschritt läuft erfolgreich.
- Win64-Release-Kompilierung und Inno-Setup-Kompilierung erfolgreich.
  Die Setup-Datei wurde erzeugt, der Installer wurde nicht ausgeführt.
- `bash -n` für `InstallAgentMac.sh` und `BuildProduction.sh` erfolgreich.

### Offene Deploymenttests unter Windows

- Das erzeugte Setup auf einem Testsystem installieren und aktualisieren.
  Den tatsächlichen Ordnerwechsel und das Verhalten bei Dateisperren prüfen.
- In Outlook nach einem Update HTML, JavaScript und CSS aus dem installierten
  Paket laden und die Bild- und Diagnosefunktionen prüfen.

### Offene Deploymenttests unter macOS

- `npm run build` und `BuildProduction.sh` nativ auf dem Mac ausführen.
  Postbuild, docs-Export und optionalen Agent-Export prüfen.
- Das OSXARM64-Deployment über PAServer tatsächlich ausführen und das
  Dateiinventar im App-Bundle mit `addin-build.json` vergleichen.
- `InstallAgentMac.sh` auf dem Mac ausführen, den Agent-Neustart und
  die Übernahme vom Bundle ins Benutzerverzeichnis prüfen.
- Fehlende/veränderte Bundle-Dateien und Dateisperren beim Ordnerwechsel
  auf macOS prüfen. In Outlook das aktualisierte Add-in neu laden.

## HTTP-Vertrag

### GET /version

Beispielantwort mit Installationspfaden.

```json
{
  "name": "MailNotesAgent",
  "capabilities": { "noteImages": true },
  "debugEnabled": false,
  "version": "1.2.2.0",
  "platform": "Windows",
  "port": 48571,
  "agentPath": "C:\\Program Files\\MailNotes\\MailNotesAgent.exe",
  "addinPath": "C:\\Program Files\\MailNotes\\Addin",
  "databasePath": "C:\\Users\\Beispiel\\AppData\\Local\\MailNotes\\MailNotes.sqlite"
}
```

Das Add-in aktiviert die Bildfunktion nur bei `capabilities.noteImages === true`.

Windows und macOS lesen für `debugEnabled` denselben INI-Wert `[Debug] Enabled` wie das Agent-Diagnoselog. `Enabled=1` ergibt den JSON-Boolean `true`. `Enabled=0` und eine fehlende Einstellung ergeben `false`. Das Add-in fragt den Wert beim Öffnen des Taskpanes ab und aktiviert seinen einzigen Diagnosebereich und die Messungen nur bei booleschem `true`. Bei einem fehlenden Feld oder Abruffehler bleibt die Diagnose aus. Nach einer INI-Änderung das Taskpane neu laden.

### POST /note

Erster Save mit `Content-Type: application/json`. Der Client sendet `expectedRevision: 0` und kann die Mail zunächst per `messageId` identifizieren.

```json
{
  "messageId": "<bild-test@example.test>",
  "expectedRevision": 0,
  "content": "Beleg\n![Beleg](mailnotes-image:11111111-1111-4111-8111-111111111111)",
  "links": "[]",
  "imageUploads": [
    {
      "imageId": "11111111-1111-4111-8111-111111111111",
      "mediaType": "image/png",
      "dataBase64": "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aK2kAAAAASUVORK5CYII="
    }
  ]
}
```

Antwort nach dem Commit mit `200 OK`.

```json
{
  "saved": true,
  "revision": 1,
  "id": 43,
  "mailNotesId": "461d9629-c49d-46b9-a963-bf3920007b0b",
  "gmlActive": false
}
```

### GET /note

Beispiel für `GET /note?mailNotesId=461d9629-c49d-46b9-a963-bf3920007b0b`.

```json
{
  "found": true,
  "revision": 1,
  "images": [
    {
      "imageId": "11111111-1111-4111-8111-111111111111",
      "mediaType": "image/png"
    }
  ],
  "mailNotesId": "461d9629-c49d-46b9-a963-bf3920007b0b",
  "gmlActive": false,
  "content": "Beleg\n![Beleg](mailnotes-image:11111111-1111-4111-8111-111111111111)",
  "links": "[]",
  "createdAt": "2026-11-09T10:39:02Z",
  "modifiedAt": "2026-11-09T10:39:02Z",
  "isFavorite": false
}
```

Eine fehlende aktive Notiz liefert `found: false` und `revision: 0`. Falls die Mail bereits bekannt ist, kann die Antwort zusätzlich `mailNotesId` enthalten.

### Bildabruf und weitere Saves

- `GET /note/image?mailNotesId=…&imageId=…` liefert rohe Bildbytes mit `image/png` oder `image/jpeg`. Fehlende Bilder, Bilder anderer Notizen und Bilder gelöschter Notizen liefern `404`.
- Ein Autosave für eine bestehende Notiz sendet `mailNotesId` und die zuletzt gelesene oder bestätigte Revision als `expectedRevision`. `imageUploads` enthält nur neue Bilder. Der Inhalt enthält alle Referenzen, die bestehen bleiben sollen. Der Client übernimmt die Revision aus jeder erfolgreichen Save-Antwort.
- Bei veralteter Revision liefert der Agent `409` mit `{"error":"revision_conflict"}`. Das Add-in soll den lokalen Entwurf samt ausstehenden Bildern behalten.
- Der alte Formularpfad akzeptiert Textänderungen mit derselben Menge an Bild-IDs. Eine geänderte Menge ergibt `409` mit `{"error":"image_references_changed"}`. Ein erfolgreicher Formular-Save und ein Soft Delete erhöhen jeweils die Revision. Beim Soft Delete entfernt der Agent Bildreferenzen und BLOBs in derselben Transaktion.
- Fehlerhafte Uploads ergeben `400`, Größenüberschreitungen `413` und nicht unterstützte Bildformate `415`. Die Limits betragen 5 MiB pro dekodiertem Bild und 24 MiB pro JSON-Request. Die Formatprüfung prüft die Bildsignaturen.

## Ausgeführte Tests

Die Laufzeittests verwendeten ein isoliertes Win64-Testprogramm mit den Agent-Units und separaten SQLite-Dateien.

| Test | Ergebnis |
| --- | --- |
| Win64-Release-Kompilierung | Mit Delphi 37 erfolgreich. |
| Erster Save mit Bild | PNG und JPEG per HTTP gespeichert und bytegleich abgerufen. Der erste Save lieferte Revision 1. |
| Fehlerhafter Upload | Der zweite Upload im selben Request lieferte 400. Das zuvor geschriebene BLOB wurde zurückgerollt. Inhalt und Revision blieben auf dem vorherigen Stand. Ein fehlgeschlagener erster Save hinterließ auch keine Mail-Zeile. |
| Formularpfad und Soft Delete | Textänderung mit erhaltenen Bildreferenzen akzeptiert. Entfernen einer Referenz per Formular ergab 409. Nach Soft Delete ergab der Bildabruf 404 und ein verspäteter Autosave 409. |
| Restore aus Schema 6 | Auf Schema 7 migriert. Notiz-ID und Text blieben erhalten, die Bildtabelle war leer. Ein absichtlich ausgelöster Migrationsfehler stellte die ursprüngliche Live-Datenbank wieder her. |
| Restore aus Schema 7 | Ein vom Agent erzeugtes Backup stellte Notiz, Revision und PNG wieder her. Der Bildabruf war bytegleich. |
| SQLite-Prüfungen | Bei beiden erfolgreichen Restores ergab `integrity_check` den Wert `ok`. `foreign_key_check` lieferte keine Fehlerzeilen. |
| Diagnosevertrag unter Windows | HTTP 200 für `Enabled=0 → 1 → 0` in derselben isolierten Win64-Instanz. Die JSON-Booleans waren `false → true → false`. Bei `LogLevel=2` wuchs das HTTP-Diagnoselog nur bei `Enabled=1`. |
| Diagnose im Add-in-Bundle | JavaScript-Syntaxprüfung und isolierter Node-Test mit gemockter Browserumgebung bestanden. Nur boolesches `true` aktivierte Diagnosebereich, Event-Listener, Timer, Observer und Zeitmessung. |

## Offene Windows- und Outlook-Tests

- Neuer Installer mit vollständiger Paketprüfung: Installation und Update auf Windows-Test-PC prüfen. Bildabruf und Restore mit Bild wurden vom Anwender mit dem vorherigen installierten Agenten bereits bestätigt.
- Separate Laufzeittests für beide Formate PNG und JPEG dokumentieren. Bild-Paste und Anzeige nach erneutem Öffnen wurden grundsätzlich auf Mac und Windows bestätigt.
- In Outlook einen Revisionskonflikt auslösen und prüfen, dass der lokale Entwurf einschließlich noch nicht hochgeladener Bilder erhalten bleibt.

- Diagnose-Sichtbarkeit wurde vom Anwender für beide Plattformen bestätigt. Abschalten sämtlicher Messungen ist im isolierten Test geprüft.

## Offene macOS-Tests

- Numerischen Vergleich des macOS-Agent-Diagnoselogs bei Enabled=0 und 1 gesondert dokumentieren.
- Sichtbarkeit des einzigen Diagnosebereichs bei Enabled=0 und Enabled=1 ist vom Anwender auf macOS bestätigt.

Bei Änderungen am HTTP-Vertrag die Beispiele, Feldbeschreibungen und Statuscodes in dieser Datei zusammen mit der Implementierung aktualisieren. Neue Testergebnisse mit Testumgebung und Ergebnis unter den ausgeführten Tests festhalten und den entsprechenden offenen Eintrag aktualisieren.

## Ergänzung vom 11. November – Rollback und Suchvorschau

Das Node-Deployment akzeptiert den vom macOS-Agenten regulär aufbewahrten .rollback-Ordner. Es prüft das neue Staging-Paket und das Live-Paket, bevor es die alte Sicherung ablöst. Ein Staging-Rest blockiert weiterhin. Bei beschädigtem Live-Paket bleibt die Rollback-Sicherung erhalten. Diese Fälle wurden mit temporären Paketen geprüft. Das gemeinsame Node-Modul wurde in beiden Repositories synchronisiert.

Der native Mac-Production-Build samt Postbuild und Installation ist erfolgreich. Das vollständige neue Paket wurde nach Resources/Addin importiert. Enthalten sind die Korrektur verschachtelter Fett-/Kursivmarker und lesbare Suchvorschauen ohne interne Bild-IDs. Outlook-Laufzeittest dieser Änderungen steht aus.

## Release-Abgleich am 11. November 2026

Das aktuelle vollständige Add-in-Paket wurde vom Mac nach Resources/AddIn übernommen. Es enthält das vom Anwender bestätigte kompakte Layout, die lesbare Suchvorschau und die korrigierte Verschachtelung von Fett/Kursiv. Die Mac-Commits sind 566c1be (Deployment) und c43e966 (Bilder, Editor und Layout). Der native Production-Build mit Installation und Paketprüfung ist erfolgreich. TypeScript tsc --noEmit und git diff --check sind erfolgreich. Ein überholter Diagnoseaufruf beim Backlink-Löschen mit undefinierten Variablen wurde entfernt. Die Unicode-Buchstabenerkennung nutzt denselben Ausdruck über RegExp, passend zum Compilerziel.

Isolierte Clienttests mit simulierten Agent-Antworten bestätigen: 409 erhält Notiztext und ausstehendes Bild, weitere Autosaves bleiben blockiert, der Entwurf wird beim Mailwechsel aufgehoben. Nach Entfernen einer Bildreferenz werden Inhalt ohne Referenz und keine zugehörigen Uploads gesendet. Sieben verschachtelte Markdown-Fälle sind bestanden. Die tatsächlichen Outlook-Tests für Bildentfernung nach erneutem Öffnen und Revisionskonflikt stehen weiterhin aus. Die SQLite-/HTTP-Server-Tests aus der vorigen Übergabe bleiben davon getrennt.

Noch vor Freigabe: aktuelles Paket unter Windows ansehen, neue Installer-Installation und Update testen, tatsächliche Outlook-Sonderfälle prüfen. Delphi-Versionsnummern weiterhin in der IDE setzen.

## PAServer-Altdateien am 11. November

Nach erneutem Deployment verblieben das alte Stylesheet und sechs alte Bilddateien im PAServer-App-Bundle. Alle manifestierten Dateien waren vorhanden und ihre SHA-256-Prüfsummen korrekt. Der wiederholte strenge Inventarvergleich des Quellbundles verhinderte den Start der Add-in-Bereitstellung.

TAddinDeploy toleriert nun ausschließlich im Quellbundle zusätzliche Dateien. Es validiert weiterhin alle manifestierten Dateien und kopiert nur diese plus addin-build.json in das Staging-Verzeichnis. Staging- und Zielprüfung bleiben streng. Das aktuelle Bundle wurde nach Sicherung der sieben Altdateien bereinigt und vom Node-Paketprüfer erfolgreich validiert.

Offen: die geänderte Delphi-Unit kompilieren und auf macOS starten. Danach bei zusätzlich im Quellbundle abgelegtem altem CSS prüfen, dass nur das aktuelle Paket installiert wird. Eine geänderte oder fehlende manifestierte Datei muss weiterhin zur Ablehnung führen.

## Versionsabgleich 1.2.2.1

Installer MyAppVersion sowie Add-in-Konfiguration und Manifest stehen auf 1.2.2.1. Das Add-in wurde erfolgreich nativ gebaut, installiert und vollständig nach Resources/AddIn exportiert. Mac-Commit 474fad5. Der Anwender hat Bildentfernung mit Speichern und erneutem Öffnen sowie den Konfliktfall in zwei Taskpanes (Hauptfenster und separates Mailfenster) erfolgreich getestet. Diese beiden Outlook-Tests sind damit bestanden.

Delphi-Versionsfelder wurden hier nicht geändert. Win64/Release zeigt FileVersion und ProductVersion 1.2.2.1. OSXARM64/Release zeigt CFBundleShortVersionString 1.2.2.1, aber numerisch noch VerInfo_Build=2. Vor Release in der IDE prüfen und abgleichen. Installer neu kompilieren und Update auf dem Windows-Test-PC ausführen.

## BuildSetup ohne Node.js

BuildSetup ohne Parameter und Setup/Addin.Deploy.targets verwenden jetzt den vorhandenen PowerShell-Pruefer. Der optionale Node-Import prueft Node im PATH und meldet eine konkrete Voraussetzung. Der PowerShell-Pruefer ignoriert SMB/Finder-Metadaten wie der Node-Pruefer und der Installer-Export.

In der laufenden Windows-VM wurde VerifyAddin.ps1 gegen Resources/AddIn erfolgreich ausgefuehrt. Der vollstaendige BuildSetup-Durchlauf erzeugte Output/MailNotesAgent-Setup-1.2.2.1.exe erfolgreich. Der erste Durchlauf scheiterte beim Inno-Ressourcenupdate mit EndUpdateResource (110); ein erneuter Durchlauf gelang. Die Ursache des einmaligen Dateizugriffsfehlers ist nicht geklaert. Installation und Update dieses Setups auf dem Test-PC bleiben offen.

## Erneutes Laden von Markdown-Notizen am 12. November

Mac-Commit ffc1ca9 entkoppelt die Vorschau beim Laden vom innerText des versteckten Editors. Der vom Agenten gelieferte Klartext wird direkt an Hervorhebung und Vorschau übergeben. Vor dem Ausblenden wird der Editor auf denselben Klartext normalisiert. In lokaler Mac-Testdatenbank und HTTP-Antwort war der Originaltext vollständig. Ein isolierter DOM-Test prüft dreifaches Laden und Editor/Vorschau-Wechsel. TypeScript, sieben Markdown-Fälle und Produktionsbuild sind bestanden. Das vollständige Paket ist nach Resources/AddIn übernommen und gegen das Mac-Paket geprüft. Der tatsächliche Outlook-Test auf Mac und Windows steht aus.

## Renderdiagnose am 12. November

Der Anwender bestätigt den Fehler trotz aktuellem ffc1ca9-Build; der Rohtext bleibt vollständig. Die versteckte-Editor-Korrektur hat den Fehler damit nicht behoben. Das Diagnosepaket ergänzt bei aktiviertem Debug textfreie Quell-, DOM- und Text-Fingerabdrücke sowie Strukturzahlen unmittelbar nach Rendern und im folgenden Frame. Ein Vergleich der korrekten ersten und falschen späteren Vorschau steht aus. TypeScript und Build erfolgreich. Diagnosepaket vollständig importiert.

## Release-Vorbereitung am 13. November

Release-Notizen und offene Freigabepunkte stehen in Documentation/Release-1.2.2.1.md. Der Vorschaufehler ist auf beiden Plattformen aktuell nicht reproduzierbar, bleibt aber ungeklärt. Native TypeScript-/Production-Prüfung, docs-Export und Paketgleichheit sind bestanden. Paket-Build-ID 632dce351ae14b240148fb72265dec1549b98d8072c03b796f3a5acfb6f875d6. BuildSetup hat das aktuelle Setup erfolgreich neu erzeugt. Prüfsummen liegen in Setup/Output/SHA256-1.2.2.1.txt und den Release-Notizen. Die zuvor in der Delphi-IDE gesetzten Versionswerte werden im Git-Stand gesichert. Finaler Windows-Update-Test dieses Artefakts und macOS-Auslieferungspaket bleiben vor Freigabe offen. Outlook war heute nicht verfügbar.

## Erstes macOS-DMG am 13. November

Resources/MacOS/BuildDmg.sh erstellt ein Apple-Silicon-DMG aus App-Bundle, geprüftem Add-in-Paket und leerer Schema-7-Vorlage. Aufruf mit bash und drei Argumenten: App-Bundle, Add-in-Ordner, Ausgabe.dmg. Enthalten sind Installieren.command, InstallAgentMac.sh, LaunchAgent-Vorlage, Anleitung und vollständige Datei-Prüfsummen. Das zusammengestellte Bundle ist lokal ad hoc signiert, das DMG nicht notarisiert. Es ist für einen lokalen Test vorgesehen.

InstallAgentMac.sh prüft die App-Signatur vor Änderungen, erkennt einen manuell belegten Port und prüft nach dem Start sowohl Version als auch ausführbaren Pfad. Bei fehlgeschlagenem App-Austausch oder Start werden App und LaunchAgent-Datei sowie ein zuvor geladener Autostart wiederhergestellt. Neue TLS-Zertifikate werden bei Bedarf weiterhin mit Benutzerfreigabe eingerichtet. Die App-Rollbacktests ersetzen keinen echten Zertifikats-/Schlüsselbundtest.

Build, hdiutil-Prüfung, schreibgeschütztes Mounten, vollständige SHA-256-Dateiprüfung, codesign --verify --deep --strict und Paketprüfung sind bestanden. Vier isolierte Shell-Tests bestanden: Erstinstallation, fehlgeschlagener Upgrade-Start mit Wiederherstellung, fehlgeschlagene Erstinstallation und belegter Port. App-Kopie und Signaturprüfung echt; TLS, launchctl und curl simuliert. Reale Installation/Autostart/TLS/Outlook stehen aus.

Datei MailNotesAgent-1.2.2.1-macOS-arm64.dmg, SHA-256 a3c5372a2c44e68379d1304e6ac8ca33e0e56717f087bb1a39afce78c1b4c754. Ausgabe im Codex-outputs-Ordner dieses Chats.

## macOS-Testphase ohne Autostart

Auf Wunsch des Anwenders wurde der aktive LaunchAgent auf dem Mac entladen und seine plist außerhalb von Library/LaunchAgents gesichert. Der laufende Agent wurde dabei beendet. InstallAgentMac.sh installiert standardmäßig ohne LaunchAgent und ohne automatischen Start. Ein vorhandener LaunchAgent wird beim Test-Update entfernt. Optional bleibt --autostart verfügbar. Das neue DMG trägt den Zusatz -Test. Zwei zusätzliche isolierte Tests bestätigen Standardinstallation ohne Autostart und Entfernung des bisherigen Dienstes beim Update. Die bisherigen vier Tests mit explizitem --autostart bleiben erfolgreich.

## Wiedervorlage und Erledigt – Entwicklungsstand vom 16. November

Die neue Funktion liegt als eigener Entwicklungsstand vor. Der bestehende Release bleibt vom nächsten Versionsentscheid getrennt.

In der Notiz stehen die Aktionen ↺ und ✓ links neben dem Favoritenherz. Nur benutzte Werte erscheinen in kleiner Schrift über dem Text. Aktionsknopf und Eintrag öffnen dieselbe Datumsauswahl bzw. schalten Erledigt/Offen. Fällige offene Termine haben eine dezente Akzentfarbe. Ein kleiner WVL-Filter mit Zähler zeigt alle gesetzten Wiedervorlagen und lässt sich mit Text, Tags, Personen und Favoriten kombinieren. Fälligkeit wird getrennt durch eine dezente rote Akzentfarbe angezeigt. Der Erledigt-Status ist unabhängig.

Schema 8 ergänzt Note.ReminderUTC, CompletedUTC und ReminderNotifiedUTC. Migrationen von 6 und 7 sowie die leere Vorlage und das SQL-Neuschema sind geprüft. Die Werte werden in derselben Save-Transaktion samt Revision gespeichert. Fehlende JSON-Felder bleiben bei vorhandenen Notizen erhalten. Alte Formularclients bewahren die Felder ebenfalls.

GET /version meldet capabilities.noteWorkflow=true. GET /note enthält reminderUtc und completedUtc als UTC-ISO-Zeit oder leere Zeichenfolge. POST /note akzeptiert diese optionalen Felder auf dem JSON-Pfad mit expectedRevision. Ungültige Zeitangaben führen zu 400 ohne Änderung. GET /reminders/count liefert count für alle gesetzten WVL und dueCount für deren fälligen Anteil. GET /search?reminders=1 zeigt alle gesetzten WVL mit Zeitangabe; GET /search?due=1 bleibt für ausschließlich fällige WVL verfügbar. Beide schließen gelöschte Notizen aus und sind unabhängig von CompletedUTC.

Ein eigener Scheduler prüft nach zehn Sekunden und dann alle 30 Sekunden. Windows verwendet die native Tray-Benachrichtigung, macOS NSUserNotificationCenter. Mehrere gleichzeitig fällige Notizen werden in einer kurzen Systemmeldung zusammengefasst. Der Erledigt-Status beeinflusst weder WVL, Zähler, Fälligkeit noch Benachrichtigungsstatus. Eine Terminänderung reaktiviert die Systemmeldung. Das Umschalten von Erledigt/Offen reaktiviert sie nicht. ReminderNotifiedUTC verhindert wiederholte Meldungen nach einem Agent-Neustart. Die Markierung erfolgt nach dem Aufruf der Benachrichtigungsfunktion in einer Datenbanktransaktion unter der bestehenden Serversperre. Eine Betriebssystem-Unterdrückung durch Fokus-/Mitteilungseinstellungen kann dabei nicht als fehlgeschlagene Zustellung erkannt werden.

Bestanden sind Win64- und OSXARM64-Release-Kompilierung, TypeScript, Production-Build und Paketprüfung. Tests/RunWorkflowTests.cmd prüft echte Agent-Units mit isolierten Schema-6-/Schema-7-Datenbanken, Save/Load, Revisionen, Erledigen/Öffnen, Neustart, einmalige Erinnerung, Fehler beim Benachrichtigungsaufruf sowie Backup/Restore. Tests/RunWorkflowHttpTests.cmd prüft HTTP-Speichern, geladene UTC-Werte, Fälligkeitssuche, Teilupdates und ungültige Termine mit unveränderter Revision. Der HTTP-Test benötigt einen freien Port 48571 und nutzt den Debug-HTTP-Server nur für die Dauer des isolierten Tests.

Ein isolierter Chromium-Test mit tatsächlichem HTML, CSS und den UI-Funktionen prüft beide Klickwege, Datumsauswahl, Entfernen, Erledigt-Umschalter, Akzentfarbe und ausgeblendete Leerwerte sowie das Ausblenden bei altem Agenten. Der neue Agent ist noch nicht als laufende Produktionsinstanz gestartet. Reale Systembenachrichtigungen und die Darstellung in Outlook auf beiden Plattformen sind noch zu prüfen. Dafür zuerst eine Datenbanksicherung erstellen und den neuen Agenten bereitstellen/starten. Das Add-in ist auf dem Mac installiert und vollständig nach Resources/AddIn exportiert; bei altem Agenten bleiben die neuen Aktionen verborgen.


## WVL-Abschluss am 17. November

Nach Wiederherstellung der VM-Verbindung sind die gestern unterbrochenen Builds und die vollständige Paketübernahme abgeschlossen.

Verbindliche Regel: Eine gesetzte Wiedervorlage zählt sofort, auch mit einem zukünftigen Termin. Beim Eintritt der Fälligkeit bleibt der Gesamtzähler gleich und erhält eine dezente rote Akzentfarbe. Verschieben in die Zukunft entfernt die Fälligkeitsfarbe, aber nicht die WVL aus dem Zähler. Entfernen der WVL reduziert den Zähler. Vergangene WVL werden nicht automatisch gelöscht. CompletedUTC ist davon vollständig unabhängig.

Die Agent-Schnittstelle liefert Gesamtzahl und Fälligkeiten getrennt. Der WVL-Filter zeigt alle gesetzten Termine, einschließlich der WVL erledigter Notizen. In der Ergebnisliste steht der Termin klein unter den Maildaten. Ein reguläres Umschalten Erledigt/Offen beeinflusst keine Systemmeldung; ein neu gesetzter Termin kann erneut melden.

Bestanden am 17. November: echte Datenbanktests für Migration von Schema 6 und 7, Save/Load, unabhängigen Erledigt-Status, neue Benachrichtigung trotz erledigter Notiz, keine erneute Meldung allein durch Erledigt-Umschalten, Backup/Restore und Konfliktschutz. HTTP-Tests bestätigen count=1 und dueCount=0 bei zukünftiger WVL sowie das Auffinden derselben auch bei gesetztem CompletedUTC. Der isolierte Zählertest bestätigt 1 neutral → 1 akzentuiert → 1 neutral → 0 und ignoriert veraltete Antworten.

Win64/Release und OSXARM64/Release sind erfolgreich kompiliert. Das vollständige Add-in-Paket wurde in Resources/AddIn übernommen und byteweise über seine Build-ID mit dem Mac-Paket abgeglichen. Source-Commit des Add-ins ist 6136cb4. Live-Agent und Outlook wurden für diesen Abschluss nicht neu gestartet. Für den Praxistest den neuen Agenten über Delphi bereitstellen und starten und danach das Taskpane neu laden. Die neue Zählweise benötigt diese Agent-Aktualisierung; ein reines Add-in-Update reicht hier nicht.


## 17. November 2026 – WVL-Auswahlmenü und erledigte Notizen

Diese Regeln ersetzen die frühere vollständige Unabhängigkeit von WVL und Erledigt:
- Eine erledigte Notiz behält ihren WVL-Termin, dieser ist aber grau/inaktiv. Sie zählt nicht zu offenen WVL und löst keine Systemmeldung aus. Wiederöffnen aktiviert den erhaltenen Termin wieder; die bereits bestätigte Meldung desselben Termins wird nicht wiederholt.
- Der einzelne WVL-Filterknopf öffnet eine Auswahl: Ohne WVL-Filter, Alle offenen WVL, Zukünftig, Fällig, Erledigt mit WVL. Der Zähler bleibt die Gesamtzahl offener WVL. Die aktuelle Auswahl steht klein unter den Filterknöpfen.
- Farben: zukünftige WVL grün, fällige rot, erledigte grau. Filterauswahl nutzt eine neutrale hinterlegte Fläche statt eines blauen Rahmens.
- GET /search?reminders=1&reminderState=active|future|due|completed kombiniert den Zustand weiterhin mit Text, Favoriten, Tags und Personen per AND. Ohne reminderState bleibt reminders=1 die offene Gesamtmenge.
- Eine leere Schnittmenge zeigt ausdrücklich „Keine Treffer für diese Auswahl.“. Der zunächst gemeldete AND-Fehler wurde vom Anwender zurückgenommen.

Ausgeführt: Datenbanktests einschließlich Restore aus Schema 6 und 7; HTTP-Tests der Zustände und ihrer Kombination mit Favoriten/Tags/Personen; TypeScript-Prüfung; isolierter Browser-Test von Menüauswahl, WVL-Aktionen und Erledigen/Wiederöffnen; Release-Kompilierung für Win64 und OSXARM64.
Offen: Prüfung der neuen Menübedienung und nativer Systemmeldungen in Outlook unter macOS und Windows mit neu gestartetem Agenten.


## 17. November 2026 – Version 1.3.0 vorbereitet

Versionsquellen für Agent, Setup, Delphi-Konfigurationen und Outlook-Manifest auf 1.3.0.0 angehoben. Beide macOS-Bundle-Versionsfelder lauten 1.3.0; npm-Paket 1.3.0. Historische Release-Notizen und vorhandene Release-Artefakte behalten ihre ursprünglichen Versionen. Die ausführlichen Windows-Praxistests stehen noch aus; Checkliste: Documentation/Release-1.3.0.md. Kein Release veröffentlicht.


## 18. November 2026 – TLS-Lebensdauer korrigiert; Mac-Backup vorübergehend lokal

Der Mac-Absturz vom 18.11. um 07:20 wurde untersucht. Ein isolierter Lasttest reproduzierte eine Zugriffsverletzung in TComponent.RemoveFreeNotifications beim Stoppen des HTTP-Servers. Die TLS-Komponente teilte einen fIOHandler zwischen Listenern und registrierte Verbindungshandler am gemeinsamen Server für unsynchronisierte FreeNotifications.

Die Korrektur liegt in Compatibility/IndySecOpenSSL/IdSecOpenSSL.pas. Diese Unit hat in den Projektpfaden Vorrang; die übrige Bibliothek und Header kommen weiterhin aus C:\Delphi-Projekte\Komponenten\IndySecOpenSSL\src. Die globale Installation und die ignorierte ältere ThirdParty-Kopie wurden nicht verändert. Mac-Release-Builds erzeugen nun eine separate Adresskarte. Fehler vor der eigentlichen HTTP-Verarbeitung werden zusätzlich protokolliert, normale Graceful-Disconnects ausgenommen.

Ausgeführt: Release-Builds Win64 und OSXARM64; Datenbank-/Restoretests aus Schema 6 und 7; HTTP-Workflowtests einschließlich WVL-Menüzuständen und AND-Filtern. Der HTTP-Test verwendet nun Port 48580 nur mit MAILNOTES_HTTP_TEST, prüft seinen eigenen Datenpfad und eine sprachunabhängige Portbelegung. Zuvor übersah die Suche nach LISTENING den deutschen Status ABHÖREN und kollidierte mit dem automatisch gestarteten Windows-Agenten. Produktionsport bleibt 48571.

Nach TLS-Korrektur: 22.985 + 22.125 + 44.270 = 89.380 isolierte Mac-HTTPS-Anfragen, keine Clientfehler, jeweils sauberer Shutdown; erster Lauf gemischt IPv4/IPv6. Diese Tests belegen den reproduzierten Fehler, ersetzen aber keinen nächtlichen Dauerlauf für den ursprünglichen Absturz.

Der korrigierte Mac-Agent 1.3.0.0 ist bereitgestellt und gestartet. Mac-Bundle 1.3.0, UUID 72F11C10-C6DD-3049-88C3-E5A98AAB8E43. HTTPS mit TLS 1.2 und 1.3 und WVL-Abfrage wurden direkt an diesem Agenten geprüft. Die vorige App liegt als MailNotesAgent.app.before-tls-fix-20261118 neben der PAServer-App. Autostart bleibt aus; kein neuer Installer/Release veröffentlicht.

Zusatzbefund: Der erste Start blockierte beim direkten SQLite-Backup ins pCloud-Ziel, während FDatabaseLock gehalten wurde. Nach ausdrücklicher Zustimmung des Anwenders wurde nur Backup.Directory in der Mac-INI vorübergehend nach /Users/gerd/Library/Application Support/MailNotes/Backups umgestellt. Erstes automatisches Backup erstellt und geprüft: integrity_check=ok, 117 Notizen. HTTP/WVL antworten danach weiter. Die vorherige INI ist gesichert; bestehende pCloud-Backups bleiben erhalten. Neue Sicherungen liegen bis zur Klärung nur lokal.

Offen: Dauerlauf über Nacht; ausführliche Windows-Praxistests; pCloud-Verfügbarkeit/Rückumstellung. Ein späterer Backup-Umbau sollte zunächst lokal sichern und erst außerhalb der DB-Sperre ins externe Ziel veröffentlichen. Vollständige Diagnoseartefakte: /Users/gerd/Documents/Codex/2026-11-18/MailNotes-Absturz/Befund.md.

Eine durch den unterbrochenen SMB-Schreibzugriff leere Projektdatei wurde vor dem Patch aus der unmittelbar zuvor erstellten Sicherung wiederhergestellt und als XML geprüft. Für weitere IDE-Builds das extern geänderte Projekt neu laden, damit die Compatibility-Unit sicher verwendet wird.


### WVL-Filteranzeige kompakter (18.11.)

Der Filterknopf folgt der gewählten Ansicht: Zukünftig grüner Pfeil, Fällig roter Pfeil, Erledigt grauer Haken, sonst grauer Pfeil. Der globale Zähler bleibt unverändert; ohne Auswahl kann seine Zahl weiterhin fällige WVL rot signalisieren. Bei aktivem WVL-Filter entfällt die zusätzliche Fälligkeitszeile; ohne WVL-Filter ist sie auf „↺ N fällig“ verkürzt. Leere Auswahl: „Keine Treffer.“. TypeScript, Production-Build und isolierte DOM/CSS-Prüfung bestanden. Pakete auf Mac, VM und im Mac-App-Bundle identisch aktualisiert.


### Erster Klick auf WVL während des Ladens (18.11.)

Das Add-in merkt den Dialogwunsch beim Laden für die konkrete Mail vor und öffnet ihn nach der vollständigen Datenübernahme. Der WVL-Aktionsknopf kann während eines laufenden gültigen Ladevorgangs geklickt werden; doppelte Klicks öffnen nur einen Dialog. Andere Mail bzw. Ladefehler öffnen keinen veralteten Dialog. Wiederholtes Laden derselben Mail erhält den vorgemerkten Wunsch. Die Diagnose protokolliert „reminder dialog requested“ mit dem Ladezustand, ohne Mailinhalt/ID. Ein isolierter Browser-Test mit den echten Lade- und Dialogfunktionen sowie verzögertem Abruf bestand. Outlook-Praxistest des vom Anwender beschriebenen ersten Klicks noch offen.


### Enter im WVL-Dialog / Klickdiagnose (18.11.)

Speichern ist nun der Submit-Button eines Formulars. Enter im Datum-/Zeitfeld übernimmt den Termin; native Segmente werden vor Submit per Blur bestätigt. Validierung, Schutz vor doppeltem Speichern und Warten auf Speicherbestätigung bleiben erhalten. Abbrechen/Entfernen sind weiterhin type=button. Browser-Prüfungen zu gültigem/ungültigem Datum, Mehrfach-Enter, IME, Abbrechen sowie verzögertem Laden bestanden.

Der erste Klick in Outlook wurde vom Anwender weiterhin als fehlerhaft gemeldet und ist offen. Die bisherige Zusatzdiagnose war durch ENABLE_LOGGING=false ebenfalls abgeschaltet. Inhaltsfreie Workflow-Diagnosen dürfen nun gezielt bei aktivem INI-Debug-Schalter protokolliert werden, ohne das allgemeine Produktionslogging einzuschalten. Pointerdown/Click auf WVL-Aktion/-Eintrag sowie Dialoganforderung und erfolgreiches Öffnen werden erfasst. Der Schaltertest (Debug ein/aus bei Produktionslogging aus) bestand. Der nächste Outlook-Praxistest muss die tatsächlichen Ereignisse liefern.


### Verlorener erster Aktivierungsklick (18.11.)

Die reale Klickdiagnose zeigt am 18.11. um 11:48:56 nur pointerdown auf note-reminder-entry, loading=false, disabled=false, focused=false. Erst der zweite Versuch um 11:49:00 liefert pointerdown und click bei focused=true; der Dialog öffnet danach. Der Anwender berichtet denselben Effekt am WVL-Filter direkt nach dem Anpinnen. Die vorherige Lade-Vormerkung adressierte diesen Fokusfall nicht.

Neu: src/taskpane/focusClickRecovery.ts im Add-in. Nur ein primärer Mausdruck in der zunächst unfokussierten Taskpane wird beobachtet. Nach pointerup/mouseup bekommt der normale click Vorrang; nur wenn er fehlt, wird die Knopfaktion ergänzt. Ein verspäteter nativer Klick derselben Aktivierung wird unterdrückt, neue physische Klicks und Tastaturklicks bleiben eigenständig. Ziehen, pointercancel, deaktivierte/entfernte Knöpfe lösen keine Ersatzaktion aus. WVL-/Filterdiagnose erfasst jetzt auch pointerup/mouseup.

Prüfung: npm run test:focus-click (isolierter Chrome, MAILNOTES_TEST_CHROME optional) bestanden, ebenso TypeScript und Production-Build. Der Test ist im Projekt unter scripts/test-focus-click-recovery.cjs gespeichert. Mac-Livepaket, VM-Ressourcen und signiertes Mac-App-Paket aktualisiert. Outlook vollständig neu starten, damit die neuen Handler installiert werden. Native Outlook-Praxisprüfung nach dem Neustart steht noch aus.


### Dateiverknüpfungen über natives Ablagefenster (20.11.2026)

Vor Beginn gesicherte Git-Stände: Add-in f86fdba, Agent 09dddd8. Neue Arbeit noch nicht gepusht.

Das Plus unter Links bietet Link einfügen sowie Dateien verknüpfen. Ein natives Fenster des Agenten nimmt mehrere Dateien per Finder-/Explorer-Drop oder Dateiauswahl entgegen. uFileLinkWindow verwendet Win32 WM_DROPFILES/GetOpenFileName bzw. Cocoa NSView/NSOpenPanel mit modernen Datei-URLs und Legacy-Pasteboard-Unterstützung. Die unveränderliche Auswahlzuordnung enthält MailNotesID, Note.ID und die Datenbankgeneration. Ein Mailwechsel im Add-in lenkt die Auswahl nicht um. Es werden keine Dateien kopiert und keine Dateinamen/Pfade protokolliert.

Schema 9 ergänzt NoteFileLink separat vom Text/Bild-Autosave (FK auf Note.ID, eindeutiger Pfad pro Plattform/Notiz). Öffnen und Entfernen sind an gespeicherte Link-ID + MailNotesID gebunden. Wiederherstellung, Datenbankwechsel oder Löschen einer Notiz invalidieren alte Auswahlen. Notizlöschen entfernt Zuordnungen, nie die Dateien. Pro Plattform fremde Pfade bleiben sichtbar, werden aber nicht geöffnet. Die Dateiprüfung läuft außerhalb der gemeinsamen Datenbanksperre; das Add-in begrenzt parallele Prüfungen auf vier und wartet höchstens acht Sekunden je Anfrage. Fehlende/nicht erreichbare Dateien werden markiert, nicht automatisch entfernt.

Neue Schnittstellen: GET /filelinks, GET /filelinks/check, POST /filelinks/window, GET /filelinks/session, POST /filelinks/open, DELETE /filelinks. Eigene Herkunft bzw. erlaubte Entwicklungsherkunft und expliziter X-MailNotes-FileLinks: 1-Header. /version meldet capabilities.fileLinks=true. Add-in mit älterem Agenten zeigt einen Aktualisierungshinweis.

Ausgeführt und bestanden: Windows- und OSXARM64-Release-Build; WorkflowTests mit Schema 6, 7, 8 (Migration, Unicode/Duplikate, falsche Notiz, kein Textrevisionskonflikt, Backup/Restore, Löschen/Neuanlage); WorkflowHttpTests auf isoliertem Port 48580 (Custom-Header/Herkunft, vorhandene/entfernte Datei, Beibehalten der Verknüpfung); native FileLinkWindowTests unter Windows und macOS (Fenstererzeugung, Mac-Hauptthreadanzeige, feste Auswahlzuordnung, Duplikate, Abschluss/Abbruch); TypeScript, Production-Build, npm run test:file-links (Mailwechsel, veraltete Antworten, sichere Dateinamen) und test:focus-click.

Bereitgestellt: vollständiges Add-in im Mac-Liveordner und Resources/AddIn; neu gebautes Mac-Executable plus Add-in in signiertem Mac-App-Paket am üblichen PAServer-Pfad. Der laufende Agent wurde nicht beendet. Erst nach Agent-Neustart steht die Funktion zur Verfügung. Keine neuen Installer/DMGs und kein Release gebaut.

Sicherheitskopie vor Schemaänderung: /Users/gerd/Documents/Codex/2026-11-20/MailNotes-before-file-links-074941.sqlite (Schema 8, integrity_check ok). Vorheriges Mac-App-Paket bleibt als MailNotesAgent.app.before-filelinks-c087fd7d erhalten. Paketprotokoll: /Users/gerd/Documents/Codex/2026-11-20/filelinks-package.json.

Noch offen: echter Finder-/Explorer-Drop in Outlook, native Dateiauswahl mit mehreren Dateien, Doppelfenster/Mailwechsel während Auswahl und reales Öffnen in zugeordneter Anwendung; verschieben/löschen und erneut aufrufen; Windows-Praxistest mit neu gebauter EXE. Kein automatisches Nachverfolgen von Move/Delete/Rename. Die Zuordnungen gehen ins DB-Backup, die verknüpften Dateien selbst nicht.


Nachtrag Abschlusscheck 20.11.: Beim abschließenden API-Aufruf lief keine Agent-Instanz mehr; kein neuer MailNotes-Absturzbericht vorhanden. Deshalb die bereitgestellte neue Fassung gestartet (PID 47217). /version bestätigt fileLinks=true, /reminders/count antwortet, Live-Datenbank nun Schema 9 und PRAGMA integrity_check=ok. Startprotokoll /Users/gerd/Documents/Codex/2026-11-20/filelinks-agent-start.log ohne Fehlermeldung. Der neue Mac-Agent läuft bereits; zum Praxistest nur Taskpane/Outlook neu laden.


### Ablagefenster bleibt offen und zeigt erfasste Dateien (20.11.2026)

Anwender bestätigt den echten Finder-Drop der ersten Fassung. Auf Wunsch bleibt das Fenster jetzt bis Fertig/Schließen geöffnet. Mehrere Drops bzw. Auswahlen aus verschiedenen Ordnern werden fortlaufend verknüpft. Bereits gespeicherte Dateien dieser Notiz erscheinen beim Öffnen; neue Einträge zeigen Wird verknüpft und nach API-Bestätigung Verknüpft. Dateiname und Ordner sind sichtbar, Duplikate werden erkannt (Windows ohne Beachtung der Groß-/Kleinschreibung). Eine Ablage während des vorigen Speicherns bleibt in der Warteschlange erhalten. Schließen verwirft keine ausstehenden Dateien.

Optik: heller Hintergrund, große abgerundete gestrichelte Ablagefläche mit Kontur-Pfeil, klarer Titel und Mailbetreff, Dateiliste und zurückhaltender Fertig-Knopf. Cocoa mit hervorgehobener Ablagefläche beim Ziehen und scrollbarer Dateiliste; Windows mit nativer Dateitabelle. Keine Schemaänderung (bleibt 9).

Session-Antwort enthält jetzt revision und message; sie bleibt nach einem bestätigten Paket waiting/ready, bis der Benutzer schließt. Finish quittiert nur das tatsächlich gespeicherte Paket; zusätzliche Dateien gehen dabei nicht verloren. Add-in aktualisiert Links bei jeder bestätigten Revision und hält die ursprüngliche Mailbindung. Erneutes Öffnen derselben aktiven Auswahl holt das Fenster nach vorne.

Bestanden: Win64- und OSXARM64-Release-Build; native Fenstertests Windows/macOS mit bestehenden Dateien, mehreren Ordnern, Duplikaten, Ablage während Speicherung, offen bleibender Session, Revisionsständen, Schließen bei ausstehendem Paket und sichtbarem Speicherfehler; npm run test:file-links einschließlich mehrerer Speicherbestätigungen; TypeScript und Production-Build; bestehender Workflow-HTTP-Test auf isoliertem Port. Die automatische Bildschirmprüfung über Computer Use hing; keine abschließende visuelle Sichtprüfung behaupten. Echte Optik und wiederholte Finder-/Explorer-Drops bleiben zur Anwenderprüfung.

Bereitgestellt: Add-in Mac live und VM Resources/AddIn, neue Windows-EXE im Buildordner, neues signiertes Mac-App-Paket am üblichen PAServer-Pfad. Build-ID 747daaabd1c6db9b095a0d8ff43e096428288bbfc7526ae6bdfdc5d8353854e3. Der vorhandene Mac-Agent wurde nicht beendet; Agent neu starten und Taskpane neu laden. Vorheriges App-Paket als MailNotesAgent.app.before-window-v2-747daaab gesichert. Paketprotokoll /Users/gerd/Documents/Codex/2026-11-20/window-v2-package.json.

Windows-Freigabe war im Finder nicht gemountet. Zugriff über prlctl und die bestehende Windows-Sicht auf \\Mac\Home erfolgreich; der Anwender muss nichts mounten. Während des Abschlusses war die VM angehalten; fortgesetzt und finale Synchronisierung sowie HTTP-Test abgeschlossen.



### Kettensymbol für Dateiverknüpfungen (20.11.)

Schraffiertes Unicode-Kästchen auf Anwenderwunsch ersetzt: natives macOS-SF-Symbol link in secondaryLabelColor im Agent-Fenster; Kontur-SVG im Add-in auf beiden Plattformen. Mac-Release-Build, nativer Mac-Fenstertest einschließlich Symbolerzeugung, TypeScript, Browser-Dateilinktests und Production-Build bestanden. Mac-Live-Add-in, VM-Add-in und signiertes Mac-App-Paket aktualisiert. Für das native Symbol Agent neu starten; Add-in neu laden. Laufender Agent nicht beendet.


### Privater Test-Release 1.3.1.0 (20.11.2026)

Windows-Agent/Setup/API/Outlook-Manifest 1.3.1.0, npm 1.3.1, macOS CFBundleVersion und CFBundleShortVersionString 1.3.1. Alle Delphi-VerInfo-Konfigurationen angeglichen; es waren noch ältere Einzelwerte vorhanden. Bei bereits geöffnetem Delphi-Projekt vor weiterem Bauen die extern geänderte Projektdatei neu laden.

Beide Repositorys gepusht. Add-in-Commit ef32a76affc476b4365f9309eb9fe240a4ae4b07, Agent-Quellstand für den Release 3a3089d7da86e3c24347d7895c93e1f0c1213415. GitHub-Draft (draft=true, prerelease=true, nicht veröffentlicht): https://github.com/Blondie-61/MailNotesAgent/releases/tag/untagged-06c74edfaa68bfd62626

Angehängt: MailNotesAgent-Setup-1.3.1.0.exe, MailNotesAgent-1.3.1-macOS-arm64.dmg, MailNotes-AddIn-1.3.1.0.zip, Release-Notes-1.3.1.md und SHA256SUMS.txt. Lokale Kopien: /Users/gerd/Documents/Codex/Releases/1.3.1. Versionsprüfung der Windows-EXE, beide Agent-Builds, Add-in-TypeScript/Browserprüfungen/Produktionsbuild, Datenbanktests Schema 6/7/8 und DMG-Inhaltsprüfung (Version, Signatur, Add-in, sämtliche inneren Prüfsummen) erfolgreich. Windows-Setup mit vollständigem Add-in-Paket gebaut. Installation/Update auf den Testsystemen bleibt zur Praxisprüfung offen. Mac-App am Entwicklungs-PAServer-Pfad aktualisiert; laufende Instanz wurde nicht beendet. Kein Release veröffentlicht und kein Autostart aktiviert.


### Klickbarer Fälligkeitshinweis (30.11.2026)

Der rote Hinweis „N fällig“ ist jetzt eine per Maus und Tastatur bedienbare Schaltfläche. Klick leert Textsuche, Favoriten-, Tag-, Personen- und WVL-Filter, schließt Filterpanels und wählt anschließend ausschließlich den Zustand due. Menüauswahl, Filterknopf und Zusammenfassung bleiben synchron. Normale Menüauswahl behält die AND-Verknüpfung anderer Filter. An dieser konkreten Hinweisstelle erscheint aktuell nur die globale Fälligkeitszahl; andere Filterzusammenfassungen sind separate Elemente.

Geprüft: TypeScript, Production-Build, npm run test:due-shortcut (echte Such-URL, vollständiger Reset, Menüzustand, Count-Änderung ohne Verlust des Klickhandlers, gestoppter Debounce, veraltete Suchantwort, normale Filterkombination, Ausblenden bei null). Add-in live auf Mac, VM Resources/AddIn und signiertes Mac-Agent-App-Paket aktualisiert; keine Änderung des Agent-Executables/DB-Schemas, kein Agent-Build erforderlich. Taskpane neu laden. GitHub-Draft 1.3.1.0 und dessen Testpakete nicht geändert.


### Zähler passend zum gewählten WVL-Zustand (30.11.2026)

Der WVL-Zähler zählt jetzt Fällig/Zukünftig/Erledigt entsprechend der Auswahl; ohne WVL-Filter und bei Alle offenen WVL zeigt er weiterhin alle offenen WVL. Andere Suchfilter grenzen die Ergebnisliste weiterhin zusätzlich ein; der WVL-Zähler bleibt die globale Zahl für diesen WVL-Zustand. Tooltip, ARIA-Beschriftung und Farben passen zur Zahl. Menüwechsel übernimmt gecachte Zahlen sofort; Aktualisierung und Fälligkeitsübergang ziehen die Zahl nach.

GET /reminders/count enthält rückwärtskompatibel count und dueCount sowie zusätzlich futureCount und completedCount. TDatabase.ReminderCounts ermittelt alle vier Werte in einer SELECT-Abfrage mit einem gemeinsamen UTC-Zeitpunkt. Damit sind offene = fällige + zukünftige; erledigte zählen nur Notizen mit WVL und CompletedUTC, passend zur vorhandenen Erledigt-Suche. Keine Schemaänderung. Für ältere Agenten wird future aus count-dueCount berechnet; bei Erledigt erscheint ein Strich mit Aktualisierungshinweis statt einer falschen Zahl.

Geprüft: TypeScript, npm run test:due-shortcut (alle Zustände, Fälligkeitswechsel, Nullwerte, ältere Agenten plus vorherige Shortcut-Tests), Production-Build, Win64-/OSXARM64-Build, WorkflowTests mit Schema 6/7/8 und HTTP-Test inkl. neuer Zahlenfelder. Neue Windows-EXE im üblichen Buildordner, Mac-App am PAServer-Pfad mit neuer Binary und vollständigem Add-in signiert bereitgestellt; Mac-Live-Add-in und VM-Resources ebenfalls aktualisiert. Laufender Agent nicht beendet: Agent neu starten und Taskpane neu laden. Installer/DMG/GitHub-Draft nicht neu gebaut oder geändert. Paketprotokoll /Users/gerd/Documents/Codex/2026-11-30/reminder-counts-package.json.


### WVL-Zahlen direkt im Auswahlmenü (30.11.2026)

Alle offenen WVL, Zukünftig, Fällig und Erledigt zeigen ihre jeweilige globale WVL-Zahl dezent in Klammern direkt hinter dem Text. Ohne Filter bleibt ohne Zahl. Die vorhandene Zählerschnittstelle wird wiederverwendet, Menüwerte werden bei jeder Zähleraktualisierung und Filterauswahl nachgezogen. Die Zusammenfassung darunter enthält weiterhin nur Symbol und Bezeichnung. Alte Agenten zeigen bei unbekannter Erledigt-Zahl einen Strich mit Aktualisierungshinweis. Icons und Text/Zahlen haben getrennte CSS-Regeln, damit die neuen Texte nicht auf die frühere feste Icon-Breite begrenzt werden.

TypeScript, Production-Build und npm run test:due-shortcut bestanden, erweitert um alle Menüwerte, dynamische Aktualisierung/Fälligkeitswechsel, Ohne-Filter-Ausnahme, alten Agenten und Zusammenfassung ohne doppelte Zahl. Mac-Live-Add-in, VM-Paket und signiertes Mac-Agent-Quellpaket aktualisiert. Nur Taskpane neu laden; für diese Ergänzung kein weiterer Agent-Build/Neustart erforderlich. Die zuvor bereitgestellte Agent-Zählerschnittstelle wird für die Erledigt-Zahl weiterhin benötigt. GitHub-Release unverändert.


### Autocomplete beim ersten/schnellen Tab und Enter (30.11.2026)

Anwenderfolge #sof[TAB]@ste[TAB]#sof[TAB] ließ das erste Kürzel unvervollständigt. Im isolierten echten DOM-Editor mit verzögertem Abruf reproduziert: TAB vor der 60-ms-Aktualisierung bzw. vor dem ersten /tags-/persons-Ergebnis terminierte nur das rohe Kürzel. Eine bereits sichtbare, aber alte Vorschlagsliste konnte ebenfalls die Auswahl für einen neuen Präfix verschlucken.

Neu: Vorschläge beim Editorfokus vorladen, parallele Abrufe je Typ teilen und generationensicher cachen; Gesamtabruf nach sechs Sekunden abbrechen. Tab/Enter prüft den aktuellen Präfix gegen die vorhandenen Daten. Ist der Abruf noch offen, wird nur das bestätigte Token vorübergehend im DOM verankert und nachgeladen vervollständigt, während weiteres Tippen möglich bleibt. DOM-Neuaufbau für Personen wartet bis zum Abschluss der ausstehenden Tokens. Geänderte/gelöschte Tokens und Mailwechsel erhalten keine späte Ersetzung. Cursor und angrenzender Text bleiben erhalten. Fehler behalten den Rohtext; Enter ohne passenden Vorschlag behält einen Zeilenumbruch. IME/Shift-Tab/Steuertasten werden nicht abgefangen. Kontext und Ersetzungsrange verwenden dieselbe DOM-Abbildung inklusive BR/DIV/P-Zeilenumbrüchen; Personen-Hervorhebung erhält passende Caret-Offsets.

Geprüft: TypeScript, Production-Build und npm run test:autocomplete mit kaltem Cache, unverzüglich hintereinander eingegebener Anwenderfolge, geteilten Abrufen, alter Liste, Pfeilauswahl, Enter, mehrzeiligem Personen-/Tagging, Cursor-Fortsetzung, Mailwechsel, selbst editiertem ausstehendem Token, fehlgeschlagenem Abruf, Shift-Tab und IME. Das ist ein isolierter Chromium-Test; erneute echte Outlook-/WebKit-Praxisprüfung durch Anwender noch offen. Mac-Live-Add-in, VM Resources/AddIn und signiertes Mac-Agent-App-Paket aktualisiert. Keine Änderung am Agent-Executable/Schema, kein neuer Agent-Build erforderlich. Taskpane neu laden. Der lokale Agent-Endpunkt war beim Abschlusscheck nicht erreichbar; für die Praxisprüfung muss der Agent laufen. GitHub-Draft/Installer unverändert.


### Personen-/Tag-Hinterlegung auch nach Fokuswechsel (30.11.2026)

Personen bleiben in der Markdown-Vorschau genauso blau hinterlegt wie im Editor. Hashtags werden in beiden Ansichten dezent grau (#f2f2f4, Text #55555a) markiert, passend zu den Tags darunter. Ein gemeinsamer sicherer DOM-Text-Renderer erzeugt Personen- und Tag-Spans, ohne gespeicherten Klartext zu verändern. Markdown-Code und Linkziele werden in der Vorschau nicht zusätzlich markiert. Neue Tag-Spans werden nach kurzer Tipp-Pause abgeglichen und bestehende native Texteingabe kann sie erweitern; nur veränderte Token-Grenzen benötigen einen Neuaufbau. Personen-Metadaten werden bei unveränderter Span-Struktur direkt nachgezogen.

Beim Fokuswechsel während ausstehender Autocomplete-Ergänzungen bleibt die interne DOM-Verankerung erhalten, damit die Ergänzung auch bei sichtbarer Vorschau abschließt. Versteckte Editoren werden zeilenumbruchsicher ausgelesen.

Geprüft: TypeScript, Production-Build, npm run test:highlights (identische Hintergrundfarben, wiederholte Fokuswechsel, unveränderter Rohtext, Unicode/Live-Tags, Markdown-Fettdruck, Code/Links, sichere Textausgabe) und test:autocomplete inklusive kalter Tab-Folge und Fokuswechsel bei ausstehender mehrzeiliger Ergänzung. Mac-Live-Add-in, VM Resources/AddIn und signiertes Mac-App-Paket aktualisiert. Keine Agent-/Schemaänderung; Taskpane neu laden. Echte Outlook-Sichtprüfung durch Anwender bleibt offen; Release/Installer unverändert.

## Optionale Notizversionierung – 3. Dezember 2026

Implementiert für Windows und macOS, Schema 10 (Migration beim Öffnen, auch nach Restore).
Opt-in unter „i“, neben den bisherigen Einstellungen. Standard:

```ini
[Versioning]
Enabled=0
MaxVersionsPerNote=50
RetentionDays=365
```

- `-1` hebt die jeweilige Grenze auf. Anzahl und Alter gelten gemeinsam; mindestens der jüngste historische Rückfallstand bleibt erhalten. Bei ausgeschalteter Aufzeichnung findet keine Bereinigung statt.
- Autosaves einer Bearbeitung werden zusammengefasst. Beim Verlassen/Schließen entsteht bei tatsächlicher Änderung ein früherer Stand; Netto-null-Änderungen erzeugen keinen Stand. Vorläufige Stände sichern offene Bearbeitungen, auch bei unerwartetem Schließen. Verspätete Saves und Close-Aufrufe werden derselben Sitzung zugeordnet.
- Verlauf im Notizkopf, Auswahl und schreibgeschützte Vorschau; Wiederherstellen mit Revisionsprüfung. Inhalt, Links, Bilder und Dateiverknüpfungen werden wiederhergestellt. Aktuelle Wiedervorlage, Erledigt-Status und Favorit bleiben erhalten. Auch weich gelöschte Notizen können über ihre MailNotes-ID wiederhergestellt werden.
- Gemeinsamer Bildspeicher für historische BLOBs; Transaktion für Restore einschließlich Rückfallstand. Papierkorb-/Löschpfad sichert vor dem Entfernen der Live-Bilder.
- HTTP: `GET/POST /versioning`, `POST /note/versions/begin|touch|close`, `GET /note/versions`, `GET /note/versions/item`, `GET /note/versions/image`, `POST /note/versions/restore`. Capability: `noteVersions:true`.

### Ausgeführte Prüfungen

Windows: VersioningTests mit Schema 6/7/8/9/10; WorkflowTests (6/7/8); WorkflowHttpTests einschließlich Konfiguration, Sitzungen, Verlauf und Restore. Erfolgreich.
Mac ARM64: native VersioningTests mit Schema 6/7/8/9/10 in eigenen temporären Datenverzeichnissen. Erfolgreich.
Abgedeckt: Opt-in, viele Autosaves/ein Stand, verspätete Saves/Netto-null, BLOB-Deduplizierung, Dateilinks, Restore und Revisionskonflikt, Upload-Rollback, Anzahl/Alter/unbegrenzt, Bereinigung, Backup/Restore, gelöschte Notiz und SQLite-Integrität.
Add-in: test:versions, test:office-markdown, TypeScript und Production-Build erfolgreich. Windows- und Mac-Agent kompiliert. Vollständiges letztes Add-in-Paket in VM Resources/AddIn synchronisiert.

### Bereitstellung und offene Prüfung

Neue separat bereitgestellte Mac-App:
`/Users/gerd/Documents/Codex/2026-12-03-Versioning/MailNotesAgent.app`
Lokal signiert und Signatur geprüft. Windows-EXE unter `Native/MailNotesAgent.exe` im gleichen Arbeitsordner sowie im VM-Buildverzeichnis.
Laufender Mac-Agent und echte Datenbank/INI wurden nicht verändert. Für die Aktivierung bisherigen Agent regulär beenden, neue App starten, Taskpane neu laden und Versionierung unter „i“ einschalten. Autostart bleibt unverändert.
Noch offen: manuelle Outlook-Prüfung auf beiden Plattformen (Mailwechsel, Taskpane schließen, Verlauf ansehen und wiederherstellen) und Dauerbetrieb mit aktivierter Aufzeichnung. Kein Push oder Release für diese Änderung ausgeführt.

### Ergänzung: Versionsnummer im Notizkopf (3. Dezember)

Schema 11 ergänzt `NoteHistoryNumber` für einen von der Aufbewahrung unabhängigen Zähler. Automatische Migration 10 → 11; neue leere Vorlage auf 11. `GET /note/versions/current?mailNotesId=…` liefert `number`, `finalizedUtc`, `pending`.
Im Titel klein und grau: „Version 4 · 1.1.2026, 16:00 Uhr“. Bei der ersten Änderung nächste Nummer ohne Datum; Abschluss setzt den Zeitpunkt. Nur bei eingeschalteter Versionierung sichtbar. Kein Hochzählen pro Autosave; keine Änderung durch Bereinigung. Netto-null inklusive verspätetem Save nimmt den vorläufigen Zählschritt zurück. Wiederholte Schließen-Aufrufe bleiben idempotent, auch nach einer weiteren Bearbeitung.
Vorhandene Stände ohne Nummer beginnen beim ersten Zugriff mit der Anzahl noch vorhandener historischer Stände plus eins; die früher bereits gelöschten Stände lassen sich rückwirkend nicht zählen. Ab diesem Zeitpunkt ist der Zähler dauerhaft unabhängig von der Bereinigung.
Erweiterte Windows-Tests mit Schema 6–10 und HTTP-Regression erfolgreich. Add-in-Test prüft abgeschlossene Nummer mit Datum sowie nächste Nummer ohne Datum bei erster/mehrfacher Änderung. TypeScript und Production-Build erfolgreich.

Abschließende native Mac-Prüfung der Ergänzung: Schema 6/7/8/9/10 sowie neue Schema-11-Vorlage bestanden, einschließlich Zähler, Netto-null, verspäteter/doppelter Close-Aufrufe und Nummern nach Bereinigung. Aktuelle Test-App mit Versionsanzeige separat unter:
`/Users/gerd/Documents/Codex/2026-12-03-Versioning/Mit-Versionsanzeige/MailNotesAgent.app`
Lokal signiert und geprüft. Die zuvor bereitgestellte App bleibt unverändert. Neuester Windows-Agent liegt im VM-Build und in `Native/MailNotesAgent.exe`. Keine laufende Instanz beendet. Manuelle Outlook-Prüfung steht noch aus.

### Mac-Netzwerkberechtigung: verständlicher Text

`NSNetworkVolumesUsageDescription` in beiden Mac-VerInfo_Keys der Main/MailNotesAgent.dproj ersetzt (Projekt-XML geprüft):
„MailNotes benötigt Zugriff auf Netzwerklaufwerke, um dort konfigurierte Datenbanksicherungen zu erstellen und verknüpfte Dateien zu prüfen und zu öffnen.“
Separates aktualisiertes Paket mit demselben Agent-Build und Versionsanzeige unter `Mit-Berechtigungstext/MailNotesAgent.app`. Info.plist und Add-in validiert, Paket lokal neu signiert. Laufende App unverändert. Kein neuer Delphi-Binärbuild nötig: ausschließlich App-Metadaten geändert. Systemdialog nicht künstlich durch Zurücksetzen vorhandener Freigaben ausgelöst.

### Formatierte historische Vorschau und Versionsbeschriftung

Versionsvorschau nutzt denselben DOM-basierten Markdown-Renderer wie die normale Notiz (keine HTML-Auswertung). Formatierung, Farben, Listen, Aufgaben und Tag-/Personenhervorhebung identisch; historische Aufgaben sind nicht interaktiv. Bilder werden ausschließlich aus dem ausgewählten historischen Snapshot geladen, nicht aus der aktuellen Notiz. Gespeicherte Datei-/Weblinks stehen darunter. Papierkorb-SVG 22 statt 20 px, weiterhin grau mit unveränderter Einblendung.
Schema 12 ergänzt NoteHistoryVersionInfo zur dauerhaften Zuordnung von Nummer und ursprünglichem Abschlusszeitpunkt zu einem historischen Stand. Migration von 11 sowie neue leere Vorlage auf 12. Bekannte bestehende Nummern werden anhand der gespeicherten Zustands-Hashes übernommen. Rückwirkend nicht eindeutig bestimmbare alte Stände werden ehrlich als „Früherer Stand“ mit Datum angezeigt. Neue historische Stände heißen z.B. „Version 3 · 2.12.2026, 15:15 Uhr“. Die Metadaten bleiben beim Bereinigen anderer Stände stabil.
Add-in-Tests einschließlich realem gemeinsamen Renderer, historischer Bildquelle, schreibgeschützten Aufgaben, sicherer Textdarstellung und nummerierter Auswahl bestanden. Gesamte Office/MicrosoftAjax-Markdown-Regression, TypeScript und Production-Build bestanden.

Abschluss dieses Schritts: Windows-VersioningTests (Schema 6–10) und WorkflowHttpTests erfolgreich; native Mac-VersioningTests (Schema 6–11 und neue Schema-12-Vorlage) erfolgreich, einschließlich originaler historischer Nummer/Zeit und Nummer nach Bereinigung. Windows/Mac-Release-Builds erfolgreich. Neues vollständiges, lokal signiertes und geprüftes Paket nun unter:
`/Users/gerd/Documents/Codex/2026-12-03-Versioning/Aktuell/MailNotesAgent.app`
Enthält auch kompakten Notizkopf und deutschen Netzwerk-Berechtigungstext. Add-in lokal installiert sowie vollständiges Paket zur VM synchronisiert. Die Windows-EXE in Native und im VM-Build ist aktuell. Bisher laufender Agent wurde nicht beendet, echte DB/INI unverändert. Für dauerhaft nummerierte historische Stände neue App starten und Taskpane neu laden. Manueller Outlook-Test der formatierten historischen Vorschau noch offen. Alte Staging-Apps aus vorherigen Schritten nicht als neueste verwenden.

## Release 1.4.0.0 – 3. Dezember 2026

Auf ausdrücklichen Anwenderwunsch regulärer öffentlicher GitHub-Release (kein Prerelease). Windows/Setup/API/Manifest 1.4.0.0; Mac-Bundle/npm 1.4.0. Add-in-Quelle db12eef13f4ef3de2f7d31d4631bea6c20a4e2a5, sauberer Production-Build. Neuester Stand umfasst Notizversionierung, formatierte Historie und Wiederherstellung, Editor-/Markdown-/Listen-/Autocomplete-Korrekturen, Fälligkeits-Shortcut und Menü-Zähler sowie kompakte, abgestimmte Symbole.
Windows-VersioningTests, WorkflowTests und HTTP-Tests bestanden. Native Mac-VersioningTests aus Schema 6–11 und neuer Schema-12-Vorlage bestanden. Add-in: TypeScript, Versionsverlauf, Office-Markdown, Autocomplete, Fälligkeits-Shortcut, Dateilinks und Fokus-Klick-Regression bestanden. Windows-Agent und Setup-Versionsfelder 1.4.0.0 überprüft. Mac-ARM64-Build und DMG erstellt; Mac-Autostart standardmäßig aus. Testkompilierung vor Produktionsbuild; Windows-Main.res nach dem Mac-Build aus dem aktuellen Windows-Build zurückgestellt (keine 32-Byte-Testressource einchecken).
Release-Pakete und Notizen: /Users/gerd/Documents/Codex/Releases/1.4.0. Release-Notizen zusätzlich Documentation/Release-1.4.0.md. Die vorhandene Updateprüfung verwendet /releases/latest und berücksichtigt dadurch keine Drafts/Prereleases. Release 1.3.1.0 bleibt unveröffentlichter alter Entwurf. Keine Installation oder Änderung der laufenden Agenten durchgeführt; tatsächlicher Update-/Installationstest auf den Testrechnern bleibt offen.

## Mac-Mitteilungsicon – 4. Dezember 2026

Anwender meldet weiterhin generisches Icon bei neuen Wiedervorlagen. Laufende Release-App unter Documents/Codex/Releases/1.4.0 enthält MailNotesAgent.icns; NSWorkspace löst die aktuelle App samt richtigem Icon auf. Daneben sind alte Entwicklungs-/Staging-Apps ohne die deklarierte Icon-Datei registriert. Gezieltes lsregister -f der laufenden App allein änderte die Banneranzeige laut Anwender nicht. Keine Mitteilungsrechte zurückgesetzt und keine alten Mitteilungen gelöscht.
Konkrete Bereitstellungslücke behoben: farbiges MN-OK.icns wird in Debug und Release durch .dproj sowie .deployproj als Contents/Resources/MailNotesAgent.icns bereitgestellt. InstallAgentMac.sh aktualisiert nach dem App-Austausch gezielt die App-Registrierung. Neue Main/uMacAppIdentity.pas lädt beim Start auf dem Hauptthread ausdrücklich NSApplication.applicationIconImage und aktualisiert über die öffentliche LSRegisterURL-Funktion die App-Registrierung; Fehler sind diagnostizierbar, verhindern den Agentstart aber nicht.
usernoted protokolliert für bisherige Meldungen hasAnonymousIdentifier/Legacy-Kompatibilität. Neue Meldungen erhalten eine eindeutige öffentliche NSUserNotification.identifier-Kennung (Delphi-Binding lokal ergänzt, keine privaten APIs und keine SDK-Änderung). Das ist eine weitere konkrete Korrektur, aber der Einfluss auf das fehlende Icon ist noch nicht visuell bestätigt.
Ausgeführt: Mac-Release-Kompilierung, nativer MacAppIdentityTests-Test in eigenem Bundle (App-Icon gesetzt, eindeutige Kennungen, fehlendes Icon erkannt; keine Mitteilung versandt und keine Datenbank geöffnet), XML-Prüfung beider Debug/Release-Icon-Zuordnungen, bash -n des Installers sowie Signatur-/Add-in-Prüfung des korrigierten Pakets.
Separate Test-App: /Users/gerd/Documents/Codex/2026-12-04-NotificationIcon/MailNotesAgent.app. Laufende App bleibt unverändert. Für die echte Prüfung regulär beenden, neue Test-App starten und eine neue zukünftige WVL setzen. Korrektes Icon in einem danach tatsächlich angezeigten Banner noch offen; nicht als behoben behaupten. Kein neuer GitHub-Release/Push, Version weiterhin 1.4.0.0 (Mac 1.4.0); veröffentlichte 1.4.0-Artefakte unverändert.

### Nachtest: Banner-Icon weiterhin falsch

Anwender bestätigt Platzhalter auch am korrigierten Agenten (laufender Pfad 2026-12-04-NotificationIcon/MailNotesAgent.app). usernoted bestätigt neue eindeutige Kennungen; fehlende Identifier waren damit nicht die Ursache des Icons. Ein isolierter Swift-Vergleich über UNUserNotificationCenter mit derselben Kennung MailNotesAgent wurde am 4.12. um 09:56 zugestellt und zeigt laut Anwender ebenfalls Platzhalter. Daher aktuell keinen UN-Framework-Umbau in den Delphi-Agent einbauen: API-Wechsel allein behebt das Icon nicht.
Gezielter Neustart nur der NotificationCenter-Oberfläche (kein usernoted-/Rechnerneustart, keine gespeicherten Meldungen/Regeln gelöscht) änderte laut Anwender nichts. App-Icon-Datei überprüft: alte ICNS enthält auch korrekte 16/32/128/256-Pixel-MailNotes-Bilder, kein versehentlich eingebetteter kleiner Platzhalter.
Für einen echten Gegenversuch separate Swift-App mit neuer Kennung de.mailnotes.iconprobe vorbereitet. Erster direkter /tmp-Start konnte von usernoted nicht als Client validiert werden und erteilte keine Freigabe. Regulärer Start aus /Users/gerd/Applications/MailNotes Icon-Test.app mit verzögertem API-Aufruf wird korrekt zugeordnet; macOS wartet auf Mitteilungsfreigabe. Noch keine verwertbare frische Testmitteilung, solange der Anwender nicht erlaubt hat. Nach Freigabe sendet die Test-App genau eine Nachricht „MailNotes · Frische Testkennung“ und beendet sich. Kein Zugriff auf Notes/Graph/SQLite/Agent-Port.
Offene Anwenderfrage: Zeigt diese Nachricht unser Icon oder Platzhalter? Laufender open-W-Aufruf: Exec 40145 (kann nach Turnunterbrechung verschwinden); Resultatdateien fresh-probe-result.log / fresh-probe-error.log im Arbeitsordner. Diagnosezustand zusätzlich diagnosis.json. Die echte Agent-Kennung MailNotesAgent, seine Mitteilungsrechte und der veröffentlichte Release sind unverändert.

### Gegenversuch bestÃ¤tigt: neue Mac-Kennung

Die frische Test-App de.mailnotes.iconprobe zeigt laut Anwender-Screenshot das richtige Icon sowohl in den Einstellungen als auch in der tatsÃ¤chlichen Mitteilung. Eine ansonsten gleichartige App mit der bisherigen Kennung MailNotesAgent aus demselben Programme-Ordner zeigt weiterhin Platzhalter. Somit weder Wechsel der Mitteilungs-API noch Startort allein als LÃ¶sung bestÃ¤tigt; die bisherige App-Kennung/Zuordnung ist entscheidend.
FÃ¼r den echten Agenten neue dauerhafte Mac-Bundlekennung de.mailnotes.agent und CFBundleDisplayName MailNotes in beiden Mac-Konfigurationen. Installations-LaunchAgent-Label war bereits de.mailnotes.agent und bleibt unverÃ¤ndert. Datenpfade, Single-Instance-Sperre und Graph-SchlÃ¼sselbund-Service sind unverÃ¤ndert; die neuen Mitteilungsrechte mÃ¼ssen einmal vom Benutzer erlaubt werden. Bisherige Mitteilungen/Registrierungen wurden nicht gelÃ¶scht.
Neue reale Test-App: /Users/gerd/Applications/MailNotesAgent.app. EnthÃ¤lt unverÃ¤nderten geprÃ¼ften Programmcode des Icon-Testbuilds; nur Bundlekennung und Anzeigename angepasst und neu signiert, Signatur/Add-in geprÃ¼ft. Laufender alter Agent nicht beendet. Noch offen: normalen Agent beenden, neue App starten, Mitteilungen fÃ¼r MailNotes erlauben und echtes WVL-Banner visuell bestÃ¤tigen. Kein neuer Release/Push, verÃ¶ffentlichte 1.4.0 unverÃ¤ndert.
### Erfolgreich bestätigt: echtes WVL-Banner mit Logo

Anwender-Screenshot vom 4.12. bestätigt das korrekte MailNotes-Logo im echten Banner „Eine Wiedervorlage ist fällig.“ Die zuvor noch laufende alte App im Arbeitsordner wurde regulär über NSRunningApplication.terminate beendet. Anschließend wurde die neue App aus /Users/gerd/Applications/MailNotesAgent.app gestartet; Prozesspfad und Bundlekennung de.mailnotes.agent wurden geprüft. GET /version bestätigt diesen Pfad und die unveränderte Datenbank /Users/gerd/Library/Application Support/MailNotes/MailNotes.sqlite. App erscheint als MailNotes in Mitteilungen. Damit echte Zustellung/Logo bestätigt, nicht nur Paket-/Unit-Test.
Die neue Kennung und der Anzeigename stehen bereits in beiden Mac-Buildkonfigurationen in der VM. Laufende richtige App künftig aus dem Programme-Ordner starten; ältere Arbeitskopien haben noch die alte Kennung. Version 1.4.0.0 (Mac 1.4.0), Korrektur noch nicht gepusht oder als neuer Release veröffentlicht. Veröffentlichte 1.4.0-Pakete enthalten die alte Kennung.
## 2026-12-04: Versionsvergleich im Add-in
- Versionsverlauf bietet Vorschau und Vergleich. Verglichen wird der ausgewaehlte fruehere Stand mit der aktuellen Notiz beim Oeffnen des Verlaufs.
- Hinzugefuegtes gruen, Entferntes rot/durchgestrichen. Formatiertes Markdown, Aufgaben, Bilder, URLs und Dateiverknuepfungen werden beruecksichtigt. Vergleich ist schreibgeschuetzt.
- Bestehende History-Session-Baseline liefert einen unveraenderlichen aktuellen Snapshot; keine neue Agent-API und keine Schemaaenderung erforderlich. Ohne aktive Aufzeichnung wird der aktuelle Stand revisionsgeprueft geladen.
- Test: npm run test:versions, npm run test:office-markdown und npx tsc --noEmit bestanden. Produktionsbuild bestanden; komplettes Add-in in Resources/AddIn synchronisiert. Windows manuell noch offen.
- Mac: vollstaendiges Add-in auch in kanonischer App ~/Applications/MailNotesAgent.app aktualisiert, neu signiert und regulaer gestartet. Bundle-ID de.mailnotes.agent und Icon-Korrektur erhalten.
- Keine neue Delphi-Kompilierung fuer dieses Feature erforderlich. Kein Push/Release und keine Versionsanhebung im Rahmen dieses Schritts. Geplante naechste Version laut Gerd 1.4.1.1 (Mac 1.4.1).
- Frontend-Quellen /Users/gerd/MailNotes; Arbeitsnachweise /Users/gerd/Documents/Codex/2026-12-04-VersionCompare.
- Danach vorgesehen: Wiedervorlage verschieben, zuerst UI diskutieren.

### Speicherzeitanzeige bei deaktivierter Versionierung
Oben unter Notiz erscheint jetzt klein/grau Gespeichert: Datum, Uhrzeit, solange Versionsaufzeichnung aus ist. Aktualisierung beim Laden und erfolgreichen Autosave; neue/leere Notiz ohne Zeitstempel blendet die Zeile aus. Eingeschaltet bleibt die Versionsanzeige. Verlauf-Button bleibt zugreifbar. Versions-Clienttests, TypeScript und Build bestanden; komplettes Paket nach VM synchronisiert und auf Mac auch dauerhaft eingebettet. Manueller Outlook-Test noch offen.


### Literale Klammern
Automatische beforeinput-Umwandlung von [] in ein Unicode-Kaestchen entfernt. Eckige Klammern bleiben Text. Aufgaben ueber Toolbar und explizites - [ ] / - [x] weiterhin vorhanden. Bestehende gespeicherte Kaestchen unveraendert. Office-Markdown-Regression, TypeScript und Build bestanden; Add-in vollstaendig auf Mac (auch App-Bundle) und VM aktualisiert. Manueller Outlook-Test noch offen.


### Listenmenue und kleine Schriftgroessen
Aufzaehlung und Nummerierung sind im Listen-Dropdown zusammengefasst. H-Menue erweitert um Sehr klein (10px), Klein (12px), Standard (14px unveraendert). Kleine Texte nutzen [size=small]...[/size] bzw. [size=tiny]...[/size]; Standard entfernt nur Groessenmarkierungen. Gemeinsame sichere Span-Verarbeitung fuer Farbe/Groesse, Absatzgrenzen, Formatierungstoggles, Listen und Vorschau; Suchvorschau blendet Groessenmarker aus. Versionsvergleich beruecksichtigt data-note-size. Keine Agent-/Schemaaenderung erforderlich. Office-Markdown-Tests (inkl. Dropdowns, Teilmarkierung, Umgroessern, Standard, unbekannte Groessen, Farbe/Fett/Kursiv), Versionstests, TypeScript und Build bestanden. Vollstaendiges Paket auf Mac (auch App-Bundle) und VM aktualisiert; manueller Outlook-Test noch offen.


### Dropdown-Positionierung korrigiert
Listenmenue konnte bei umgebrochener Toolbar links aus dem Taskpane ragen: pauschale CSS-Rechtsausrichtung fuer schmale Viewports entfernt. Listen- und Schriftmenue werden jetzt viewportbezogen horizontal begrenzt, unterhalb der gesamten Toolbar bzw. bei Platzmangel oberhalb geoeffnet; Hoehe begrenzt und scrollbar. Aktualisierung auch bei Scroll/Resize. Browserpruefung mit erzwungenem Toolbar-Umbruch an allen vier Raendern bestanden; schmale Screenshot-Vorschau kontrolliert. Office-Markdown, TypeScript und Build bestanden. Komplettes Add-in auf Mac (auch App-Bundle) und VM aktualisiert; manueller Outlook-Test offen.


### Zeilenhoehe kleiner Schrift
Gemischte Bloecke mit size-Markern nutzen jetzt den kleinsten enthaltenen Schriftgrad als minimale Zeilenbox. Unsized Text-Runs explizit mit 14px erhalten; kleine Runs line-height 1.4. Dadurch schrumpfen reine Kleintext-Zeilen, gemischte Zeilen haben Platz fuer normale Zeichen. Listen/Tasks/Zitate ebenfalls beruecksichtigt, Leerabsaetze und Ueberschriften unveraendert. Darstellungshuellen im Versionsvergleich ignoriert. Keine Aenderung am Rohtext. Browser-Geometrie fuer 12px-/10px-Zeilen, Mischtext, bestehende Office-Markdown- und Versionstests, TypeScript und Build bestanden. Vollstaendiges Paket auf Mac (auch App-Bundle) und VM aktualisiert; manueller Outlook-Test offen.


### Zarte Formatierungsmarker im Editor
Erkannte Groessen-/Farbmarker und Markdown-Steuerzeichen werden mit CSS Custom Highlight API in blassem Violett (#aaa0b5), ohne Hintergrund, gezeichnet. Nur Editor; Tags/Personen bleiben unveraendert. Keine zusaetzlichen Spans, keine Rohtextaenderung, kein Ueberspringen beim Markieren. Ohne verfuegbare Highlight API bleibt normale Darstellung. Aktualisierung beim Rendern sowie bestehendem Eingabe-Highlight-Sync. Gemeinsame Parser erkennen gueltige Marker, Codeinhalte bleiben unmarkiert. Tests fuer Rohtext/DOM-/Auswahlidentitaet, native DIV-Zeilen, Groessen/Farben/Tasks/Code und bestehende Office-Markdown-/Versionstests bestanden; TypeScript/Build bestanden. Screenshot syntax-preview.png visuell geprueft. Komplettes Paket auf Mac (auch App-Bundle) und VM aktualisiert; manueller Outlook-Test offen.


## Release 1.4.1.1 vorbereitet (macOS 1.4.1), 04.12.2026
Versionen in Projektkonfiguration, Agent-Fallback, Setup und Add-in angehoben. Versionsvergleich und heutige Editorverbesserungen, Speicherdatum bei deaktivierter Aufzeichnung sowie bestaetigte Mac-Mitteilungsidentitaet enthalten. Windows Versioning-/Workflow-/HTTP-Tests, Mac-Versionstests Schema 6-11 und leere Vorlage12, Frontend-Markdown-/Versions-/Autocomplete-Tests bestanden. WindowsSetup und MacDMG neu gebaut; separate Add-in-ZIP und Markdown-Release-Notes mit Pruefsummen liegen unter Documents/Codex/Releases/1.4.1.1. Manueller Windows-Alltagstest weiterhin offen. Naechster Featurepunkt bleibt WVL verschieben (UI zuerst besprechen).

## 07.12.2026: Symbolauswahl S/W oder Farbe

- Neue normale MailNotes-Logos ohne Badge/Haken, schraeg mit mittigem Notizzettel und glatter Ecke. Standard S/W. Auswahl im Taskpane unter i > Symbol; gespeichert beim lokalen Agenten.
- INI: [Appearance] IconStyle=monochrome oder color. Fehlend/unbekannt -> monochrome. Ungueltige POST-Werte werden ohne Ueberschreiben abgewiesen. Manuelle INI-Aenderungen werden nativ ca. jede Sekunde eingelesen; Taskpane bei i-Oeffnen/Fokus und alle 30 Sekunden.
- GET/POST /appearance; POST braucht X-MailNotes-Appearance: 1. Origin-Pruefung wie bei lokalen Dateilinks; Capability iconAppearance in /version. Keine DB-Schemaaenderung.
- Auswahl steuert normales Menueleisten-/Tray-Symbol und das Taskpane-Kopflogo. Warn-/Fehler-/Updateanzeigen bleiben erhalten. Mac benutzt echtes alpha-only NSImage-Template bei S/W; Windows waehlt schwarze/weisse S/W-Tinte passend zu SystemUsesLightTheme. Farbvariante ohne Badge/Haken. Programm-/Installer-/Manifest-Symbole standardmaessig S/W; statische Dateisymbole werden durch die Laufzeitauswahl nicht umgeschrieben.
- Native UI-Aktualisierung auf eigenem UI-Thread: Win-Timer, Mac NSTimer mit Ziel TMacMenuHandler, beim Beenden zuerst invalidiert. Kein neues Thread.Queue mit eingefangenem Tray-Objekt.
- uIconAppearance.pas kapselt INI-Zugriffe mit TMonitor. Neue Windows-Ressourcen MailNotesIcons.rc/res enthalten beide Grundsymbole und weisse S/W-Variante. BeforeBuild-Target baut die Ressource automatisch. ICO-DIB-Frames (RGBA/Alpha unveraendert) fuer alten brcc32-Compiler; Mac ICNS mit PNG-ReprÃ¤sentationen.
- Mac-Deploy-/DMG-Konfiguration und Windows-Setup enthalten alle benoetigten neuen Ressourcen, auch Farb-Warn-/Fehlerdateien.
- AUSGEFUEHRT: Appearance-Clienttests (Default/alter Agent, Speichern, Fehler, verzoegerte Antworten, externer Wechsel, Logo); Office-Markdown-/Versionsregression, TypeScript und Frontend-Build bestanden. Win IconAppearanceTests (INI/validierung/alle eingebetteten HICONs), erweiterte WorkflowHttpTests (Default/Persistenz/Header/Origin/400) sowie bestehende HTTP-Workflow-/Versionschecks bestanden. Win Release und Debug sowie Mac Release gebaut. Native Mac-Testdatei ausgefuehrt: beide ICNS, INI und Template-Modus bestanden. Transparenz/SW-Pixel geprueft, helle/dunkle Vorschau visuell kontrolliert.
- Mac am bisherigen Installationsort aktualisiert: /Users/gerd/Library/Application Support/MailNotes/Agent/MailNotesAgent.app. RegulÃ¤r beendet/gestartet, Signaturen, eingebettetes und aktives komplettes Add-in geprueft. Live-API-Schaltung color -> monochrome mit UI-Timer-Wartezeit bestanden, Default monochrome bleibt aktiv. Datenbank, Versionierungs-/Backupoptionen und Autostart unveraendert.
- Windows-Release-EXE unter Main/Win64/Release, Debug ebenfalls neu gebaut. Testinstaller: /Users/gerd/Documents/Codex/2026-12-07-IconChoice/MailNotesAgent-Setup-Icon-Test.exe. Im VM-Buildordner Setup/Output liegt ebenfalls das neu gebaute Setup. NICHT oeffentlich veroeffentlicht; Version noch 1.4.1.1, Arbeitsstand uncommitted. Vorhandener GitHub-Release bleibt unveraendert.
- OFFEN: Anwender-Sichtkontrolle im echten Outlook und auf dem Windows-Testsystem. Mac-Systemmitteilungs-/Finder-Caches koennen statische App-Symbole eigenstaendig zwischenspeichern; keine Cache-/Berechtigungsdaten geloescht.
- Assets, Builds, Quellkopie/Backup und Nachweise: /Users/gerd/Documents/Codex/2026-12-07-IconChoice. Add-in-Quelle /Users/gerd/MailNotes; Frontend-Build vollstaendig nach Resources/AddIn synchronisiert.
### 07.12.2026: Mac-Menueleiste groesser, Kontur-/Negativvariante

Anwender meldete zu kleines, zu flaechiges S/W-Menueleistensymbol. Mac-Normalzustand jetzt 22 statt 18 Punkte; spezielle kraeftige Kontur-Grafik MailNotes-monochrome-menu.icns statt gefuellter Grundgrafik fuer die S/W-Menueleiste. Template-Modus bleibt aktiv, FlÃ¤chen/Linien sind echte Alpha-Aussparungen. Farb-Normalzustand ebenfalls 22pt, Warn-/Fehlerzustand weiterhin18pt. Programmdatei-/Taskpane-/Windows-Grundgrafiken bleiben die zuvor eingebauten Varianten; Aenderung betrifft diese Mac-Menueleistenansicht. Deployment Debug/Release sowie DMG-Builder enthalten neue Menue-Ressource.
Mac-Test und Agent neu gebaut; ICNS-/Template-Test mit neuer Menue-Datei ausgefuehrt, Transparenz/SW-Pixel geprÃ¼ft (keine nichtschwarze Tinte), helle/dunkle Vorschau visuell geprÃ¼ft. Am bestehenden Mac-Installationsort regulÃ¤r aktualisiert/neu gestartet, Signatur und Live-API-Schaltung color/monochrome geprueft. Manueller Vergleich mit den echten Nachbarsymbolen durch Anwender noch offen.
Dateien und Bildprompts: Documents/Codex/2026-12-07-IconChoice/Menu-Outline. Keine neue Version/kein Release in diesem Schritt.
### 07.12.2026: Windows-Tray als Kontur und Update-Badge orange

- Freigegebene Mac-Konturgrafik auch fuer normale Windows-S/W-Tray-Symbole uebernommen. Eigene ICO-DIB-Dateien MailNotes-monochrome-tray.ico und MailNotes-monochrome-light-tray.ico; normale Programmdatei-/Taskpane-Logos bleiben die zuvor integrierten Grundvarianten.
- Windows-Updatezustand verwendet jetzt entsprechend der Symbolauswahl S/W oder Farbe ein neues Grundsymbol mit groesserem orangefarbenem Kreis unten rechts, ohne Haken/sonstige Zeichen. Orange bleibt beim Wechsel auf weisse Konturen fuer dunkle Taskleisten erhalten. Neue Ressourcen MN_UPDATE_MONO, MN_UPDATE_MONO_LIGHT, MN_UPDATE_COLOR; uIconAppearance.WindowsResourceName ordnet Auswahl/Update/Thema zu. uTrayIcon nutzt diese fuer DisplayState tsUpdateAvailable statt des alten festen blauen Updatesymbols; bestehende Warn-/Fehlerzustaende bleiben erhalten.
- Neue Update-ICOs und benannte Gruppen in Resources/Windows/MailNotesIcons.rc/res eingebettet. Bestehende automatische Ressourcenkompilierung erfasst sie.
- AUSGEFUEHRT: erweiterte native Ressourcentests fuer Normal/Update, S/W/Farbe und hell/dunkel; Release- und Debug-Builds; Testinstaller. Native Windows-DrawIcon-Vorschau bei 16/20/24/32px und Farbe erzeugt und visuell kontrolliert. ICO-Alpha und orange Badge-Darstellung auch auf dunklem Hintergrund korrekt. Keine DB-Schemaaenderung, keine anderen INI-/Autostartoptionen geaendert.
- Binaerdateien gebaut in Main/Win64/IconChoiceRelease und IconChoiceDebug, um vom laufenden Agenten gesperrte Standardausgaben zu umgehen. Release-EXE anschliessend nach Main/Win64/Release/MailNotesAgent.exe uebernommen (Hashgleichheit geprueft); Original gesichert. Agent wieder in Benutzer-Session1 gestartet, /version und /appearance geprueft. Datenbank weiterhin C:/Users/gerd/AppData/Local/MailNotes/MailNotes.sqlite; Auswahl monochrome.
- WICHTIG: gueltiger normaler Windows-Beenden-Aufruf lautet /shutdown (ein Slash), NICHT --shutdown. Die falsche Form hatte zwei eigene Hinweisprozesse erzeugt. Normaler Agent wurde beendet; ausschliesslich die eigenen Fehlstart-PIDs19276 und12428 nach Identitaetspruefung entfernt, beide vor Database.Create/Open im Bereits-gestartet-Dialog. Kein Benutzer-Datenbankprozess zwangsweise beendet. UI-Zugriff via CUA war nicht verfuegbar. TemporÃ¤re Hilfsaufgaben/-dateien entfernt; kein neuer Autostart.
- Aktuelle EXE und Testinstaller: Documents/Codex/2026-12-07-IconChoice/Windows-Tray/MailNotesAgent.exe bzw. MailNotesAgent-Setup-Windows-Kontur.exe. Vorschau Windows-Update-Native-Vorschau.png; Quellgrafiken und Prompts unter Update/, ICOs unter Assets/.
- OFFEN: Anwender-Sichtkontrolle des echten Updatezustands im Tray. Zustand wird nicht durch manipulierte Versionsangaben/Updateantworten erzwungen; vorhandener Release weiterhin1.4.1.1. Kein neuer Release/Push in diesem Schritt. Mac-Laufzeitsymbol bleibt die bereits freigegebene Konturvariante.

### 07.12.2026: Farbiges Programm-/Panel-Logo, Agent-Symbol getrennt

- App-/EXE-/Setup-/Verknuepfungssymbol und Taskpane-/Manifest-Branding fest auf neues Farblogo ohne Badge/Haken umgestellt. S/W-Kontur bleibt Standard fuer Menueleiste/Tray; vorhandene INI-Auswahl wirkt nur dort. Einstellung unter i jetzt Agent-Symbol.
- Taskpane zeigt nur bei UpdateAvailable einen orangefarbenen Kreis unten rechts am Logo, title/ARIA: Ein Update ist verfuegbar. /appearance liefert zusaetzlich updateAvailable aus dem vorhandenen Updatepruefer; Zustand im Speicher unter Lock, keine eigene zweite Updatepruefung und keine INI-Persistenz. Bestehende Windows-Tray-Updategrafiken bleiben erhalten.
- AUSGEFUEHRT: Appearance-Browsertest inkl. festem Farblogo, Badge an/aus, verspaeteter GET-Antwort und Fehlerfall; TypeScript-Pruefung; Produktionsbuild/komplettes Add-in; native Ressourcentests; Windows Release/Debug; Mac ARM64 Release; Windows-Testinstaller mit aktuellem vollstaendigem Add-in. Taskpane-Vorschau mit/ohne Badge visuell geprueft.
- Mac normal beendet, vorher App-ZIP gesichert, signierte komplette App unter Library/Application Support/MailNotes/Agent/MailNotesAgent.app aktualisiert und gestartet. Einstellung monochrome erhalten, Signatur und eingebettetes/live Add-in geprueft. Windows regulaer /shutdown, getestete EXE nach Main/Win64/Release uebernommen und als gerd in Session1 gestartet. Keine Autostartaenderung.
- OFFEN: Anwender-Sichtkontrolle nach Outlook-Neuladen und echtes spaeter verfuegbares Update samt System-Icon-Caches. Kein Release/Push, Version unveraendert 1.4.1.1. Aktueller Testinstaller: Documents/Codex/2026-12-07-IconChoice/ColorBranding/MailNotesAgent-Setup-Farblogo.exe.

### 07.12.2026: Bearbeitungssperre fuer Notizen

- Kein Passwort und keine Verschluesselung. Neues offenes/geschlossenes Schloss links vom Versionsverlauf. Erstmaliger Hinweis vor dem Sperren: Schuetzt vor versehentlichen Aenderungen; Inhalte werden nicht verschluesselt. Bestaetigung pro WebView/Browser in localStorage. Sperren erst fuer vorhandene gespeicherte Notiz; offene Aenderungen werden zuerst vollstaendig gespeichert, Bearbeitung waehrenddessen gesperrt.
- Schema 13: Note.IsLocked INTEGER NOT NULL DEFAULT 0, transaktionale Migration von 12. Bestehende Notizen bleiben offen. TNote.IsLocked wird beim Laden gesetzt. Lock-Zustand bleibt in SQLite-Backups erhalten, ist kein historischer Notizinhalt und wird beim Wiederherstellen einer einzelnen Notizversion nicht uebernommen. Sperren/Entsperren erhoeht die technische Revision, veraendert aber nicht den letzten Speicherzeitpunkt oder Inhalt.
- GET /version capability noteLock:true; GET /note isLocked. POST /note/lock als Form: mailNotesId, locked=true|false, expectedRevision; X-MailNotes-Lock:1 und erlaubte Herkunft erforderlich. Revisionkonflikt 409. Gesperrte Schreib-/Loeschversuche 423 note_locked. Backendpruefung auch nach Aufloesung einer Message-ID, damit direkte Save-Aufrufe ohne MailNotesID keine Sperre umgehen.
- DB-Schutz fuer Save inkl. Text/Bilder/WVL/Erledigt, DeleteNote (auch Linkreparatur), Favorit, Dateiverknuepfungen (auch bereits offene Drop-Fenster), Backlink-Entfernung an der Quellnotiz und RestoreNoteVersion. Automatische technische Mail-ID-Aktualisierung und Erinnerungszustellung bleiben moeglich. Lesen/Kopieren, Links oeffnen, Versionsvorschau/-vergleich bleiben nutzbar. Versions-Wiederherstellen gesperrt. Kein Einfluss auf die bestehenden WVL-Zaehlregeln.
- Frontend NoteLockClient mit Speichern-vor-Sperren, eingefrorener Eingabe, Revisionsabgleich, Abbruch/Fehlerbehandlung und Schutz gegen verspaetete Antworten nach Mailwechsel. Auf alte Agenten wird das Symbol ausgeblendet. Gesperrte Notizen werden aus dem Serverstand geladen, ein lokaler ungespeicherter Entwurf bleibt separat erhalten. Keine verschluesselten Daten/Passwortdaten angelegt.
- AUSGEFUEHRT: HTTP-Locktests auf isolierten Schema6/7-Datenbanken: Header/Herkunft, Konflikte, Lesen, DB neu oeffnen, Schutz von Save/Delete/Favorit/FileLinks/Restore, verspaeteter Drop, Entsperren und Backup/Restore. Vorhandene Workflow-/History-/Appearance-HTTP-Regressionen bestanden. Native Versions-/Sperrtests auf Windows UND Mac ARM64 mit Schema6/7/8/9/10, einschliesslich Message-ID-Alias und unveraenderter Historie bei geblocktem Save/Restore. Browser-Sperrtest mit Hinweis/Abbruch, Flush-Revision, readonly/Kopieren, Fehler/Wechselrennen; Markdown unter Office-MicrosoftAjax und Versionsverlauf inkl. gesperrter Vorschau/Wiederherstellung; TypeScript; Produktionsbuild; Windows Release/Debug; Mac ARM64 Release. Schloss zusammen mit bestehenden Symbolen in lokaler Vorschau kontrolliert.
- BEREITGESTELLT: Mac-App unter Library/Application Support/MailNotes/Agent/MailNotesAgent.app nach DB-Sicherung und App-ZIP-Sicherung regulaer beendet/aktualisiert/signiert/gestartet; vollstaendiges eingebettetes und Live-Add-in verifiziert. Windows regulaer /shutdown, getestete EXE nach Main/Win64/Release uebernommen und in gerd-Session1 gestartet. DB-Sicherung vorher unter AppData/Local/MailNotes/Backups/BeforeNoteLock-... angelegt. Automatische Backups, Autostart und Agent-Symbolauswahl unveraendert. Testinstaller Documents/Codex/2026-12-07-NoteLock/MailNotesAgent-Setup-Bearbeitungssperre.exe.
- OFFEN: Anwenderpruefung im echten Outlook nach Panel-Neuladen, insbesondere zwischen zwei geoeffneten Fenstern. Kein neuer Release/Push, Version weiterhin 1.4.1.1. Grosses natives Editierfenster mit direktem Datei-Drop als naechster separater Ausbauschritt vorgemerkt.

### 07.12.2026: Notizsymbole vereinheitlicht

- Schloss und Versionsverlauf getauscht: Verlauf vor Schloss, danach WVL/Erledigt/Favorit. WVL-Aktionssymbol in allen Zustaenden grau (#8e8e93); farbiger WVL-Datumseintrag, Filter und Suche unveraendert. Nur HTML/CSS, kein neuer nativer Build.
- Produktionsbuild und lokale Vorschau geprueft. Komplettes Paket in Resources/AddIn UND laufendem Windows-Add-in-Pfad C:/Program Files/MailNotes/Addin atomar erneuert; Testinstaller unter Documents/Codex/2026-12-07-NoteActions/MailNotesAgent-Setup-Notizsymbole.exe. Mac Live-Add-in und signiertes Bundle ebenfalls aktualisiert. Kein Release/Push. Anwender-Sichtkontrolle nach Taskpane-Neuladen offen.

### 07.12.2026: Schlosssymbole ausgerichtet

- Offenes und geschlossenes Schloss gemeinsam per CSS von 19 auf 21px vergroessert und 2px nach unten versetzt. Bedienflaeche und sonstige Symbole unveraendert. Beide Varianten in lokaler Vorschau kontrolliert; Produktionsbuild und komplette Pakete aktualisiert, kein nativer Compilerlauf. Anwender-Sichtkontrolle nach Taskpane-Neuladen offen.

### 07.12.2026: Zustandsfarben fuer Notizaktionen

- Favorit bleibt rot. Offenes Schloss grau, geschlossenes Schloss dezent goldfarben (#a58a48). WVL ohne Termin grau, zukuenftig dunkelgruen (#287a46), faellig dunkelrot (#994747); bei erledigter Notiz wieder grau, entsprechend bestehenden Statusklassen. Erledigt-Haken bei gesetztem Status dunkler grau (#5f6065), sonst bisheriges Grau. Reine Aktionen unveraendert. Nur CSS, kein nativer Compilerlauf.
- Produktionsbuild und lokale Vorschau fuer die Zustaende geprueft. Komplettes Mac-/Windows-Add-in sowie Testinstaller aktualisiert. Echter Outlook-Sichttest offen. Grossen Editor als naechsten separaten Schritt vorgemerkt. Kein Release/Push.

### 08.12.2026: Notizen nach Bearbeitung automatisch sperren (Opt-in)

- Neue Einstellung unter i: Nach Bearbeitung automatisch sperren, standardmaessig AUS. INI: [Notes] AutoLockAfterEdit=0/1. uNoteLockSettings liest die INI frisch, ohne Agent-Neustart. GET /note/lock/settings liefert enabled; POST enabled=0/1 erfordert X-MailNotes-Lock:1 und erlaubte Herkunft. Capability noteAutoLock:true. Kein neues DB-Schema, weiterhin13. Kein Passwort/keine Verschluesselung.
- NoteAutoLockClient merkt echte Bearbeitung pro geladener Notiz. Reines Oeffnen, Aktivieren der Einstellung oder Entsperren sperrt nicht automatisch. Beim Verlassen des Notizfelds bzw. Mailwechsel wird die Bearbeitung abgeschlossen; Formatierungsleiste, Notizaktionen und deren Dialoge/Menus bleiben waehrenddessen bedienbar. Fuer pagehide wird derselbe Abschluss vor dem normalen History-Flush registriert. Hartes Beenden des Hosts bleibt wie beim bisherigen Autosave nicht garantiert; normale Feld-/Mailwechsel sind die primaeren Abschlusswege.
- Letzter Autosave mit lockAfterSave:true: uDatabase.Save speichert Inhalt/Bilder/Zuordnungen und IsLocked=1 innerhalb EINER Transaktion, nur bei aktivem serverseitigem Opt-in und gueltiger expectedRevision. Normale Zwischen-Autosaves bleiben offen. Upload- oder Revisionsfehler lassen alte Daten und Sperre unveraendert. POST /note liefert isLocked zurueck. Ein paralleles Abschalten des Opt-ins hat Vorrang vor altem Client-Intent. Manuelles Entsperren bleibt moeglich.
- Editor wird waehrend des Abschlusses eingefroren; geteilte Promise verhindert doppelte Abschluesse auch bei synchronem erneutem Blur durch contenteditable-Wechsel. Mailwechsel uebernimmt keinen Dirty-Status der vorherigen Notiz. Bestehende History/Lock-/Symbolfunktionen bleiben erhalten.
- AUSGEFUEHRT: HTTP-Tests mit Schema6/7 fuer Standard aus, Header/ungültige Werte, Persistenz, Zwischen-/Endspeicherung, fehlendes Bild, Revisionskonflikt, manuelles Entsperren und Opt-out. Bestehende Workflow/History/Appearance/Lock-HTTP-Regressionen bestanden. Native Versions-/Sperr-/AutoLock-Tests auf Windows und Mac ARM64 mit Schema6/7/8/9/10 bestanden. Browserpruefung fuer Opt-in, verspaetete GET-Antwort, keine Aenderung/Entsperren, atomaren End-Snapshot, parallele/reentrante Abschluesse, Fehler/Wiederholung, Mailwechsel, externes Opt-out und pagehide; Notizaktionen werden nicht vorzeitig gesperrt. Markdown unter Office-MicrosoftAjax, Versionsclient, manuelle Sperre, TypeScript und Produktionsbuild bestanden. Windows Release/Debug und Mac ARM64 Release gebaut.
- BEREITSTELLUNG: aktuelle DBs vorher gesichert; komplette signierte Mac-App Library/Application Support/MailNotes/Agent/MailNotesAgent.app aktualisiert und normal neu gestartet, eingebettetes und Live-Add-in verifiziert. VM-Quellpaket Resources/AddIn UND laufendes C:/Program Files/MailNotes/Addin atomar erneuert. Windows-Agent nach /shutdown aktualisiert, als gerd in Session1 gestartet. Opt-in auf beiden produktiven Profilen bewusst AUS gelassen. Testinstaller Documents/Codex/2026-12-08-AutoLock/MailNotesAgent-Setup-AutoLock.exe. Keine Versionsanhebung/kein Release/Push, Version1.4.1.1.
- OFFEN: Anwenderpruefung im echten Outlook nach Panel-Neuladen, einschliesslich Feld verlassen und Mailwechsel. Grosser nativer Editor weiterhin separater naechster Schritt.

### 08.12.2026: Merkzettel fuer das naechste Release - Zielversion 1.4.1.2

- Ab jetzt ist die vereinbarte Zielversion 1.4.1.2. Noch keine Versionierungsdateien geaendert und kein Release erstellt; beim naechsten Versionsabgleich Windows/Setup/Add-in entsprechend behandeln. macOS-Bundle weiterhin mit drei Komponenten 1.4.1, volle Produktversion 1.4.1.2.
- VOR DEM NAECHSTEN RELEASE: Debug-Funktionen und Diagnoseausgaben pruefen und auf das notwendige Minimum reduzieren. Entwicklungs-/Performance-Diagnosen standardmaessig ausschalten; notwendige Fehlerdiagnose erhalten. Noch offen, vor Freigabe gezielt umsetzen und pruefen.
- Grosser nativer Notizeditor bleibt als naechster Feature-Schritt vorgemerkt.

### 08.12.2026: Loeschsicherung im Versionsverlauf kennzeichnen

- Beim Loeschen angelegte Archivstaende werden anhand des bestehenden strukturierten Versionsschluessels (NotizID:delete:...) als Stand vor dem Loeschen mit Datum/Uhrzeit beschriftet. Normale Versionen und vorlaeufige Staende behalten ihre Beschriftung. Keine Daten-/Aufbewahrungs-/Wiederherstellungslogik geaendert. Kein neuer nativer Build.
- Bestehende Versionsclient-Pruefung um Beschriftung einer Loeschsicherung ergaenzt und bestanden; Produktionsbuild, komplette Add-in-Pakete und Testinstaller aktualisiert. Mac-Bundle aus aktueller laufender App geklont, Agentcode inklusive AutoLock erhalten. Installer verwendet aktuellen kanonischen Release-Agenten. Outlook-Sichtkontrolle nach Taskpane-Neuladen offen. Zielversion weiterhin1.4.1.2, kein Release/Push.

### 08.12.2026: Grosser nativer Editor – Teststand 1.4.2.0

- VOR Featurebeginn getesteten Stand ohne Release gepusht: Taskpane main 78e826f, Agent main e09dc3e. Neuer Editorstand danach noch nicht gepusht und nicht veroeffentlicht. Zielversion ersetzt vorher geplante 1.4.1.2: volle Produktversion 1.4.2.0, macOS-Bundle 1.4.2. Debug-Minimierung vor dem naechsten Release weiterhin OFFEN.
- Neues Vergroessern-Symbol links neben Verlauf. Native Fenster: Windows TForm/TEdgeBrowser, macOS NSWindow/WKWebView. editor.html nutzt dasselbe taskpane.js/HTML und dieselbe Notizlogik mit Office-Adapter, ohne Office.js. Schliessen ueber Fenstersymbol oder Editor-Symbol wartet auf Autosave, optionales AutoLock und Versionsabschluss; Speicherfehler halten Fenster offen und bieten Wiederholung/verworfenes Schliessen an. Source-Taskpane fuer dieselbe Notiz waehrenddessen readonly, andere Mails weiter bedienbar, Rueckkehr laedt aktuellen Stand.
- Native Sitzung an Notiz/Token/DB-Generation gebunden. DB-Wechsel/Restore verhindert spaete Schreibzugriffe; fremde Token/Notizen abgewiesen. Eigene Editor-Endpunkte mit explizitem Header und Herkunftspruefung. Native Dateipfade landen ueber vorhandene Dateilink-Persistenz, keine Dateien kopiert oder verschoben. Dateiliste aktualisieren ueberschreibt keinen bearbeiteten Notiztext.
- Windows WebView2Loader x64/x86 offiziell aus Microsoft.Web.WebView2 1.0.4370.26, RCDATA eingebettet; Lizenz unter Resources/Windows/WebView2 und Installer. Installierte Edge WebView2 Runtime erforderlich (VM vorhanden); fehlende Runtime meldet einen Fehler. Mac nutzt System-WebKit. Native Navigation auf eigene Editor-Seite begrenzt, externe Web-/mailto-Links ueber System. Outlook-spezifische Aktionen (andere E-Mail anzeigen/neue E-Mail verfassen) bleiben im Outlook-Taskpane; Editor-Adapter weist darauf hin.
- GEPRUEFT: TypeScript, Produktionsbuild; bestehende Lock/AutoLock/History-Clienttests. Neue Source-Handoff-Tests (Flush, Dirty-Uebergabe, readonly nur aktuelle Notiz, Mailwechselrennen, Rueckkehr). Echter gebauter editor.html-Browsertest fuer Preview/Bearbeitung, Sitzung im Autosave, Dateilistenaktualisierung ohne Textverlust, fehlgeschlagenes Schliessen und erfolgreichen AutoLock-Abschluss. Native Session-Tests Mac bestanden. Native Editor-HTTP-Tests Schema6/7 fuer Sitzungen, falsche Notiz, spaete Saves, Close und Restore-Invalidierung bestanden. Native Fenster auf Windows und Mac mit isolierter DB: echte Seite ready, native Dateipfad-Warteschlange gespeichert, Webview-Vorschau, Speicher-/Schliesshandshake bestanden. Echte Finder-/Explorer-Maus-Drops und Bedienung im Outlook-Host noch Anwenderpruefung. UI-Test-Hilfsendpunkt nur mit MAILNOTES_EDITOR_UI_TEST kompiliert, nicht in Produktionsagenten.
- Windows Release/Debug und Mac ARM64 Release gebaut; Versions-/Lock-/AutoLock-DB-Regressionen Schema6–10 bestanden. Main.res bei Test-/Mac-Builds gesichert/wiederhergestellt. Vollstaendige Add-in-Pakete in VM Resources/AddIn und C:/Program Files/MailNotes/Addin atomar erneuert/verifiziert. Testinstaller: Documents/Codex/2026-12-08-LargeEditor/MailNotesAgent-Setup-1.4.2.0-Test.exe (separater Ausgabeordner).
- Mac normal beendet, vorher App + DB gesichert; kanonische signierte App Library/Application Support/MailNotes/Agent/MailNotesAgent.app aktualisiert, Bundle 1.4.2, Produkt 1.4.2.0, Identitaet de.mailnotes.agent erhalten. Windows-Agent nach normalem /shutdown aktualisiert, gerd/Session1. Laufende Versions-APIs nativeEditor:true und 1.4.2.0, Mac Signatur und editor.html HTTP200 geprueft. Bestehende AutoLock-/Darstellungsoptionen erhalten. Kein Autostart aktiviert.
- Arbeits-/Testscripte, Backups, Binardateien und Belege unter Documents/Codex/2026-12-08-LargeEditor. Neue native Units uNoteEditorSession/uNoteEditorWindow; Frontend nativeEditorBridge/noteEditorClient; wiederholbar npm run test:native-editor. Native UI-Test muss explizit mit DEBUG, MAILNOTES_HTTP_TEST, MAILNOTES_EDITOR_UI_TEST, MAILNOTES_VERSION_TEST sowie eigener DB, Add-in-Kopie und Port48580 gebaut werden. Keine Produktivdateien als Testdaten verwenden.

### 08.12.2026: Aufgabenmenue und Eingabe beruhigt

- Formatierungsleiste fasst Aufgabe offen/erledigt in einem Aufgaben-Dropdown zusammen, mit Auswahl-/Fokusbeibehaltung, Escape, gegenseitigem Schliessen und Viewport-Positionierung wie Listen/H-Menue. Gilt fuer Taskpane und nativen Editor.
- Nach Meldung verzoegerter Eingabe: unveraenderter externer Editorstatus ruft nicht mehr wiederholt die Sperr-Darstellung auf; paintNoteLock setzt contenteditable nur bei echtem Zustandswechsel. Doppeltes paint nach erfolgreichem Autosave entfernt. Moegliche WebKit-Eingabestoerung beseitigt; tatsaechliche Outlook-Tipppruefung durch Anwender offen, keine Behauptung einer vollstaendig reproduzierten Ursache.
- TypeScript/Build, Sperrtests, Handoff-Polling ohne erneutes Paint und echter gebauter Editor mit MutationObserver (Autosave darf contenteditable nicht anfassen) bestanden. Vollstaendige Add-in-Pakete und Windows-Testinstaller erneuert; keine native Neukompilierung, kein Commit/Push/Release. Agenten blieben fuer diese Eingabekorrektur laufen. Mac-App als vollstaendige signierte Kopie atomar ersetzt, altes unveraendertes Bundle fuer den laufenden Prozess behalten (MailNotesAgent.before-input-fix-20261208-103150.app). Nach dessen spaeterem normalem Ende kann diese Sicherung archiviert/entfernt werden. Live- und eingebettetes Add-in identisch.
### 08.12.2026: Maillinks aus dem externen Editor

- openMailNotesLink erkennt nativen Modus und stellt den unveraenderten mailnotes:-Link in eine an die Editor-Sitzung gebundene Agent-Warteschlange. Das zugehoerige Outlook-Taskpane uebernimmt ihn genau einmal und verwendet die bestehende Aufloesung, EWS-Kandidaten, Postfachpruefung und Reparaturlogik. Native Office-Shim-Fehler werden nicht mehr als fehlgeschlagene Outlook-Aufrufe fuer diese Links verwendet. Urspruengliche Editor-Notiz bleibt gepinnt und offen.
- POST /editor/mail-link sowie /editor/mail-link/take verlangen bestehenden Editor-Header/erlaubte Herkunft und gueltige Sitzung/DB-Generation. Nur mailnotes:-URLs, maximal4096Zeichen. Einmalige atomare Uebernahme, 60s Gueltigkeit, Schliessen/andere Sitzung verwirft den Auftrag. Feedback im Editor. Outlook-Taskpane muss fuer die Uebergabe geoeffnet bleiben; nach Update erst Taskpane neu laden, dann Editor oeffnen.
- HTTP-Tests Schema6/7 fuer Queue, Pending-Flag, exakten Link, einmalige Uebernahme und unzulaessige URL bestanden. Clienttest uebergibt Link einmal an bestehende Outlook-Funktion; echter gebauter Editor klickt einen gespeicherten Maillink in Links-Liste und uebergibt richtige Kennung. TypeScript/Build und vorhandene Editor-/Lock-/AutoLock-/History-Regressionspruefungen bestanden. Windows Release/Debug und Mac ARM64 Release neu gebaut. Modelltestquelle erweitert und synchronisiert. Echter Outlook-Endtest durch Anwender steht aus.
- Anwender hat externen Editor vor Update ausdruecklich geschlossen. Agenten werden fuer diese native Korrektur nach Sicherung normal aktualisiert/neugestartet, komplette Add-in-Pakete und Windows-Testinstaller erneuert. Version1.4.2.0, kein Push/Release. Details/Backups/Builds weiter Documents/Codex/2026-12-08-LargeEditor.
### 08.12.2026: Gemeinsamer Schreibschutz und Postfachdialog â€“ BEREIT, Agent-Aktualisierung wartet

- Cross-Mailbox-Dialog: Buttonzeile darf umbrechen, Mindestbreiten/Flex-Basis statt zu kleinem Abbrechen-Button. Labels auf 250/320px Dialogbreite im echten gebauten HTML ohne Ueberlauf geprueft.
- Externer Editor bisher nur in ausloesendem Taskpane readonly. GET /note liefert jetzt isExternallyEdited; neue Source-Fenster uebernehmen dies beim Laden. GET /editor/state mit bisherigem Header/Herkunftscheck erlaubt weitere Statusabfragen ohne Sitzungstoken. Client beobachtet nur aktuelle Notiz, behandelt Mailwechsel/verspaetete Antworten und gibt bei externer Beendigung wieder frei. Lokale Dirty-Entwuerfe werden beim Freigeben nicht automatisch ueberschrieben. Wiederholte Statusantworten veraendern contenteditable nicht.
- Agent erzwingt ausschliessliche Bearbeitung durch externe Sitzung fuer Save/Delete/Favorit/Lock/History-Restore/Dateilinks/Backlinks. Native Bridge fuegt same-origin-Fetches den Besitzer-Header X-MailNotes-Editor-Session hinzu; keine Weitergabe an fremde Origins. Schreibzugriffe ueber alternative MessageID-Zuordnung ebenfalls geschuetzt. Bestehende eigentliche Notizsperre bleibt unabhaengig bestehen.
- BESTANDEN: TypeScript, Clienttests fuer neues Fenster, Erstlade-Status, Statuswechsel/Freigabe, unveraenderte Polls und Dirty-Erhalt; echter Editor mit Besitzerheader/Autosave, Maillink/Leerzeichen und Dialog-Layout. HTTP Schema6/7 fuer fremdes Speichern/Loeschen/Favorit/Lock/Dateilink/Restore abgewiesen, Besitzer bleibt berechtigt, alle Fenster nach Close wieder frei. Bestehende Lock/AutoLock-Clienttests und DB-Versionsregressionen bestanden. Windows Release/Debug und Mac ARM64 Release gebaut. Vollstaendiger Windows-Testinstaller vorbereitet; signiertes Mac-App-ZIP unter 2026-12-08-LargeEditor/Bereit-zum-Aktualisieren/MailNotesAgent-1.4.2.0-Schreibschutz.zip.
- NOCH NICHT als neuer Agent installiert: asynchrone Rueckfrage an Anwender zum Schliessen des externen Editors ist offen. Agenten werden erst danach regulÃ¤r aktualisiert/neugestartet, damit keine laufende Bearbeitung verloren geht. Mac-Live-Add-in durch normalen Build bereits neu, Windows-Repo-Add-in/Installer vorbereitet, kanonische laufende native Agenten noch vorheriger Stand. Nach Rueckmeldung InstallMac.py und FinishVM.ps1 ausfuehren, anschliessend Version/Pakete verifizieren und diesen Status ergaenzen. Kein Commit/Push/Release, Version1.4.2.0.
- BEREITSTELLUNG GEMEINSAMER SCHREIBSCHUTZ ABGESCHLOSSEN: Anwender bestaetigte Editor geschlossen (oko). Mac und Windows normal nach Sicherung aktualisiert/neugestartet, vollstaendige Add-in-Pakete und Testinstaller erneuert; laufende Agenten1.4.2.0 und neuer /editor/state-Endpunkt verifiziert, Mac-Signatur geprueft. Vorherigen Wartevermerk damit erledigt. Outlook-Sichttest nach Neuladen aller Taskpanes steht noch aus.

### 08.12.2026: Mailwechsel startet wieder mit Vorschau

- Anwender klaerte: neue Mail erschien sofort im Markdown-Bearbeitungsmodus, keine unerwartete Entsperrung. clearCurrentMailDisplay setzt jetzt noteMarkdownEditing=false, zeigt Vorschau/versteckt Eingabe und schliesst Toolbar/Menus/Autocomplete. Der gespeicherte IsLocked-Status wird weiter separat beim Laden angewendet. Keine Aenderung an Speicher-/Versions-/AutoLock-Logik.
- WVL spaeter als Erledigt ist absichtlich moeglich (vorzeitig erledigt); Termin bleibt grau sichtbar. DB-Query geprueft: erledigte Notizen zaehlen nicht als aktive/zukuenftige/faellige WVL und werden nicht benachrichtigt. Keine WVL-Datenaenderung vorgenommen.
- TypeScript/Build, AutoLock-Client und echter Editor-Seitentest bestanden. Vollstaendige Mac-/Windows-Add-in-Pakete und Testinstaller aktualisiert, laufende Agenten nicht beendet. Mac-Paket atomar signiert ausgetauscht, alte vollstaendige App fuer laufenden Prozess behalten (before-input-fix-20261208-120707.app). Kein nativer Build, Commit, Push oder Release. Echte Mailwechsel-Pruefung im Outlook nach Panel-Neuladen durch Anwender offen.
### 08.12.2026: Leere Statuszeilen ausblenden

- setText verwendet fuer mail-link-status und autosave-status leeren Text statt Gedankenstrich, andere Platzhalter bleiben unveraendert. CSS blendet beide leeren Elemente vollstaendig aus, wodurch reservierte Hoehe/Flex-Abstaende entfallen. Initiales Link-Status-Markup ohne Whitespace; aria-live fuer Link-Rueckmeldungen ergaenzt. Echte Erfolgs-/Fehler-/Speichermeldungen bleiben sichtbar.
- TypeScript/Produktionsbuild und bestehender Editor-Browsertest bestanden. Vollstaendige Mac-/Windows-Add-in-Pakete und Windows-Testinstaller aktualisiert, laufende Agenten nicht beendet, kein nativer Compilerlauf/Push/Release. Mac-App atomar signiert ausgetauscht, alte vollstaendige App fuer laufenden Prozess behalten (before-input-fix-20261208-125550.app). Taskpane neu laden, offenen grossen Editor bei Gelegenheit schliessen/neu oeffnen.
### 08.12.2026: Auch nach bewusstem Entsperren automatisch wieder sperren

- Anwender klaerte: nur entsperrt/gelesen, kein Text geaendert. Bisher ausdruecklich kein AutoLock dafuer; Regel jetzt erweitert: erfolgreiches manuelles Entsperren merkt Abschlussabsicht (NoteAutoLock.unlocked), sodass aktive Option bei Verlassen/Mailwechsel ohne Textaenderung wieder sperrt. Reines Laden/Lesen einer sonst offenen Notiz loest weiterhin keinen Abschluss aus. Opt-out bleibt wirksam. Einstellungslabel angepasst: Nach Bearbeitung oder Entsperren automatisch sperren; bestehender INI-Schluessel AutoLockAfterEdit bleibt unveraendert.
- Gesperrt/entsperrt-Erfolgshinweise verschwinden nach2000ms. Zentraler Statustimer wird bei jeder neuen Meldung verworfen; alter Timer kann keinen spaeteren Fehler-/Speicherhinweis loeschen. Fehler bleiben sichtbar. Kein Aenderungsaufruf an Versionshistorie allein wegen Entsperren.
- TypeScript/Build, AutoLock-Regressionspruefung mit neuem Fall Entsperren-ohne-Textaenderung, manuelle Sperrtests inkl. Statustimer/neuere Fehler sowie echter Editor-Seitentest bestanden. Vollstaendige Mac-/Windows-Add-in-Pakete und Testinstaller erneuert; Agenten nicht beendet, kein nativer Compilerlauf/Commit/Push/Release. Signiertes Mac-Bundle atomar aktualisiert, vorherige App fuer laufenden Prozess behalten (before-input-fix-20261208-130335.app). Nach Taskpane-Neuladen echten Mailwechsel durch Anwender testen.
### 08.12.2026: Trennlinie bei Leerzeichen/Leerzeilen-Auswahl

- Trennlinie hatte weiterhin konservative Single-TextNode-Pruefung; bei Auswahl ueber mehrere DOM-Knoten/Leerzeilen passierte nichts. Eigene applyNoteMarkdownRule arbeitet nun mit bestehenden Text-/Auswahloffsets, unabhaengig von DOM-Knotengrenzen. Rein leere markierte Zeilen werden durch --- ersetzt; vorhandener Text wird erhalten und bekommt Trennlinie darunter. Leerzeilen grenzen --- fuer eindeutiges Markdown ab, Cursor danach, normaler Autosave. Gesperrte/extern bearbeitete Notizen bleiben geschuetzt.
- TypeScript/Build und echter gebauter Editor-Seitentest bestanden, erweitert um Toolbar-Klick bei Leerzeichen ueber zwei Textknoten sowie markierte Leerzeile mit Nachbartext; kein Textverlust. Vollstaendige Mac-/Windows-Add-in-Pakete und Testinstaller erneuert; Agenten nicht beendet, keine native Neukompilierung, kein Commit/Push/Release. Nach Taskpane-Neuladen bzw. erneutem Oeffnen des grossen Editors Anwenderpruefung offen.
### 08.12.2026: Release 1.4.2.0 vorbereitet

- Anwender autorisiert Push beider Repositories und oeffentlichen regulaeren Release v1.4.2.0. Add-in-Quellstand 671f219, finaler sauberer Build gebuendelt. Release Notes und ausfuehrliche Windows-Pruefliste in Documentation sowie als Download vorgesehen. Alle heutigen Editor-/Sperr-/Darstellungs-/Formatierungsanpassungen enthalten.
- Release-Aufraeumen: zusaetzliche Legacy-Ablaufprotokolle im Produktionsagenten an Debug.Enabled gebunden, Fehlerprotokoll bleibt. Neue Installationen Diagnose standardmaessig aus; persoenliche explizite Einstellungen unveraendert. Leere Datenbankvorlage und Erzeugungsskript auf Schema13 inkl. IsLocked aktualisiert, Integritaet/leere Mail-/Notiztabellen geprueft.
- Finale Windows/Mac-Release-Builds und Versions-/Lock-/AutoLock-/Editor-HTTP-Tests bestanden. Add-in: TypeScript, nativer Editor/Handoff/Dateipfade/Speicherfehler/Safe-Close/Spaces-Rule, Sperren/Timer/AutoLock, Historie und Office-MicrosoftAjax-Markdown bestanden. Windows-Setup und Mac-DMG neu erstellt, Vorlagen und Paketversionen geprueft. Native Tests verwenden eigene Datenbanken. Laufende Entwicklungsagenten nicht fuer diesen Release beendet; offizielle neue Binaerdateien liegen unter Documents/Codex/Releases/1.4.2.0.
- Nach diesem Commit: Branch/Tag pushen, Release-Assets samt SHA256 auf GitHub hochladen, dann oeffentlich als Latest markieren und ohne Anmeldung pruefen. Ausfuehrlicher manueller Windows-Test fuer morgen geplant. Noch keine pauschale Behauptung, alle manuellen Windows-Faelle seien abgeschlossen.
### 09.12.2026: Eigenstaendige Desktop-Haftnotizen (Prototyp, kein Release)

- Anwender autorisiert Umsetzung unabhaengiger Kopien aus dem grossen nativen Editor. 8 dezente Hintergrundfarben dort waehlen/vorschauen, dann Als Haftnotiz kopieren. Text/Markdown und eingebettete PNG/JPEG werden physisch kopiert; keine Synchronisation und keine Uebernahme von WVL, Erledigt, Favorit, Sperre oder Versionshistorie. Web-/Mail-Links im Text/Linkfeld werden kopiert, native Dateiverknuepfungen nicht.
- Native Fenster auf Mac/Windows: eigene Autospeicherung mit Revisionsschutz/atomaren JSON-Dateien, Hintergrundfarbe, optional immer im Vordergrund, Bezug zur Quellmail, Schliessen blendet aus, separates bestaetigtes Loeschen. Groesse/Position und sichtbar/ausgeblendet bleiben erhalten, sichtbare Zettel oeffnen beim Agentstart wieder. Uebersicht ueber Agentmenue Haftnotizen und Taskpane-i, auch fuer ausgeblendete Kopien. Quellmail-Aufruf wird an ein offenes MailNotes-Taskpane im passenden Outlook-Postfach uebergeben.
- Speicher unabhaengig von SQLite unter TAppPaths.DataDirectory/StickyNotes, pro GUID note.json + images. Keine DB-Schemaaenderung. WICHTIG: bestehende SQLite-Sicherungen enthalten diese separaten Haftnotiz-Dateien derzeit NICHT; fuer vollstaendige Sicherung StickyNotes-Ordner zusaetzlich sichern. Noch keine Versionierung/Datei-Drops in Haftnotizen.
- Neue Units uStickyNotes/uStickyWindows; Erweiterung generischer Editor-Host/Sitzung, HTTP sticky API, Cap stickyNotes, Traymenues. Neue Frontendmodule stickyNotes/stickyPalette/sticky-manager; grosse Editorseite wird wiederverwendet, Sticky-Adapter routet Speichern/Bilder ausschliesslich zum eigenen Store und unterbindet Source-Metadaten-Refresh. Vorhandene Mailnotizen bleiben beim Bearbeiten/Loeschen der Kopie unveraendert.
- Mac: automatische NSWindow-Tabs ausdruecklich deaktiviert (sonst uebernahm neuer Zettel die Editorfenstergroesse), initiale Geometrie-Rueckmeldungen unterdrueckt. Windows: Position poDesigned statt automatischem Zentrieren; beim Wiederoeffnen frischer WebView-Host, damit spaete Verbindungsabbruch-Meldung des alten Fensters nicht die neue Sitzung auf Fehler setzt.
- Pruefungen bestanden: TypeScript, Produktionsbuild/Paketvalidierung, bestehender echter Editor-Seitentest erweitert um Kopierbutton und native Owner-ID, eigenstaendiger Sticky-Seitentest (Richtext, isoliertes Autosave, Palette/Pin, Quellmail, Schliessen), Uebersicht (Oeffnen/Loeschbestaetigung), Windows/Mac-Storetests (Text/Bildkopie, atomarer Konflikt/fehlende Bilder, Persistenz, Pfadvalidierung, Loeschen), Sticky-HTTP gegen Schema6/7 inkl. Quellnotizloeschung/Bildabruf, Agent-Neustart, Ausblenden/Oeffnen/Loeschen. Echte WKWebView- und WebView2-Fenstertests mit isolierter DB/Port48580: Ready, Farbe/Pin, Screenshot, Safe-Close, Wiederoeffnen mit frischem Token, kompakte420x480, Windows gespeichertePosition. Keine pauschale Behauptung manueller Outlook-/Dauerlauftests.
- Native UI-Testausstieg meldet auf Mac weiterhin eine objc_disposeClassPair/KVO-Warnung beim Prozessende; Test erfolgreich beendet, kein Absturz. Als technischer Folgepunkt bei Host-Lebensdauer beobachten.
- Arbeitsordner /Users/gerd/Documents/Codex/2026-12-09-StickyNotes enthaelt Quellen, Skripte und Testergebnisse. Mac-Testbuild am kanonischen Ort Library/Application Support/MailNotes/Agent/MailNotesAgent.app installiert, signiert, DB/App vorher gesichert; Bundle-ID de.mailnotes.agent und Benutzereinstellungen erhalten. Windows-Testpaket/Installation gesondert unten protokolliert. Version vorerst1.4.2.0-dirty, kein Push/Tag/Release fuer dieses Feature autorisiert/ausgefuehrt.

- Abschluss Windows: TatsÃ¤chlich laufend war noch die installierte1.4.0.0 unter C:\Program Files\MailNotes\Agent, NICHT der Entwicklungs-EXE-Pfad. Ersten zusaetzlichen Startversuch normal per Fenster-Schliessen in interaktiver Sitzung beendet. Installierten Agenten regulaer mit /shutdown beendet, vorher SQLite-Backup und alte installierte EXE separat gesichert, gepruefte neue EXE am tatsaechlichen Installationsort ersetzt/normal unter gerd gestartet. Genau ein Agent, Version1.4.2.0 mit stickyNotes-Cap, vollstaendige installierte und VM-Resources-Add-in-Pakete samt Build-ID/Hashes bestaetigt. Entwicklungs-EXE ebenfalls aktualisiert, aber nicht parallel starten! Testinstaller MailNotesAgent-Setup-1.4.2.0-Haftnotizen-Test.exe im Arbeitsordner, kein oeffentlicher Release/Push.
- Native Projektordner im VM-Zugriff hat momentan kein erkennbares Git-Arbeitsverzeichnis (git diff/status dort nicht moeglich). Quellen/Tests/Package/HANDOFF sind im autoritativen Buildordner aktualisiert und zusaetzlich im Mac-Arbeitsordner gesichert; vor spaeterem Push bestehendes natives Repository lokalisieren. Frontend Git-Diff/Whitespace-Check sauber. Keine Git-Initialisierung oder Aenderung bestehender Repositories dafuer vorgenommen.

### 09.12.2026: Haftnotizen kompakt, Dateiverknuepfungen, Windows ohne Titelleiste

- Kopfzeile jetzt gemeinsam: Betreff links, kleine konsistente Pin/Mail/Papierkorb/Schliessen-Symbole mit Hints sowie Farbkreis ganz rechts. Betreff bis zwei Zeilen, voller Betreff als Hint. Standard jedes neu geoeffneten grossen Editors ist Weiss (#ffffff), keine Uebernahme der letzten globalen Farbwahl. Bereits gespeicherte Haftnotizfarben bleiben erhalten; aktuelle Auswahl wird beim Kopieren uebernommen.
- Aeussere Scrollleisten entfernt, Textbereich intern per Rad/Trackpad/Tastatur scrollbar, auch bei langen Texten. Flex-Layout haelt Kopf und kompakte Mail-/Dateilinks sichtbar, Footer liegt im Dokumentfluss und kann keine Dateilinks ueberdecken. Permanenter Erklaerungstext entfernt, Erfolgs-/Fehlerrueckmeldungen weiterhin verfuegbar. Dateiliste/Untertitel kleiner, keine leeren Untertitelabstaende.
- Windows-Haftnotizen ohne native Titelleiste (Manager und grosser Editor unveraendert). Verschieben ueber freie Kopfzeile, native Groessenaenderung an Kanten/Ecken, Alt-Tab-Fenstername weiter gesetzt. WS_THICKFRAME + WM_NCCALCSIZE/WM_NCHITTEST; Ziehen als Hauptthread-Kommando, kein UI-Aufruf im HTTP-Thread. Caps stickyFileLinks, Session.borderless fuer passenden Client.
- Dateiverknuepfungen werden als eigene Pfad-/Plattform-Liste in Haftnotiz-JSON kopiert, Dateien selbst nicht kopiert. Anzeigen, Erreichbarkeitspruefung, Oeffnen, Pfadkopie, Entfernen wirken nur auf Haftnotiz. Aeltere Kopien ohne fileLinks-Feld erfassen bei erstem Laden einmalig die dann noch vorhandenen Verknuepfungen der Quellnotiz; danach keine Synchronisation. Fehlende/verschobene Dateien werden wie im bisherigen Editor gemeldet.
- Tests bestanden: TypeScript, Produktionsbuild/Paketvalidierung, echter Editor-Browsertest inkl. weissem Default trotz alter gespeicherter Creme-Vorgabe; Sticky-Seitentest mit Dateilinkdarstellung, gemeinsamer Kopfzeile, SVG/Hints, Farbkreisposition, ohne aeusseren Scrollbar, Footer ohne Ueberdeckung und langem scrollbar bleibendem Text. Storetests Windows/Mac inkl. einmaliger Ergaenzung aelterer Kopien; HTTP-Tests Schema6/7 pruefen unabhaengige Dateipfade, fehlende Datei und Entfernen ohne Aenderung der Quellverknuepfungen. Echte WKWebView-/WebView2-Tests erfolgreich, Windows prueft fehlenden WS_CAPTION und HTBOTTOMRIGHT fuer Groessenaenderung sowie Wiederoeffnen/Position.
- Native Builds fuer beide Systeme erstellt. Mac am kanonischen Ort aktualisiert, Signatur/Build-UUID und komplette eingebettete/live Add-in-Pakete geprueft. Vorher SQLite, App und vorhandenen StickyNotes-Ordner separat gesichert. Windows-Testinstaller neu erstellt; installierte Agent-EXE unter C:\Program Files\MailNotes\Agent aktualisiert, keine parallele Entwicklungsexemplare gestartet. Benutzereinstellungen/Autostart unveraendert. Kein Release/Push fuer diese Aenderung.
- Hinweis bleibt: automatische SQLite-Sicherungen enthalten die separaten Haftnotiz-JSON/Bilder weiterhin NICHT. Die vor dieser Umstellung erzeugten Haftnotiz-ZIPs sind eine gesonderte manuelle Vorsicherung, keine neue automatische Backup-Funktion.

### 09.12.2026: Auch Mac-Haftnotizen ohne sichtbare Titelleiste

- Bestehendes NSWindow verwendet FullSizeContentView (1 shl15), titleVisibility=Hidden und transparente Titelleiste. Der gemeinsame native Titelleistenzweig wird ausgeblendet, ohne den Webinhalt zu verstecken. Intern bleibt das bewaehrte titled/resizable Fenster fuer Tastaturfokus und native Groessenaenderung erhalten. Grosser Editor und Haftnotizverwaltung behalten ihre gewohnten Fensterrahmen.
- Session.borderless jetzt auch auf Mac aktiv, bestehende HTML-Kopfzeile loest /sticky/drag aus. Ein lokaler AppKit-Mausmonitor merkt nur den letzten echten MouseDown des zugehoerigen Fensters; performWindowDragWithEvent nutzt dieses Originalereignis. Nach bereits erfolgtem MouseUp wird kein Drag gestartet. Monitor wird vor Zerstoerung des Hosts synchron entfernt, gespeichertes NSEvent und Titelleistenansicht explizit freigegeben.
- Ereignismonitor als explizites Blocks-ABI-Literal mit cdecl-Invoke und unveraenderter nativer Ereignisrueckgabe, stabiler Descriptor und roher Owner-Pointer. AppKit kopiert den Stackblock; Owner lebt bis nach removeMonitor. Kein dauerhaftes Klassentauschen am beobachteten NSWindow, keine neue native Bibliothek/Installation oder neue Berechtigung erforderlich.
- Isolierter echter WKWebView-Test bestanden: komplette420x480-Papieransicht (Retina-Snapshot840x960, ohne reservierte native Titelhoehe), ausgeblendete Leiste, Fokus/Resize-Eigenschaften, registrierter Mausmonitor samt anwendungslokalem Testereignis, Pin/Farbe, Safe-Close und Wiederoeffnen. Kuenstliche Testereignisse werden nach Erfassung konsumiert, damit sie nicht als Betriebssystem-Mausklick an WebKit weitergereicht werden. Produktionsmonitor gibt originale Ereignisse weiter. Kein Test an Anwendernotizen. Bestehende objc_disposeClassPair/KVO-Warnung beim Testprozessende bleibt separat beobachtet.
- Quellenzwischenfall: Im Add-in-Ordner /Users/gerd/MailNotes fehlten unerwartet Quell-/Konfigurationsdateien; Anwender verneint eigene Aenderungen, Ursache nicht geklaert. Git-Metadaten gesichert, aktueller Quellstand aus HEAD671f219 plus den aufgezeichneten eigenen Aenderungen rekonstruiert, zuletzt ausgelieferte CSS vollstaendig aus dem installierten Paket gesichert. 73 fehlende Dateien zurueckgelegt, vorhandene abweichende Dateien nicht ueberschrieben. TypeScript, webpack und Editor-/Sticky-Browsertests bestanden, urspruengliches Projekt wieder lauffaehig. Nichtversionierte historische Hilfsdateien sind nicht pauschal als wiederhergestellt zugesichert. Aktive Notizdaten in Library/Application Support waren nicht betroffen.
- Wiederherstellung und Sicherungen unter Documents/Codex/2026-12-09-StickyNotes/Recovery: frontend-git.zip, FrontendSources-validated.tgz, frontend-working-changes.patch, recovery-result.json. Unvollstaendiger frueherer Archivversuch als .incomplete markiert, nicht als Sicherung verwenden. Kein Reset/Commit/Push/Release. Vor Aktualisierung hat Anwender alle Mac-Haftnotizen und grossen Editor geschlossen.

### 09.12.2026: Haftnotizen auswaehlen, einklappen und wieder oeffnen

- Cmd+A im nativen Mac-WKWebView explizit verarbeitet und an den gemeinsamen Editor weitergereicht. Cmd/Ctrl+A selektiert nur den Notiztext (bzw. das aktive Eingabefeld), nicht Betreff/Bedienung/Dateiverweise. Bestehende Formatierung und Kopieren bleiben nutzbar.
- Doppelklick auf Betreff/Kopfzeile klappt die Haftnotiz auf einzeilige Kopfhoehe ein; erneuter Doppelklick stellt vorherige Hoehe wieder her. Linke/obere Kante bleibt auf Windows und Mac erhalten (Mac-Koordinaten von unten korrekt umgerechnet). Gefaltet-Zustand und ausgeklappte Hoehe persistent. Kein neuer Inhaltsstand/Versionsdatum durch Fensteraktionen. Verschieben beginnt erst nach mindestens4px Mausbewegung; einfacher/Doppelklick startet keinen nativen Drag.
- Schliessen blendet eine Haftnotiz ausschliesslich aus; Kopie samt Inhalt/Bildern/Dateiverweisen bleibt erhalten. Papierkorb aus Zettelkopf entfernt. Dauerhaft loeschen nur explizit ueber Verwalten mit Bestaetigung, Beschriftung Dauerhaft loeschen. Geschlossene Kopien in Verwaltung als Geschlossen bezeichnet.
- Menueleisten-/Trayicon > Haftnotizen zeigt alle gespeicherten Kopien nach Betreff. Haken = geoeffnet; Auswahl oeffnet geschlossene Kopie wieder bzw. holt offene nach vorne. Verwalten ... am Ende oeffnet die vorhandene Uebersicht. IDs werden stabil zugeordnet (Mac representedObject, Windows eigener Befehlsbereich); keine Abhaengigkeit von einer veralteten Listenposition.
- Geprueft: TypeScript, Produktionsbuild, Add-in-Paketpruefsummen; echter Browser-Seitentest fuer Textauswahl, Doppelklick, Drag-Schwelle, Kopie/Autosave, Farbe/Pin, keine Loeschaktion im Kopf, Close; bestehende Editor- und Verwaltungstests. Storetests fuer Falten/Entfalten, Top-Kante, Neustart/Persistenz und unveraenderte Inhaltsrevision. HTTP-Tests auf Schema6/7 fuer unabh. Kopie/Speichern/Bilder, Konflikte, Original-Loeschung, Hide/Reopen und Quellmail. Echte WKWebView-/WebView2-Fenstertests pruefen Falthoehe, Position, Wiederherstellung und sicheren Close; Wiedereroeffnung dieses Mal ueber echte native Menueaktion und Mac-Cmd+A-Handler. Alle bestanden. Bekannte KVO-Abbauwarnung nur beim Mac-Testprozessende weiterhin beobachtet, kein Testabsturz.
- Nach ausdruecklicher Rueckmeldung Alles geschlossen auf Mac und Windows installiert. Vorherige App/EXE, SQLite-DB und vorhandene separate StickyNotes-Dateien gesichert. Installierter Mac-Build per UUID/Signatur sowie eingebettetes und Live-Add-in per Inhalt geprueft; Windows eine laufende installierte EXE, Hashgleichheit und komplette Live/Resources-Pakete bestaetigt. Testinstaller im Arbeitsordner aktualisiert. Keine Versionsanhebung, kein Release und kein Push angefordert/vorgenommen.
- Zusaetzliche Meldung des Anwenders zu loeschbarer Notiz im neuen Outlook-Fenster geklaert: Automatisches Sperren war auf dessen Testsystem nicht aktiviert. Keine Aenderung am Sperrverhalten vorgenommen. Bestehende UI-/AutoLock-Tests bestanden; Agent/DeleteNote erzwingt RequireNoteUnlocked unabhaengig vom Fenster. Mac-Opt-in blieb unveraendert aktiviert; Windows-Praeferenzen ebenfalls nicht umgestellt.

### 09.12.2026: Strg+Klick auf Haftnotiz-Schliessen
- Strg+Klick (Mac Ctrl+Klick) auf Schliessen bietet dauerhaftes Loeschen der eigenstaendigen Kopie mit Bestaetigung an. Normaler Klick blendet weiterhin nur aus. Hint nennt das Kuerzel. Eingeklappte Notiz wird vor Rueckfrage aufgeklappt; bei Abbrechen bleibt sie bestehen. Vor bestaetigtem Loeschen ausstehendes Speichern abschliessen; Speicherfehler verhindert Loeschaufruf. Quellnotiz bleibt unberuehrt.
- Mac Control-Klick kommt als contextmenu-Ereignis: gezielt abgefangen, nur mit Ctrl und nur auf Schliessen; normaler Rechtsklick bleibt unveraendert. Mehrfachausloesung waehrend Rueckfrage durch gesperrten Button verhindert.
- TypeScript, Produktionsbuild/Paketpruefsummen und Browsertests bestanden: normales Hide ohne DELETE, Ctrl-Klick/Abbrechen ohne Close/DELETE, Mac-contextmenu/BestÃ¤tigung mit vorherigem Expand und DELETE nur der Kopie. Bestehender nativer Editor-Seitentest bestanden. Ausschliesslich Frontend-Aenderung, keine Agent-Neukompilierung noetig. Mac Live-/App-Paket und Windows Live-/Resources-Paket plus Testinstaller aktualisiert, keine Versionsanhebung/Push/Release.

### 09.12.2026: Aktiver Pin gefuellt und direkte Desktopkopie vom Taskpane
- Aktiven Pin im Haftnotizkopf zusaetzlich dunkelblau gefuellt; Nadel bleibt klar als Linie erkennbar. Ausgeschaltet weiterhin graue Kontur.
- Strg+Klick (Mac Ctrl+Klick, incl. contextmenu-Sonderbehandlung) auf Editor-Symbol erstellt direkt eine unabhaengige weisse Haftnotiz ohne den grossen Editor zu oeffnen. Hint nennt Shortcut. Normalklick behaelt Editor-Oeffnen/Schliessen. Speicherung zuerst abschliessen; Mailwechsel/fehlgeschlagenes Speichern verhindern falsche/stale Kopie. Kopieren schliesst keine aktuelle Versionssitzung und uebertraegt keine Editor-/AutoLock-Ownership.
- Neue ausdrueckliche Cap stickyDirectCopy und Route POST /sticky/create-direct: identische physische Kopie von Text/Bildern/Dateiverweisen wie aus dem Editor. Origin/Sticky-Header und vorhandene echte Notiz erforderlich; fremde laufende Editorsitzung ueber RequireEditorWrite gesperrt (423). Aktive Editorsitzung zuerst normal schliessen, damit deren finaler Stand verwendet wird. Gesperrte gespeicherte Notiz darf gelesen/kopiert werden; Quellnotiz bleibt unveraendert. Alter Create-Pfad benoetigt weiter seinen Editor-Session-Token.
- Windows/Mac-Agenten gebaut. Browser-/Clienttests fuer gefuellten Pin, Normalklick, Direktkopie ohne Editoruebergabe/History-Close, MacCtrl-Klick, Speichern fehlgeschlagen und Mailwechsel bestanden. Vorhandene native Editor-Seiten- und Aktivierungsklicktests bestanden. Erweiterte HTTP-Tests auf Schema6/7 fuer Direktkopie ohne Editor, fehlenden Header/fremden Origin, Text/Bilder und Ablehnung bei offenem fremden Editor bestanden; unabhaengige Dateien/Images/Close/Reopen/Deletion weiter bestanden.
- Nach ausdruecklichem Alles geschlossen neue Agenten und komplette Add-in-Pakete auf Mac/Windows installiert, vorher App/EXE, DB und separate Haftnotizen gesichert. Laufende Programme/Cap, Windows-Hash und Live-/Resources-Paketpruefsummen kontrolliert; Testinstaller aktualisiert. Quellen separat als FrontendSources-direct-copy-validated.tgz gesichert.
- Versionsfrage: Empfehlung1.5.0.0 wegen eigenstaendiger Desktop-Haftnotizen, Anwenderentscheidung noch ausstehend. Version daher weiterhin1.4.2.0-Prototyp, kein Push/Release und keine stille Anhebung.

### 09.12.2026: Version1.5.0.0, Schliesszeit und Farbpalette eingeklappter Kopien
- Anwender bestaetigt1.5.0.0. Aktive Delphi-Versionseigenschaften (Win File/ProductVersion1.5.0.0, Mac CFBundleVersion/ShortVersion1.5.0), AppInfo-Rueckfall, Inno-Setup, Frontend-Konfiguration, npm/Lockfile und beide Add-in-Manifeste angehoben. Historische Releases/Tests und Fremdbibliotheksversionen unveraendert. Vorherige aktive Versionsdateien unter Before1500 gesichert. Kein Push oder oeffentlicher Release angefordert.
- Haftnotiz-Store speichert closedUtc (UTC) beim ausdruecklichen Uebergang sichtbar nach geschlossen. Wiederholtes Hide, Farbe/Pin und Wiedereroeffnen veraendern diesen Zeitpunkt nicht. Beim erneuten spaeteren Schliessen neu gesetzt. Geoeffnete Kopien zeigen Geoeffnet; geschlossene mit Zeit zeigen Geschlossen Â· lokales Datum, Uhrzeit Uhr. Aeltere Kopien ohne protokollierte Schliesszeit bleiben ohne Datum: kein Rueckschluss aus Inhalts-Aenderungsdatum, keine erfundenen Zeitpunkte. Keine DB-Schemaaenderung, optionales JSON-Feld.
- Farbpalette passte physisch nicht in das auf Kopfhoehe reduzierte native Fenster. Klick auf Farbe klappt den Zettel fuer die Auswahl voruebergehend auf; Wahl, Escape oder Klick ausserhalb klappt ihn wieder auf Kopfhoehe zurueck. Andere Kopfaktionen warten die Rueckkehr ab. Normale ausgeklappte Zettel behalten Groesse. Escape fuer sichtbare Farbpalette frueh abfangen, damit es nicht gleichzeitig die ganze Haftnotiz schliesst.
- Geprueft: Windows/Mac-Storetests fuer Zeitstempel/Persistenz, wiederholtes Hide/Options/Reopen; HTTP-Tests Schema6/7 fuer Kopie/DirectCopy/Speichern/Dateien/Bilder/Hide/Reopen. Browser-Tests fuer Farbauswahl aus gefaltetem Zustand samt Rueckkehr nach Wahl/Escape, aktiv gefuellten Pin, normalen Close und bestaetigtes Ctrl-Loeschen; Verwaltung mit gueltiger Zeit, geoeffneter Kopie und Altdaten ohne Zeit. TypeScript, Produktionsbuild/Paketpruefsummen, bestehende Editorclient-/Native-Editorseiten- und Aktivierungsklicktests bestanden. Escape-Test verwendet ein abbrechbares reales Tastaturereignis, damit preventDefault korrekt modelliert wird.
- Nach ausdruecklichem Alles geschlossen neue Agenten1.5.0.0 und Add-in-Pakete auf Mac/Windows bereitgestellt, App/EXE, DB und separate Haftnotizen zuvor gesichert. Win FileVersion/ProductVersion des Agenten und Testinstallers sowie laufender API-Stand1.5.0.0 kontrolliert; Mac normalisierter API-Stand1.5.0.0 und Bundle1.5.0. Signaturen, Paketpruefsummen und Windows-Hash geprueft. Neues Testsetup MailNotesAgent-Setup-1.5.0.0-Haftnotizen-Test.exe; vorherige1.4.2.0-Artefakte bleiben als historische Sicherung erhalten.

### 09.12.2026: Oeffentlicher Release1.5.0.0 vorbereitet
- Anwender autorisiert Push beider Projekte und oeffentlichen regulaeren Release v1.5.0.0. Add-in-Quellstand0133eab sauber gebaut, vollstaendig geprueftes Paket samt Buildmanifest eingebunden. Release Notes und Windows-Pruefliste unter Documentation und als Downloads. Windows/Mac-Agenten1.5.0.0 bzw. Bundle1.5.0, unabh. Desktopkopien inkl. Bilder/Dateiverweise, Palette/Pin, Falten/Position, sichere Close/Delete-Semantik und Schliesszeit enthalten.
- Finaler Windows-Installer erstellt, Mac-DMG in Vorbereitung; bestehende Tests fuer Store/HTTP/Browser/native Fenster in isolierten Testdaten bestanden. Zusaetzliche finale TypeScript-/Produktionsbuild-/Editorclient-/Stickyseiten-/Verwaltungspruefungen bestanden. Ausfuehrlicher manueller Windows-Test fuer morgen geplant, keine Behauptung, er sei bereits abgeschlossen. Sicherungshinweis zu separatem StickyNotes-Ordner in Release Notes und DMG-Anleitung ergaenzt.
- Nach diesem Commit: Branch/Tag pushen, gepruefte Assets samt SHA256 auf GitHub hochladen, oeffentlich als Latest markieren und ohne Anmeldung pruefen. Kein erzwungener Push, keine Ueberschreibung bestehender Release-Tags. Lokale Backup-/Testausgaben bleiben ausserhalb von Git.
### 10.12.2026 â€“ Desktop-Notizen 1.5.1.0: Kontext und Erinnern
- Fensterzuordnung: optionale App AND Fenstertitel enthÃ¤lt. Vordergrund standardmÃ¤ÃŸig an, Opt-out erlaubt passende Hintergrundfenster. Keine reine App-im-Hintergrund-Bedingung. Kontextabfrage in eigenem Thread (750ms), AnzeigeprÃ¼fung auf UI-Thread (1s), fail-closed bei fehlender Titelberechtigung oder veraltetem Snapshot. Letztes fremdes Vordergrundfenster bleibt beim Bearbeiten der Haftnotiz gÃ¼ltig. Automatisches Einblenden ohne FokusÃ¼bernahme.
- EigenstÃ¤ndige Desktop-Erinnerung, kein Sync zur Mail-WVL. FÃ¤lligkeit Ã¼bergeht Fensterbedingung nicht; Kopie erscheint erst bei passender Bedingung. Persistenter Zustellmarker, exakter Terminvergleich gegen veraltete Dialoge, erneutes Zustellen nach erkanntem Fehler. Schon offene Editiersitzungen werden bei FÃ¤lligkeit nicht neu aufgebaut.
- [DesktopNotes] SnoozeMinutes=5,15,30,60,120,300,480,1440. Werte in Minuten, frisch beim Dialogaufruf gelesen, eindeutig/positiv/max10080; maximal24, ungÃ¼ltige Gesamtliste fÃ¤llt auf Defaults zurÃ¼ck.
- Zwei kompakte Aktionen im Haftnotizkopf; Verwaltung bietet Einstellungen auch fÃ¼r verborgen wartende Notizen. macOS-Titel brauchen Bedienungshilfen, explizite Freigeben-Aktion. Kein automatischer Berechtigungsdialog beim Start.
- Regel-/Speichertests Windows+Mac, HTTP-Tests Schema6/7, TypeScript und Frontend-/Dialogtests bestanden. Native Fenstertests Mac+Windows bestanden: Kontext hide/show, Hintergrund, kein Fokusraub, FÃ¤lligkeit einmal, Pin/Farbe/Falten/SchlieÃŸen/WiederÃ¶ffnen. OS-Kontextdaten dabei deterministisch injiziert; echte Bedienungshilfen-Freigabe vom Nutzer noch zu testen.
- Nach NutzerbestÃ¤tigung installiert: Mac kanonische App ~/Library/Application Support/MailNotes/Agent/MailNotesAgent.app (1.5.1), Windows C:\Program Files\MailNotes\Agent\MailNotesAgent.exe (1.5.1.0). Beide APIs stickyPolicies=true, vollstÃ¤ndige Add-ins und unverÃ¤nderte Sperr-/Icon-Einstellungen geprÃ¼ft; Datenbank/Haftnotizen/alte Agenten gesichert. Windows genau ein Prozess in Benutzersitzung1.
- Separates Windows-Testsetup und Mac-App: ~/Documents/Codex/2026-12-10-StickyContextReminders. Kein Push oder Release beauftragt/ausgefÃ¼hrt. Nutzer-IDE-Ã„nderungen an dproj/deployproj/res erhalten; Source/Main/dproj im Arbeitsordner ist alte Sicherung, nicht blind zurÃ¼ckkopieren.

### 10.12.2026 â€“ Fensterauswahl fuer Desktop-Notizen (weiter 1.5.1.0)
- Fenster statt manueller Regeln auswÃ¤hlen: nach App gruppiert, Suche, Mehrfachauswahl. Auch Fenster ohne Titel. Bereits gewÃ¤hlte, geschlossene Ziele bleiben sichtbar und abwÃ¤hlbar. Zielregeln sind ODER; App UND Pfad (bevorzugt), sonst exakter Titel; ohne Titel/Pfad nur IdentitÃ¤t dieses aktuell geÃ¶ffneten Fensters. Alte App/Titel-enthÃ¤lt-Regeln bleiben kompatibel.
- Vordergrund standardmÃ¤ÃŸig an, Opt-out fÃ¼r passende Hintergrundfenster. Erneutes Ã–ffnen wird bei gleichem Pfad bzw. App/Titel wiedererkannt. Keine Nachverfolgung von Verschieben/Umbenennen von Dokumenten.
- Native Abfrage im Kontextthread: Mac AXWindows inklusive unbetitelter Fenster, AXDocument/AXURL fÃ¼r lokale Pfade; Bedienungshilfenfreigabe erforderlich. Windows EnumWindows inklusive unbetitelter Hauptfenster, Shell.Application fÃ¼r Explorer-Ordnerpfade. Keine Titel-zu-Pfad-SchÃ¤tzung, kein AppleScript, keine zusÃ¤tzlichen Automationsrechte. Kurzlebige Fensterkennungen werden nicht als dauerhafte Pfade ausgegeben.
- Authentifizierter GET /sticky/context/windows mit frischer Inventaranforderung (20s Lease, Dialog erneuert alle10s), targets-Array max32, EingabeprÃ¼fung und Legacy-KompatibilitÃ¤t. Capability stickyWindowPicker=true. Neue Frontenddatei src/taskpane/stickyWindowPicker.ts muss beim Commit mit aufgenommen werden.
- TatsÃ¤chlicher Explorer-Test mit zwei Fenstern gleichen Titels â€žSharedâ€œ und unterschiedlichen Pfaden bestanden. Regel-/Speichertests auf Mac und Windows, Schema6/7-HTTP-Tests, Browserdialog (Mehrfachauswahl/Suche/geschlossenes Ziel), Verwaltung, TypeScript und Native-UI-Tests bestanden. Mac-UI-Kontexttests deterministisch injiziert; echte Mac-Bedienungshilfen-Abfrage muss der Nutzer noch prÃ¼fen.
- ZusÃ¤tzlich echte Windows-FokusÃ¼bernahme beim automatischen Einblenden korrigiert: VCL CMShowingChanged verwendet sonst SW_SHOWNORMAL, welches vor WM_WINDOWPOSCHANGING aktiviert. FÃ¼r automatisches Desktop-Einblenden gezielt DoShow+SW_SHOWNOACTIVATE; VCL Sichtbarkeit/Child-State bleiben synchron. Explizites Ã–ffnen und Benutzerfokus funktionieren weiterhin. Native Regression prÃ¼ft direkt Vordergrundzustand, Testexitcode wird korrekt weitergereicht.

- Installation Fensterauswahl abgeschlossen: Nutzer bestÃ¤tigte erneut â€žAlles geschlossenâ€œ. Mac und Windows melden 1.5.1.0 mit stickyWindowPicker=true; korrekte installierte Agentpfade, vollstÃ¤ndige Live-Add-ins, Mac-Signatur und unverÃ¤nderte Sperr-/Icon-Einstellungen geprÃ¼ft. Windows ein Agentprozess in Benutzersitzung1. Datenbanken, Desktop-Kopien und alte Agenten gesichert. Kein Push/Release; Mac-Bedienungshilfenfreigabe und echte Mac-Fensterzuordnung noch vom Nutzer zu testen.

- 10.12.2026: Schaltfläche in Haftnotizverwaltung eindeutig als „Fenster schließen“ beschriftet; schließt nur die Verwaltung. Reine Add-in-Änderung, kein Agent-Build/-Neustart. Mac/Windows Pakete aktualisiert.
### 10.12.2026 – Kleinere Desktop-Haftnotizen (weiter 1.5.1.0)
- Mindestgröße echter Desktop-Kopien: 260x120 statt 300x240. Verwaltung und großer Editor behalten bisherige Grenzen. Bestehende Notizen werden nicht automatisch verkleinert; manuelles Verkleinern wird gespeichert und beim Öffnen/Aufklappen wiederhergestellt.
- Fensterzuordnung/Erinnerung sowie Farbpalette bei sehr kleiner Notiz und Löschbestätigung erhalten vorübergehend mindestens360x420. Anschließend exakte Wiederherstellung von Größe und Position. Keine Quellnotiz-Änderung.
- Authentifizierter POST /sticky/popup mit expanded=0/1; supportsPopup, popupExpanded und Fenstermaße in sticky/session. Capability stickyCompactWindows. Originalgeometrie separat im Fenstercontroller, Session-Polling darf temporäre Dialogmaße nicht persistieren. Mac wächst nach unten bei gleichbleibender oberer Kante; Einblenden ohne Fokusübernahme.
- Native Fensterprüfungen auf Mac/Windows bestanden: wirklich260x120, temporäre Erweiterung, Originalmaße trotz Polling gespeichert, genaue Wiederherstellung. Speichertest für Auf-/Zuklappen bestanden; Browser-Dialog-/Löschtests, TypeScript und diff-check bestanden. Testcode ergänzt; keine neue Testdatenbank im Benutzerbestand.

- Kompakte Haftnotizen nach Nutzerbestätigung auf Mac und Windows installiert. Beide APIs 1.5.1.0/stickyCompactWindows=true. Datenbanken, Desktop-Kopien und vorherige Agenten gesichert; vollständige Live-Add-ins, unveränderte Sperr-/Icon-Einstellungen und Mac-Signatur geprüft. Windows genau ein Agentprozess in Benutzersitzung1 im installierten Program-Files-Pfad.

- 10.12.2026: Haftnotizverwaltung zeigt bei gesetzter Erinnerung Datum/Uhrzeit unter dem Fensterstatus. Zukünftig grün, fällig rot mit Hinweis; ohne Termin keine Leerzeile. Farbwechsel berücksichtigt Zeitablauf auch ohne geänderte Nutzdaten. Frontend-/Verwaltungstest bestanden, vollständige Mac/Windows Pakete aktualisiert; kein Agent-Neustart.
- 10.12.2026: Fensterzuordnung nennt im Freigabehinweis und nach „Freigeben“ ausdrücklich „Bedienungshilfen“ und den Weg Systemeinstellungen → Datenschutz & Sicherheit → Bedienungshilfen → MailNotesAgent. Mac-/Windows-Add-in-Pakete aktualisiert; reine Textänderung, kein Agent-Neustart.
- 10.12.2026 Korrektur: Auf dem Mac des Nutzers heißt die AX-Freigabe in macOS27 „Gerätesteuerung und Datenzugriff“ unter Datenschutz & Sicherheit. „Bedienungshilfen“ bleibt als alternative Bezeichnung je macOS-Version im Hinweis. Bestätigt durch Screenshot und Microsoft-Dokumentation https://learn.microsoft.com/de-de/purview/endpoint-dlp-macos-27-changes. Kein Agent-Neustart, aktualisierte vollständige Add-in-Pakete.
### 10.12.2026 – macOS-Fensterfreigabe: Ursachen und vorbereitete Korrektur
- Nutzer hat beide MailNotes-Einträge unter Gerätesteuerung und Datenzugriff aktiviert, Agent erkennt Freigabe trotzdem nicht. Noch NICHT als behoben melden, bevor Status des neu gestarteten Agenten geprüft ist.
- Gesichert: SecCodeCheckValidity für laufenden PID11999 liefert -67034 („the code on disk does not match what is running“), statische App-Signatur ist gültig. Ursache war unser wiederholtes codesign des laufenden App-Pakets bei reinen Add-in-Textänderungen. Das ist künftig strikt zu vermeiden.
- Zusätzlich echte Zugriffsverletzung in POST /sticky/context/access: NSDictionary.dictionaryWithObject erwartet forKey:Pointer. Bisher NSString-Interface übergeben. Neue QueryAccessibility(Prompt)-Funktion übergibt Objective-C-Objektpointer, eigener Autoreleasepool. Nativer Mac-Test ruft denselben Code 100mal mit Prompt=false auf: bestanden, keine neue Freigabe angefordert. Voller Mac-Fenstertest und Schema6/7-HTTP-Tests ebenfalls bestanden.
- Schreibgeschützte Diagnose GET /sticky/access-state mit X-MailNotes-Sticky:1 (bestehende Origin-Prüfung): trusted, ready, sampledAt, windowCount; keine Fenstertexte/Pfade/Token. Capability stickyAccessProbe. Finaler Build, signiertes separates App-Paket und InstallMacAccessFix.py bereit; Nutzer um Schließen von Editor und Haftnotizen gebeten, Neustart noch ausstehend.
- Nach Bestätigung: InstallMacAccessFix.py, dann SecCodeCheckValidity des NEUEN PID (muss0 sein) und tatsächlichen access-state prüfen. Keine Live-Bundle-Änderung/kein codesign nach dem Start. Falls trusted=false, gezielte Benutzerfreigabe für aktuelle App klären; KEIN globaler TCC-Reset. Schreibgeschütztes Lesen der TCC-Datenbank war verweigert, keine Umgehung/keine Datenbank geändert.
- Frontend scripts/deploy-addin.js schützt jetzt installierte Mac-App vor MAILNOTES_AGENT_ADDIN-Ziel unter deren Bundle. Test blockiert vor Mutation. Normaler Build ohne Override aktualisiert ausschließlich Live-Addin; unveränderte App-Signatur dabei nachgewiesen. Eingebettetes App-Paket nur bei kontrolliertem Agentwechsel aktualisieren. Nicht laufende Testpakete separat signieren. Langfristig echte stabile Entwicklersignatur prüfen; keine unsichere identifier-only-Ad-hoc-Requirement einsetzen.

- Mac-Freigabekorrektur nach Nutzerbestätigung installiert. Agent war beendet; Offline-Installer hat DB/INI/Kopien/alte App gesichert, SQLite quick_check=ok, INI unverändert. Neue Instanz PID17427, 1.5.1.0/stickyAccessProbe=true; SecCodeCheckValidity=0 und statische Signatur gültig. Diagnose des laufenden Agenten danach trusted=false/ready=false/windowCount0. Nutzer um Entfernen nur beider alter MailNotes-Einträge und neue Freigabe über aktuellen Agent gebeten; Berechtigung noch nicht bestätigt. Kein globaler TCC-Reset! App nicht mehr während Laufzeit ändern/signieren.

### 10.12.2026 – Kontextnotiz auf anderem macOS-Space
- Freigabe inzwischen tatsächlich erkannt: trusted=true/ready=true, vier Fenster. Nutzer bestätigt Safari auf anderem Space. Gespeicherte Notiz logisch offen und Safari-Regel passend, tatsächliches Fenster aber nicht auf aktivem Space.
- Echte Reproduktion auf Nutzer-Mac mit isolierter AppKit-Notiz: vorher isVisible=true/isOnActiveSpace=false; nach CanJoinAllSpaces+FullScreenAuxiliary und orderFrontRegardless isOnActiveSpace=true, Safari behält Fokus. Keine Nutzer-Notiz geändert.
- Nur kontextgekoppelte Haftnotizen erhalten diese CollectionBehavior-Flags. Ursprüngliches Verhalten wird beim Entkoppeln wiederhergestellt; ungekoppelte Notizen und große Editoren bleiben unverändert. Automatisches Einblenden nutzt orderFrontRegardless statt orderFront, damit es auch bei inaktivem Agenten funktioniert, ohne Key-Window/Main-Window/App zu aktivieren.
- Native Mac-Regressionsprüfungen einschließlich Koppeln/Entkoppeln, Fokus, Mindestgröße, Popup, Wiederöffnen und 100 Freigabeabfragen bestanden. Compile auf Windows/Mac bestanden. Finaler Build läuft/ist bereit, Installation erst nach Nutzer-Schließbestätigung.
- Nach InstallMacSpaceFix.py bzw. Offline-Variante: gültige Laufzeitsignatur prüfen, tatsächliche Freigabe abfragen. Neue Ad-hoc-Binärsignatur kann erneut gezielte Benutzerfreigabe erfordern. Kein TCC-Reset/kein codesign während Laufzeit. Danach tatsächliches Agentfenster auf Safari-Space mindestens3s nach Aktivierung per CGWindow onscreen=true nachweisen und vorherige App wiederherstellen. Nicht allein auf /sticky/list displayed vertrauen, das berechnet nur logische Bedingungen.

- Space-Korrektur nach Nutzerbestätigung auf Mac installiert (Offline-Installer, Sicherungen und unveränderte INI geprüft). Laufende Signatur gültig, CDHash8b38acc49a6da87121ae361fa23534accd082e35. Neue Ad-hoc-Fassung meldet trusted=false, daher Nutzer erneut gezielt um MailNotes-Freigabe gebeten. Echte Sichtbarkeit auf Safaris anderem Space erst danach prüfen, noch nicht als vollständig behoben melden. App währenddessen unverändert lassen. Stabile echte Entwicklersignatur für künftige Builds auf Merkzettel nehmen, um wiederholte Freigaben zu vermeiden; keine schwache identifier-only-Anforderung verwenden.

- Space-Korrektur END-TO-END BESTÄTIGT: Nutzer hatte das zugeordnete Safari-Fenster zunächst nicht geöffnet. Nach Öffnen trusted=true/ready=true, Safari im Vordergrund, logicalDisplayed=true und tatsächliches CGWindow onscreen=true (X1965/Y57,369x36; Notiz eingeklappt). Safari behält Vordergrund/Fokus. Nachweis space-fix-live-verification.json im Arbeitsordner. Keine weiteren Codeänderungen erforderlich. Signaturproblem, Freigabeaufruf und anderer Space damit behandelt. Weiterhin 1.5.1.0, kein neuer Push/Release.

## 10.12.2026 â€“ Verwaltung und Haftnotizen-MenÃ¼
- macOS-Verwaltung folgt beim expliziten Ã–ffnen/WiederÃ¶ffnen dem aktuellen Space (MoveToActiveSpace, kein CanJoinAllSpaces fÃ¼r Verwaltung).
- Tray-/MenÃ¼eintrÃ¤ge auf Mac und Windows schalten Haftnotizen ein/aus. Ausblenden verwendet RequestClose und den vorhandenen Speichern-/SchlieÃŸen-Handshake; keine dauerhafte LÃ¶schung.
- MenÃ¼-Haken zeigt den manuellen eingeschalteten Zustand. Eingeschaltete Kontextnotiz ohne passende Fensterbedingung trÃ¤gt â€ž(Wartet auf Fenster)â€œ. Kontextbedingungen werden nicht Ã¼bergangen.
- Native Fenstertests prÃ¼fen tatsÃ¤chliche MenÃ¼aktionen in beide Richtungen, Erhalt der geschlossenen Kopie sowie Verwaltung Ã¶ffnen/schlieÃŸen/wiederÃ¶ffnen; Mac Space-Flags geprÃ¼ft. Ergebnisse im Arbeitsordner.
- Version bleibt 1.5.1.0; kein Push/Release angefordert. Installierter Mac-Build wird separat in menu-space-installation-result.json dokumentiert. Signierte App niemals im laufenden Zustand Ã¤ndern. Erneute macOS-GerÃ¤testeuerungsfreigabe kann bei neuer Ad-hoc-Signatur erforderlich sein.

## 11.12.2026 â€“ Doppelte Desktopkopie bei Strg-Klick
- Zwei unabhÃ¤ngige Kopien derselben Quellnotiz im Abstand 64 ms bestÃ¤tigt. macOS liefert click und contextmenu derselben Control-Klick-Geste; asynchroner busy-Schutz konnte nach schneller erster Antwort bereits zurÃ¼ckgesetzt sein. GrÃ¶ÃŸenÃ¤nderung ist nicht Ursache.
- noteEditorClient: Geste hÃ¤lt Beanspruchung bis zur nÃ¤chsten physischen Maus-/Tastaturaktion; Gegenereignis ignoriert auch nach Request-Abschluss. Beide Ereignisreihenfolgen und neue Geste getestet; normaler Editor, Fokus-Klick-Wiederherstellung und native Editor-Seite bestanden.
- Live-Addin Mac/Windows und Resources/AddIn aktualisiert; vollstÃ¤ndiger Windows-Testinstaller, signiertes Mac-ZIP MailNotesAgent-1.5.1-Strg-Klick.zip vorbereitet. Mac-App-Einbettung wartet auf geschlossene Fenster; siehe CTRL-CLICK-STATUS.md und spÃ¤ter ctrl-click-installation-result.json.
- Bestehende zwei Kopien erhalten; kein Datenbereinigen ohne Nutzerentscheidung. Weiterhin 1.5.1.0, kein Push/Release.

- Strg-Klick-Korrektur nach BenutzerbestÃ¤tigung dauerhaft in Mac-App installiert. Agent neu gestartet, /version 1.5.1.0; eingebettetes und aktives Add-in identisch mit geprÃ¼ftem dist, App-Signatur gÃ¼ltig. Datenbank/INI/Haftnotizen vorher gesichert; SQLite quick_check und unverÃ¤nderte INI bestÃ¤tigt. ctrl-click-installation-result.json und ctrl-click-live-verification.json. macOS-Fensterzugriff aktuell false, erneute Freigabe fÃ¼r Fensterzuordnung nÃ¶tig. Keine bestehenden Kopien gelÃ¶scht.

## 11.12.2026 â€“ Schlummern blendet Haftnotiz aus
- POST /sticky/reminder mit Minuten-Vorgabe speichert zuerst den neuen Termin mit KonfliktprÃ¼fung und fordert anschlieÃŸend Ã¼ber RequestHide das regulÃ¤re Speichern/SchlieÃŸen an. Angepinnte Notizen werden ebenfalls ausgeblendet. Manager kann Zielnotiz schlummern lassen; Verwaltung selbst bleibt offen. UngÃ¼ltige/veraltete Speicherversuche lÃ¶sen kein Ausblenden aus.
- Vorhandene Erinnerungslogik Ã¶ffnet die erhaltene Kopie zum Termin wieder und beachtet weiterhin die Fensterzuordnung. Manuelles Ã–ffnen Ã¼ber MenÃ¼ bleibt mÃ¶glich, Schlummertermin bleibt erhalten.
- Native UI-Regression prÃ¼ft Schlummern einer angepinnten Notiz, erfolgreichen Speichern-/SchlieÃŸen-Handshake, tatsÃ¤chliches Verschwinden, erhaltene geschlossene Kopie und manuelles WiederÃ¶ffnen mit unverÃ¤ndertem Termin. Windows wartet auch auf asynchrones natives Close; nur geschlossener Sessionstatus reicht nicht.
- Capability stickySnoozeHides; weiter 1.5.1.0, kein Push/Release. Details und Installationsstatus in SNOOZE-STATUS.md und spÃ¤ter snooze-installation-result.json.

- Schlummern-Korrektur nach BenutzerbestÃ¤tigung im Mac-Agenten installiert. /version bestÃ¤tigt stickySnoozeHides=true und 1.5.1.0; App-Signatur und Add-in-Paket geprÃ¼ft, Daten und Einstellungen gesichert/erhalten. Belege snooze-installation-result.json und snooze-live-verification.json. Start-Schnittstelle antwortete zunÃ¤chst verzÃ¶gert, danach Installations- und erneute API-PrÃ¼fung erfolgreich. Fensterzugriff nach neuer Signatur nicht freigegeben; Benutzer informieren. Windows-Testinstaller vorbereitet, installierte Windows-Laufzeit noch nicht ersetzt. Kein Push/Release.

## 11.12.2026 â€“ Fensterliste wÃ¤chst mit, Freigabehinweis verschwindet
- stickyPolicies.css: Fensterzuordnungsdialog nutzt verfÃ¼gbare Breite/HÃ¶he des Hostfensters, Liste flexibel ohne frÃ¼here 330px-/42vh-Begrenzung. Aktionen bleiben im Dialog, kleine Fenster kÃ¶nnen Inhalt scrollen.
- stickyWindowPicker.ts: Freigabe-Hinweis wird nach titleAccess=true gezielt gelÃ¶scht. Andere Fehler haben eigene ZustÃ¤ndigkeit und werden nicht durch Hintergrundaktualisierung gelÃ¶scht. Leere Fehlermeldung vollstÃ¤ndig verborgen.
- Echter Browsertest prÃ¼ft DialoghÃ¶he, Wachstum Ã¼ber 330px, GrÃ¶ÃŸenÃ¤nderung in Breite/HÃ¶he, sichtbare Aktionen, erst fehlende dann gewÃ¤hrte Freigabe mit verschwundenem roten Hinweis; vorhandene Auswahl-/Konflikt-/Schlummern- und VerwaltungsprÃ¼fungen bestanden.
- Mac/Windows Live-Addin aktualisiert, Windows-Testinstaller vorbereitet; kein nativer Code geÃ¤ndert. Mac-App-Paket mit unverÃ¤ndertem Agentcode vorbereitet, dauerhafte Einbettung nach geschlossenen Fenstern. Details PICKER-LAYOUT-STATUS.md und spÃ¤ter picker-layout-installation-result.json. Weiter 1.5.1.0, kein Push/Release.

- Fensterlisten-Korrektur nach geschlossenen Fenstern dauerhaft in Mac-App installiert und Agent neu gestartet. Eingebettetes/aktives Add-in entsprechen dist, App-Signatur gÃ¼ltig, Daten und Einstellungen gesichert/erhalten. Belege picker-layout-installation-result.json und picker-layout-live-verification.json. Weiter 1.5.1.0; kein Push/Release.

## 11.12.2026 â€“ Freigabe nach unverÃ¤ndertem Neustart erkannt
- Sichtbares App-Ordnerdatum 4.12. war geerbtes Metadatum, Inhalt und tatsÃ¤chlicher Agent bereits aktuell vom11.12.08:14. Ordnerdatum bei beendetem Agenten korrigiert.
- Nach NutzerbestÃ¤tigung dieselbe App unverÃ¤ndert gestartet: Freigabe trusted=true und nach Inventarlesen ready=true, echte Fenster vorhanden. Kein Rebuild, keine neue Signatur, kein TCC-Reset. BinÃ¤r-SHA und Designated Requirement vor/nach gleich, Signatur gÃ¼ltig. Belege permission-unchanged-restart.json und permission-final-verification.json.
- Nutzer hatte manuell die Datei Contents/MacOS/MailNotesAgent hinzugefÃ¼gt (anderes Symbol), zuvor unpassend von uns empfohlen. Korrektes App-Paket ist .../Agent/MailNotesAgent.app. Dateieintrag allein erklÃ¤rt das Problem jedoch nicht; laufende Instanz Ã¼bernahm Freigabe erst nach Neustart. Bei erneutem Problem zuerst unverÃ¤nderten Agenten regulÃ¤r neu starten statt Rebuild/Neu-Signieren oder globalem Reset.
- Automatisches WiederhinzufÃ¼gen nach manuellem Entfernen nicht erneut getestet, da tatsÃ¤chliche App-Freigabe jetzt wieder erkannt; kein spekulativer Quellcodewechsel. FrÃ¼here CUA-Settings-Leseversuche hÃ¤ngen, vermeiden. Ordnerdatum kÃ¼nftig bei Staging korrigieren, nicht Codesign im laufenden Paket erneuern. Kein Push/Release.

## 11.12.2026 â€“ Datums-Erinnerung per ENTER blendet Notiz aus
- /sticky/reminder fordert nach erfolgreichem Speichern auch fÃ¼r einen eingegebenen zukÃ¼nftigen Datum-/Uhrzeit-Termin das regulÃ¤re Speichern/SchlieÃŸen der Zielnotiz an. Vorher nur Minuten-Vorgaben. ENTER und Speichern verwenden denselben Pfad. Leerer/entfernter oder bereits vergangener Termin blendet nicht neu aus; ungÃ¼ltige/veraltete Speicherversuche bleiben folgenlos.
- Browser prÃ¼ft eingegebenes Datum+Uhrzeit und ENTER. Native Mac-/Windows-Fenstertests prÃ¼fen echten Datumstermin, geschlossen/ausgeblendet, Kopie/Termin erhalten und manuelles WiederÃ¶ffnen. Bestehende Schlummern-/Kontext-/MenÃ¼-/VerwaltungsprÃ¼fungen bestanden.
- Neue Capability stickyScheduledReminderHides. VollstÃ¤ndige Agent-Builds und Testpakete vorbereitet, native Mac-Installation nach geschlossenen Fenstern; Status DATE-REMINDER-STATUS.md und spÃ¤ter date-reminder-installation-result.json. Private Staging-App bekommt aktuelles Ordnerdatum vor Signierung. Keine Ã„nderung der laufenden App vor bestÃ¤tigtem SchlieÃŸen. Weiter 1.5.1.0, kein Push/Release.

- Datums-/ENTER-Erinnerungskorrektur nach geschlossenen Fenstern im Mac-Agenten installiert. /version bestÃ¤tigt stickyScheduledReminderHides=true, 1.5.1.0; App-Signatur und Add-in-Ãœbereinstimmung geprÃ¼ft. Datenbank/Haftnotizen/INI gesichert, Einstellungen erhalten. Belege date-reminder-installation-result.json und date-reminder-live-verification.json. Weiterhin kein Push/Release, Windows-Testinstaller vorbereitet.

## 11.12.2026 â€“ Richtiger App-Pfad im Mac-Infofenster
- uTrayIcon: gemeinsamer MacAgentAppPath liest NSBundle.mainBundle.bundlePath, sofern .app, sonst tatsÃ¤chliche AgentFile als Fallback. Mac-Info zeigt vollstÃ¤ndiges .app-Paket, RevealAgentInFinder markiert dieselbe App im Elternordner statt ausfÃ¼hrbarer Datei unter Contents/MacOS. VollstÃ¤ndiger Linktext auch als Tooltip.
- /version.agentPath bleibt korrekt die tatsÃ¤chliche ausfÃ¼hrbare Datei fÃ¼r technische Nutzung/Installer. Windows-Verhalten unverÃ¤ndert. Kein spekulatives Umbenennen oder Anpassen der Bundle-Kennung.
- VollstÃ¤ndige Agent-Builds kompiliert; Paketstatus INFO-PATH-STATUS.md und spÃ¤ter info-path-installation-result.json. Weiter 1.5.1.0, kein Push/Release.

- Mac-Info-Pfadkorrektur nach BenutzerbestÃ¤tigung installiert. Kanonischer Agent lÃ¤uft aus MailNotesAgent.app im Agent-Ordner, gÃ¼ltige App-Signatur und erhaltene Daten/Einstellungen geprÃ¼ft. info-path-installation-result.json und info-path-live-verification.json. Info-Anzeige und Finder-Ziel nutzen gemeinsam App-Paketpfad. Neuer Build noch ohne erkannte Fensterfreigabe; falls nach BestÃ¤tigung weiter false, derselbe unverÃ¤nderte Agent muss ggf. einmal regulÃ¤r neu gestartet werden. Weiter 1.5.1.0, kein Push/Release.

## 11.12.2026 â€“ Ã–ffentlicher Release v1.5.2.1
- Benutzer autorisiert Push beider Projekte und Ã¶ffentlichen regulÃ¤ren Latest-Release v1.5.2.1. Windows/Agent/Add-in 1.5.2.1, macOS-Bundle 1.5.2. Add-in-Commit a6b12ff, sauberer Produktionsbuild samt manifestiertem vollstÃ¤ndigem Paket. Markdown-Release-Notes und Windows-PrÃ¼fliste als Quell-Dokumentation und Downloads.
- EnthÃ¤lt Kontextzuordnung nach App/Fenster/Pfad mit Mehrfachauswahl und optionaler Vordergrundbedingung, Desktop-Erinnern/Schlummern inkl. ENTER und sicherem Speichern/Ausblenden, MenÃ¼schalter, aktuelle-Space-Verwaltung, kompakte Fenster, mitwachsende Fensterliste, Freigabehinweis, einmalige Strg-Klick-Kopie und richtigen Mac-Info-/Finder-Pfad.
- Native Store-/HTTP-/Windows- und Mac-Fenstertests sowie TypeScript/Browser/EditorprÃ¼fungen bestanden. Produktions-Diagnose standardmÃ¤ÃŸig aus (Debug.Enabled=0, LogLevel=1), keine bestehenden Nutzereinstellungen Ã¼berschrieben. Manuelle Windows-PrÃ¼fliste dient ergÃ¤nzendem Benutzertest.
- Installer und DMG mit leerer Schema13-Vorlage und vollstÃ¤ndigem Add-in; SHA256/Download- und Latest-PrÃ¼fung nach VerÃ¶ffentlichung. Lokale App wird dabei nicht verÃ¤ndert oder neu gestartet. Kein Force-Push, keine bestehenden Release-Tags Ã¼berschreiben. Unbekannte leere Datei git bleibt unverÃ¤ndert auÃŸerhalb des Commits.

## 11.12.2026 â€“ Bilder in Desktop-Haftnotizen (lokaler Test nach Release)
- Fehler bestÃ¤tigt: Desktop-Host wies native Datei-Drops ausdrÃ¼cklich ab; Mac-WKWebView hatte keinen passenden Dateiauswahldialog. Speichern/Lesen eigener Bilddateien war bereits vorhanden.
- Desktop-PNG/JPEG-Dateien werden nativ Ã¼bernommen (Copy statt Link), auf Mac zusÃ¤tzlich Bilddaten aus Drag-Pasteboard und PNG/JPEG/TIFF aus Zwischenablage. TIFF wird zu PNG konvertiert. Cmd+V und Ctrl+V im Mac-Host, Text-Zwischenablage fÃ¤llt auf bisherigen WebView-Pfad zurÃ¼ck. Dateiauswahl Ã¶ffnet nativen PNG/JPEG-Dialog; GUI-Modal wartet auÃŸerhalb StickyWindows-Lock, damit HTTP/Polling weiter antwortet.
- Native Daten werden als JSON-kodiertes Dokumentereignis an denselben Markdown-/Bild-Upload-Pfad Ã¼bergeben. Stapel werden im Frontend seriell eingefÃ¼gt, bestehender Dialog nutzt erfasste Auswahl. Browser-Paste und Bild-Drop ebenfalls angebunden; Bilddialog scrollt bei kleinen Notizfenstern. Bilder bleiben unabhÃ¤ngige Kopien, kein Schreiben zur Originalmailnotiz.
- Browser prÃ¼ft Paste/Drop/Dateiauswahl-Anforderung/native Ãœbergabe, exakte Bildspeicherung und geladene Vorschau. Native Mac/Windows prÃ¼fen echten Bildimport, private (nicht Benutzer-)Mac-Zwischenablage, Speicherung/Abruf und Erhalt nach SchlieÃŸen/WiederÃ¶ffnen. Bestehende Editor-/Kontext-/MenÃ¼-/ErinnerungsprÃ¼fungen bestanden. Nativer Dateiauswahldialog ist gebaut; abschlieÃŸende echte Benutzerbedienung nach Installation erwÃ¼nscht.
- Testartefakte separat unter 2026-12-11-DesktopImages, Quelle noch uncommitted. Kein neuer GitHub-Release/Push angefordert; Ã¶ffentliches v1.5.2.1 und dessen Artefakte nicht Ã¼berschrieben. Capability stickyNativeImages, Session supportsNativeImages. Installation nach geschlossenen Fenstern, siehe IMAGES-STATUS.md und spÃ¤ter images-installation-result.json.

- Mac-Bild-Testagent nach BenutzerbestÃ¤tigung installiert. /version meldet stickyNativeImages=true und 1.5.2.1. Signatur gÃ¼ltig, eingebettetes/aktives Add-in entsprechen dist, DB/Haftnotizen/INI gesichert, Einstellungen erhalten. Belege images-installation-result.json und images-live-verification.json. Nutzer soll echte Dateiauswahl, Drag und Cmd/Strg+V prÃ¼fen. Neuer Code weiterhin uncommitted; Ã¶ffentlicher v1.5.2.1-Release nicht verÃ¤ndert.

## Haftnotiz-MenÃ¼: Titel, Aufweckzeit und Hint (11.12.2026)
- Titel auf 40 UTF-16-Zeichen inkl. Ellipse begrenzt (Surrogatpaare nicht geteilt), keine mehrzeiligen MenÃ¼titel. Zeit und Zustand werden nicht abgeschnitten.
- Vorhandene Aufweckzeit lokal in Klammern; innerhalb der nÃ¤chsten 7 Kalendertage Wochentag, sonst dd.mm.; Zustand (wartet) bleibt kurz.
- Mehrzeiliger Hint mit vollstÃ¤ndigem Titel, optional U+23F0 U+FE0E (monochromer Textwecker), deutschem Wochentag, vollstÃ¤ndigem Datum/Uhrzeit; optional â€žWartet auf zugeordnetes Fensterâ€œ.
- macOS NSMenuItem.toolTip, Windows verzÃ¶gerter Standard-THintWindow Ã¼ber WM_MENUSELECT/WM_TIMER, beim Wechsel/SchlieÃŸen entfernt; & im Windows-MenÃ¼titel maskiert.
- Native Mac- und Windows-UI-Tests bestanden, inkl. synthetischer Langtitel/Zeitumrechnung/optionaler Zeilen und tatsÃ¤chlicher MenÃ¼aktion. Bestehende Bild-/Fenster-/SpeicherprÃ¼fungen ebenfalls bestanden. Kein Ã¶ffentlicher Release/Push.

## Haftnotizen: Deckkraft und Ghostmode (11.12.2026)
- Pro Notiz gespeicherte opacity (10..100, Zehnerschritte, Default 100), ghost (Default false). Eingabevalidierung vor Schreiben; bestehende Notizen ohne Migration lesbar.
- Native Fenster: Mac NSWindow.alphaValue + ignoresMouseEvents und resignKeyWindow; Windows layered alpha + WS_EX_TRANSPARENT/NOACTIVATE + EnableWindow(false). Wiederherstellung erhÃ¤lt Zustand, manuelles Ã–ffnen/Tray-AuswÃ¤hlen beendet zuerst Ghostmode und erhÃ¤lt Deckkraft; Kontextbedingungen weiter wirksam.
- Monochromes Ghost-SVG in gemeinsamer Kopfzeile Ã¶ffnet â€žDeckkraft & Ghostmodeâ€œ. Speichern vor Anwendung, temporÃ¤re GrÃ¶ÃŸe/Faltung wird vor Aktivierung wiederhergestellt. Abbrechen verÃ¤ndert nichts. MenÃ¼markierung â—‡ mit RÃ¼ckhol-Hint. Keine globalen Hotkeys.
- Ã„nderungen: Main/uStickyNotes.pas, uStickyWindows.pas, uNoteEditorWindow.pas, uHttpServer.pas, uTrayIcon.pas, Tests/StickyPolicyUITests.dpr; Frontend neues stickyAppearance.ts, Dialog-Helper exportiert, stickyNotes.ts und Browser-Test.
- Native UI-Tests Mac + Windows bestanden (echte Alpha-/Click-through-ZustÃ¤nde, Speicherung, ungÃ¼ltige Schritte, MenÃ¼-RÃ¼ckkehr ohne Ausblenden/GrÃ¶ÃŸenÃ¤nderung; bestehende Bild-/Kontext-/MenÃ¼-/Speicherchecks). Browser neuer Dialog und bestehende Sticky-AblÃ¤ufe bestanden, Vorschau visuell geprÃ¼ft. Produktionsbuilds erfolgreich, signiertes Mac-Test-ZIP nach Entpacken geprÃ¼ft.
- Eigene Testpakete unter Documents/Codex/2026-12-11-StickyGhostmode. Kein Push/Release; Ã¶ffentlicher v1.5.2.1 bleibt unverÃ¤ndert. Mac-Installation erst nach SchlieÃŸbestÃ¤tigung.

## 11.12.2026 â€“ Ã–ffentlicher Release v1.5.3.0
- Benutzer autorisiert Push beider Projekte und Ã¶ffentlichen regulÃ¤ren Latest-Release v1.5.3.0. Windows/Agent/Add-in 1.5.3.0, macOS-Bundle 1.5.3.
- Neu: Deckkraft pro Desktopnotiz (10..100 %), durchklickbarer Ghostmode, RÃ¼ckkehr Ã¼ber markierten MenÃ¼eintrag unter Erhalt der Deckkraft, gemeinsamer monochromer Ghost-Dialog. Speicherung vor Aktivierung und Wiederherstellung temporÃ¤rer FenstergrÃ¶ÃŸe/Faltung; Kontextbedingungen weiter wirksam.
- EnthÃ¤lt native Desktop-BildeinfÃ¼gung (Auswahl/Drop/Zwischenablage), unabhÃ¤ngige Bildspeicherung; feste kompakte Statuszeile; gekÃ¼rzte MenÃ¼titel mit Aufweckzeit und mehrzeiligem monochrom angefordertem Wecker-Hint. Windows verzÃ¶gerter MenÃ¼-Hint, Mac nativer toolTip.
- Frontend-Quellcommit 50d3032, vollstÃ¤ndiges Pages-/Add-in-Paketcommit 09b664d; Produktionspaket stammt aus sauberem Quellstand. Native Mac/Windows-UI- und BrowserprÃ¼fungen fÃ¼r Ghostmode/Deckkraft, MenÃ¼-RÃ¼ckkehr, Bilder, Kontext, Speicherung/GrÃ¶ÃŸe bestanden. Store-/HTTP-ReleaseprÃ¼fungen und PaketprÃ¼fungen dokumentiert im Releaseordner.
- Markdown-Release-Notes und Windows-PrÃ¼fliste als Quell-Dokumentation und Downloads. Debug standardmÃ¤ÃŸig aus (Enabled=0, LogLevel=1), keine bestehenden Nutzereinstellungen Ã¼berschrieben.
- Ã–ffentliche Pakete enthalten leere Schema13-Datenbank und vollstÃ¤ndiges Add-in. Keine bestehenden Tags oder Release-Assets Ã¼berschreiben. Unbekannte leere Datei git bleibt auÃŸerhalb des Commits. Laufende Mac-App wird beim VerÃ¶ffentlichen nicht ersetzt oder beendet.

## 14.12.2026 â€“ Dreisprachiger Teststand 1.6.0.2
- Benutzer beauftragt Fertigstellung Deutsch/Englisch/NiederlÃ¤ndisch und Windows-Setup mit OS-Sprachvorwahl; Mac-Installation bleibt deutsch. Beide Projekte zuvor auf Sonntag 0e3cb6d/4d70529 vorgezogen, nachdem Mini-Kopien noch Freitag enthielten.
- Gemeinsame INI: [General] Language=auto/de/en/nl, Standard auto. Windows GetUserDefaultUILanguage, Mac bevorzugte Sprache; nicht unterstÃ¼tzt/fehlende Ãœbersetzung â†’ Deutsch. UI unter i, Header-/Origin-geschÃ¼tzter GET/POST /language. Notiz vor Sprachwechsel sichern, nativer Neustart + erneutes Taskpane-Ã–ffnen; Nutzerdaten nicht Ã¼bersetzen.
- Web bootstrap.ts/managerBootstrap.ts initialisieren Sprache vor Editor-Modulen. Statische Vorlagen ausschlieÃŸlich vor dem Einsetzen von Nutzerdaten Ã¼bersetzt; dynamische Meldungen/Datumsformate in drei Katalogen. Native uLanguageSettings und generierte uAgentText-Tabelle; Kataloge Resources/Languages und Setup/GenerateAgentTexts.ps1 als Pflegequelle. Native MenÃ¼s/Datumslabels lokalisiert, normale User-/Protokoll-/Protokoll-ID-Daten bleiben unverÃ¤ndert.
- Setup: German/English/Dutch, LanguageDetectionMethod=uilanguage, ShowLanguageDialog=yes, UsePreviousLanguage=no, 38 CustomMessages je Sprache. Bestehende App-Sprache nicht durch Setup-Wahl Ã¼berschrieben; Mac-Shellinstallation unverÃ¤ndert deutsch.
- PrÃ¼fungen bestanden: TypeScript, Produktionsbuild, Katalog-/Platzhaltertests/Fallback, drei echte BrowseroberflÃ¤chen samt unangetastetem Inhalt/Titel, Sprachauswahl-Speichern, bestehende Haftnotizregression; native Mac/Windows-Sprach- und FensterprÃ¼fungen, HTTP-Sicherheit/Validierung/INI-Erhalt. Setup gebaut und Version geprÃ¼ft; Mac-DMG schreibgeschÃ¼tzt auf Signatur, Add-in, Produktversion, leere Schema13-Datenbank und deutsche Installation geprÃ¼ft.
- Pakete/Belege unter Documents/Codex/2026-12-14-Languages1602: Windows-Setup 1.6.0.2, Mac-DMG Produkt 1.6.0.2 (Bundle 1.6.0), SHA256, Sprach-/PrÃ¼fanleitung. Kein Push oder Ã¶ffentlicher Release beauftragt. Laufende Mac-App wird erst nach neuer SchlieÃŸbestÃ¤tigung ersetzt; niemals wÃ¤hrend Laufzeit neu signieren.
- Alte Freitagssnapshots unter 2026-12-10-StickyContextReminders nicht mehr Ã¼ber aktuelle Quellen kopieren. Aktuelle Quellen /Users/gerd/MailNotes und C:\Delphi-Projekte\Blondie\MailNotesAgent; lokale Spiegelung Agent im neuen Arbeitsordner.
