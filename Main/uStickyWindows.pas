unit uStickyWindows;
interface
uses uReminderTargets,System.SysUtils,System.Classes,System.JSON,System.Generics.Collections,uStickyPolicy,uStickyContext,uStickyNotes,uNoteEditorWindow,uNoteEditorSession,
{$IFDEF MSWINDOWS}Winapi.Windows,Winapi.Messages{$ELSE}System.TypInfo,Macapi.ObjectiveC,Macapi.Foundation{$ENDIF};
type
  TStickyWindows=class;
{$IFDEF MACOS}
  IStickyDispatcher=interface(NSObject)
    ['{81531C6C-F26A-4CDA-A26F-BB566E2FB168}']
    procedure processStickyCommands;cdecl;
    procedure tickStickyNotes(Timer:NSTimer);cdecl;
  end;
  TStickyDispatcher=class(TOCLocal)
  protected function GetObjectiveCClass:PTypeInfo;override;
  public Owner:TStickyWindows;procedure processStickyCommands;cdecl;procedure tickStickyNotes(Timer:NSTimer);cdecl;end;
{$ENDIF}
  TStickyWindows=class
  private
    FBackupRestorePaused:Boolean;
    FDropSource,FDropTarget:string;
    FDropRevision,FDropSourceCount,FDropTargetCount:Integer;
    FDropExpires:TDateTime;
    FDropPosition:TStickyDropPosition;
    FDropDetach,FDropAwaitSave:Boolean;
    FHoverSource,FHoverTarget:string;
    FHoverZones:TDictionary<string,Integer>;
    FHoverCheck:UInt64;
    FManualReveals:TDictionary<string,Boolean>;
    FStore:TStickyNotes;FLock:TObject;FWindows:TObjectDictionary<string,TNoteEditorWindow>;FCommands:TQueue<string>;FBaseURL:string;
    FContext:TStickyContextMonitor;FNotify:TProc<Integer>;FTargetNotify:TReminderTargetNotifier;FPopupLayouts:TDictionary<string,TEditorSnapshot>;
{$IFDEF MACOS}FPolicyTimer:NSTimer;{$ENDIF}
    FMailLink,FMailBox:string;FMailExpires:TDateTime;
{$IFDEF MSWINDOWS}
    FHandle:HWND;procedure Dispatch(var M:TMessage);
{$ELSE}
    FDispatcher:TStickyDispatcher;
{$ENDIF}
    procedure TrackStackDrop(const ID:string;Moving:Boolean);
    procedure OfferStackDrop(const ID:string);
    procedure OfferTabDetach(const ID,Member:string);
    procedure Enqueue(const Command:string);
    procedure RevealNative(const ID:string;Activate:Boolean=True);
    function SwitchStackNative(const ID:string):Boolean;
    procedure ResetPlacementNative(const ID:string);
    procedure OpenNative(const ID:string;StoredBounds:Boolean=False;Activate:Boolean=True;ToolbarSettings:Boolean=False);
    procedure PopupNative(const ID:string;Expanded:Boolean;Toolbar:Boolean=False);
    procedure CollapseNative(const ID:string;Collapsed:Boolean;Height,CompactView:Integer);
  public
    constructor Create(const Root,BaseURL:string);
    destructor Destroy;override;
    function List(IncludeSources:Boolean=False):TJSONArray;
{$IF Defined(MAILNOTES_STICKY_TEST)}function TestImageFile(const ID,Path:string):Boolean;function TestClipboardImage(const ID:string;const Data:TBytes):Boolean;procedure TestContext(Value:TJSONObject);function TestVisible(const ID:string):Boolean;function TestForeground(const ID:string):Boolean;function TestContextSpaces(const ID:string):Boolean;procedure TestResize(const ID:string;Width,Height:Integer);{$ENDIF}
    procedure Tick;
    function ContextInfo(Inventory:Boolean=False):TJSONObject;
    function Allows(Policy,Environment:TJSONObject):Boolean;
    procedure SetReminderNotifier(const Value:TProc<Integer>);
    procedure SetReminderTargetNotifier(const Value:TReminderTargetNotifier);
    procedure ProcessCommands;
    {$IF Defined(MAILNOTES_STICKY_TEST)}function TestSnapshot(const ID:string):TEditorSnapshot;function TestAppearance(const ID:string;Opacity:Integer;Ghost:Boolean):Boolean;
    function TestFrame(const ID:string):Boolean;procedure TestCapture(const ID,FileName:string);{$ENDIF}
    procedure FlushAllLayouts;
    procedure BeginBackupRestore;
    procedure EndBackupRestore(Reload:Boolean);
    procedure Restore;
    procedure Open(const ID:string);
    procedure StackSelect(const ID,Target:string);
    procedure StackMembership(const IDs:TArray<string>;Join:Boolean);
    procedure StackDropState(const ID:string;Response:TJSONObject);
    procedure ResolveStackDrop(const ID:string;Revision:Integer;Accept,SkipConfirmation:Boolean);
    procedure CompleteStackDrop(const ID:string;Revision:Integer;Saved:Boolean);
    procedure DetachStackTab(const Front,Member:string;AtDrop:Boolean=False);
    procedure RequestTabDetach(const ID,Member:string);
    procedure ResetPlacement(const ID:string);
    procedure OpenToolbarSettings;
    procedure ShowReceived(const ID:string);
    procedure OpenNewNote;
    procedure Toggle(const ID:string);
    procedure RequestHide(const ID:string);
    procedure PickImage(const ID:string);
    procedure PickFileLinks(const ID, Token: string);
    function Snapshot(const ID,Token:string):TEditorSnapshot;
    procedure Hide(const ID,Token:string);
    procedure Remove(const ID:string);
    procedure Apply(const ID:string);
    procedure PrepareDeleteEffect(const ID:string;Enabled:Boolean);
    function DeleteEffectActive(const ID:string):Boolean;
    procedure RequestContextAccess;
    procedure Drag(const ID:string);
    procedure Popup(const ID,Token:string;Expanded:Boolean;Toolbar:Boolean=False);
    procedure ToolbarPopupLayout(const ID:string;out Width,Offset:Integer);
    function PopupExpanded(const ID:string):Boolean;
    procedure Collapse(const ID,Token:string;Collapsed:Boolean;Height:Integer;CompactView:Integer=0);
    procedure FlushLayout(const ID:string);
    procedure Ready(const ID,Token:string);
    procedure QueueMail(const ID:string;const URL:string='');
    function TakeMail(const Mailbox:string):string;
    property Store:TStickyNotes read FStore;
  end;
