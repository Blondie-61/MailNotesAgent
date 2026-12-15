# MailNotes: vollständiger Arbeitsstand

Die beiden Arbeitsprojekte werden jeweils vollständig übertragen, einschließlich `.git` und noch nicht eingecheckter Dateien:

- Agent: `C:\Delphi-Projekte\Blondie\MailNotesAgent` in der Windows-VM.
- Add-in: `~/MailNotes` auf dem Mac (auf einem anderen Arbeitsplatz frei wählbar).

Agent-Quellen, Tests, Vorlagendatenbank, Icons, drei Sprachkataloge, lokale Fremdquellen und Laufzeitbibliotheken liegen im Agent-Projekt. `Resources/AddIn` enthält das geprüfte fertige Add-in für das Agent-Paket; die bearbeitbaren Web-Quellen liegen ausschließlich im Add-in-Projekt. Die Arbeitskopien unter `Documents/Codex/2026-*` werden nicht mehr benötigt.

## Voraussetzungen

Windows: Delphi 13/BDS 37.0 mit Win64- und macOS-ARM64-Compiler, eingerichtetes Mac-SDK, Inno Setup 6, PowerShell 5.1. Die Delphi-/SDK-Installation gehört zur Entwicklungsumgebung und kann nicht durch Projektquellen ersetzt werden. Die VM kann als Ganzes mitgenommen werden. Bei einer neuen Delphi-Installation das Mac-SDK im SDK-Manager registrieren und PAServer-Verbindung anpassen. Der für den Agenten nötige Linker-Cache des Mac-SDK einschließlich seiner Framework-Linkziele liegt unter `C:\Delphi-SDKs\MacOSX26.5.sdk` auf der VM; `BuildAgent.cmd` verwendet diesen lokalen Cache automatisch. Abweichender Cache-Ort: `MAILNOTES_SDK_ROOT`; SDK-Profil für VM-Automation: `MAILNOTES_DELPHI_APPDATA`.

Mac: Node.js/npm, Python 3, macOS-Werkzeuge `codesign`, `hdiutil`, `sqlite3`. Zum fertigen Paketbau ist keine bereits installierte MailNotes-App erforderlich.

## Agent bauen

Im Agent-Hauptordner:

```bat
BuildAgent.cmd
BuildAgent.cmd -Platform Win64
BuildAgent.cmd -Platform OSXARM64
Setup\BuildSetup.cmd
```

`BuildAgent.cmd` baut standardmäßig beide Release-Plattformen. Ergebnisse: `Build/Products/Win64`, `Build/Products/OSXARM64`; Protokolle: `Build/Logs`. Die Windows-EXE für das Setup liegt außerdem am normalen Delphi-Ort `Main/Win64/Release`. `Setup/BuildSetup.cmd` erzeugt `Setup/Output`; das vorhandene Add-in wird vor dem Paketbau geprüft.

Auf dem Mac im gemounteten Agent-Projekt:

```sh
python3 Scripts/BuildMacPackage.py
```

Das DMG landet in `Build/Packages`. Der App-Bundle wird frisch aus Compiler-Ergebnis, Projekt-Ressourcen und Runtime-Bibliotheken aufgebaut. Die Installation bleibt deutsch.

Isolierte native Sprach- und HTTP-Tests: `powershell -NoProfile -ExecutionPolicy Bypass -File Scripts\TestLanguage.ps1`.

## Add-in bauen und übertragen

Im Add-in-Ordner einmal `npm ci`, anschließend `npm run build`. Nur Quellprojekt und Lockdatei übertragen; `node_modules` wird am Ziel neu erzeugt. Zum Transport aller lokalen Änderungen einschließlich `.git` dient `scripts/portable-project.cjs` im Add-in-Projekt. Dort ist auch der Import des vollständigen `dist`-Pakets ins Agent-Projekt beschrieben.

Die Entwicklungsdaten sind von persönlichen Laufzeitdaten getrennt: Notizen/INI/Haftnotizen unter `Library/Application Support/MailNotes` beziehungsweise dem Windows-Benutzerprofil sind kein Bestandteil der Quellübergabe. Bei Bedarf separat über die vorhandenen Sicherungen übertragen.

## Aufräumen am 14.12.2026

Ausgemusterte Arbeitskopien und Testausgaben liegen vorübergehend unter `Documents/Codex/MailNotes-Temp-2026-12-14` beziehungsweise `C:\Delphi-Projekte\Blondie\MailNotesAgent-Temp-2026-12-14`. Das Verschiebeprotokoll erlaubt die Rücknahme. Bis zum Abschluss der praktischen Tests bleibt dieses Material erhalten.

Vollständige Sicherungen und Wiederherstellung: [Dokumentation](Documentation/Vollstaendige-Sicherungen.md).
