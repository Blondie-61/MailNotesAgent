# Sprachen in MailNotes 1.6.3.0

Unter **i → Sprache** stehen **Systemsprache**, **Deutsch**, **English** und **Nederlands** zur Auswahl. Die gemeinsame Einstellung steht in `mailnotes.ini` unter `[General]` als `Language=auto`, `de`, `en` oder `nl`. Standard ist `auto`.

Die automatische Erkennung verwendet unter Windows die Windows-Anzeigesprache und auf dem Mac die bevorzugte Systemsprache. Wird diese nicht unterstützt, verwendet MailNotes Deutsch. Bei fehlenden einzelnen Übersetzungen wird ebenfalls der deutsche Text angezeigt.

Nach einer Änderung erscheint eine Neustartfrage bereits in der neu gewählten Sprache. „Jetzt neu starten“ beendet den Agenten regulär und startet ihn neu; ein laufendes Outlook wird ebenfalls regulär beendet und wieder geöffnet. Offene Entwürfe können eine Outlook-Rückfrage auslösen; es wird kein Prozess erzwungen beendet. Bei „Später“ kann der Neustart manuell erfolgen. Die Auswahl wird beim Speichern der Einstellung gesichert; ausstehende Notizänderungen werden vorher gespeichert. Der Sprachwechsel übersetzt die Oberfläche. Eigene Notiztexte, Titel, Tags, Personen, Dateinamen und Verknüpfungen bleiben Nutzerdaten.

## Installation

Das Windows-Setup bietet dieselben drei Sprachen an. Es wählt die Windows-Anzeigesprache vor; die Auswahl kann im Sprachauswahldialog geändert werden. Vorhandene App-Einstellungen werden durch die Setup-Sprache nicht überschrieben. Die Mac-Installation bleibt ausschließlich deutsch, während die installierte Mac-App alle drei Oberflächensprachen unterstützt.

Die Windows-Erkennung verwendet die von Inno Setup dokumentierte Option [LanguageDetectionMethod=uilanguage](https://jrsoftware.org/inno-setup/documentation/topic_setup_languagedetectionmethod.htm); [ShowLanguageDialog=yes](https://jrsoftware.org/inno-setup/documentation/topic_setup_showlanguagedialog.htm) erlaubt die manuelle Wahl.

## Texte pflegen

Web-Laufzeitmeldungen liegen in `src/i18n/{de,en,nl}.messages.json`, Vorlagen in den entsprechenden `.templates.json`. Typisierte Schlüssel und benannte Platzhalter werden geprüft. Die Sprachinitialisierung erfolgt vor dem Laden der Editor-Module; Vorlagentexte werden vor dem Einsetzen von Nutzerdaten lokalisiert.

Native Texte liegen in `Resources/Languages/{de,en,nl}.messages.json` und `.literals.json`. `Setup/GenerateAgentTexts.ps1` erzeugt daraus `Main/uAgentText.pas` und prüft native Format-Platzhalter. Der generierte Code wird mit dem Agenten kompiliert; Nutzer benötigen keine zusätzlichen Sprachdateien.

Prüfungen: `npm run test:i18n`, Browser-Sprachprüfungen in `scripts/test-sticky-page.cjs` mit `MN_LANGUAGE=de`, `en` oder `nl`; native `Tests/LanguageTests.dpr` und `Tests/LanguageHttpTests.dpr` ausschließlich mit isoliertem `MAILNOTES_TEST_ROOT`.
