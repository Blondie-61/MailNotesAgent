unit uStickyContext;
interface
uses System.Classes,System.SysUtils,System.SyncObjs,System.JSON,System.Generics.Collections;
type
  TStickyObservedWindow=record Handle:NativeUInt;PID:Cardinal;Key:string;Seen:Boolean;end;
  TStickyContextMonitor=class(TThread)
  private
    {$IF Defined(MAILNOTES_STICKY_TEST)}FTestOverride:Boolean;{$ENDIF}
    FLock:TObject;FStop:TEvent;FJSON:string;FReadTitles,FAskAccess:Boolean;FInventoryUntil:UInt64;
    FLastApp:string;FLastWindow:NativeUInt;FObserved:TList<TStickyObservedWindow>;
    FApps,FWindows:TJSONArray;FActiveApp,FActiveTitle,FActivePath,FActiveWindowID:string;
    function WindowKey(W:NativeUInt;PID:Cardinal):string;
    procedure PruneWindows;
    procedure Capture;
    {$IFDEF MSWINDOWS}procedure AddWindow(W:NativeUInt);procedure ReadExplorerPaths;{$ENDIF}
  protected procedure Execute;override;
  public
    constructor Create;
    destructor Destroy;override;
    {$IF Defined(MAILNOTES_STICKY_TEST)}procedure InjectForTest(Value:TJSONObject);{$ENDIF}
    function Snapshot:TJSONObject;
    procedure ReadTitles(Enabled:Boolean);
    procedure RequestInventory;
    procedure RequestAccess;
    class function QueryAccessibility(Prompt:Boolean):Boolean;static;
  end;
implementation
uses System.DateUtils,uDiagnostics,
{$IFDEF MSWINDOWS}Winapi.Windows,Winapi.ActiveX,System.Win.ComObj,System.Variants,System.IOUtils{$ELSE}
 Macapi.Foundation,Macapi.AppKit,Macapi.Helpers,Macapi.ObjectiveC,Macapi.CoreFoundation,Posix.Unistd{$ENDIF};
{$IFDEF MACOS}
const AXLib='/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices';
function AXIsProcessTrusted:Boolean;cdecl;external AXLib;
function AXIsProcessTrustedWithOptions(Options:CFDictionaryRef):Boolean;cdecl;external AXLib;
function AXUIElementCreateApplication(PID:Integer):Pointer;cdecl;external AXLib;
function AXUIElementCopyAttributeValue(E:Pointer;A:CFStringRef;var V:CFTypeRef):Integer;cdecl;external AXLib;
function AXUIElementSetMessagingTimeout(E:Pointer;Seconds:Single):Integer;cdecl;external AXLib;
type
 IStickyWorkspace=interface(NSWorkspace)
  ['{8BCE82AE-9254-4FD4-AE54-411A20669B27}']
  [MethodName('frontmostApplication')]function activeApplication:NSRunningApplication;cdecl;
 end;
 TStickyWorkspace=class(TOCGenericImport<NSWorkspaceClass,IStickyWorkspace>) end;
function NSValue(S:NSString):string;begin if S=nil then Result:='' else Result:=NSStrToStr(S);end;
function AppID(A:NSRunningApplication):string;
begin Result:=NSValue(A.bundleIdentifier);if (Result='') and (A.executableURL<>nil) then Result:=NSValue(A.executableURL.path);end;
function AXCopy(E:Pointer;const Attribute:string):Pointer;
var S:NSString;V:CFTypeRef;
begin V:=nil;S:=StrToNSStr(Attribute);if AXUIElementCopyAttributeValue(E,(S as ILocalObject).GetObjectID,V)=0 then Result:=V else Result:=nil;end;
function WindowTitle(E:Pointer):string;
var V:Pointer;
begin Result:='';V:=AXCopy(E,'AXTitle');if V=nil then Exit;
 try if CFGetTypeID(V)=CFStringGetTypeID then Result:=NSValue(TNSString.Wrap(V));finally CFRelease(V);end;
