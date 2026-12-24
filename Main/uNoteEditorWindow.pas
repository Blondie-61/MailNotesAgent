unit uNoteEditorWindow;
interface
uses System.SysUtils, System.Classes, uNoteEditorSession, uStickyPolicy,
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
  private FOwner:TNoteEditorWindow;FDropEffect: Longint;
  public
    constructor Create(Owner:TNoteEditorWindow);
    function DragEnter(const dataObj:IDataObject;grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;stdcall;
    function DragOver(grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;stdcall;
    function DragLeave:HResult;stdcall;
    function Drop(const dataObj:IDataObject;grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;stdcall;
  end;
{$ELSEIF Defined(MACOS)}
  IMailNotesDragWindow=interface(NSWindow)
    ['{FC3318C3-12C0-4056-869C-BED80D333FBC}']
    procedure performWindowDragWithEvent(event:NSEvent);cdecl;
  end;
  TMailNotesDragWindow=class(TOCGenericImport<NSWindowClass,IMailNotesDragWindow>) end;
  IMailNotesStickyHost=interface(NSWindow)
    ['{9E409C7A-BFC5-4A15-9FE0-8A599C16BF35}']
    function canBecomeKeyWindow:Boolean;cdecl;
  end;
  TMacStickyHostWindow=class(TOCLocal)
  protected
    function GetObjectiveCClass:PTypeInfo;override;
  public
    constructor Create;
    function canBecomeKeyWindow:Boolean;cdecl;
  end;

  IMailNotesEventMonitor=interface(NSObject)
    ['{F064BF0B-D7DC-43D7-9DD2-C8AADBB83C66}']
    [MethodName('addLocalMonitorForEventsMatchingMask:handler:')]
    function addLocalMonitorForEventsMatchingMask(mask:UInt64;handler:Pointer):Pointer;cdecl;
  end;
  TMailNotesEvents=class(TOCGenericImport<NSObjectClass,IMailNotesEventMonitor>) end;
  IMailNotesEditorWebView=interface(WKWebView)
    ['{B2D21919-A56C-4D21-9216-EF0DA19C16B0}']
    function performKeyEquivalent(event:NSEvent):Boolean;cdecl;
    function acceptsFirstMouse(event:NSEvent):Boolean;cdecl;
    procedure dragEditor;cdecl;
    procedure showEditor;cdecl;
    procedure closeEditor;cdecl;
    [MethodName('userContentController:didReceiveScriptMessage:')]
    procedure receiveEditorMessage(controller: WKUserContentController; message: WKScriptMessage); cdecl;
    function draggingEntered(sender:Pointer):NSUInteger;cdecl;
    function draggingUpdated(sender:Pointer):NSUInteger;cdecl;
    function prepareForDragOperation(sender:Pointer):Boolean;cdecl;
    function performDragOperation(sender:Pointer):Boolean;cdecl;
  end;
  IMailNotesWebBackground = interface(WKWebView)
    ['{D7A1601F-C76D-43E7-94CC-43F61FDAD961}']
    [MethodName('setValue:forKey:')]
    procedure setValueForKey(Value:Pointer;Key:NSString);cdecl;
  end;
  TMailNotesWebBackground = class(TOCGenericImport<WKWebViewClass,IMailNotesWebBackground>) end;
  IMailNotesWebEditActions = interface(WKWebView)
    ['{E049B620-71A9-4651-9CE2-FB31A3F680E4}']
    procedure cut(sender: Pointer); cdecl;
    procedure copy(sender: Pointer); cdecl;
    procedure paste(sender: Pointer); cdecl;
  end;
  TMailNotesWebEditActions = class(TOCGenericImport<WKWebViewClass, IMailNotesWebEditActions>) end;

  TMacNoteEditor=class(TOCLocal,NSWindowDelegate,WKNavigationDelegate)
  private FOwner:TNoteEditorWindow;FWindow:NSWindow;FBorderlessEnabled:Boolean;FOriginalCollectionBehavior:NativeUInt;FLastMouseDown:NSEvent;FEventMonitor:Pointer;FHiddenTitlebar:NSView;{$IF Defined(MAILNOTES_STICKY_TEST)}FTestingMouse:Boolean;{$ENDIF}FWeb:WKWebView;FPreviewFile:string;FShown:Boolean;FScriptController:WKUserContentController;
    FHostWindow: TMacStickyHostWindow;
    FStickyDragging: Boolean;
    FDragOrigin:NSPoint;
    FDraggedTab:string;
    FDraggedTabOrigin:NSPoint;
    FDraggedTabBounds:NSRect;
    FStickyWindowStyle: NSUInteger;
    procedure UpdateCompactWindowStyle;
    procedure HandleMouseEvent(Event:NSEvent);
    procedure MoveStickyWindowWithMouse;
    procedure SnapshotTaken(Image:Pointer;Error:NSError);
  protected function GetObjectiveCClass:PTypeInfo;override;
  public
    constructor Create(Owner:TNoteEditorWindow);
    destructor Destroy;override;
    function PasteImage(Board:NSPasteboard):Boolean;
    procedure QueueShow;
    procedure QueueDrag;
    procedure QueueClose;
    procedure CapturePreview(const FileName:string);
    function performKeyEquivalent(event:NSEvent):Boolean;cdecl;
    function acceptsFirstMouse(event:NSEvent):Boolean;cdecl;
    procedure dragEditor;cdecl;
    procedure showEditor;cdecl;
    procedure closeEditor;cdecl;
    [MethodName('userContentController:didReceiveScriptMessage:')]
    procedure receiveEditorMessage(controller: WKUserContentController; message: WKScriptMessage); cdecl;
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
  TAddStickyFileLinks = reference to function(const Paths: TArray<string>): Integer;
  TNoteEditorWindow=class
  private
    FDeleteEffect:Boolean;
    FPaperColor:Integer;
    FMoveToCurrentSpace:Boolean;
{$IFDEF MACOS}FSpaceCollectionBehavior:NSWindowCollectionBehavior;{$ENDIF}
    FSession:TNoteEditorSession;
    FOpacity:Integer;FGhost:Boolean;
    FAddFileLinks: TAddStickyFileLinks;
    FOnDiscard: TProc<string>;
    FOnPaperDrop: TProc;
    FOnPaperDrag:TProc<Boolean>;
    FStackCursorActive:Boolean;
{$IFDEF MSWINDOWS}    FDraggingPaper:Boolean;FJoinCursor,FPreviousStackCursor:HCURSOR;
{$ELSE}    FJoinCursor,FDetachCursor:NSCursor;{$ENDIF}
    FOnTabDrop: TProc<string>;
    FCompactView: Integer;
{$IFDEF MACOS}    FSurfaceTransparent: Boolean;{$ENDIF}
    FDesktopNote,FBorderless,FCollapsed,FToolbarPopup,FApplyBounds,FContextVisible,FWantsFocus,FBlockActivation,FContextAttached:Boolean;
{$IF Defined(MSWINDOWS)}
    FHandle:HWND;FForm:TForm;FWeb:TEdgeBrowser;FLoadedURL:string;
    FDrop:IDropTarget;FDropWindows:TList<HWND>;
    procedure MessageHandler(var Message:TMessage);
    procedure ShowEditor;
    procedure BoundsChanged(Sender:TObject);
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
    function SaveFileLinks(const Paths: TArray<string>): Boolean;
  public
    constructor Create;
    destructor Destroy;override;
    property Session:TNoteEditorSession read FSession;
    procedure ConfigureDesktop(X,Y,Width,Height:Integer;Topmost:Boolean;Borderless:Boolean=True;Collapsed:Boolean=False;CompactView:Integer=0);
    procedure PrepareDeleteEffect(Enabled:Boolean);
    property DeleteEffect:Boolean read FDeleteEffect;
    procedure ApplySurfaceTransparency(Enabled:Boolean);
    procedure SetDesktopPaperColor(const Color:string);
    procedure SetDesktopAppearance(Opacity:Integer;Ghost:Boolean);
    procedure ApplyDesktopBounds(X,Y,Width,Height:Integer;Topmost:Boolean;ToolbarPopup:Boolean=False);
    property ToolbarPopup:Boolean read FToolbarPopup;
    procedure StartDrag;
    function CursorOnStackTarget(Stacked,Fanned:Boolean):Boolean;
    property OnPaperDrop:TProc read FOnPaperDrop write FOnPaperDrop;
    property OnPaperDrag:TProc<Boolean> read FOnPaperDrag write FOnPaperDrag;
    procedure SetStackDragHint(const State:string);
    procedure SetStackCursor(Mode:Integer;Moving:Boolean);
    property OnTabDrop:TProc<string> read FOnTabDrop write FOnTabDrop;
    procedure MoveToCurrentSpace;
    procedure SetContextAttached(Value:Boolean);
    procedure SetContextVisible(Value:Boolean);
    procedure Show(Activate:Boolean=True);
    procedure DrawAttention;
    procedure Close;
    function BlocksBackupRestore:Boolean;
    class function DoubleClickIntervalMs:Integer;static;
    procedure DesktopWorkArea(out X,Y,Width,Height:Integer);
    class function CursorDropPosition:TStickyDropPosition;static;
    function VisibleOnCurrentDesktop:Boolean;
    procedure CapturePreview(const FileName:string);
    {$IF Defined(MAILNOTES_STICKY_TEST)}function TestAppearance(Opacity:Integer;Ghost:Boolean):Boolean;function TestImageFile(const Path:string):Boolean;function TestClipboardImage(const Data:TBytes):Boolean;function TestVisible:Boolean;function TestForeground:Boolean;function TestContextSpaces:Boolean;function TestWindowFrame:Boolean;{$ENDIF}
    function CanAcceptFiles(const Paths:TArray<string>):Boolean;
    function AcceptFiles(const Paths:TArray<string>):Boolean;
    procedure PickImage;
    property AddFileLinks: TAddStickyFileLinks read FAddFileLinks write FAddFileLinks;
    procedure PickFileLinks;
    procedure DeliverImage(const MediaType:string;const Data:TBytes;const Name:string);
    property OnDiscard: TProc<string> read FOnDiscard write FOnDiscard;
    function HandleDiscardNavigation(const URL: string): Boolean;
    function AllowNavigation(const URL:string):Boolean;
    procedure OpenExternal(const URL:string);
  end;
implementation
uses uAgentText, System.Math, System.IOUtils, System.JSON, System.NetEncoding, System.Net.URLClient, System.SyncObjs, uAppPaths, uDiagnostics, uFileLinkWindow,
{$IF Defined(MSWINDOWS)}
  Winapi.ShellAPI, Winapi.EdgeUtils, System.Hash, Vcl.Dialogs,
{$ELSEIF Defined(MACOS)}
  Macapi.Helpers, Macapi.ObjCRuntime, Macapi.CoreGraphics, Posix.Dlfcn,
{$ENDIF}
  System.StrUtils;
{$IF Defined(MSWINDOWS)}
type TStickyHostForm=class(TForm)
  public EditorOwner:TNoteEditorWindow;
  protected procedure CreateParams(var Params:TCreateParams);override;
    procedure WndProc(var M:TMessage);override;
end;
procedure TStickyHostForm.CreateParams(var Params:TCreateParams);
begin
  inherited;
  if (EditorOwner<>nil) and EditorOwner.FDesktopNote then begin
    Params.ExStyle:=(Params.ExStyle or WS_EX_TOOLWINDOW) and not WS_EX_APPWINDOW;
  end;
end;
procedure TStickyHostForm.WndProc(var M:TMessage);
var P:TPoint;R:TRect;LeftEdge,RightEdge,TopEdge,BottomEdge:Boolean;Edge:Integer;
begin
  // TCustomForm.CMShowingChanged calls SW_SHOWNORMAL, which activates before
  // WM_WINDOWPOSCHANGING can add SWP_NOACTIVATE. Keep VCL visibility/children
  // in sync, but use the non-activating native show for automatic sticky display.
  if (M.Msg=CM_SHOWINGCHANGED) and Showing and (EditorOwner<>nil) and
     EditorOwner.FDesktopNote and EditorOwner.FBlockActivation then begin
    DoShow;ShowWindow(Handle,SW_SHOWNOACTIVATE);M.Result:=0;Exit;
  end;
  if (M.Msg=WM_WINDOWPOSCHANGING) and (M.LParam<>0) and (EditorOwner<>nil) and EditorOwner.FBlockActivation then
    PWindowPos(M.LParam)^.flags:=PWindowPos(M.LParam)^.flags or SWP_NOACTIVATE;
  if (EditorOwner<>nil) and EditorOwner.FBorderless then begin
    if (M.Msg=WM_SETCURSOR) and EditorOwner.FDraggingPaper and EditorOwner.FStackCursorActive then begin
      EditorOwner.SetStackCursor(1,True);M.Result:=1;Exit;
    end;
    if (M.Msg=WM_NCCALCSIZE) then begin M.Result:=0;Exit;end;
    if M.Msg=WM_NCHITTEST then begin
      P:=Point(SmallInt(LOWORD(M.LParam)),SmallInt(HIWORD(M.LParam)));GetWindowRect(Handle,R);
      Edge:=MulDiv(6,CurrentPPI,96);
      LeftEdge:=P.X<R.Left+Edge;RightEdge:=P.X>=R.Right-Edge;TopEdge:=P.Y<R.Top+Edge;BottomEdge:=P.Y>=R.Bottom-Edge;
      if EditorOwner.FCompactView>0 then begin M.Result:=HTCLIENT;Exit;end;
      if EditorOwner.FCollapsed then begin TopEdge:=False;BottomEdge:=False;end;
      if TopEdge and LeftEdge then M.Result:=HTTOPLEFT else if TopEdge and RightEdge then M.Result:=HTTOPRIGHT
      else if BottomEdge and LeftEdge then M.Result:=HTBOTTOMLEFT else if BottomEdge and RightEdge then M.Result:=HTBOTTOMRIGHT
      else if TopEdge then M.Result:=HTTOP else if BottomEdge then M.Result:=HTBOTTOM else if LeftEdge then M.Result:=HTLEFT else if RightEdge then M.Result:=HTRIGHT
      else M.Result:=HTCLIENT;Exit;
    end;
  end;
  inherited;if (EditorOwner<>nil) and ((M.Msg=WM_MOVE) or (M.Msg=WM_SIZE)) then EditorOwner.BoundsChanged(Self);end;
const SHOW_EDITOR=WM_USER+181;CLOSE_EDITOR=WM_USER+182;
{$ENDIF}
constructor TNoteEditorWindow.Create;
begin
  inherited;FPaperColor:=$FFFFFF;FOpacity:=100;FContextVisible:=True;FWantsFocus:=True;FSession:=TNoteEditorSession.Create;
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
  SetStackCursor(0,False);
{$IFDEF MSWINDOWS}
  if FJoinCursor<>0 then DestroyCursor(FJoinCursor);
{$ELSE}
  if FJoinCursor<>nil then FJoinCursor.release;
  if FDetachCursor<>nil then FDetachCursor.release;
{$ENDIF}
{$IF Defined(MSWINDOWS)}
  if FHandle<>0 then DeallocateHWnd(FHandle);
  if FDropWindows<>nil then for var H in FDropWindows do if IsWindow(H) then RevokeDragDrop(H);
  if FForm<>nil then TStickyHostForm(FForm).EditorOwner:=nil;
  FForm.Free;FDrop:=nil;if FDropWindows<>nil then begin FDropWindows.Free;OleUninitialize;end;
{$ELSEIF Defined(MACOS)}
  FMac.Free;
{$ENDIF}
  FSession.Free;inherited;
end;
procedure TNoteEditorWindow.MoveToCurrentSpace;
begin
{$IFDEF MACOS}
  // Explicit utility-window invocation follows the user, without joining all Spaces.
  if FMac<>nil then begin
    if not FMoveToCurrentSpace then FSpaceCollectionBehavior:=FMac.FWindow.collectionBehavior;FMoveToCurrentSpace:=True;
    FMac.FWindow.orderOut(nil);
    FMac.FWindow.setCollectionBehavior((FMac.FOriginalCollectionBehavior and not (1 shl 0)) or (1 shl 1));
  end;
{$ENDIF}
end;
procedure TNoteEditorWindow.SetContextAttached(Value:Boolean);
{$IFDEF MACOS}
const JoinAllSpaces=1 shl 0;MoveToActiveSpace=1 shl 1;FullScreenPrimary=1 shl 7;FullScreenAuxiliary=1 shl 8;FullScreenNone=1 shl 9;
{$ENDIF}
begin
  if FContextAttached=Value then Exit;FContextAttached:=Value;
{$IFDEF MACOS}
  if FMac<>nil then begin
    if Value then FMac.FWindow.setCollectionBehavior((FMac.FOriginalCollectionBehavior and not (MoveToActiveSpace or FullScreenPrimary or FullScreenNone)) or JoinAllSpaces or FullScreenAuxiliary)
    else FMac.FWindow.setCollectionBehavior(FMac.FOriginalCollectionBehavior);
  end;
{$ENDIF}
end;
procedure TNoteEditorWindow.DrawAttention;
begin
  if FContextVisible then FSession.RequestAttention;
end;
procedure TNoteEditorWindow.SetContextVisible(Value:Boolean);
begin
  if FContextVisible=Value then Exit;FContextVisible:=Value;
{$IFDEF MSWINDOWS}
  if FForm<>nil then begin
    FBlockActivation:=True;
    try FForm.Visible:=Value;if Value then ShowWindow(FForm.Handle,SW_SHOWNOACTIVATE);finally FBlockActivation:=False;end;
  end;
{$ELSE}
  if FMac<>nil then begin if Value then begin if FContextAttached then FMac.FWindow.orderFrontRegardless else FMac.FWindow.orderFront(nil);end else FMac.FWindow.orderOut(nil);end;
{$ENDIF}
end;
procedure TNoteEditorWindow.PrepareDeleteEffect(Enabled:Boolean);
begin
  if not FDesktopNote or not FBorderless then Exit;
  FDeleteEffect:=Enabled;
  ApplySurfaceTransparency(Enabled or FToolbarPopup or (FCompactView in [2,3]));
end;

procedure TNoteEditorWindow.ApplySurfaceTransparency(Enabled:Boolean);
{$IFDEF MSWINDOWS}var Controller:ICoreWebView2Controller2;Color:COREWEBVIEW2_COLOR;{$ENDIF}
begin
  if not FDesktopNote or not FBorderless then Exit;
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}
  Exit;
{$ENDIF}
{$IFDEF MSWINDOWS}
  if (FForm=nil) or (FWeb=nil) or not Supports(FWeb.ControllerInterface,ICoreWebView2Controller2,Controller) then Exit;
  FillChar(Color,SizeOf(Color),0);if not Enabled then Color.A:=255;
  if Winapi.Windows.Failed(Controller.Set_DefaultBackgroundColor(Color)) then Exit;
  if Enabled then begin
    FForm.Color:=RGB(0,0,0);
    SetLayeredWindowAttributes(FForm.Handle,RGB(0,0,0),Round(255*FOpacity/100),LWA_COLORKEY or LWA_ALPHA);
  end else begin
    FForm.Color:=FPaperColor;SetDesktopAppearance(FOpacity,FGhost);
  end;
{$ELSEIF Defined(MACOS)}
  if (FMac=nil) or (FMac.FWindow=nil) or (FMac.FWeb=nil) then Exit;
  if FSurfaceTransparent=Enabled then Exit;
  TMailNotesWebBackground.Wrap((FMac.FWeb as ILocalObject).GetObjectID).setValueForKey(TNSNumber.OCClass.numberWithBool(not Enabled),StrToNSStr('drawsBackground'));
  FMac.FWindow.setOpaque(not Enabled);FMac.FWindow.setHasShadow(not Enabled);
  if Enabled then FMac.FWindow.setBackgroundColor(TNSColor.Wrap(TNSColor.OCClass.clearColor))
  else FMac.FWindow.setBackgroundColor(TNSColor.Wrap(TNSColor.OCClass.windowBackgroundColor));
  FSurfaceTransparent:=Enabled;
{$ENDIF}
end;
procedure TNoteEditorWindow.SetDesktopPaperColor(const Color:string);
begin
{$IFDEF MSWINDOWS}
  FPaperColor:=$FFFFFF;
  if Color='cream' then FPaperColor:=RGB($FF,$F8,$D9)
  else if Color='gray' then FPaperColor:=RGB($F2,$F3,$F5)
  else if Color='mint' then FPaperColor:=RGB($ED,$F7,$EF)
  else if Color='blue' then FPaperColor:=RGB($ED,$F4,$FC)
  else if Color='lavender' then FPaperColor:=RGB($F3,$EE,$FB)
  else if Color='rose' then FPaperColor:=RGB($FC,$EF,$F2)
  else if Color='apricot' then FPaperColor:=RGB($FF,$F1,$E5);
  if FForm<>nil then FForm.Color:=FPaperColor;
{$ENDIF}
end;
procedure TNoteEditorWindow.SetDesktopAppearance(Opacity:Integer;Ghost:Boolean);
begin
  if (Opacity<10) or (Opacity>100) or (Opacity mod 10<>0) then Opacity:=100;
  FOpacity:=Opacity;FGhost:=Ghost;if Ghost then FWantsFocus:=False;
{$IF not Defined(MAILNOTES_HTTP_TEST) or Defined(MAILNOTES_EDITOR_UI_TEST)}
{$IFDEF MSWINDOWS}
  if FForm<>nil then begin
    var Style:=GetWindowLongPtr(FForm.Handle,GWL_EXSTYLE);
    Style:=Style or WS_EX_LAYERED;
    if Ghost then Style:=Style or WS_EX_TRANSPARENT or WS_EX_NOACTIVATE
    else Style:=Style and not (WS_EX_TRANSPARENT or WS_EX_NOACTIVATE);
    SetWindowLongPtr(FForm.Handle,GWL_EXSTYLE,Style);
    SetLayeredWindowAttributes(FForm.Handle,0,Round(255*Opacity/100),LWA_ALPHA);
    EnableWindow(FForm.Handle,not Ghost);
    SetWindowPos(FForm.Handle,0,0,0,0,0,SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_FRAMECHANGED);
  end;
{$ELSE}
  if (FMac<>nil) and (FMac.FWindow<>nil) then begin
    FMac.FWindow.setAlphaValue(Opacity/100);FMac.FWindow.setIgnoresMouseEvents(Ghost);
    if Ghost and FMac.FWindow.isKeyWindow then FMac.FWindow.resignKeyWindow;
  end;
{$ENDIF}
{$ENDIF}
end;
{$IF Defined(MAILNOTES_STICKY_TEST)}
function TNoteEditorWindow.TestAppearance(Opacity:Integer;Ghost:Boolean):Boolean;
begin
  Result:=(FOpacity=Opacity) and (FGhost=Ghost);
{$IFDEF MSWINDOWS}
  Result:=Result and (FForm<>nil);if Result then begin
    var Style:=GetWindowLongPtr(FForm.Handle,GWL_EXSTYLE);var Alpha:Byte;var Key:COLORREF;var Flags:DWORD;
    Result:=GetLayeredWindowAttributes(FForm.Handle,Key,Alpha,Flags) and (Alpha=Round(255*Opacity/100)) and
      (((Style and WS_EX_TRANSPARENT)<>0)=Ghost) and (IsWindowEnabled(FForm.Handle)=not Ghost);
  end;
{$ELSE}
  Result:=Result and (FMac<>nil);if Result then Result:=(Abs(FMac.FWindow.alphaValue-Opacity/100)<0.001) and (FMac.FWindow.ignoresMouseEvents=Ghost);
  if Result and (FCompactView>0) then begin
    var Frame:=FMac.FWindow.frame;
    var Content:=FMac.FWeb.frame;
    Result:=(FMac.FWindow.styleMask=0) and FMac.FWindow.canBecomeKeyWindow and
      (Round(Frame.size.width)=Round(Content.size.width)) and
      (Round(Frame.size.height)=Round(Content.size.height));
    if Result and (FCompactView in [2,3]) then
      Result:=not FMac.FWindow.hasShadow and not FMac.FWindow.isOpaque;
  end;
{$ENDIF}
end;
{$ENDIF}
procedure TNoteEditorWindow.ConfigureDesktop(X,Y,Width,Height:Integer;Topmost,Borderless,Collapsed:Boolean;CompactView:Integer);
begin FDesktopNote:=True;FBorderless:=Borderless;FCollapsed:=Collapsed;FCompactView:=CompactView;FApplyBounds:=True;FSession.SetWindowState(X,Y,Width,Height,Topmost);end;
procedure TNoteEditorWindow.ApplyDesktopBounds(X,Y,Width,Height:Integer;Topmost:Boolean;ToolbarPopup:Boolean);
begin
  FToolbarPopup:=ToolbarPopup;
  ConfigureDesktop(X,Y,Width,Height,Topmost,True,False);FWantsFocus:=False;
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}FSession.SetWindowState(X,Y,Width,Height,Topmost);Exit;{$ENDIF}
{$IFDEF MSWINDOWS}ShowEditor;BoundsChanged(nil);{$ELSE}
  FMac.showEditor;var R:=FMac.FWindow.frame;FSession.SetWindowState(Round(R.origin.x),Round(R.origin.y),Round(R.size.width),Round(R.size.height),Topmost);
{$ENDIF}
end;
procedure TNoteEditorWindow.StartDrag;
begin
{$IFDEF MSWINDOWS}if FBorderless then PostMessage(FHandle,WM_USER+183,0,0);{$ELSEIF Defined(MACOS)}if FBorderless and (FMac<>nil) then FMac.QueueDrag;{$ENDIF}
end;
procedure TNoteEditorWindow.SetStackDragHint(const State:string);
begin
  var Script:='document.documentElement.dataset.stackDragHint='+QuotedStr(State)+';';
{$IFDEF MSWINDOWS}
  if (FWeb<>nil) and FSession.Snapshot.Ready then FWeb.ExecuteScript(Script);
{$ELSE}
  if (FMac<>nil) and FSession.Snapshot.Ready then FMac.FWeb.evaluateJavaScript(StrToNSStr(Script),nil);
{$ENDIF}
end;

procedure TNoteEditorWindow.SetStackCursor(Mode:Integer;Moving:Boolean);
{$IFDEF MACOS}var Cursor:NSCursor;Image:NSImage;Name:string;{$ENDIF}
begin
  if Mode=0 then begin
    if not FStackCursorActive then Exit;
    FStackCursorActive:=False;
{$IFDEF MSWINDOWS}
    if Moving and (FPreviousStackCursor<>0) then Winapi.Windows.SetCursor(FPreviousStackCursor)
    else Winapi.Windows.SetCursor(LoadCursor(0,IDC_ARROW));
    FPreviousStackCursor:=0;
{$ELSE}
    if Moving then TNSCursor.Wrap(TNSCursor.OCClass.closedHandCursor).&set
    else TNSCursor.Wrap(TNSCursor.OCClass.arrowCursor).&set;
{$ENDIF}
    Exit;
  end;
{$IFDEF MSWINDOWS}
  if FJoinCursor=0 then
    FJoinCursor:=HCURSOR(LoadImage(0,PChar(TPath.Combine(TAppPaths.AddinDirectory,'assets\stack-join-cursor.cur')),IMAGE_CURSOR,0,0,LR_LOADFROMFILE));
  if FJoinCursor=0 then Exit;
  if not FStackCursorActive then FPreviousStackCursor:=GetCursor;
  Winapi.Windows.SetCursor(FJoinCursor);
{$ELSE}
  if Mode=1 then begin Cursor:=FJoinCursor;Name:='stack-join-cursor.png';end
  else begin Cursor:=FDetachCursor;Name:='stack-detach-cursor.png';end;
  if Cursor=nil then begin
    Image:=TNSImage.Wrap(TNSImage.Alloc.initWithContentsOfFile(StrToNSStr(
      TPath.Combine(TPath.Combine(TAppPaths.AddinDirectory,'assets'),Name))));
    if Image=nil then Exit;
    try Cursor:=TNSCursor.Wrap(TNSCursor.Alloc.initWithImage(Image,MakeNSRect(2,2,0,0).origin));
    finally Image.release;end;
    if Cursor=nil then Exit;
    if Mode=1 then FJoinCursor:=Cursor else FDetachCursor:=Cursor;
  end;
  Cursor.&set;
{$ENDIF}
  FStackCursorActive:=True;
end;

function TNoteEditorWindow.CursorOnStackTarget(Stacked,Fanned:Boolean):Boolean;
var X,Y,Width:Integer;
{$IFDEF MSWINDOWS}var Point:TPoint; Bounds:TRect;{$ELSE}var Point:NSPoint; Bounds:NSRect;{$ENDIF}
begin
  Result:=False;
  if FGhost or (FCompactView<>0) or not VisibleOnCurrentDesktop then Exit;
{$IFDEF MSWINDOWS}
  if (FForm=nil) or not GetCursorPos(Point) or not GetWindowRect(FForm.Handle,Bounds) then Exit;
  X:=Point.X-Bounds.Left;
  Y:=Point.Y-Bounds.Top;
  Width:=Bounds.Right-Bounds.Left;
  if (Y<0) or (Y>=Bounds.Bottom-Bounds.Top) then Exit;
{$ELSE}
  if FMac=nil then Exit;
  Point:=TNSEvent.OCClass.mouseLocation;
  Bounds:=FMac.FWindow.frame;
  X:=Round(Point.x-Bounds.origin.x);
  Y:=Round(Bounds.origin.y+Bounds.size.height-Point.y);
  Width:=Round(Bounds.size.width);
  if (Y<0) or (Y>=Bounds.size.height) then Exit;
{$ENDIF}
  if (X<0) or (X>=Width) then Exit;
  if Stacked and not FCollapsed then begin
    if Fanned then Result:=X<EnsureRange(Round(Width*0.3),84,Width)
    else Result:=X<44;
  end else Result:=Y<34;
end;

procedure TNoteEditorWindow.Show(Activate:Boolean);
begin
  FWantsFocus:=Activate and not FGhost;
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}Exit;{$ENDIF}
{$IF Defined(MSWINDOWS)}PostMessage(FHandle,SHOW_EDITOR,0,0);{$ELSEIF Defined(MACOS)}FMac.QueueShow;{$ENDIF}
end;
procedure TNoteEditorWindow.Close;
begin
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}Exit;{$ENDIF}
{$IF Defined(MSWINDOWS)}PostMessage(FHandle,CLOSE_EDITOR,0,0);{$ELSEIF Defined(MACOS)}FMac.QueueClose;{$ENDIF}
end;
class function TNoteEditorWindow.DoubleClickIntervalMs:Integer;
begin
{$IFDEF MSWINDOWS}
  Result:=GetDoubleClickTime;
{$ELSE}
  Result:=Round(TNSEvent.OCClass.doubleClickInterval*1000);
{$ENDIF}
end;