implementation
uses uAgentText, uAppPaths, System.DateUtils,System.IOUtils,System.NetEncoding,System.Math,uDiagnostics,uAppInfo,
{$IFDEF MACOS}Macapi.Helpers,Macapi.ObjCRuntime,{$ENDIF}System.StrUtils;
{$IFDEF MACOS}var GDispatchers:TObjectList<TStickyDispatcher>;{$ENDIF}
const DISPATCH_STICKY=1024+189;
{$IFDEF MACOS}
function TStickyDispatcher.GetObjectiveCClass:PTypeInfo;
begin Result:=TypeInfo(IStickyDispatcher);end;
procedure TStickyDispatcher.tickStickyNotes(Timer:NSTimer);
begin if Owner<>nil then try Owner.Tick;except on E:Exception do TMNDiagnostics.Error('StickyPolicy',E.Message);end;end;
procedure TStickyDispatcher.processStickyCommands;
begin if Owner<>nil then Owner.ProcessCommands;end;
{$ENDIF}
constructor TStickyWindows.Create(const Root,BaseURL:string);
begin
  inherited Create;FHoverZones:=TDictionary<string,Integer>.Create;FManualReveals:=TDictionary<string,Boolean>.Create;FLock:=TObject.Create;FCommands:=TQueue<string>.Create;FWindows:=TObjectDictionary<string,TNoteEditorWindow>.Create([doOwnsValues]);
  FPopupLayouts:=TDictionary<string,TEditorSnapshot>.Create;FStore:=TStickyNotes.Create(Root);FBaseURL:=BaseURL;FContext:=TStickyContextMonitor.Create;
{$IF not Defined(MAILNOTES_HTTP_TEST) or Defined(MAILNOTES_EDITOR_UI_TEST)}FContext.Start;{$ENDIF}
{$IF not Defined(MAILNOTES_HTTP_TEST) or Defined(MAILNOTES_EDITOR_UI_TEST)}
{$IFDEF MSWINDOWS}FHandle:=AllocateHWnd(Dispatch);SetTimer(FHandle,151,1000,nil);{$ELSE}FDispatcher:=TStickyDispatcher.Create;FDispatcher.Owner:=Self;GDispatchers.Add(FDispatcher);FPolicyTimer:=TNSTimer.Wrap(TNSTimer.OCClass.scheduledTimerWithTimeInterval(1,FDispatcher.GetObjectID,sel_getUid('tickStickyNotes:'),nil,True));FPolicyTimer.retain;{$ENDIF}
{$ENDIF}
end;
destructor TStickyWindows.Destroy;
begin
{$IFDEF MACOS}if FPolicyTimer<>nil then begin FPolicyTimer.invalidate;FPolicyTimer.release;end;{$ELSE}if FHandle<>0 then KillTimer(FHandle,151);{$ENDIF}
  FContext.Free;
{$IFDEF MACOS}if FDispatcher<>nil then FDispatcher.Owner:=nil;{$ENDIF}
  for var ID in FWindows.Keys do if ID<>'manager' then try FlushLayout(ID);except end;
{$IFDEF MSWINDOWS}if FHandle<>0 then DeallocateHWnd(FHandle);{$ELSE}{ Pending Cocoa selectors retain their dispatcher until finalization. }{$ENDIF}
  FHoverZones.Free;FManualReveals.Free;FPopupLayouts.Free;FWindows.Free;FCommands.Free;FStore.Free;FLock.Free;inherited;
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
begin if (M.Msg=WM_TIMER) and (M.WParam=151) then begin try Tick;except on E:Exception do TMNDiagnostics.Error('StickyPolicy',E.Message);end;M.Result:=0;end else if M.Msg=DISPATCH_STICKY then begin ProcessCommands;M.Result:=0;end else M.Result:=DefWindowProc(FHandle,M.Msg,M.WParam,M.LParam);end;
{$ENDIF}
procedure TStickyWindows.ProcessCommands;
var C,ID:string;Window:TNoteEditorWindow;
begin
  TMonitor.Enter(FLock);
  try
    if FBackupRestorePaused then Exit;
    while FCommands.Count>0 do begin
      C:=FCommands.Dequeue;ID:=C.Substring(1);
      try
        if C[1]='Q' then begin
          // A snooze must save and hide an open editor, including a pinned note.
          if FWindows.TryGetValue(ID,Window) and (Window.Session.Snapshot.State='open') then Window.Session.RequestClose
          else FStore.Options(ID,'',-1,0);
        end
        else if C[1]='T' then begin
          var D:=FStore.Get(ID);
          try
            // Explicit invocation reveals waiting/off-Space/ghost notes.
            // Only a note already available here is toggled closed.
            if D.GetValue<Boolean>('ghost',False) or
              not D.GetValue<Boolean>('visible',False) or
              not FWindows.TryGetValue(ID,Window) or not Window.VisibleOnCurrentDesktop then RevealNative(ID)
            else begin
              FManualReveals.Remove(ID);
              if Window.Session.Snapshot.State='open' then Window.Session.RequestClose
              else FStore.Options(ID,'',-1,0);
            end;
          finally D.Free;end;
        end
        else if C[1]='I' then begin if FWindows.TryGetValue(ID,Window) then begin TMonitor.Exit(FLock);try Window.PickImage;finally TMonitor.Enter(FLock);end;end;end
        else if C[1] = 'F' then begin
          var Separator := ID.IndexOf(':');
          if (Separator > 0) and FWindows.TryGetValue(ID.Substring(0, Separator), Window) and
             (Window.Session.Snapshot.Token = ID.Substring(Separator + 1)) then begin
            TMonitor.Exit(FLock);
            try Window.PickFileLinks; finally TMonitor.Enter(FLock); end;
          end;
        end
        else if C[1]='N' then begin
          RevealNative(ID);if FWindows.TryGetValue(ID,Window) then Window.DrawAttention;
        end
        else if C[1]='X' then begin
          var Separator := ID.IndexOf(':');
          if Separator > 0 then Hide(ID.Substring(0, Separator), ID.Substring(Separator + 1));
        end
        else if C[1]='J' then OpenNative('manager', False, True, True)
        else if C[1]='S' then begin
          var Separator:=ID.IndexOf(':');
          var Source:=ID.Substring(0,Separator);
          var Target:=ID.Substring(Separator+1);
          var Stack:=FStore.StackView(Source);
          if Stack<>nil then try
            if (Stack.GetValue<string>('front')=Source) and (Target<>Source) then
              for var Member in Stack.GetValue<TJSONArray>('members') do
                if Member.GetValue<string>('id')=Target then begin RevealNative(Target);Break;end;
          finally Stack.Free;end;
        end
        else if C[1]='G' then begin
          var Notes:=FStore.List;
          try
            for var Note in Notes do begin
              var NoteID:=Note.GetValue<string>('id');
              if FWindows.TryGetValue(NoteID,Window) then begin
                if not Note.GetValue<Boolean>('stackFront',True) then Window.SetContextVisible(False);
              end else if Note.GetValue<Boolean>('visible',False) and Note.GetValue<Boolean>('stackFront',True) then
                OpenNative(NoteID,True,False);
            end;
          finally Notes.Free;end;
        end
        else if C[1]='O' then RevealNative(ID)
        else if C[1]='Z' then ResetPlacementNative(ID)
        else if C[1]='Y' then begin
          PopupNative(ID,False);
          FManualReveals.AddOrSetValue(ID,True);
          OpenNative(ID,True);
        end
        else if C[1]='R' then OpenNative(ID,True,False)
        else if C[1]='C' then begin
          var P:=ID.IndexOf(':');
          if P<3 then raise Exception.Create(RSStickyWindowsUngueltigesFensterkommando);
          CollapseNative(ID.Substring(P+1),ID[1]='1',StrToInt(ID.Substring(2,P-2)),StrToInt(ID[2]));
        end
        else if C[1]='V' then PopupNative(ID.Substring(2),ID[1]='1',ID[2]='1')
        else if C[1]='P' then FContext.RequestAccess
        else if (C[1]='E') or (C[1]='e') then begin if FWindows.TryGetValue(ID,Window) then Window.PrepareDeleteEffect(C[1]='E');end
        else if C[1]='B' then OfferStackDrop(ID)
        else if C[1]='b' then begin
          var Separator:=ID.IndexOf(':');
          if Separator>0 then OfferTabDetach(ID.Substring(0,Separator),ID.Substring(Separator+1));
        end
        else if C[1]='D' then begin
          if FWindows.TryGetValue(ID,Window) then begin
            if Window.ToolbarPopup then PopupNative(ID,False,True);
            Window.StartDrag;
          end;
        end
        else if C[1]='A' then begin if FWindows.TryGetValue(ID,Window) and (Window.Session.Snapshot.State='open') then OpenNative(ID);end
        else if FWindows.TryGetValue(ID,Window) then Window.Close;
      except on E:Exception do TMNDiagnostics.Error('StickyNotes',E.ClassName+': '+E.Message);end;
    end;
  finally TMonitor.Exit(FLock);end;
