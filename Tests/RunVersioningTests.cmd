@echo off
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /d "%~dp0"
if not exist "%TEMP%\MailNotesVersioningTests" mkdir "%TEMP%\MailNotesVersioningTests"
dcc64 -Q -B "-U%BDS%\lib\win64\release;..\Main" "-E%TEMP%\MailNotesVersioningTests" "-N0%TEMP%\MailNotesVersioningTests" VersioningTests.dpr > "%TEMP%\mailnotes-versioning-tests-build.log" 2>&1
if errorlevel 1 (type "%TEMP%\mailnotes-versioning-tests-build.log" & exit /b 1)
for %%S in (Schema6 Schema7 Schema8 Schema9 Schema10) do (
 "%TEMP%\MailNotesVersioningTests\VersioningTests.exe" "%~dp0Fixtures\%%S.sqlite"
 if errorlevel 1 exit /b 1
)
