# MailNotes 1.4.1.1

**Versionen vergleichen. Notizen feiner gestalten.**

Veröffentlicht am 4. Dezember 2026 · Windows **1.4.1.1** · macOS **1.4.1**

## 🕘 Was hat sich geändert?

Im Versionsverlauf gibt es jetzt neben der Vorschau einen **Vergleich mit der aktuellen Notiz**:

- **Grün** zeigt hinzugefügte Inhalte.
- **Rot und durchgestrichen** zeigt entfernte Inhalte.
- Formatierungen, Aufgaben, Bilder, Links und Dateiverknüpfungen werden berücksichtigt.

Verglichen wird mit dem aktuellen Stand beim Öffnen des Verlaufs. Die Ansicht ist schreibgeschützt; die Wiederherstellung bleibt wie gewohnt erreichbar. Wiedervorlage, Erledigt-Status und Favorit werden dabei nicht auf einen früheren Stand zurückgesetzt.

## ✍️ Mehr Feingefühl im Editor

- **Klein und sehr klein:** Das Menü bei **H** bietet zusätzlich 12 und 10 Pixel sowie die Rückkehr zur Standardschrift mit 14 Pixeln.
- **Passende Zeilenabstände:** Kleine Textzeilen stehen enger, gemischte Zeilen behalten ausreichend Platz für größere Zeichen.
- **Ein Menü für Listen:** Aufzählung und Nummerierung sind in einem gemeinsamen Dropdown zusammengefasst.
- **Menüs bleiben im Bild:** Schrift- und Listenmenü passen ihre Position an die Taskpane-Breite an – auch bei umgebrochener Formatierungsleiste und wenig Platz am unteren Rand.
- **Zarte Orientierung:** Erkannte Formatierungszeichen erscheinen beim Bearbeiten dezent violett. Sie bleiben normal auswählbar und bearbeitbar; Tags und Personen behalten ihre bisherigen Farben. In WebViews ohne die benötigte Hervorhebungsfunktion bleibt die bisherige Darstellung erhalten.
- **Eckige Klammern bleiben Text:** `[]` wird beim Tippen nicht mehr automatisch in ein Kästchen umgewandelt. Aufgaben entstehen weiterhin über die Formatierungsleiste oder ausdrücklich mit `- [ ]` und `- [x]`.

Kleine Schrift wird mit den MailNotes-Erweiterungen `[size=small]…[/size]` und `[size=tiny]…[/size]` gespeichert.

## 💾 Auch ohne Versionsaufzeichnung informiert

Ist die Versionierung ausgeschaltet, zeigt der Notizkopf nun klein und grau **„Gespeichert: Datum, Uhrzeit“**. Die Anzeige aktualisiert sich nach erfolgreichem Speichern. Vorhandene Versionen bleiben über den Verlauf erreichbar; es werden lediglich keine neuen aufgezeichnet.

## 🍎 macOS: Mitteilungen mit MailNotes-Icon

Die App-Bereitstellung und die macOS-App-Kennung wurden korrigiert. Neue Wiedervorlage-Mitteilungen zeigen auf dem geprüften Mac wieder das MailNotes-Logo.

Nach dem Update kann macOS erneut nach der Mitteilungserlaubnis oder dem Zugriff auf den vorhandenen Microsoft-Graph-Schlüsselbundeintrag fragen. Die bisherigen Daten- und Einstellungspfade bleiben erhalten.

## 📦 Installation und Update

| Plattform | Download |
| --- | --- |
| Windows | `MailNotesAgent-Setup-1.4.1.1.exe` |
| macOS · Apple Silicon | `MailNotesAgent-1.4.1-macOS-arm64.dmg` |
| Separates Add-in-Paket | `MailNotes-AddIn-1.4.1.1.zip` |

Vor dem Update die Datenbank sichern und den laufenden Agenten regulär beenden. Das Add-in immer als vollständiges Paket aktualisieren und anschließend das Taskpane neu öffnen.

Dieser öffentliche, reguläre Release wird von der vorhandenen Updateprüfung berücksichtigt. Das Datenbankschema bleibt gegenüber 1.4.0.0 unverändert bei **12**.

Die Mac-App ist lokal signiert und nicht notarisiert. Sie unterstützt Apple Silicon; der Autostart bleibt bei der Standardinstallation ausgeschaltet.

## ✅ Prüfung

Automatisierte Editor- und Versionsvergleichsprüfungen decken unter anderem verschachtelte Formatierungen, Größenwechsel, Auswahl und Rohtexterhalt, Dropdown-Positionen sowie schreibgeschützte Aufgaben und Bilder ab. Windows-Tests für Versionierung, Wiederherstellung, Wiedervorlagen und HTTP-Schnittstelle sowie native Mac-Versionstests mit Schema-6-bis-11-Datenbanken und der aktuellen Vorlage sind bestanden. Windows-Setup und Mac-DMG wurden neu gebaut; Versionsangaben, Mac-Signatur, eingebettetes Add-in, leere Schema-12-Vorlage und Paketprüfsummen wurden geprüft. Der manuelle Windows-Alltagstest der neuen Funktionen läuft weiter.