end;
function WindowPath(E:Pointer):string;
var V:Pointer;URL:NSURL;Text:string;
begin
 Result:='';
 for var Attribute in ['AXDocument','AXURL'] do begin
  V:=AXCopy(E,Attribute);if V=nil then Continue;
  try
   URL:=nil;
   if CFGetTypeID(V)=CFStringGetTypeID then begin Text:=NSValue(TNSString.Wrap(V));URL:=TNSURL.Wrap(TNSURL.OCClass.URLWithString(StrToNSStr(Text)));end
   else if CFGetTypeID(V)=CFURLGetTypeID then URL:=TNSURL.Wrap(V);
   if (URL<>nil) and URL.isFileURL then Result:=NSValue(URL.path);
  finally CFRelease(V);end;
  if Result<>'' then Exit;
 end;
end;
{$ELSE}
function StickyShellWindow:HWND;stdcall;external 'user32.dll' name 'GetShellWindow';
function StickyProcessImageName(Process:THandle;Flags:DWORD;Name:PWideChar;var Size:DWORD):BOOL;stdcall;external 'kernel32.dll' name 'QueryFullProcessImageNameW';
function Executable(PID:Cardinal):string;
var H:THandle;L:DWORD;
begin Result:='';H:=OpenProcess($1000,False,PID);if H=0 then Exit;
 try L:=32768;SetLength(Result,L);if StickyProcessImageName(H,0,PChar(Result),L) then SetLength(Result,L) else Result:='';finally CloseHandle(H);end;
end;
function CollectWindow(H:HWND;P:LPARAM):BOOL;stdcall;
begin try TStickyContextMonitor(P).AddWindow(H);except end;Result:=True;end;
procedure TStickyContextMonitor.AddWindow(W:NativeUInt);
var PID:DWORD;Name,Title,ClassName,Key:string;Count:Integer;Known:Boolean;Bounds:TRect;
begin
 if not IsWindowVisible(W) or (W=StickyShellWindow) then Exit;GetWindowThreadProcessId(W,PID);if PID=GetCurrentProcessId then Exit;
 if (GetWindowLongPtr(W,GWL_EXSTYLE) and WS_EX_TOOLWINDOW)<>0 then Exit;
 if not GetWindowRect(W,Bounds) or (Bounds.Right<=Bounds.Left) or (Bounds.Bottom<=Bounds.Top) then Exit;
 SetLength(ClassName,256);SetLength(ClassName,GetClassName(W,PChar(ClassName),256));
 if SameText(ClassName,'Shell_TrayWnd') or SameText(ClassName,'Shell_SecondaryTrayWnd') or SameText(ClassName,'WorkerW') then Exit;
 Count:=GetWindowTextLength(W);SetLength(Title,Count+1);SetLength(Title,GetWindowText(W,PChar(Title),Count+1));
 Name:=Executable(PID);if Name='' then Exit;Key:=WindowKey(W,PID);
 Known:=False;for var A in FApps do if SameText(A.GetValue<string>('id'),Name) then begin Known:=True;Break;end;
 if not Known then FApps.AddElement(TJSONObject.Create.AddPair('id',Name).AddPair('name',TPath.GetFileNameWithoutExtension(Name)));
 FWindows.AddElement(TJSONObject.Create.AddPair('appId',Name).AddPair('title',Title).AddPair('path','').AddPair('windowId',Key));
 if W=FLastWindow then begin FActiveApp:=Name;FActiveTitle:=Title;FActiveWindowID:=Key;end;
