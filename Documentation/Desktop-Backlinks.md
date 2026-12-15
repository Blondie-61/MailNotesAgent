# Backlinks für Desktopnotizen

Unter einer Desktopnotiz erscheint „Backlinks (Anzahl)“, sobald andere Desktopnotizen auf sie verweisen. Jeder Eintrag zeigt das Notizsymbol und den aktuellen Titel der Ausgangsnotiz. Anklicken holt die Ausgangsnotiz hervor; der Kopierknopf kopiert deren Notiz-Link.

Die Liste ist eine abgeleitete Ansicht. Entfernt man einen Link in der Ausgangsnotiz oder löscht diese, verschwindet der Rückverweis automatisch. Geschlossene, schlummernde und im Ghostmodus befindliche Ausgangsnotizen werden weiterhin aufgeführt. Mehrere identische Links derselben Ausgangsnotiz erscheinen als ein Eintrag. Selbstverweise sowie Mail- und Weblinks werden nicht als Desktop-Backlinks gezählt.

Die Einträge werden bei Änderungen an Links, Titeln oder vorhandenen Notizen automatisch aktualisiert. Eine leere Liste bleibt vollständig ausgeblendet. Bearbeitungen am reinen Notiztext, Fensterpositionen, Farben und Erinnerungen lösen keine vollständige Backlink-Abfrage aus.

Rückverweise werden aus den aktuellen Dokumenten berechnet. Es gibt keinen zusätzlichen persistenten Rückwärtsindex, der beim Wiederherstellen veralten oder gelöschte Notizen zurückbringen könnte. Der Zugriff verwendet die vorhandenen Desktop-Sitzungs- und Herkunftsprüfungen. Rückverweise ändern selbst keinen Notizinhalt; die eigentliche Verknüpfung wird in ihrer Ausgangsnotiz bearbeitet.

## Prüfung

`Scripts/TestStickyBacklinksHttp.ps1` prüft auf Windows unter anderem Herkunft/Sitzung, genaue Ziel-IDs, Dubletten, Selbstverweise, geschlossene Quellen, Umbenennen, Entfernen/Löschen, unveränderte Kennung bei Text-Autosave, vollständige Wiederherstellung und Neustart. Dasselbe Testprogramm wird auch für OSXARM64 gebaut.

`MN_STICKY_BACKLINKS_TEST=1 node scripts/test-sticky-page.cjs` prüft die Anzeige, automatische Aktualisierung, Zähler, sichere Titeldarstellung, Öffnen/Kopieren, leere Liste und ausbleibende Abfragen bei unveränderter Sitzung. Zusätzlich in macOS-WebKit sowie auf Englisch und Niederländisch geprüft.

Der Sicherungsweg überspringt bereits geschlossene Fenstersitzungen beim Speichern der Fensterpositionen. Das Löschen einer Desktopnotiz ist mit dem Datenbank-/Sicherungszugriff serialisiert, damit eine folgende Sicherung nicht mehr in den gelöschten Ordner schreiben kann.
