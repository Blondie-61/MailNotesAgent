#!/bin/bash
set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "Verwendung: $0 /Pfad/MailNotesAgent.app /Pfad/Addin /Pfad/Ausgabe.dmg"
  exit 1
fi
SOURCE_APP="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
ADDIN_DIR="$(cd "$2" && pwd)"
OUTPUT_DIR="$(dirname "$3")"
mkdir -p "$OUTPUT_DIR"
OUTPUT="$(cd "$OUTPUT_DIR" && pwd)/$(basename "$3")"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

if [ -e "$OUTPUT" ]; then
  echo "Fehler: Ausgabedatei existiert bereits: $OUTPUT"
  exit 2
fi
test -x "$SOURCE_APP/Contents/MacOS/MailNotesAgent"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :MailNotesProductVersion" "$SOURCE_APP/Contents/Info.plist" 2>/dev/null ||
  /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$SOURCE_APP/Contents/Info.plist")
test "$(/usr/bin/lipo -archs "$SOURCE_APP/Contents/MacOS/MailNotesAgent")" = "arm64"
node "$REPO_DIR/Setup/addin-package.cjs" validate "$ADDIN_DIR"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mailnotes-dmg.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT
cp "$REPO_DIR/Data/MailNotes.sqlite" "$WORK_DIR/template.sqlite"
test "$(/usr/bin/sqlite3 -readonly "file:$WORK_DIR/template.sqlite?immutable=1" 'SELECT count(*) FROM Note;')" = "0"
test "$(/usr/bin/sqlite3 -readonly "file:$WORK_DIR/template.sqlite?immutable=1" 'SELECT count(*) FROM Mail;')" = "0"
test "$(/usr/bin/sqlite3 -readonly "file:$WORK_DIR/template.sqlite?immutable=1" 'PRAGMA integrity_check;')" = "ok"

PAYLOAD="$WORK_DIR/MailNotes $VERSION"
mkdir -p "$PAYLOAD"
/usr/bin/ditto --norsrc --noextattr "$SOURCE_APP" "$PAYLOAD/MailNotesAgent.app"
node "$REPO_DIR/Setup/addin-package.cjs" deploy "$ADDIN_DIR" "$PAYLOAD/MailNotesAgent.app/Contents/Resources/Addin"
mkdir -p "$PAYLOAD/MailNotesAgent.app/Contents/MacOS/Data"
cp "$REPO_DIR/Data/MailNotes.sqlite" "$PAYLOAD/MailNotesAgent.app/Contents/MacOS/Data/MailNotes.sqlite"
# Auch mit einem älteren Delphi-Bundle immer das App-Symbol mitliefern.
mkdir -p "$PAYLOAD/MailNotesAgent.app/Contents/Resources/StartUp"
cp "$SCRIPT_DIR/MailNotes-monochrome.icns" "$SCRIPT_DIR/MailNotes-color.icns" "$SCRIPT_DIR/MailNotes-monochrome-menu.icns" "$SCRIPT_DIR/MN-WARN.icns" "$SCRIPT_DIR/MN-ERR.icns" "$PAYLOAD/MailNotesAgent.app/Contents/Resources/StartUp/"
cp "$SCRIPT_DIR/MailNotes-color.icns" "$PAYLOAD/MailNotesAgent.app/Contents/Resources/MailNotesAgent.icns"
/usr/libexec/PlistBuddy -c "Set :CFBundleIconFile MailNotesAgent.icns" "$PAYLOAD/MailNotesAgent.app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Delete :NSAppleEventsUsageDescription" "$PAYLOAD/MailNotesAgent.app/Contents/Info.plist" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :NSAppleEventsUsageDescription string MailNotes startet Outlook auf Ihren Wunsch neu, damit die neu gewählte Sprache auch im Taskpane verwendet wird." "$PAYLOAD/MailNotesAgent.app/Contents/Info.plist"
# Das Entwicklungssiegel passt nach dem Paketexport nicht mehr.
# Fuer dieses lokale Testpaket App und Bibliotheken ad hoc versiegeln.
/usr/bin/xattr -cr "$PAYLOAD/MailNotesAgent.app"
/usr/bin/touch "$PAYLOAD/MailNotesAgent.app"
/usr/bin/codesign --force --deep --sign - "$PAYLOAD/MailNotesAgent.app"
/usr/bin/codesign --verify --deep --strict "$PAYLOAD/MailNotesAgent.app"
cp "$SCRIPT_DIR/InstallAgentMac.sh" "$SCRIPT_DIR/de.mailnotes.agent.plist.template" "$PAYLOAD/"

cat > "$PAYLOAD/Installieren.command" <<'STARTER'
#!/bin/bash
set -u
cd "$(dirname "$0")" || exit 1
echo "MailNotes-Paket pruefen ..."
if /usr/bin/shasum -a 256 -c SHA256SUMS.txt; then
  /bin/bash ./InstallAgentMac.sh "$PWD/MailNotesAgent.app"
  result=$?