end;
function TStickyWindows.SwitchStackNative(const ID:string):Boolean;
var Previous:TNoteEditorWindow; Layout:TEditorSnapshot;
begin
  Result:=False;
  var Front:=FStore.ActivateStack(ID,'');
  if (Front='') or (Front=ID) or not FWindows.TryGetValue(Front,Previous) or
    (Previous.Session.Snapshot.State<>'open') then Exit;
  PopupNative(Front,False);
  Layout:=Previous.Session.Snapshot;
  Previous.SetContextVisible(False);
  if Layout.WindowWidth<=0 then Exit;

  var Doc:=FStore.Get(ID);
  try
    var Width:=Doc.GetValue<Integer>('width');
    var Height:=Doc.GetValue<Integer>('height');
    if Doc.GetValue<Boolean>('collapsed',False) then begin
      FStore.Collapse(ID,False,32,Doc.GetValue<Integer>('x'),Doc.GetValue<Integer>('y'),Width,Height,
        {$IFDEF MACOS}True{$ELSE}False{$ENDIF});
      Height:=Max(StickyMinHeight,Doc.GetValue<Integer>('expandedHeight',480));
      if Doc.GetValue<Integer>('compactView',0)>0 then
        Width:=Max(StickyMinWidth,Doc.GetValue<Integer>('expandedWidth',420));
    end;
    var Y:=Layout.WindowY;
{$IFDEF MACOS}
    Inc(Y,Layout.WindowHeight-Height);
{$ENDIF}
    FStore.Bounds(ID,Layout.WindowX,Y,Width,Height);
    Result:=True;
  finally Doc.Free;end;
end;

procedure TStickyWindows.RevealNative(const ID:string;Activate:Boolean);
var Switched:Boolean;
begin
  Switched:=False;
  if ID<>'manager' then begin
    Switched:=SwitchStackNative(ID);
    FStore.Options(ID,'',-1,1,-1,0);FManualReveals.AddOrSetValue(ID,True);
  end;
  OpenNative(ID,Switched,Activate);
end;
procedure TStickyWindows.ResetPlacementNative(const ID:string);
var Manager:TNoteEditorWindow; X,Y,Width,Height:Integer;
begin
  SwitchStackNative(ID);
  PopupNative(ID,False);
  FlushLayout(ID);
  X:=0;Y:=0;Width:=0;Height:=0;
  if FWindows.TryGetValue('manager',Manager) then Manager.DesktopWorkArea(X,Y,Width,Height);
  FStore.ResetPlacement(ID,X,Y,Width,Height);
  FManualReveals.AddOrSetValue(ID,True);
  OpenNative(ID,True);
end;

