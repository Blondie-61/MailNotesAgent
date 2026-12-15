# Desktopnotizen miteinander verknÃ¼pfen

In der Zielnotiz den Knopf â€žNotizlinksâ€œ Ã¶ffnen und â€žNotiz-Link merkenâ€œ wÃ¤hlen. In einer anderen Desktopnotiz unter demselben Knopf â€žGemerkten Link einfÃ¼genâ€œ wÃ¤hlen. Ein so gemerkter Link bleibt auch nach einem Agent-Neustart verfÃ¼gbar. Ein danach neu gemerkter Maillink kann Ã¼ber dieselbe EinfÃ¼geaktion eingefÃ¼gt werden.

Notizlinks erscheinen mit einem monochromen Notizsymbol und dem aktuellen Titel, Maillinks mit Briefumschlag und Betreff. Beim erneuten Aktivieren der Ausgangsnotiz werden die Titel neu aufgelÃ¶st. Umbenennen verÃ¤ndert das Linkziel nicht.

Anklicken holt die eigenstÃ¤ndige Desktopnotiz hervor, auch wenn sie geschlossen ist, auf eine Fensterbedingung wartet oder im Ghostmodus ist. Fensterzuordnung und Erinnerung bleiben erhalten. Es gibt keine Textsynchronisation und keine Verbindung zur ursprÃ¼nglichen Mailnotiz, aus der eine Desktopkopie eventuell entstanden ist.

GelÃ¶schte Ziele werden als nicht mehr vorhanden gekennzeichnet. Der Link bleibt in der Ausgangsnotiz erhalten und kann dort entfernt werden. Notizlinks sind fÃ¼r Desktopnotizen vorgesehen; das Outlook-Taskpane nimmt sie nicht als Maillinks an.

## Daten und Tests

Verweise stehen als `mailnotes-sticky:<GUID>` in der vorhandenen Links-Liste der Desktopnotiz. Die GUID bleibt beim Umbenennen erhalten und wird mit vollstÃ¤ndigen Sicherungen Ã¼bertragen. Der Merkpuffer verwendet den zusÃ¤tzlichen SchlÃ¼ssel `ActiveDesktopLinkBuffer` in der bestehenden SQLite-Tabelle `AppState`; eine SchemaÃ¤nderung ist nicht erforderlich. MailidentitÃ¤ten werden dadurch nicht angelegt oder Ã¼berschrieben.

Die neuen HTTP-Endpunkte erfordern eine gÃ¼ltige Desktopnotiz-Sitzung und die vorhandene lokale HerkunftsprÃ¼fung. Linkziele werden strikt als GUID ausgewertet. Das AuflÃ¶sen liefert ausschlieÃŸlich Ziel-ID, Titel und Existenzstatus.

Windows: `Scripts/TestStickyLinksHttp.ps1`. Der gleiche Test lÃ¤uft auch auf OSXARM64. GeprÃ¼ft sind Sitzungs-/Herkunftsschutz, Merkpuffer, TitelÃ¤nderung, unabhÃ¤ngiger Text, Neustart, Maillinks, geschlossene/wartende Ghost-Ziele sowie ungÃ¼ltige und gelÃ¶schte Ziele. Browserregression: `MN_STICKY_NOTE_LINKS_TEST=1 node scripts/test-sticky-page.cjs`, zusÃ¤tzlich in macOS-WebKit sowie auf Englisch und NiederlÃ¤ndisch geprÃ¼ft.