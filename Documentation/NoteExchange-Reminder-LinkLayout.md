# Terminübernahme und Linklayout – 16.12.2026

Ein gesetzter Erinnerungstermin wird mit der eigenständigen Desktopnotiz-Kopie übertragen. Paketfeld `reminderUtc` ist optional, damit ältere Pakete ohne Termin weiter akzeptiert werden. Der Termin wird vor der Übernahme validiert und beim Import auf UTC normalisiert. Der Empfänger führt seinen eigenen Benachrichtigungszustand. Fensterzuordnung, Pin, Ghostmode und andere gerätespezifische Fensteroptionen bleiben lokal; sie werden nicht vom Absender übernommen.

Die Zustandsfarbe des Weckers wird aus dem übernommenen Zeitpunkt berechnet: fällig rot, zukünftig grün. Bereits früher empfangene Kopien hatten keinen übertragenen Termin; fehlende Werte werden nicht erfunden. Zum Test bitte eine Notiz mit Erinnerung nach Aktualisierung beider Geräte neu senden.

Auf Desktopnotizen liegen Links, Dateilinks und Backlinks jetzt in einem gemeinsamen unteren Scrollbereich. Die Listen können sich nicht mehr gegenseitig bis auf eine Überschrift zusammendrücken. Auch kleine Fenster lassen die letzten Aktionen durch Scrollen erreichen. Das Kopiersymbol erhält die tatsächlich benötigte Breite und Höhe; kompakte Aktionsknöpfe haben keinen zusätzlichen Browser-Innenabstand. Die leere und die eingeklappte Ansicht reservieren keinen Platz für den Linkbereich.

Prüfungen: Windows- und Mac-Paket-/Importtests (inklusive Termin, ungültiger Zeitwerte und alten Paketen), bestehende Austauschtests, roter Wecker bei empfangener fälliger Kopie, Layoutgrößen 620x170, 260x150, 260x104 und 420x640 sowie Mac-WebKit bei 260x150 und 620x170. Der normale Editor und Backlink-Kopieren/-Öffnen bleiben funktionsfähig. Sendetexte DE/EN/NL erklären die Terminübernahme.
