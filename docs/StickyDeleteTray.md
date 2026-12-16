# Gesperrte Haftnotizen löschen und scharfes Windows-Tray-Icon

16.12.2026, Testversion weiterhin 1.6.3.0.

## Löschen

Der Schreibschutz verhindert Bearbeiten, verhindert aber nicht mehr endgültiges Löschen von Desktop-Haftnotizen. Sicherheitsabfragen im Tray-Menü, in der Verwaltung und beim direkten Ctrl+Klick bleiben bestehen. Die Notiz wird dabei nicht vorübergehend entsperrt. Abbrechen erhält Inhalt und Sperre.

Die vorherigen `note_locked`-Sperren im Desktop-Speicherpfad und bei Vorbereitung der Löschanimation wurden entfernt. Schreibschutz für Titel, Inhalt, Bilder und Dateiänderungen bleibt erhalten; MailNotes-Notizen an Outlook-Mails behalten ihre bisherigen Regeln.

Der direkte Puff scheiterte zuvor bereits an der Vorbereitungsanfrage für eine gesperrte Notiz. Dieser Weg ist nun ebenfalls erlaubt.

## Tray

Die Größe wird aus der DPI-Skalierung der Windows-Taskleiste bestimmt, statt aus den bei DPI-unbewussten Prozessen virtualisierten allgemeinen Symbolmaßen. Ein Größenwechsel wird durch den bestehenden Erscheinungsbild-Timer erkannt.

Alle Statuszustände verwenden das aktuelle Logo in der passenden Größe. Warnung und Fehler erhalten hochauflösend gezeichnete Status-Badges; die bisherigen 16-Pixel-Grafiken sind nur noch ein Fehler-Fallback. Helle/dunkle Taskleiste, farbiges Logo und Update-Badge bleiben unterstützt. Transparenz des Basislogos wird bei der Badge-Komposition erhalten.

## Prüfungen

- Windows: reale Icon-Handles bei 100, 125, 150, 200, 250 und 300 Prozent; exakte Bitmapgröße für normale, helle, farbige, Update-, Warn- und Fehlerzustände.
- Pixelvergleich: Status-Badges dürfen die Transparenz des restlichen Logos nicht verändern.
- In der VM gemessene Taskleisten-Bildgröße: 32 × 32 Pixel.
- HTTP-Löschtest: gesperrte Desktopnotiz über nativen Menü-Einstieg und direkt löschen; Bearbeiten bleibt gesperrt; Puff-Vorbereitung entsperrt nicht; bestehende Tests für Kopie, Bilder, Revisionen, Neustart und Links weiter erfolgreich.
- Browser: direkter Löschdialog an gesperrter Notiz, Abbrechen erhält Sperre, Bestätigen löscht ohne vorheriges Entsperren.
- Produktive Mac- und Windows-Builds erfolgreich.

Windows-Testsetup: MailNotesAgent-Setup-1.6.3.0-Delete-Tray.exe.
Mac-Installation wird in Installation.json protokolliert.
