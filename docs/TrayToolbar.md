# Anthrazit und ausblendbare Aktionsleiste

16.12.2026, Testversion unverändert 1.6.3.0.

## Darstellung

- Windows: dunkle monochrome Tray-Glyphen werden mit erhaltener Alpha-Kante auf Anthrazit (#53565A) getönt. Farbige Logos und Status-Badges bleiben farbig, helle Glyphen für dunkle Taskleisten bleiben lesbar.
- Mac: das normale monochrome Menüleistensymbol bleibt ein adaptives System-Template; dessen Bilddeckkraft wird auf 70 Prozent reduziert, damit es statt hartem Schwarz einen dunklen Grauton zeigt und weiterhin auf dunkle Menüleisten reagiert.
- Der Untermenütext lautet in DE/EN/NL „Löschen“ / „Delete“ / „Verwijderen“ ohne Auslassungspunkte.

## Aktionsleiste der Desktopnotiz

Der Betreff behält seine eigene Zeile. Standardmäßig ist nur das kleine Dreieck sichtbar. Hover über der Kopfzeile oder Tastaturfokus blendet die Aktionen in einer eigenen Zeile darunter ein; schmale Fenster umbrechen die Aktionen.

Das Dreieck schaltet auf dauerhaft sichtbar bzw. zurück auf automatisches Ausblenden. Die Wahl wird als `toolsPinned` in der jeweiligen Desktopnotiz gespeichert. Damit ist sie auch Bestandteil der vorhandenen vollständigen Sicherung und Wiederherstellung. Es wird keine Inhaltsversion angelegt. Lokaler Browser-Speicher dient nur als Rückfall für ältere Agenten.

Pfeil nach unten am fokussierten Dreieck springt in die Aktionen. Escape kehrt zum Dreieck zurück. Laufende Aktionen und offene Farbmenüs halten die Leiste offen.

Reduzierte Notizen passen ihre Höhe an den sichtbaren Kopf an. Die Oberkante bleibt erhalten; die ursprüngliche Höhe der geöffneten Notiz wird dabei nicht verändert.

## Prüfungen

- Windows-Icon-Test bei 100–300 Prozent, inklusive Anthrazit-Pixelwert und Alpha-Erhalt außerhalb der Status-Badges.
- Native Speicher-/Geometrietests auf Windows und Mac: Merken der Wahl, Neustart, unveränderte Inhaltsrevision, wachsender/schrumpfender reduzierter Kopf und beide Plattform-Anker.
- Browser: Hover, Fokus, Pfeil-/Escape-Bedienung, unmittelbares Schließen, persistente Wahl, volle Titelbreite und schmale Fenster.
- Bestehende Tests für zweizeilige Titel, Speichern, Farben, Anheften und bestätigtes Löschen mit Puff erfolgreich.
- Beide produktiven Agent-Builds, TypeScript und DE/EN/NL-Katalogprüfung erfolgreich.

Windows-Testsetup: MailNotesAgent-Setup-1.6.3.0-Toolbar.exe.
Mac-Installation und Sicherung: Installation.json im selben Verzeichnis.