procedure TStickyWindows.OpenNative(const ID:string;StoredBounds:Boolean;Activate:Boolean;ToolbarSettings:Boolean);
var W:TNoteEditorWindow;D:TJSONObject;Token:string;
begin
  if (ID<>'manager') and not FStore.IsStackFront(ID) then Exit;
{$IFDEF MSWINDOWS}
  // A finished WebView2 can still report an aborted old navigation. Give
  // reopened notes a fresh host/session so that callback cannot invalidate it.
  if FWindows.TryGetValue(ID,W) and (W.Session.Snapshot.State<>'open') then FWindows.Remove(ID);
{$ENDIF}
  if not FWindows.TryGetValue(ID, W) then begin
    W := TNoteEditorWindow.Create;
    FWindows.Add(ID, W);
    if ID <> 'manager' then begin
      var StickyID := ID;
      W.OnPaperDrop := procedure begin Enqueue('B'+StickyID);end;
      W.OnPaperDrag := procedure(Moving:Boolean) begin TrackStackDrop(StickyID,Moving);end;
      W.OnTabDrop := procedure(Member:string) begin
        TMonitor.Enter(FLock);
        try OfferTabDetach(StickyID,Member);finally TMonitor.Exit(FLock);end;
      end;
      W.OnDiscard := procedure(SessionToken: string)
        begin
          if SessionToken <> '' then Enqueue('X' + StickyID + ':' + SessionToken);
        end;
      W.AddFileLinks := function(const Paths: TArray<string>): Integer
        begin Result := FStore.AddFileLinks(StickyID, Paths, TAppInfo.PlatformName); end;
    end;
  end;
  if ID='manager' then begin
    Token:=W.Session.BeginEdit('sticky-manager',RSStickyNotes,FBaseURL,1,0);
    var ManagerURL := FBaseURL+'sticky-manager.html?token='+TNetEncoding.URL.Encode(Token);
    if ToolbarSettings then ManagerURL := ManagerURL + '&settings=toolbar';
    W.Session.SetViewURL(ManagerURL);
    W.ConfigureDesktop(100,100,620,560,False,False);
    W.MoveToCurrentSpace;
  end else begin
    D:=FStore.Get(ID);
    try
      Token:=W.Session.BeginEdit(ID,D.GetValue<string>('title'),FBaseURL,1,0);
      W.Session.SetViewURL(FBaseURL+'editor.html?nativeEditor='+TNetEncoding.URL.Encode(Token)+'&sticky='+ID);
      // Preserve current live geometry when only changing options.
      var S:=W.Session.Snapshot;
      if (S.WindowWidth>0) and not StoredBounds then W.ConfigureDesktop(S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight,D.GetValue<Boolean>('topmost'),True,D.GetValue<Boolean>('collapsed',False),D.GetValue<Integer>('compactView',0))
      else W.ConfigureDesktop(D.GetValue<Integer>('x'),D.GetValue<Integer>('y'),D.GetValue<Integer>('width'),D.GetValue<Integer>('height'),D.GetValue<Boolean>('topmost'),True,D.GetValue<Boolean>('collapsed',False),D.GetValue<Integer>('compactView',0));
      W.SetDesktopPaperColor(D.GetValue<string>('color','white'));
      W.SetDesktopAppearance(D.GetValue<Integer>('opacity',100),D.GetValue<Boolean>('ghost',False));
    finally D.Free;end;
  end;
  if ID<>'manager' then begin
    var P:=FStore.Policy(ID);var Env:=FContext.Snapshot;
    try var Rule:=P.GetValue<TJSONObject>('context',nil);var Manual:=FManualReveals.ContainsKey(ID);W.SetContextAttached(not Manual and (Rule<>nil) and Rule.GetValue<Boolean>('enabled',False));W.SetContextVisible(Manual or Allows(P,Env));if Manual then W.MoveToCurrentSpace;finally Env.Free;P.Free;end;
  end;
  W.Show(Activate);
end;
function TStickyWindows.List(IncludeSources:Boolean):TJSONArray;
var Env:TJSONObject;Allowed:Boolean;
begin
  Result:=FStore.List(IncludeSources);Env:=FContext.Snapshot;
  TMonitor.Enter(FLock);
  try for var D in Result do begin
    var Policy:=D.GetValue<TJSONObject>('policy',nil);Allowed:=False;
    if Policy<>nil then try Allowed:=Allows(Policy,Env);except Allowed:=False;end;
    TStickyNotes.SetValue(D as TJSONObject,'displayed',TJSONBool.Create(D.GetValue<Boolean>('visible',False) and D.GetValue<Boolean>('stackFront',True) and (Allowed or FManualReveals.ContainsKey(D.GetValue<string>('id')))));
  end;finally TMonitor.Exit(FLock);Env.Free;end;
end;
{$IF Defined(MAILNOTES_STICKY_TEST)}
function TStickyWindows.TestImageFile(const ID,Path:string):Boolean;begin Result:=FWindows[ID].TestImageFile(Path);end;
function TStickyWindows.TestClipboardImage(const ID:string;const Data:TBytes):Boolean;begin Result:=FWindows[ID].TestClipboardImage(Data);end;
procedure TStickyWindows.TestContext(Value:TJSONObject);begin FContext.InjectForTest(Value);end;
procedure TStickyWindows.TestResize(const ID:string;Width,Height:Integer);
var S:TEditorSnapshot;
begin S:=FWindows[ID].Session.Snapshot;FWindows[ID].ApplyDesktopBounds(S.WindowX,S.WindowY,Width,Height,S.Topmost);end;
function TStickyWindows.TestContextSpaces(const ID:string):Boolean;begin Result:=FWindows[ID].TestContextSpaces;end;
function TStickyWindows.TestForeground(const ID:string):Boolean;begin Result:=FWindows[ID].TestForeground;end;
function TStickyWindows.TestVisible(const ID:string):Boolean;begin Result:=FWindows[ID].TestVisible;end;
{$ENDIF}
function TStickyWindows.ContextInfo(Inventory:Boolean):TJSONObject;
begin if Inventory then FContext.RequestInventory;Result:=FContext.Snapshot;end;
function TStickyWindows.Allows(Policy,Environment:TJSONObject):Boolean;
var Rule:TJSONObject;Sample:TDateTime;
begin
  Rule:=Policy.GetValue<TJSONObject>('context',nil);
  if (Rule=nil) or not Rule.GetValue<Boolean>('enabled',False) then Exit(True);
  if not TryISO8601ToDate(Environment.GetValue<string>('sampledAt',''),Sample,True) or
     (SecondsBetween(TTimeZone.Local.ToUniversalTime(Now),Sample)>10) then Exit(False);
  Result:=TStickyPolicy.Matches(Rule,Environment.GetValue<string>('activeApp',''),Environment.GetValue<string>('activeTitle',''),
    Environment.GetValue<TJSONArray>('windows',nil),Environment.GetValue<Boolean>('titleAccess',False),Environment.GetValue<string>('activePath',''),Environment.GetValue<string>('activeWindowId',''));
