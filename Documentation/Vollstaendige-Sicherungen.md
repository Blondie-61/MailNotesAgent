# Vollständige MailNotes-Sicherungen

Neue manuelle und automatische Sicherungen sind einzelne ZIP-Dateien. Sie enthalten einen konsistenten SQLite-Snapshot und alle aktiven Desktop-Haftnotizen, einschließlich eigenständiger Notizen, eingebetteter Bilder, Links, Fensterpositionen, Farben, Transparenz, Ghostmode, Erinnerungen, Schlummerzeiten und Fensterzuordnungen. Geschlossene Haftnotizen sind ebenfalls enthalten; dauerhaft gelöschte Notizen und temporäre Dateien nicht.

Verknüpfte Originaldateien bleiben externe Verweise. Sie werden weder in das Archiv kopiert noch bei der Wiederherstellung verändert.

Auch Änderungen ausschließlich an Desktopnotizen lösen die automatische Sicherung aus. Intervall, Ziel und Aufbewahrungsanzahl gelten weiterhin für die gesamten Sicherungen. Ein langsames Sicherungsziel blockiert die Bearbeitung nur während der lokalen Momentaufnahme, nicht während der anschließenden Übertragung.

## Wiederherstellen

Vorher den großen Editor und die sichtbaren Haftnotizen schließen. Durch Fensterzuordnung ausgeblendete Haftnotizen sowie intern noch vorhandene, bereits geschlossene Fenster blockieren die Wiederherstellung nicht. ZIP und SQLite-Dateien sind im Auswahldialog zulässig. Eine ZIP-Wiederherstellung ersetzt Datenbank und Desktopnotizen gemeinsam durch den gesicherten Stand, statt Notizen zusammenzuführen. Eine absichtlich leere Desktop-Sicherung entfernt deshalb die aktuell vorhandenen Haftnotizen aus dem aktiven Stand.

Vor jedem Wiederherstellen entsteht unter `RestoreSafety` im MailNotes-Datenverzeichnis eine vollständige ZIP-Rückfallsicherung. Dort sind auch die erst nach der ausgewählten Sicherung angelegten Desktopnotizen enthalten. Diese Rückfallsicherungen werden nicht automatisch durch die normale Rotation entfernt.

Ältere SQLite-Sicherungen bleiben verwendbar. Bei ihnen wird nur die Datenbank zurückgesetzt; die Desktopnotizen bleiben unverändert. Die Bedienoberfläche zeigt hierfür keinen zusätzlichen Hinweis.

Archive werden vor dem Austausch vollständig geprüft: Format, Dateipfade, SHA-256 aller enthaltenen Dateien, SQLite-Integrität und Bildverweise. Bei einem Fehler bleiben die bisherigen Daten erhalten. Scheitert der Datenbanktausch, wird der bereits vorbereitete Desktoptausch zurückgenommen.

## Technischer Aufbau und Prüfung

ZIP-Format 1: `manifest.json`, `database.sqlite`, `StickyNotes/<ID>/note.json` und referenzierte `images/<Blob-ID>`. Die Veröffentlichung erfolgt erst nach einer lokalen Momentaufnahme und geprüfter Übertragung unter einem temporären Dateinamen. Erst danach wird die fertige Datei umbenannt und die Aufbewahrungsgrenze angewandt.

Windows-Prüfung: `powershell -NoProfile -ExecutionPolicy Bypass -File Scripts\TestFullBackup.ps1`.
`Tests/FullBackupTests.dpr` wird auch für OSXARM64 gebaut. Alle Tests nutzen ein eigenes `MAILNOTES_TEST_ROOT` und eine kopierte Schema-7-Testdatenbank; persönliche Daten werden nicht wiederhergestellt oder verändert.

Geprüft sind vollständiger Austausch samt Bildern/Einstellungen, Rückfallsicherung, leere Desktop-Sicherung, ältere SQLite-Dateien, reine Desktopänderungen, offene Editorfenster, Aufbewahrung, beschädigte Archive und Fehler beim Datenbanktausch.