procedure TNoteEditorWindow.DesktopWorkArea(out X,Y,Width,Height:Integer);
{$IFDEF MSWINDOWS}
var Bounds:TRect;
{$ELSE}
var Screen:NSScreen; Bounds:NSRect;
{$ENDIF}
begin
{$IFDEF MSWINDOWS}
  if (FForm<>nil) and (FForm.Monitor<>nil) then Bounds:=FForm.Monitor.WorkareaRect
  else Bounds:=Screen.WorkAreaRect;
  X:=Bounds.Left;Y:=Bounds.Top;
  Width:=Bounds.Right-Bounds.Left;Height:=Bounds.Bottom-Bounds.Top;
{$ELSE}
  Screen:=nil;
  if (FMac<>nil) and (FMac.FWindow<>nil) and (FMac.FWindow.screen<>nil) then
    Screen:=TNSScreen.Wrap(FMac.FWindow.screen);
  if Screen=nil then Screen:=TNSScreen.Wrap(TNSScreen.OCClass.mainScreen);
  Bounds:=Screen.visibleFrame;
  X:=Round(Bounds.origin.x);Y:=Round(Bounds.origin.y);
  Width:=Round(Bounds.size.width);Height:=Round(Bounds.size.height);
{$ENDIF}
end;

{$IFDEF MSWINDOWS}
type
  TStickyMonitorInfo = record
    Size:DWORD;
    Frame,Work:TRect;
    Flags:DWORD;
  end;