end;
procedure TStickyWindows.SetReminderTargetNotifier(const Value:TReminderTargetNotifier);
begin TMonitor.Enter(FLock);try FTargetNotify:=Value;finally TMonitor.Exit(FLock);end;end;
procedure TStickyWindows.SetReminderNotifier(const Value:TProc<Integer>);
begin TMonitor.Enter(FLock);try FNotify:=Value;finally TMonitor.Exit(FLock);end;end;
procedure TStickyWindows.Tick;
var Notes:TJSONArray;Env:TJSONObject;NeedTitles:Boolean;W:TNoteEditorWindow;Due:TArray<TStickyReminder>;
begin
  if FBackupRestorePaused then Exit;
  Notes:=FStore.List;Env:=FContext.Snapshot;
  try
    NeedTitles:=False;
    for var D in Notes do begin
      var Policy:=D.GetValue<TJSONObject>('policy',nil);if Policy=nil then Continue;
      var Rule:=Policy.GetValue<TJSONObject>('context',nil);
      if D.GetValue<Boolean>('visible',False) and (Rule<>nil) and Rule.GetValue<Boolean>('enabled',False) and ((Rule.GetValue<string>('titleContains','')<>'') or (Rule.GetValue<TJSONArray>('targets',nil)<>nil)) then NeedTitles:=True;
      TMonitor.Enter(FLock);
      try
        var ID:=D.GetValue<string>('id');var Allowed:=Allows(Policy,Env);
        // Resume attachment after its condition has matched once, or on close.
        if Allowed then FManualReveals.Remove(ID);
        var Manual:=FManualReveals.ContainsKey(ID);
        if FWindows.TryGetValue(ID,W) and (W.Session.Snapshot.State='open') then begin
          W.SetContextAttached(not Manual and (Rule<>nil) and Rule.GetValue<Boolean>('enabled',False));
          W.SetContextVisible(D.GetValue<Boolean>('stackFront',True) and (Manual or Allowed));
        end;
      finally TMonitor.Exit(FLock);end;
    end;
    FContext.ReadTitles(NeedTitles);
  finally Env.Free;Notes.Free;end;
  if not Assigned(FNotify) and not Assigned(FTargetNotify) then Exit;
  Due:=FStore.ClaimDue(DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True));if Length(Due)=0 then Exit;
  try
    if Assigned(FTargetNotify) then begin
      var Targets:TReminderTargets:=nil;
      for var R in Due do
        Targets:=Targets+[TReminderTarget.Create('sticky',R.ID,R.Title,R.DueUTC)];
      FTargetNotify(Targets);
    end else FNotify(Length(Due));
  except
    for var R in Due do FStore.RetryReminder(R.ID,R.DueUTC);raise;
  end;
  for var R in Due do begin
    FStore.Options(R.ID,'',-1,1);
    TMonitor.Enter(FLock);
    try
      if not FWindows.TryGetValue(R.ID,W) or (W.Session.Snapshot.State<>'open') or not FStore.IsStackFront(R.ID) then RevealNative(R.ID,False);
      if FWindows.TryGetValue(R.ID,W) then begin
        var Policy:=FStore.Policy(R.ID);
        try
          var Rule:=Policy.GetValue<TJSONObject>('context',nil);
          if (Rule=nil) or not Rule.GetValue<Boolean>('enabled',False) then begin
            W.MoveToCurrentSpace;W.Show(False);
          end;
        finally Policy.Free;end;
        W.DrawAttention;
      end;
    finally TMonitor.Exit(FLock);end;
  end;
end;
procedure TStickyWindows.OpenToolbarSettings;
begin
  Enqueue('J');
end;
procedure TStickyWindows.Open(const ID:string);
begin if ID<>'manager' then FStore.Options(ID,'',-1,1,-1,0);Enqueue('O'+ID);end;
procedure TStickyWindows.StackSelect(const ID,Target:string);
begin
  if (ID='manager') or (Target='') or (Target.Contains(':')) then raise EStickyConflict.Create('sticky_stack_invalid');
  Enqueue('S'+ID+':'+Target);
end;

procedure TStickyWindows.TrackStackDrop(const ID:string;Moving:Boolean);
var Window:TNoteEditorWindow;Target:string;SourceStacked:Boolean;
begin
  if not Moving then begin
    if FHoverSource<>ID then Exit;
    if FWindows.TryGetValue(FHoverTarget,Window) then Window.SetStackDragHint('');
    if FWindows.TryGetValue(ID,Window) then begin
      Window.SetStackDragHint('');
      Window.SetStackCursor(0,False);
    end;
    FHoverSource:='';FHoverTarget:='';FHoverZones.Clear;
    Exit;
  end;
  if FHoverSource<>ID then begin
    if FHoverSource<>'' then TrackStackDrop(FHoverSource,False);
    FHoverSource:=ID;
    FHoverCheck:=0;
    var Source:=FStore.StackView(ID);
    SourceStacked:=Source<>nil;
    Source.Free;
    for var Entry in FWindows do begin
      if (Entry.Key=ID) or (Entry.Key='manager') or not Entry.Value.VisibleOnCurrentDesktop then Continue;
      var Stack:=FStore.StackView(Entry.Key);
      try
        if SourceStacked and (Stack=nil) then Continue;
        var Zone:=0;
        if Stack<>nil then begin
          Zone:=1;
          if Stack.GetValue<Boolean>('fanned',False) then Zone:=2;
        end;
        FHoverZones.Add(Entry.Key,Zone);
      finally Stack.Free;end;
    end;
  end;
  if TThread.GetTickCount64-FHoverCheck<45 then Exit;
  FHoverCheck:=TThread.GetTickCount64;
  Target:='';
  for var Entry in FHoverZones do
    if FWindows.TryGetValue(Entry.Key,Window) and Window.CursorOnStackTarget(Entry.Value>0,Entry.Value=2) then begin
      Target:=Entry.Key;
      Break;
    end;
  if FWindows.TryGetValue(ID,Window) then begin
    if Target<>'' then Window.SetStackCursor(1,True) else Window.SetStackCursor(0,True);
  end;
  if Target=FHoverTarget then Exit;
  if FWindows.TryGetValue(ID,Window) then begin
    if Target<>'' then Window.SetStackDragHint('join-source')
    else Window.SetStackDragHint('');
  end;
  if FWindows.TryGetValue(FHoverTarget,Window) then Window.SetStackDragHint('');
  FHoverTarget:=Target;
  if FWindows.TryGetValue(Target,Window) then Window.SetStackDragHint('target');
end;

