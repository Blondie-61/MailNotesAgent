unit uStickyWindows;
interface
uses System.SysUtils,System.Classes,System.JSON,System.Generics.Collections,uStickyNotes,uNoteEditorWindow,uNoteEditorSession,
{$IFDEF MSWINDOWS}Winapi.Windows,Winapi.Messages{$ELSE}System.TypInfo,Macapi.ObjectiveC,Macapi.Foundation{$ENDIF};
type
  TStickyWindows=class;
{$IFDEF MACOS}
  IStickyDispatcher=interface(NSObject)
    ['{81531C6C-F26A-4CDA-A26F-BB566E2FB168}']
    procedure processStickyCommands;cdecl;
  end;
  TStickyDispatcher=class(TOCLocal)
  protected function GetObjectiveCClass:PTypeInfo;override;
  public Owner:TStickyWindows;procedure processStickyCommands;cdecl;end;
{$ENDIF}
  TStickyWindows=class
  private
    FStore:TStickyNotes;FLock:TObject;FWindows:TObjectDictionary<string,TNoteEditorWindow>;FCommands:TQueue<string>;FBaseURL:string;
    FMailLink,FMailBox:string;FMailExpires:TDateTime;
{$IFDEF MSWINDOWS}
    FHandle:HWND;procedure Dispatch(var M:TMessage);
{$ELSE}
    FDispatcher:TStickyDispatcher;
{$ENDIF}
    procedure Enqueue(const Command:string);
    procedure OpenNative(const ID:string;StoredBounds:Boolean=False);
    procedure CollapseNative(const ID:string;Collapsed:Boolean;Height:Integer);
  public
    constructor Create(const Root,BaseURL:string);
    destructor Destroy;override;
    procedure ProcessCommands;
    {$IF Defined(MAILNOTES_STICKY_TEST)}function TestSnapshot(const ID:string):TEditorSnapshot;function TestFrame(const ID:string):Boolean;procedure TestCapture(const ID,FileName:string);{$ENDIF}
    procedure Restore;
    procedure Open(const ID:string);
    function Snapshot(const ID,Token:string):TEditorSnapshot;
    procedure Hide(const ID,Token:string);
    procedure Remove(const ID:string);
    procedure Apply(const ID:string);
    procedure Drag(const ID:string);
    procedure Collapse(const ID,Token:string;Collapsed:Boolean;Height:Integer);
    procedure FlushLayout(const ID:string);
    procedure Ready(const ID,Token:string);
    procedure QueueMail(const ID:string;const URL:string='');
    function TakeMail(const Mailbox:string):string;
    property Store:TStickyNotes read FStore;
  end;
implementation
uses System.IOUtils,System.NetEncoding,uDiagnostics,
{$IFDEF MACOS}Macapi.Helpers,Macapi.ObjCRuntime,{$ENDIF}System.StrUtils;
{$IFDEF MACOS}var GDispatchers:TObjectList<TStickyDispatcher>;{$ENDIF}
const DISPATCH_STICKY=1024+189;
{$IFDEF MACOS}
function TStickyDispatcher.GetObjectiveCClass:PTypeInfo;
begin Result:=TypeInfo(IStickyDispatcher);end;
procedure TStickyDispatcher.processStickyCommands;
begin if Owner<>nil then Owner.ProcessCommands;end;
{$ENDIF}
constructor TStickyWindows.Create(const Root,BaseURL:string);
begin
  inherited Create;FLock:=TObject.Create;FCommands:=TQueue<string>.Create;FWindows:=TObjectDictionary<string,TNoteEditorWindow>.Create([doOwnsValues]);
  FStore:=TStickyNotes.Create(Root);FBaseURL:=BaseURL;
{$IF not Defined(MAILNOTES_HTTP_TEST) or Defined(MAILNOTES_EDITOR_UI_TEST)}
{$IFDEF MSWINDOWS}FHandle:=AllocateHWnd(Dispatch);{$ELSE}FDispatcher:=TStickyDispatcher.Create;FDispatcher.Owner:=Self;GDispatchers.Add(FDispatcher);{$ENDIF}
{$ENDIF}
end;
destructor TStickyWindows.Destroy;
begin
{$IFDEF MACOS}if FDispatcher<>nil then FDispatcher.Owner:=nil;{$ENDIF}
  for var ID in FWindows.Keys do if ID<>'manager' then try FlushLayout(ID);except end;
{$IFDEF MSWINDOWS}if FHandle<>0 then DeallocateHWnd(FHandle);{$ELSE}{ Pending Cocoa selectors retain their dispatcher until finalization. }{$ENDIF}
  FWindows.Free;FCommands.Free;FStore.Free;FLock.Free;inherited;
