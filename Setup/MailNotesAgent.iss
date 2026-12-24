; MailNotes Agent - Windows Setup 0.2
; Erstellt mit Inno Setup 6

#define MyAppName "MailNotes Agent"
#define MyAppVersion "1.8.0.28"
#define MySetupVersion "0.2"
#define MyAppPublisher "MailNotes"
#define MyAppExeName "MailNotesAgent.exe"

[Setup]
AppId={{9E6E0D31-9F17-4E65-93DD-43811ED904F8}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\MailNotes\Agent
DefaultGroupName=MailNotes
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=Output
OutputBaseFilename=MailNotesAgent-Setup-{#MyAppVersion}
SetupIconFile=..\Resources\Windows\MailNotes-color.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
LanguageDetectionMethod=uilanguage
ShowLanguageDialog=yes
UsePreviousLanguage=no
CloseApplications=no
RestartApplications=no
UsePreviousAppDir=yes
UsePreviousTasks=yes
VersionInfoVersion={#MyAppVersion}
VersionInfoCompany={#MyAppPublisher}
VersionInfoDescription=MailNotes Agent Setup
VersionInfoProductName=MailNotes Agent Setup
VersionInfoProductVersion={#MyAppVersion}

[Languages]
Name: "german"; MessagesFile: "compiler:Languages\German.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "dutch"; MessagesFile: "compiler:Languages\Dutch.isl"

[CustomMessages]
german.MN0=Die Outlook-Seite konnte nicht im Standard-Browser geöffnet werden.
german.MN1=Bitte öffnen Sie aka.ms/olksideload manuell.
german.MN2=Möchten Sie den Agent jetzt beenden und mit der Installation fortfahren?
german.MN3=Die Installation wurde abgebrochen, weil der MailNotes Agent noch ausgeführt wird.
german.MN4=Der MailNotes Agent konnte nicht beendet werden.
german.MN5=Bitte beenden Sie ihn manuell und starten Sie das Setup anschließend erneut.
german.MN6=Die TLS-Zertifikatserzeugung konnte nicht gestartet werden.
german.MN7=Das lokale HTTPS-Zertifikat für MailNotes konnte nicht erzeugt werden.
german.MN8=Die Installation wird abgebrochen, damit kein unvollständiger TLS-Zustand entsteht.
german.MN9=Add-in-Pruefung konnte nicht gestartet werden.
german.MN10=Add-in-Paket ist unvollstaendig oder veraendert.
german.MN11=Add-in-Rollback fehlgeschlagen:
german.MN12=MailNotes Outlook-Add-In einrichten
german.MN13=MailNotes Agent wurde erfolgreich installiert.
german.MN14=Die Outlook-Seite wird automatisch im Standard-Browser geöffnet.
german.MN15=1. Outlook vollständig beenden.
german.MN16=2. Gehen Sie im Browser zu "Meine Add-Ins".
german.MN17=3. Wählen Sie "Benutzerdefiniertes Add-In hinzufügen".
german.MN18=4. Wählen Sie die Datei "manifest.xml" unter
german.MN19=   aus und klicken Sie auf "Installieren".
german.MN20=5. Starten Sie Outlook und markieren Sie eine beliebige E-Mail.
german.MN21=6. Öffnen Sie im Menüband "Add-Ins" > "Weitere Apps" und wählen Sie "MailNotes".
german.MN22=7. Heften Sie MailNotes mit dem Pin an, wenn das Fenster geöffnet bleiben soll (optional).
german.MN23=Sollen auch die persönlichen MailNotes-Daten gelöscht werden?
german.MN24=Dazu gehören insbesondere alle Notizen und die lokale Datenbank:
german.MN25=Auch eine Datenbank außerhalb des MailNotes-Datenordners wird dann gelöscht.
german.MN26=Die sichere Standardauswahl ist „Nein“.
german.MN27=Das MailNotes-Datenverzeichnis konnte nicht ermittelt werden. Die persönlichen Daten wurden nicht gelöscht.
german.MN28=Das MailNotes-Datenverzeichnis konnte nicht vollständig gelöscht werden:
german.MN29=Zur Installation muss der MailNotes Agent beendet werden.
german.MN30=Add-in-Rollbackordner ist gesperrt.
german.MN31=Add-in konnte nicht gesichert werden.
german.MN32=Add-in konnte nicht aktiviert werden.
german.MN33=MailNotes Agent automatisch mit Windows starten
german.MN34=Zusätzliche Aufgaben:
german.MN35=Desktop-Symbol erstellen
german.MN36=Outlook-Add-in erstmalig einrichten / Manifest erneut installieren
german.MN37=MailNotes Agent starten
english.MN0=The Outlook page could not be opened in the default browser.
english.MN1=Please open aka.ms/olksideload manually.
english.MN2=Do you want to stop the agent now and continue the installation?
english.MN3=Installation was cancelled because MailNotes Agent is still running.
english.MN4=MailNotes Agent could not be stopped.
english.MN5=Please stop it manually, then run setup again.
english.MN6=TLS certificate generation could not be started.
english.MN7=The local HTTPS certificate for MailNotes could not be generated.
english.MN8=Installation is being cancelled to avoid an incomplete TLS configuration.
english.MN9=Add-in verification could not be started.
english.MN10=The add-in package is incomplete or has been modified.
english.MN11=Add-in rollback failed:
english.MN12=Set up the MailNotes Outlook add-in
english.MN13=MailNotes Agent was installed successfully.
english.MN14=The Outlook page will open automatically in your default browser.
english.MN15=1. Quit Outlook completely.
english.MN16=2. In your browser, go to "My add-ins".
english.MN17=3. Choose "Add a custom add-in".
english.MN18=4. Select the "manifest.xml" file in
english.MN19=   and click "Install".
english.MN20=5. Start Outlook and select any email.
english.MN21=6. In the ribbon, open "Add-ins" > "More apps" and choose "MailNotes".
english.MN22=7. Pin MailNotes if you want to keep the panel open (optional).
english.MN23=Also delete your personal MailNotes data?
english.MN24=This includes all notes and the local database:
english.MN25=A database outside the MailNotes data folder will also be deleted.
english.MN26=The safe default is "No".
english.MN27=The MailNotes data folder could not be determined. Your personal data was not deleted.
english.MN28=The MailNotes data folder could not be deleted completely:
english.MN29=MailNotes Agent must be stopped before installation.
english.MN30=The add-in rollback folder is locked.
english.MN31=The add-in could not be backed up.
english.MN32=The add-in could not be activated.
english.MN33=Start MailNotes Agent automatically with Windows
english.MN34=Additional tasks:
english.MN35=Create a desktop shortcut
english.MN36=Set up Outlook add-in / reinstall manifest
english.MN37=Start MailNotes Agent
dutch.MN0=De Outlook-pagina kon niet worden geopend in de standaardbrowser.
dutch.MN1=Open aka.ms/olksideload handmatig.
dutch.MN2=Wil je de agent nu stoppen en doorgaan met de installatie?
dutch.MN3=De installatie is geannuleerd omdat MailNotes Agent nog actief is.
dutch.MN4=MailNotes Agent kon niet worden gestopt.
dutch.MN5=Stop de agent handmatig en start de installatie opnieuw.
dutch.MN6=Het maken van het TLS-certificaat kon niet worden gestart.
dutch.MN7=Het lokale HTTPS-certificaat voor MailNotes kon niet worden gemaakt.
dutch.MN8=De installatie wordt geannuleerd om een onvolledige TLS-configuratie te voorkomen.
dutch.MN9=De add-incontrole kon niet worden gestart.
dutch.MN10=Het add-inpakket is onvolledig of gewijzigd.
dutch.MN11=Herstellen van de vorige add-in is mislukt:
dutch.MN12=De MailNotes Outlook-add-in instellen
dutch.MN13=MailNotes Agent is geïnstalleerd.
dutch.MN14=De Outlook-pagina wordt automatisch geopend in je standaardbrowser.
dutch.MN15=1. Sluit Outlook volledig af.
dutch.MN16=2. Ga in je browser naar "Mijn invoegtoepassingen".
dutch.MN17=3. Kies "Aangepaste invoegtoepassing toevoegen".
dutch.MN18=4. Kies het bestand "manifest.xml" in
dutch.MN19=   en klik op "Installeren".
dutch.MN20=5. Start Outlook en selecteer een e-mail.
dutch.MN21=6. Open op het lint "Invoegtoepassingen" > "Meer apps" en kies "MailNotes".
dutch.MN22=7. Zet MailNotes vast met de punaise als het venster geopend moet blijven (optioneel).
dutch.MN23=Ook je persoonlijke MailNotes-gegevens verwijderen?
dutch.MN24=Dit omvat alle notities en de lokale database:
dutch.MN25=Een database buiten de MailNotes-gegevensmap wordt dan ook verwijderd.
dutch.MN26=De veilige standaardkeuze is "Nee".
dutch.MN27=De MailNotes-gegevensmap kon niet worden vastgesteld. Je persoonlijke gegevens zijn niet verwijderd.
dutch.MN28=De MailNotes-gegevensmap kon niet volledig worden verwijderd:
dutch.MN29=MailNotes Agent moet vóór de installatie worden gestopt.
dutch.MN30=De herstelmap van de add-in is vergrendeld.
dutch.MN31=Er kon geen back-up van de add-in worden gemaakt.
dutch.MN32=De add-in kon niet worden geactiveerd.
dutch.MN33=MailNotes Agent automatisch met Windows starten
dutch.MN34=Aanvullende taken:
dutch.MN35=Een bureaubladsnelkoppeling maken
dutch.MN36=Outlook-add-in instellen / manifest opnieuw installeren
dutch.MN37=MailNotes Agent starten


[Tasks]
Name: "autostart"; Description: "{cm:MN33}"; GroupDescription: "{cm:MN34}"; Flags: checkedonce
Name: "desktopicon"; Description: "{cm:MN35}"; GroupDescription: "{cm:MN34}"; Flags: unchecked
Name: "addinsetup"; Description: "{cm:MN36}"; GroupDescription: "{cm:MN34}"; Flags: checkedonce

[InstallDelete]
; Add-in-Dateien bei jedem Update vollständig ersetzen, damit keine alten
; Webpack-Hash-Dateien oder sonstigen Altstände im Addin-Ordner verbleiben.
Type: filesandordirs; Name: "{autopf}\MailNotes\Addin.staging\*"

[Files]
Source: "..\Resources\Windows\WebView2\LICENSE.txt"; DestDir: "{app}\Licenses"; DestName: "WebView2.txt"; Flags: ignoreversion
Source: "..\Main\Win64\Release\MailNotesAgent.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Data\MailNotes.sqlite"; DestDir: "{app}\Data"; Flags: ignoreversion
Source: "..\Resources\AddIn\*"; DestDir: "{autopf}\MailNotes\Addin.staging"; Excludes: ".DS_Store,._*,.git\*,.DAV\*"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "OpenSSL\*"; DestDir: "{app}"; Flags: ignoreversion
Source: "VerifyAddin.ps1"; DestDir: "{tmp}"; Flags: deleteafterinstall
Source: "CreateLocalCertificate.ps1"; DestDir: "{tmp}"; Flags: deleteafterinstall
Source: "RemoveLocalCertificate.ps1"; DestDir: "{app}\Tools"; Flags: ignoreversion
Source: "..\Resources\Windows\MailNotes-color.ico"; DestDir: "{app}"; DestName: "MailNotes.ico"; Flags: ignoreversion

[Icons]
Name: "{group}\MailNotes Agent"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\MailNotes.ico"
Name: "{autodesktop}\MailNotes Agent"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\MailNotes.ico"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Classes\mailnotes-agent"; ValueType: string; ValueData: "URL:MailNotes"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\mailnotes-agent"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\mailnotes-agent\shell\open\command"; ValueType: string; ValueData: """{app}\{#MyAppExeName}"" --notification ""%1"""
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "MailNotesAgent"; ValueData: """{app}\{#MyAppExeName}"""; Flags: uninsdeletevalue; Tasks: autostart
Root: HKLM; Subkey: "Software\MailNotes"; ValueType: string; ValueName: "InstallDir"; ValueData: "{app}"; Flags: uninsdeletekeyifempty
Root: HKLM; Subkey: "Software\MailNotes"; ValueType: string; ValueName: "AgentVersion"; ValueData: "{#MyAppVersion}"; Flags: uninsdeletekeyifempty
Root: HKLM; Subkey: "Software\MailNotes"; ValueType: string; ValueName: "SetupVersion"; ValueData: "{#MySetupVersion}"; Flags: uninsdeletekeyifempty

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:MN37}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: files; Name: "{userprograms}\MailNotes\MailNotes Agent.lnk"
Type: dirifempty; Name: "{userprograms}\MailNotes"

[Code]
var
  AddinHelpLabel: TNewStaticText;
  AddinSetupOpened: Boolean;


procedure InitializeWizard;
begin
  AddinSetupOpened := False;

  AddinHelpLabel := TNewStaticText.Create(WizardForm);
  AddinHelpLabel.Parent := WizardForm.FinishedPage;
  AddinHelpLabel.Left := ScaleX(0);
  AddinHelpLabel.Top := ScaleY(64);
  AddinHelpLabel.Width := ScaleX(430);
  AddinHelpLabel.Height := ScaleY(230);
  AddinHelpLabel.AutoSize := False;
  AddinHelpLabel.WordWrap := True;
  AddinHelpLabel.Font.Size := 9;
  AddinHelpLabel.Visible := False;
end;

const
  HWND_TOPMOST = -1;
  SWP_NOSIZE = $0001;
  SWP_NOMOVE = $0002;
  SWP_SHOWWINDOW = $0040;

function SetWindowPos(
  hWnd: HWND;
  hWndInsertAfter: HWND;
  X, Y, cx, cy: Integer;
  uFlags: UINT
): Boolean;
external 'SetWindowPos@user32.dll stdcall';

function SetForegroundWindow(hWnd: HWND): Boolean;
external 'SetForegroundWindow@user32.dll stdcall';

procedure OpenAddinSetup;
var
  ErrorCode: Integer;
begin
  if not WizardIsTaskSelected('addinsetup') then
    Exit;

  if not ShellExecAsOriginalUser(
    '',
    'https://aka.ms/olksideload',
    '',
    '',
    SW_SHOWNORMAL,
    ewNoWait,
    ErrorCode
  ) then
    MsgBox(
      CustomMessage('MN0') + #13#10 +
      CustomMessage('MN1'),
      mbError,
      MB_OK
    );

  { Browser/Explorer kurz Zeit zum Öffnen geben und danach
    das bereits sichtbare Setup-Fenster nach vorn holen. }
  Sleep(1200);

  SetWindowPos(
    WizardForm.Handle,
    HWND_TOPMOST,
    0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW
  );
  SetForegroundWindow(WizardForm.Handle);
end;


const
  AgentExeName = 'MailNotesAgent.exe';

function AgentIsRunning: Boolean;
var
  ResultCode: Integer;
begin
  Result := False;
  if Exec(
       ExpandConstant('{cmd}'),
       '/C tasklist /FI "IMAGENAME eq ' + AgentExeName + '" | find /I "' +
       AgentExeName + '" >nul',
       '',
       SW_HIDE,
       ewWaitUntilTerminated,
       ResultCode
     ) then
    Result := ResultCode = 0;
end;

procedure StopAgent;
var
  AgentPath: string;
  ResultCode: Integer;
  I: Integer;
begin
  if not AgentIsRunning then
    Exit;

  AgentPath := ExpandConstant('{app}\' + AgentExeName);
  if FileExists(AgentPath) then
    Exec(AgentPath, '/shutdown', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);

  for I := 1 to 20 do
  begin
    if not AgentIsRunning then
      Exit;
    Sleep(100);
  end;

  { Rückfall für ältere Agent-Versionen ohne /shutdown. }
  Exec(ExpandConstant('{sys}\taskkill.exe'),
    '/IM "' + AgentExeName + '" /T /F', '', SW_HIDE,
    ewWaitUntilTerminated, ResultCode);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';

  if not AgentIsRunning then
    Exit;

  if MsgBox(
       CustomMessage('MN29') + #13#10 + #13#10 +
       CustomMessage('MN2'),
       mbConfirmation,
       MB_OKCANCEL or MB_DEFBUTTON1
     ) <> IDOK then
  begin
    Result :=
      CustomMessage('MN3');
    Exit;
  end;

  StopAgent;

  if AgentIsRunning then
    Result :=
      CustomMessage('MN4') + #13#10 +
      CustomMessage('MN5');
end;


procedure CreateLocalCertificate;
var
  ResultCode: Integer;
  PowerShellParams: string;
begin
  PowerShellParams :=
    '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
    ExpandConstant('{tmp}\CreateLocalCertificate.ps1') +
    '" -OutputDir "' +
    ExpandConstant('{commonappdata}\MailNotes\TLS') + '"';

  if not Exec(
       ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
       PowerShellParams,
       '',
       SW_HIDE,
       ewWaitUntilTerminated,
       ResultCode
     ) then
    RaiseException(CustomMessage('MN6'));

  if ResultCode <> 0 then
    RaiseException(
      CustomMessage('MN7') + #13#10 +
      CustomMessage('MN8')
    );
end;

function ResolveInteractiveUserDataDirectory: string;
var
  ResultCode: Integer;
  ScriptFile: string;
  ResultFile: string;
  ScriptText: string;
  FileContents: AnsiString;
begin
  Result := '';
  ScriptFile := ExpandConstant('{tmp}\MailNotes-ResolveDataPath.ps1');
  ResultFile := ExpandConstant('{tmp}\MailNotes-DataPath.txt');
  DeleteFile(ScriptFile);
  DeleteFile(ResultFile);

  ScriptText :=
    '$u = (Get-CimInstance Win32_ComputerSystem).UserName' + #13#10 +
    'if ($u) {' + #13#10 +
    '  $sid = (New-Object System.Security.Principal.NTAccount($u)).Translate([System.Security.Principal.SecurityIdentifier]).Value' + #13#10 +
    '  $profile = Get-CimInstance Win32_UserProfile | Where-Object { $_.SID -eq $sid } | Select-Object -First 1' + #13#10 +
    '  if ($profile -and $profile.LocalPath) {' + #13#10 +
    '    $path = Join-Path $profile.LocalPath ''AppData\Local\MailNotes''' + #13#10 +
    '    [System.IO.File]::WriteAllText(''' + ResultFile + ''', $path)' + #13#10 +
    '  }' + #13#10 +
    '}';

  if not SaveStringToFile(ScriptFile, ScriptText, False) then
    Exit;

  if Exec(
       ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
       '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ScriptFile + '"',
       '',
       SW_HIDE,
       ewWaitUntilTerminated,
       ResultCode
     ) and (ResultCode = 0) and FileExists(ResultFile) then
  begin
    if LoadStringFromFile(ResultFile, FileContents) then
      Result := Trim(FileContents);
  end;

  DeleteFile(ScriptFile);
  DeleteFile(ResultFile);
end;

procedure SaveMailNotesDataDirectory;
var
  DataDirectory: string;
begin
  DataDirectory := ResolveInteractiveUserDataDirectory;
  if DataDirectory <> '' then
  begin
    RegWriteStringValue(HKEY_LOCAL_MACHINE, 'Software\MailNotes', 'DataPath', DataDirectory);
    Log('MailNotes-Datenverzeichnis gespeichert: ' + DataDirectory);
  end
  else
    Log('MailNotes-Datenverzeichnis konnte nicht ermittelt werden.');
end;

function LoadMailNotesDataDirectory: string;
begin
  Result := '';
  RegQueryStringValue(HKEY_LOCAL_MACHINE, 'Software\MailNotes', 'DataPath', Result);
  if Result = '' then
    Result := ResolveInteractiveUserDataDirectory;
end;


function LoadConfiguredDatabaseFile(const DataDirectory: string): string;
var
  ConfigFile: string;
begin
  Result := '';
  if DataDirectory = '' then
    Exit;

  ConfigFile := AddBackslash(DataDirectory) + 'mailnotes.ini';
  if FileExists(ConfigFile) then
    Result := Trim(GetIniString('Database', 'Path', '', ConfigFile));

  if Result = '' then
    Result := AddBackslash(DataDirectory) + 'MailNotes.sqlite';
end;

procedure DeleteDatabaseFiles(const DatabaseFile: string);
begin
  if DatabaseFile = '' then
    Exit;

  DeleteFile(DatabaseFile);
  DeleteFile(DatabaseFile + '-wal');
  DeleteFile(DatabaseFile + '-shm');
end;

procedure InstallAddinPackage;
var
  Target, Staging, Rollback: string;
  ResultCode: Integer;
begin
  Target := ExpandConstant('{autopf}\MailNotes\Addin');
  Staging := Target + '.staging';
  Rollback := Target + '.rollback';
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
    '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{tmp}\VerifyAddin.ps1') +
    '" -Directory "' + Staging + '"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    RaiseException(CustomMessage('MN9'));
  if ResultCode <> 0 then RaiseException(CustomMessage('MN10'));
  if DirExists(Rollback) then
    if not DelTree(Rollback, True, True, True) then RaiseException(CustomMessage('MN30'));
  if DirExists(Target) then
    if not RenameFile(Target, Rollback) then RaiseException(CustomMessage('MN31'));
  if not RenameFile(Staging, Target) then
  begin
    if DirExists(Rollback) then
      if not RenameFile(Rollback, Target) then RaiseException(CustomMessage('MN11') + ' ' + Rollback);
    RaiseException(CustomMessage('MN32'));
  end;
end;

procedure ConfigureDiscoveryFirewall(InstallRule: Boolean);
var ResultCode: Integer; Rule: String;
begin
  Rule := 'name="MailNotes Agent - LAN discovery (UDP 48573)"';
  Exec(ExpandConstant('{sys}\netsh.exe'), 'advfirewall firewall delete rule ' + Rule,
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if InstallRule then
    if not Exec(ExpandConstant('{sys}\netsh.exe'),
      'advfirewall firewall add rule ' + Rule +
      ' dir=in action=allow program="' + ExpandConstant('{app}\{#MyAppExeName}') +
      '" protocol=UDP localport=48573 remoteip=localsubnet profile=private,domain',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode <> 0) then
      Log('MailNotes: local discovery firewall rule could not be installed; explicit endpoint delivery remains available.');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    InstallAddinPackage;
    ConfigureDiscoveryFirewall(True);
    CreateLocalCertificate;
    SaveMailNotesDataDirectory;
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID <> wpFinished then
    Exit;

  if WizardIsTaskSelected('addinsetup') then
  begin
    WizardForm.FinishedHeadingLabel.Caption :=
      CustomMessage('MN12');

    WizardForm.FinishedLabel.Caption :=
      CustomMessage('MN13');

    AddinHelpLabel.Caption :=
      CustomMessage('MN14') + #13#10 + #13#10 +
      CustomMessage('MN15') + #13#10 +
      CustomMessage('MN16') + #13#10 +
      CustomMessage('MN17') + #13#10 +
      CustomMessage('MN18') + #13#10 +
      '   "' + ExpandConstant('{autopf}\MailNotes\Addin') + '"' + #13#10 +
      CustomMessage('MN19') + #13#10 + #13#10 +
      CustomMessage('MN20') + #13#10 +
      CustomMessage('MN21') + #13#10 +
      CustomMessage('MN22');

    AddinHelpLabel.Visible := True;

    if not AddinSetupOpened then
    begin
      AddinSetupOpened := True;
      OpenAddinSetup;
    end;
  end
  else
  begin
    AddinHelpLabel.Visible := False;
  end;
end;


procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataDirectory: string;
  DatabaseFile: string;
  AddinDirectory: string;
  ProgramDirectory: string;
  TlsDirectory: string;
  CommonMailNotesDirectory: string;
  RemoveCertificateScript: string;
  ResultCode: Integer;
begin
  if CurUninstallStep = usPostUninstall then ConfigureDiscoveryFirewall(False);
if CurUninstallStep = usUninstall then
  begin
    StopAgent;

    // Für usPostUninstall sichern, weil das Tools-Verzeichnis bis dahin bereits entfernt wird.
    RemoveCertificateScript := ExpandConstant('{tmp}\RemoveLocalCertificate.ps1');
    if FileExists(ExpandConstant('{app}\Tools\RemoveLocalCertificate.ps1')) then
      FileCopy(
        ExpandConstant('{app}\Tools\RemoveLocalCertificate.ps1'),
        RemoveCertificateScript,
        False
      );

    DataDirectory := LoadMailNotesDataDirectory;
    DatabaseFile := LoadConfiguredDatabaseFile(DataDirectory);

    if MsgBox(
         CustomMessage('MN23') + #13#10 + #13#10 +
         CustomMessage('MN24') + #13#10 +
         DatabaseFile + #13#10 + #13#10 +
         CustomMessage('MN25') + #13#10 +
         CustomMessage('MN26'),
         mbConfirmation,
         MB_YESNO or MB_DEFBUTTON2
       ) = IDYES then
    begin
      if DataDirectory = '' then
        MsgBox(
          CustomMessage('MN27'),
          mbError,
          MB_OK
        )
      else if DirExists(DataDirectory) then
      begin
        // Eine frei gewählte Datenbank kann außerhalb des Standard-Datenordners liegen.
        // Sie wird nur nach der ausdrücklichen Ja-Antwort oben entfernt.
        DeleteDatabaseFiles(DatabaseFile);

        if not DelTree(DataDirectory, True, True, True) then
          MsgBox(
            CustomMessage('MN28') + #13#10 +
            DataDirectory,
            mbError,
            MB_OK
          );
      end;
    end;

    // Das Add-in liegt außerhalb des Agent-Verzeichnisses und muss deshalb explizit entfernt werden.
    AddinDirectory := ExpandConstant('{autopf}\MailNotes\Addin');
    if DirExists(AddinDirectory) then
      DelTree(AddinDirectory, True, True, True);
  end;

  if CurUninstallStep = usPostUninstall then
  begin
    // Das Zertifikatsskript liegt im Agent-Verzeichnis und wäre nach dem regulären
    // Uninstall bereits gelöscht. Deshalb wurde es vorher in das Temp-Verzeichnis kopiert.
    RemoveCertificateScript := ExpandConstant('{tmp}\RemoveLocalCertificate.ps1');

    if FileExists(RemoveCertificateScript) then
    begin
      Exec(
        ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
        '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
        RemoveCertificateScript +
        '" -OutputDir "' +
        ExpandConstant('{commonappdata}\MailNotes\TLS') + '"',
        '',
        SW_HIDE,
        ewWaitUntilTerminated,
        ResultCode
      );
      DeleteFile(RemoveCertificateScript);
    end;

    TlsDirectory := ExpandConstant('{commonappdata}\MailNotes\TLS');
    if DirExists(TlsDirectory) then
      DelTree(TlsDirectory, True, True, True);

    CommonMailNotesDirectory := ExpandConstant('{commonappdata}\MailNotes');
    RemoveDir(CommonMailNotesDirectory);

    // Verwaiste Installationsverzeichnisse entfernen. Persönliche Daten bleiben
    // unberührt, wenn der Benutzer bei der Abfrage "Nein" gewählt hat.
    ProgramDirectory := ExpandConstant('{autopf}\MailNotes');
    if DirExists(ExpandConstant('{app}')) then
      DelTree(ExpandConstant('{app}'), True, True, True);
    RemoveDir(ProgramDirectory);

    RegDeleteValue(HKEY_LOCAL_MACHINE, 'Software\MailNotes', 'DataPath');
  end;
end;