function StickyMonitorFromPoint(Point:TPoint;Flags:DWORD):THandle;stdcall;
  external 'user32.dll' name 'MonitorFromPoint';
function StickyGetMonitorInfo(Monitor:THandle;var Info:TStickyMonitorInfo):BOOL;stdcall;
  external 'user32.dll' name 'GetMonitorInfoW';
{$ENDIF}

class function TNoteEditorWindow.CursorDropPosition:TStickyDropPosition;
{$IFDEF MSWINDOWS}var Cursor:TPoint;Info:TStickyMonitorInfo;{$ELSE}var Cursor:NSPoint;Bounds,Frame:NSRect;Screens:NSArray;{$ENDIF}
begin
  Result:=Default(TStickyDropPosition);
{$IFDEF MSWINDOWS}
  if not GetCursorPos(Cursor) then Exit;
  const NearestMonitor=2;
  Info.Size:=SizeOf(Info);
  if not StickyGetMonitorInfo(StickyMonitorFromPoint(Cursor,NearestMonitor),Info) then Exit;
  Result.X:=Cursor.X;Result.Y:=Cursor.Y;
  Result.WorkX:=Info.Work.Left;Result.WorkY:=Info.Work.Top;
  Result.WorkWidth:=Info.Work.Right-Info.Work.Left;
  Result.WorkHeight:=Info.Work.Bottom-Info.Work.Top;
{$ELSE}
  Cursor:=TNSEvent.OCClass.mouseLocation;
  Screens:=TNSScreen.OCClass.screens;
  Bounds:=TNSScreen.Wrap(TNSScreen.OCClass.mainScreen).visibleFrame;
  for var I:=0 to Screens.count-1 do begin
    var Screen:=TNSScreen.Wrap(Screens.objectAtIndex(I));
    Frame:=Screen.frame;
    if (Cursor.x>=Frame.origin.x) and (Cursor.x<Frame.origin.x+Frame.size.width) and
      (Cursor.y>=Frame.origin.y) and (Cursor.y<Frame.origin.y+Frame.size.height) then begin
      Bounds:=Screen.visibleFrame;Break;
    end;
  end;
  Result.X:=Round(Cursor.x);Result.Y:=Round(Cursor.y);
  Result.WorkX:=Ceil(Bounds.origin.x);Result.WorkY:=Ceil(Bounds.origin.y);
  Result.WorkWidth:=Floor(Bounds.origin.x+Bounds.size.width)-Result.WorkX;
  Result.WorkHeight:=Floor(Bounds.origin.y+Bounds.size.height)-Result.WorkY;
{$ENDIF}
end;

