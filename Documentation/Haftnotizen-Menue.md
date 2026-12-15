# Haftnotizen Ã¼ber das Agent-MenÃ¼

Ein Klick auf eine geschlossene oder wartende Haftnotiz holt sie auf den aktuellen Desktop. Bei einer Notiz im Ghostmodus wird dieser beendet, damit das Fenster wieder bedienbar ist. Eine bereits hier sichtbare und bedienbare Notiz wird beim nÃ¤chsten Klick regulÃ¤r mit Speichern geschlossen.

Beim manuellen Hervorholen wird die Fensterzuordnung vorÃ¼bergehend Ã¼bergangen. Sie bleibt gespeichert und Ã¼bernimmt wieder, sobald ihre Bedingung einmal passt oder die Notiz geschlossen wird. Ein Agent-Neustart stellt die normale Fensterzuordnung wieder her.

Der automatische Start Ã¶ffnet Notizen weiterhin nach ihrer gespeicherten Zuordnung. Erinnerungen und normale Aktualisierungen erzwingen keinen Desktopwechsel.

Bei einer durch ein offenes Bearbeitungsfenster blockierten RÃ¼cksicherung zeigt die Meldung zusÃ¤tzlich den Titel des betreffenden Fensters.

Regression: Scripts/TestStickyReveal.ps1 prÃ¼ft manuelles Einblenden, zweites Klicken mit SchlieÃŸ-Handshake, Ghostmodus, Wiederaufnahme der Zuordnung und passiven Start. Tests/RestoreWindowGuardTests.dpr prÃ¼ft am echten Mac-Fenster Sichtbarkeit und Hervorholen auf den aktiven Space.