end;
procedure TStickyWindows.Enqueue(const Command:string);
begin
  TMonitor.Enter(FLock);try FCommands.Enqueue(Command);finally TMonitor.Exit(FLock);end;
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}ProcessCommands;{$ELSE}
{$IFDEF MSWINDOWS}PostMessage(FHandle,DISPATCH_STICKY,0,0);{$ELSE}TNSObject.Wrap(FDispatcher.GetObjectID).performSelectorOnMainThread(sel_getUid('processStickyCommands'),nil,False);{$ENDIF}
{$ENDIF}
end;
{$IFDEF MSWINDOWS}
procedure TStickyWindows.Dispatch(var M:TMessage);
begin if M.Msg=DISPATCH_STICKY then begin ProcessCommands;M.Result:=0;end else M.Result:=DefWindowProc(FHandle,M.Msg,M.WParam,M.LParam);end;
{$ENDIF}
procedure TStickyWindows.ProcessCommands;
var C,ID:string;Window:TNoteEditorWindow;
begin
  TMonitor.Enter(FLock);
  try
    while FCommands.Count>0 do begin
      C:=FCommands.Dequeue;ID:=C.Substring(1);
      try
        if C[1]='O' then OpenNative(ID)
        else if C[1]='C' then begin var P:=ID.IndexOf(':');if P<2 then raise Exception.Create('Ungueltiges Fensterkommando.');CollapseNative(ID.Substring(P+1),ID[1]='1',StrToInt(ID.Substring(1,P-1)));end
        else if C[1]='D' then begin if FWindows.TryGetValue(ID,Window) then Window.StartDrag;end
        else if C[1]='A' then begin if FWindows.TryGetValue(ID,Window) and (Window.Session.Snapshot.State='open') then OpenNative(ID);end
        else if FWindows.TryGetValue(ID,Window) then Window.Close;
      except on E:Exception do TMNDiagnostics.Error('StickyNotes',E.ClassName+': '+E.Message);end;
    end;
  finally TMonitor.Exit(FLock);end;
end;
procedure TStickyWindows.OpenNative(const ID:string;StoredBounds:Boolean);
var W:TNoteEditorWindow;D:TJSONObject;Token:string;
begin
{$IFDEF MSWINDOWS}
  // A finished WebView2 can still report an aborted old navigation. Give
  // reopened notes a fresh host/session so that callback cannot invalidate it.
  if FWindows.TryGetValue(ID,W) and (W.Session.Snapshot.State<>'open') then FWindows.Remove(ID);
{$ENDIF}
  if not FWindows.TryGetValue(ID,W) then begin W:=TNoteEditorWindow.Create;FWindows.Add(ID,W);end;
  if ID='manager' then begin
    Token:=W.Session.BeginEdit('sticky-manager','Haftnotizen',FBaseURL,1,0);
    W.Session.SetViewURL(FBaseURL+'sticky-manager.html?token='+TNetEncoding.URL.Encode(Token));
    W.ConfigureDesktop(100,100,620,560,False,False);
  end else begin
    D:=FStore.Get(ID);
    try
      Token:=W.Session.BeginEdit(ID,D.GetValue<string>('title'),FBaseURL,1,0);
      W.Session.SetViewURL(FBaseURL+'editor.html?nativeEditor='+TNetEncoding.URL.Encode(Token)+'&sticky='+ID);
      // Preserve current live geometry when only changing options.
      var S:=W.Session.Snapshot;
      if (S.WindowWidth>0) and not StoredBounds then W.ConfigureDesktop(S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight,D.GetValue<Boolean>('topmost'),True,D.GetValue<Boolean>('collapsed',False))
      else W.ConfigureDesktop(D.GetValue<Integer>('x'),D.GetValue<Integer>('y'),D.GetValue<Integer>('width'),D.GetValue<Integer>('height'),D.GetValue<Boolean>('topmost'),True,D.GetValue<Boolean>('collapsed',False));
    finally D.Free;end;
  end;
  W.Show;
end;
procedure TStickyWindows.Open(const ID:string);
begin if ID<>'manager' then FStore.Options(ID,'',-1,1);Enqueue('O'+ID);end;
procedure TStickyWindows.Collapse(const ID,Token:string;Collapsed:Boolean;Height:Integer);
begin
  if Snapshot(ID,Token).State<>'open' then raise EStickyConflict.Create('Das Fenster ist geschlossen.');
  if (ID='manager') or (Height<32) or (Height>120) then raise Exception.Create('Ungueltige Haftnotizgroesse.');
  Enqueue('C'+IntToStr(Ord(Collapsed))+IntToStr(Height)+':'+ID);
