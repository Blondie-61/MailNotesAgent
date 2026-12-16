# Automatisches Wiederfinden gekoppelter Geräte

Die Gerätekennung und das bestehende TLS-Zertifikat bleiben die Identität eines gekoppelten Partners. Seine IP-Adresse ist nur der zuletzt verifizierte Aufenthaltsort. Hardware-MAC-Adressen werden nicht verwendet.

## Ablauf

1. Zunächst wird die gespeicherte HTTPS-Adresse verwendet.
2. Schlägt die Verbindung fehl, sucht der Worker höchstens einmal je Partner und 15 Sekunden im lokalen IPv4-Netz. Wartende Pakete bleiben unverändert im Postausgang.
3. Signierte UDP-Anfragen gehen an die gerichteten Broadcast-Adressen der aktiven privaten Netzwerkanschlüsse. Keine Subnetz-Scans, keine Namen oder Notizinhalte und kein Übertragen des gemeinsamen Kopplungsschlüssels.
4. Jede Anfrage enthält eine neue zufällige Suchkennung. Antworten müssen Empfänger, Absender, Suchkennung und HMAC-SHA256 mit dem vorhandenen gemeinsamen Kopplungsschlüssel bestätigen.
5. Eine mögliche Adresse ergibt sich ausschließlich aus der beobachteten Antwortadresse und dem authentifizierten Port. Öffentliche Endpunkte werden verworfen.
6. Vor dem Speichern der neuen Adresse prüft ein zusätzlicher HTTPS-Aufruf `/v1/ping` den unveränderten Zertifikatsfingerabdruck, beide Zertifikats-Zeitgrenzen, den Kopplungsschlüssel und die erwartete Gerätekennung. Zwischenzeitlich erneuerte Kopplungen werden nicht überschrieben.
7. Erst danach wird dieselbe wartende Kopie erneut zugestellt. Vorhandene dauerhafte Empfangsbestätigungen verhindern Duplikate.

Die Suche beantwortet nur gültige Anfragen bereits gekoppelter Partner. Paketgröße, Suchdauer, Kandidatenzahl und Antwortfrequenz sind begrenzt. Es werden weder Zertifikatsprüfungen gelockert noch unbekannte Geräte automatisch gekoppelt.

## Betrieb

- HTTPS: unverändert TCP 48572.
- Lokale Suche: UDP 48573, nur zusammen mit eingeschaltetem lokalem Austausch.
- Windows-Setup: appgebundene eingehende UDP-Regel für lokale Subnetze in privaten und Domänenprofilen, Entfernung bei Deinstallation. Keine öffentliche Profilfreigabe.
- Wenn UDP nicht verfügbar ist, bleibt die bisherige Zustellung an gespeicherte Adressen erhalten. Der Zustand ist unter Verbindungseinstellungen in DE/EN/NL sichtbar.
- Neue Kopplungscodes aktualisieren eine nicht mehr lokal vorhandene eigene Adresse. Eine weiterhin vorhandene ausgewählte Adresse bleibt erhalten.
- Beide Partner benötigen den neuen Agenten für automatische Wiedererkennung. Ältere Agenten können weiterhin über ihre gespeicherte Adresse erreicht werden.
- Erste Umsetzung für dasselbe lokale IPv4-Netz; Router-/VLAN-Grenzen und blockierte Broadcasts werden nicht umgangen. Andere Netze können später über eine weitere `IExchangeDiscovery`-Implementierung ergänzt werden.

## Tests

- `DiscoveryTests`: reale UDP-Kommunikation über Loopback, Schnittstellenenumeration, ungültige HMACs, falsche Suchkennungen, manipulierte Ports und ausgeschaltete Suche.
- `DiscoveryRecoveryTests`: echte TLS-Verbindungen, simulierte veraltete Adresse, erfolgreiche Zustellung und persistierte neue Adresse, Ablehnung falscher Zertifikate/Gerätekennungen, Erhalt wartender Pakete und begrenzte Suchhäufigkeit.
- Auf Windows und macOS erfolgreich ausgeführt.
- Der bestehende Windows-Testlauf für Austausch enthält beide neuen Suites sowie Paket-/Dokumentimport, Backups, Offline-Neustart, verlorene Bestätigungen, Duplikatunterdrückung, strikte Zertifikatsprüfung und geschützte lokale API.

Manueller Anschluss-Test: beide Agenten aktualisieren, eine Kopie zwischen den echten Rechnern senden und nach einem regulären DHCP-Adresswechsel erneut senden. Netzwerkeinstellungen werden von den Tests nicht verändert.