procedure TStickyWindows.OfferStackDrop(const ID:string);
begin
  FDropExpires:=0;
  var Source:=FStore.StackView(ID);
  var SourceCount:=1;
  try
    if Source<>nil then SourceCount:=Source.GetValue<TJSONArray>('members').Count;
  finally Source.Free;end;
  for var Entry in FWindows do begin
    if (Entry.Key=ID) or (Entry.Key='manager') or not Entry.Value.VisibleOnCurrentDesktop then Continue;
    var Target:=FStore.StackView(Entry.Key);
    try
      if (SourceCount>1) and (Target=nil) then Continue;
      var Fanned:=False;
      var TargetCount:=1;
      if Target<>nil then begin
        Fanned:=Target.GetValue<Boolean>('fanned',False);
        TargetCount:=Target.GetValue<TJSONArray>('members').Count;
      end;
      if Entry.Value.CursorOnStackTarget(Target<>nil,Fanned) then begin
        FDropSource:=ID;
        FDropTarget:=Entry.Key;
        FDropSourceCount:=SourceCount;
        FDropTargetCount:=TargetCount;
        FDropDetach:=False;
        FDropAwaitSave:=False;
        Entry.Value.Show(True);
        Inc(FDropRevision);
        FDropExpires:=IncSecond(Now,45);
        Exit;
      end;
    finally Target.Free;end;
  end;
end;

procedure TStickyWindows.OfferTabDetach(const ID,Member:string);
var Window:TNoteEditorWindow;
begin
  if not FWindows.TryGetValue(ID,Window) then Exit;
  var Stack:=FStore.StackView(ID);
  if Stack=nil then Exit;
  try
    if (Stack.GetValue<string>('front')<>ID) or
      (FDropDetach and (FDropSource=ID) and (FDropTarget=Member) and (Now<FDropExpires)) then Exit;
    for var Tab in Stack.GetValue<TJSONArray>('members') do
      if Tab.GetValue<string>('id')=Member then begin
        FDropSource:=ID;
        FDropTarget:=Member;
        FDropPosition:=TNoteEditorWindow.CursorDropPosition;
        FDropDetach:=True;
        FDropAwaitSave:=False;
        Inc(FDropRevision);
        FDropExpires:=IncSecond(Now,45);
        Exit;
      end;
  finally Stack.Free;end;
end;

procedure TStickyWindows.StackDropState(const ID:string;Response:TJSONObject);
begin
  TMonitor.Enter(FLock);
  try
    if Now>=FDropExpires then Exit;
    if FDropAwaitSave then begin
      if ID=FDropSource then Response.AddPair('stackDropSave',TJSONNumber.Create(FDropRevision));
      Exit;
    end;
    var Host:=FDropTarget;
    var Related:=FDropSource;
    if FDropDetach then begin Host:=FDropSource;Related:=FDropTarget;end;
    if ID<>Host then Exit;
    var Note:=FStore.Get(Related);
    try
      Response.AddPair('stackDrop',TJSONObject.Create.AddPair('revision',TJSONNumber.Create(FDropRevision))
        .AddPair('title',Note.GetValue<string>('title','')).AddPair('detach',TJSONBool.Create(FDropDetach))
        .AddPair('skipConfirmation',TJSONBool.Create(TAppPaths.SkipStackConfirmation(FDropDetach)))
        .AddPair('sourceCount',TJSONNumber.Create(FDropSourceCount)).AddPair('targetCount',TJSONNumber.Create(FDropTargetCount)));
    finally Note.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyWindows.ResolveStackDrop(const ID:string;Revision:Integer;Accept,SkipConfirmation:Boolean);
begin
  TMonitor.Enter(FLock);
  try
    var Host:=FDropTarget;
    if FDropDetach then Host:=FDropSource;
    if (Host<>ID) or (FDropRevision<>Revision) or (Now>=FDropExpires) or FDropAwaitSave then
      raise EStickyConflict.Create('sticky_stack_invalid');
    if Accept and SkipConfirmation then TAppPaths.SetSkipStackConfirmation(FDropDetach,True);
    if Accept and not FDropDetach then begin
      FDropAwaitSave:=True;
      FDropExpires:=IncSecond(Now,15);
      Exit;
    end;
    FDropExpires:=0;
    if Accept then DetachStackTab(ID,FDropTarget,True);
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyWindows.CompleteStackDrop(const ID:string;Revision:Integer;Saved:Boolean);
begin
  TMonitor.Enter(FLock);
  try
    if not FDropAwaitSave or (ID<>FDropSource) or (Revision<>FDropRevision) or (Now>=FDropExpires) then
      raise EStickyConflict.Create('sticky_stack_invalid');
    FDropExpires:=0;
    FDropAwaitSave:=False;
    if Saved then FStore.DropIntoStack(FDropTarget,ID,FDropTargetCount,FDropSourceCount);
  finally TMonitor.Exit(FLock);end;
  if Saved then Enqueue('G');
end;

procedure TStickyWindows.RequestTabDetach(const ID,Member:string);
begin
  if (ID='manager') or (Length(Member)<>36) or Member.Contains(':') then raise EStickyConflict.Create('sticky_stack_invalid');
{$IFDEF MSWINDOWS}
  TMonitor.Enter(FLock);
  try OfferTabDetach(ID,Member);finally TMonitor.Exit(FLock);end;
{$ELSE}
  Enqueue('b'+ID+':'+Member);
{$ENDIF}
end;

procedure TStickyWindows.DetachStackTab(const Front,Member:string;AtDrop:Boolean);
begin
  FStore.DetachStackMember(Front,Member);
  if AtDrop and (FDropPosition.WorkWidth>0) and (FDropPosition.WorkHeight>0) then begin
    FStore.ResetPlacement(Member,FDropPosition.WorkX,FDropPosition.WorkY,
      FDropPosition.WorkWidth,FDropPosition.WorkHeight,True,FDropPosition.X,FDropPosition.Y);
    Enqueue('Y'+Member);
  end else ResetPlacement(Member);
  Enqueue('G');
end;

procedure TStickyWindows.StackMembership(const IDs:TArray<string>;Join:Boolean);
begin
  FStore.ChangeStacks(IDs,Join);
  Enqueue('G');
end;

procedure TStickyWindows.ResetPlacement(const ID:string);
begin
  FStore.Get(ID).Free;
  Enqueue('Z'+ID);
end;

