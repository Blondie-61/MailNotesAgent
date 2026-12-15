# Benachrichtigungsaktionen (1.6.3.0, Entwicklung)

Neue Erinnerungsmeldungen tragen ihr festes Ziel (Desktop-/Mailnotiz, ID und Erinnerungszeitpunkt). Der Inhalt wird beim Öffnen neu aus dem aktuellen Datenbestand gelesen.

## macOS

Die öffentliche UserNotifications-Schnittstelle registriert zwei lokalisierte Aktionen: **Notiz anzeigen** und **Notiz schließen**. macOS bestimmt deren Darstellung im Optionen-Menü. Ein Klick auf die Meldung entspricht „Anzeigen“. Antworten werden auf den Hauptthread weitergereicht; die System-Abschlussfunktion wird auch bei ungültigen oder verworfenen Antworten ausgeführt.

Desktopnotizen werden über dieselbe bewährte Funktion wie im Menü explizit sichtbar gemacht, auch nach Schlummern oder bei einer Fensterzuordnung. Mailnotizen öffnen sich im großen MailNotes-Editor. Ein anderer bereits geöffneter Mail-Editor wird nicht ersetzt.

„Schließen“ fordert das normale Speichern und Ausblenden an. Es löscht weder die Notiz noch ihre WVL und setzt sie nicht auf erledigt. Bei Desktopnotizen schließt eine überholte Meldung zu einem inzwischen geänderten Erinnerungszeitpunkt die aktuelle Notiz nicht.

## Windows

Native Toast-Mitteilungen verwenden eine stabile App-Kennung und einen registrierten `mailnotes-agent:`-Aufruf. So bleibt das Ziel auch nach einem Agent-Neustart erhalten. Der Aufruf enthält ausschließlich streng geprüfte Notizkennungen, Erinnerungszeitpunkte und gekürzte Anzeigetitel, keine Notizinhalte und keine ausführbaren Befehle.

Der Klick auf eine einzelne Erinnerung öffnet deren Notiz. Bei einer Sammelmeldung erscheint eine Auswahl. Große Sammelmeldungen werden unter Beachtung der Windows-Payloadgrenzen aufgeteilt.

Die kurzlebige Übergabe läuft atomar über `NotificationActions/*.json` im lokalen MailNotes-Datenverzeichnis. Eine laufende Instanz übernimmt den Aufruf, ohne einen zweiten Agenten zu öffnen. Ist kein Agent aktiv, startet Windows ihn über den registrierten Aufruf. Übergabedateien werden nach Übernahme entfernt; liegengebliebene Übergaben älter als einen Tag werden verworfen. Diese Transportdateien gehören nicht zur Datensicherung.

Der Agent pflegt die App-Kennung in seiner Startmenü-Verknüpfung. Das Setup registriert ebenfalls den eigenen Aufruf und entfernt ihn bei der Deinstallation.

## Daten und Sprachen

- Kein Wechsel von Datenbank- oder Sicherungsformat.
- Keine Änderung an WVL, Erledigt, Sperre oder Inhalt durch „Anzeigen“.
- Gelöschte Ziele werden nicht wieder angelegt.
- Deutsch, Englisch und Niederländisch werden gemeinsam gepflegt.
- Frühere Meldungen ohne Zielkennungen bekommen nachträglich keine Aktion.

## Prüfung

`Scripts/TestReminderActions.ps1` prüft auf Windows alle drei Sprachen, Payload-/Protokollprüfung, dauerhafte Zielübergabe, Versandwiederholung nach Fehlern, Meldungs-Deduplizierung, Neustart sowie die exakte Zuordnung und Schonung der Daten. Derselbe native Test läuft auf macOS und prüft dort zusätzlich die öffentlichen Aktionskategorien und die Übergabe an den Hauptthread. Für die automatisierten Tests werden eigene Datenverzeichnisse verwendet und keine Systemmeldungen versendet.

Windows-Mitteilungsregistrierung wird über `Tests/WindowsReminderTransportTests.dpr` mit eigener Testkennung geprüft. Notizlink- und Backlink-Regressionen bleiben enthalten. Die sichtbare Systemdarstellung und echte Klicks sind anschließend auf den jeweiligen Testsystemen zu prüfen.