function TNoteEditorWindow.VisibleOnCurrentDesktop:Boolean;
begin
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}
  Result:=FContextVisible and (FSession.Snapshot.State='open');
{$ELSEIF Defined(MSWINDOWS)}
  Result:=FContextVisible and (FForm<>nil) and IsWindowVisible(FForm.Handle) and not IsIconic(FForm.Handle);
{$ELSEIF Defined(MACOS)}
  Result:=FContextVisible and (FMac<>nil) and FMac.FWindow.isVisible and FMac.FWindow.isOnActiveSpace;
{$ELSE}
  Result:=False;
{$ENDIF}
end;
function TNoteEditorWindow.BlocksBackupRestore:Boolean;
var S:TEditorSnapshot;
begin
  S:=FSession.Snapshot;
  Result:=False;
  if (S.State<>'open') or not FContextVisible then Exit;
  // A queued new window can still contain an editing session. Once ready,
  // use the actual native visibility rather than the retained session state.
  if not S.Ready then Exit(True);
{$IF Defined(MAILNOTES_HTTP_TEST) and not Defined(MAILNOTES_EDITOR_UI_TEST)}
  Result:=True;
{$ELSEIF Defined(MSWINDOWS)}
  Result:=(FForm<>nil) and IsWindowVisible(FForm.Handle);
{$ELSEIF Defined(MACOS)}
  Result:=(FMac<>nil) and FMac.FWindow.isVisible;
{$ENDIF}
end;
procedure TNoteEditorWindow.CapturePreview(const FileName:string);
begin
{$IF Defined(MSWINDOWS)}if FWeb<>nil then FWeb.CapturePreview(FileName);
{$ELSEIF Defined(MACOS)}if FMac<>nil then FMac.CapturePreview(FileName);{$ENDIF}
end;
{$IF Defined(MAILNOTES_STICKY_TEST)}
function TNoteEditorWindow.TestImageFile(const Path:string):Boolean;
begin Result:=AcceptFiles([Path]);end;
function TNoteEditorWindow.TestClipboardImage(const Data:TBytes):Boolean;
{$IFDEF MACOS}var Board:NSPasteboard;D:NSData;{$ENDIF}
begin
{$IFDEF MACOS}
  Board:=TNSPasteboard.Wrap(TNSPasteboard.OCClass.pasteboardWithName(StrToNSStr('de.mailnotes.test.'+TGUID.NewGuid.ToString)));Board.clearContents;
  try D:=TNSData.Wrap(TNSData.OCClass.dataWithBytes(@Data[0],Length(Data)));Board.setData(D,StrToNSStr('public.png'));Result:=FMac.PasteImage(Board);finally Board.clearContents;end;
{$ELSE}DeliverImage('image/png',Data,'clipboard-test.png');Result:=True;{$ENDIF}
end;
function TNoteEditorWindow.TestContextSpaces:Boolean;
begin
{$IFDEF MACOS}
  if FDesktopNote and not FBorderless then Exit((FMac.FWindow.collectionBehavior and (1 shl 1))<>0);
  if FContextAttached then Result:=(FMac.FWindow.collectionBehavior and ((1 shl 0) or (1 shl 8)))=((1 shl 0) or (1 shl 8))
  else Result:=FMac.FWindow.collectionBehavior=FMac.FOriginalCollectionBehavior;
{$ELSE}Result:=True;{$ENDIF}
end;
function TNoteEditorWindow.TestForeground:Boolean;
begin
{$IFDEF MSWINDOWS}Result:=(FForm<>nil) and (GetForegroundWindow=FForm.Handle);{$ELSE}Result:=False;{$ENDIF}
end;
function TNoteEditorWindow.TestVisible:Boolean;
begin
{$IFDEF MSWINDOWS}Result:=(FForm<>nil) and IsWindowVisible(FForm.Handle);
{$ELSE}Result:=(FMac<>nil) and FMac.FWindow.isVisible;{$ENDIF}
end;
function TNoteEditorWindow.TestWindowFrame:Boolean;
{$IFDEF MSWINDOWS}var R:TRect;P:TPoint;{$ELSE}var App:NSApplication;E:NSEvent;Deadline:UInt64;{$ENDIF}
begin
{$IFDEF MSWINDOWS}
  Result:=False;if (FForm=nil) or not FBorderless then Exit;GetWindowRect(FForm.Handle,R);
  Result:=((GetWindowLongPtr(FForm.Handle,GWL_STYLE) and WS_CAPTION)=0) and
    (SendMessage(FForm.Handle,WM_NCHITTEST,0,MakeLParam(R.Right-2,R.Bottom-2))=HTBOTTOMRIGHT) and
    ((GetWindowLongPtr(FForm.Handle,GWL_EXSTYLE) and WS_EX_TOOLWINDOW)<>0) and
    ((GetWindowLongPtr(FForm.Handle,GWL_EXSTYLE) and WS_EX_APPWINDOW)=0);
  P:=Point(FForm.ClientWidth-2,FForm.ClientHeight-2);
  Result:=Result and (ChildWindowFromPointEx(FForm.Handle,P,CWP_SKIPINVISIBLE)=FForm.Handle);
{$ELSE}
  Result:=(FMac<>nil) and FMac.FBorderlessEnabled and ((FMac.FWindow.styleMask and (1 shl 15))<>0) and (FMac.FWindow.titleVisibility=1) and (FMac.FHiddenTitlebar<>nil) and FMac.FHiddenTitlebar.isHidden
    and ((FMac.FWindow.styleMask and NSResizableWindowMask)<>0) and FMac.FWindow.canBecomeKeyWindow;
  if not Result or (FMac.FEventMonitor=nil) then Exit(False);
  App:=TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication);FMac.FTestingMouse:=True;
  E:=TNSEvent.Wrap(TNSEvent.OCClass.mouseEventWithType(NSLeftMouseDown,MakeNSRect(100,200,0,0).origin,0,TThread.GetTickCount64/1000,FMac.FWindow.windowNumber,nil,1,1,1));App.postEvent(E,False);
  E:=TNSEvent.Wrap(TNSEvent.OCClass.mouseEventWithType(NSLeftMouseUp,MakeNSRect(100,200,0,0).origin,0,TThread.GetTickCount64/1000,FMac.FWindow.windowNumber,nil,2,1,0));App.postEvent(E,False);
  Deadline:=TThread.GetTickCount64+800;
  repeat
    E:=App.nextEventMatchingMask(NSAnyEventMask,TNSDate.Wrap(TNSDate.OCClass.dateWithTimeIntervalSinceNow(0.02)),NSDefaultRunLoopMode,True);
    if E<>nil then App.sendEvent(E);CheckSynchronize(0);
  until TThread.GetTickCount64>=Deadline;
  FMac.FTestingMouse:=False;Result:=FMac.FLastMouseDown<>nil;
  E:=TNSEvent.Wrap(TNSEvent.OCClass.keyEventWithType(NSKeyDown,MakeNSRect(0,0,0,0).origin,NSCommandKeyMask,TThread.GetTickCount64/1000,FMac.FWindow.windowNumber,nil,StrToNSStr('a'),StrToNSStr('a'),False,0));
  Result:=Result and FMac.performKeyEquivalent(E);


{$ENDIF}
end;
{$ENDIF}
function AreImageFiles(const Paths: TArray<string>): Boolean;
begin
  for var Path in Paths do
    if not MatchText(TPath.GetExtension(Path), ['.png', '.jpg', '.jpeg']) then Exit(False);
  Result := True;
end;

function TNoteEditorWindow.CanAcceptFiles(const Paths:TArray<string>):Boolean;
begin
  Result:=(Length(Paths)>0) and (FSession.Snapshot.State='open') and not FSession.Snapshot.CloseRequested;
  if not Result or not FDesktopNote then Exit;
  if not FSession.Snapshot.Ready then Exit(False);
  if Assigned(FAddFileLinks) then Exit(True);
  Result := AreImageFiles(Paths);
