unit uNoteEditorSession;
interface
uses System.SysUtils, System.Classes;
type
  TEditorSnapshot = record
    Token, MailID, Subject, URL, State, Feedback: string;
    NoteID, FilesRevision, CloseRevision, AttentionRevision: Integer;
    Generation: Int64;
    WindowX,WindowY,WindowWidth,WindowHeight:Integer;
    Topmost:Boolean;
    Ready, CloseRequested, EditedBeforeOpen, MailLinkPending: Boolean;
  end;
  TNoteEditorSession = class
  private
    FLock: TObject;
    FData: TEditorSnapshot;
    FPaths: TArray<string>;
    FMailLink: string;
    FMailLinkExpires: TDateTime;
  public
    constructor Create;
    destructor Destroy; override;
    function BeginEdit(const MailID, Subject, BaseURL: string; NoteID: Integer; Generation: Int64; EditedBeforeOpen: Boolean = False): string;
    function Snapshot(const Token: string = ''): TEditorSnapshot;
    function AcceptFiles(const Paths: TArray<string>): Boolean;
    function TakeFiles(const Token: string): TArray<string>;
    procedure FilesSaved(const Token, Feedback: string; Changed: Boolean);
    procedure QueueMailLink(const Token, URL: string);
    function TakeMailLink(const Token: string): string;
    procedure SetViewURL(const URL:string);
    procedure SetWindowState(X,Y,Width,Height:Integer;Topmost:Boolean);
    procedure RequestClose;
    procedure RequestAttention;
    procedure AdvanceGeneration(const Token:string;Generation:Int64);
    procedure Close(const Token: string);
    procedure MarkReady(const Token: string);
    procedure Fail(const Message: string);
  end;
implementation
uses uAgentText, System.IOUtils, System.NetEncoding;
constructor TNoteEditorSession.Create;
begin FLock:=TObject.Create;FData.State:='closed';end;
destructor TNoteEditorSession.Destroy;
begin FLock.Free;inherited;end;
function TNoteEditorSession.BeginEdit(const MailID, Subject, BaseURL: string; NoteID: Integer; Generation: Int64; EditedBeforeOpen: Boolean): string;
begin
  if (MailID='') or (NoteID<1) then raise Exception.Create(RSNoteEditorSessionBitteZuerstDieNotizSpeichern);
  TMonitor.Enter(FLock);
  try
    if FData.State='open' then
    begin
      if (FData.MailID<>MailID) or (FData.Generation<>Generation) then
        raise Exception.Create(RSNoteEditorSessionImGrossenEditorIstBereitsEine);
      Exit(FData.Token);
    end;
    FData:=Default(TEditorSnapshot);FPaths:=nil;FMailLink:='';
    FData.Token:=TGUID.NewGuid.ToString;FData.MailID:=MailID;FData.NoteID:=NoteID;
    FData.Subject:=Subject;FData.Generation:=Generation;FData.EditedBeforeOpen:=EditedBeforeOpen;FData.State:='open';
    FData.URL:=BaseURL+'editor.html?nativeEditor='+TNetEncoding.URL.Encode(FData.Token);
    Result:=FData.Token;
  finally TMonitor.Exit(FLock);end;
end;
function TNoteEditorSession.Snapshot(const Token: string): TEditorSnapshot;
begin
  TMonitor.Enter(FLock);
  try
    if (Token<>'') and (Token<>FData.Token) then raise Exception.Create(RSNoteEditorSessionDieEditorSitzungIstNichtMehr);
    FData.MailLinkPending:=(FData.State='open') and (FMailLink<>'') and (Now<FMailLinkExpires);
    Result:=FData;
  finally TMonitor.Exit(FLock);end;