end;
procedure TStickyWindows.CollapseNative(const ID:string;Collapsed:Boolean;Height:Integer);
var W:TNoteEditorWindow;S:TEditorSnapshot;
begin
  if not FWindows.TryGetValue(ID,W) then Exit;S:=W.Session.Snapshot;if S.State<>'open' then Exit;
  FlushLayout(ID);
  FStore.Collapse(ID,Collapsed,Height,S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight,{$IFDEF MACOS}True{$ELSE}False{$ENDIF});
  OpenNative(ID,True);
end;
procedure TStickyWindows.Drag(const ID:string);
begin Enqueue('D'+ID);end;
procedure TStickyWindows.Apply(const ID:string);
begin Enqueue('A'+ID);end;
{$IF Defined(MAILNOTES_STICKY_TEST)}
function TStickyWindows.TestFrame(const ID:string):Boolean;
begin Result:=FWindows[ID].TestWindowFrame;end;
procedure TStickyWindows.TestCapture(const ID,FileName:string);
begin if FileName='' then FWindows[ID].Session.RequestClose else FWindows[ID].CapturePreview(FileName);end;
function TStickyWindows.TestSnapshot(const ID:string):TEditorSnapshot;
begin TMonitor.Enter(FLock);try Result:=FWindows[ID].Session.Snapshot;finally TMonitor.Exit(FLock);end;end;
{$ENDIF}
procedure TStickyWindows.Restore;
var A:TJSONArray;
begin
  A:=FStore.List;try for var D in A do if D.GetValue<Boolean>('visible') then Enqueue('O'+D.GetValue<string>('id'));finally A.Free;end;
end;
function TStickyWindows.Snapshot(const ID,Token:string):TEditorSnapshot;
var W:TNoteEditorWindow;
begin
  TMonitor.Enter(FLock);try
    if not FWindows.TryGetValue(ID,W) then raise EStickyConflict.Create('Das Haftnotizfenster ist nicht mehr geoeffnet.');
    try Result:=W.Session.Snapshot(Token);except raise EStickyConflict.Create('Haftnotiz-Sitzung ungueltig.');end;
    if (Token='') or (Token<>Result.Token) then raise EStickyConflict.Create('Haftnotiz-Sitzung ungueltig.');
  finally TMonitor.Exit(FLock);end;
end;
procedure TStickyWindows.FlushLayout(const ID:string);
var W:TNoteEditorWindow;S:TEditorSnapshot;
begin
  TMonitor.Enter(FLock);try if not FWindows.TryGetValue(ID,W) then Exit;S:=W.Session.Snapshot;finally TMonitor.Exit(FLock);end;
  if (ID<>'manager') and (S.WindowWidth>0) then FStore.Bounds(ID,S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight);
end;
procedure TStickyWindows.Hide(const ID,Token:string);
var W:TNoteEditorWindow;
begin
  Snapshot(ID,Token);FlushLayout(ID);if ID<>'manager' then FStore.Options(ID,'',-1,0);
  TMonitor.Enter(FLock);try W:=FWindows[ID];W.Session.Close(Token);finally TMonitor.Exit(FLock);end;
  Enqueue('H'+ID);
end;
procedure TStickyWindows.Remove(const ID:string);
var W:TNoteEditorWindow;S:TEditorSnapshot;
begin
  FStore.Delete(ID);
  TMonitor.Enter(FLock);try if FWindows.TryGetValue(ID,W) then begin S:=W.Session.Snapshot;W.Session.Close(S.Token);end;finally TMonitor.Exit(FLock);end;
  Enqueue('H'+ID);
end;
procedure TStickyWindows.Ready(const ID,Token:string);
begin Snapshot(ID,Token);TMonitor.Enter(FLock);try FWindows[ID].Session.MarkReady(Token);finally TMonitor.Exit(FLock);end;end;
procedure TStickyWindows.QueueMail(const ID:string;const URL:string);
var D:TJSONObject;
begin
  if (URL<>'') and (not StartsText('mailnotes:',URL) or (Length(URL)>4096)) then raise Exception.Create('Ungueltiger Mail-Link.');
  D:=FStore.Get(ID);try
    TMonitor.Enter(FLock);try if URL<>'' then FMailLink:=URL else FMailLink:='mailnotes:'+D.GetValue<string>('sourceMailId');FMailBox:=D.GetValue<string>('sourceMailbox');FMailExpires:=Now+60/86400;finally TMonitor.Exit(FLock);end;
  finally D.Free;end;
end;
function TStickyWindows.TakeMail(const Mailbox:string):string;
begin
  Result:='';TMonitor.Enter(FLock);try
    if (Now<FMailExpires) and ((FMailBox='') or SameText(Mailbox,FMailBox)) then begin Result:=FMailLink;FMailLink:='';end;
  finally TMonitor.Exit(FLock);end;
end;
{$IFDEF MACOS}
initialization GDispatchers:=TObjectList<TStickyDispatcher>.Create(True);
finalization GDispatchers.Free;
{$ENDIF}
end.