procedure TStickyWindows.ShowReceived(const ID:string);
begin
  if ID='manager' then raise EStickyConflict.Create(RSStickyWindowsUngueltigeHaftnotiz);
  FStore.Options(ID,'',-1,1,-1,0);Enqueue('N'+ID);
end;
procedure TStickyWindows.OpenNewNote;
begin
  Enqueue('O' + FStore.CreateBlank);
end;

procedure TStickyWindows.PickImage(const ID:string);
begin if ID='manager' then raise EStickyConflict.Create(RSStickyWindowsUngueltigeHaftnotiz);Enqueue('I'+ID);end;
procedure TStickyWindows.PickFileLinks(const ID, Token: string);
begin
  if ID = 'manager' then raise EStickyConflict.Create(RSStickyWindowsUngultigeHaftnotiz);
  Enqueue('F' + ID + ':' + Token);
end;

procedure TStickyWindows.RequestHide(const ID:string);
begin if ID='manager' then raise EStickyConflict.Create(RSStickyWindowsUngueltigeHaftnotiz);Enqueue('Q'+ID);end;
procedure TStickyWindows.Toggle(const ID:string);
begin if ID='manager' then raise EStickyConflict.Create(RSStickyWindowsUngueltigeHaftnotiz);Enqueue('T'+ID);end;
procedure TStickyWindows.Popup(const ID,Token:string;Expanded:Boolean;Toolbar:Boolean);
begin
  if (ID='manager') or (Snapshot(ID,Token).State<>'open') then raise EStickyConflict.Create(RSStickyWindowsDasHaftnotizfensterIstGeschlossen);
  Enqueue('V'+IntToStr(Ord(Expanded))+IntToStr(Ord(Toolbar))+ID);
end;
function TStickyWindows.PopupExpanded(const ID:string):Boolean;
var W:TNoteEditorWindow;
begin
  TMonitor.Enter(FLock);
  try Result:=FPopupLayouts.ContainsKey(ID) and FWindows.TryGetValue(ID,W) and not W.ToolbarPopup;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyWindows.ToolbarPopupLayout(const ID:string;out Width,Offset:Integer);
var W:TNoteEditorWindow; S:TEditorSnapshot;
begin
  Width:=0;Offset:=0;
  TMonitor.Enter(FLock);
  try
    if FWindows.TryGetValue(ID,W) and W.ToolbarPopup and FPopupLayouts.TryGetValue(ID,S) then begin
      Width:=S.WindowWidth;
      Offset:=Max(0,S.WindowX-W.Session.Snapshot.WindowX);
    end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyWindows.PopupNative(const ID:string;Expanded:Boolean;Toolbar:Boolean);
const ToolbarHeight=32;
var W:TNoteEditorWindow;S:TEditorSnapshot;Width,Height,X,Y,WorkX,WorkY,WorkWidth,WorkHeight:Integer;
begin
  if not FWindows.TryGetValue(ID,W) then Exit;if W.Session.Snapshot.State<>'open' then Exit;
  if Expanded then begin
    if FPopupLayouts.TryGetValue(ID,S) then begin
      if Toolbar or not W.ToolbarPopup then Exit;
    end else begin
      S:=W.Session.Snapshot;
      FPopupLayouts.Add(ID,S);
    end;
    X:=S.WindowX;Y:=S.WindowY;
    if Toolbar then begin
      Width:=Max(S.WindowWidth,340);Height:=S.WindowHeight+ToolbarHeight;
      W.DesktopWorkArea(WorkX,WorkY,WorkWidth,WorkHeight);
      X:=Max(WorkX,Min(X,WorkX+WorkWidth-Width));
{$IFDEF MACOS}
      Y:=Min(Y,WorkY+WorkHeight-Height);
{$ELSE}
      Y:=Max(WorkY,Y-ToolbarHeight);
{$ENDIF}
      W.ApplyDesktopBounds(X,Y,Width,Height,S.Topmost,True);
      Exit;
    end;
    Width:=Max(S.WindowWidth,360);Height:=Max(S.WindowHeight,420);
{$IFDEF MACOS}Y:=Y+S.WindowHeight-Height;{$ENDIF}
    W.ApplyDesktopBounds(S.WindowX,Y,Width,Height,S.Topmost);
  end else begin
    if Toolbar and not W.ToolbarPopup then Exit;
    if not FPopupLayouts.TryGetValue(ID,S) then Exit;FPopupLayouts.Remove(ID);
    W.ApplyDesktopBounds(S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight,S.Topmost);
  end;
end;
procedure TStickyWindows.Collapse(const ID,Token:string;Collapsed:Boolean;Height,CompactView:Integer);
begin
  if Snapshot(ID,Token).State<>'open' then raise EStickyConflict.Create(RSStickyWindowsDasFensterIstGeschlossen);
  if (ID='manager') or (Height<32) or (Height>120) or (CompactView<0) or (CompactView>3) or ((CompactView>0) and not Collapsed) then raise Exception.Create(RSStickyWindowsUngueltigeHaftnotizgroesse);
  Enqueue('C'+IntToStr(Ord(Collapsed))+IntToStr(CompactView)+IntToStr(Height)+':'+ID);
end;
procedure TStickyWindows.CollapseNative(const ID:string;Collapsed:Boolean;Height,CompactView:Integer);
var W:TNoteEditorWindow;S:TEditorSnapshot;
begin
  if not FWindows.TryGetValue(ID,W) then Exit;PopupNative(ID,False);S:=W.Session.Snapshot;if S.State<>'open' then Exit;
  FlushLayout(ID);
  FStore.Collapse(ID,Collapsed,Height,S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight,{$IFDEF MACOS}True{$ELSE}False{$ENDIF},CompactView);
  OpenNative(ID,True);