end;
procedure TNoteEditorWindow.DeliverImage(const MediaType:string;const Data:TBytes;const Name:string);
var D:TJSONObject;Script:string;S:TEditorSnapshot;
begin
  S:=FSession.Snapshot;if (S.State<>'open') or S.CloseRequested or not S.Ready then raise Exception.Create(RSNoteEditorWindowDieHaftnotizIstNochNichtBereit);
  if (Length(Data)=0) or (Length(Data)>5*1024*1024) then raise Exception.Create(RSNoteEditorWindowDasBildDarfHoechstens5MiB);
  D:=TJSONObject.Create.AddPair('mediaType',MediaType).AddPair('name',Name).AddPair('dataBase64',TNetEncoding.Base64.EncodeBytesToString(Data));
  try Script:='document.dispatchEvent(new CustomEvent("mailnotes-native-image",{detail:'+D.ToJSON+'}));';finally D.Free;end;
{$IFDEF MSWINDOWS}if FWeb<>nil then FWeb.ExecuteScript(Script);
{$ELSE}if FMac<>nil then FMac.FWeb.evaluateJavaScript(StrToNSStr(Script),nil);{$ENDIF}
end;
function TNoteEditorWindow.AcceptFiles(const Paths:TArray<string>):Boolean;
begin
  Result:=False;if not CanAcceptFiles(Paths) then Exit;
  if not FDesktopNote then Exit(FSession.AcceptFiles(Paths));
  if not AreImageFiles(Paths) then Exit(SaveFileLinks(Paths));
  try
    for var P in Paths do begin
      if not TFile.Exists(P) or (TFile.GetSize(P)>5*1024*1024) then raise Exception.Create(RSNoteEditorWindowBildFehltOderIstGroesserAls);
      var Media:='image/jpeg';if SameText(TPath.GetExtension(P),'.png') then Media:='image/png';
      DeliverImage(Media,TFile.ReadAllBytes(P),TPath.GetFileName(P));
    end;
    Result:=True;
  except on E:Exception do FSession.FilesSaved(FSession.Snapshot.Token,E.Message,False);end;
end;
function TNoteEditorWindow.SaveFileLinks(const Paths: TArray<string>): Boolean;
var S: TEditorSnapshot; Count: Integer;
begin
  Result := False;
  S := FSession.Snapshot;
  if not Assigned(FAddFileLinks) or (S.State <> 'open') or S.CloseRequested or not S.Ready then Exit;
  try
    Count := FAddFileLinks(Paths);
    if Count = 0 then FSession.FilesSaved(S.Token, AgentText('Diese Dateien sind bereits verknüpft.'), False)
    else FSession.FilesSaved(S.Token, Count.ToString + RSNoteEditorWindowDateiEnVerknupft, True);
    Result := True;
  except
    on E: Exception do FSession.FilesSaved(S.Token, E.Message, False);
  end;
end;

procedure TNoteEditorWindow.PickFileLinks;
var S, Current: TEditorSnapshot; Paths: TArray<string>;
begin
  S := FSession.Snapshot;
  if not Assigned(FAddFileLinks) or (S.State <> 'open') or S.CloseRequested or not S.Ready then Exit;
{$IFDEF MSWINDOWS}
  if FForm = nil then Exit;
  Paths := PickWindowsFileLinks(FForm.Handle);
{$ELSEIF Defined(MACOS)}
  Paths := PickMacFileLinks;
{$ENDIF}
  Current := FSession.Snapshot;
  if (Length(Paths) > 0) and (Current.Token = S.Token) then SaveFileLinks(Paths);
end;

procedure TNoteEditorWindow.PickImage;
{$IFDEF MSWINDOWS}var Dialog:TOpenDialog;
{$ELSE}var Panel:NSOpenPanel;Types:NSArray;Items:array[0..2]of Pointer;{$ENDIF}
begin
  if not FDesktopNote or not FSession.Snapshot.Ready or (FSession.Snapshot.State<>'open') then Exit;
{$IFDEF MSWINDOWS}
  Dialog:=TOpenDialog.Create(nil);
  try Dialog.Title:=RSNoteEditorWindowBildEinfuegen;Dialog.Filter:='Bilder (*.png;*.jpg;*.jpeg)|*.png;*.jpg;*.jpeg';Dialog.Options:=[ofFileMustExist,ofPathMustExist,ofEnableSizing];
    if Dialog.Execute(FForm.Handle) then AcceptFiles([Dialog.FileName]);
  finally Dialog.Free;end;
{$ELSE}
  Panel:=TNSOpenPanel.Wrap(TNSOpenPanel.OCClass.openPanel);Panel.setTitle(StrToNSStr(RSNoteEditorWindowBildEinfuegen));
  Panel.setCanChooseFiles(True);Panel.setCanChooseDirectories(False);Panel.setAllowsMultipleSelection(False);
  Items[0]:=(StrToNSStr('png') as ILocalObject).GetObjectID;Items[1]:=(StrToNSStr('jpg') as ILocalObject).GetObjectID;Items[2]:=(StrToNSStr('jpeg') as ILocalObject).GetObjectID;
  Types:=TNSArray.Wrap(TNSArray.OCClass.arrayWithObjects(@Items[0],3));Panel.setAllowedFileTypes(Types);
  if (Panel.runModal=1) and (Panel.URL<>nil) then AcceptFiles([NSStrToStr(Panel.URL.path)]);
{$ENDIF}
end;
function TNoteEditorWindow.HandleDiscardNavigation(const URL: string): Boolean;
begin
  Result := URL = 'about:blank#mailnotes-discard';
  if Result and Assigned(FOnDiscard) then
    FOnDiscard(FSession.Snapshot.Token);
end;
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
begin
  var Paths := DropPaths(dataObj);
  FDropEffect := DROPEFFECT_NONE;
  if FOwner.CanAcceptFiles(Paths) then begin
    FDropEffect := DROPEFFECT_LINK;
    if FOwner.FDesktopNote and AreImageFiles(Paths) then FDropEffect := DROPEFFECT_COPY;
  end;
  dwEffect := FDropEffect;
  Result := S_OK;
