# Mehrsprachigkeit in MailNotes

Arbeitsstand vom 13. Dezember 2026 für macOS, Windows und das Outlook-Add-in. Die einzige verfügbare Oberflächensprache ist weiterhin Deutsch. Die vorhandenen Texte wurden übernommen, einschließlich ihrer bisherigen Schreibweisen. Englisch und Niederländisch folgen in einem eigenen Schritt.

## Wo die deutschen Texte liegen

- `Addin/src/i18n/de.templates.json` enthält die Texte und zugänglichen Beschriftungen der HTML-Vorlagen. Webpack setzt sie über `Addin/scripts/localize-html.cjs` ein und maskiert HTML-Sonderzeichen.
- `Addin/src/i18n/de.messages.json` enthält Meldungen für das Outlook-Add-in, den großen Editor und die Haftnotizen. `Addin/src/i18n/index.ts` stellt den typisierten Zugriff, Platzhalter und die deutsche Spracheinstellung für Datum und Uhrzeit bereit.
- `Agent/Main/uAgentText.pas` enthält deutsche Delphi-Ressourcenstrings für die nativen Agenten, Haftnotizen, Dateiverknüpfungen und ausgewählte Agent-Meldungen. Die Projektdateien für macOS und Windows verwenden dieselbe Unit.

## Hier weiterarbeiten

1. Verbleibende sichtbare Texte nachziehen, insbesondere zusammengesetzte Texte in `outlook.ts`, einzelne native Status- und Systemdialoge, Meldungen aus Backend und Installer sowie die Anleitung, soweit sie Teil der Lokalisierung werden soll.
2. Einen gemeinsamen Sprachschlüssel für den Agenten und die Web-Oberflächen festlegen. Statische Vorlagen und Laufzeitmeldungen müssen bei einem Sprachwechsel dieselbe Einstellung verwenden. Bei einer fehlenden Übersetzung soll Deutsch als Rückfall dienen.
3. Englisch und Niederländisch hinzufügen. Für variable Texte vollständige Meldungen mit Platzhaltern verwenden. Anzeige und interne IDs getrennt halten. Bereits gespeicherte Notiztitel und Notizinhalte bleiben Nutzerdaten.
4. Menüs und Dialoge auf macOS und Windows sowie das Outlook-Add-in prüfen. Schmale Haftnotizen, längere Beschriftungen, Tastaturbedienung und Datumsformate mit einbeziehen.

## Lokale Prüfung

- Im Ordner `Addin` den TypeScript-Check, den Production-Build und `node ../Agent/Setup/addin-package.cjs seal dist` ausführen.
- `BuildWindows.cmd` und `BuildMac.cmd` bauen den Agenten und die vorgesehenen Testprogramme. Das Windows-Setup wird nur auf Anforderung gebaut.

## Verifizierter Stand

- Die deutschen HTML-Vorlagen ergeben nach Auflösung des Katalogs das gleiche Markup wie vor der Umstellung.
- TypeScript und der Add-in-Produktionsbuild liefen durch. Die Browserprüfungen für Editor-Übergabe, Erinnerungen, Verlauf, Dateiverknüpfungen, Bearbeitungssperre, Darstellung, Formatierung, Haftnotizenübersicht und Wackeleffekt liefen durch.
- Der native Mac-Haftnotiztest lief mit dem aktuellen Add-in durch. Der Mac-Testbuild liegt unter `Build/MailNotesAgent-1.6.0.1-macOS-arm64-Deutsch.dmg`.
- Der native Windows-Haftnotiztest lief mit dem aktuellen Add-in durch. Der Win64-Agent wurde gebaut. Es wurde kein Windows-Setup erstellt.
