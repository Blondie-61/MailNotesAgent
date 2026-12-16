# Windows-Startfix und klarere Kopplung – 16.12.2026

Der Fehler `EOleSysError: Zugriff verweigert` wurde auf der VM reproduziert: Der erste Aufruf der Windows-Benachrichtigungsinitialisierung erzeugte die Startmenü-Verknüpfung erfolgreich. Beim zweiten Aufruf wurde die bestehende Shell-Verknüpfung mit STGM_READ (0) geladen. Das anschließende Ändern ihrer IPropertyStore-Eigenschaften scheiterte mit E_ACCESSDENIED. Der Fehler ließ den gesamten Agent-Start abbrechen, bevor der Backup-Scheduler gestartet wurde.

Korrektur: IPersistFile.Load verwendet jetzt STGM_READWRITE und prüft das Ergebnis. Keine Rechteerweiterung, kein Eingriff in Datenbank oder Benutzerdaten. Der Test WindowsReminderStartupTests führt die Initialisierung dreimal im angemeldeten Benutzerprofil mit einer eigenen kurzlebigen Verknüpfung aus; keine Mitteilung wird versendet. Vor der Korrektur Zugriff verweigert beim zweiten Aufruf, danach alle drei erfolgreich. Das Testgerüst hält COM über die Wiederholungen initialisiert, damit Aktivierungsfactory-Caches nicht während des Tests ungültig werden.

Die Kopplung hat getrennte Felder für eigene und fremde Codes. Eigene Codes sind schreibgeschützt, werden durch „Code für anderes Gerät erstellen“ gefüllt und zum Kopieren ausgewählt. Einlösen ist mit „Code vom anderen Gerät einlösen“ beschriftet. Eine Eigenkopplung wird im Client und Agenten mit einer präzisen Erklärung abgewiesen. DE/EN/NL parallel. TypeScript, Sprachkataloge, Browser-/Mac-WebKit-Kopplungstest sowie native Transporttests bestanden.

Quellversion bleibt die unveröffentlichte Testversion 1.6.3.0. Der korrigierte Installer wird zusätzlich als MailNotesAgent-Setup-1.6.3.0-Startfix.exe bereitgestellt, um Verwechslungen mit dem vorherigen Testsetup zu vermeiden.