end;
function TEditorFileDrop.DragOver(grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;
begin dwEffect := FDropEffect; Result := S_OK; end;
function TEditorFileDrop.DragLeave:HResult;
begin FDropEffect := DROPEFFECT_NONE; Result := S_OK; end;
function TEditorFileDrop.Drop(const dataObj:IDataObject;grfKeyState:Longint;pt:TPoint;var dwEffect:Longint):HResult;
begin
  var Paths := DropPaths(dataObj);
  dwEffect := DROPEFFECT_NONE;
  if FOwner.AcceptFiles(Paths) then begin
    dwEffect := DROPEFFECT_LINK;
    if FOwner.FDesktopNote and AreImageFiles(Paths) then dwEffect := DROPEFFECT_COPY;
  end;
  Result := S_OK;
end;
procedure TNoteEditorWindow.MessageHandler(var Message:TMessage);
var P:TPoint;
begin
  try
    if Message.Msg=SHOW_EDITOR then ShowEditor else if Message.Msg=CLOSE_EDITOR then CloseEditor
    else if Message.Msg=WM_USER+183 then begin
      if (FForm<>nil) and FBorderless and (GetAsyncKeyState(VK_LBUTTON)<0) then begin
        var Before:=FSession.Snapshot;
        GetCursorPos(P);ReleaseCapture;
        FDraggingPaper:=FCompactView=0;
        try
          SendMessage(FForm.Handle,WM_NCLBUTTONDOWN,HTCAPTION,MakeLParam(P.X,P.Y));
        finally
          if FDraggingPaper and Assigned(FOnPaperDrag) then FOnPaperDrag(False);
          FDraggingPaper:=False;
        end;
        var After:=FSession.Snapshot;
        if (FCompactView=0) and Assigned(FOnPaperDrop) and
          ((Before.WindowX<>After.WindowX) or (Before.WindowY<>After.WindowY)) then FOnPaperDrop;
      end;
    end else begin Message.Result:=DefWindowProc(FHandle,Message.Msg,Message.WParam,Message.LParam);Exit;end;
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
    EnsureRuntime;FForm:=TStickyHostForm.CreateNew(nil);TStickyHostForm(FForm).EditorOwner:=Self;FForm.Icon.LoadFromResourceName(HInstance,'MN_BASE_COLOR');FForm.Caption:='MailNotes';if FBorderless then FForm.BorderStyle:=bsNone;FForm.Width:=1000;FForm.Height:=760;
    if FDesktopNote then begin if FBorderless then begin FForm.Constraints.MinWidth:=StickyMinWidth;FForm.Constraints.MinHeight:=StickyMinHeight;end else begin FForm.Constraints.MinWidth:=300;FForm.Constraints.MinHeight:=240;end;end else begin FForm.Constraints.MinWidth:=620;FForm.Constraints.MinHeight:=480;end;if FDesktopNote then FForm.Position:=poDesigned else FForm.Position:=poScreenCenter;FForm.OnCloseQuery:=CloseQuery;FForm.OnResize:=BoundsChanged;
    if FBorderless then begin SetWindowLongPtr(FForm.Handle,GWL_STYLE,GetWindowLongPtr(FForm.Handle,GWL_STYLE) or WS_THICKFRAME);SetWindowPos(FForm.Handle,0,0,0,0,0,SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_FRAMECHANGED);end;
    FWeb:=TEdgeBrowser.Create(FForm);FWeb.Parent:=FForm;FWeb.Align:=alClient;
    FWeb.UserDataFolder:=TPath.Combine(ExtractFilePath(TAppPaths.ConfigFile),'EditorWebView');
    FWeb.OnCreateWebViewCompleted:=WebCreated;FWeb.OnNavigationCompleted:=Navigated;FWeb.OnNavigationStarting:=Navigating;FWeb.OnNewWindowRequested:=NewWindow;
  end;
  if FDesktopNote then begin
    FForm.Constraints.MaxWidth:=0;FForm.Constraints.MaxHeight:=0;
    if FCompactView>0 then begin
      FForm.Constraints.MinWidth:=S.WindowWidth;FForm.Constraints.MinHeight:=S.WindowHeight;
      FForm.Constraints.MaxWidth:=S.WindowWidth;FForm.Constraints.MaxHeight:=S.WindowHeight;
    end else begin
      if FBorderless then FForm.Constraints.MinWidth:=StickyMinWidth else FForm.Constraints.MinWidth:=300;
      if FCollapsed then begin FForm.Constraints.MinHeight:=32;FForm.Constraints.MaxHeight:=S.WindowHeight;end
      else if FBorderless then FForm.Constraints.MinHeight:=StickyMinHeight
      else FForm.Constraints.MinHeight:=240;
    end;
  end;
  // WebView2 owns its child HWND: leave real native edge pixels for hit testing.
  // Otherwise the parent's correct WM_NCHITTEST is never reached by the mouse.
  if FBorderless then begin
    FForm.Color:=FPaperColor;
    var Edge:=MulDiv(6,FForm.CurrentPPI,96);
    if (FCompactView>0) or FToolbarPopup then Edge:=0;
    FForm.Padding.Left:=Edge;FForm.Padding.Right:=Edge;
    if FCollapsed then begin FForm.Padding.Top:=0;FForm.Padding.Bottom:=0;end
    else begin FForm.Padding.Top:=Edge;FForm.Padding.Bottom:=Edge;end;
  end;
  if FDesktopNote and (S.WindowWidth>0) and ((FLoadedURL='') or FApplyBounds) then begin
    var R:=Screen.DesktopRect;var X:=S.WindowX;var Y:=S.WindowY;
    var Inset:=40;if FCompactView>0 then Inset:=8;
    if (X+S.WindowWidth<R.Left+Inset) or (X>R.Right-Inset) then X:=R.Left+80;
    if (Y+S.WindowHeight<R.Top+8) or (Y>R.Bottom-Inset) then Y:=R.Top+80;
    FForm.SetBounds(X,Y,S.WindowWidth,S.WindowHeight);FApplyBounds:=False;
  end;
  if FDesktopNote then begin if S.Topmost then SetWindowPos(FForm.Handle,HWND_TOPMOST,0,0,0,0,SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE) else SetWindowPos(FForm.Handle,HWND_NOTOPMOST,0,0,0,0,SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);end;
  if FDesktopNote then begin
    SetDesktopAppearance(FOpacity,FGhost);
    if FBorderless then ApplySurfaceTransparency(FDeleteEffect or FToolbarPopup or (FCompactView in [2,3]));
  end;
  FForm.Caption:='MailNotes - '+S.Subject;if FContextVisible then begin if FWantsFocus then begin FForm.Show;FForm.BringToFront;end else begin FBlockActivation:=True;try FForm.Visible:=True;ShowWindow(FForm.Handle,SW_SHOWNOACTIVATE);finally FBlockActivation:=False;end;end;end;if FContextVisible and FWantsFocus then SetForegroundWindow(FForm.Handle);
  if FLoadedURL<>S.URL then begin FLoadedURL:=S.URL;FWeb.Navigate(S.URL);end;
end;
procedure TNoteEditorWindow.BoundsChanged(Sender:TObject);
var S:TEditorSnapshot;
begin
  if FDesktopNote and (FForm<>nil) then begin
    S:=FSession.Snapshot;
    FSession.SetWindowState(FForm.Left,FForm.Top,FForm.Width,FForm.Height,S.Topmost);
    if FDraggingPaper and Assigned(FOnPaperDrag) then FOnPaperDrag(True);
  end;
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
  if Winapi.Windows.Failed(AResult) then begin FSession.Fail(RSNoteEditorWindowWebView2KonnteNichtGestartetWerdenBitte);Exit;end;
  if Supports(FWeb.ControllerInterface,ICoreWebView2Controller4,C) then C.Set_AllowExternalDrop(0);
  if FDesktopNote and FBorderless then ApplySurfaceTransparency(FDeleteEffect or FToolbarPopup or (FCompactView in [2,3]));
  AttachDropTargets;
end;
procedure TNoteEditorWindow.Navigating(Sender:TCustomEdgeBrowser;Args:TNavigationStartingEventArgs);
var URI:PWideChar;
begin
  URI:=nil;Args.ArgsInterface.Get_uri(URI);
  try if not AllowNavigation(string(URI)) then begin Args.ArgsInterface.Set_Cancel(1);if not HandleDiscardNavigation(string(URI)) then OpenExternal(string(URI));end;
  finally CoTaskMemFree(URI);end;
  AttachDropTargets;
end;
procedure TNoteEditorWindow.Navigated(Sender:TCustomEdgeBrowser;IsSuccess:Boolean;WebErrorStatus:COREWEBVIEW2_WEB_ERROR_STATUS);
begin AttachDropTargets;if not IsSuccess and (WebErrorStatus<>COREWEBVIEW2_WEB_ERROR_STATUS_OPERATION_CANCELED) and (FSession.Snapshot.State='open') then FSession.Fail(RSNoteEditorWindowEditorKonnteNichtGeladenWerdenWebView2+IntToStr(Ord(WebErrorStatus))+').');end;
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
function MacBoardPaths(Board:NSPasteboard):TArray<string>;
var URLs:NSArray;Types:array[0..0]of Pointer;URL:NSURL;L:TList<string>;
begin
  Result:=nil;if Board=nil then Exit;
  Types[0]:=(TNSURL.OCClass as ILocalObject).GetObjectID;
  URLs:=Board.readObjectsForClasses(TNSArray.Wrap(TNSArray.OCClass.arrayWithObjects(@Types[0],1)),nil);
  if URLs=nil then Exit;
  L:=TList<string>.Create;
  try for var I:=0 to URLs.count-1 do begin URL:=TNSURL.Wrap(URLs.objectAtIndex(I));if URL.isFileURL then L.Add(NSStrToStr(URL.path));end;Result:=L.ToArray;finally L.Free;end;
end;
function MacBoardHasImage(Board:NSPasteboard):Boolean;
var Types:NSArray;Items:array[0..2]of Pointer;
begin
  if Board=nil then Exit(False);
  Items[0]:=(StrToNSStr('public.png') as ILocalObject).GetObjectID;Items[1]:=(StrToNSStr('public.jpeg') as ILocalObject).GetObjectID;Items[2]:=(StrToNSStr('public.tiff') as ILocalObject).GetObjectID;
  Types:=TNSArray.Wrap(TNSArray.OCClass.arrayWithObjects(@Items[0],3));Result:=Board.availableTypeFromArray(Types)<>nil;
end;
function MacDropPaths(Sender:Pointer):TArray<string>;
begin Result:=MacBoardPaths(TNSDraggingInfo.Wrap(Sender).draggingPasteboard);end;
type
  PStickyMonitorDescriptor=^TStickyMonitorDescriptor;
  TStickyMonitorDescriptor=record Reserved,Size:NativeUInt;Signature:PAnsiChar;end;
  PStickyMonitorBlock=^TStickyMonitorBlock;
  TStickyMonitorBlock=record Isa:Pointer;Flags,Reserved:Integer;Invoke:Pointer;Descriptor:PStickyMonitorDescriptor;Owner:Pointer;end;
var GStickyMonitorDescriptor:TStickyMonitorDescriptor;
function StickyMonitorInvoke(Block:PStickyMonitorBlock;Event:Pointer):Pointer;cdecl;
var Owner:TMacNoteEditor;
begin
  Result:=Event;
  try
    Owner:=TMacNoteEditor(Block.Owner);
    if (Owner<>nil) and (Event<>nil) then begin
      var MouseEvent:=TNSEvent.Wrap(Event);
      Owner.HandleMouseEvent(MouseEvent);
      // The agent already moved the note and set the cursor. Letting WebKit handle
      // the same drag event can replace the native cursor with the title grip.
      if Owner.FStickyDragging and (MouseEvent.&type=NSLeftMouseDragged) then Result:=nil;
{$IF Defined(MAILNOTES_STICKY_TEST)}if Owner.FTestingMouse then Result:=nil;{$ENDIF}
    end;
  except on E:Exception do TMNDiagnostics.Error('StickyWindow',E.ClassName+': '+E.Message);end;
end;
const MNFullSizeContentViewMask=1 shl 15;
procedure HideStickyTitlebar(Owner:TMacNoteEditor);
var Button:NSButton;View,Parent:NSView;
  function ParentView(V:NSView):NSView;
  begin Result:=nil;if (V<>nil) and (V.superview<>nil) then Result:=TNSView.Wrap(V.superview);end;
  function ContainsWeb(Candidate:NSView):Boolean;
  var P:NSView;
  begin
    Result:=False;P:=Owner.FWeb;
    while P<>nil do begin
      if (P as ILocalObject).GetObjectID=(Candidate as ILocalObject).GetObjectID then Exit(True);
      P:=ParentView(P);
    end;
  end;
begin
  Owner.FWindow.setTitleVisibility(1);Owner.FWindow.setTitlebarAppearsTransparent(True);
  Button:=Owner.FWindow.standardWindowButton(NSWindowCloseButton);
  if Button<>nil then begin
    View:=nil;if Button.superview<>nil then View:=TNSView.Wrap(Button.superview);
    while View<>nil do begin
      Parent:=ParentView(View);if (Parent=nil) or ContainsWeb(Parent) then Break;
      View:=Parent;
    end;
    if (View=nil) or ContainsWeb(View) then
      raise Exception.Create(RSNoteEditorWindowDieNativeTitelleisteKonnteNichtAusgeblendet);
    View.setHidden(True);View.retain;Owner.FHiddenTitlebar:=View;
  end;
end;

procedure MakeStickyWindow(Owner:TMacNoteEditor);
var Block:TStickyMonitorBlock;Mask:UInt64;
begin
  Owner.FStickyWindowStyle:=Owner.FWindow.styleMask or MNFullSizeContentViewMask;
  Owner.FWindow.setStyleMask(Owner.FStickyWindowStyle);
  HideStickyTitlebar(Owner);
  // An explicit Blocks-ABI literal avoids Delphi marshalling a returning block.
  // AppKit copies the stack block; only the raw owner pointer is captured, and
  // the monitor is removed synchronously before that owner is destroyed.
  GStickyMonitorDescriptor.Reserved:=0;GStickyMonitorDescriptor.Size:=SizeOf(Block);GStickyMonitorDescriptor.Signature:='@16@?0@8';
  FillChar(Block,SizeOf(Block),0);Block.Isa:=dlsym(RTLD_DEFAULT,'_NSConcreteStackBlock');
  if Block.Isa=nil then raise Exception.Create(RSNoteEditorWindowDerNativeMausmonitorIstNichtVerfuegbar);
  Block.Flags:=1 shl 30;Block.Invoke:=@StickyMonitorInvoke;Block.Descriptor:=@GStickyMonitorDescriptor;Block.Owner:=Owner;
  Mask:=NSLeftMouseDownMask or NSLeftMouseDraggedMask or NSLeftMouseUpMask;
  Owner.FEventMonitor:=TMailNotesEvents.Wrap((TNSEvent.OCClass as ILocalObject).GetObjectID).addLocalMonitorForEventsMatchingMask(Mask,@Block);
  if Owner.FEventMonitor=nil then raise Exception.Create(RSNoteEditorWindowDerNativeMausmonitorKonnteNichtAngemeldet);
  Owner.FBorderlessEnabled:=True;
end;
procedure TMacNoteEditor.UpdateCompactWindowStyle;
var Style:NSUInteger;
begin
  if not FBorderlessEnabled then Exit;
  Style:=FStickyWindowStyle;
  if FOwner.FCompactView>0 then Style:=0;
  if FWindow.styleMask=Style then Exit;
  if FHiddenTitlebar<>nil then begin
    FHiddenTitlebar.release;
    FHiddenTitlebar:=nil;
  end;
  FWindow.setStyleMask(Style);
  FWindow.setMovable(FOwner.FCompactView=0);
  FWindow.setHasShadow(not (FOwner.FCompactView in [2,3]));
  if FOwner.FCompactView=0 then HideStickyTitlebar(Self);
end;

function TMacNoteEditor.acceptsFirstMouse(event:NSEvent):Boolean;
begin
  Result:=(FOwner.FDesktopNote and FOwner.FBorderless and not FOwner.FGhost) or WKWebView(Super).acceptsFirstMouse(event);
end;

procedure TMacNoteEditor.HandleMouseEvent(Event:NSEvent);
begin
  if Event=nil then Exit;
  if FDraggedTab<>'' then begin
    if (Event.&type=NSLeftMouseDragged) or (Event.&type=NSLeftMouseUp) then begin
      var Cursor:=TNSEvent.OCClass.mouseLocation;
      var Frame:=FWindow.frame;
      var X:=Cursor.x-Frame.origin.x;
      var Y:=Frame.origin.y+Frame.size.height-Cursor.y;
      var Outside:=(Sqr(Cursor.x-FDraggedTabOrigin.x)+Sqr(Cursor.y-FDraggedTabOrigin.y)>=144) and
        ((X<FDraggedTabBounds.origin.x) or (Y<FDraggedTabBounds.origin.y) or
         (X>FDraggedTabBounds.origin.x+FDraggedTabBounds.size.width) or
         (Y>FDraggedTabBounds.origin.y+FDraggedTabBounds.size.height));
      if Event.&type=NSLeftMouseUp then begin
        var Member:=FDraggedTab;
        FDraggedTab:='';
        FOwner.SetStackCursor(0,False);
        if Outside and Assigned(FOwner.FOnTabDrop) then FOwner.FOnTabDrop(Member);
      end else if Outside then FOwner.SetStackCursor(2,True)
      else FOwner.SetStackCursor(0,True);
    end else if Event.&type=NSLeftMouseDown then begin
      FDraggedTab:='';
      FOwner.SetStackCursor(0,False);
    end;
  end;
  if FStickyDragging then begin
    if Event.&type=NSLeftMouseDragged then MoveStickyWindowWithMouse
    else if Event.&type=NSLeftMouseUp then begin
      MoveStickyWindowWithMouse;
      FStickyDragging:=False;
      if Assigned(FOwner.FOnPaperDrag) then FOwner.FOnPaperDrag(False);
      var After:=FWindow.frame.origin;
      if (FOwner.FCompactView=0) and Assigned(FOwner.FOnPaperDrop) and
        ((FDragOrigin.x<>After.x) or (FDragOrigin.y<>After.y)) then FOwner.FOnPaperDrop();
    end;
  end;
  if (Event.&type=NSLeftMouseDown) and (Event.windowNumber=FWindow.windowNumber) then begin
    if FStickyDragging and Assigned(FOwner.FOnPaperDrag) then FOwner.FOnPaperDrag(False);
    FStickyDragging:=False;
    if FLastMouseDown<>nil then FLastMouseDown.release;
    FLastMouseDown:=Event;FLastMouseDown.retain;
  end;
end;

procedure TMacNoteEditor.MoveStickyWindowWithMouse;
var Cursor,Offset:NSPoint;
begin
  Cursor:=TNSEvent.OCClass.mouseLocation;
  Offset:=FLastMouseDown.locationInWindow;
  FWindow.setFrameOrigin(MakeNSRect(Cursor.x-Offset.x,Cursor.y-Offset.y,0,0).origin);
  if (FOwner.FCompactView=0) and Assigned(FOwner.FOnPaperDrag) then FOwner.FOnPaperDrag(True);
end;

function TMacNoteEditor.GetObjectiveCClass:PTypeInfo;
begin Result:=TypeInfo(IMailNotesEditorWebView);end;
function TMacStickyHostWindow.GetObjectiveCClass:PTypeInfo;
begin Result:=TypeInfo(IMailNotesStickyHost);end;

constructor TMacStickyHostWindow.Create;
begin
  inherited Create;
  UpdateObjectID(NSWindow(Super).initWithContentRect(MakeNSRect(0,0,420,448),
    NSTitledWindowMask or NSClosableWindowMask or NSMiniaturizableWindowMask or NSResizableWindowMask,
    NSBackingStoreBuffered,False));
end;

function TMacStickyHostWindow.canBecomeKeyWindow:Boolean;
begin Result:=True;end;

constructor TMacNoteEditor.Create(Owner:TNoteEditorWindow);
var Config:WKWebViewConfiguration;Types:NSArray;IDs:array[0..3]of Pointer;Frame:CGRect;
begin
  FOwner:=Owner;inherited Create;Config:=TWKWebViewConfiguration.Create;
  FScriptController := Config.userContentController;
  Frame:=CGRectMake(0,0,420,448);UpdateObjectID(WKWebView(Super).initWithFrame(Frame,Config));Config.release;
  FWeb:=TWKWebView.Wrap(GetObjectID);FWeb.setNavigationDelegate(GetObjectID);
  FScriptController.addScriptMessageHandler(GetObjectID, StrToNSStr('mailnotesDiscard'));
  FScriptController.addScriptMessageHandler(GetObjectID, StrToNSStr('mailnotesStackTab'));
  FWeb.setAutoresizingMask(NSViewWidthSizable or NSViewHeightSizable);
  FHostWindow:=TMacStickyHostWindow.Create;
  FWindow:=TNSWindow.Wrap(FHostWindow.GetObjectID);
  FOriginalCollectionBehavior:=FWindow.collectionBehavior;FWindow.setTabbingMode(NSWindowTabbingModeDisallowed);FWindow.setReleasedWhenClosed(False);FWindow.setDelegate(Self);FWindow.setContentView(FWeb);FWindow.setMinSize(MakeNSRect(0,0,300,240).size);
  IDs[0]:=(StrToNSStr('public.file-url') as ILocalObject).GetObjectID;
  IDs[1]:=(StrToNSStr('public.png') as ILocalObject).GetObjectID;IDs[2]:=(StrToNSStr('public.jpeg') as ILocalObject).GetObjectID;IDs[3]:=(StrToNSStr('public.tiff') as ILocalObject).GetObjectID;
  Types:=TNSArray.Wrap(TNSArray.OCClass.arrayWithObjects(@IDs[0],4));FWeb.registerForDraggedTypes(Types);
end;
procedure TMacNoteEditor.receiveEditorMessage(controller: WKUserContentController; message: WKScriptMessage);
begin
  if (message=nil) or (message.frameInfo=nil) or not message.frameInfo.isMainFrame then Exit;
  if NSStrToStr(message.name)='mailnotesDiscard' then FOwner.HandleDiscardNavigation('about:blank#mailnotes-discard')
  else if (NSStrToStr(message.name)='mailnotesStackTab') and FBorderlessEnabled and
    (FLastMouseDown<>nil) and (message.body<>nil) and ((TNSEvent.OCClass.pressedMouseButtons and 1)<>0) then begin
    var Parts:=NSStrToStr(TNSString.Wrap(message.body)).Split([':']);
    if (Length(Parts)<>5) or (Length(Parts[0])<>36) then Exit;
    var Left,Top,Right,Bottom:Integer;
    if not TryStrToInt(Parts[1],Left) or not TryStrToInt(Parts[2],Top) or
       not TryStrToInt(Parts[3],Right) or not TryStrToInt(Parts[4],Bottom) then Exit;
    FDraggedTabBounds:=MakeNSRect(Left,Top,Right-Left,Bottom-Top);
    FDraggedTab:=Parts[0];
    FDraggedTabOrigin:=FWindow.frame.origin;
    var Offset:=FLastMouseDown.locationInWindow;
    FDraggedTabOrigin.x:=FDraggedTabOrigin.x+Offset.x;
    FDraggedTabOrigin.y:=FDraggedTabOrigin.y+Offset.y;
  end;
end;
destructor TMacNoteEditor.Destroy;
begin
  if FScriptController <> nil then begin
    FScriptController.removeScriptMessageHandlerForName(StrToNSStr('mailnotesDiscard'));
    FScriptController.removeScriptMessageHandlerForName(StrToNSStr('mailnotesStackTab'));
    FScriptController := nil;
  end;
  if FEventMonitor<>nil then begin TNSEvent.OCClass.removeMonitor(FEventMonitor);FEventMonitor:=nil;end;if FWeb<>nil then begin FWeb.setNavigationDelegate(nil);FWeb.unregisterDraggedTypes;end;if FWindow<>nil then begin FWindow.setDelegate(nil);FWindow.orderOut(nil);if FLastMouseDown<>nil then begin FLastMouseDown.release;FLastMouseDown:=nil;end;FWindow:=nil;end;FHostWindow.Free;if FHiddenTitlebar<>nil then FHiddenTitlebar.release;inherited;end;
function TMacNoteEditor.PasteImage(Board:NSPasteboard):Boolean;
var Data:NSData;Bitmap:NSBitmapImageRep;Bytes:TBytes;Media:string;
begin
  Result:=False;if not FOwner.FDesktopNote or (Board=nil) then Exit;
  Media:='image/png';Data:=Board.dataForType(StrToNSStr('public.png'));
  if Data=nil then begin Data:=Board.dataForType(StrToNSStr('public.jpeg'));if Data<>nil then Media:='image/jpeg';end;
  if Data=nil then begin
    var TIFF:=Board.dataForType(StrToNSStr('public.tiff'));
    if TIFF<>nil then begin
      Bitmap:=TNSBitmapImageRep.Wrap(TNSBitmapImageRep.Alloc.initWithData(TIFF));
      if Bitmap<>nil then try Data:=Bitmap.representationUsingType(NSPNGFileType,nil);finally Bitmap.release;end;
    end;
  end;
  if Data=nil then begin var Paths:=MacBoardPaths(Board);if FOwner.CanAcceptFiles(Paths) then Exit(FOwner.AcceptFiles(Paths));Exit;end;
  Result:=True;
  try
    if Data.length>5*1024*1024 then raise Exception.Create(RSNoteEditorWindowDasBildDarfHoechstens5MiB);
    SetLength(Bytes,Data.length);if Length(Bytes)>0 then Data.getBytes(@Bytes[0],Length(Bytes));
    FOwner.DeliverImage(Media,Bytes,'Zwischenablage');
  except on E:Exception do FOwner.Session.FilesSaved(FOwner.Session.Snapshot.Token,E.Message,False);end;
end;
procedure TMacNoteEditor.QueueShow;
begin FWeb.performSelectorOnMainThread(sel_getUid('showEditor'),nil,False);end;
function TMacNoteEditor.performKeyEquivalent(event: NSEvent): Boolean;
var Flags: NSUInteger; Key: string; Actions: IMailNotesWebEditActions;
begin
  if (event <> nil) and (event.&type = NSKeyDown) then begin
    Flags := event.modifierFlags and (NSCommandKeyMask or NSControlKeyMask or NSAlternateKeyMask or NSShiftKeyMask);
    Key := LowerCase(NSStrToStr(event.charactersIgnoringModifiers));
    if ((Flags = NSCommandKeyMask) or (Flags = NSControlKeyMask)) and (Key = 'v') and
       PasteImage(TNSPasteboard.Wrap(TNSPasteboard.OCClass.generalPasteboard)) then Exit(True);

    if Flags = NSCommandKeyMask then begin
      if Key = 'a' then begin
        FWeb.evaluateJavaScript(StrToNSStr('document.dispatchEvent(new Event("mailnotes-select-all"))'), nil);
        Exit(True);
      end;
      if Key = 'z' then begin
        FWeb.evaluateJavaScript(StrToNSStr('document.execCommand("undo")'), nil);
        Exit(True);
      end;
      if (Key = 'x') or (Key = 'c') or (Key = 'v') then begin
        // Route the commands directly to WebKit when the agent has no Edit menu.
        Actions := TMailNotesWebEditActions.Wrap((FWeb as ILocalObject).GetObjectID);
        if Key = 'x' then Actions.cut(nil)
        else if Key = 'c' then Actions.copy(nil)
        else Actions.paste(nil);
        Exit(True);
      end;
    end;
  end;
  Result := WKWebView(Super).performKeyEquivalent(event);
end;
procedure TMacNoteEditor.QueueDrag;
begin FWeb.performSelectorOnMainThread(sel_getUid('dragEditor'),nil,False);end;
procedure TMacNoteEditor.dragEditor;
begin
  // Use the real mouse-down event captured before WebKit dispatches to JavaScript.
  // A delayed request after mouse-up must never start a stuck drag operation.
  if not FBorderlessEnabled or (FLastMouseDown=nil) or ((TNSEvent.OCClass.pressedMouseButtons and 1)=0) then Exit;
  // AppKit's built-in window drag can leave the release in its own event loop.
  // Track the actual mouse-up the same way for compact and full desktop notes.
  FDragOrigin:=FWindow.frame.origin;
  FStickyDragging:=True;
  MoveStickyWindowWithMouse;
end;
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
  S:=FOwner.Session.Snapshot;
  if FOwner.FBorderless and not FBorderlessEnabled then begin
    try MakeStickyWindow(Self);except on E:Exception do begin FOwner.Session.Fail(E.ClassName+': '+E.Message);raise;end;end;
  end;
  if not FOwner.FDesktopNote and not FShown then begin FWindow.setMinSize(MakeNSRect(0,0,620,480).size);FWindow.setFrame(MakeNSRect(0,0,960,752),True);end;
  FShown:=False;
  UpdateCompactWindowStyle;
  FWindow.setTitle(StrToNSStr('MailNotes - '+S.Subject));
  if (FWeb.URL=nil) or not SameText(NSStrToStr(FWeb.URL.absoluteString),S.URL) then FWeb.loadRequest(TNSURLRequest.Wrap(TNSURLRequest.OCClass.requestWithURL(TNSURL.Wrap(TNSURL.OCClass.URLWithString(StrToNSStr(S.URL))))));
  if FOwner.FDesktopNote then begin
    if FOwner.FCompactView>0 then begin
      FWindow.setMinSize(MakeNSRect(0,0,S.WindowWidth,S.WindowHeight).size);
      FWindow.setMaxSize(MakeNSRect(0,0,S.WindowWidth,S.WindowHeight).size);
    end else if FOwner.FCollapsed then begin FWindow.setMinSize(MakeNSRect(0,0,StickyMinWidth,32).size);FWindow.setMaxSize(MakeNSRect(0,0,16000,S.WindowHeight).size);end
    else begin FWindow.setMaxSize(MakeNSRect(0,0,16000,16000).size);if FOwner.FBorderless then FWindow.setMinSize(MakeNSRect(0,0,StickyMinWidth,StickyMinHeight).size) else FWindow.setMinSize(MakeNSRect(0,0,300,240).size);end;
    if S.WindowWidth>0 then begin
      var Visible:=False;var Inset:=40;if FOwner.FCompactView>0 then Inset:=8;var Screens:=TNSScreen.OCClass.screens;
      for var I:=0 to Screens.count-1 do begin
        var R:=TNSScreen.Wrap(Screens.objectAtIndex(I)).visibleFrame;
        if (S.WindowX+S.WindowWidth>R.origin.x+Inset) and (S.WindowX<R.origin.x+R.size.width-Inset) and
           (S.WindowY+S.WindowHeight>R.origin.y+8) and (S.WindowY<R.origin.y+R.size.height-Inset) then Visible:=True;
      end;
      if not Visible then begin var R:=TNSScreen.Wrap(TNSScreen.OCClass.mainScreen).visibleFrame;S.WindowX:=Round(R.origin.x+40);S.WindowY:=Round(R.origin.y+40);end;
      FWindow.setFrame(MakeNSRect(S.WindowX,S.WindowY,S.WindowWidth,S.WindowHeight),True);
    end;
    if S.Topmost then FWindow.setLevel(NSFloatingWindowLevel) else FWindow.setLevel(NSNormalWindowLevel);
  end;
  if FOwner.FDesktopNote then begin
    FOwner.SetDesktopAppearance(FOwner.FOpacity,FOwner.FGhost);
    if FOwner.FBorderless then FOwner.ApplySurfaceTransparency(FOwner.FDeleteEffect or FOwner.FToolbarPopup or (FOwner.FCompactView in [2,3]));
  end;
  FShown:=True;windowDidResize(nil);if not FOwner.FContextVisible then FWindow.orderOut(nil) else if FOwner.FWantsFocus then begin FWindow.makeKeyAndOrderFront(nil);TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).activateIgnoringOtherApps(True);end else if FOwner.FContextAttached then FWindow.orderFrontRegardless else FWindow.orderFront(nil);
  if FOwner.FMoveToCurrentSpace then begin
    FWindow.setCollectionBehavior(FOwner.FSpaceCollectionBehavior);FOwner.FMoveToCurrentSpace:=False;
  end;