end;
function TNoteEditorSession.AcceptFiles(const Paths: TArray<string>): Boolean;
var P:string;
begin
  Result:=False;
  if Length(Paths)=0 then Exit;
  for P in Paths do if (P='') or not TPath.IsPathRooted(P) then Exit;
  TMonitor.Enter(FLock);
  try
    if (FData.State<>'open') or FData.CloseRequested then Exit;
    for P in Paths do FPaths:=FPaths+[P];
    Result:=True;
  finally TMonitor.Exit(FLock);end;
end;
function TNoteEditorSession.TakeFiles(const Token:string):TArray<string>;
begin
  TMonitor.Enter(FLock);
  try
    if (Token<>FData.Token) or (FData.State<>'open') then Exit(nil);
    Result:=FPaths;FPaths:=nil;
  finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.FilesSaved(const Token, Feedback:string; Changed:Boolean);
begin
  TMonitor.Enter(FLock);
  try if Token<>FData.Token then Exit;FData.Feedback:=Feedback;if Changed then Inc(FData.FilesRevision);
  finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.AdvanceGeneration(const Token:string;Generation:Int64);
begin
  TMonitor.Enter(FLock);try if Token<>FData.Token then raise Exception.Create(RSNoteEditorSessionEditorSitzungUngueltig);FData.Generation:=Generation;finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.QueueMailLink(const Token, URL: string);
begin
  if not SameText(Copy(URL,1,10),'mailnotes:') or (Length(URL)<=10) or (Length(URL)>4096) then raise Exception.Create(RSNoteEditorSessionUngueltigerMailLink);
  TMonitor.Enter(FLock);
  try
    if (Token<>FData.Token) or (FData.State<>'open') or FData.CloseRequested then raise Exception.Create(RSNoteEditorSessionEditorSitzungUngueltig);
    FMailLink:=URL;FMailLinkExpires:=Now+60/86400;FData.Feedback:=RSNoteEditorSessionMailLinkWartetAufOutlook;
  finally TMonitor.Exit(FLock);end;
end;
function TNoteEditorSession.TakeMailLink(const Token:string):string;
begin
  TMonitor.Enter(FLock);
  try
    if (Token<>FData.Token) or (FData.State<>'open') then raise Exception.Create(RSNoteEditorSessionEditorSitzungUngueltig);
    Result:='';if Now<FMailLinkExpires then Result:=FMailLink;FMailLink:='';
    if Result<>'' then FData.Feedback:=RSNoteEditorSessionMailLinkAnOutlookUebergeben;
  finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.SetViewURL(const URL:string);
begin TMonitor.Enter(FLock);try FData.URL:=URL;finally TMonitor.Exit(FLock);end;end;
procedure TNoteEditorSession.SetWindowState(X,Y,Width,Height:Integer;Topmost:Boolean);
begin TMonitor.Enter(FLock);try FData.WindowX:=X;FData.WindowY:=Y;FData.WindowWidth:=Width;FData.WindowHeight:=Height;FData.Topmost:=Topmost;finally TMonitor.Exit(FLock);end;end;
procedure TNoteEditorSession.RequestAttention;
begin
  TMonitor.Enter(FLock);
  try
    if FData.State='open' then Inc(FData.AttentionRevision);
  finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.RequestClose;
begin
  TMonitor.Enter(FLock);
  try if FData.State='open' then begin FData.CloseRequested:=True;Inc(FData.CloseRevision);end;
  finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.Close(const Token:string);
begin
  TMonitor.Enter(FLock);
  try if Token<>FData.Token then raise Exception.Create(RSNoteEditorSessionEditorSitzungUngueltig);FData.State:='closed';FPaths:=nil;FMailLink:='';
  finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.MarkReady(const Token:string);
begin
  TMonitor.Enter(FLock);try if Token=FData.Token then FData.Ready:=True;finally TMonitor.Exit(FLock);end;
end;
procedure TNoteEditorSession.Fail(const Message:string);
begin
  TMonitor.Enter(FLock);try FData.State:='error';FData.Feedback:=Message;finally TMonitor.Exit(FLock);end;
end;
end.
