unit uHttpServer;

interface

uses uExchangeReceiveSettings,uExchangeService,uExchangeData,uExchangeIdentity,uReminderTargets,
  System.SysUtils,
  System.Hash,
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  System.NetEncoding,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,

  IdHTTPServer,
  IdContext,
  IdCustomHTTPServer,
{$IF Defined(MACOS)}
  IdGlobal,
{$ENDIF}
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
  IdSecOpenSSL,
  IdSecOpenSSLOptions,
{$ENDIF}
{$IF Defined(MACOS)}
  OpenSSLAPI,
{$ENDIF}

  uDatabase, uStickyPolicy,uStickyWindows, uStickyNotes, uNoteHistory, uNoteEditorWindow, uNoteEditorSession, uNoteLockSettings, uIconAppearance,
  uNote,
  uLinkBuffer,
  uRepairQueue,
  uAppPaths,
  uAppInfo,
  uRuntimeConfig,
  uGML,
  uGraphAccounts,
  uDiagnostics, uFileLinkWindow, uLanguageSettings, uLanguageRestart, uFullBackup,uStickyLinks;

type
  THttpServer = class
  private
    FServer: TIdHTTPServer;
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
    FSSLIOHandler: TIdSecServerIOHandlerSSLOpenSSL;
{$ENDIF}
    FDatabase: TDatabase;
    FDatabaseLock: TObject;
    FBackupLock:TObject;
    FGraphSignInRequested: TProc;
    FLogLock: TObject;
    FFileWindow: TFileLinkWindow;
    FEditorWindow: TNoteEditorWindow;
    FStickyWindows:TStickyWindows;
    FExchange:TExchangeService;
    FExchangeReceivedNotifier:TReminderTargetNotifier;
    FPendingReceived:TArray<string>;
    FEditorGeneration: Int64;
    FFileLinkGeneration: Int64;

    // Kurzlebiger, einmaliger Navigationsauftrag fuer einen bewussten
    // Postfachwechsel im Outlook-Add-in. Nur im Speicher; niemals Teil
    // des persistenten LinkBuffers.
    FPendingOpenMailNotesID: string;
    FPendingOpenMailboxAddress: string;
    FPendingOpenSubject: string;
    FPendingOpenExpiresAt: TDateTime;

    procedure ExchangeReceived(const ID:string);
    procedure HandleExchange(Request:TIdHTTPRequestInfo;Response:TIdHTTPResponseInfo);
    function BackupFingerprint:string;
    procedure CaptureBackup(const Directory:string;const Captured:TProc<string>=nil);
    procedure HandleServerException(AContext: TIdContext; AException: Exception);
    procedure HandleCommandGet(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
    procedure HandleQuerySSLPort(APort: Word; var VUseSSL: Boolean);
{$ENDIF}
    procedure RouteRequest(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    function TryServeAddinFile(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo): Boolean;
    function ContentTypeForFile(const AFileName: string): string;

    procedure HandleFileLinks(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandlePing(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleHistory(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleLanguage(ARequestInfo:TIdHTTPRequestInfo;AResponseInfo:TIdHTTPResponseInfo);
    procedure HandleAppearance(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleVersion(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleStats(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleDatabasePathGet(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleDatabasePath(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleDatabaseBackup(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleNotFound(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleReceiveSettings(ARequestInfo:TIdHTTPRequestInfo;AResponseInfo:TIdHTTPResponseInfo);
    procedure HandleAutoLockSettings(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleEditor(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure RequireEditorSession(const Token, MailID: string);
    function ExternallyEdited(const MailID, Token: string): Boolean;
    procedure RequireEditorWrite(ARequestInfo:TIdHTTPRequestInfo;const MailID,MessageID:string);
    procedure HandleSticky(ARequestInfo:TIdHTTPRequestInfo;AResponseInfo:TIdHTTPResponseInfo);
    procedure HandleNoteLock(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleNote(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleNoteImage(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    function NoteImagesJson(const NoteID: Integer): string;
    procedure HandleNoteDelete(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleSave(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleLog(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleMailRefresh(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleResolve(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleBacklinks(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleBacklinkDelete(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleSearch(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleFavorites(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleTags(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleNoteTags(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandlePersons(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleNotePersons(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleFavoriteSet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleLinkBufferSet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleLinkBufferGet(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleLinkBufferClear(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandlePendingOpenSet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandlePendingOpenGet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandlePendingOpenClear(AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleGraphOffer(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleGraphDecision(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleRepairQueueAdd(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleRepairQueueCount(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleRepairQueueList(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure HandleRepairQueueStatus(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);

    procedure ApplyCors(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure SendJson(AResponseInfo: TIdHTTPResponseInfo; const AJson: string; AStatusCode: Integer = 200);
    function JsonEscape(const S: string): string;
    procedure LogToFile(const ASource, AEvent, AData: string);

  public
{$IF Defined(MAILNOTES_EDITOR_UI_TEST)}
    procedure CaptureEditorPreview(const FileName:string);
{$ENDIF}
    {$IF Defined(MAILNOTES_STICKY_TEST)}function ReminderEditorSnapshotForTest:TEditorSnapshot;function StickyImageFileForTest(const ID,Path:string):Boolean;function StickyClipboardImageForTest(const ID:string;const Data:TBytes):Boolean;procedure StickyContextForTest(Value:TJSONObject);procedure StickyTickForTest;function StickyVisibleForTest(const ID:string):Boolean;function StickyFocusedForTest(const ID:string):Boolean;function StickySpacesForTest(const ID:string):Boolean;procedure ResizeStickyForTest(const ID:string;Width,Height:Integer);function StickyStoredForTest(const ID:string):TJSONObject;function StickySnapshotForTest(const ID:string):TEditorSnapshot;function StickyAppearanceForTest(const ID:string;Opacity:Integer;Ghost:Boolean):Boolean;
    function StickyFrameForTest(const ID:string):Boolean;procedure CaptureStickyForTest(const ID,FileName:string);{$ENDIF}
    constructor Create(ADatabase: TDatabase);
    destructor Destroy; override;

    procedure SetStickyReminderNotifier(const Notify:TProc<Integer>);
    procedure OpenStickyManager;
    procedure OpenStickyToolbarSettings;
    procedure OpenNewStickyNote;
    procedure DeleteStickyNote(const ID: string);
    function StickyNotesList:TJSONArray;
    procedure OpenStickyNote(const ID:string);
    procedure ToggleStickyNote(const ID:string);
    procedure NotifyDueReminders(const Notify: TProc<Integer>);
    procedure NotifyDueReminderTargets(const Notify:TReminderTargetNotifier);
    procedure SetStickyReminderTargetNotifier(const Notify:TReminderTargetNotifier);
    procedure SetExchangeReceivedNotifier(const Notify:TReminderTargetNotifier);
    procedure ActivateReminderTarget(const Target:TReminderTarget;CloseNote:Boolean);
    procedure Start;
    procedure Stop;
    function ChangeDatabasePath(const APath: string; out AMode: string): string;
    function BackupDataChanged:Boolean;
    function CreateDatabaseBackup(const ADestinationDirectory: string; const ARetentionCount: Integer = 0): string;
    function RestoreDatabaseBackup(const ABackupFile: string): string;
    property Database: TDatabase read FDatabase;
    property OnGraphSignInRequested: TProc read FGraphSignInRequested write FGraphSignInRequested;
  end;

implementation

uses
uAgentText, {$IF Defined(MSWINDOWS)}
  Winapi.Windows, Winapi.ShellAPI;
{$ELSEIF Defined(MACOS)}
  Macapi.AppKit, Macapi.Foundation, Macapi.Helpers;
{$ELSE}
  System.Types;
{$ENDIF}


{$IF Defined(MAILNOTES_EDITOR_UI_TEST)}
procedure THttpServer.CaptureEditorPreview(const FileName:string);
begin FEditorWindow.CapturePreview(FileName);end;
{$ENDIF}
procedure THttpServer.ExchangeReceived(const ID:string);
var D,C:TJSONObject;Target:TReminderTarget;PeerID:string;
begin
 TMonitor.Enter(FDatabaseLock);
 try
  if not Assigned(FExchangeReceivedNotifier) or (FExchange=nil) then begin
   if Length(FPendingReceived)<100 then FPendingReceived:=FPendingReceived+[ID];Exit;
  end;
  D:=FStickyWindows.Store.Get(ID);
  try
   Target:=TReminderTarget.Create('received',ID,D.GetValue<string>('title',RSStickyNote),D.GetValue<string>('createdUtc',''));
   PeerID:=D.GetValue<TJSONObject>('transfer').GetValue<string>('peerId');
   C:=FExchange.Data.Load('contacts',PeerID);
   try if C<>nil then Target.Sender:=C.GetValue<string>('name','');finally C.Free;end;
   if Target.Sender='' then Target.Sender:=RSExchangeUnknownSender;
   FExchangeReceivedNotifier([Target]);
  finally D.Free;end;
 finally TMonitor.Exit(FDatabaseLock);end;
end;
procedure THttpServer.SetExchangeReceivedNotifier(const Notify:TReminderTargetNotifier);
var Pending:TArray<string>;
begin
 TMonitor.Enter(FDatabaseLock);
 try
  FExchangeReceivedNotifier:=Notify;
  if Assigned(Notify) then begin
   Pending:=FPendingReceived;FPendingReceived:=nil;
   for var ID in Pending do try ExchangeReceived(ID);except on E:Exception do TMNDiagnostics.Error('ExchangeNotification',E.Message);end;
  end;
 finally TMonitor.Exit(FDatabaseLock);end;
end;
procedure THttpServer.SetStickyReminderTargetNotifier(const Notify:TReminderTargetNotifier);
begin FStickyWindows.SetReminderTargetNotifier(Notify);end;
procedure THttpServer.NotifyDueReminderTargets(const Notify:TReminderTargetNotifier);
begin
  TMonitor.Enter(FDatabaseLock);
  try FDatabase.NotifyDueReminderTargets(Notify);finally TMonitor.Exit(FDatabaseLock);end;
end;
procedure THttpServer.ActivateReminderTarget(const Target:TReminderTarget;CloseNote:Boolean);
var N:TNote;D:TJSONObject;BaseURL:string;
begin
  // Native notification payloads contain identifiers only. Always re-read the
  // current record; never create a deleted note or execute a URL from a payload.
  TMonitor.Enter(FDatabaseLock);
  try
    if (Target.Kind='sticky') or (Target.Kind='received') then begin
      D:=FStickyWindows.Store.Get(Target.ID);
      try
        if CloseNote then begin
          if ((Target.Kind='sticky') and (D.GetValue<string>('reminderUtc','')=Target.DueUTC)) or
             ((Target.Kind='received') and (D.GetValue<string>('createdUtc','')=Target.DueUTC)) then FStickyWindows.RequestHide(Target.ID);
        end else FStickyWindows.Open(Target.ID);
      finally D.Free;end;
    end else if Target.Kind='mail' then begin
      N:=FDatabase.FindByMailNotesID(Target.ID);
      try
        if (N=nil) or (N.ID=0) or N.IsDeleted then raise Exception.Create(AgentText('Diese Notiz ist nicht mehr vorhanden.'));
        if CloseNote then begin
          if (FEditorWindow.Session.Snapshot.State='open') and
             (FEditorWindow.Session.Snapshot.MailID=Target.ID) then FEditorWindow.Session.RequestClose;
        end else begin
          if TRuntimeConfig.UseHttps then BaseURL:='https://' else BaseURL:='http://';
          BaseURL:=BaseURL+'localhost:'+TRuntimeConfig.HttpPort.ToString+'/';
          FEditorWindow.Session.BeginEdit(Target.ID,N.Subject,BaseURL,N.ID,FEditorGeneration,False);
          FEditorWindow.Show;
        end;
      finally N.Free;end;
    end;
  finally TMonitor.Exit(FDatabaseLock);end;
end;
procedure THttpServer.SetStickyReminderNotifier(const Notify:TProc<Integer>);
begin FStickyWindows.SetReminderNotifier(Notify);end;
procedure THttpServer.NotifyDueReminders(const Notify: TProc<Integer>);
begin
  TMonitor.Enter(FDatabaseLock);
  try
    FDatabase.NotifyDueReminders(Notify);
  finally
    TMonitor.Exit(FDatabaseLock);
  end;
end;

{$IF Defined(MAILNOTES_STICKY_TEST)}
function THttpServer.ReminderEditorSnapshotForTest:TEditorSnapshot;
begin Result:=FEditorWindow.Session.Snapshot;end;
function THttpServer.StickyImageFileForTest(const ID,Path:string):Boolean;begin Result:=FStickyWindows.TestImageFile(ID,Path);end;
function THttpServer.StickyClipboardImageForTest(const ID:string;const Data:TBytes):Boolean;begin Result:=FStickyWindows.TestClipboardImage(ID,Data);end;
procedure THttpServer.StickyContextForTest(Value:TJSONObject);begin FStickyWindows.TestContext(Value);end;
procedure THttpServer.StickyTickForTest;begin FStickyWindows.Tick;end;
procedure THttpServer.ResizeStickyForTest(const ID:string;Width,Height:Integer);begin FStickyWindows.TestResize(ID,Width,Height);end;
function THttpServer.StickyStoredForTest(const ID:string):TJSONObject;begin Result:=FStickyWindows.Store.Get(ID);end;
function THttpServer.StickySpacesForTest(const ID:string):Boolean;begin Result:=FStickyWindows.TestContextSpaces(ID);end;
function THttpServer.StickyFocusedForTest(const ID:string):Boolean;begin Result:=FStickyWindows.TestForeground(ID);end;
function THttpServer.StickyVisibleForTest(const ID:string):Boolean;begin Result:=FStickyWindows.TestVisible(ID);end;
function THttpServer.StickyAppearanceForTest(const ID:string;Opacity:Integer;Ghost:Boolean):Boolean;
begin Result:=FStickyWindows.TestAppearance(ID,Opacity,Ghost);end;
function THttpServer.StickyFrameForTest(const ID:string):Boolean;
begin Result:=FStickyWindows.TestFrame(ID);end;
procedure THttpServer.CaptureStickyForTest(const ID,FileName:string);
begin FStickyWindows.TestCapture(ID,FileName);end;
function THttpServer.StickySnapshotForTest(const ID:string):TEditorSnapshot;
begin Result:=FStickyWindows.TestSnapshot(ID);end;
{$ENDIF}
constructor THttpServer.Create(ADatabase: TDatabase);
begin
  inherited Create;
  FDatabase := ADatabase;
  FDatabaseLock := TObject.Create;
  FBackupLock:=TObject.Create;
  FLogLock := TObject.Create;
  FFileWindow := TFileLinkWindow.Create;
  FEditorWindow := TNoteEditorWindow.Create;
  var Scheme:='http://';if TRuntimeConfig.UseHttps then Scheme:='https://';
  FStickyWindows:=TStickyWindows.Create(TPath.Combine(TAppPaths.DataDirectory,'StickyNotes'),Scheme+'localhost:'+TRuntimeConfig.HttpPort.ToString+'/');
  FServer := TIdHTTPServer.Create(nil);
  FServer.OnException := HandleServerException;
  FServer.OnCommandGet := HandleCommandGet;
  FServer.OnCommandOther := HandleCommandGet;
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
  FSSLIOHandler := nil;
  if TRuntimeConfig.UseHttps then
  begin
{$IF Defined(MACOS)}
    // OpenSSL wird zusammen mit MailNotesAgent.app ausgeliefert.
    // IndySecOpenSSL soll deshalb zuerst direkt neben dem Executable suchen:
    //   MailNotesAgent.app/Contents/MacOS/libssl.3.dylib
    //   MailNotesAgent.app/Contents/MacOS/libcrypto.3.dylib
    GetIOpenSSLDDL.SetOpenSSLPath(ExtractFilePath(ParamStr(0)));
{$ENDIF}
    FSSLIOHandler := TIdSecServerIOHandlerSSLOpenSSL.Create(nil);
    FServer.IOHandler := FSSLIOHandler;
    FServer.OnQuerySSLPort := HandleQuerySSLPort;
  end;
{$ENDIF}
end;

destructor THttpServer.Destroy;
begin
  try
    Stop;
  finally
    FreeAndNil(FExchange);
    FServer.Free;
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
    FSSLIOHandler.Free;
{$ENDIF}
    FStickyWindows.Free;
    FEditorWindow.Free;
    FFileWindow.Free;
    FLogLock.Free;
    FDatabaseLock.Free;
    FBackupLock.Free;
  end;
  inherited;
end;

procedure THttpServer.Start;
const
 {$IFDEF MAILNOTES_HTTP_TEST}ExchangePort=48584;{$ELSE}ExchangePort=48572;{$ENDIF}
begin
  if FServer.Active then
    Exit;

{$IF Defined(MSWINDOWS) or Defined(MACOS)}
  if TRuntimeConfig.UseHttps then
  begin
    if not TFile.Exists(TAppPaths.TlsCertificateFile) then
      raise Exception.CreateFmt(
        AgentText('TLS-Zertifikat nicht gefunden: %s'),
        [TAppPaths.TlsCertificateFile]
      );

    if not TFile.Exists(TAppPaths.TlsPrivateKeyFile) then
      raise Exception.CreateFmt(
        AgentText('TLS-Schlüssel nicht gefunden: %s'),
        [TAppPaths.TlsPrivateKeyFile]
      );

    FSSLIOHandler.SSLOptions.CertFile := TAppPaths.TlsCertificateFile;
    FSSLIOHandler.SSLOptions.KeyFile := TAppPaths.TlsPrivateKeyFile;
    // IndySecOpenSSL verwendet mit OpenSSL 3 standardmäßig TLS 1.2/1.3.
    // Wir setzen dies explizit, damit ältere Protokolle nie angeboten werden.
    FSSLIOHandler.SSLOptions.SSLVersions := [sslvTLSv1_2, sslvTLSv1_3];
  end;
{$ENDIF}

  FServer.Bindings.Clear;
  with FServer.Bindings.Add do
  begin
    IP := TRuntimeConfig.HttpBindAddress;
    Port := TRuntimeConfig.HttpPort;
  end;
{$IF Defined(MACOS) and not Defined(DEBUG)}
  // Outlook/macOS kann "localhost" bevorzugt als ::1 auflösen.
  // Deshalb im Produktionsbetrieb zusätzlich explizit auf IPv6-Loopback lauschen.
  with FServer.Bindings.Add do
  begin
    IPVersion := Id_IPv6;
    IP := '::1';
    Port := TRuntimeConfig.HttpPort;
  end;
{$ENDIF}
  FServer.DefaultPort := TRuntimeConfig.HttpPort;
  FServer.Active := True;
  if FExchange=nil then begin
    var Root:=TPath.Combine(TAppPaths.DataDirectory,'Exchange');var Cert,Key:string;
    EnsureExchangeCertificate(Root,Cert,Key);
    FExchange:=TExchangeService.Create(Root,Cert,Key,
      function(Package:TJSONObject;const PeerID,Hash:string):string
      begin
        TMonitor.Enter(FDatabaseLock);
        try Result:=FStickyWindows.Store.ImportExchange(Package,PeerID,Hash);
        finally TMonitor.Exit(FDatabaseLock);end;
      end,ExchangePort,nil,True,
      procedure(ID:string)
      begin
        ExchangeReceived(ID);
        if TExchangeReceiveSettings.Enabled then FStickyWindows.ShowReceived(ID);
      end);
  end;
  FStickyWindows.Restore;
end;

procedure THttpServer.Stop;
begin
  if FServer.Active then
    FServer.Active := False;
  FreeAndNil(FExchange);
end;

function THttpServer.ChangeDatabasePath(
  const APath: string;
  out AMode: string
): string;
begin
  TMonitor.Enter(FDatabaseLock);
  try
    Result := FDatabase.ChangeDatabasePath(APath, AMode);
    Inc(FFileLinkGeneration);Inc(FEditorGeneration);
  finally
    TMonitor.Exit(FDatabaseLock);
  end;
end;

function THttpServer.BackupFingerprint:string;
var Text:string;
  procedure AddFile(const Path:string);
  begin
    Text:=Text+Path+':';
    if TFile.Exists(Path) then Text:=Text+TFile.GetSize(Path).ToString+':'+FormatDateTime('yyyymmddhhnnsszzz',TFile.GetLastWriteTimeUtc(Path));
    Text:=Text+';';
  end;
begin
  Text:='full-backup-v1;';AddFile(TAppPaths.DatabaseFile);AddFile(TAppPaths.DatabaseFile+'-wal');
  Result:=THashSHA2.GetHashString(Text+FStickyWindows.Store.BackupFingerprint);
end;
procedure THttpServer.CaptureBackup(const Directory:string;const Captured:TProc<string>);
begin
  TMonitor.Enter(FDatabaseLock);
  try
    FStickyWindows.FlushAllLayouts;
    FStickyWindows.Store.ExportSnapshot(TPath.Combine(Directory,'StickyNotes'),procedure
      begin
        FDatabase.WriteBackupSnapshot(TPath.Combine(Directory,'database.sqlite'));
        if Assigned(Captured) then Captured(BackupFingerprint);
      end);
  finally TMonitor.Exit(FDatabaseLock);end;
end;
function THttpServer.BackupDataChanged:Boolean;
var V:TJSONValue;CacheFile:string;
begin
  Result:=True;CacheFile:=TPath.Combine(TAppPaths.DataDirectory,'last-full-backup.json');
  TMonitor.Enter(FDatabaseLock);
  try
    if not TFile.Exists(CacheFile) then Exit;
    V:=nil;
    try
      V:=TJSONObject.ParseJSONValue(TFile.ReadAllText(CacheFile,TEncoding.UTF8));
      try
        if not (V is TJSONObject) or (V.GetValue<string>('path','')<>TAppPaths.LastSuccessfulBackup) then Exit;
        FStickyWindows.FlushAllLayouts;
        Result:=V.GetValue<string>('fingerprint','')<>BackupFingerprint;
      finally V.Free;end;
    except Result:=True;end;
  finally TMonitor.Exit(FDatabaseLock);end;
end;
function THttpServer.CreateDatabaseBackup(const ADestinationDirectory:string;const ARetentionCount:Integer):string;
var Retention:Integer;Fingerprint,CacheFile,TempFile:string;State:TJSONObject;
begin
  if not TMonitor.TryEnter(FBackupLock) then raise Exception.Create(AgentText('Eine MailNotes-Sicherung oder Wiederherstellung läuft bereits.'));
  try
    Retention:=ARetentionCount;if Retention<=0 then Retention:=TAppPaths.BackupRetentionCount;
    Result:=TFullBackup.CreateArchive(ADestinationDirectory,procedure(Directory:string)
      begin
        TMonitor.Enter(FDatabaseLock);
        try
          CaptureBackup(Directory,procedure(Value:string) begin Fingerprint:=Value;end);
        finally TMonitor.Exit(FDatabaseLock);end;
      end,Retention);
    TAppPaths.SetLastSuccessfulBackup(Result);
    // Record the captured state, not the state after a slow cloud upload.
    CacheFile:=TPath.Combine(TAppPaths.DataDirectory,'last-full-backup.json');TempFile:=CacheFile+'.tmp';
    State:=TJSONObject.Create.AddPair('path',Result).AddPair('fingerprint',Fingerprint);
    try
      try
        TFile.WriteAllText(TempFile,State.ToJSON,TEncoding.UTF8);
        if TFile.Exists(CacheFile) then TFile.Delete(CacheFile);TFile.Move(TempFile,CacheFile);
      except { Missing cache only causes another backup, never lost data. }end;
    finally State.Free;end;
  finally TMonitor.Exit(FBackupLock);end;
end;
function THttpServer.RestoreDatabaseBackup(const ABackupFile:string):string;
var Restored:Boolean;
begin
  if not TMonitor.TryEnter(FBackupLock) then raise Exception.Create(AgentText('Eine MailNotes-Sicherung oder Wiederherstellung läuft bereits.'));
  try
    if FExchange<>nil then FExchange.Pause(True);
    try
    TMonitor.Enter(FDatabaseLock);
    try
      if FEditorWindow.BlocksBackupRestore then raise Exception.Create(AgentText('Bitte schließen Sie vor der Wiederherstellung alle MailNotes-Editoren und Haftnotizen.')+sLineBreak+sLineBreak+FEditorWindow.Session.Snapshot.Subject);
      FStickyWindows.BeginBackupRestore;Restored:=False;
      try
        Result:=TFullBackup.Restore(ABackupFile,TPath.Combine(TAppPaths.DataDirectory,'RestoreSafety'),FDatabase,FStickyWindows.Store,
          procedure(Directory:string) begin CaptureBackup(Directory);end);
        if FEditorWindow.Session.Snapshot.State='open' then FEditorWindow.Session.Close(FEditorWindow.Session.Snapshot.Token);
        Inc(FFileLinkGeneration);Inc(FEditorGeneration);Restored:=True;
      finally FStickyWindows.EndBackupRestore(Restored);end;
    finally TMonitor.Exit(FDatabaseLock);end;
    finally if FExchange<>nil then FExchange.Pause(False);end;
  finally TMonitor.Exit(FBackupLock);end;
end;

{$IF Defined(MSWINDOWS) or Defined(MACOS)}
procedure THttpServer.HandleQuerySSLPort(APort: Word; var VUseSSL: Boolean);
begin
  VUseSSL := TRuntimeConfig.UseHttps and (APort = TRuntimeConfig.HttpPort);
end;
{$ENDIF}

procedure THttpServer.HandleServerException(AContext: TIdContext; AException: Exception);
begin
  // A normal peer disconnect is not an error.
  if AException.ClassName = 'EIdConnClosedGracefully' then Exit;
  // Includes protocol/TLS failures before an HTTP request reaches its handler.
  TMNDiagnostics.Error('HTTP-worker', AException.ClassName + ': ' + AException.Message);
end;

procedure THttpServer.HandleCommandGet(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  StartedAt: UInt64;
  RequestLabel: string;
  ThreadLabel: string;
begin
  StartedAt := TThread.GetTickCount64;
  // Document enthält nur den URL-Pfad, keine Query-Parameter oder Request-Bodies.
  RequestLabel := ARequestInfo.Command + ' ' + ARequestInfo.Document;
  ThreadLabel := IntToStr(TThread.CurrentThread.ThreadID);
  TMNDiagnostics.Write(2, 'HTTP', 'begin thread=' + ThreadLabel + ' ' + RequestLabel);
  try
    try
  ApplyCors(ARequestInfo, AResponseInfo);

  if SameText(ARequestInfo.Command, 'OPTIONS') then
  begin
    AResponseInfo.ResponseNo := 204;
    AResponseInfo.ContentText := '';
    Exit;
  end;

  if SameText(ARequestInfo.Command, 'GET') and
     (TRuntimeConfig.ServeAddinFiles {$IF Defined(MAILNOTES_EDITOR_UI_TEST)}or True{$ENDIF}) and
     TryServeAddinFile(ARequestInfo, AResponseInfo) then
    Exit;

  if (SameText(ARequestInfo.Document, '/language') or SameText(ARequestInfo.Document, '/language/restart')) then
  begin HandleLanguage(ARequestInfo,AResponseInfo);Exit;end;
  if SameText(ARequestInfo.Document, '/appearance') then
  begin HandleAppearance(ARequestInfo, AResponseInfo);Exit;end;

  if SameText(ARequestInfo.Document,'/exchange/receive/settings') then begin HandleReceiveSettings(ARequestInfo,AResponseInfo);Exit;end;
  if ARequestInfo.Document.StartsWith('/sticky/exchange/') then begin HandleExchange(ARequestInfo,AResponseInfo);Exit;end;
  if ARequestInfo.Document.StartsWith('/sticky/') then begin HandleSticky(ARequestInfo,AResponseInfo);Exit;end;

  if ARequestInfo.Document.StartsWith('/editor/') then
  begin HandleEditor(ARequestInfo, AResponseInfo);Exit;end;

  if ARequestInfo.Document.StartsWith('/filelinks') then
  begin HandleFileLinks(ARequestInfo, AResponseInfo); Exit; end;

  // Indy verarbeitet gleichzeitige HTTP-Anfragen in unterschiedlichen Threads.
  // Sämtliche Handler teilen sich jedoch eine FireDAC-Verbindung. FireDAC-
  // Verbindungen dürfen nicht parallel von mehreren Threads verwendet werden.
  // Deshalb wird eine Anfrage vollständig abgearbeitet, bevor die nächste auf
  // die gemeinsame Datenbank zugreifen kann.
  TMonitor.Enter(FDatabaseLock);
  try
    if SameText(ARequestInfo.Document, '/note/lock/settings') then
    begin HandleAutoLockSettings(ARequestInfo, AResponseInfo);Exit;end;
    if SameText(ARequestInfo.Document, '/note/lock') then
    begin HandleNoteLock(ARequestInfo, AResponseInfo);Exit;end;
    if SameText(ARequestInfo.Document,'/versioning') or ARequestInfo.Document.StartsWith('/note/versions') then
    begin HandleHistory(ARequestInfo,AResponseInfo);Exit;end;
    if SameText(ARequestInfo.Command, 'POST') then
    begin
      if SameText(ARequestInfo.Document, '/note') then
        HandleSave(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/log') then
        HandleLog(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/mail/refresh') then
        HandleMailRefresh(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/favorite') then
        HandleFavoriteSet(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/linkbuffer') then
        HandleLinkBufferSet(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/pendingopen') then
        HandlePendingOpenSet(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/graph/decision') then
        HandleGraphDecision(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/repairqueue') then
        HandleRepairQueueAdd(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/repairqueue/status') then
        HandleRepairQueueStatus(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/database/path') then
        HandleDatabasePath(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/database/backup') then
        HandleDatabaseBackup(ARequestInfo, AResponseInfo)
      else
        HandleNotFound(AResponseInfo);
      Exit;
    end;

    if SameText(ARequestInfo.Command, 'DELETE') then
    begin
      if SameText(ARequestInfo.Document, '/note') then
        HandleNoteDelete(ARequestInfo, AResponseInfo)
      else if SameText(ARequestInfo.Document, '/linkbuffer') then
        HandleLinkBufferClear(AResponseInfo)
      else if SameText(ARequestInfo.Document, '/pendingopen') then
        HandlePendingOpenClear(AResponseInfo)
      else if SameText(ARequestInfo.Document, '/backlinks') then
        HandleBacklinkDelete(ARequestInfo, AResponseInfo)
      else
        HandleNotFound(AResponseInfo);
      Exit;
    end;

    RouteRequest(ARequestInfo, AResponseInfo);
  finally
    TMonitor.Exit(FDatabaseLock);
  end;
  except
    on E: ENoteLocked do SendJson(AResponseInfo, '{"error":"note_locked"}', 423);
    on E: Exception do
    begin
      TMNDiagnostics.Error('HTTP', 'exception thread=' + ThreadLabel +
        ' ' + RequestLabel + ' ' + E.ClassName + ': ' + E.Message);
      raise;
    end;
    end;
  finally
    TMNDiagnostics.Write(2, 'HTTP', 'end thread=' + ThreadLabel +
      ' ' + RequestLabel + ' status=' + IntToStr(AResponseInfo.ResponseNo) +
      ' elapsedMs=' + IntToStr(TThread.GetTickCount64 - StartedAt));
  end;
end;
function THttpServer.ContentTypeForFile(const AFileName: string): string;
var
  Ext: string;
begin
  Ext := LowerCase(TPath.GetExtension(AFileName));

  if Ext = '.html' then
    Exit('text/html; charset=utf-8');
  if Ext = '.js' then
    Exit('application/javascript; charset=utf-8');
  if Ext = '.css' then
    Exit('text/css; charset=utf-8');
  if Ext = '.png' then
    Exit('image/png');
  if Ext = '.ico' then
    Exit('image/x-icon');
  if Ext = '.xml' then
    Exit('application/xml; charset=utf-8');

  Result := 'application/octet-stream';
end;

function THttpServer.TryServeAddinFile(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
): Boolean;
var
  RequestPath: string;
  RelativePath: string;
  BaseDirectory: string;
  FullName: string;
  Allowed: Boolean;
begin
  Result := False;
  RequestPath := ARequestInfo.Document;

  if RequestPath = '/' then
    RequestPath := '/taskpane.html';

  while RequestPath.StartsWith('/') do
    Delete(RequestPath, 1, 1);

  RelativePath := RequestPath.Replace('/', PathDelim);

  Allowed :=
    SameText(RelativePath, 'taskpane.html') or
    SameText(RelativePath, 'editor.html') or
    SameText(RelativePath, 'sticky-manager.html') or
    SameText(RelativePath, 'sticky-manager.js') or
    SameText(RelativePath, 'taskpane.js') or
    SameText(RelativePath, 'commands.html') or
    SameText(RelativePath, 'commands.js') or
    SameText(RelativePath, 'polyfill.js') or
    SameText(RelativePath, 'manifest.xml') or
    SameText(TPath.GetExtension(RelativePath), '.css') or
    RelativePath.StartsWith('assets' + PathDelim, True);

  if not Allowed then
    Exit(False);

  BaseDirectory := IncludeTrailingPathDelimiter(
    TPath.GetFullPath(TAppPaths.AddinDirectory)
  );
  {$IF Defined(MAILNOTES_EDITOR_UI_TEST)}
  BaseDirectory := IncludeTrailingPathDelimiter(TPath.GetFullPath(GetEnvironmentVariable('MAILNOTES_EDITOR_TEST_ADDIN')));
  {$ENDIF}
  FullName := TPath.GetFullPath(TPath.Combine(BaseDirectory, RelativePath));

  // Kein Directory Traversal außerhalb des Add-in-Verzeichnisses.
  if not FullName.StartsWith(BaseDirectory, True) then
    Exit(False);

  if not TFile.Exists(FullName) then
    Exit(False);

  AResponseInfo.ResponseNo := 200;
  AResponseInfo.ContentType := ContentTypeForFile(FullName);
  AResponseInfo.CacheControl := 'no-cache';
  AResponseInfo.ContentStream := TFileStream.Create(
    FullName,
    fmOpenRead or fmShareDenyNone
  );
  AResponseInfo.FreeContentStream := True;
  Result := True;
end;

procedure THttpServer.RouteRequest(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  if SameText(ARequestInfo.Document, '/ping') then
    HandlePing(AResponseInfo)
  else if SameText(ARequestInfo.Document, '/version') then
    HandleVersion(AResponseInfo)
  else if SameText(ARequestInfo.Document, '/stats') then
    HandleStats(AResponseInfo)
  else if SameText(ARequestInfo.Document, '/database/path') then
    HandleDatabasePathGet(AResponseInfo)
  else if SameText(ARequestInfo.Document, '/note') then
    HandleNote(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/resolve') then
    HandleResolve(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/backlinks') then
    HandleBacklinks(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/reminders/count') then
  begin
    var Counts := FDatabase.ReminderCounts;
    SendJson(AResponseInfo, '{"count":' + Counts.Active.ToString +
      ',"dueCount":' + Counts.Due.ToString + ',"futureCount":' + Counts.Future.ToString +
      ',"completedCount":' + Counts.Completed.ToString + '}');
  end
  else if SameText(ARequestInfo.Document, '/search') then
    HandleSearch(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/favorites') then
    HandleFavorites(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/tags') then
    HandleTags(AResponseInfo)
  else if SameText(ARequestInfo.Document, '/note/image') then
    HandleNoteImage(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/note/tags') then
    HandleNoteTags(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/persons') then
    HandlePersons(AResponseInfo)
  else if SameText(ARequestInfo.Document, '/note/persons') then
    HandleNotePersons(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/linkbuffer') then
    HandleLinkBufferGet(AResponseInfo)
  else if SameText(ARequestInfo.Document, '/pendingopen') then
    HandlePendingOpenGet(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/graph/offer') then
    HandleGraphOffer(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/repairqueue/count') then
    HandleRepairQueueCount(ARequestInfo, AResponseInfo)
  else if SameText(ARequestInfo.Document, '/repairqueue') then
    HandleRepairQueueList(ARequestInfo, AResponseInfo)
  else
    HandleNotFound(AResponseInfo);
end;

procedure THttpServer.HandlePing(AResponseInfo: TIdHTTPResponseInfo);
begin
  SendJson(
    AResponseInfo,
    '{' +
    '"status":"ok",' +
    '"version":"' + JsonEscape(TAppInfo.Version) + '",' +
    '"schema":7,' +
    '"identity":"MailNotesID"' +
    '}'
  );
end;

procedure THttpServer.HandleFileLinks(ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo);
var
  MailID, Token, State, LinkID, Subject, Json, Origin: string;
  NoteID: Integer; Generation: Int64;
  Paths: TArray<string>;
  Note: TNote;
  Links: TArray<TNoteFileLink>;
  Link: TNoteFileLink;
  Found, Available, AllowedOrigin: Boolean;
  Scheme: string;
begin
  // Native UI and file opening require an explicit same-origin/custom-header request.
  // A plain cross-site form must never be able to launch a window or a file.
  Origin := ARequestInfo.RawHeaders.Values['Origin'];
  if TRuntimeConfig.UseHttps then Scheme := 'https://' else Scheme := 'http://';
  AllowedOrigin := (Origin = '') or TRuntimeConfig.IsAllowedCorsOrigin(Origin) or
    SameText(Origin, Scheme + 'localhost:' + TRuntimeConfig.HttpPort.ToString) or
    SameText(Origin, Scheme + '127.0.0.1:' + TRuntimeConfig.HttpPort.ToString);
  if not AllowedOrigin or
     (ARequestInfo.RawHeaders.Values['X-MailNotes-FileLinks'] <> '1') then
  begin SendJson(AResponseInfo, '{"ok":false,"message":"Anfrage nicht erlaubt."}', 403); Exit; end;
  try
    MailID := Trim(ARequestInfo.Params.Values['mailNotesId']);
    LinkID := Trim(ARequestInfo.Params.Values['linkId']);
    if SameText(ARequestInfo.Document, '/filelinks/session') and SameText(ARequestInfo.Command, 'GET') then
    begin
      Token := ARequestInfo.Params.Values['token'];
      State := FFileWindow.Snapshot(Token, MailID, NoteID, Generation, Paths);
      if State = 'ready' then begin
        TMonitor.Enter(FDatabaseLock);
        try
        try
          if Generation <> FFileLinkGeneration then
            raise Exception.Create(RSHttpServerDieUrsprunglicheZuordnungIstNichtMehr);
          RequireEditorWrite(ARequestInfo,MailID,'');
          FDatabase.AddFileLinks(MailID, NoteID, Paths, TAppInfo.PlatformName);
          FFileWindow.Finish(Token, Paths);
          State := FFileWindow.Snapshot(Token, MailID, NoteID, Generation, Paths);
        except
          on E: Exception do begin FFileWindow.Fail(Token, E.Message); raise; end;
        end;
        finally TMonitor.Exit(FDatabaseLock); end;
      end;
      SendJson(AResponseInfo, '{"ok":true,"state":"' + JsonEscape(State) +
        '","revision":' + FFileWindow.Revision.ToString + ',"message":"' + JsonEscape(FFileWindow.Feedback) + '"}'); Exit;
    end;
    if MailID = '' then begin SendJson(AResponseInfo, '{"ok":false,"message":"Notiz fehlt."}', 400); Exit; end;
    if SameText(ARequestInfo.Document, '/filelinks/window') and SameText(ARequestInfo.Command, 'POST') then
    begin
      TMonitor.Enter(FDatabaseLock);
      try
        Note := FDatabase.FindByMailNotesID(MailID);
        try
          if (Note = nil) or (Note.ID = 0) or Note.IsDeleted then
            raise Exception.Create(RSHttpServerBitteZuerstDieNotizSpeichern);
          RequireEditorWrite(ARequestInfo,MailID,'');
          FDatabase.RequireNoteUnlocked(MailID);
          Subject := Copy(Note.Subject, 1, 200);
          Links := FDatabase.FileLinks(MailID); SetLength(Paths, Length(Links));
          for var I := 0 to High(Links) do Paths[I] := Links[I].Path;
          Token := FFileWindow.BeginSelection(MailID, Subject, Note.ID, FFileLinkGeneration, Paths);
        finally Note.Free; end;
      finally TMonitor.Exit(FDatabaseLock); end;
      SendJson(AResponseInfo, '{"ok":true,"token":"' + JsonEscape(Token) + '"}'); Exit;
    end;
    TMonitor.Enter(FDatabaseLock);
    try
      if SameText(ARequestInfo.Document, '/filelinks') and SameText(ARequestInfo.Command, 'DELETE') then
      begin
        RequireEditorWrite(ARequestInfo,MailID,'');
        FDatabase.DeleteFileLink(MailID, LinkID);
        SendJson(AResponseInfo, '{"ok":true}'); Exit;
      end;
      Links := FDatabase.FileLinks(MailID);
    finally TMonitor.Exit(FDatabaseLock); end;
    // Filesystem work is deliberately outside the shared database lock. A slow
    // network/removable drive must not hold up note saves or reminders.
    if SameText(ARequestInfo.Document, '/filelinks') and SameText(ARequestInfo.Command, 'GET') then
    begin
      Json := '{"ok":true,"files":['; Found := False;
      for Link in Links do begin
        if Found then Json := Json + ','; Found := True;
        Json := Json + '{"id":"' + JsonEscape(Link.ID) + '","name":"' +
          JsonEscape(FileNameOnly(Link.Path)) + '","path":"' + JsonEscape(Link.Path) + '","local":' +
          LowerCase(BoolToStr(Link.Platform = TAppInfo.PlatformName, True)) + '}';
      end;
      SendJson(AResponseInfo, Json + ']}'); Exit;
    end;
    Found := False;
    for Link in Links do if Link.ID = LinkID then begin Found := True; Break; end;
    if not Found then begin SendJson(AResponseInfo, '{"ok":false,"message":"Dateiverknüpfung nicht gefunden."}', 404); Exit; end;
    Available := (Link.Platform = TAppInfo.PlatformName) and TFile.Exists(Link.Path);
    if SameText(ARequestInfo.Document, '/filelinks/check') and SameText(ARequestInfo.Command, 'GET') then
    begin
      SendJson(AResponseInfo, '{"ok":true,"available":' + LowerCase(BoolToStr(Available, True)) + '}'); Exit;
    end;
    if SameText(ARequestInfo.Document, '/filelinks/open') and SameText(ARequestInfo.Command, 'POST') then
    begin
      if not Available then raise Exception.Create(RSHttpServerDateiIstAufDiesemGeratNicht);
{$IF Defined(MSWINDOWS)}
      if ShellExecute(0, 'open', PChar(Link.Path), nil, nil, SW_SHOWNORMAL) <= 32 then
        raise Exception.Create(RSHttpServerDateiKonnteNichtGeoffnetWerden);
{$ELSEIF Defined(MACOS)}
      if not TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace).openURL(
        TNSURL.Wrap(TNSURL.OCClass.fileURLWithPath(StrToNSStr(Link.Path)))) then
        raise Exception.Create(RSHttpServerDateiKonnteNichtGeoffnetWerden);
{$ENDIF}
      SendJson(AResponseInfo, '{"ok":true}'); Exit;
    end;
    SendJson(AResponseInfo, '{"ok":false,"message":"Unbekannte Dateilink-Anfrage."}', 404);
  except
    on E: ENoteLocked do SendJson(AResponseInfo, '{"error":"note_locked","message":"Die Notiz ist gesperrt. Bitte zuerst entsperren."}', 423);
    on E: Exception do SendJson(AResponseInfo, '{"ok":false,"message":"' + JsonEscape(E.Message) + '"}', 400);
  end;
end;

procedure THttpServer.HandleHistory(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var MailID,Session,Version,Action,P,Media,Hash:string;ID:Integer;varExpectedHistoryRevision:Int64;V:TJSONValue;Images:TJSONArray;E:TJSONValue;Bytes:TBytes;Stream:TMemoryStream;
begin
  try
    if SameText(ARequestInfo.Document,'/versioning') then begin
      if SameText(ARequestInfo.Command,'POST') then begin
        P:=ARequestInfo.Params.Values['enabled'];if (P<>'0') and (P<>'1') then begin SendJson(AResponseInfo,'{"error":"invalid_enabled"}',400);Exit;end;
        if P='0' then FDatabase.History.Suspend;
        TNoteHistory.SetEnabled(P='1');
      end else if not SameText(ARequestInfo.Command,'GET') then begin SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;end;
      SendJson(AResponseInfo,TNoteHistory.Settings.Json);Exit;
    end;
    Session:=ARequestInfo.Params.Values['sessionId'];MailID:=ARequestInfo.Params.Values['mailNotesId'];Version:=ARequestInfo.Params.Values['versionId'];
    if SameText(ARequestInfo.Document,'/note/versions/close') and SameText(ARequestInfo.Command,'POST') then begin FDatabase.History.Finish(Session);SendJson(AResponseInfo,'{"closed":true}');Exit;end;
    ID:=FDatabase.History.NoteID(MailID);if ID=0 then begin SendJson(AResponseInfo,'{"error":"note_not_found"}',404);Exit;end;
    if SameText(ARequestInfo.Document,'/note/versions/current') and SameText(ARequestInfo.Command,'GET') then begin SendJson(AResponseInfo,FDatabase.History.Current(ID));Exit;end;
    if SameText(ARequestInfo.Document,'/note/versions') and SameText(ARequestInfo.Command,'GET') then begin SendJson(AResponseInfo,'{"versions":'+FDatabase.History.List(ID)+'}');Exit;end;
    if SameText(ARequestInfo.Document,'/note/versions/item') and SameText(ARequestInfo.Command,'GET') then begin SendJson(AResponseInfo,'{"snapshot":'+FDatabase.History.Payload(ID,Version)+'}');Exit;end;
    if SameText(ARequestInfo.Document,'/note/versions/image') and SameText(ARequestInfo.Command,'GET') then begin
      V:=TJSONObject.ParseJSONValue(FDatabase.History.Payload(ID,Version));Hash:='';
      try Images:=TJSONObject(V).GetValue<TJSONArray>('images');for E in Images do if SameText(E.GetValue<string>('imageId'),ARequestInfo.Params.Values['imageId']) then Hash:=E.GetValue<string>('hash');finally V.Free;end;
      if (Hash='') or not FDatabase.History.Image(Hash,Media,Bytes) then begin SendJson(AResponseInfo,'{"error":"image_not_found"}',404);Exit;end;
      Stream:=TMemoryStream.Create;if Length(Bytes)>0 then Stream.WriteBuffer(Bytes,Length(Bytes));Stream.Position:=0;
      AResponseInfo.ContentType:=Media;AResponseInfo.ContentStream:=Stream;AResponseInfo.FreeContentStream:=True;AResponseInfo.ResponseNo:=200;Exit;
    end;
    if not SameText(ARequestInfo.Command,'POST') then begin SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;end;
    if SameText(ARequestInfo.Document,'/note/versions/begin') then FDatabase.History.BeginEdit(ID,Session,FDatabase.History.Capture(ID))
    else if SameText(ARequestInfo.Document,'/note/versions/touch') then FDatabase.History.Touch(ID,Session)
    else if SameText(ARequestInfo.Document,'/note/versions/restore') then begin
      if not TryStrToInt64(ARequestInfo.Params.Values['expectedRevision'],varExpectedHistoryRevision) then raise Exception.Create('invalid_revision');
      if ARequestInfo.Params.Values['editorSession']<>'' then RequireEditorSession(ARequestInfo.Params.Values['editorSession'],MailID);
      RequireEditorWrite(ARequestInfo,MailID,'');
      FDatabase.RestoreNoteVersion(MailID,Version,varExpectedHistoryRevision);Inc(FFileLinkGeneration);
      if ARequestInfo.Params.Values['editorSession']<>'' then FEditorWindow.Session.AdvanceGeneration(ARequestInfo.Params.Values['editorSession'],FEditorGeneration);
    end else begin SendJson(AResponseInfo,'{"error":"not_found"}',404);Exit;end;
    SendJson(AResponseInfo,'{"ok":true}');
  except
    on E:ENoteLocked do SendJson(AResponseInfo,'{"error":"note_locked"}',423);
    on E:ENoteImageConflict do SendJson(AResponseInfo,'{"error":"revision_conflict"}',409);
    on E:Exception do SendJson(AResponseInfo,'{"error":"'+JsonEscape(E.Message)+'"}',400);
  end;
end;

procedure THttpServer.HandleLanguage(ARequestInfo:TIdHTTPRequestInfo;AResponseInfo:TIdHTTPResponseInfo);
var Origin,Scheme,Value:string;
begin
  Origin:=ARequestInfo.RawHeaders.Values['Origin'];if TRuntimeConfig.UseHttps then Scheme:='https://' else Scheme:='http://';
  if (Origin<>'') and not TRuntimeConfig.IsAllowedCorsOrigin(Origin) and
    not SameText(Origin,Scheme+'localhost:'+TRuntimeConfig.HttpPort.ToString) and
    not SameText(Origin,Scheme+'127.0.0.1:'+TRuntimeConfig.HttpPort.ToString) then begin SendJson(AResponseInfo,'{"error":"origin_not_allowed"}',403);Exit;end;
  if SameText(ARequestInfo.Command,'POST') then begin
    if ARequestInfo.RawHeaders.Values['X-MailNotes-Language']<>'1' then begin SendJson(AResponseInfo,'{"error":"missing_language_header"}',403);Exit;end;
    if SameText(ARequestInfo.Document,'/language/restart') then begin
      ScheduleLanguageRestart;SendJson(AResponseInfo,'{"ok":true}');Exit;
    end;
    Value:=ARequestInfo.Params.Values['language'];
    if (Value<>'auto') and (Value<>'de') and (Value<>'en') and (Value<>'nl') then begin SendJson(AResponseInfo,'{"error":"invalid_language"}',400);Exit;end;
    TLanguageSettings.SetLanguage(Value);
  end else if not SameText(ARequestInfo.Command,'GET') or SameText(ARequestInfo.Document,'/language/restart') then begin SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;end;
  SendJson(AResponseInfo,TLanguageSettings.Json);
end;

procedure THttpServer.HandleAppearance(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var Style, Origin, Scheme: string;
begin
  try
    Origin := ARequestInfo.RawHeaders.Values['Origin'];
    if TRuntimeConfig.UseHttps then Scheme := 'https://' else Scheme := 'http://';
    if (Origin <> '') and not TRuntimeConfig.IsAllowedCorsOrigin(Origin) and
       not SameText(Origin, Scheme + 'localhost:' + TRuntimeConfig.HttpPort.ToString) and
       not SameText(Origin, Scheme + '127.0.0.1:' + TRuntimeConfig.HttpPort.ToString) then
    begin SendJson(AResponseInfo, '{"error":"origin_not_allowed"}', 403);Exit;end;
    if SameText(ARequestInfo.Command, 'POST') then
    begin
      if ARequestInfo.RawHeaders.Values['X-MailNotes-Appearance'] <> '1' then
      begin SendJson(AResponseInfo, '{"error":"missing_appearance_header"}', 403);Exit;end;
      Style := ARequestInfo.Params.Values['iconStyle'];
      if (Style <> 'monochrome') and (Style <> 'color') then
      begin SendJson(AResponseInfo, '{"error":"invalid_icon_style"}', 400);Exit;end;
      TIconAppearance.SetStyle(Style);
    end else if not SameText(ARequestInfo.Command, 'GET') then
    begin SendJson(AResponseInfo, '{"error":"method_not_allowed"}', 405);Exit;end;
    SendJson(AResponseInfo, TIconAppearance.Json);
  except on E: Exception do SendJson(AResponseInfo, '{"error":"appearance_unavailable"}', 500);end;
end;

procedure THttpServer.HandleVersion(AResponseInfo: TIdHTTPResponseInfo);
begin
  SendJson(
    AResponseInfo,
    '{' +
    '"name":"MailNotesAgent",' +
    '"capabilities":{"noteImages":true,"noteWorkflow":true,"fileLinks":true,"noteVersions":true,"iconAppearance":true,"noteLock":true,"noteAutoLock":true,"exchangeReceiveSettings":true,"nativeEditor":true,"stickyNotes":true,"stickyFileLinks":true,"stickyDirectCopy":true,"stickyPolicies":true,"stickyWindowPicker":true,"stickyCompactWindows":true,"stickyAccessProbe":true,"stickyContextWindowFix":true,"stickyMenuToggle":true,"stickyManagerActiveSpace":true,"stickySnoozeHides":true,"stickyScheduledReminderHides":true,"stickyNativeImages":true},' +
    '"debugEnabled":' + LowerCase(BoolToStr(TMNDiagnostics.DebugEnabled, True)) + ',' +
    '"version":"' + JsonEscape(TAppInfo.Version) + '",' +
    '"platform":"' + JsonEscape(TAppInfo.PlatformName) + '",' +
    '"port":' + TRuntimeConfig.HttpPort.ToString + ',' +
    '"agentPath":"' + JsonEscape(TAppPaths.AgentFile) + '",' +
    '"addinPath":"' + JsonEscape(TAppPaths.AddinDirectory) + '",' +
    '"databasePath":"' + JsonEscape(TAppPaths.DatabaseFile) + '"' +
    '}'
  );
end;


procedure THttpServer.HandleDatabasePathGet(AResponseInfo: TIdHTTPResponseInfo);
begin
  SendJson(
    AResponseInfo,
    '{"databasePath":"' + JsonEscape(TAppPaths.DatabaseFile) + '"}'
  );
end;


procedure THttpServer.HandleDatabasePath(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  RequestedPath: string;
  NewPath: string;
  Mode: string;
begin
  RequestedPath := Trim(ARequestInfo.Params.Values['path']);
  if RequestedPath = '' then
  begin
    SendJson(AResponseInfo, '{"error":"missing_path"}', 400);
    Exit;
  end;

  try
    NewPath := ChangeDatabasePath(RequestedPath, Mode);
    SendJson(
      AResponseInfo,
      '{' +
      '"ok":true,' +
      '"mode":"' + JsonEscape(Mode) + '",' +
      '"databasePath":"' + JsonEscape(NewPath) + '"' +
      '}'
    );
  except
    on E: Exception do
      SendJson(
        AResponseInfo,
        '{"error":"database_path_change_failed","message":"' +
        JsonEscape(E.Message) + '"}',
        400
      );
  end;
end;

procedure THttpServer.HandleStats(AResponseInfo: TIdHTTPResponseInfo);
var
  NoteCount: Integer;
  MailLinkCount: Integer;
  FavoriteCount: Integer;
  TagCount: Integer;
  PersonCount: Integer;
begin
  FDatabase.GetStatistics(NoteCount, MailLinkCount, FavoriteCount, TagCount, PersonCount);

  SendJson(
    AResponseInfo,
    '{' +
    '"notes":' + NoteCount.ToString + ',' +
    '"mailLinks":' + MailLinkCount.ToString + ',' +
    '"favorites":' + FavoriteCount.ToString + ',' +
    '"tags":' + TagCount.ToString + ',' +
    '"persons":' + PersonCount.ToString + ',' +
    '"version":"' + JsonEscape(TAppInfo.Version) + '"' +
    '}'
  );
end;

procedure THttpServer.HandleDatabaseBackup(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  DestinationDirectory: string;
  BackupFile: string;
begin
  DestinationDirectory := Trim(ARequestInfo.Params.Values['path']);

  if DestinationDirectory = '' then
  begin
    SendJson(
      AResponseInfo,
      '{"ok":false,"message":"Backup-Zielordner fehlt."}',
      400
    );
    Exit;
  end;

  try
    BackupFile := CreateDatabaseBackup(DestinationDirectory);
    SendJson(
      AResponseInfo,
      '{"ok":true,"backupPath":"' + JsonEscape(BackupFile) + '"}'
    );
  except
    on E: Exception do
      SendJson(
        AResponseInfo,
        '{"ok":false,"message":"' + JsonEscape(E.Message) + '"}',
        500
      );
  end;
end;

procedure THttpServer.HandleNotFound(AResponseInfo: TIdHTTPResponseInfo);
begin
  SendJson(AResponseInfo, '{"error":"not_found"}', 404);
end;

function THttpServer.NoteImagesJson(const NoteID: Integer): string;
var
  Images: TJSONArray;
begin
  Images := TJSONArray.Create;
  try
    for var Image in FDatabase.GetNoteImages(NoteID) do
      Images.AddElement(TJSONObject.Create
        .AddPair('imageId', Image.ImageID)
        .AddPair('mediaType', Image.MediaType));
    Result := Images.ToJSON;
  finally
    Images.Free;
  end;
end;

procedure THttpServer.HandleNoteImage(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Image: TNoteImage;
  MailNotesID, ImageID: string;
begin
  MailNotesID := ARequestInfo.Params.Values['mailNotesId'];
  ImageID := ARequestInfo.Params.Values['imageId'];
  if (MailNotesID = '') or (ImageID = '') then
    SendJson(AResponseInfo, '{"error":"missing_image_identity"}', 400)
  else if not FDatabase.GetNoteImage(MailNotesID, ImageID, Image) then
    SendJson(AResponseInfo, '{"error":"image_not_found"}', 404)
  else
  begin
    AResponseInfo.ResponseNo := 200;
    AResponseInfo.ContentType := Image.MediaType;
    AResponseInfo.CustomHeaders.Values['Cache-Control'] := 'no-store';
    AResponseInfo.CustomHeaders.Values['X-Content-Type-Options'] := 'nosniff';
    AResponseInfo.ContentStream := TBytesStream.Create(Image.Data);
    AResponseInfo.FreeContentStream := True;
  end;
end;

procedure THttpServer.HandleReceiveSettings(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var Value, Origin, Scheme: string;
begin
  Origin := ARequestInfo.RawHeaders.Values['Origin'];
  if TRuntimeConfig.UseHttps then Scheme := 'https://' else Scheme := 'http://';
  if (Origin <> '') and not TRuntimeConfig.IsAllowedCorsOrigin(Origin) and
     not SameText(Origin, Scheme + 'localhost:' + TRuntimeConfig.HttpPort.ToString) and
     not SameText(Origin, Scheme + '127.0.0.1:' + TRuntimeConfig.HttpPort.ToString) then
  begin SendJson(AResponseInfo, '{"error":"origin_not_allowed"}', 403);Exit;end;
  if SameText(ARequestInfo.Command, 'POST') then
  begin
    if ARequestInfo.RawHeaders.Values['X-MailNotes-Exchange'] <> '1' then
    begin SendJson(AResponseInfo, '{"error":"missing_exchange_header"}', 403);Exit;end;
    Value := ARequestInfo.Params.Values['enabled'];
    if (Value <> '0') and (Value <> '1') then
    begin SendJson(AResponseInfo, '{"error":"invalid_enabled"}', 400);Exit;end;
    TExchangeReceiveSettings.SetEnabled(Value = '1');
  end else if not SameText(ARequestInfo.Command, 'GET') then
  begin SendJson(AResponseInfo, '{"error":"method_not_allowed"}', 405);Exit;end;
  SendJson(AResponseInfo, TExchangeReceiveSettings.Json);
end;

procedure THttpServer.HandleAutoLockSettings(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var Value, Origin, Scheme: string;
begin
  Origin := ARequestInfo.RawHeaders.Values['Origin'];
  if TRuntimeConfig.UseHttps then Scheme := 'https://' else Scheme := 'http://';
  if (Origin <> '') and not TRuntimeConfig.IsAllowedCorsOrigin(Origin) and
     not SameText(Origin, Scheme + 'localhost:' + TRuntimeConfig.HttpPort.ToString) and
     not SameText(Origin, Scheme + '127.0.0.1:' + TRuntimeConfig.HttpPort.ToString) then
  begin SendJson(AResponseInfo, '{"error":"origin_not_allowed"}', 403);Exit;end;
  if SameText(ARequestInfo.Command, 'POST') then
  begin
    if ARequestInfo.RawHeaders.Values['X-MailNotes-Lock'] <> '1' then
    begin SendJson(AResponseInfo, '{"error":"missing_lock_header"}', 403);Exit;end;
    Value := ARequestInfo.Params.Values['enabled'];
    if (Value <> '0') and (Value <> '1') then
    begin SendJson(AResponseInfo, '{"error":"invalid_enabled"}', 400);Exit;end;
    TNoteLockSettings.SetEnabled(Value = '1');
  end else if not SameText(ARequestInfo.Command, 'GET') then
  begin SendJson(AResponseInfo, '{"error":"method_not_allowed"}', 405);Exit;end;
  SendJson(AResponseInfo, TNoteLockSettings.Json);
end;

function THttpServer.ExternallyEdited(const MailID, Token:string):Boolean;
var S:TEditorSnapshot;
begin
  S:=FEditorWindow.Session.Snapshot;
  Result:=(MailID<>'') and (S.State='open') and (S.Generation=FEditorGeneration) and (S.MailID=MailID) and (S.Token<>Token);
end;
procedure THttpServer.RequireEditorWrite(ARequestInfo:TIdHTTPRequestInfo;const MailID,MessageID:string);
var ID,Token:string;N:TNote;
begin
  ID:=MailID;Token:=ARequestInfo.RawHeaders.Values['X-MailNotes-Editor-Session'];
  if Token='' then Token:=ARequestInfo.Params.Values['editorSession'];
  if (ID='') and (MessageID<>'') then begin
    N:=FDatabase.FindByMessageID(MessageID);try if N<>nil then ID:=N.MailNotesID;finally N.Free;end;
  end;
  if ExternallyEdited(ID,Token) then raise ENoteLocked.Create(RSHttpServerDieNotizWirdImGrossenEditor);
end;

procedure THttpServer.RequireEditorSession(const Token, MailID: string);
var S:TEditorSnapshot;
begin
  try S:=FEditorWindow.Session.Snapshot(Token);except raise ENoteImageConflict.Create('editor_session_changed');end;
  if (S.State<>'open') or (S.MailID<>MailID) or (S.Generation<>FEditorGeneration) then
    raise ENoteImageConflict.Create('editor_session_changed');
end;

procedure THttpServer.HandleEditor(ARequestInfo:TIdHTTPRequestInfo;AResponseInfo:TIdHTTPResponseInfo);
var Origin,Scheme,Token,MailID,BaseURL,State,Feedback:string;S:TEditorSnapshot;N:TNote;Paths:TArray<string>;
begin
  Origin:=ARequestInfo.RawHeaders.Values['Origin'];if TRuntimeConfig.UseHttps then Scheme:='https://' else Scheme:='http://';
  if ((Origin<>'') and not TRuntimeConfig.IsAllowedCorsOrigin(Origin) and
      not SameText(Origin,Scheme+'localhost:'+TRuntimeConfig.HttpPort.ToString) and
      not SameText(Origin,Scheme+'127.0.0.1:'+TRuntimeConfig.HttpPort.ToString)) or
      (ARequestInfo.RawHeaders.Values['X-MailNotes-Editor']<>'1') then
  begin SendJson(AResponseInfo,'{"error":"editor_request_not_allowed"}',403);Exit;end;
  try
    Token:=ARequestInfo.Params.Values['token'];MailID:=ARequestInfo.Params.Values['mailNotesId'];
    if SameText(ARequestInfo.Document,'/editor/open') and SameText(ARequestInfo.Command,'POST') then begin
      TMonitor.Enter(FDatabaseLock);
      try
        N:=FDatabase.FindByMailNotesID(MailID);
        try
          if (N=nil) or (N.ID=0) or N.IsDeleted then raise Exception.Create(RSHttpServerBitteZuerstDieNotizSpeichern);
          BaseURL:=Scheme+'localhost:'+TRuntimeConfig.HttpPort.ToString+'/';
          Token:=FEditorWindow.Session.BeginEdit(MailID,N.Subject,BaseURL,N.ID,FEditorGeneration,ARequestInfo.Params.Values['edited']='1');
        finally N.Free;end;
      finally TMonitor.Exit(FDatabaseLock);end;
      FEditorWindow.Show;SendJson(AResponseInfo,'{"token":"'+JsonEscape(Token)+'"}');Exit;
    end;
    if SameText(ARequestInfo.Document,'/editor/state') and SameText(ARequestInfo.Command,'GET') then begin
      TMonitor.Enter(FDatabaseLock);
      try SendJson(AResponseInfo,'{"externallyEdited":'+LowerCase(BoolToStr(ExternallyEdited(MailID,''),True))+'}');
      finally TMonitor.Exit(FDatabaseLock);end;
      Exit;
    end;
    if Token='' then begin SendJson(AResponseInfo,'{"error":"missing_editor_session"}',400);Exit;end;
{$IF Defined(MAILNOTES_EDITOR_UI_TEST)}
    if SameText(ARequestInfo.Document,'/editor/test-files') and SameText(ARequestInfo.Command,'POST') then begin
      FEditorWindow.AcceptFiles([ARequestInfo.Params.Values['path']]);SendJson(AResponseInfo,'{"ok":true}');Exit;
    end;
{$ENDIF}
    try S:=FEditorWindow.Session.Snapshot(Token);
    except on E:Exception do begin SendJson(AResponseInfo,'{"error":"editor_session_not_found"}',404);Exit;end;end;
    if (SameText(ARequestInfo.Document,'/editor/mail-link') or SameText(ARequestInfo.Document,'/editor/mail-link/take')) and SameText(ARequestInfo.Command,'POST') then begin
      TMonitor.Enter(FDatabaseLock);
      try
        RequireEditorSession(Token,S.MailID);
        if SameText(ARequestInfo.Document,'/editor/mail-link') then begin
          FEditorWindow.Session.QueueMailLink(Token,ARequestInfo.Params.Values['url']);SendJson(AResponseInfo,'{"ok":true}');
        end else SendJson(AResponseInfo,'{"url":"'+JsonEscape(FEditorWindow.Session.TakeMailLink(Token))+'"}');
      finally TMonitor.Exit(FDatabaseLock);end;
      Exit;
    end;
    if SameText(ARequestInfo.Document,'/editor/close-request') and SameText(ARequestInfo.Command,'POST') then begin FEditorWindow.Session.RequestClose;SendJson(AResponseInfo,'{"ok":true}');Exit;end;
    if SameText(ARequestInfo.Document,'/editor/close') and SameText(ARequestInfo.Command,'POST') then begin FEditorWindow.Session.Close(Token);FEditorWindow.Close;SendJson(AResponseInfo,'{"ok":true}');Exit;end;
    if SameText(ARequestInfo.Document,'/editor/focus') and SameText(ARequestInfo.Command,'POST') then begin FEditorWindow.Show;SendJson(AResponseInfo,'{"ok":true}');Exit;end;
    if SameText(ARequestInfo.Document,'/editor/ready') and SameText(ARequestInfo.Command,'POST') then begin FEditorWindow.Session.MarkReady(Token);SendJson(AResponseInfo,'{"ok":true}');Exit;end;
    if SameText(ARequestInfo.Document,'/editor/external-open') and SameText(ARequestInfo.Command,'POST') then begin FEditorWindow.OpenExternal(ARequestInfo.Params.Values['url']);SendJson(AResponseInfo,'{"ok":true}');Exit;end;
    if not SameText(ARequestInfo.Document,'/editor/session') or not SameText(ARequestInfo.Command,'GET') then begin SendJson(AResponseInfo,'{"error":"not_found"}',404);Exit;end;
    TMonitor.Enter(FDatabaseLock);
    try
      if (S.State='open') and (S.Generation<>FEditorGeneration) then begin SendJson(AResponseInfo,'{"error":"editor_session_changed","message":"Die Datenbank oder Notiz wurde inzwischen ersetzt. Bitte den lokalen Text sichern und den Editor erneut oeffnen."}',409);Exit;end;
      Paths:=FEditorWindow.Session.TakeFiles(Token);
      if Length(Paths)>0 then begin
        try
          FDatabase.AddFileLinks(S.MailID,S.NoteID,Paths,TAppInfo.PlatformName);
          FEditorWindow.Session.FilesSaved(Token,Length(Paths).ToString+AgentText(' Datei(en) verknuepft.'),True);
        except on E:Exception do FEditorWindow.Session.FilesSaved(Token,RSHttpServerDateienKonntenNichtVerknuepftWerden+E.Message,False);end;
      end;
      S:=FEditorWindow.Session.Snapshot(Token);N:=FDatabase.FindByMailNotesID(S.MailID);
      try
        State:=S.State;Feedback:=S.Feedback;
        if N=nil then begin SendJson(AResponseInfo,'{"state":"closed"}');Exit;end;
        SendJson(AResponseInfo,'{"state":"'+State+'","ready":'+LowerCase(BoolToStr(S.Ready,True))+
          ',"closeRequested":'+LowerCase(BoolToStr(S.CloseRequested,True))+',"closeRevision":'+S.CloseRevision.ToString+
          ',"mailLinkPending":'+LowerCase(BoolToStr(S.MailLinkPending,True))+',"filesRevision":'+S.FilesRevision.ToString+',"feedback":"'+JsonEscape(Feedback)+'","editedBeforeOpen":'+LowerCase(BoolToStr(S.EditedBeforeOpen,True))+
          ',"identity":{"mailNotesId":"'+JsonEscape(S.MailID)+'","messageId":"'+JsonEscape(N.MessageID)+'","itemId":"'+JsonEscape(N.ItemID)+
          '","conversationId":"'+JsonEscape(N.ConversationID)+'","mailboxAddress":"'+JsonEscape(N.MailboxAddress)+
          '","subject":"'+JsonEscape(N.Subject)+'","senderName":"'+JsonEscape(N.SenderName)+'","senderAddress":"'+JsonEscape(N.SenderAddress)+'","mailDate":"'+JsonEscape(N.MailDate)+'"}}');
      finally N.Free;end;
    finally TMonitor.Exit(FDatabaseLock);end;
  except
    on E:ENoteImageConflict do SendJson(AResponseInfo,'{"error":"editor_session_changed"}',409);
    on E:Exception do SendJson(AResponseInfo,'{"error":"editor_unavailable","message":"'+JsonEscape(E.Message)+'"}',400);
  end;
end;

function THttpServer.StickyNotesList:TJSONArray;
begin Result:=FStickyWindows.List;end;
procedure THttpServer.OpenStickyNote(const ID:string);
begin FStickyWindows.Open(ID);end;
procedure THttpServer.ToggleStickyNote(const ID:string);
begin FStickyWindows.Toggle(ID);end;
procedure THttpServer.OpenStickyManager;
begin FStickyWindows.Open('manager');end;
procedure THttpServer.OpenStickyToolbarSettings;
begin
  FStickyWindows.OpenToolbarSettings;
end;
procedure THttpServer.OpenNewStickyNote;
begin
  FStickyWindows.OpenNewNote;
end;

procedure THttpServer.DeleteStickyNote(const ID: string);
begin
  TMonitor.Enter(FDatabaseLock);
  try FStickyWindows.Remove(ID);finally TMonitor.Exit(FDatabaseLock);end;
end;

procedure THttpServer.HandleExchange(Request:TIdHTTPRequestInfo;Response:TIdHTTPResponseInfo);
var D:TJSONObject;IDs:TArray<string>;ID,Token,Path,Origin,Scheme:string;
 function P(const Name:string):string;begin Result:=Request.Params.Values[Name];end;
begin
 D:=nil;
 try
  Origin:=Request.RawHeaders.Values['Origin'];Scheme:='http://';if TRuntimeConfig.UseHttps then Scheme:='https://';
  if (Request.RawHeaders.Values['X-MailNotes-Sticky']<>'1') or
    ((Origin<>'') and not SameText(Origin,Scheme+'localhost:'+TRuntimeConfig.HttpPort.ToString) and not SameText(Origin,Scheme+'127.0.0.1:'+TRuntimeConfig.HttpPort.ToString)) then raise EExchange.Create('unauthorized');
  ID:=P('id');Token:=P('token');if Token='' then Token:=Request.RawHeaders.Values['X-MailNotes-Editor-Session'];Path:=Request.Document;
  TMonitor.Enter(FDatabaseLock);
  try if FStickyWindows.Snapshot(ID,Token).State<>'open' then raise EExchange.Create('unauthorized');
  finally TMonitor.Exit(FDatabaseLock);end;
  if FExchange=nil then raise EExchange.Create('receiver_unavailable');
  if (Path='/sticky/exchange/state') and (Request.Command='GET') then D:=FExchange.State
  else if Request.Command='POST' then begin
    if Path='/sticky/exchange/configure' then FExchange.Configure(P('name'),P('host'))
    else if Path='/sticky/exchange/enable' then FExchange.Enable(P('enabled')='1')
    else if Path='/sticky/exchange/invitation' then D:=TJSONObject.Create.AddPair('code',FExchange.Invitation)
    else if Path='/sticky/exchange/connect' then FExchange.Connect(P('code'))
    else if Path='/sticky/exchange/cancel' then FExchange.Data.Cancel(P('transferId'))
    else if Path='/sticky/exchange/send' then begin
      if ID='manager' then raise EExchange.Create('note_missing');
      if P('documents')<>'' then IDs:=P('documents').Split([',']);
      var Packet:=TExchangeData.MakePackage(FStickyWindows.Store,ID,FExchange.DeviceID,P('contact'),IDs);
      try D:=TJSONObject.Create.AddPair('id',FExchange.Queue(Packet,P('contact')));finally Packet.Free;end;
    end else raise EExchange.Create('unsupported_route');
  end else raise EExchange.Create('unsupported_route');
  if D=nil then D:=TJSONObject.Create.AddPair('ok',TJSONBool.Create(True));SendJson(Response,D.ToJSON);
 except on E:Exception do begin
  D.Free;var ErrorCode:='request_failed';if E is EExchange then ErrorCode:=E.Message;D:=TJSONObject.Create.AddPair('error',ErrorCode);SendJson(Response,D.ToJSON,400);
 end;end;
 D.Free;
end;

procedure THttpServer.HandleSticky(ARequestInfo:TIdHTTPRequestInfo;AResponseInfo:TIdHTTPResponseInfo);
var Origin,Scheme,ID,Token,Path,Body,Color:string;Doc,Payload,Response:TJSONObject;Value:TJSONValue;S:TEditorSnapshot;N:TNote;Images:TArray<TNoteImage>;Image:TNoteImage;FileLinks:TArray<TNoteFileLink>;
  function P(const Key:string):string;
  begin Result:=ARequestInfo.Params.Values[Key];end;
  procedure NeedSession;
  begin
    S:=FStickyWindows.Snapshot(ID,Token);
    if S.State<>'open' then raise EStickyConflict.Create(RSHttpServerDasHaftnotizfensterIstGeschlossen);
  end;
  procedure AppendMetadata(Note:TJSONObject);
  var Tags,Persons:TJSONArray;Source:string;
  begin
    Source:=Note.GetValue<string>('sourceMailId','');
    Note.RemovePair('sourceMailId').Free;
    Tags:=TJSONArray.Create;Note.AddPair('tags',Tags);
    Persons:=TJSONArray.Create;Note.AddPair('persons',Persons);
    if Source='' then Exit;
    var NoteTags:=FDatabase.GetNoteTags(Source);
    try
      for var Tag in NoteTags do Tags.AddElement(TJSONObject.Create.AddPair('key',Tag.NormalizedName).AddPair('label',Tag.Name));
    finally NoteTags.Free;end;
    var NotePersons:=FDatabase.GetNotePersons(Source);
    try
      for var Person in NotePersons do Persons.AddElement(TJSONObject.Create.AddPair('key',Person.NormalizedName).AddPair('label',Person.Name));
    finally NotePersons.Free;end;
  end;
begin
  TMonitor.Enter(FDatabaseLock);
  try
  Origin:=ARequestInfo.RawHeaders.Values['Origin'];if TRuntimeConfig.UseHttps then Scheme:='https://' else Scheme:='http://';
  if ((Origin<>'') and not TRuntimeConfig.IsAllowedCorsOrigin(Origin) and not SameText(Origin,Scheme+'localhost:'+TRuntimeConfig.HttpPort.ToString) and not SameText(Origin,Scheme+'127.0.0.1:'+TRuntimeConfig.HttpPort.ToString)) or
     ((ARequestInfo.RawHeaders.Values['X-MailNotes-Sticky']<>'1') and not (SameText(ARequestInfo.Document,'/sticky/image') and SameText(ARequestInfo.Command,'GET') and (ARequestInfo.Params.Values['token']<>''))) then begin SendJson(AResponseInfo,'{"error":"sticky_request_not_allowed"}',403);Exit;end;
  Doc:=nil;Payload:=nil;Response:=nil;
  try
    try
      ID:=P('id');Token:=P('token');Path:=ARequestInfo.Document;
      if Token='' then Token:=ARequestInfo.RawHeaders.Values['X-MailNotes-Editor-Session'];
      if (SameText(Path,'/sticky/create') or SameText(Path,'/sticky/create-direct')) and SameText(ARequestInfo.Command,'POST') then begin
        TMonitor.Enter(FDatabaseLock);
        try
          if SameText(Path,'/sticky/create-direct') then RequireEditorWrite(ARequestInfo,P('mailNotesId'),'')
          else RequireEditorSession(P('editorSession'),P('mailNotesId'));
          N:=FDatabase.FindByMailNotesID(P('mailNotesId'));
          if (N=nil) or (N.ID=0) or N.IsDeleted then begin N.Free;raise Exception.Create(RSHttpServerDieUrspruenglicheNotizFehlt);end;
          try
            Images:=FDatabase.GetNoteImages(N.ID);FileLinks:=FDatabase.FileLinks(N.MailNotesID);
            for var I:=0 to High(Images) do begin var ImageID:=Images[I].ImageID;if not FDatabase.GetNoteImage(N.MailNotesID,ImageID,Images[I]) then raise Exception.Create(RSHttpServerEinBildFehlt);end;
          except N.Free;raise;end;
        finally TMonitor.Exit(FDatabaseLock);end;
        try ID:=FStickyWindows.Store.CopyNote(N,Images,P('color'),FileLinks);finally N.Free;end;
        FStickyWindows.Open(ID);SendJson(AResponseInfo,'{"ok":true,"id":"'+JsonEscape(ID)+'"}');Exit;
      end;
      if SameText(Path,'/sticky/access-state') and SameText(ARequestInfo.Command,'GET') then begin
        var Env:=FStickyWindows.ContextInfo(True);
        try
          Response:=TJSONObject.Create.AddPair('trusted',TJSONBool.Create(Env.GetValue<Boolean>('titleAccess',False)))
            .AddPair('ready',TJSONBool.Create(Env.GetValue<Boolean>('windowsReady',False))).AddPair('sampledAt',Env.GetValue<string>('sampledAt',''))
            .AddPair('windowCount',TJSONNumber.Create(Env.GetValue<TJSONArray>('windows').Count));
          SendJson(AResponseInfo,Response.ToJSON);
        finally Env.Free;end;Exit;
      end;
      if SameText(Path,'/sticky/list') and SameText(ARequestInfo.Command,'GET') then begin
        var IncludeMetadata:=(ID='manager') and (P('metadata')='1');
        if IncludeMetadata then NeedSession;
        var Notes:=FStickyWindows.List(IncludeMetadata);
        try
          if IncludeMetadata then for var Note in Notes do AppendMetadata(Note as TJSONObject);
          SendJson(AResponseInfo,'{"notes":'+Notes.ToJSON+'}');
        finally Notes.Free;end;
        Exit;
      end;
      if SameText(Path,'/sticky/manage') and SameText(ARequestInfo.Command,'POST') then begin OpenStickyManager;SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      if SameText(Path,'/sticky/open') and SameText(ARequestInfo.Command,'POST') then begin FStickyWindows.Open(ID);SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      if SameText(Path,'/sticky/mail/take') and SameText(ARequestInfo.Command,'POST') then begin SendJson(AResponseInfo,'{"url":"'+JsonEscape(FStickyWindows.TakeMail(P('mailboxAddress')))+'"}');Exit;end;
      if ID='' then raise Exception.Create(RSHttpServerHaftnotizFehlt);
      if SameText(Path,'/sticky/close') and SameText(ARequestInfo.Command,'POST') then begin FStickyWindows.Hide(ID,Token);SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      NeedSession;
      if (Path='/sticky/stack/reset-confirmations') and (ARequestInfo.Command='POST') then begin
        if ID<>'manager' then raise EStickyConflict.Create('sticky_stack_invalid');
        TAppPaths.SetSkipStackConfirmation(False,False);
        TAppPaths.SetSkipStackConfirmation(True,False);
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/membership') and (ARequestInfo.Command='POST') then begin
        if (ID<>'manager') or ((P('join')<>'0') and (P('join')<>'1')) then
          raise EStickyConflict.Create('sticky_stack_invalid');
        var IDs:=P('noteIds').Split([',']);
        FStickyWindows.StackMembership(IDs,P('join')='1');
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/select') and (ARequestInfo.Command='POST') then begin
        FStickyWindows.StackSelect(ID,P('noteId'));
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/drop') and (ARequestInfo.Command='POST') then begin
        if (ID='manager') or ((P('accept')<>'0') and (P('accept')<>'1')) then raise EStickyConflict.Create('sticky_stack_invalid');
        FStickyWindows.ResolveStackDrop(ID,StrToInt(P('revision')),P('accept')='1',P('skipConfirmation')='1');
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/drop-saved') and (ARequestInfo.Command='POST') then begin
        if (ID='manager') or ((P('saved')<>'0') and (P('saved')<>'1')) then raise EStickyConflict.Create('sticky_stack_invalid');
        FStickyWindows.CompleteStackDrop(ID,StrToInt(P('revision')),P('saved')='1');
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/detach-offer') and (ARequestInfo.Command='POST') then begin
        FStickyWindows.RequestTabDetach(ID,P('noteId'));
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/detach') and (ARequestInfo.Command='POST') then begin
        if ID='manager' then raise EStickyConflict.Create('sticky_stack_invalid');
        FStickyWindows.DetachStackTab(ID,P('noteId'));
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/reorder') and (ARequestInfo.Command='POST') then begin
        if ID='manager' then raise EStickyConflict.Create('sticky_stack_invalid');
        FStickyWindows.Store.ReorderStackMember(ID,P('noteId'),P('beforeId'));
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if (Path='/sticky/stack/fan') and (ARequestInfo.Command='POST') then begin
        if (ID='manager') or ((P('fanned')<>'0') and (P('fanned')<>'1')) then
          raise EStickyConflict.Create('sticky_stack_invalid');
        FStickyWindows.Store.SetStackFan(ID,P('fanned')='1');
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if SameText(Path,'/sticky/reset-placement') and SameText(ARequestInfo.Command,'POST') then begin
        if ID<>'manager' then raise EStickyConflict.Create(RSHttpServerUngultigeHaftnotiz);
        FStickyWindows.ResetPlacement(P('noteId'));
        SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if SameText(Path,'/sticky/delete-effect') and SameText(ARequestInfo.Command,'POST') then begin
        if (ID='manager') or ((P('enabled')<>'0') and (P('enabled')<>'1')) then raise Exception.Create('invalid_effect_request');
        FStickyWindows.PrepareDeleteEffect(ID,P('enabled')='1');SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if SameText(Path,'/sticky/lock') and SameText(ARequestInfo.Command,'POST') then begin
        if (P('locked')<>'true') and (P('locked')<>'false') then raise Exception.Create('invalid_lock_request');
        var Revision:=FStickyWindows.Store.SetLocked(ID,P('locked')='true',StrToInt64(P('expectedRevision')));
        SendJson(AResponseInfo,'{"locked":'+P('locked')+',"revision":'+Revision.ToString+'}');Exit;
      end;
      if Path.StartsWith('/sticky/note-link/') then begin
        if ID='manager' then raise EStickyConflict.Create(AgentText('Notizlinks stehen nur in Desktopnotizen zur Verfügung.'));
        if SameText(Path,'/sticky/note-link/backlinks') and SameText(ARequestInfo.Command,'GET') then begin
          var Revision:Int64;var Items:=TStickyLinks.Backlinks(FStickyWindows.Store,TStickyLinks.URL(ID),Revision);
          Response:=TJSONObject.Create.AddPair('revision',TJSONNumber.Create(Revision)).AddPair('items',Items);
          SendJson(AResponseInfo,Response.ToJSON);Exit;
        end;
        if SameText(Path,'/sticky/note-link/remember') and SameText(ARequestInfo.Command,'POST') then begin
          Doc:=FStickyWindows.Store.Get(ID);FDatabase.SaveDesktopLinkBuffer(ID);
          Response:=TJSONObject.Create.AddPair('ok',TJSONBool.Create(True)).AddPair('url',TStickyLinks.URL(ID)).AddPair('title',Doc.GetValue<string>('title'));
          SendJson(AResponseInfo,Response.ToJSON);Exit;
        end;
        if SameText(Path,'/sticky/note-link/buffer') and SameText(ARequestInfo.Command,'GET') then begin
          var Target:=FDatabase.LoadDesktopLinkBuffer;
          if Target<>'' then begin
            Response:=TStickyLinks.Resolve(FStickyWindows.Store,TStickyLinks.URL(Target));
            if not Response.GetValue<Boolean>('found') then raise EStickyConflict.Create(AgentText('Die verknüpfte Desktopnotiz existiert nicht mehr.'));
          end else begin
            var Buffer:=FDatabase.LoadLinkBuffer;
            try
              Response:=TJSONObject.Create.AddPair('found',TJSONBool.Create(Buffer<>nil));
              if Buffer<>nil then Response.AddPair('type','mail').AddPair('url','mailnotes:'+TNetEncoding.URL.Encode(Buffer.MailNotesID)).AddPair('title',Buffer.Subject);
            finally Buffer.Free;end;
          end;
          SendJson(AResponseInfo,Response.ToJSON);Exit;
        end;
        if (SameText(Path,'/sticky/note-link/resolve') or SameText(Path,'/sticky/note-link/open')) and SameText(ARequestInfo.Command,'POST') then begin
          Response:=TStickyLinks.Resolve(FStickyWindows.Store,P('url'));
          if SameText(Path,'/sticky/note-link/open') then begin
            if not Response.GetValue<Boolean>('found') then raise EStickyConflict.Create(AgentText('Die verknüpfte Desktopnotiz existiert nicht mehr.'));
            FStickyWindows.Open(Response.GetValue<string>('id'));
          end;
          SendJson(AResponseInfo,Response.ToJSON);Exit;
        end;
        SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;
      end;
      if SameText(Path, '/sticky/title') and SameText(ARequestInfo.Command, 'POST') then begin
        if ID = 'manager' then raise EStickyConflict.Create(RSHttpServerUngultigeHaftnotiz);
        var Markup := P('titleMarkup');
        var Title := FStickyWindows.Store.Rename(ID, P('title'), Markup);
        Response := TJSONObject.Create.AddPair('title', Title).AddPair('titleMarkup', Markup);
        SendJson(AResponseInfo, Response.ToJSON);
        Exit;
      end;
      if SameText(Path,'/sticky/popup') and SameText(ARequestInfo.Command,'POST') then begin
        if (P('expanded')<>'0') and (P('expanded')<>'1') then raise Exception.Create(RSHttpServerUngueltigeFensteroption);
        FStickyWindows.Popup(ID,Token,P('expanded')='1',P('toolbar')='1');SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if SameText(Path,'/sticky/context/windows') then begin
        if not SameText(ARequestInfo.Command,'GET') then begin SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;end;
        Response:=FStickyWindows.ContextInfo(True);SendJson(AResponseInfo,Response.ToJSON);Exit;
      end;
      if SameText(Path,'/sticky/context/apps') or SameText(Path,'/sticky/context/access') then begin
        if SameText(Path,'/sticky/context/access') then begin
          if not SameText(ARequestInfo.Command,'POST') then begin SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;end;
          FStickyWindows.RequestContextAccess;
        end;
        Response:=FStickyWindows.ContextInfo;Response.RemovePair('windows').Free;Response.RemovePair('activeTitle').Free;SendJson(AResponseInfo,Response.ToJSON);Exit;
      end;
      if SameText(Path,'/sticky/policy') or SameText(Path,'/sticky/context') or SameText(Path,'/sticky/reminder') then begin
        var Target:=ID;if ID='manager' then Target:=P('noteId');
        if SameText(Path,'/sticky/context') and SameText(ARequestInfo.Command,'POST') then begin
          Payload:=TJSONObject.ParseJSONValue(P('context')) as TJSONObject;
          if Payload=nil then raise Exception.Create(RSHttpServerUngueltigeKontextbedingung);
          var Env:=FStickyWindows.ContextInfo;
          try if Payload.GetValue<Boolean>('enabled',False) and ((Payload.GetValue<string>('titleContains','')<>'') or (Payload.GetValue<TJSONArray>('targets',nil)<>nil)) and not Env.GetValue<Boolean>('titleAccess',False) then
            raise Exception.Create(RSHttpServerFenstertitelBenoetigenDieFreigabeFuerBedienungshilfen);finally Env.Free;end;
          FStickyWindows.Store.SetContext(Target,Payload);FStickyWindows.Apply(Target);
        end else if SameText(Path,'/sticky/reminder') and SameText(ARequestInfo.Command,'POST') then begin
          var UTC:=P('reminderUtc');
          if P('minutes')<>'' then begin
            var Minutes:=StrToInt(P('minutes'));var Valid:=False;for var PresetMinute in TStickyPolicy.SnoozeMinutes do if PresetMinute=Minutes then Valid:=True;
            if not Valid then raise Exception.Create(RSHttpServerDieSchlummerdauerIstNichtMehrAls);
            UTC:=DateToISO8601(IncMinute(TTimeZone.Local.ToUniversalTime(Now),Minutes),True);
          end;
          FStickyWindows.Store.SetReminder(Target,UTC,P('expected'),True);
          var ReminderDate:TDateTime;
          if (UTC<>'') and TryISO8601ToDate(UTC,ReminderDate,True) and
             (ReminderDate>TTimeZone.Local.ToUniversalTime(Now)) then FStickyWindows.RequestHide(Target);
        end else if not (SameText(Path,'/sticky/policy') and SameText(ARequestInfo.Command,'GET')) then begin SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;end;
        Response:=FStickyWindows.Store.Policy(Target);var Presets:=TJSONArray.Create;
        for var M in TStickyPolicy.SnoozeMinutes do Presets.Add(M);Response.AddPair('snoozeMinutes',Presets);
        SendJson(AResponseInfo,Response.ToJSON);Exit;
      end;
      if SameText(Path,'/sticky/collapse') and SameText(ARequestInfo.Command,'POST') then begin
        if (P('collapsed')<>'0') and (P('collapsed')<>'1') then raise Exception.Create(RSHttpServerUngueltigerFensterzustand);
        FStickyWindows.Collapse(ID,Token,P('collapsed')='1',StrToInt(P('height')),StrToIntDef(P('compactView'),0));SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if SameText(Path,'/sticky/drag') and SameText(ARequestInfo.Command,'POST') then begin FStickyWindows.Drag(ID);SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      if (Path='/sticky/session') and (ARequestInfo.Command='GET') and (ID<>'manager') then
        FStickyWindows.FlushLayout(ID);
      // Older prototype copies had no file-link field. Capture it once only.
      if (ID<>'manager') and (SameText(Path,'/sticky/session') or Path.StartsWith('/sticky/files')) then begin
        Doc:=FStickyWindows.Store.Get(ID);
        if Doc.GetValue('fileLinks')=nil then begin
          FileLinks:=FDatabase.FileLinks(Doc.GetValue<string>('sourceMailId'));
          FStickyWindows.Store.EnsureFileLinks(ID,FileLinks);
          FreeAndNil(Doc);
          Doc:=FStickyWindows.Store.Get(ID);
        end;
      end;
      if Path.StartsWith('/sticky/files') then begin
        var Files:=Doc.GetValue<TJSONArray>('fileLinks');
        if SameText(Path,'/sticky/files') and SameText(ARequestInfo.Command,'GET') then begin
          var A:=TJSONArray.Create;
          if Files<>nil then for var L in Files do A.AddElement(TJSONObject.Create.AddPair('id',L.GetValue<string>('id'))
            .AddPair('name',L.GetValue<string>('name',FileNameOnly(L.GetValue<string>('path'))))
            .AddPair('path',L.GetValue<string>('path')).AddPair('local',TJSONBool.Create(L.GetValue<string>('platform')=TAppInfo.PlatformName)));
          Response:=TJSONObject.Create.AddPair('ok',TJSONBool.Create(True)).AddPair('files',A);SendJson(AResponseInfo,Response.ToJSON);Exit;
        end;
        var Link:TJSONValue:=nil;if Files<>nil then for var L in Files do if L.GetValue<string>('id')=P('linkId') then begin Link:=L;Break;end;
        if Link=nil then raise Exception.Create(RSHttpServerDateiverknuepfungNichtGefunden);
        if SameText(Path,'/sticky/files') and SameText(ARequestInfo.Command,'DELETE') then begin FStickyWindows.Store.DeleteFileLink(ID,P('linkId'));SendJson(AResponseInfo,'{"ok":true}');Exit;end;
        var FilePath:=Link.GetValue<string>('path');var Available:=(Link.GetValue<string>('platform')=TAppInfo.PlatformName) and TFile.Exists(FilePath);
        if SameText(Path,'/sticky/files/check') and SameText(ARequestInfo.Command,'GET') then begin SendJson(AResponseInfo,'{"ok":true,"available":'+LowerCase(BoolToStr(Available,True))+'}');Exit;end;
        if SameText(Path,'/sticky/files/open') and SameText(ARequestInfo.Command,'POST') then begin
          if not Available then raise Exception.Create(RSHttpServerDateiIstAufDiesemGeraetNicht);
{$IFDEF MSWINDOWS}
          if ShellExecute(0,'open',PChar(FilePath),nil,nil,SW_SHOWNORMAL)<=32 then raise Exception.Create(RSHttpServerDateiKonnteNichtGeoeffnetWerden);
{$ELSEIF Defined(MACOS)}
          if not TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace).openURL(TNSURL.Wrap(TNSURL.OCClass.fileURLWithPath(StrToNSStr(FilePath)))) then raise Exception.Create(RSHttpServerDateiKonnteNichtGeoeffnetWerden);
{$ENDIF}
          SendJson(AResponseInfo,'{"ok":true}');Exit;
        end;
        SendJson(AResponseInfo,'{"error":"method_not_allowed"}',405);Exit;
      end;
      if SameText(Path,'/sticky/session') and SameText(ARequestInfo.Command,'GET') then begin
        if ID='manager' then begin
          Response:=TJSONObject.Create.AddPair('supportsStacks',TJSONBool.Create(True))
            .AddPair('closeRequested',TJSONBool.Create(S.CloseRequested))
            .AddPair('stackConfirmationsSkipped',TJSONBool.Create(TAppPaths.SkipStackConfirmation(False) or TAppPaths.SkipStackConfirmation(True)));
          SendJson(AResponseInfo,Response.ToJSON);Exit;
        end;
        var ToolbarWidth,ToolbarOffset:Integer;
        FStickyWindows.ToolbarPopupLayout(ID,ToolbarWidth,ToolbarOffset);
        Response:=TJSONObject.Create.AddPair('state',S.State).AddPair('ready',TJSONBool.Create(S.Ready)).AddPair('closeRequested',TJSONBool.Create(S.CloseRequested))
          .AddPair('closeRevision',TJSONNumber.Create(S.CloseRevision)).AddPair('filesRevision',TJSONNumber.Create(S.FilesRevision)).AddPair('feedback',S.Feedback).AddPair('color',Doc.GetValue<string>('color'))
          .AddPair('supportsAppearance',TJSONBool.Create(True)).AddPair('opacity',TJSONNumber.Create(Doc.GetValue<Integer>('opacity',100))).AddPair('ghost',TJSONBool.Create(Doc.GetValue<Boolean>('ghost',False))).AddPair('supportsNativeImages',TJSONBool.Create(True)).AddPair('supportsPolicies',TJSONBool.Create(True)).AddPair('supportsPopup',TJSONBool.Create(True)).AddPair('supportsToolbarPopup',TJSONBool.Create(True)).AddPair('toolbarNoteWidth',TJSONNumber.Create(ToolbarWidth)).AddPair('toolbarNoteOffset',TJSONNumber.Create(ToolbarOffset)).AddPair('popupExpanded',TJSONBool.Create(FStickyWindows.PopupExpanded(ID))).AddPair('windowWidth',TJSONNumber.Create(S.WindowWidth)).AddPair('windowHeight',TJSONNumber.Create(S.WindowHeight)).AddPair('policy',TStickyNotes.PolicyFromDocument(Doc)).AddPair('supportsCollapse',TJSONBool.Create(True)).AddPair('collapsed',TJSONBool.Create(Doc.GetValue<Boolean>('collapsed',False))).AddPair('borderless',TJSONBool.Create(True)).AddPair('topmost',TJSONBool.Create(Doc.GetValue<Boolean>('topmost'))).AddPair('sourceMailId',Doc.GetValue<string>('sourceMailId'))
          .AddPair('supportsToolbarPreference',TJSONBool.Create(True)).AddPair('toolsPinned',TJSONBool.Create(Doc.GetValue<Boolean>('toolsPinned',True))).AddPair('supportsDeleteEffect',TJSONBool.Create(True)).AddPair('deleteEffect',TJSONBool.Create(FStickyWindows.DeleteEffectActive(ID))).AddPair('attentionRevision',TJSONNumber.Create(S.AttentionRevision))
          .AddPair('isLocked',TJSONBool.Create(Doc.GetValue<Boolean>('isLocked',False))).AddPair('modifiedAt',Doc.GetValue<string>('modifiedUtc',''))
          .AddPair('identity',TJSONObject.Create.AddPair('mailNotesId',ID).AddPair('messageId','sticky:'+ID).AddPair('itemId','').AddPair('conversationId','')
            .AddPair('subject',Doc.GetValue<string>('title')).AddPair('senderName','').AddPair('senderAddress','').AddPair('mailDate',Doc.GetValue<string>('createdUtc')).AddPair('mailboxAddress',Doc.GetValue<string>('sourceMailbox')));
        Response.AddPair('supportsNoteBacklinks', TJSONBool.Create(True)).AddPair('backlinksRevision',TJSONNumber.Create(FStickyWindows.Store.BacklinksRevision));
        Response.AddPair('supportsNoteLinks', TJSONBool.Create(True));
        Response.AddPair('supportsExchange', TJSONBool.Create(FExchange<>nil));
        FStickyWindows.StackDropState(ID,Response);
        var Stack:=FStickyWindows.Store.StackView(ID);
        if Stack<>nil then Response.AddPair('stack',Stack);
        Response.AddPair('supportsTitleEditing', TJSONBool.Create(True));
        Response.AddPair('supportsTitleMarkup', TJSONBool.Create(True));
        Response.AddPair('compactView', TJSONNumber.Create(Doc.GetValue<Integer>('compactView',0)));
        Response.AddPair('doubleClickIntervalMs', TJSONNumber.Create(TNoteEditorWindow.DoubleClickIntervalMs));
        Response.AddPair('titleMarkup', Doc.GetValue<string>('titleMarkup',''));
        Response.AddPair('supportsFileLinkPicker', TJSONBool.Create(True));
        SendJson(AResponseInfo,Response.ToJSON);Exit;
      end;
      if SameText(Path, '/sticky/file-picker') and SameText(ARequestInfo.Command, 'POST') then begin
        FStickyWindows.PickFileLinks(ID, Token);
        SendJson(AResponseInfo, '{"ok":true}');
        Exit;
      end;
      if SameText(Path,'/sticky/image-picker') and SameText(ARequestInfo.Command,'POST') then begin FStickyWindows.PickImage(ID);SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      if SameText(Path,'/sticky/ready') and SameText(ARequestInfo.Command,'POST') then begin FStickyWindows.Ready(ID,Token);SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      if (SameText(Path,'/sticky/mail') or SameText(Path,'/sticky/mail-link')) and SameText(ARequestInfo.Command,'POST') then begin FStickyWindows.QueueMail(ID,P('url'));SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      if SameText(Path,'/sticky/options') and SameText(ARequestInfo.Command,'POST') then begin
        Color:=P('color');var Top:=-1;if P('topmost')<>'' then begin if (P('topmost')<>'0') and (P('topmost')<>'1') then raise Exception.Create(RSHttpServerUngueltigeFensteroption);Top:=StrToInt(P('topmost'));end;
        var Opacity:=-1;var Ghost:=-1;
        if P('opacity')<>'' then begin if not TryStrToInt(P('opacity'),Opacity) or (Opacity<10) or (Opacity>100) or (Opacity mod 10<>0) then raise Exception.Create(RSHttpServerUngueltigeDeckkraft);end;
        if P('ghost')<>'' then begin if (P('ghost')<>'0') and (P('ghost')<>'1') then raise Exception.Create(RSHttpServerUngueltigerGhostmode);Ghost:=StrToInt(P('ghost'));end;
        var Tools:=-1;if P('toolsPinned')<>'' then begin if (P('toolsPinned')<>'0') and (P('toolsPinned')<>'1') then raise Exception.Create(RSHttpServerUngueltigeFensteroption);Tools:=StrToInt(P('toolsPinned'));end;
        FStickyWindows.Store.Options(ID,Color,Top,-1,Opacity,Ghost,Tools);FStickyWindows.Apply(ID);SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if SameText(Path,'/sticky/delete') and SameText(ARequestInfo.Command,'POST') then begin
        if ID='manager' then DeleteStickyNote(P('noteId')) else DeleteStickyNote(ID);SendJson(AResponseInfo,'{"ok":true}');Exit;
      end;
      if SameText(Path,'/sticky/image') and SameText(ARequestInfo.Command,'GET') then begin
        Image:=FStickyWindows.Store.Image(ID,P('imageId'));AResponseInfo.ContentType:=Image.MediaType;AResponseInfo.ContentStream:=TBytesStream.Create(Image.Data);AResponseInfo.FreeContentStream:=True;AResponseInfo.ResponseNo:=200;Exit;
      end;
      if SameText(Path,'/sticky/note') and SameText(ARequestInfo.Command,'GET') then begin
        Doc:=FStickyWindows.Store.Get(ID);var A:=TJSONArray.Create;
        for var I in Doc.GetValue<TJSONArray>('images') do A.AddElement(TJSONObject.Create.AddPair('imageId',I.GetValue<string>('imageId')).AddPair('mediaType',I.GetValue<string>('mediaType')));
        Response:=TJSONObject.Create.AddPair('found',TJSONBool.Create(True)).AddPair('mailNotesId',ID).AddPair('revision',TJSONNumber.Create(Doc.GetValue<Int64>('revision')))
          .AddPair('content',Doc.GetValue<string>('content')).AddPair('links',Doc.GetValue<string>('links')).AddPair('isLocked',TJSONBool.Create(Doc.GetValue<Boolean>('isLocked',False))).AddPair('isFavorite',TJSONBool.Create(False))
          .AddPair('reminderUtc','').AddPair('completedUtc','').AddPair('createdAt',Doc.GetValue<string>('createdUtc')).AddPair('modifiedAt',Doc.GetValue<string>('modifiedUtc')).AddPair('images',A);
        SendJson(AResponseInfo,Response.ToJSON);Exit;
      end;
      if SameText(Path,'/sticky/note') and SameText(ARequestInfo.Command,'POST') then begin
        if (ARequestInfo.PostStream=nil) or (ARequestInfo.PostStream.Size>24*1024*1024) then raise Exception.Create(RSHttpServerUngueltigeOderZuGrosseHaftnotiz);
        ARequestInfo.PostStream.Position:=0;var Bytes:TBytes;SetLength(Bytes,ARequestInfo.PostStream.Size);if Length(Bytes)>0 then ARequestInfo.PostStream.ReadBuffer(Bytes,Length(Bytes));
        Value:=TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Bytes));if not (Value is TJSONObject) then begin Value.Free;raise Exception.Create(RSHttpServerUngueltigeHaftnotizDaten);end;Payload:=TJSONObject(Value);
        Response:=FStickyWindows.Store.Save(ID,Payload);SendJson(AResponseInfo,Response.ToJSON);Exit;
      end;
      if SameText(Path,'/sticky/external-open') and SameText(ARequestInfo.Command,'POST') then begin FEditorWindow.OpenExternal(P('url'));SendJson(AResponseInfo,'{"ok":true}');Exit;end;
      SendJson(AResponseInfo,'{"error":"sticky_not_found"}',404);
    except
      on E:ENoteLocked do SendJson(AResponseInfo,'{"error":"note_locked","message":"'+JsonEscape(AgentText('Die Notiz ist gesperrt. Bitte zuerst entsperren.'))+'"}',423);
      on E:EStickyConflict do SendJson(AResponseInfo,'{"error":"sticky_conflict","message":"'+JsonEscape(E.Message)+'"}',409);
      on E:Exception do SendJson(AResponseInfo,'{"error":"sticky_error","message":"'+JsonEscape(E.Message)+'"}',400);
    end;
  finally Doc.Free;Payload.Free;Response.Free;end;
  finally TMonitor.Exit(FDatabaseLock);end;
end;

procedure THttpServer.HandleNoteLock(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var MailID, Value, Origin, Scheme: string; Revision, NewRevision: Int64;
begin
  if not SameText(ARequestInfo.Command, 'POST') then
  begin SendJson(AResponseInfo, '{"error":"method_not_allowed"}', 405);Exit;end;
  Origin := ARequestInfo.RawHeaders.Values['Origin'];
  if TRuntimeConfig.UseHttps then Scheme := 'https://' else Scheme := 'http://';
  if (Origin <> '') and not TRuntimeConfig.IsAllowedCorsOrigin(Origin) and
     not SameText(Origin, Scheme + 'localhost:' + TRuntimeConfig.HttpPort.ToString) and
     not SameText(Origin, Scheme + '127.0.0.1:' + TRuntimeConfig.HttpPort.ToString) then
  begin SendJson(AResponseInfo, '{"error":"origin_not_allowed"}', 403);Exit;end;
  if ARequestInfo.RawHeaders.Values['X-MailNotes-Lock'] <> '1' then
  begin SendJson(AResponseInfo, '{"error":"missing_lock_header"}', 403);Exit;end;
  MailID := ARequestInfo.Params.Values['mailNotesId'];
  Value := ARequestInfo.Params.Values['locked'];
  if (MailID = '') or ((Value <> 'true') and (Value <> 'false')) or
     not TryStrToInt64(ARequestInfo.Params.Values['expectedRevision'], Revision) or (Revision < 1) then
  begin SendJson(AResponseInfo, '{"error":"invalid_lock_request"}', 400);Exit;end;
  try
    RequireEditorWrite(ARequestInfo,MailID,'');
    NewRevision := FDatabase.SetNoteLocked(MailID, Value = 'true', Revision);
    SendJson(AResponseInfo, '{"locked":' + Value + ',"revision":' + NewRevision.ToString + '}');
  except on E: ENoteImageConflict do SendJson(AResponseInfo, '{"error":"revision_conflict"}', 409);end;
end;

procedure THttpServer.HandleNote(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  MailNotesID: string;
  MessageID: string;
  Note: TNote;
  GraphAccounts: TGraphAccounts;
  GraphAccount: TGraphAccount;
  GMLActive: Boolean;
  GMLError: string;
begin
  MailNotesID := ARequestInfo.Params.Values['mailNotesId'];
  MessageID := ARequestInfo.Params.Values['messageId'];

  if (MailNotesID = '') and (MessageID = '') then
  begin
    SendJson(AResponseInfo, '{"error":"missing_mail_identity"}', 400);
    Exit;
  end;

  if MailNotesID <> '' then
    Note := FDatabase.FindByMailNotesID(MailNotesID)
  else
    Note := FDatabase.FindByMessageID(MessageID);

  try
    if not Assigned(Note) then
    begin
      if (MailNotesID='') and (MessageID<>'') then MailNotesID:=FDatabase.History.MailIDForMessage(MessageID);
      SendJson(AResponseInfo, '{"found":false,"revision":0,"mailNotesId":"'+JsonEscape(MailNotesID)+'"}');
      Exit;
    end;

    // Bekannte SRL-Mails koennen nach einer spaeteren Graph-Anmeldung noch
    // ohne ImmutableID vorliegen. Beim Laden einmalig anreichern und sichern.
    // Ein Fehlschlag laesst SRL unveraendert nutzbar.
    if (Note.ImmutableID = '') and (Note.ItemID <> '') and
       (Note.MailboxAddress <> '') and
       FDatabase.IsGraphAvailable(Note.MailboxAddress) then
    begin
      if TGML.TryEnrichMailIdentity(FDatabase, Note, GMLError) then
      begin
        FDatabase.RefreshMailIdentity(Note);
        LogToFile('Agent', 'GML enriched on note load',
          'mailNotesId=' + Note.MailNotesID + ' mailbox=' + Note.MailboxAddress);
      end
      else
        LogToFile('Agent', 'GML enrichment on note load skipped',
          'mailNotesId=' + Note.MailNotesID + ' reason=' + GMLError);
    end;

    // GML ist fuer die Anzeige nur dann aktiv, wenn diese konkrete Mail eine
    // ImmutableID besitzt UND Graph fuer ihr Konto aktuell verfuegbar ist.
    // Die parallel gespeicherte SRL/ItemID bleibt davon unberuehrt.
    GMLActive := False;
    if (Note.ImmutableID <> '') and (Note.MailboxAddress <> '') then
    begin
      GraphAccounts := TGraphAccounts.Create(FDatabase);
      try
        GMLActive := GraphAccounts.TryGet(Note.MailboxAddress, GraphAccount) and
          (GraphAccount.State = gsAvailable);
      finally
        GraphAccounts.Free;
      end;
    end;

    // Eine Mail kann bereits durch einen MailLink bekannt sein, ohne selbst
    // eine Notiz zu besitzen. Die MailNotesID muss trotzdem an das Taskpane
    // zurueckgegeben werden, damit SRL ihre technische Outlook-ID aktualisiert.
    if Note.ID = 0 then
    begin
      SendJson(
        AResponseInfo,
        '{' +
        '"found":false,"revision":0,' +
        '"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",' +
        '"gmlActive":' + LowerCase(BoolToStr(GMLActive, True)) +
        '}'
      );
      Exit;
    end;

    SendJson(
      AResponseInfo,
      '{' +
      '"found":true,' +
      '"isLocked":' + LowerCase(BoolToStr(Note.IsLocked, True)) + ',' +
      '"isExternallyEdited":' + LowerCase(BoolToStr(ExternallyEdited(Note.MailNotesID,ARequestInfo.RawHeaders.Values['X-MailNotes-Editor-Session']),True)) + ',' +
      '"revision":' + Note.Revision.ToString + ',' +
      '"reminderUtc":"' + JsonEscape(Note.ReminderUTC) + '",' +
      '"completedUtc":"' + JsonEscape(Note.CompletedUTC) + '",' +
      '"images":' + NoteImagesJson(Note.ID) + ',' +
      '"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",' +
      '"gmlActive":' + LowerCase(BoolToStr(GMLActive, True)) + ',' +
      '"content":"' + JsonEscape(Note.Content) + '",' +
      '"links":"' + JsonEscape(Note.Links) + '",' +
      '"createdAt":"' + JsonEscape(Note.CreatedAt) + '",' +
      '"modifiedAt":"' + JsonEscape(Note.ModifiedAt) + '",' +
      '"isFavorite":' + LowerCase(BoolToStr(Note.IsFavorite, True)) +
      '}'
    );
  finally
    Note.Free;
  end;
end;

procedure THttpServer.HandleNoteDelete(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  MailNotesID: string;
  MessageID: string;
  Deleted: Boolean;
begin
  MailNotesID := ARequestInfo.Params.Values['mailNotesId'];
  MessageID := ARequestInfo.Params.Values['messageId'];

  if (MailNotesID = '') and (MessageID = '') then
  begin
    SendJson(AResponseInfo, '{"error":"missing_mail_identity"}', 400);
    Exit;
  end;

  RequireEditorWrite(ARequestInfo,MailNotesID,MessageID);
  Deleted := FDatabase.DeleteNote(MailNotesID, MessageID);
  if Deleted then Inc(FFileLinkGeneration);
  if not Deleted then
  begin
    SendJson(AResponseInfo, '{"error":"note_not_found"}', 404);
    Exit;
  end;

  SendJson(AResponseInfo, '{"deleted":true}');
end;

procedure THttpServer.HandleSave(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
const
  MaxJsonBytes = 24 * 1024 * 1024;
var
  MailNotesID: string;
  MessageID: string;
  Note: TNote;
  EncodedContent: string;
  ParsedContent, RequestJson, Value: TJSONValue;
  RequestObject, Upload: TJSONObject;
  Body: TBytes;
  Uploads: TArray<TNoteImage>;
  ExpectedRevision: Int64;
  Index: Integer;

  function ReadString(const Name: string): string;
  var
    Field: TJSONValue;
  begin
    if RequestObject = nil then
      Exit(ARequestInfo.Params.Values[Name]);
    Field := RequestObject.GetValue(Name);
    if Field = nil then
      Exit('');
    if not (Field is TJSONString) then
      raise EInvalidNoteImage.Create('invalid_' + Name);
    Result := Field.Value;
  end;

begin
  RequestJson := nil;
  RequestObject := nil;
  ExpectedRevision := -1;
  try
    try
      if SameText(Trim(ARequestInfo.ContentType.Split([';'])[0]), 'application/json') then
      begin
        if ARequestInfo.PostStream = nil then
          raise EInvalidNoteImage.Create('missing_json_body');
        if ARequestInfo.PostStream.Size > MaxJsonBytes then
          raise ENoteImageTooLarge.Create('request_too_large');
        ARequestInfo.PostStream.Position := 0;
        SetLength(Body, ARequestInfo.PostStream.Size);
        ARequestInfo.PostStream.ReadBuffer(Body, Length(Body));
        RequestJson := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Body));
        if not (RequestJson is TJSONObject) then
          raise EInvalidNoteImage.Create('invalid_json_body');
        RequestObject := TJSONObject(RequestJson);
        Value := RequestObject.GetValue('expectedRevision');
        if not (Value is TJSONNumber) or
           not TryStrToInt64(Value.Value, ExpectedRevision) or (ExpectedRevision < 0) then
          raise EInvalidNoteImage.Create('invalid_expected_revision');
        if not (RequestObject.GetValue('content') is TJSONString) then
          raise EInvalidNoteImage.Create('invalid_content');
        Value := RequestObject.GetValue('imageUploads');
        if Assigned(Value) then
        begin
          if not (Value is TJSONArray) then
            raise EInvalidNoteImage.Create('invalid_image_uploads');
          SetLength(Uploads, TJSONArray(Value).Count);
          for Index := 0 to High(Uploads) do
          begin
            if not (TJSONArray(Value).Items[Index] is TJSONObject) then
              raise EInvalidNoteImage.Create('invalid_image_upload');
            Upload := TJSONObject(TJSONArray(Value).Items[Index]);
            if not (Upload.GetValue('imageId') is TJSONString) or
               not (Upload.GetValue('mediaType') is TJSONString) or
               not (Upload.GetValue('dataBase64') is TJSONString) then
              raise EInvalidNoteImage.Create('invalid_image_upload');
            Uploads[Index].ImageID := Upload.GetValue('imageId').Value;
            Uploads[Index].MediaType := Upload.GetValue('mediaType').Value;
            var Base64 := Upload.GetValue('dataBase64').Value;
            if (Length(Base64) mod 4 <> 0) or not TRegEx.IsMatch(Base64, '\A[A-Za-z0-9+/]*={0,2}\z') then
              raise EInvalidNoteImage.Create('invalid_image_base64');
            Uploads[Index].Data := TNetEncoding.Base64.DecodeStringToBytes(Base64);
          end;
        end;
      end;

      MailNotesID := ReadString('mailNotesId');
      MessageID := ReadString('messageId');

      if (MailNotesID = '') and (MessageID = '') then
      begin
        SendJson(AResponseInfo, '{"error":"missing_mail_identity"}', 400);
        Exit;
      end;

      if MailNotesID <> '' then
        Note := FDatabase.FindByMailNotesID(MailNotesID)
      else
        Note := FDatabase.FindByMessageID(MessageID);

      if not Assigned(Note) then
      begin
        Note := TNote.Create(MessageID);
        Note.MailNotesID := MailNotesID;
      end;

      try
        if MailNotesID <> '' then
          Note.MailNotesID := MailNotesID;
        if MessageID <> '' then
          Note.MessageID := MessageID;

        Note.ConversationID := ReadString('conversationId');
        Note.ItemID := ReadString('itemId');
        Note.ImmutableID := ReadString('immutableId');
        Note.MailboxAddress := ReadString('mailboxAddress');
        Note.Subject := ReadString('subject');
        Note.SenderName := ReadString('senderName');
        Note.SenderAddress := ReadString('senderAddress');
        Note.MailDate := ReadString('mailDate');
        // ASCII-only JSON transport prevents a lossy Indy form-parameter decode.
        // Old Add-ins continue to use the original content parameter.
        EncodedContent := '';
        if RequestObject = nil then
          EncodedContent := ReadString('contentJsonAscii');
        if EncodedContent <> '' then
        begin
          ParsedContent := TJSONObject.ParseJSONValue(EncodedContent);
          try
            if not (ParsedContent is TJSONString) then
              raise EConvertError.Create('Invalid contentJsonAscii');
            Note.Content := TJSONString(ParsedContent).Value;
          finally
            ParsedContent.Free;
          end;
        end
        else
          Note.Content := ReadString('content');
        if (RequestObject = nil) or (RequestObject.GetValue('links') <> nil) then
          Note.Links := ReadString('links');

        if RequestObject <> nil then
          for var FieldName in TArray<string>.Create('reminderUtc', 'completedUtc') do
            if RequestObject.GetValue(FieldName) <> nil then
            begin
              var Stamp := ReadString(FieldName);
              var ParsedDate: TDateTime;
              if (Stamp <> '') and not TryISO8601ToDate(Stamp, ParsedDate, True) then
                raise EInvalidNoteImage.Create('invalid_' + FieldName);
              if Stamp <> '' then
                Stamp := DateToISO8601(ParsedDate, True);
              if FieldName = 'reminderUtc' then Note.ReminderUTC := Stamp
              else Note.CompletedUTC := Stamp;
            end;

        // GML ist optional und kontoabhaengig. Ein Fehlschlag darf das Speichern
        // und den vorhandenen SRL-Weg niemals blockieren.
        var GMLError: string;
        if (Note.ImmutableID = '') and (Note.ItemID <> '') and
           (Note.MailboxAddress <> '') then
        begin
          if TGML.TryEnrichMailIdentity(FDatabase, Note, GMLError) then
            LogToFile(
              'Agent',
              'GML enriched',
              'mailNotesId=' + Note.MailNotesID +
              ' mailbox=' + Note.MailboxAddress
            )
          else
            LogToFile(
              'Agent',
              'GML enrichment skipped',
              'mailNotesId=' + Note.MailNotesID +
              ' mailbox=' + Note.MailboxAddress +
              ' reason=' + GMLError
            );
        end;

        if (RequestObject <> nil) and (RequestObject.GetValue('lockAfterSave') <> nil) then
        begin
          if not (RequestObject.GetValue('lockAfterSave') is TJSONBool) then
            raise EInvalidNoteImage.Create('invalid_lock_after_save');
          Note.LockAfterSave := TJSONBool(RequestObject.GetValue('lockAfterSave')).AsBoolean;
        end;
        if ReadString('editorSession') <> '' then begin
          RequireEditorSession(ReadString('editorSession'), Note.MailNotesID);
        end else RequireEditorWrite(ARequestInfo,Note.MailNotesID,Note.MessageID);
        Note.HistorySessionID:=ReadString('historySessionId');
        FDatabase.Save(Note, ExpectedRevision, Uploads);

        SendJson(
          AResponseInfo,
          '{' +
          '"saved":true,' +
          '"isLocked":' + LowerCase(BoolToStr(Note.IsLocked, True)) + ',' +
          '"revision":' + Note.Revision.ToString + ',' +
          '"id":' + Note.ID.ToString + ',' +
          '"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",' +
          '"gmlActive":' + LowerCase(BoolToStr(
            (Note.ImmutableID <> '') and
            FDatabase.IsGraphAvailable(Note.MailboxAddress), True)) +
          '}'
        );
      finally
        Note.Free;
      end;
    except
      on E: ENoteLocked do SendJson(AResponseInfo, '{"error":"note_locked"}', 423);
      on E: ENoteImageConflict do
        SendJson(AResponseInfo, '{"error":"' + JsonEscape(E.Message) + '"}', 409);
      on E: ENoteImageTooLarge do
        SendJson(AResponseInfo, '{"error":"' + JsonEscape(E.Message) + '"}', 413);
      on E: EUnsupportedNoteImage do
        SendJson(AResponseInfo, '{"error":"' + JsonEscape(E.Message) + '"}', 415);
      on E: EInvalidNoteImage do
        SendJson(AResponseInfo, '{"error":"' + JsonEscape(E.Message) + '"}', 400);
      on E: EConvertError do
        SendJson(AResponseInfo, '{"error":"invalid_note_payload"}', 400);
    end;
  finally
    RequestJson.Free;
  end;
end;

procedure THttpServer.LogToFile(const ASource, AEvent, AData: string);
var
  Line: string;
  LogFileName: string;
begin
  if not TRuntimeConfig.EnableLogging then
    Exit;

  TAppPaths.EnsureDataDirectory;
  LogFileName := TAppPaths.LogFile;
  Line :=
    FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) +
    ' [' + ASource + '] ' + AEvent;

  if AData <> '' then
    Line := Line + ' ' + AData;

  TMonitor.Enter(FLogLock);
  try
    TFile.AppendAllText(LogFileName, Line + sLineBreak, TEncoding.UTF8);
  finally
    TMonitor.Exit(FLogLock);
  end;
end;

procedure THttpServer.HandleLog(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  LogToFile(
    'Outlook Add-in',
    ARequestInfo.Params.Values['event'],
    ARequestInfo.Params.Values['data']
  );

  SendJson(AResponseInfo, '{"logged":true}');
end;

procedure THttpServer.HandleMailRefresh(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  MailNotesID: string;
  MessageID: string;
  OldItemID: string;
  Note: TNote;
  WasUpdated: Boolean;
  RepairCompleted: Boolean;
begin
  MailNotesID := ARequestInfo.Params.Values['mailNotesId'];
  MessageID := ARequestInfo.Params.Values['messageId'];

  if (MailNotesID = '') and (MessageID = '') then
  begin
    SendJson(AResponseInfo, '{"error":"missing_mail_identity"}', 400);
    Exit;
  end;

  if MailNotesID <> '' then
    Note := FDatabase.FindByMailNotesID(MailNotesID)
  else
    Note := FDatabase.FindByMessageID(MessageID);

  if not Assigned(Note) then
  begin
    // Eine bisher unbekannte Mail wird hier nur in der Mail-Tabelle
    // registriert. Es wird keine leere Notiz angelegt.
    Note := TNote.Create(MessageID);
    Note.MailNotesID := MailNotesID;
  end;

  try
    OldItemID := Note.ItemID;

    if MessageID <> '' then
      Note.MessageID := MessageID;

    Note.ItemID := ARequestInfo.Params.Values['itemId'];
    Note.ImmutableID := ARequestInfo.Params.Values['immutableId'];
    Note.ConversationID := ARequestInfo.Params.Values['conversationId'];
    Note.MailboxAddress := ARequestInfo.Params.Values['mailboxAddress'];
    Note.Subject := ARequestInfo.Params.Values['subject'];
    Note.SenderName := ARequestInfo.Params.Values['senderName'];
    Note.SenderAddress := ARequestInfo.Params.Values['senderAddress'];
    Note.MailDate := ARequestInfo.Params.Values['mailDate'];

    WasUpdated :=
      (Note.ItemID <> '') and
      (OldItemID <> '') and
      not SameText(Note.ItemID, OldItemID);

    FDatabase.RefreshMailIdentity(Note);
    RepairCompleted := FDatabase.CompleteRepairQueueByIdentity(
      Note.MailNotesID,
      Note.MessageID
    );

    if WasUpdated or RepairCompleted then
      LogToFile(
        'Agent',
        'SHL repaired',
        'oldItemId=' + OldItemID +
        ' itemId=' + Note.ItemID +
        ' mailNotesId=' + Note.MailNotesID
      );

    SendJson(
      AResponseInfo,
      '{' +
      '"found":true,' +
      '"updated":' + LowerCase(BoolToStr(WasUpdated, True)) + ',' +
      '"repairCompleted":' + LowerCase(BoolToStr(RepairCompleted, True)) + ',' +
      '"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",' +
      '"oldItemId":"' + JsonEscape(OldItemID) + '",' +
      '"itemId":"' + JsonEscape(Note.ItemID) + '"' +
      '}'
    );
  finally
    Note.Free;
  end;
end;

procedure THttpServer.HandleResolve(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Link: string;
  Token: string;
  Note: TNote;
  OldItemID: string;
  GMLError: string;
  GraphWebLink: string;
  ResolvePath: string;
begin
  Link := ARequestInfo.Params.Values['link'];
  if Link = '' then
  begin
    SendJson(AResponseInfo, '{"error":"missing_link"}', 400);
    Exit;
  end;

  if not Link.StartsWith('mailnotes:', True) then
  begin
    SendJson(AResponseInfo, '{"found":false,"type":"unknown"}');
    Exit;
  end;

  Token := Copy(Link, Length('mailnotes:') + 1, MaxInt);
  try
    Token := TNetEncoding.URL.Decode(Token);
  except
    { Token war bereits dekodiert. }
  end;

  Note := FDatabase.FindMailByLinkToken(Token);
  try
    if not Assigned(Note) then
    begin
      SendJson(AResponseInfo, '{"found":false,"type":"mail"}');
      Exit;
    end;

    ResolvePath := 'SRL';
    LogToFile('GML', 'RESOLVE_START',
      'mailNotesId=' + Note.MailNotesID +
      ' hasImmutableId=' + BoolToStr(Note.ImmutableID <> '', True));

    // Fehlt fuer eine vorhandene SRL noch die zusaetzliche GML-Identitaet,
    // versuchen wir sie beim Aufloesen nachzuladen. SRL und GML bleiben dabei
    // parallel erhalten; die vorhandene ItemID wird nicht ersetzt.
    if (Note.ImmutableID = '') and (Note.ItemID <> '') and
       (Note.MailboxAddress <> '') then
    begin
      if TGML.TryEnrichMailIdentity(FDatabase, Note, GMLError) then
      begin
        FDatabase.RefreshMailIdentity(Note);
        LogToFile('GML', 'ENRICH_OK', 'mailNotesId=' + Note.MailNotesID);
      end
      else
        LogToFile('GML', 'ENRICH_FAIL', 'mailNotesId=' + Note.MailNotesID +
          ' reason=' + GMLError);
    end;

    // Wenn eine GML vorhanden ist, wird daraus vor dem Oeffnen die aktuelle
    // SRL/EWS-ID ermittelt. Ein Graph-Fehler blockiert den bisherigen SRL-Weg
    // nicht; in diesem Fall wird die gespeicherte ItemID unveraendert geliefert.
    if (Note.ImmutableID <> '') and (Note.MailboxAddress <> '') then
    begin
      OldItemID := Note.ItemID;
      if TGML.TryRefreshSRLFromGML(FDatabase, Note, GMLError) then
      begin
        ResolvePath := 'GML';
        LogToFile('GML', 'RESOLVE_OK', 'mailNotesId=' + Note.MailNotesID +
          ' itemIdChanged=' + BoolToStr(not SameText(OldItemID, Note.ItemID), True));
        // Eine vorhandene GML kann eine veraltete SRL selbst reparieren.
        // Ein alter manueller RepairQueue-Eintrag ist damit erledigt.
        FDatabase.CompleteRepairQueueByIdentity(Note.MailNotesID, Note.MessageID);

        if not SameText(OldItemID, Note.ItemID) then
          LogToFile(
            'Agent',
            'GML_REPAIR_OK',
            'mailNotesId=' + Note.MailNotesID +
            ' mailbox=' + Note.MailboxAddress
          );
      end
      else
        LogToFile(
          'Agent',
          'RESOLVE_FAIL',
          'mailNotesId=' + Note.MailNotesID +
          ' mailbox=' + Note.MailboxAddress +
          ' reason=' + GMLError
        );
    end;

    GraphWebLink := '';
    if (Note.ImmutableID <> '') and (Note.MailboxAddress <> '') then
    begin
      if not TGML.TryGetWebLink(FDatabase, Note, GraphWebLink, GMLError) then
        LogToFile(
          'Agent',
          'GML WebLink unavailable',
          'mailNotesId=' + Note.MailNotesID +
          ' mailbox=' + Note.MailboxAddress +
          ' reason=' + GMLError
        );
    end;

    LogToFile('GML', 'RESOLVE_RESULT', 'mailNotesId=' + Note.MailNotesID +
      ' path=' + ResolvePath);
    SendJson(
      AResponseInfo,
      '{' +
      '"found":true,' +
      '"type":"mail",' +
      '"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",' +
      '"title":"' + JsonEscape(Note.Subject) + '",' +
      '"subtitle":"' + JsonEscape(Note.SenderName) + ' · ' + JsonEscape(Note.MailDate) + '",' +
      '"messageId":"' + JsonEscape(Note.MessageID) + '",' +
      '"mailboxAddress":"' + JsonEscape(Note.MailboxAddress) + '",' +
      '"graphWebLink":"' + JsonEscape(GraphWebLink) + '",' +
      '"resolvePath":"' + ResolvePath + '",' +
      '"itemId":"'  + JsonEscape(Note.ItemID) + '"' +
      '}'
    );
  finally
    Note.Free;
  end;
end;

procedure THttpServer.HandleBacklinks(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  TargetToken: string;
  Backlinks: TObjectList<TNote>;
  Note: TNote;
  Json: TStringBuilder;
  IsFirst: Boolean;
begin
  TargetToken := ARequestInfo.Params.Values['mailNotesId'];
  if TargetToken = '' then
    TargetToken := ARequestInfo.Params.Values['messageId'];

  if TargetToken = '' then
  begin
    SendJson(AResponseInfo, '{"error":"missing_mail_identity"}', 400);
    Exit;
  end;

  Backlinks := FDatabase.GetBacklinks(TargetToken);
  Json := TStringBuilder.Create;
  try
    Json.Append('{"found":');
    Json.Append(LowerCase(BoolToStr(Backlinks.Count > 0, True)));
    Json.Append(',"items":[');

    IsFirst := True;
    for Note in Backlinks do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;

      Json.Append('{');
      Json.Append('"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",');
      Json.Append('"messageId":"' + JsonEscape(Note.MessageID) + '",');
      Json.Append('"itemId":"' + JsonEscape(Note.ItemID) + '",');
      Json.Append('"subject":"' + JsonEscape(Note.Subject) + '",');
      Json.Append('"senderName":"' + JsonEscape(Note.SenderName) + '",');
      Json.Append('"mailDate":"' + JsonEscape(Note.MailDate) + '",');
      Json.Append('"sourceLink":"' + JsonEscape(Note.BacklinkLink) + '"');
      Json.Append('}');
    end;

    Json.Append(']}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Backlinks.Free;
  end;
end;

procedure THttpServer.HandleBacklinkDelete(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  SourceMailNotesID: string;
  TargetToken: string;
  SourceLink: string;
  Deleted: Boolean;
begin
  SourceMailNotesID := Trim(
    ARequestInfo.Params.Values['sourceMailNotesId']
  );
  TargetToken := Trim(
    ARequestInfo.Params.Values['targetMailIdentity']
  );
  SourceLink := Trim(
    ARequestInfo.Params.Values['sourceLink']
  );

  if SourceMailNotesID = '' then
  begin
    SendJson(AResponseInfo, '{"error":"missing_source_mailnotes_id"}', 400);
    Exit;
  end;

  if TargetToken = '' then
  begin
    SendJson(AResponseInfo, '{"error":"missing_target_mail_identity"}', 400);
    Exit;
  end;

  RequireEditorWrite(ARequestInfo,SourceMailNotesID,'');
  Deleted := FDatabase.DeleteBacklink(
    SourceMailNotesID,
    TargetToken,
    SourceLink
  );
  if Deleted then
    SendJson(AResponseInfo, '{"ok":true}')
  else
    SendJson(
      AResponseInfo,
      '{"ok":false,"error":"backlink_not_found"}',
      404
    );
end;


procedure THttpServer.HandleSearch(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  SearchText: string;
  MaxResults: Integer;
  FavoriteOnly: Boolean;
  TagNormalizedNames: TArray<string>;
  TagParam: string;
  PersonNormalizedNames: TArray<string>;
  PersonParam: string;
  Items: TObjectList<TNote>;
  Note: TNote;
  Tags: TObjectList<TTagInfo>;
  Tag: TTagInfo;
  Persons: TObjectList<TPersonInfo>;
  Person: TPersonInfo;
  Json: TStringBuilder;
  IsFirst: Boolean;
  IsFirstMeta: Boolean;
begin
  SearchText := Trim(ARequestInfo.Params.Values['q']);
  TagParam := Trim(ARequestInfo.Params.Values['tags']);
  if TagParam = '' then
    TagParam := Trim(ARequestInfo.Params.Values['tag']);
  if TagParam = '' then
    SetLength(TagNormalizedNames, 0)
  else
    TagNormalizedNames := TagParam.Split(['|']);
  PersonParam := Trim(ARequestInfo.Params.Values['persons']);
  if PersonParam = '' then
    PersonParam := Trim(ARequestInfo.Params.Values['person']);
  if PersonParam = '' then
    SetLength(PersonNormalizedNames, 0)
  else
    PersonNormalizedNames := PersonParam.Split(['|']);
  if (SearchText = '') and (Length(TagNormalizedNames) = 0) and
     (Length(PersonNormalizedNames) = 0) and
     not (SameText(ARequestInfo.Params.Values['favorite'], 'true') or
          (ARequestInfo.Params.Values['favorite'] = '1')) and
     (ARequestInfo.Params.Values['due'] <> '1') and
     (ARequestInfo.Params.Values['reminders'] <> '1') then
  begin
    SendJson(AResponseInfo, '{"items":[],"count":0}');
    Exit;
  end;

  MaxResults := StrToIntDef(ARequestInfo.Params.Values['limit'], 50);
  FavoriteOnly := SameText(ARequestInfo.Params.Values['favorite'], 'true') or
                  (ARequestInfo.Params.Values['favorite'] = '1');
  Items := FDatabase.SearchNotes(
    SearchText, MaxResults, FavoriteOnly, TagNormalizedNames, PersonNormalizedNames,
    ARequestInfo.Params.Values['due'] = '1', ARequestInfo.Params.Values['reminders'] = '1',
    ARequestInfo.Params.Values['reminderState']
  );
  Json := TStringBuilder.Create;
  try
    Json.Append('{"items":[');
    IsFirst := True;
    for Note in Items do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;

      Json.Append('{');
      Json.Append('"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",');
      Json.Append('"messageId":"' + JsonEscape(Note.MessageID) + '",');
      Json.Append('"itemId":"' + JsonEscape(Note.ItemID) + '",');
      Json.Append('"subject":"' + JsonEscape(Note.Subject) + '",');
      Json.Append('"senderName":"' + JsonEscape(Note.SenderName) + '",');
      Json.Append('"senderAddress":"' + JsonEscape(Note.SenderAddress) + '",');
      Json.Append('"mailDate":"' + JsonEscape(Note.MailDate) + '",');
      Json.Append('"modifiedAt":"' + JsonEscape(Note.ModifiedAt) + '",');
      Json.Append('"reminderUtc":"' + JsonEscape(Note.ReminderUTC) + '",');
      Json.Append('"completedUtc":"' + JsonEscape(Note.CompletedUTC) + '",');
      Json.Append('"snippet":"' + JsonEscape(Note.SearchSnippet) + '",');

      Json.Append('"tags":[');
      Tags := FDatabase.GetNoteTags(Note.MailNotesID);
      try
        IsFirstMeta := True;
        for Tag in Tags do
        begin
          if not IsFirstMeta then
            Json.Append(',');
          IsFirstMeta := False;
          Json.Append('"' + JsonEscape(Tag.Name) + '"');
        end;
      finally
        Tags.Free;
      end;
      Json.Append('],');

      Json.Append('"persons":[');
      Persons := FDatabase.GetNotePersons(Note.MailNotesID);
      try
        IsFirstMeta := True;
        for Person in Persons do
        begin
          if not IsFirstMeta then
            Json.Append(',');
          IsFirstMeta := False;
          Json.Append('"' + JsonEscape(Person.Name) + '"');
        end;
      finally
        Persons.Free;
      end;
      Json.Append(']');

      Json.Append('}');
    end;
    Json.Append('],"count":' + Items.Count.ToString + '}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Items.Free;
  end;
end;


procedure THttpServer.HandleFavorites(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  MaxResults: Integer;
  Items: TObjectList<TNote>;
  Note: TNote;
  Json: TStringBuilder;
  IsFirst: Boolean;
begin
  MaxResults := StrToIntDef(ARequestInfo.Params.Values['limit'], 100);
  Items := FDatabase.GetFavorites(MaxResults);
  Json := TStringBuilder.Create;
  try
    Json.Append('{"items":[');
    IsFirst := True;
    for Note in Items do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;

      Json.Append('{');
      Json.Append('"mailNotesId":"' + JsonEscape(Note.MailNotesID) + '",');
      Json.Append('"messageId":"' + JsonEscape(Note.MessageID) + '",');
      Json.Append('"itemId":"' + JsonEscape(Note.ItemID) + '",');
      Json.Append('"subject":"' + JsonEscape(Note.Subject) + '",');
      Json.Append('"senderName":"' + JsonEscape(Note.SenderName) + '",');
      Json.Append('"senderAddress":"' + JsonEscape(Note.SenderAddress) + '",');
      Json.Append('"mailDate":"' + JsonEscape(Note.MailDate) + '",');
      Json.Append('"modifiedAt":"' + JsonEscape(Note.ModifiedAt) + '",');
      Json.Append('"snippet":"' + JsonEscape(Note.SearchSnippet) + '"');
      Json.Append('}');
    end;
    Json.Append('],"count":' + Items.Count.ToString + '}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Items.Free;
  end;
end;

procedure THttpServer.HandleTags(AResponseInfo: TIdHTTPResponseInfo);
var
  Tags: TObjectList<TTagInfo>;
  Tag: TTagInfo;
  Json: TStringBuilder;
  IsFirst: Boolean;
begin
  Tags := FDatabase.GetTags;
  Json := TStringBuilder.Create;
  try
    Json.Append('{"items":[');
    IsFirst := True;
    for Tag in Tags do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;
      Json.Append('{');
      Json.Append('"name":"' + JsonEscape(Tag.Name) + '",');
      Json.Append('"normalizedName":"' + JsonEscape(Tag.NormalizedName) + '",');
      Json.Append('"count":' + Tag.UsageCount.ToString);
      Json.Append('}');
    end;
    Json.Append('],"count":' + Tags.Count.ToString + '}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Tags.Free;
  end;
end;

procedure THttpServer.HandleNoteTags(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  MailNotesID: string;
  Tags: TObjectList<TTagInfo>;
  Tag: TTagInfo;
  Json: TStringBuilder;
  IsFirst: Boolean;
begin
  MailNotesID := Trim(ARequestInfo.Params.Values['mailNotesId']);
  if MailNotesID = '' then
  begin
    SendJson(AResponseInfo, '{"items":[],"count":0}');
    Exit;
  end;

  Tags := FDatabase.GetNoteTags(MailNotesID);
  Json := TStringBuilder.Create;
  try
    Json.Append('{"items":[');
    IsFirst := True;
    for Tag in Tags do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;
      Json.Append('{');
      Json.Append('"name":"' + JsonEscape(Tag.Name) + '",');
      Json.Append('"normalizedName":"' + JsonEscape(Tag.NormalizedName) + '"');
      Json.Append('}');
    end;
    Json.Append('],"count":' + Tags.Count.ToString + '}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Tags.Free;
  end;
end;

procedure THttpServer.HandlePersons(AResponseInfo: TIdHTTPResponseInfo);
var
  Persons: TObjectList<TPersonInfo>;
  Person: TPersonInfo;
  Json: TStringBuilder;
  IsFirst: Boolean;
begin
  Persons := FDatabase.GetPersons;
  Json := TStringBuilder.Create;
  try
    Json.Append('{"items":[');
    IsFirst := True;
    for Person in Persons do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;
      Json.Append('{');
      Json.Append('"name":"' + JsonEscape(Person.Name) + '",');
      Json.Append('"normalizedName":"' + JsonEscape(Person.NormalizedName) + '",');
      Json.Append('"count":' + Person.UsageCount.ToString);
      Json.Append('}');
    end;
    Json.Append('],"count":' + Persons.Count.ToString + '}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Persons.Free;
  end;
end;

procedure THttpServer.HandleNotePersons(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  MailNotesID: string;
  Persons: TObjectList<TPersonInfo>;
  Person: TPersonInfo;
  Json: TStringBuilder;
  IsFirst: Boolean;
begin
  MailNotesID := Trim(ARequestInfo.Params.Values['mailNotesId']);
  if MailNotesID = '' then
  begin
    SendJson(AResponseInfo, '{"items":[],"count":0}');
    Exit;
  end;

  Persons := FDatabase.GetNotePersons(MailNotesID);
  Json := TStringBuilder.Create;
  try
    Json.Append('{"items":[');
    IsFirst := True;
    for Person in Persons do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;
      Json.Append('{');
      Json.Append('"name":"' + JsonEscape(Person.Name) + '",');
      Json.Append('"normalizedName":"' + JsonEscape(Person.NormalizedName) + '"');
      Json.Append('}');
    end;
    Json.Append('],"count":' + Persons.Count.ToString + '}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Persons.Free;
  end;
end;

procedure THttpServer.HandleFavoriteSet(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  MailNotesID: string;
  MessageID: string;
  IsFavorite: Boolean;
begin
  MailNotesID := ARequestInfo.Params.Values['mailNotesId'];
  MessageID := ARequestInfo.Params.Values['messageId'];

  if (MailNotesID = '') and (MessageID = '') then
  begin
    SendJson(AResponseInfo, '{"error":"missing_mail_identity"}', 400);
    Exit;
  end;

  IsFavorite := SameText(ARequestInfo.Params.Values['favorite'], 'true') or
                (ARequestInfo.Params.Values['favorite'] = '1');

  RequireEditorWrite(ARequestInfo,MailNotesID,MessageID);
  if not FDatabase.SetFavorite(MailNotesID, MessageID, IsFavorite) then
  begin
    SendJson(AResponseInfo, '{"error":"note_not_found"}', 404);
    Exit;
  end;

  SendJson(
    AResponseInfo,
    '{"saved":true,"isFavorite":' +
    LowerCase(BoolToStr(IsFavorite, True)) + '}'
  );
end;

procedure THttpServer.HandlePendingOpenSet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  FPendingOpenMailNotesID := Trim(ARequestInfo.Params.Values['mailNotesId']);
  FPendingOpenMailboxAddress := Trim(ARequestInfo.Params.Values['mailboxAddress']);
  FPendingOpenSubject := ARequestInfo.Params.Values['subject'];

  if (FPendingOpenMailNotesID = '') or (FPendingOpenMailboxAddress = '') then
  begin
    FPendingOpenMailNotesID := '';
    FPendingOpenMailboxAddress := '';
    FPendingOpenSubject := '';
    FPendingOpenExpiresAt := 0;
    SendJson(AResponseInfo, '{"error":"mailNotesId and mailboxAddress are required"}', 400);
    Exit;
  end;

  // Der Auftrag soll nur den unmittelbar folgenden Postfachwechsel ueberleben.
  FPendingOpenExpiresAt := Now + (60 / 86400);

  SendJson(
    AResponseInfo,
    '{' +
    '"ok":true,' +
    '"mailNotesId":"' + JsonEscape(FPendingOpenMailNotesID) + '",' +
    '"mailboxAddress":"' + JsonEscape(FPendingOpenMailboxAddress) + '"' +
    '}'
  );
end;

procedure THttpServer.HandlePendingOpenGet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  CurrentMailboxAddress: string;
begin
  if (FPendingOpenMailNotesID = '') or
     (FPendingOpenExpiresAt = 0) or
     (Now > FPendingOpenExpiresAt) then
  begin
    FPendingOpenMailNotesID := '';
    FPendingOpenMailboxAddress := '';
    FPendingOpenSubject := '';
    FPendingOpenExpiresAt := 0;
    SendJson(AResponseInfo, '{"found":false}');
    Exit;
  end;

  CurrentMailboxAddress := Trim(ARequestInfo.Params.Values['mailboxAddress']);

  // Wird MailNotes als naechste Aktion in einem anderen als dem erwarteten
  // Postfach geoeffnet, gilt der Navigationsauftrag als verworfen.
  if (CurrentMailboxAddress <> '') and
     not SameText(CurrentMailboxAddress, FPendingOpenMailboxAddress) then
  begin
    FPendingOpenMailNotesID := '';
    FPendingOpenMailboxAddress := '';
    FPendingOpenSubject := '';
    FPendingOpenExpiresAt := 0;
    SendJson(AResponseInfo, '{"found":false,"discarded":"mailbox_mismatch"}');
    Exit;
  end;

  SendJson(
    AResponseInfo,
    '{' +
    '"found":true,' +
    '"mailNotesId":"' + JsonEscape(FPendingOpenMailNotesID) + '",' +
    '"mailboxAddress":"' + JsonEscape(FPendingOpenMailboxAddress) + '",' +
    '"subject":"' + JsonEscape(FPendingOpenSubject) + '"' +
    '}'
  );
end;

procedure THttpServer.HandlePendingOpenClear(AResponseInfo: TIdHTTPResponseInfo);
begin
  FPendingOpenMailNotesID := '';
  FPendingOpenMailboxAddress := '';
  FPendingOpenSubject := '';
  FPendingOpenExpiresAt := 0;
  SendJson(AResponseInfo, '{"ok":true}');
end;

procedure THttpServer.HandleLinkBufferSet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  LinkBuffer: TLinkBuffer;
begin
  LinkBuffer := TLinkBuffer.Create;
  try
    LinkBuffer.MailNotesID := ARequestInfo.Params.Values['mailNotesId'];
    LinkBuffer.MessageID := ARequestInfo.Params.Values['messageId'];
    LinkBuffer.ItemID := ARequestInfo.Params.Values['itemId'];
    LinkBuffer.ImmutableID := ARequestInfo.Params.Values['immutableId'];
    LinkBuffer.ConversationID := ARequestInfo.Params.Values['conversationId'];
    LinkBuffer.MailboxAddress := ARequestInfo.Params.Values['mailboxAddress'];
    LinkBuffer.Subject := ARequestInfo.Params.Values['subject'];
    LinkBuffer.SenderName := ARequestInfo.Params.Values['senderName'];
    LinkBuffer.SenderAddress := ARequestInfo.Params.Values['senderAddress'];
    LinkBuffer.MailDate := ARequestInfo.Params.Values['mailDate'];

    if (LinkBuffer.MailNotesID = '') and (LinkBuffer.MessageID = '') then
    begin
      SendJson(AResponseInfo, '{"error":"missing_mail_identity"}', 400);
      Exit;
    end;

    FDatabase.SaveLinkBuffer(LinkBuffer);

    SendJson(
      AResponseInfo,
      '{' +
      '"saved":true,' +
      '"mailNotesId":"' + JsonEscape(LinkBuffer.MailNotesID) + '",' +
      '"messageId":"' + JsonEscape(LinkBuffer.MessageID) + '",' +
      '"modifiedAt":"' + JsonEscape(LinkBuffer.ModifiedAt) + '"' +
      '}'
    );
  finally
    LinkBuffer.Free;
  end;
end;

procedure THttpServer.HandleLinkBufferGet(AResponseInfo: TIdHTTPResponseInfo);
var
  LinkBuffer: TLinkBuffer;
begin
  LinkBuffer := FDatabase.LoadLinkBuffer;
  try
    if not Assigned(LinkBuffer) then
    begin
      SendJson(AResponseInfo, '{"found":false}');
      Exit;
    end;

    SendJson(
      AResponseInfo,
      '{' +
      '"found":true,' +
      '"mailNotesId":"' + JsonEscape(LinkBuffer.MailNotesID) + '",' +
      '"messageId":"' + JsonEscape(LinkBuffer.MessageID) + '",' +
      '"itemId":"' + JsonEscape(LinkBuffer.ItemID) + '",' +
      '"conversationId":"' + JsonEscape(LinkBuffer.ConversationID) + '",' +
      '"subject":"' + JsonEscape(LinkBuffer.Subject) + '",' +
      '"senderName":"' + JsonEscape(LinkBuffer.SenderName) + '",' +
      '"senderAddress":"' + JsonEscape(LinkBuffer.SenderAddress) + '",' +
      '"mailDate":"' + JsonEscape(LinkBuffer.MailDate) + '",' +
      '"createdAt":"' + JsonEscape(LinkBuffer.CreatedAt) + '",' +
      '"modifiedAt":"' + JsonEscape(LinkBuffer.ModifiedAt) + '"' +
      '}'
    );
  finally
    LinkBuffer.Free;
  end;
end;

procedure THttpServer.HandleLinkBufferClear(AResponseInfo: TIdHTTPResponseInfo);
begin
  FDatabase.ClearLinkBuffer;
  SendJson(AResponseInfo, '{"cleared":true}');
end;


procedure THttpServer.HandleGraphOffer(
  ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Mailbox: string;
  Accounts: TGraphAccounts;
  Account: TGraphAccount;
  State: string;
begin
  Mailbox := Trim(LowerCase(ARequestInfo.Params.Values['mailboxAddress']));
  if Mailbox = '' then
  begin
    SendJson(AResponseInfo, '{"error":"missing_mailbox"}', 400);
    Exit;
  end;
  Accounts := TGraphAccounts.Create(FDatabase);
  try
    if not Accounts.TryGet(Mailbox, Account) then
      State := 'unknown'
    else
      case Account.State of
        gsAvailable: State := 'available';
        gsDenied: State := 'denied';
        gsAuthRequired: State := 'auth_required';
        gsUnavailable: State := 'unavailable';
      else
        State := 'unknown';
      end;
    SendJson(AResponseInfo, '{"state":"' + State + '"}');
  finally
    Accounts.Free;
  end;
end;

procedure THttpServer.HandleGraphDecision(
  ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Mailbox, Decision: string;
  Accounts: TGraphAccounts;
  Account: TGraphAccount;
  StartSignIn: Boolean;
begin
  Mailbox := Trim(LowerCase(ARequestInfo.Params.Values['mailboxAddress']));
  Decision := Trim(LowerCase(ARequestInfo.Params.Values['decision']));
  if (Mailbox = '') or ((Decision <> 'accept') and (Decision <> 'decline')) then
  begin
    SendJson(AResponseInfo, '{"error":"invalid_request"}', 400);
    Exit;
  end;
  StartSignIn := False;
  Accounts := TGraphAccounts.Create(FDatabase);
  try
    if Accounts.TryGet(Mailbox, Account) then
    begin
      SendJson(AResponseInfo, '{"accepted":false,"reason":"already_decided"}');
      Exit;
    end;
    // Entscheidung VOR dem asynchronen Start dauerhaft sichern.
    Accounts.MarkDenied(Mailbox, 'Graph-Einrichtung einmalig angeboten.');
    StartSignIn := (Decision = 'accept') and Assigned(FGraphSignInRequested);
    SendJson(AResponseInfo, '{"accepted":true,"signInStarted":' +
      LowerCase(BoolToStr(StartSignIn, True)) + '}');
  finally
    Accounts.Free;
  end;
  // Nur Windows: Anmeldung auf den Tray-Thread verschieben, niemals hier starten.
  if StartSignIn then
    FGraphSignInRequested();
end;

procedure THttpServer.HandleRepairQueueAdd(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  Item: TRepairQueueItem;
begin
  Item := TRepairQueueItem.Create;
  try
    Item.MailNotesID := ARequestInfo.Params.Values['mailNotesId'];
    Item.OldItemID := ARequestInfo.Params.Values['oldItemId'];
    Item.MessageID := ARequestInfo.Params.Values['messageId'];
    Item.Subject := ARequestInfo.Params.Values['subject'];
    Item.SenderName := ARequestInfo.Params.Values['senderName'];
    Item.SenderAddress := ARequestInfo.Params.Values['senderAddress'];
    Item.MailDate := ARequestInfo.Params.Values['mailDate'];
    Item.Reason := ARequestInfo.Params.Values['reason'];

    if Item.MailNotesID = '' then
    begin
      SendJson(AResponseInfo, '{"error":"missing_mailnotes_id"}', 400);
      Exit;
    end;

    if Item.Reason = '' then
      Item.Reason := 'stored_item_id_invalid';

    FDatabase.AddRepairQueueItem(Item);
    SendJson(AResponseInfo, '{"queued":true}');
  finally
    Item.Free;
  end;
end;

procedure THttpServer.HandleRepairQueueCount(
  ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  MailboxAddress: string;
begin
  MailboxAddress := Trim(ARequestInfo.Params.Values['mailboxAddress']);
  SendJson(
    AResponseInfo,
    '{"count":' + FDatabase.GetRepairQueueCount(MailboxAddress).ToString +
    ',"gmlActive":' + LowerCase(BoolToStr(FDatabase.IsGraphAvailable(MailboxAddress), True)) + '}'
  );
end;

procedure THttpServer.HandleRepairQueueList(
  ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Items: TObjectList<TRepairQueueItem>;
  Item: TRepairQueueItem;
  Json: TStringBuilder;
  IsFirst: Boolean;
  MailboxAddress: string;
begin
  MailboxAddress := Trim(ARequestInfo.Params.Values['mailboxAddress']);
  Items := FDatabase.GetRepairQueue(MailboxAddress);
  Json := TStringBuilder.Create;
  try
    Json.Append('{"items":[');
    IsFirst := True;
    for Item in Items do
    begin
      if not IsFirst then
        Json.Append(',');
      IsFirst := False;

      Json.Append('{');
      Json.Append('"id":' + Item.ID.ToString + ',');
      Json.Append('"mailNotesId":"' + JsonEscape(Item.MailNotesID) + '",');
      Json.Append('"oldItemId":"' + JsonEscape(Item.OldItemID) + '",');
      Json.Append('"messageId":"' + JsonEscape(Item.MessageID) + '",');
      Json.Append('"subject":"' + JsonEscape(Item.Subject) + '",');
      Json.Append('"senderName":"' + JsonEscape(Item.SenderName) + '",');
      Json.Append('"senderAddress":"' + JsonEscape(Item.SenderAddress) + '",');
      Json.Append('"mailDate":"' + JsonEscape(Item.MailDate) + '",');
      Json.Append('"reason":"' + JsonEscape(Item.Reason) + '",');
      Json.Append('"retryCount":' + Item.RetryCount.ToString + ',');
      Json.Append('"status":' + Item.Status.ToString);
      Json.Append('}');
    end;
    Json.Append(']}');
    SendJson(AResponseInfo, Json.ToString);
  finally
    Json.Free;
    Items.Free;
  end;
end;

procedure THttpServer.HandleRepairQueueStatus(
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo
);
var
  ID: Integer;
  Status: Integer;
begin
  ID := StrToIntDef(ARequestInfo.Params.Values['id'], 0);
  Status := StrToIntDef(ARequestInfo.Params.Values['status'], -1);

  if (ID <= 0) or not (Status in [0, 1, 2, 3]) then
  begin
    SendJson(AResponseInfo, '{"error":"invalid_status_request"}', 400);
    Exit;
  end;

  FDatabase.SetRepairQueueStatus(ID, Status);
  SendJson(AResponseInfo, '{"updated":true}');
end;


procedure THttpServer.ApplyCors(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  Origin: string;
begin
  Origin := ARequestInfo.RawHeaders.Values['Origin'];
  if not TRuntimeConfig.IsAllowedCorsOrigin(Origin) then
    Exit;

  AResponseInfo.CustomHeaders.Values['Access-Control-Allow-Origin'] := Origin;
  AResponseInfo.CustomHeaders.Values['Vary'] := 'Origin';
  AResponseInfo.CustomHeaders.Values['Access-Control-Allow-Methods'] := 'GET, POST, DELETE, OPTIONS';
  AResponseInfo.CustomHeaders.Values['Access-Control-Allow-Headers'] := 'Content-Type, X-MailNotes-Language, X-MailNotes-Exchange, X-MailNotes-FileLinks, X-MailNotes-Appearance, X-MailNotes-Lock, X-MailNotes-Editor, X-MailNotes-Sticky, X-MailNotes-Editor-Session';
  AResponseInfo.CustomHeaders.Values['Access-Control-Max-Age'] := '600';
end;

procedure THttpServer.SendJson(AResponseInfo: TIdHTTPResponseInfo; const AJson: string; AStatusCode: Integer);
begin
  AResponseInfo.ResponseNo := AStatusCode;
  AResponseInfo.ContentType := 'application/json; charset=utf-8';
  AResponseInfo.CacheControl := 'no-store';
  AResponseInfo.ContentText := AJson;
end;

function THttpServer.JsonEscape(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #8: Result := Result + '\b';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #12: Result := Result + '\f';
      #13: Result := Result + '\r';
    else
      if Ord(C) < 32 then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
  end;
end;

end.