end;
procedure TStickyContextMonitor.ReadExplorerPaths;
var Shell,Items,Item:OleVariant;H:HWND;Path,Key:string;PID:DWORD;
begin
 // Explorer exposes the current folder directly; no title guessing or file enumeration.
 Shell:=Unassigned;Items:=Unassigned;Item:=Unassigned;
 try
  Shell:=CreateOleObject('Shell.Application');Items:=Shell.Windows;
  for var I:=0 to Integer(Items.Count)-1 do begin
   if Terminated then Break;
   try
    Item:=Items.Item(I);H:=NativeUInt(Item.HWND);GetWindowThreadProcessId(H,PID);
    if not SameText(ExtractFileName(Executable(PID)),'explorer.exe') then Continue;
    Path:=VarToStr(Item.Document.Folder.Self.Path);
    if not TPath.IsPathRooted(Path) then Continue;
    Key:=WindowKey(H,PID);
    for var W in FWindows do if W.GetValue<string>('windowId','')=Key then begin
     var Old:=(W as TJSONObject).RemovePair('path');Old.Free;(W as TJSONObject).AddPair('path',Path);Break;
    end;
    if H=FLastWindow then FActivePath:=Path;
   except { An Explorer tab may close while enumerating it. }end;
  end;
 except on E:Exception do TMNDiagnostics.Write(2,'StickyContext','Ordnerpfade nicht verfuegbar: '+E.Message);end;
 Item:=Unassigned;Items:=Unassigned;Shell:=Unassigned;
end;
{$ENDIF}
constructor TStickyContextMonitor.Create;
begin inherited Create(True);FreeOnTerminate:=False;FLock:=TObject.Create;FStop:=TEvent.Create(nil,True,False,'');FObserved:=TList<TStickyObservedWindow>.Create;
 FJSON:='{"apps":[],"windows":[],"activeApp":"","activeTitle":"","activePath":"","activeWindowId":"","windowsReady":false,"titleAccess":'+{$IFDEF MSWINDOWS}'true'{$ELSE}'false'{$ENDIF}+'}';end;
destructor TStickyContextMonitor.Destroy;
begin
 Terminate;FStop.SetEvent;if Suspended then Start;WaitFor;
 {$IFDEF MACOS}if FLastWindow<>0 then CFRelease(Pointer(FLastWindow));for var W in FObserved do CFRelease(Pointer(W.Handle));{$ENDIF}
 FObserved.Free;FStop.Free;FLock.Free;inherited;
end;
function TStickyContextMonitor.WindowKey(W:NativeUInt;PID:Cardinal):string;
var Entry:TStickyObservedWindow;Same:Boolean;
begin
 for var I:=0 to FObserved.Count-1 do begin
  Entry:=FObserved[I];Same:=Entry.PID=PID;
  if Same then {$IFDEF MACOS}Same:=CFEqual(Pointer(Entry.Handle),Pointer(W)){$ELSE}Same:=Entry.Handle=W{$ENDIF};
  if Same then begin Entry.Seen:=True;FObserved[I]:=Entry;Exit(Entry.Key);end;
 end;
 Entry.Handle:=W;Entry.PID:=PID;Entry.Key:=TGUID.NewGuid.ToString;Entry.Seen:=True;
 {$IFDEF MACOS}CFRetain(Pointer(W));{$ENDIF}FObserved.Add(Entry);Result:=Entry.Key;
end;
procedure TStickyContextMonitor.PruneWindows;
begin
 for var I:=FObserved.Count-1 downto 0 do if not FObserved[I].Seen then begin
  {$IFDEF MACOS}CFRelease(Pointer(FObserved[I].Handle));{$ENDIF}FObserved.Delete(I);
 end;