end;
procedure TMacNoteEditor.closeEditor;
begin FWindow.orderOut(nil);FWeb.loadHTMLString(StrToNSStr(''),nil);end;
function TMacNoteEditor.draggingEntered(sender:Pointer):NSUInteger;
begin if FOwner.CanAcceptFiles(MacDropPaths(sender)) or (FOwner.FDesktopNote and FOwner.Session.Snapshot.Ready and MacBoardHasImage(TNSDraggingInfo.Wrap(sender).draggingPasteboard)) then begin if FOwner.FDesktopNote and AreImageFiles(MacDropPaths(sender)) then Result:=NSDragOperationCopy else Result:=NSDragOperationLink;end else Result:=NSDragOperationNone;end;
function TMacNoteEditor.draggingUpdated(sender:Pointer):NSUInteger;
begin Result:=draggingEntered(sender);end;
function TMacNoteEditor.prepareForDragOperation(sender:Pointer):Boolean;
begin Result:=draggingEntered(sender)<>NSDragOperationNone;end;
function TMacNoteEditor.performDragOperation(sender:Pointer):Boolean;
begin var Paths:=MacDropPaths(sender);if Length(Paths)>0 then Result:=FOwner.AcceptFiles(Paths) else Result:=PasteImage(TNSDraggingInfo.Wrap(sender).draggingPasteboard);end;
function TMacNoteEditor.windowShouldClose(Sender:Pointer):Boolean;
begin Result:=False;if FOwner.Session.Snapshot.State='error' then begin FOwner.Session.Close(FOwner.Session.Snapshot.Token);closeEditor;end else FOwner.Session.RequestClose;end;
procedure TMacNoteEditor.windowWillClose(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidBecomeKey(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidResignKey(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidResize(notification:NSNotification);
var R:NSRect;S:TEditorSnapshot;
begin if FShown and FOwner.FDesktopNote then begin R:=FWindow.frame;S:=FOwner.Session.Snapshot;
FOwner.Session.SetWindowState(Round(R.origin.x),Round(R.origin.y),Round(R.size.width),Round(R.size.height),S.Topmost);end;end;
procedure TMacNoteEditor.windowDidMove(notification:NSNotification);begin windowDidResize(notification);end;
procedure TMacNoteEditor.windowDidMiniaturize(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidDeminiaturize(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidEnterFullScreen(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidExitFullScreen(notification:NSNotification);begin end;
procedure TMacNoteEditor.windowDidChangeBackingProperties(notification:NSNotification);begin end;
procedure TMacNoteEditor.webViewDecidePolicyForNavigationActionDecisionHandler(webView:WKWebView;decidePolicyForNavigationAction:WKNavigationAction;decisionHandler:Pointer);
var URL:string;
begin URL:=NSStrToStr(decidePolicyForNavigationAction.request.URL.absoluteString);if FOwner.AllowNavigation(URL) then Decision(decisionHandler,1) else begin Decision(decisionHandler,0);if not FOwner.HandleDiscardNavigation(URL) then FOwner.OpenExternal(URL);end;end;
procedure TMacNoteEditor.webViewDecidePolicyForNavigationResponseDecisionHandler(webView:WKWebView;decidePolicyForNavigationResponse:WKNavigationResponse;decisionHandler:Pointer);
begin Decision(decisionHandler,1);end;
procedure TMacNoteEditor.webViewDidStartProvisionalNavigation(webView:WKWebView;didStartProvisionalNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidReceiveServerRedirectForProvisionalNavigation(webView:WKWebView;didReceiveServerRedirectForProvisionalNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidFailProvisionalNavigationWithError(webView:WKWebView;didFailProvisionalNavigation:WKNavigation;withError:NSError);
begin if withError.code<>-999 then FOwner.Session.Fail(RSNoteEditorWindowEditorKonnteNichtGeladenWerden+NSStrToStr(withError.localizedDescription));end;
procedure TMacNoteEditor.webViewDidCommitNavigation(webView:WKWebView;didCommitNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidFinishNavigation(webView:WKWebView;didFinishNavigation:WKNavigation);begin end;
procedure TMacNoteEditor.webViewDidFailNavigationWithError(webView:WKWebView;didFailNavigation:WKNavigation;withError:NSError);
begin FOwner.Session.Fail(RSNoteEditorWindowEditorKonnteNichtGeladenWerden+NSStrToStr(withError.localizedDescription));end;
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
