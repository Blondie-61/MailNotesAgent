unit uNoteEditorWindow;
interface
uses System.SysUtils, System.Classes, uNoteEditorSession,
{$IF Defined(MSWINDOWS)}
  Winapi.Windows, Winapi.Messages, Winapi.ActiveX, Winapi.WebView2, Vcl.Forms, Vcl.Edge, Vcl.Controls,
{$ELSEIF Defined(MACOS)}
  System.TypInfo, Macapi.ObjectiveC, Macapi.AppKit, Macapi.Foundation, Macapi.CocoaTypes, Macapi.WebKit,
{$ENDIF}
  System.Generics.Collections;
type
  TNoteEditorWindow = class;
{$IF Defined(MSWINDOWS)}
  TEditorFileDrop = class(TInterfacedObject, IDropTarget)
  private FOwner:TNoteEditorWindow;FCanDrop:Boolean;
  public
    constructor Create(Owner:TNoteEditorWindow);
    function DragEnter(const dataObj:IDataObject;grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;stdcall;
    function DragOver(grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;stdcall;
    function DragLeave:HResult;stdcall;
    function Drop(const dataObj:IDataObject;grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;stdcall;
  end;
{$ELSEIF Defined(MACOS)}
  IMailNotesEditorWebView=interface(WKWebView)
    ['{B2D21919-A56C-4D21-9216-EF0DA19C16B0}']
    procedure showEditor;cdecl;
    procedure closeEditor;cdecl;
    function draggingEntered(sender:Pointer):NSUInteger;cdecl;
    function draggingUpdated(sender:Pointer):NSUInteger;cdecl;
    function prepareForDragOperation(sender:Pointer):Boolean;cdecl;
    function performDragOperation(sender:Pointer):Boolean;cdecl;
  end;
  TMacNoteEditor=class(TOCLocal,NSWindowDelegate,WKNavigationDelegate)
  private FOwner:TNoteEditorWindow;FWindow:NSWindow;FWeb:WKWebView;FPreviewFile:string;
    procedure SnapshotTaken(Image:Pointer;Error:NSError);
  protected function GetObjectiveCClass:PTypeInfo;override;
  public
    constructor Create(Owner:TNoteEditorWindow);
    destructor Destroy;override;
    procedure QueueShow;
    procedure QueueClose;
    procedure CapturePreview(const FileName:string);
    procedure showEditor;cdecl;
    procedure closeEditor;cdecl;
    function draggingEntered(sender:Pointer):NSUInteger;cdecl;
    function draggingUpdated(sender:Pointer):NSUInteger;cdecl;
    function prepareForDragOperation(sender:Pointer):Boolean;cdecl;
    function performDragOperation(sender:Pointer):Boolean;cdecl;
    function windowShouldClose(Sender:Pointer):Boolean;cdecl;
    procedure windowWillClose(notification:NSNotification);cdecl;
    procedure windowDidBecomeKey(notification:NSNotification);cdecl;
    procedure windowDidResignKey(notification:NSNotification);cdecl;
    procedure windowDidResize(notification:NSNotification);cdecl;
    procedure windowDidMove(notification:NSNotification);cdecl;
    procedure windowDidMiniaturize(notification:NSNotification);cdecl;
    procedure windowDidDeminiaturize(notification:NSNotification);cdecl;
    procedure windowDidEnterFullScreen(notification:NSNotification);cdecl;
    procedure windowDidExitFullScreen(notification:NSNotification);cdecl;
    procedure windowDidChangeBackingProperties(notification:NSNotification);cdecl;
    procedure webViewDecidePolicyForNavigationActionDecisionHandler(webView:WKWebView;decidePolicyForNavigationAction:WKNavigationAction;decisionHandler:Pointer);cdecl;
    procedure webViewDecidePolicyForNavigationResponseDecisionHandler(webView:WKWebView;decidePolicyForNavigationResponse:WKNavigationResponse;decisionHandler:Pointer);cdecl;
    procedure webViewDidStartProvisionalNavigation(webView:WKWebView;didStartProvisionalNavigation:WKNavigation);cdecl;
    procedure webViewDidReceiveServerRedirectForProvisionalNavigation(webView:WKWebView;didReceiveServerRedirectForProvisionalNavigation:WKNavigation);cdecl;
    procedure webViewDidFailProvisionalNavigationWithError(webView:WKWebView;didFailProvisionalNavigation:WKNavigation;withError:NSError);cdecl;
    procedure webViewDidCommitNavigation(webView:WKWebView;didCommitNavigation:WKNavigation);cdecl;
    procedure webViewDidFinishNavigation(webView:WKWebView;didFinishNavigation:WKNavigation);cdecl;
    procedure webViewDidFailNavigationWithError(webView:WKWebView;didFailNavigation:WKNavigation;withError:NSError);cdecl;
    procedure webViewDidReceiveAuthenticationChallengeCompletionHandler(webView:WKWebView;didReceiveAuthenticationChallenge:NSURLAuthenticationChallenge;completionHandler:Pointer);cdecl;
  end;
{$ENDIF}
  TNoteEditorWindow=class
  private
    FSession:TNoteEditorSession;
{$IF Defined(MSWINDOWS)}
    FHandle:HWND;FForm:TForm;FWeb:TEdgeBrowser;FLoadedURL:string;
    FDrop:IDropTarget;FDropWindows:TList<HWND>;
    procedure MessageHandler(var Message:TMessage);
    procedure ShowEditor;
    procedure CloseEditor;
    procedure CloseQuery(Sender:TObject;var CanClose:Boolean);
    procedure WebCreated(Sender:TCustomEdgeBrowser;AResult:HResult);
    procedure Navigating(Sender:TCustomEdgeBrowser;Args:TNavigationStartingEventArgs);
    procedure Navigated(Sender:TCustomEdgeBrowser;IsSuccess:Boolean;WebErrorStatus:COREWEBVIEW2_WEB_ERROR_STATUS);
    procedure NewWindow(Sender:TCustomEdgeBrowser;Args:TNewWindowRequestedEventArgs);
    procedure AttachDropTargets;
    procedure EnsureRuntime;
{$ELSEIF Defined(MACOS)}
    FMac:TMacNoteEditor;
{$ENDIF}
  public
    constructor Create;
    destructor Destroy;override;
    property Session:TNoteEditorSession read FSession;
    procedure Show;
    procedure Close;
    procedure CapturePreview(const FileName:string);
    function AcceptFiles(const Paths:TArray<string>):Boolean;
    function AllowNavigation(const URL:string):Boolean;
    procedure OpenExternal(const URL:string);
  end;
implementation
uses System.IOUtils, System.Net.URLClient, System.SyncObjs, uAppPaths,
{$IF Defined(MSWINDOWS)}
  Winapi.ShellAPI, Winapi.EdgeUtils, System.Hash,
{$ELSEIF Defined(MACOS)}
  Macapi.Helpers, Macapi.ObjCRuntime, Macapi.CoreGraphics,
{$ENDIF}
  System.StrUtils;
{$IF Defined(MSWINDOWS)}
const SHOW_EDITOR=WM_USER+181;CLOSE_EDITOR=WM_USER+182;
{$ENDIF}
constructor TNoteEditorWindow.Create;
begin
  inherited;FSession:=TNoteEditorSession.Create;
{$IF Defined(MSWINDOWS)}
{$IF not Defined(MAILNOTES_HTTP_TEST) or Defined(MAILNOTES_EDITOR_UI_TEST)}
  OleInitialize(nil);FDropWindows:=TList<HWND>.Create;FDrop:=TEditorFileDrop.Create(Self);
  FHandle:=AllocateHWnd(MessageHandler);
{$ENDIF}
{$ELSEIF Defined(MACOS)}
{$IF not Defined(MAILNOTES_HTTP_TEST) or Defined(MAILNOTES_EDITOR_UI_TEST)}
  FMac:=TMacNoteEditor.Create(Self);
{$ENDIF}
{$ENDIF}
end;
destructor TNoteEditorWindow.Destroy;
begin
{$IF Defined(MSWINDOWS)}
  if FHandle<>0 then DeallocateHWnd(FHandle);
  if FDropWindows<>nil then for var H in FDropWindows do if IsWindow(H) then RevokeDragDrop(H);
  FForm.Free;FDrop:=nil;if FDropWindows<>nil then begin FDropWindows.Free;OleUninitialize;end;
{$ELSEIF Defined(MACOS)}
  FMac.Free;
{$ENDIF}
  FSession.Free;inherited;
end;
procedure TNoteEditorWindow.Show;
begin
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}Exit;{$ENDIF}
{$IF Defined(MSWINDOWS)}PostMessage(FHandle,SHOW_EDITOR,0,0);{$ELSEIF Defined(MACOS)}FMac.QueueShow;{$ENDIF}
end;
procedure TNoteEditorWindow.Close;
begin
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}Exit;{$ENDIF}
{$IF Defined(MSWINDOWS)}PostMessage(FHandle,CLOSE_EDITOR,0,0);{$ELSEIF Defined(MACOS)}FMac.QueueClose;{$ENDIF}
end;
procedure TNoteEditorWindow.CapturePreview(const FileName:string);
begin
{$IF Defined(MSWINDOWS)}if FWeb<>nil then FWeb.CapturePreview(FileName);
{$ELSEIF Defined(MACOS)}if FMac<>nil then FMac.CapturePreview(FileName);{$ENDIF}
end;
function TNoteEditorWindow.AcceptFiles(const Paths:TArray<string>):Boolean;
begin Result:=FSession.AcceptFiles(Paths);end;
function TNoteEditorWindow.AllowNavigation(const URL:string):Boolean;
begin Result:=(URL='about:blank') or SameText(URL.Split(['#'])[0],FSession.Snapshot.URL);end;
procedure TNoteEditorWindow.OpenExternal(const URL:string);
begin
  if not (StartsText('https://',URL) or StartsText('http://',URL) or StartsText('mailto:',URL)) then Exit;
{$IF Defined(MSWINDOWS)}ShellExecute(0,'open',PChar(URL),nil,nil,SW_SHOWNORMAL);
{$ELSEIF Defined(MACOS)}TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace).openURL(TNSURL.Wrap(TNSURL.OCClass.URLWithString(StrToNSStr(URL))));{$ENDIF}
end;
{$IF Defined(MSWINDOWS)}
function DropPaths(const Data:IDataObject):TArray<string>;
var Format:TFormatEtc;Medium:TStgMedium;Count,I:Integer;P:string;
begin
  Result:=nil;Format:=Default(TFormatEtc);Format.cfFormat:=CF_HDROP;Format.dwAspect:=DVASPECT_CONTENT;Format.lindex:=-1;Format.tymed:=TYMED_HGLOBAL;
  if (Data=nil) or Winapi.Windows.Failed(Data.GetData(Format,Medium)) then Exit;
  try
    Count:=DragQueryFile(Medium.hGlobal,$FFFFFFFF,nil,0);SetLength(Result,Count);
    for I:=0 to Count-1 do begin SetLength(P,DragQueryFile(Medium.hGlobal,I,nil,0));DragQueryFile(Medium.hGlobal,I,PChar(P),Length(P)+1);Result[I]:=P;end;
  finally ReleaseStgMedium(Medium);end;