end;
{$IF Defined(MAILNOTES_STICKY_TEST)}
procedure TStickyContextMonitor.InjectForTest(Value:TJSONObject);
begin TMonitor.Enter(FLock);try FTestOverride:=True;FJSON:=Value.ToJSON;finally TMonitor.Exit(FLock);end;end;
{$ENDIF}
function TStickyContextMonitor.Snapshot:TJSONObject;
begin TMonitor.Enter(FLock);try Result:=TJSONObject.ParseJSONValue(FJSON) as TJSONObject;finally TMonitor.Exit(FLock);end;end;
procedure TStickyContextMonitor.ReadTitles(Enabled:Boolean);
begin TMonitor.Enter(FLock);try FReadTitles:=Enabled;finally TMonitor.Exit(FLock);end;end;
procedure TStickyContextMonitor.RequestInventory;
begin TMonitor.Enter(FLock);try FInventoryUntil:=TThread.GetTickCount64+20000;finally TMonitor.Exit(FLock);end;end;
procedure TStickyContextMonitor.RequestAccess;
begin TMonitor.Enter(FLock);try FAskAccess:=True;finally TMonitor.Exit(FLock);end;end;
class function TStickyContextMonitor.QueryAccessibility(Prompt:Boolean):Boolean;
{$IFDEF MACOS}var Pool:NSAutoreleasePool;Key:NSString;Options:NSDictionary;{$ENDIF}
begin
{$IFDEF MACOS}
  Pool:=TNSAutoreleasePool.Create;
  try
    Key:=StrToNSStr('AXTrustedCheckOptionPrompt');
    // NSDictionary expects Objective-C object pointers, not Delphi interface pointers.
    Options:=TNSDictionary.Wrap(TNSDictionary.OCClass.dictionaryWithObject(TNSNumber.OCClass.numberWithBool(Prompt),(Key as ILocalObject).GetObjectID));
    Result:=AXIsProcessTrustedWithOptions((Options as ILocalObject).GetObjectID);
  finally Pool.release;end;
{$ELSE}Result:=True;{$ENDIF}
end;
procedure TStickyContextMonitor.Execute;
{$IFDEF MSWINDOWS}var COMResult:HResult;{$ENDIF}
begin
 if Terminated then Exit;
 {$IFDEF MSWINDOWS}COMResult:=CoInitializeEx(nil,COINIT_APARTMENTTHREADED);{$ENDIF}
 try
  repeat
   try Capture;except on E:Exception do TMNDiagnostics.Write(2,'StickyContext',E.Message);end;
  until Terminated or (FStop.WaitFor(750)=wrSignaled);
 finally {$IFDEF MSWINDOWS}if Succeeded(COMResult) then CoUninitialize;{$ENDIF}end;
