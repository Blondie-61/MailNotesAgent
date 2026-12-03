# MailNotes 1.4.0.0

## Neu: optionale Notizversionierung

- Unter **i** lässt sich die Versionierung einschalten. Sie ist standardmäßig ausgeschaltet.
- Änderungen einer Bearbeitung werden beim Verlassen der Notiz zusammengefasst. Automatisches Zwischenspeichern erzeugt keine Flut einzelner Versionen.
- Der Notizkopf zeigt die Versionsnummer und den Abschlusszeitpunkt. Während einer neuen Bearbeitung erscheint die nächste Nummer zunächst ohne Zeitpunkt.
- Über das Verlaufssymbol lassen sich frühere Stände formatiert ansehen und wiederherstellen – einschließlich Bildern, Links und Dateiverknüpfungen. Aufgaben sind in dieser Vorschau schreibgeschützt.
- Beim Wiederherstellen bleiben die aktuelle Wiedervorlage, der Erledigt-Status und der Favorit erhalten. Der zuvor aktuelle Inhalt bleibt als Rückfallmöglichkeit verfügbar.
- Vorläufige Stände schützen auch noch nicht regulär abgeschlossene Bearbeitungen.

Die Aufbewahrung lässt sich in der INI-Datei steuern:

```ini
[Versioning]
Enabled=0
MaxVersionsPerNote=50
RetentionDays=365
```

Beide Grenzen gelten gemeinsam. `-1` hebt die jeweilige Grenze auf. Alte Stände werden bereinigt, neue weiterhin gespeichert; mindestens der jüngste historische Rückfallstand bleibt erhalten. Bei ausgeschalteter Versionierung bleiben vorhandene Stände zugänglich und werden nicht bereinigt.

## Verbesserter Notizeditor

- Überarbeitete Markdown-Darstellung und Formatierung bei mehrzeiligen Markierungen, verschachteltem Fett/Kursiv und wiederholtem Formatwechsel.
- Schriftfarben, offene und erledigte Aufgaben, Maskieren von Markdown-Zeichen sowie ein sichtbarer Bildeinfügen-Knopf in der Formatierungsleiste.
- Aufzählungen und Aufgaben orientieren sich an Absätzen statt an bloßen Zeilenumbrüchen.
- Konsistente Hervorhebung von Personen und Hashtags beim Bearbeiten und in der Vorschau.
- Verbesserte Tag-/Personenvervollständigung, auch bei schneller Eingabe mit Tab.

## Bedienung und Darstellung

- Die Fälligkeitsanzeige öffnet per Klick die fälligen Wiedervorlagen und setzt andere Suchfilter zurück.
- Zähler im Wiedervorlage-Menü und zuverlässigere Aktualisierung der Treffer.
- Kompakter Notizkopf mit abgestimmten Aktionssymbolen und eigener Zeile für die Versionsangabe.
- Verständlicher deutscher Hinweis für den Zugriff auf Netzwerklaufwerke unter macOS.

## Ebenfalls enthalten

- Wiedervorlagen mit Datum und Uhrzeit, Fälligkeitsanzeige und Systemmitteilungen sowie ein unabhängiger Erledigt-Status.
- Verknüpfungen zu lokalen Dateien über das native Sammelfenster, einschließlich Prüfung der Erreichbarkeit. Die Dateien werden nicht in die Notiz kopiert.
- Bilder in Notizen und konsistente SQLite-Sicherungen mit geprüfter Wiederherstellung.

## Installation und Update

- **Windows:** `MailNotesAgent-Setup-1.4.0.0.exe`
- **macOS / Apple Silicon:** `MailNotesAgent-1.4.0-macOS-arm64.dmg`
- **Separates Add-in-Paket:** `MailNotes-AddIn-1.4.0.0.zip`

Vor dem Update eine Datenbanksicherung erstellen und den laufenden Agent regulär beenden. Bestehende Datenbanken werden beim Öffnen auf Schema 12 erweitert. Für einen Rückwechsel zu einer älteren Agent-Version die vorherige Sicherung verwenden.

Auf dem Mac lautet die Bundle-Version **1.4.0**, die gemeinsame Produktversion **1.4.0.0**. Die Mac-App ist lokal signiert, nicht notarisiert; das DMG unterstützt Apple Silicon. Der Mac-Autostart bleibt bei der Standardinstallation ausgeschaltet.

Dieser reguläre Release wird von der vorhandenen Updateprüfung erkannt. Automatische Datenbank-, Restore-, HTTP- und Editor-Prüfungen unter Windows beziehungsweise macOS sind bestanden. Die abschließende Installation und der Alltagstest auf den jeweiligen Testrechnern stehen noch aus.