end;
constructor TEditorFileDrop.Create(Owner:TNoteEditorWindow);
begin inherited Create;FOwner:=Owner;end;
function TEditorFileDrop.DragEnter(const dataObj:IDataObject;grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;
begin FCanDrop:=Length(DropPaths(dataObj))>0;if FCanDrop then dwEffect:=DROPEFFECT_LINK else dwEffect:=DROPEFFECT_NONE;Result:=S_OK;end;
function TEditorFileDrop.DragOver(grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;
begin if FCanDrop then dwEffect:=DROPEFFECT_LINK else dwEffect:=DROPEFFECT_NONE;Result:=S_OK;end;
function TEditorFileDrop.DragLeave:HResult;
begin FCanDrop:=False;Result:=S_OK;end;
function TEditorFileDrop.Drop(const dataObj:IDataObject;grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;
begin if FOwner.AcceptFiles(DropPaths(dataObj)) then dwEffect:=DROPEFFECT_LINK else dwEffect:=DROPEFFECT_NONE;Result:=S_OK;end;
procedure TNoteEditorWindow.MessageHandler(var Message:TMessage);
begin
  try
    if Message.Msg=SHOW_EDITOR then ShowEditor else if Message.Msg=CLOSE_EDITOR then CloseEditor else begin Message.Result:=DefWindowProc(FHandle,Message.Msg,Message.WParam,Message.LParam);Exit;end;
    Message.Result:=0;
  except on E:Exception do FSession.Fail(E.Message);end;
end;
procedure TNoteEditorWindow.EnsureRuntime;
var R:TResourceStream;Bytes,Existing:TBytes;Folder,FileName:string;
begin
  Folder:=TPath.Combine(ExtractFilePath(TAppPaths.ConfigFile),'EditorRuntime');TDirectory.CreateDirectory(Folder);FileName:=TPath.Combine(Folder,'WebView2Loader.dll');
  R:=TResourceStream.Create(HInstance,{$IFDEF WIN64}'MN_WEBVIEW2_LOADER_X64'{$ELSE}'MN_WEBVIEW2_LOADER_X86'{$ENDIF},RT_RCDATA);
  try SetLength(Bytes,R.Size);if R.Size>0 then R.ReadBuffer(Bytes,Length(Bytes));finally R.Free;end;
  Existing:=nil;if TFile.Exists(FileName) then Existing:=TFile.ReadAllBytes(FileName);
  if (Length(Existing)<>Length(Bytes)) or ((Length(Bytes)>0) and not CompareMem(@Existing[0],@Bytes[0],Length(Bytes))) then TFile.WriteAllBytes(FileName,Bytes);
  SetWebView2Path(FileName);
end;
procedure TNoteEditorWindow.ShowEditor;
var S:TEditorSnapshot;
begin
  S:=FSession.Snapshot;
  if FForm=nil then begin
    EnsureRuntime;FForm:=TForm.CreateNew(nil);FForm.Icon.LoadFromResourceName(HInstance,'MN_BASE_COLOR');FForm.Caption:='MailNotes';FForm.Width:=1000;FForm.Height:=760;
    FForm.Constraints.MinWidth:=620;FForm.Constraints.MinHeight:=480;FForm.Position:=poScreenCenter;FForm.OnCloseQuery:=CloseQuery;
    FWeb:=TEdgeBrowser.Create(FForm);FWeb.Parent:=FForm;FWeb.Align:=alClient;
    FWeb.UserDataFolder:=TPath.Combine(ExtractFilePath(TAppPaths.ConfigFile),'EditorWebView');
    FWeb.OnCreateWebViewCompleted:=WebCreated;FWeb.OnNavigationCompleted:=Navigated;FWeb.OnNavigationStarting:=Navigating;FWeb.OnNewWindowRequested:=NewWindow;
  end;
  FForm.Caption:='MailNotes - '+S.Subject;FForm.Show;FForm.BringToFront;SetForegroundWindow(FForm.Handle);
  if FLoadedURL<>S.URL then begin FLoadedURL:=S.URL;FWeb.Navigate(S.URL);end;
end;
procedure TNoteEditorWindow.CloseQuery(Sender:TObject;var CanClose:Boolean);
begin CanClose:=False;if FSession.Snapshot.State='error' then begin FSession.Close(FSession.Snapshot.Token);CloseEditor;end else FSession.RequestClose;end;
procedure TNoteEditorWindow.CloseEditor;
begin
  if FForm<>nil then begin FWeb.Navigate('about:blank');FLoadedURL:='';FForm.Hide;end;
end;
function RegisterEditorDrop(H:HWND;Param:LPARAM):BOOL;stdcall;
var Owner:TNoteEditorWindow;
begin
  Owner:=TNoteEditorWindow(Param);Result:=True;
  if Owner.FDropWindows.Contains(H) then Exit;
  RevokeDragDrop(H);
  if Winapi.Windows.Succeeded(RegisterDragDrop(H,Owner.FDrop)) then Owner.FDropWindows.Add(H);
end;
procedure TNoteEditorWindow.AttachDropTargets;
begin if FWeb<>nil then begin RegisterEditorDrop(FWeb.Handle,LPARAM(Self));EnumChildWindows(FWeb.Handle,@RegisterEditorDrop,LPARAM(Self));end;end;
procedure TNoteEditorWindow.WebCreated(Sender:TCustomEdgeBrowser;AResult:HResult);
var C:ICoreWebView2Controller4;
begin
  if Winapi.Windows.Failed(AResult) then begin FSession.Fail('WebView2 konnte nicht gestartet werden. Bitte die Microsoft Edge WebView2-Laufzeit installieren.');Exit;end;
  if Supports(FWeb.ControllerInterface,ICoreWebView2Controller4,C) then C.Set_AllowExternalDrop(0);
  AttachDropTargets;
end;
procedure TNoteEditorWindow.Navigating(Sender:TCustomEdgeBrowser;Args:TNavigationStartingEventArgs);
var URI:PWideChar;
begin
  URI:=nil;Args.ArgsInterface.Get_uri(URI);
  try if not AllowNavigation(string(URI)) then begin Args.ArgsInterface.Set_Cancel(1);OpenExternal(string(URI));end;
  finally CoTaskMemFree(URI);end;
  AttachDropTargets;
end;
procedure TNoteEditorWindow.Navigated(Sender:TCustomEdgeBrowser;IsSuccess:Boolean;WebErrorStatus:COREWEBVIEW2_WEB_ERROR_STATUS);
begin AttachDropTargets;if not IsSuccess and (WebErrorStatus<>COREWEBVIEW2_WEB_ERROR_STATUS_OPERATION_CANCELED) and (FSession.Snapshot.State='open') then FSession.Fail('Editor konnte nicht geladen werden (WebView2 '+IntToStr(Ord(WebErrorStatus))+').');end;
procedure TNoteEditorWindow.NewWindow(Sender:TCustomEdgeBrowser;Args:TNewWindowRequestedEventArgs);
var URI:PWideChar;
begin URI:=nil;Args.ArgsInterface.Get_uri(URI);try Args.ArgsInterface.Set_Handled(1);OpenExternal(string(URI));finally CoTaskMemFree(URI);end;end;
{$ELSEIF Defined(MACOS)}
type TNativeBlock=record Isa:Pointer;Flags,Reserved:Integer;Invoke,Descriptor:Pointer;end;
     PNativeBlock=^TNativeBlock;
     TDecisionInvoke=procedure(Block:Pointer;Policy:NSInteger);cdecl;
     TAuthInvoke=procedure(Block:Pointer;Disposition:NSInteger;Credential:Pointer);cdecl;
procedure Decision(Block:Pointer;Policy:NSInteger);
begin TDecisionInvoke(PNativeBlock(Block).Invoke)(Block,Policy);end;
function MacDropPaths(Sender:Pointer):TArray<string>;
var Info:NSDraggingInfo;Board:NSPasteboard;URLs:NSArray;Types:array[0..0]of Pointer;URL:NSURL;L:TList<string>;
begin
  Result:=nil;Info:=TNSDraggingInfo.Wrap(Sender);Board:=Info.draggingPasteboard;
  Types[0]:=(TNSURL.OCClass as ILocalObject).GetObjectID;
  URLs:=Board.readObjectsForClasses(TNSArray.Wrap(TNSArray.OCClass.arrayWithObjects(@Types[0],1)),nil);
  if URLs=nil then Exit;
  L:=TList<string>.Create;
  try for var I:=0 to URLs.count-1 do begin URL:=TNSURL.Wrap(URLs.objectAtIndex(I));if URL.isFileURL then L.Add(NSStrToStr(URL.path));end;Result:=L.ToArray;finally L.Free;end;
end;
function TMacNoteEditor.GetObjectiveCClass:PTypeInfo;
begin Result:=TypeInfo(IMailNotesEditorWebView);end;
constructor TMacNoteEditor.Create(Owner:TNoteEditorWindow);
var Config:WKWebViewConfiguration;Types:NSArray;IDs:array[0..0]of Pointer;Frame:CGRect;
begin
  FOwner:=Owner;inherited Create;Config:=TWKWebViewConfiguration.Create;
  Frame:=CGRectMake(0,0,960,720);UpdateObjectID(WKWebView(Super).initWithFrame(Frame,Config));Config.release;
  FWeb:=TWKWebView.Wrap(GetObjectID);FWeb.setNavigationDelegate(GetObjectID);
  FWeb.setAutoresizingMask(NSViewWidthSizable or NSViewHeightSizable);
  FWindow:=TNSWindow.Wrap(TNSWindow.Alloc.initWithContentRect(MakeNSRect(0,0,960,720),NSTitledWindowMask or NSClosableWindowMask or NSMiniaturizableWindowMask or NSResizableWindowMask,NSBackingStoreBuffered,False));
  FWindow.setReleasedWhenClosed(False);FWindow.setDelegate(Self);FWindow.setContentView(FWeb);FWindow.setMinSize(MakeNSRect(0,0,620,480).size);
  IDs[0]:=(StrToNSStr('public.file-url') as ILocalObject).GetObjectID;
  Types:=TNSArray.Wrap(TNSArray.OCClass.arrayWithObjects(@IDs[0],1));FWeb.registerForDraggedTypes(Types);
end;
destructor TMacNoteEditor.Destroy;
begin if FWeb<>nil then begin FWeb.setNavigationDelegate(nil);FWeb.unregisterDraggedTypes;end;if FWindow<>nil then begin FWindow.setDelegate(nil);FWindow.orderOut(nil);FWindow.release;end;inherited;end;
procedure TMacNoteEditor.QueueShow;
begin FWeb.performSelectorOnMainThread(sel_getUid('showEditor'),nil,False);end;
procedure TMacNoteEditor.QueueClose;
begin FWeb.performSelectorOnMainThread(sel_getUid('closeEditor'),nil,False);end;
procedure TMacNoteEditor.CapturePreview(const FileName:string);
begin FPreviewFile:=FileName;FWeb.takeSnapshotWithConfiguration(nil,SnapshotTaken);end;
procedure TMacNoteEditor.SnapshotTaken(Image:Pointer;Error:NSError);
var Bitmap:NSBitmapImageRep;Data:NSData;
begin
  if (Image=nil) or (Error<>nil) then Exit;
  Bitmap:=TNSBitmapImageRep.Wrap(TNSBitmapImageRep.Alloc.initWithData(TNSImage.Wrap(Image).TIFFRepresentation));
  try Data:=Bitmap.representationUsingType(NSPNGFileType,nil);if Data<>nil then Data.writeToFile(StrToNSStr(FPreviewFile),True);finally Bitmap.release;end;
end;
procedure TMacNoteEditor.showEditor;
var S:TEditorSnapshot;
begin
  S:=FOwner.Session.Snapshot;FWindow.setTitle(StrToNSStr('MailNotes - '+S.Subject));
  if (FWeb.URL=nil) or not SameText(NSStrToStr(FWeb.URL.absoluteString),S.URL) then FWeb.loadRequest(TNSURLRequest.Wrap(TNSURLRequest.OCClass.requestWithURL(TNSURL.Wrap(TNSURL.OCClass.URLWithString(StrToNSStr(S.URL))))));
  FWindow.makeKeyAndOrderFront(nil);TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).activateIgnoringOtherApps(True);
end;
procedure TMacNoteEditor.closeEditor;
begin FWindow.orderOut(nil);FWeb.loadHTMLString(StrToNSStr(''),nil);end;
function TMacNoteEditor.draggingEntered(sender:Pointer):NSUInteger;
begin if Length(MacDropPaths(sender))>0 then Result:=NSDragOperationLink else Result:=NSDragOperationNone;end;
function TMacNoteEditor.draggingUpdated(sender:Pointer):NSUInteger;
begin Result:=draggingEntered(sender);end;
function TMacNoteEditor.prepareForDragOperation(sender:Pointer):Boolean;
begin Result:=Length(MacDropPaths(sender))>0;end;
function TMacNoteEditor.performDragOperation(sender:Pointer):Boolean;
begin Result:=FOwner.AcceptFiles(MacDropPaths(sender));end;
function TMacNoteEditor.windowShouldClose(Sender:Pointer):Boolean;
begin Result:=False;if FOwner.Session.Snapshot.State='error' then begin FOwner.Session.Close(FOwner.Session.Snapshot.Token);closeEditor;end else FOwner.Session.RequestClose;end;
procedure TMacNoteEditor.windowWillClose(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidBecomeKey(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidResignKey(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidResize(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidMove(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidMiniaturize(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidDeminiaturize(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidEnterFullScreen(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidExitFullScreen(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidChangeBackingProperties(notification:NSNotification);begin end;
procedure TMacNoteEditor.webViewDecidePolicyForNavigationActionDecisionHandler(webView:WKWebView;decidePolicyForNavigationAction:WKNavigationAction;decisionHandler:Pointer);
var URL:string;
begin URL:=NSStrToStr(decidePolicyForNavigationAction.request.URL.absoluteString);if FOwner.AllowNavigation(URL) then Decision(decisionHandler,1) else begin Decision(decisionHandler,0);FOwner.OpenExternal(URL);end;end;
procedure TMacNoteEditor.webViewDecidePolicyForNavigationResponseDecisionHandler(webView:WKWebView;decidePolicyForNavigationResponse:WKNavigationResponse;decisionHandler:Pointer);
begin Decision(decisionHandler,1);end;
procedure TMacNoteEditor.webViewDidStartProvisionalNavigation(webView:WKWebView;didStartProvisionalNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidReceiveServerRedirectForProvisionalNavigation(webView:WKWebView;didReceiveServerRedirectForProvisionalNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidFailProvisionalNavigationWithError(webView:WKWebView;didFailProvisionalNavigation:WKNavigation;withError:NSError);
begin if withError.code<>-999 then FOwner.Session.Fail('Editor konnte nicht geladen werden: '+NSStrToStr(withError.localizedDescription));end;
procedure TMacNoteEditor.webViewDidCommitNavigation(webView:WKWebView;didCommitNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidFinishNavigation(webView:WKWebView;didFinishNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidFailNavigationWithError(webView:WKWebView;didFailNavigation:WKNavigation;withError:NSError);
begin FOwner.Session.Fail('Editor konnte nicht geladen werden: '+NSStrToStr(withError.localizedDescription));end;
procedure TMacNoteEditor.webViewDidReceiveAuthenticationChallengeCompletionHandler(webView:WKWebView;didReceiveAuthenticationChallenge:NSURLAuthenticationChallenge;completionHandler:Pointer);
var Space:NSURLProtectionSpace;Credential:NSURLCredential;URL:TURI;
begin
  Space:=didReceiveAuthenticationChallenge.protectionSpace;URL:=TURI.Create(FOwner.Session.Snapshot.URL);
  if SameText(NSStrToStr(Space.host),URL.Host) and (Space.port=URL.Port) and (Space.serverTrust<>nil) then
  begin Credential:=TNSURLCredential.Wrap(TNSURLCredential.OCClass.credentialForTrust(Space.serverTrust));TAuthInvoke(PNativeBlock(completionHandler).Invoke)(completionHandler,0,(Credential as ILocalObject).GetObjectID);end
  else TAuthInvoke(PNativeBlock(completionHandler).Invoke)(completionHandler,1,nil);
end;
{$ENDIF}
end.