end;
procedure TStickyContextMonitor.Capture;
var NeedTitles,Ask,Access:Boolean;State:TJSONObject;Entry:TStickyObservedWindow;
{$IFDEF MSWINDOWS}var H:HWND;PID:DWORD;
{$ELSE}var Pool:NSAutoreleasePool;Workspace:NSWorkspace;Active,App:NSRunningApplication;Apps:NSArray;ID,Title,Path,Key:string;AX,Window,Windows:Pointer;{$ENDIF}
begin
 {$IF Defined(MAILNOTES_STICKY_TEST)}TMonitor.Enter(FLock);try if FTestOverride then Exit;finally TMonitor.Exit(FLock);end;{$ENDIF}
 TMonitor.Enter(FLock);try NeedTitles:=FReadTitles or (TThread.GetTickCount64<FInventoryUntil);Ask:=FAskAccess;FAskAccess:=False;finally TMonitor.Exit(FLock);end;
 FApps:=TJSONArray.Create;FWindows:=TJSONArray.Create;State:=nil;
 {$IFDEF MACOS}Pool:=TNSAutoreleasePool.Create;{$ENDIF}
 try
  FActiveApp:='';FActiveTitle:='';FActivePath:='';FActiveWindowID:='';
  for var I:=0 to FObserved.Count-1 do begin Entry:=FObserved[I];Entry.Seen:=False;FObserved[I]:=Entry;end;
{$IFDEF MSWINDOWS}
  Access:=True;H:=GetForegroundWindow;GetWindowThreadProcessId(H,PID);
  if PID<>GetCurrentProcessId then FLastWindow:=H;
  EnumWindows(@CollectWindow,LPARAM(Self));
  if NeedTitles then ReadExplorerPaths;
{$ELSE}
  if Ask then QueryAccessibility(True);
  Access:=AXIsProcessTrusted;
  Workspace:=TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace);
  Active:=TStickyWorkspace.Wrap((Workspace as ILocalObject).GetObjectID).activeApplication;
  if (Active<>nil) and (Active.processIdentifier<>getpid) then begin if not SameText(FLastApp,AppID(Active)) and (FLastWindow<>0) then begin CFRelease(Pointer(FLastWindow));FLastWindow:=0;end;FLastApp:=AppID(Active);end;
  Apps:=Workspace.runningApplications;
  for var I:=0 to Integer(Apps.count)-1 do begin
   if Terminated then Break;App:=TNSRunningApplication.Wrap(Apps.objectAtIndex(I));
   if (App.processIdentifier=getpid) or (App.activationPolicy<>NSApplicationActivationPolicyRegular) then Continue;
   ID:=AppID(App);if ID='' then Continue;
   FApps.AddElement(TJSONObject.Create.AddPair('id',ID).AddPair('name',NSValue(App.localizedName)));
   if SameText(ID,FLastApp) then FActiveApp:=ID;
   if not NeedTitles or not Access then Continue;
   AX:=AXUIElementCreateApplication(App.processIdentifier);if AX=nil then Continue;
   try
    AXUIElementSetMessagingTimeout(AX,0.15);
    if SameText(ID,FLastApp) and (Active<>nil) and (Active.processIdentifier<>getpid) then begin
     Window:=AXCopy(AX,'AXFocusedWindow');
     if FLastWindow<>0 then CFRelease(Pointer(FLastWindow));FLastWindow:=NativeUInt(Window);
    end;
    Windows:=AXCopy(AX,'AXWindows');if Windows=nil then Continue;
    try
     if CFGetTypeID(Windows)=CFArrayGetTypeID then for var J:=0 to Integer(CFArrayGetCount(Windows))-1 do begin
      if Terminated then Break;Window:=CFArrayGetValueAtIndex(Windows,J);Title:=WindowTitle(Window);Path:=WindowPath(Window);Key:=WindowKey(NativeUInt(Window),App.processIdentifier);
      FWindows.AddElement(TJSONObject.Create.AddPair('appId',ID).AddPair('title',Title).AddPair('path',Path).AddPair('windowId',Key));
      if SameText(ID,FLastApp) and (FLastWindow<>0) and CFEqual(Window,Pointer(FLastWindow)) then begin FActiveTitle:=Title;FActivePath:=Path;FActiveWindowID:=Key;end;
     end;
    finally CFRelease(Windows);end;
   finally CFRelease(AX);end;
  end;
{$ENDIF}
  if {$IFDEF MSWINDOWS}True{$ELSE}NeedTitles and Access{$ENDIF} then PruneWindows;
  State:=TJSONObject.Create.AddPair('activeApp',FActiveApp).AddPair('activeTitle',FActiveTitle).AddPair('activePath',FActivePath).AddPair('activeWindowId',FActiveWindowID)
    .AddPair('titleAccess',TJSONBool.Create(Access)).AddPair('windowsReady',TJSONBool.Create(NeedTitles and Access))
    .AddPair('sampledAt',DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True)).AddPair('apps',FApps).AddPair('windows',FWindows);
  FApps:=nil;FWindows:=nil;
  TMonitor.Enter(FLock);try {$IF Defined(MAILNOTES_STICKY_TEST)}if FTestOverride then Exit;{$ENDIF}FJSON:=State.ToJSON;finally TMonitor.Exit(FLock);end;
 finally State.Free;FApps.Free;FWindows.Free;{$IFDEF MACOS}Pool.release;{$ENDIF}end;
end;
end.