else
  echo "Fehler: Das Installationspaket ist unvollstaendig oder veraendert."
  result=1
fi
echo
if [ "$result" -eq 0 ]; then
  echo "Fertig. Zum Testen die installierte MailNotesAgent.app im Finder starten."
else
  echo "Installation nicht erfolgreich. Die Fehlermeldung steht oben."
fi
read -r -p "Zum Schliessen die Eingabetaste druecken. " ignored || true
exit "$result"
STARTER
chmod 755 "$PAYLOAD/Installieren.command" "$PAYLOAD/InstallAgentMac.sh"
cat > "$PAYLOAD/Bitte zuerst lesen.txt" <<INFO
MailNotes $VERSION fuer macOS – Apple Silicon

Dieses Paket enthaelt MailNotes fuer macOS auf Apple Silicon.
Die App ist lokal ad hoc signiert. Das Paket ist nicht notarisiert.
Ein Intel-Mac wird von diesem Paket nicht unterstuetzt.

Installation
1. Einen manuell gestarteten MailNotes-Agenten ueber dessen Menue beenden.
   Outlook kann waehrend der Installation geschlossen bleiben.
2. Installieren.command doppelklicken. Es oeffnet sich ein Terminalfenster.
3. Bei der ersten Einrichtung kann macOS fuer das lokale HTTPS-Zertifikat
   nach einem Administrator-Kennwort fragen.
4. Die installierte App im Finder oeffnen. Im Agent-Menue „Neue Haftnotiz“
   waehlen, um direkt auf dem Mac eine lokale Notiz anzulegen.
   Wer das Outlook-Add-in verwendet, kann es in Outlook neu laden.
5. Das DMG anschliessend auswerfen.

Falls macOS das nicht notarisierte Testpaket blockiert, die angezeigte
Sicherheitsmeldung beachten. Eine Freigabe kann unter Systemeinstellungen,
Datenschutz & Sicherheit erforderlich sein. Bei heruntergeladenen Kopien
kann die Genehmigung je nach macOS-Version auch fuer die App noetig sein.

Das Skript installiert fuer den angemeldeten Benutzer nach
~/Library/Application Support/MailNotes/Agent/MailNotesAgent.app
Der Agent wird standardmaessig manuell gestartet.
Optional kann das Installationsskript mit --autostart aufgerufen werden.
Das Outlook-Add-in wird vom Agenten aus dem App-Bundle uebernommen.

Die persoenliche Datenbank liegt ausserhalb des App-Bundles.
Vor einem Update bitte eine Datenbanksicherung erstellen.
Desktop-Haftnotizen liegen separat unter ~/Library/Application Support/MailNotes/StickyNotes.
Diesen Ordner zusaetzlich sichern; die automatische SQLite-Sicherung enthaelt ihn noch nicht.
Die Migration ergaenzt das Schema einschliesslich optionaler Notizversionierung auf Version 13.

Der Agent muss https://localhost:48571 erreichen koennen.
Ist Port 48571 durch einen manuell gestarteten Prozess belegt,
bricht die Installation mit einem Hinweis ab.

Fensterzuordnung fuer Haftnotizen
Die Freigabe steht unter Datenschutz & Sicherheit, Geraetesteuerung und Datenzugriff
(je nach macOS-Version Bedienungshilfen). Beim Hinzufuegen die vollstaendige .app auswaehlen.
Wird eine gesetzte Freigabe nicht erkannt, den Agenten regulaer beenden und dieselbe App
erneut starten.

Die optionale Notizversionierung wird unter i im Outlook-Add-in eingeschaltet.
Wiedervorlage, Erledigt-Status und Favorit bleiben bei einer Wiederherstellung erhalten.

Dieses DMG ersetzt nicht die erstmalige Einrichtung des Outlook-Add-ins.
Dafuer kann das Manifest im App-Bundle verwendet werden:
MailNotesAgent.app/Contents/Resources/Addin/manifest.xml
INFO

(
  cd "$PAYLOAD"
  /usr/bin/find . -type f ! -name SHA256SUMS.txt -exec /usr/bin/shasum -a 256 {} \; > "$WORK_DIR/SHA256SUMS.txt"
)
mv "$WORK_DIR/SHA256SUMS.txt" "$PAYLOAD/SHA256SUMS.txt"
/usr/bin/hdiutil create -quiet -volname "MailNotes $VERSION" -srcfolder "$PAYLOAD" -format UDZO "$OUTPUT"
/usr/bin/hdiutil verify "$OUTPUT"
(
  cd "$(dirname "$OUTPUT")"
  /usr/bin/shasum -a 256 "$(basename "$OUTPUT")" > "$(basename "$OUTPUT").sha256"
)
echo "DMG erstellt: $OUTPUT"
