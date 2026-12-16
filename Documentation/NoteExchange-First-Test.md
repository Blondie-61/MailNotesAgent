# Erster Test: Notizen direkt austauschen

Der erste Stand gilt für Desktop-/Haftnotizen. Gesendet wird eine eigenständige Kopie mit eingebetteten Bildern. Dokumente werden nur mitgesendet, wenn sie im Sendedialog ausgewählt sind. Lokale Dateilinks werden nicht auf das andere Gerät übertragen. Änderungen bleiben danach auf jedem Gerät unabhängig.

1. Auf beiden Geräten im Menü **Haftnotizen → Verwalten … → Senden & Empfangen** öffnen.
2. Einen verständlichen Gerätenamen und die eigene private IPv4-Adresse prüfen. Zum Beispiel **Gerd · MacMini** und **Gerd · Windows**.
3. Auf einem Gerät **Code für anderes Gerät erstellen** wählen. Den eigenen Code kopieren und auf dem anderen Gerät im Feld **Code vom anderen Gerät hier einfügen** einsetzen. Erst dort **Code vom anderen Gerät einlösen** wählen. Der Code gilt zehn Minuten. Die Geräte müssen im lokalen Netzwerk erreichbar sein.
4. In einer Desktopnotiz das neue Senden-Symbol wählen, Empfänger und gegebenenfalls Dokumente auswählen, dann **Notiz senden**.
5. In **Senden & Empfangen** den Postausgang beobachten. **Zugestellt** erscheint nach Speicherung beim Empfänger. Unter **Empfangen** lässt sich die neue Kopie öffnen.
6. Offline-Test: Empfänger beenden, eine zweite Notiz senden. Sie muss im Postausgang warten und nach dem Neustart des Empfängers automatisch zugestellt werden.

Der Austausch nutzt einen eigenen verschlüsselten Netzwerkzugang auf TCP 48572. Die lokale Outlook-Schnittstelle bleibt getrennt. Das Erstellen/Einlösen eines Codes schaltet den Austausch ein; über **Austausch ausschalten** lässt er sich wieder abschalten. Bei geänderter Netzwerkadresse zunächst erneut koppeln. Eine automatische Gerätesuche ist in diesem ersten Stand noch nicht enthalten.

Kein GitHub-Release angelegt. Quell- und Testversion: 1.6.3.0.
