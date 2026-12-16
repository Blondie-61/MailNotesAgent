# Austauschfunktion 1.6.3.0 – Stand 16.12.2026

## Implementiert

- Desktopnotiz als eigenständige Kopie versenden; eingebettete Bilder und ausdrücklich ausgewählte Dokumente.
- Empfängerablage mit eigenen Dokumentdateien, getrennt von den Absenderpfaden. Originale bleiben unverändert.
- Paarung per kurzlebigem Code; eigene dauerhafte Gerätekennung und eigenes Ed25519-Zertifikat je Gerät. LAN-Zugang standardmäßig aus, getrennt von der Outlook-Schnittstelle.
- Verschlüsselter Transport mit striktem Zertifikatsfingerabdruck und beiden Gültigkeitsgrenzen. Auf beiden Plattformen direkte OpenSSL-Zeitprüfung; die fehlerhafte C-long-Übergabe für negative Sekundenabstände auf Darwin wird durch Tages-/Sekundenzerlegung vermieden.
- Dauerhafter Postausgang, automatische Wiederholung, Quittierung erst nach Import, Wiederholungen erzeugen keine zweite Notiz. Empfangsbelege bleiben nach Löschen einer empfangenen Notiz erhalten.
- Sicherung und Rücksicherung enthalten eigene empfangene Dokumente; Pfade werden am neuen Speicherort abgeleitet. Nachträgliche Dokumentänderungen gehen in Sicherungen ein.
- Oberfläche für Gerätename/Adresse, Codes, Kontakte, Eingang und Postausgang sowie Sendedialog auf DE/EN/NL.
- Quellen und eigenständig ausführbare Testskripte im VM-Projekt; Add-in vollständig im MailNotes-Repository.

## Bisher bestanden

Windows und macOS: ExchangeDataTests, ExchangeImportTests, ExchangeTransportTests, ExchangeHttpTests. Darunter Offline/Neustart, verlorene Quittierung, gültige und falsche Gerätekennung/Berechtigung, abgelaufene und noch nicht gültige Zertifikate, Import nach Löschung, Dokumentänderung im Backup und Rücksicherung an anderem Ort.

Browser: Sendedialog DE/EN/NL; Kopplung, Eingang und Postausgang; bestehender Editor, Bilder, Notizlinks und Verwaltung. Mac-WebKit: Sendedialog und Austauschverwaltung. Sprachkataloge und TypeScript-Prüfung bestanden.

## Gerätetest bestanden

Windows-VM → Mac über das private Netzwerk: eigene Testnotiz, eingebettetes PNG und ausgewähltes Dokument vollständig importiert und quittiert. Keine produktiven Daten verwendet.

## Abschluss

Native Release-Builds für Windows und Mac sowie die vollständige bestehende Backup-/Restore-Prüfung bestanden. Mac-Agent 1.6.3.0 samt Add-in installiert, Signatur und Paket geprüft, vorherige App und Daten gesichert; Einstellungen erhalten. Netzwerk-Austausch im Benutzerprofil weiterhin ausgeschaltet bis zur bewussten Kopplung. Windows-Testinstaller wird separat bereitgestellt. Kein Versand an andere Personen. Kein Push oder Release in diesem Arbeitsgang.

## Grenzen des ersten Stands

IPv4 im lokalen Netz, Kopplung per Code statt automatischer Gerätesuche. Nach Adresswechsel erneut koppeln. Kein Relay/Internettransport und kein Sync. Netzwerkidentität/Vertrauen und Zustellbelege sind gerätespezifisch und werden nicht durch die Inhaltsrücksicherung zurückgedreht.
