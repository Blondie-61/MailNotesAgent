# Empfangene Desktopnotizen anzeigen – 16.12.2026

Unter **i** gibt es die Option **Empfangene Desktopnotizen im Vordergrund öffnen**. Sie ist standardmäßig ausgeschaltet und gilt pro Gerät. Neue empfangene Kopien bleiben ohne Opt-in geschlossen im Eingang. Mit Opt-in werden sie auf dem aktuellen Schreibtisch im Vordergrund geöffnet und erhalten den vorhandenen kurzen Wackeleffekt. Die Betriebssystem-Vorgabe für reduzierte Bewegung wird dabei berücksichtigt.

Die Änderung wirkt sofort auf künftige Eingänge, ohne Agent-/Outlook-Neustart. Vorhandene geschlossene Eingänge werden beim Einschalten nicht nachträglich geöffnet. Kopplung und Netzwerkfreigabe werden durch den Schalter nicht verändert.

INI: `[Exchange] ShowReceivedOnDesktop=1` (Vorgabe: `0`). Zugriff über `/exchange/receive/settings`, schreibend mit eigenem Header und bestehender Origin-Prüfung. Das Frontend blendet die Einstellung bei älteren Agenten ohne passende Fähigkeit aus und nimmt die Checkbox bei einem Speicherfehler auf den zuletzt bestätigten Zustand zurück.

Die Anzeige wird erst nach dem dauerhaften Import und dem Empfangsbeleg angestoßen und läuft über die vorhandene native Fensterwarteschlange. Verlorene Quittierungen und wiederholte Übertragungen erzeugen weder eine zweite Kopie noch ein erneutes Öffnen/Wackeln. Ein Anzeigefehler darf die bereits erfolgreiche Datenspeicherung nicht als fehlgeschlagene Übertragung erscheinen lassen.

Texte auf Deutsch, Englisch und Niederländisch. Tests: ausgeschaltete Vorgabe, geschützter Einstellungszugriff, Speicherung, unmittelbares Ein-/Ausschalten, einmaliger Empfangsaufruf trotz verlorener Quittierung, geöffnete Sitzung mit Aufmerksamkeitsrevision, Frontend-Speicherfehler und vorhandener Wackeleffekt.

## Merkzettel

Die Oberfläche von **Senden & Empfangen** anschließend grundsätzlich übersichtlicher gestalten. Kopplung, Kontakte, Senden und Eingang sind bisher funktional, aber zu verschachtelt und erklärungsbedürftig. Ein umfassender Umbau ist nicht Bestandteil dieser kleinen Empfangsoption.

Abschluss: Windows- und Mac-Empfangstests sowie Browser-/WebKit-Prüfungen bestanden. Mac installiert, Paket/Signatur geprüft; neue Option dort weiterhin ausgeschaltet. Bestehende Kopplung erhalten. Windows-Testsetup: MailNotesAgent-Setup-1.6.3.0-Empfangsanzeige.exe.