end;
procedure TStickyWindows.RequestContextAccess;
begin Enqueue('P');end;
procedure TStickyWindows.Drag(const ID:string);
begin Enqueue('D'+ID);end;
procedure TStickyWindows.PrepareDeleteEffect(const ID:string;Enabled:Boolean);
begin if Enabled then Enqueue('E'+ID) else Enqueue('e'+ID);end;
function TStickyWindows.DeleteEffectActive(const ID:string):Boolean;
var W:TNoteEditorWindow;
begin TMonitor.Enter(FLock);try Result:=FWindows.TryGetValue(ID,W) and W.DeleteEffect;finally TMonitor.Exit(FLock);end;end;
procedure TStickyWindows.Apply(const ID:string);
begin Enqueue('A'+ID);end;
{$IF Defined(MAILNOTES_STICKY_TEST)}
function TStickyWindows.TestAppearance(const ID:string;Opacity:Integer;Ghost:Boolean):Boolean;
begin Result:=FWindows[ID].TestAppearance(Opacity,Ghost);end;
function TStickyWindows.TestFrame(const ID:string):Boolean;
begin Result:=FWindows[ID].TestWindowFrame;end;
procedure TStickyWindows.TestCapture(const ID,FileName:string);
begin if FileName='' then FWindows[ID].Session.RequestClose else FWindows[ID].CapturePreview(FileName);end;
function TStickyWindows.TestSnapshot(const ID:string):TEditorSnapshot;
begin TMonitor.Enter(FLock);try Result:=FWindows[ID].Session.Snapshot;finally TMonitor.Exit(FLock);end;end;
{$ENDIF}
procedure TStickyWindows.FlushAllLayouts;
var IDs:TArray<string>;
begin
  TMonitor.Enter(FLock);try IDs:=FWindows.Keys.ToArray;finally TMonitor.Exit(FLock);end;
  for var ID in IDs do FlushLayout(ID);
end;
procedure TStickyWindows.BeginBackupRestore;
begin
  TMonitor.Enter(FLock);
  try
    for var W in FWindows.Values do if W.BlocksBackupRestore then
      raise EStickyConflict.Create(AgentText('Bitte schließen Sie vor der Wiederherstellung alle MailNotes-Editoren und Haftnotizen.')+sLineBreak+sLineBreak+W.Session.Snapshot.Subject);
    FBackupRestorePaused:=True;
  finally TMonitor.Exit(FLock);end;
end;
procedure TStickyWindows.EndBackupRestore(Reload:Boolean);
begin
  TMonitor.Enter(FLock);
  try
    if Reload then begin FCommands.Clear;FManualReveals.Clear;FPopupLayouts.Clear;FWindows.Clear;end;
    FBackupRestorePaused:=False;
  finally TMonitor.Exit(FLock);end;
  if Reload then Restore;
end;
procedure TStickyWindows.Restore;
var A:TJSONArray;
begin
  A:=FStore.List;try for var D in A do if D.GetValue<Boolean>('visible') and D.GetValue<Boolean>('stackFront',True) then Enqueue('R'+D.GetValue<string>('id'));finally A.Free;end;
end;
function TStickyWindows.Snapshot(const ID,Token:string):TEditorSnapshot;
var W:TNoteEditorWindow;
begin
  TMonitor.Enter(FLock);try
    if not FWindows.TryGetValue(ID,W) then raise EStickyConflict.Create(RSStickyWindowsDasHaftnotizfensterIstNichtMehrGeoeffnet);
    try Result:=W.Session.Snapshot(Token);except raise EStickyConflict.Create(RSStickyWindowsHaftnotizSitzungUngueltig);end;
    if (Token='') or (Token<>Result.Token) then raise EStickyConflict.Create(RSStickyWindowsHaftnotizSitzungUngueltig);
  finally TMonitor.Exit(FLock);end;
end;
procedure TStickyWindows.FlushLayout(const ID:string);
var W:TNoteEditorWindow;S:TEditorSnapshot;
begin
  TMonitor.Enter(FLock);try if not FWindows.TryGetValue(ID,W) then Exit;if W.Session.Snapshot.State<>'open' then Exit;if not FPopupLayouts.TryGetValue(ID,S) then S:=W.Session.Snapshot;finally TMonitor.Exit(FLock);end;
  if (ID<>'manager') and (S.WindowWidth>0) then FStore.Bounds(ID,S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight);
end;
procedure TStickyWindows.Hide(const ID,Token:string);
var W:TNoteEditorWindow;
begin
  Snapshot(ID,Token);FlushLayout(ID);TMonitor.Enter(FLock);try FManualReveals.Remove(ID);finally TMonitor.Exit(FLock);end;if ID<>'manager' then begin FStore.AutoLock(ID);FStore.Options(ID,'',-1,0);end;
  TMonitor.Enter(FLock);try W:=FWindows[ID];W.Session.Close(Token);FPopupLayouts.Remove(ID);finally TMonitor.Exit(FLock);end;
  Enqueue('H'+ID);
end;
procedure TStickyWindows.Remove(const ID:string);
var W:TNoteEditorWindow;S:TEditorSnapshot; Successor:string;
begin
  var Stack:=FStore.StackView(ID);
  try
    if (Stack<>nil) and (Stack.GetValue<string>('front')=ID) then begin
      var Doc:=FStore.Get(ID);
      try
        if Doc.GetValue<Boolean>('visible',False) then
          for var Member in Stack.GetValue<TJSONArray>('members') do begin
            var MemberID:=Member.GetValue<string>('id');
            if MemberID<>ID then begin Successor:=MemberID;Break;end;
          end;
      finally Doc.Free;end;
    end;
  finally Stack.Free;end;
  FStore.Delete(ID);
  if Successor<>'' then begin
    try FStore.Options(Successor,'',-1,1);except on E:Exception do TMNDiagnostics.Error('StickyNotes',E.Message);end;
  end;
  TMonitor.Enter(FLock);try FManualReveals.Remove(ID);finally TMonitor.Exit(FLock);end;
  TMonitor.Enter(FLock);try FPopupLayouts.Remove(ID);if FWindows.TryGetValue(ID,W) then begin S:=W.Session.Snapshot;W.Session.Close(S.Token);end;finally TMonitor.Exit(FLock);end;
  Enqueue('H'+ID);
  Enqueue('G');
end;
procedure TStickyWindows.Ready(const ID,Token:string);
begin Snapshot(ID,Token);TMonitor.Enter(FLock);try FWindows[ID].Session.MarkReady(Token);finally TMonitor.Exit(FLock);end;end;
procedure TStickyWindows.QueueMail(const ID:string;const URL:string);
var D:TJSONObject;
begin
  if (URL<>'') and (not StartsText('mailnotes:',URL) or (Length(URL)>4096)) then raise Exception.Create(RSStickyWindowsUngueltigerMailLink);
  D:=FStore.Get(ID);try
    if (URL = '') and (D.GetValue<string>('sourceMailId', '') = '') then
      raise Exception.Create(RSStickyWindowsDieseHaftnotizHatKeineUrsprungsmail);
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
