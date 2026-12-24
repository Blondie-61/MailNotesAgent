unit uTrayIcon;

interface

{$IF Defined(MSWINDOWS)}
uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.ActiveX, Vcl.Controls,
  uUpdater,
  uHttpServer,
  uReminderTargets, System.Generics.Collections, System.SysUtils, uMacReminderActions, uWindowsReminderActions, uReminderProtocol,
  uBackupScheduler, uReminderScheduler;

function SetMenuDefaultItem(
  hMenu: HMENU;
  uItem: UINT;
  fByPos: UINT
): BOOL; stdcall; external user32 name 'SetMenuDefaultItem';
{$ELSEIF Defined(MACOS)}
uses
  System.TypInfo,
  Macapi.AppKit,
  Macapi.CocoaTypes,
  Macapi.Foundation,
  Macapi.ObjectiveC,
  uHttpServer,
  uReminderTargets, System.Generics.Collections, System.SysUtils, uMacReminderActions, uWindowsReminderActions, uReminderProtocol,
  uBackupScheduler, uReminderScheduler;
{$ENDIF}

type
{$IF Defined(MACOS)}
  IMailNotesMenuHandler = interface(NSObject)
    ['{B461B6E4-B0A8-47D2-A8DC-536494CEAA3D}']
    procedure showAgentInfo; cdecl;
    procedure showStickyNotes; cdecl;
    procedure showStickyToolbarSettings; cdecl;
    procedure newStickyNote; cdecl;
    procedure showStickyNote(sender:Pointer); cdecl;
    procedure askDeleteStickyNote(sender: Pointer); cdecl;
    procedure deleteStickyNoteYes; cdecl;
    procedure deleteStickyNoteNo; cdecl;
    procedure menuWillOpen(menu:NSMenu); cdecl;
    procedure revealAgentInFinder; cdecl;
    procedure revealDatabaseInFinder; cdecl;
    procedure revealConfigInFinder; cdecl;
    procedure revealBackupDirectoryInFinder; cdecl;
    procedure changeDatabasePath; cdecl;
    procedure createDatabaseBackup; cdecl;
    procedure restoreDatabaseBackup; cdecl;
    procedure restoreRestartYes; cdecl;
    procedure restoreRestartNo; cdecl;
    procedure restoreWarningYes; cdecl;
    procedure restoreWarningNo; cdecl;
    procedure changeBackupDirectory; cdecl;
    procedure autoBackupInterval1; cdecl;
    procedure autoBackupInterval2; cdecl;
    procedure autoBackupInterval3; cdecl;
    procedure autoBackupOff; cdecl;
    procedure refreshAppearance(Timer: NSTimer); cdecl;
  end;

  TTrayIcon = class;

  TMacMenuHandler = class(TOCLocal)
  private
    FOwner: TTrayIcon;
  protected
    function GetObjectiveCClass: PTypeInfo; override;
  public
    constructor Create(const AOwner: TTrayIcon);
    procedure showAgentInfo; cdecl;
    procedure showStickyNotes; cdecl;
    procedure showStickyToolbarSettings; cdecl;
    procedure newStickyNote; cdecl;
    procedure showStickyNote(sender:Pointer); cdecl;
    procedure askDeleteStickyNote(sender: Pointer); cdecl;
    procedure deleteStickyNoteYes; cdecl;
    procedure deleteStickyNoteNo; cdecl;
    procedure menuWillOpen(menu:NSMenu); cdecl;
    procedure revealAgentInFinder; cdecl;
    procedure revealDatabaseInFinder; cdecl;
    procedure revealConfigInFinder; cdecl;
    procedure revealBackupDirectoryInFinder; cdecl;
    procedure changeDatabasePath; cdecl;
    procedure createDatabaseBackup; cdecl;
    procedure restoreDatabaseBackup; cdecl;
    procedure restoreRestartYes; cdecl;
    procedure restoreRestartNo; cdecl;
    procedure restoreWarningYes; cdecl;
    procedure restoreWarningNo; cdecl;
    procedure changeBackupDirectory; cdecl;
    procedure autoBackupInterval1; cdecl;
    procedure autoBackupInterval2; cdecl;
    procedure autoBackupInterval3; cdecl;
    procedure autoBackupOff; cdecl;
    procedure refreshAppearance(Timer: NSTimer); cdecl;
  end;
{$ENDIF}

  TTrayState = (
    tsOK,
    tsWarning,
    tsError,
    tsUpdateAvailable
  );

  TTrayIcon = class
  private
    FReminderScheduler: TReminderScheduler;
    FReminderLock:TObject;
    FReminderQueue:TQueue<TReminderTargets>;
{$IFDEF MSWINDOWS}FActiveReminderTargets:TReminderTargets;FWindowsReminderActions:TWindowsReminderActions;{$ENDIF}
{$IFDEF MACOS}FReminderActions:TMacReminderActions;{$ENDIF}
    FState: TTrayState;
    FIconStyle: string;
    FRestartRequested: Boolean;
{$IF Defined(MSWINDOWS)}
    FWindowHandle: HWND;
    FPopupMenu: HMENU;
    FStickyMenu:HMENU;FStickyMenuIDs:TArray<string>;
    FStickyMenuTitles: TArray<string>;
    FTrayMenuPoint: TPoint;
    FStickyMenuHints:TArray<string>;FStickyHint:THintWindow;FStickyHintText:string;
    FUseLightInk: Boolean;
    FIconHandle: HICON;
    FTrayImageSize:TSize;
    FIconAdded: Boolean;
    FShutdownMessage: UINT;
    FUpdateAvailable: Boolean;
    FLatestVersion: string;
    FUpdateCheckRunning: Boolean;
    FDownloadedInstallerFile: string;
    FDownloadedVersion: string;
    FUpdatePromptedVersion: string;
    FHttpServer: THttpServer;
    FBackupScheduler: TBackupScheduler;
    FBackupAutoMenu: HMENU;

    procedure WindowMessage(var Message: TMessage);
    procedure CreateTrayMenu;
    procedure DestroyTrayMenu;
    procedure AddTrayIcon;
    procedure RemoveTrayIcon;
    procedure UpdateTrayIcon;
    procedure ShowTrayMenu;
    procedure ExecuteMenuCommand(const CommandID: NativeUInt);
    procedure ShowStatusDialog;
    procedure CheckForUpdates;
    procedure StartAutomaticUpdateCheck;
    procedure HandleAutomaticUpdateResult(const ResultPointer: Pointer);
    procedure ApplyUpdateCheckResult(const CheckResult: TUpdateCheckResult);
    procedure UpdateUpdateMenu;
    procedure OpenDataDirectory;
    procedure OpenLogFile;
    procedure ChangeDatabasePath;
    procedure SignInMicrosoftGraph;
    procedure QueueGraphSignIn;
    procedure CreateDatabaseBackup;
    procedure RestoreDatabaseBackup;
    procedure ChangeBackupDirectory;
    procedure SetAutoBackupIntervalByIndex(const AIndex: Integer);
    procedure UpdateAutoBackupMenu;
    function SelectBackupDirectory(out ADirectory: string): Boolean;
    function DisplayState: TTrayState;
    function IconResourceID: Integer;
    function StatusText: string;
{$ELSEIF Defined(MACOS)}
    FAppearanceTimer: NSTimer;
    FStatusBar: NSStatusBar;
    FStatusItem: NSStatusItem;
    FPopupMenu: NSMenu;
    FStickyMenu:NSMenu;
    FStatusImage: NSImage;
    FMenuHandler: TMacMenuHandler;
    FInfoWindow: NSWindow;
    FRestoreResultWindow: NSWindow;
    FPendingStickyDelete: string;
    FHttpServer: THttpServer;
    FDatabaseLink: NSButton;
    FBackupDirectoryLink: NSButton;
    FLastBackupLabel: NSTextField;
    FBackupMenuItem: NSMenuItem;
    FBackupScheduler: TBackupScheduler;
    FBackupAutoMenu: NSMenu;
    FBackupIntervalMenuItems: array[0..MAX_BACKUP_INTERVALS - 1] of NSMenuItem;
    FBackupOffMenuItem: NSMenuItem;

    procedure CreateStatusItem;
    procedure DestroyStatusItem;
    procedure CreateTrayMenu;
    procedure UpdateTrayIcon;
    procedure ShowAgentInfo;
    procedure RevealAgentInFinder;
    procedure RevealDatabaseInFinder;
    procedure RevealConfigInFinder;
    procedure ChangeDatabasePath;
    procedure CreateDatabaseBackup;
    procedure RestoreDatabaseBackup;
    procedure ChooseRestoreBackup;
    procedure ShowRestoreResult(const ATitle, AText: string;
      const AAskRestart: Boolean; const AConfirmOverwrite: Boolean = False;
      const AConfirmStickyDelete: Boolean = False);
    procedure CloseRestoreResult;
    procedure RestartAfterRestore;
    procedure ChangeBackupDirectory;
    procedure SetAutoBackupIntervalByIndex(const AIndex: Integer);
    procedure UpdateAutoBackupMenu;
    function SelectBackupDirectory(out ADirectory: string): Boolean;
    procedure RevealBackupDirectoryInFinder;
    procedure ShowMacMessage(const AMessage, ADetails: string);
    function IconFileName: string;
    function StatusText: string;
{$ENDIF}
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
    procedure ShowNotification(const Text:string);
    procedure QueueReminderTargets(const Targets:TReminderTargets);
    procedure DeliverReminderTargets;
    procedure ActivateReminderTarget(const Target:TReminderTarget;CloseNote:Boolean);
{$IFDEF MSWINDOWS}procedure OpenReminderTargets;{$ENDIF}
    procedure RefreshStickyMenu;
    procedure RefreshAppearance;
{$ENDIF}
  public
{$IF Defined(MAILNOTES_STICKY_TEST)}
    class function TestStickyMenu(Server:THttpServer;const ID:string;WasVisible:Boolean=False;const ExpectedCaption:string=''):Boolean;static;
{$ENDIF}
{$IF Defined(MSWINDOWS)}
    class procedure RequestRunningInstanceShutdown; static;
{$ENDIF}
{$IF Defined(MSWINDOWS) or Defined(MACOS)}
    constructor Create(AHttpServer: THttpServer);
{$ELSE}
    constructor Create;
{$ENDIF}
    destructor Destroy; override;

    procedure ShowStickyReminderNotification(const Count:Integer);
    procedure ShowReminderNotification(const Count: Integer);
    procedure SetState(const State: TTrayState);
    procedure Run;
    property RestartRequested: Boolean read FRestartRequested;
  end;

implementation

uses
  uAgentText, System.JSON, System.DateUtils, System.Generics.Defaults,
  System.IOUtils,
  uAppPaths, uIconAppearance, uDiagnostics, uLanguageSettings, uLanguageRestart
{$IF Defined(MSWINDOWS)}
  , Winapi.ShellAPI,
  Winapi.ShlObj,
  Winapi.CommDlg,
  System.Classes,
  System.StrUtils,
  uTrayIconResources,uWindowsTrayImage,
  uStatusDialog,
  uGraphAuth,
  uGraphAccounts,
  uGraphTokenStore,
  uAppInfo
{$ELSEIF Defined(MACOS)}
  , Macapi.Helpers,
  Macapi.ObjCRuntime,
  uMacAppIdentity,
  uAppInfo
{$ENDIF}
  ;

{$IFDEF MSWINDOWS}
// With TPM_RETURNCMD the API returns a command ID, not a Boolean.
function ReminderPopupCommand(Menu:HMENU;Flags:UINT;X,Y,Reserved:Integer;Owner:HWND;Rect:Pointer):UINT;stdcall;
  external user32 name 'TrackPopupMenu';
{$ENDIF}
{$IFDEF MACOS}
type
  IStickyMenuDelegateTarget = interface(NSMenu)
    ['{C5174E71-E635-4A5E-AF29-57AE1C99BECB}']
    [MethodName('setDelegate:')]
    procedure setMenuDelegate(value:Pointer);cdecl;
  end;
  TStickyMenuDelegateTarget = class(TOCGenericImport<NSMenuClass,IStickyMenuDelegateTarget>) end;
{$ENDIF}
{$IFDEF MACOS}
function MacAgentAppPath:string;
var Bundle:NSBundle;Path:string;
begin
  Result:=TAppPaths.AgentFile;
  Bundle:=TNSBundle.Wrap(TNSBundle.OCClass.mainBundle);
  if Bundle<>nil then begin
    Path:=NSStrToStr(Bundle.bundlePath);
    if SameText(TPath.GetExtension(Path),'.app') then Result:=Path;
  end;
end;
{$ENDIF}
const MENU_STICKY_NOTES = 1038;
{$IFDEF MSWINDOWS}
const MENU_NEW_STICKY_NOTE = 1040;
const MENU_STICKY_SETTINGS = 1042;
const MENU_DELETE_STICKY_FIRST = 35000;
{$ENDIF}

{$IF Defined(MSWINDOWS) or Defined(MACOS)}
function StickyMenuTitle(Note: TJSONValue): string;
begin
  Result := Trim(Note.GetValue<string>('title', ''));
  if Result = '' then Result := RSStickyNote;
end;

function StickyStackMenuNumber(Number:Integer):string;
begin
  if Number<=20 then Exit(Char($2460+Number-1));
  if Number<=35 then Exit(Char($3251+Number-21));
  if Number<=50 then Exit(Char($32B1+Number-36));
  Result:='('+Number.ToString+')';
end;

procedure StickyMenuText(Note:TJSONValue;out Caption,HintText:string);
const Days:array[0..2,1..7] of string=(('So.','Mo.','Di.','Mi.','Do.','Fr.','Sa.'),('Sun','Mon','Tue','Wed','Thu','Fri','Sat'),('zo','ma','di','wo','do','vr','za'));
var LanguageIndex:Integer;
var Title,Stamp:string;UTC,Local:TDateTime;Policy:TJSONObject;
begin
  LanguageIndex:=0;if TLanguageSettings.ActiveLanguage='en' then LanguageIndex:=1 else if TLanguageSettings.ActiveLanguage='nl' then LanguageIndex:=2;
  Title:=StickyMenuTitle(Note);
  HintText:=Title;
  Caption:=Title.Replace(#13,' ').Replace(#10,' ').Replace(#9,' ');
  if Length(Caption)>40 then begin
    Caption:=Copy(Caption,1,39);
    if (Length(Caption)>0) and (Ord(Caption[Length(Caption)]) >= $D800) and (Ord(Caption[Length(Caption)]) <= $DBFF) then Delete(Caption,Length(Caption),1);
    Caption:=TrimRight(Caption)+#$2026;
  end;
  if Note.GetValue<Boolean>('ghost',False) then begin
    Caption:=#$25C7+' '+Caption;HintText:=HintText+sLineBreak+RSTrayIconGhostmodeZumZuruckholenAuswahlen;
  end;
  Policy:=Note.GetValue<TJSONObject>('policy',nil);
  if Policy<>nil then begin
    Stamp:=Policy.GetValue<string>('reminderUtc','');
    if (Stamp<>'') and TryISO8601ToDate(Stamp,UTC,True) then begin
      Local:=TTimeZone.Local.ToLocalTime(UTC);
      if (Trunc(Local)>=Date) and (Trunc(Local)<Date+7) then Stamp:=Days[LanguageIndex,DayOfWeek(Local)]
      else Stamp:=FormatDateTime('dd.mm.',Local);
      Caption:=Caption+' ('+Stamp+', '+FormatDateTime('hh:nn',Local)+')';
      // U+FE0E explicitly requests monochrome text rather than a coloured emoji.
      HintText:=HintText+sLineBreak+#$23F0+#$FE0E+Format(RSStickyWakeTime, [Days[LanguageIndex,DayOfWeek(Local)], TLanguageSettings.FormatTimestamp(Local)]);
    end;
  end;
  if Note.GetValue<Boolean>('visible',False) and not Note.GetValue<Boolean>('displayed',False) then begin
    Caption:=Caption+RSStickyWaitingSuffix;HintText:=HintText+sLineBreak+RSWaitingForWindow;
  end;
end;
{$ENDIF}

{$IF Defined(MSWINDOWS) or Defined(MACOS)}
procedure TTrayIcon.RefreshStickyMenu;
var Notes:TJSONArray;Caption,ID,HintText:string; OrderedNotes: TArray<TJSONValue>;
{$IFDEF MSWINDOWS}
var Flags: UINT; DeleteMenuItems: HMENU;
{$ELSE}
var Item, DeleteItem: NSMenuItem; DeleteMenuItems: NSMenu;
{$ENDIF}
begin
{$IFDEF MSWINDOWS}  if FStickyMenu=0 then Exit;
  while GetMenuItemCount(FStickyMenu)>0 do DeleteMenu(FStickyMenu,0,MF_BYPOSITION);FStickyMenuIDs:=nil;FStickyMenuHints:=nil;FStickyMenuTitles:=nil;
{$ELSE}  if FStickyMenu=nil then Exit;FStickyMenu.removeAllItems;{$ENDIF}

  Notes:=nil;
{$IFDEF MSWINDOWS}DeleteMenuItems := 0;{$ELSE}DeleteMenuItems := nil;{$ENDIF}
  try
    if FHttpServer<>nil then Notes:=FHttpServer.StickyNotesList;
    if (Notes <> nil) and (Notes.Count > 0) then begin
      SetLength(OrderedNotes, Notes.Count);
      for var Index := 0 to Notes.Count - 1 do
        OrderedNotes[Index] := Notes.Items[Index];
      TArray.Sort<TJSONValue>(OrderedNotes, TComparer<TJSONValue>.Construct(
        function(const Left, Right: TJSONValue): Integer
        begin
          Result := AnsiCompareText(StickyMenuTitle(Left), StickyMenuTitle(Right));
          if Result = 0 then
            Result := CompareStr(Left.GetValue<string>('id'), Right.GetValue<string>('id'));
        end));
{$IFDEF MSWINDOWS}
      DeleteMenuItems := CreatePopupMenu;
{$ELSE}
      DeleteMenuItems := TNSMenu.Wrap(TNSMenu.Alloc.initWithTitle(StrToNSStr(RSDeleteMenu)));
      DeleteMenuItems.setAutoenablesItems(False);
{$ENDIF}
    end;
    if (Notes=nil) or (Notes.Count=0) then begin
{$IFDEF MSWINDOWS}AppendMenu(FStickyMenu,MF_STRING or MF_GRAYED,0,PChar(RSNoStickyNotes));
{$ELSE}Item:=TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(StrToNSStr(RSNoStickyNotes),nil,StrToNSStr('')));Item.setEnabled(False);FStickyMenu.addItem(Item);Item.release;{$ENDIF}
    end else for var Note in OrderedNotes do begin
      StickyMenuText(Note,Caption,HintText);ID:=Note.GetValue<string>('id');
      var StackNumber:=Note.GetValue<Integer>('stackNumber',0);
      if StackNumber>0 then Caption:=StickyStackMenuNumber(StackNumber)+' '+Caption;
{$IFDEF MSWINDOWS}
      if Length(FStickyMenuIDs)>=5000 then Break;Flags:=MF_STRING;if Note.GetValue<Boolean>('visible',False) then Flags:=Flags or MF_CHECKED;
      AppendMenu(FStickyMenu,Flags,30000+Length(FStickyMenuIDs),PChar(Caption.Replace('&','&&')));
      if DeleteMenuItems <> 0 then
        AppendMenu(DeleteMenuItems, MF_STRING, MENU_DELETE_STICKY_FIRST + Length(FStickyMenuIDs), PChar(Caption.Replace('&','&&')));
      FStickyMenuIDs:=FStickyMenuIDs+[ID];FStickyMenuHints:=FStickyMenuHints+[HintText];
      FStickyMenuTitles := FStickyMenuTitles + [Note.GetValue<string>('title', RSStickyNote)];
{$ELSE}
      Item:=TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(StrToNSStr(Caption),sel_getUid('showStickyNote:'),StrToNSStr('')));
      Item.setToolTip(StrToNSStr(HintText));
      Item.setTarget(FMenuHandler.GetObjectID);Item.setRepresentedObject((StrToNSStr(ID) as ILocalObject).GetObjectID);
      if Note.GetValue<Boolean>('visible',False) then Item.setState(1) else Item.setState(0);
      FStickyMenu.addItem(Item);Item.release;

      DeleteItem := TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(StrToNSStr(Caption),
        sel_getUid('askDeleteStickyNote:'), StrToNSStr('')));
      DeleteItem.setTarget(FMenuHandler.GetObjectID);
      DeleteItem.setRepresentedObject((StrToNSStr(ID) as ILocalObject).GetObjectID);
      DeleteItem.setToolTip(StrToNSStr(HintText));
      DeleteMenuItems.addItem(DeleteItem);
      DeleteItem.release;
{$ENDIF}
    end;
  except on E:Exception do TMNDiagnostics.Error('StickyMenu',E.Message);end;
  Notes.Free;
{$IFDEF MSWINDOWS}
  AppendMenu(FStickyMenu, MF_SEPARATOR, 0, nil);
  if DeleteMenuItems <> 0 then
    AppendMenu(FStickyMenu, MF_POPUP, NativeUInt(DeleteMenuItems), PChar(RSDeleteMenu));
  AppendMenu(FStickyMenu, MF_STRING, MENU_STICKY_NOTES, PChar(AgentText('Verwalten ...')));
  AppendMenu(FStickyMenu, MF_STRING, MENU_STICKY_SETTINGS, PChar(AgentText('Einstellungen …')));
{$ELSE}
  FStickyMenu.addItem(TNSMenuItem.Wrap(TNSMenuItem.OCClass.separatorItem));
  if DeleteMenuItems <> nil then begin
    Item := TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(StrToNSStr(RSDeleteMenu), nil, StrToNSStr('')));
    Item.setSubmenu(DeleteMenuItems);
    FStickyMenu.addItem(Item);
    Item.release;
    DeleteMenuItems.release;
  end;
  Item:=TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(StrToNSStr(AgentText('Verwalten ...')),sel_getUid('showStickyNotes'),StrToNSStr('')));
  Item.setTarget(FMenuHandler.GetObjectID);FStickyMenu.addItem(Item);Item.release;
  Item:=TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(StrToNSStr(AgentText('Einstellungen …')),sel_getUid('showStickyToolbarSettings'),StrToNSStr('')));
  Item.setTarget(FMenuHandler.GetObjectID);FStickyMenu.addItem(Item);Item.release;
{$ENDIF}
end;
{$ENDIF}

{$IF Defined(MAILNOTES_STICKY_TEST)}
class function TTrayIcon.TestStickyMenu(Server:THttpServer;const ID:string;WasVisible:Boolean;const ExpectedCaption:string):Boolean;
var Tray:TTrayIcon;TestNote:TJSONObject;Caption,HintText:string;Local:TDateTime;
{$IFDEF MSWINDOWS}var MenuCaption: array[0..255] of Char;{$ENDIF}
begin
  TestNote:=TJSONObject.Create.AddPair('title',StringOfChar('X',90)).AddPair('visible',TJSONBool.Create(True)).AddPair('displayed',TJSONBool.Create(False))
    .AddPair('policy',TJSONObject.Create.AddPair('reminderUtc','2026-12-14T08:00:00Z'));
  try
    StickyMenuText(TestNote,Caption,HintText);Local:=TTimeZone.Local.ToLocalTime(EncodeDateTime(2026,12,14,8,0,0,0));
    Result:=(Length(Caption)<80) and Caption.Contains(#$2026) and Caption.Contains(RSStickyWaitingSuffix) and
      HintText.StartsWith(StringOfChar('X',90)+sLineBreak) and HintText.Contains(#$23F0+#$FE0E) and
      HintText.Contains(TLanguageSettings.FormatTimestamp(Local)) and HintText.EndsWith(RSWaitingForWindow);
    if not Result then Exit;
    TestNote.RemovePair('policy').Free;TestNote.RemovePair('visible').Free;
    StickyMenuText(TestNote,Caption,HintText);
    Result:=(Length(Caption)=40) and not HintText.Contains(sLineBreak);if not Result then Exit;
  finally TestNote.Free;end;
  // Isolated menu only: no status item, update check, scheduler or production settings.
  Tray:=TTrayIcon.NewInstance as TTrayIcon;Tray.FHttpServer:=Server;
  try
{$IFDEF MSWINDOWS}
    Tray.FStickyMenu:=CreatePopupMenu;
    Tray.RefreshStickyMenu;
    Result:=(Length(Tray.FStickyMenuIDs)=1) and (Tray.FStickyMenuIDs[0]=ID) and
      (((GetMenuState(Tray.FStickyMenu,0,MF_BYPOSITION) and MF_CHECKED)<>0)=WasVisible);
    if Result and (ExpectedCaption <> '') then begin
      GetMenuString(Tray.FStickyMenu, 0, @MenuCaption[0], Length(MenuCaption), MF_BYPOSITION);
      Result := string(PChar(@MenuCaption[0])) = ExpectedCaption;
    end;
    if Result then begin
      var DeleteMenuItems := GetSubMenu(Tray.FStickyMenu, 2);
      Result := (DeleteMenuItems <> 0) and (GetMenuItemCount(DeleteMenuItems) = 1) and
        (GetMenuItemID(DeleteMenuItems, 0) = MENU_DELETE_STICKY_FIRST);
    end;
    if Result then Tray.ExecuteMenuCommand(30000);
{$ELSE}
    Tray.FMenuHandler:=TMacMenuHandler.Create(Tray);
    Tray.FStickyMenu:=TNSMenu.Wrap(TNSMenu.Alloc.initWithTitle(StrToNSStr(RSStickyNotes)));
    Tray.FStickyMenu.setAutoenablesItems(False);
    TStickyMenuDelegateTarget.Wrap((Tray.FStickyMenu as ILocalObject).GetObjectID).setMenuDelegate(Tray.FMenuHandler.GetObjectID);
    Tray.FMenuHandler.menuWillOpen(Tray.FStickyMenu);
    Result:=(Tray.FStickyMenu.numberOfItems=5) and
      (NSStrToStr(TNSString.Wrap(Tray.FStickyMenu.itemAtIndex(0).representedObject))=ID) and
      (Length(NSStrToStr(Tray.FStickyMenu.itemAtIndex(0).title))<80) and
      ((ExpectedCaption='') or (NSStrToStr(Tray.FStickyMenu.itemAtIndex(0).title)=ExpectedCaption)) and
      (NSStrToStr(Tray.FStickyMenu.itemAtIndex(0).toolTip)<>'') and
      ((Tray.FStickyMenu.itemAtIndex(0).state<>0)=WasVisible);
    if Result then begin
      var DeleteMenuItems := Tray.FStickyMenu.itemAtIndex(2).submenu;
      Result := (DeleteMenuItems <> nil) and (DeleteMenuItems.numberOfItems = 1) and
        (NSStrToStr(TNSString.Wrap(DeleteMenuItems.itemAtIndex(0).representedObject)) = ID);
    end;
    if Result then Tray.FStickyMenu.performActionForItemAtIndex(0);
{$ENDIF}
  finally
{$IFDEF MSWINDOWS}if Tray.FStickyMenu<>0 then DestroyMenu(Tray.FStickyMenu);
{$ELSE}if Tray.FStickyMenu<>nil then begin TStickyMenuDelegateTarget.Wrap((Tray.FStickyMenu as ILocalObject).GetObjectID).setMenuDelegate(nil);Tray.FStickyMenu.release;end;Tray.FMenuHandler.Free;{$ENDIF}
    Tray.FreeInstance;
  end;
end;
{$ENDIF}

{$IF Defined(MSWINDOWS) or Defined(MACOS)}
procedure TTrayIcon.RefreshAppearance;
begin
  DeliverReminderTargets;
  try
    if (FIconStyle <> TIconAppearance.Style)
{$IF Defined(MSWINDOWS)}
       or (FUseLightInk <> TIconAppearance.UseLightInk)
       or (FTrayImageSize.cx <> CurrentTrayImageSize.cx)
       or (FTrayImageSize.cy <> CurrentTrayImageSize.cy)
{$ENDIF}
    then UpdateTrayIcon;
  except on E: Exception do TMNDiagnostics.Error('Appearance', E.Message);end;
end;
{$ENDIF}

procedure TTrayIcon.QueueReminderTargets(const Targets:TReminderTargets);
begin
  if Length(Targets)=0 then Exit;
  TMonitor.Enter(FReminderLock);
  try FReminderQueue.Enqueue(Copy(Targets));finally TMonitor.Exit(FReminderLock);end;
end;
procedure TTrayIcon.DeliverReminderTargets;
var Targets:TReminderTargets;Text:string;
begin
{$IFDEF MACOS}if FReminderActions<>nil then FReminderActions.ProcessActions;{$ENDIF}
{$IFDEF MSWINDOWS}
  if FWindowsReminderActions=nil then Exit;
  while TReminderProtocol.TakePending(Targets) do begin
    FActiveReminderTargets:=Targets;OpenReminderTargets;
  end;
{$ENDIF}
  TMonitor.Enter(FReminderLock);
  try if FReminderQueue.Count=0 then Exit;Targets:=FReminderQueue.Peek;
  finally TMonitor.Exit(FReminderLock);end;
  try
{$IFDEF MACOS}
    for var Target in Targets do begin
      if Target.Kind='received' then Text:=Target.ReceivedText else if Target.Kind='sticky' then Text:=RSTrayIconEineDesktopNotizErinnertDich else Text:=RSReminderDueOne;
      FReminderActions.Deliver(Target,Text);
    end;
{$ELSEIF Defined(MSWINDOWS)}
    if Length(Targets)=1 then begin
      if Targets[0].Kind='received' then Text:=Targets[0].ReceivedText else if Targets[0].Kind='sticky' then Text:=RSTrayIconEineDesktopNotizErinnertDich else Text:=RSReminderDueOne;
      if (Targets[0].Kind<>'received') and (Targets[0].Title<>'') then Text:=Text+sLineBreak+Targets[0].Title;
    end else if Targets[0].Kind='sticky' then Text:=Format(RSStickyReminderMany,[Length(Targets)])
    else Text:=Format(RSReminderDueMany,[Length(Targets)]);
    FWindowsReminderActions.Deliver(Targets,Text);
{$ENDIF}
    TMonitor.Enter(FReminderLock);try FReminderQueue.Dequeue;finally TMonitor.Exit(FReminderLock);end;
  except on E:Exception do TMNDiagnostics.Error('NotificationDelivery',E.Message);end;
end;
procedure TTrayIcon.ActivateReminderTarget(const Target:TReminderTarget;CloseNote:Boolean);
begin
  try FHttpServer.ActivateReminderTarget(Target,CloseNote);
  except on E:Exception do begin
    TMNDiagnostics.Error('NotificationAction',E.Message);
{$IFDEF MSWINDOWS}MessageBox(FWindowHandle,PChar(E.Message),PChar(AgentText('Erinnerung öffnen')),MB_OK or MB_ICONINFORMATION);
{$ELSEIF Defined(MACOS)}ShowMacMessage(AgentText('Erinnerung öffnen'),E.Message);{$ENDIF}
  end;end;
end;
{$IFDEF MSWINDOWS}
procedure TTrayIcon.OpenReminderTargets;
var Targets:TReminderTargets;Menu:HMENU;P:TPoint;Selected:UINT;Title:string;
begin
  Targets:=FActiveReminderTargets;FActiveReminderTargets:=nil;
  if Length(Targets)=0 then Exit;
  if Length(Targets)=1 then begin ActivateReminderTarget(Targets[0],False);Exit;end;
  Menu:=CreatePopupMenu;
  try
    for var I:=0 to High(Targets) do begin
      Title:=Targets[I].Title.Replace(#13,' ').Replace(#10,' ').Replace('&','&&');
      if Title='' then Title:=AgentText('Notiz anzeigen');
      if Length(Title)>80 then Title:=Copy(Title,1,79)+#$2026;
      AppendMenu(Menu,MF_STRING,I+1,PChar(Title));
    end;
    GetCursorPos(P);SetForegroundWindow(FWindowHandle);
    Selected:=ReminderPopupCommand(Menu,TPM_RETURNCMD or TPM_NONOTIFY,P.X,P.Y,0,FWindowHandle,nil);
    if (Selected>0) and (Selected<=UINT(Length(Targets))) then ActivateReminderTarget(Targets[Selected-1],False);
  finally DestroyMenu(Menu);end;
end;
{$ENDIF}
procedure TTrayIcon.ShowReminderNotification(const Count: Integer);
begin
  if Count=1 then ShowNotification(RSReminderDueOne)
  else ShowNotification(Format(RSReminderDueMany, [Count]));
end;
procedure TTrayIcon.ShowStickyReminderNotification(const Count:Integer);
begin
  if Count=1 then ShowNotification(RSTrayIconEineDesktopNotizErinnertDich)
  else ShowNotification(Format(RSStickyReminderMany, [Count]));
end;
procedure TTrayIcon.ShowNotification(const Text:string);
{$IF Defined(MSWINDOWS)}var Data:TNotifyIconData;
{$ELSEIF Defined(MACOS)}var Notification:NSUserNotification;Pool:NSAutoreleasePool;{$ENDIF}
begin
{$IF Defined(MSWINDOWS)}
  FillChar(Data, SizeOf(Data), 0);
  Data.cbSize := SizeOf(Data);
  Data.Wnd := FWindowHandle;
  Data.uID := 1;
  Data.uFlags := NIF_INFO;
  Data.dwInfoFlags := NIIF_INFO;
  StrPLCopy(Data.szInfoTitle, 'MailNotes', Length(Data.szInfoTitle) - 1);
  StrPLCopy(Data.szInfo, Text, Length(Data.szInfo) - 1);
  if not Shell_NotifyIcon(NIM_MODIFY, @Data) then
    RaiseLastOSError;
{$ELSEIF Defined(MACOS)}
  Pool := TNSAutoreleasePool.Create;
  try
    Notification := TNSUserNotification.Create;
    try
      TMacAppIdentity.IdentifyNotification(Notification);
      Notification.setTitle(StrToNSStr('MailNotes'));
      Notification.setInformativeText(StrToNSStr(Text));
      TNSUserNotificationCenter.Wrap(
        TNSUserNotificationCenter.OCClass.defaultUserNotificationCenter).deliverNotification(Notification);
    finally
      Notification.release;
    end;
  finally
    Pool.release;
  end;
{$ENDIF}
end;



{$IF Defined(MSWINDOWS)}

const
  WM_MAILNOTES_TRAY = WM_APP + 117;
  WM_MAILNOTES_UPDATE_RESULT = WM_APP + 118;
  WM_MAILNOTES_GRAPH_SIGNIN = WM_APP + 119;
  WM_MAILNOTES_REOPEN_STICKIES = WM_APP + 120;

  TIMER_AUTO_UPDATE = 2001;
  TIMER_APPEARANCE = 2002;
  INITIAL_UPDATE_DELAY_MS = 15000;
  DAILY_UPDATE_INTERVAL_MS = 24 * 60 * 60 * 1000;

  MENU_STATUS = 1000;

  MENU_SHOW_STATUS = 1001;
  MENU_CHECK_UPDATES = 1002;
  MENU_OPEN_DATA = 1003;
  MENU_OPEN_LOG = 1004;
  MENU_CHANGE_DATABASE = 1005;
  MENU_GRAPH_SIGN_IN = 1013;
  MENU_BACKUP_DATABASE = 1006;
  MENU_RESTORE_DATABASE = 1014;
  MENU_CHANGE_BACKUP_DIRECTORY = 1007;
  MENU_BACKUP_INTERVAL_1 = 1008;
  MENU_BACKUP_INTERVAL_2 = 1009;
  MENU_BACKUP_INTERVAL_3 = 1010;
  MENU_BACKUP_AUTO_OFF = 1011;
  MENU_EXIT = 1012;

type
  TAutomaticUpdateResult = record
    CheckResult: TUpdateCheckResult;
    InstallerFile: string;
    DownloadError: string;
  end;
  PAutomaticUpdateResult = ^TAutomaticUpdateResult;

constructor TTrayIcon.Create(AHttpServer: THttpServer);
begin
  inherited Create;

  FReminderLock:=TObject.Create;FReminderQueue:=TQueue<TReminderTargets>.Create;
{$IFDEF MACOS}FReminderActions:=TMacReminderActions.Create(ActivateReminderTarget);{$ENDIF}
{$IFDEF MSWINDOWS}FWindowsReminderActions:=TWindowsReminderActions.Create;{$ENDIF}
  FHttpServer := AHttpServer;
  FRestartRequested := False;
  FBackupScheduler := nil;
  FBackupAutoMenu := 0;
  FState := tsOK;
  FUpdateAvailable := False;
  FLatestVersion := '';
  FUpdateCheckRunning := False;
  FDownloadedInstallerFile := '';
  FDownloadedVersion := '';
  FUpdatePromptedVersion := '';
  FShutdownMessage := RegisterWindowMessage('MailNotesAgent.Shutdown');
  FWindowHandle := AllocateHWnd(WindowMessage);
  if FHttpServer <> nil then
    FHttpServer.OnGraphSignInRequested := QueueGraphSignIn;
  CreateTrayMenu;
  AddTrayIcon;
//  FBackupScheduler := TBackupScheduler.Create(FHttpServer);
  FBackupScheduler := TBackupScheduler.Create(FHttpServer);
  FBackupScheduler.Start;
  FHttpServer.SetStickyReminderTargetNotifier(QueueReminderTargets);
  FHttpServer.SetExchangeReceivedNotifier(QueueReminderTargets);
  FReminderScheduler := TReminderScheduler.Create(FHttpServer,
    procedure(const Targets:TReminderTargets)
    begin
      QueueReminderTargets(Targets);
    end);
  FReminderScheduler.Start;

  // Die erste Prüfung erfolgt bewusst leicht verzögert, damit der Agent
  // Die erste Prüfung erfolgt bewusst leicht verzögert, damit der Agent
  // vollständig gestartet ist. Danach wird einmal täglich erneut geprüft.
  SetTimer(FWindowHandle, TIMER_AUTO_UPDATE, INITIAL_UPDATE_DELAY_MS, nil);
  SetTimer(FWindowHandle, TIMER_APPEARANCE, 1000, nil);
end;


destructor TTrayIcon.Destroy;
begin
  if FHttpServer<>nil then begin FHttpServer.SetExchangeReceivedNotifier(nil);FHttpServer.SetStickyReminderTargetNotifier(nil);end;
  if FWindowHandle <> 0 then KillTimer(FWindowHandle, TIMER_APPEARANCE);
  FReminderScheduler.Free;
{$IFDEF MACOS}FReminderActions.Free;{$ENDIF}
{$IFDEF MSWINDOWS}FWindowsReminderActions.Free;{$ENDIF}
  FReminderQueue.Free;FReminderLock.Free;
  if FBackupScheduler <> nil then
  begin
    FBackupScheduler.Stop;
    FBackupScheduler.BackupOnExit;
    FBackupScheduler.Free;
    FBackupScheduler := nil;
  end;

  if FWindowHandle <> 0 then
    KillTimer(FWindowHandle, TIMER_AUTO_UPDATE);

  if FHttpServer <> nil then
    FHttpServer.OnGraphSignInRequested := nil;
  RemoveTrayIcon;
  DestroyTrayMenu;

  if FWindowHandle <> 0 then
  begin
    DeallocateHWnd(FWindowHandle);
    FWindowHandle := 0;
  end;

  inherited;
end;


procedure TTrayIcon.SetState(const State: TTrayState);
begin
  if FState = State then
  begin
    UpdateTrayIcon;
    Exit;
  end;

  FState := State;
  UpdateTrayIcon;
end;


procedure TTrayIcon.Run;
var
  Message: TMsg;
begin
  while GetMessage(Message, 0, 0, 0) do
  begin
    TranslateMessage(Message);
    DispatchMessage(Message);
  end;
end;


class procedure TTrayIcon.RequestRunningInstanceShutdown;
var
  ShutdownMessage: UINT;
begin
  ShutdownMessage := RegisterWindowMessage('MailNotesAgent.Shutdown');
  if ShutdownMessage <> 0 then
    PostMessage(HWND_BROADCAST, ShutdownMessage, 0, 0);
end;


procedure TTrayIcon.WindowMessage(var Message: TMessage);
begin
  if (FShutdownMessage <> 0) and (Message.Msg = FShutdownMessage) then
  begin
    RemoveTrayIcon;
    PostQuitMessage(0);
    Message.Result := 0;
    Exit;
  end;

  case Message.Msg of
    WM_MAILNOTES_REOPEN_STICKIES:
      begin
        RefreshStickyMenu;
        SetForegroundWindow(FWindowHandle);
        TrackPopupMenu(FStickyMenu, TPM_RIGHTBUTTON or TPM_BOTTOMALIGN or TPM_LEFTALIGN,
          FTrayMenuPoint.X, FTrayMenuPoint.Y, 0, FWindowHandle, nil);
        PostMessage(FWindowHandle, WM_NULL, 0, 0);
        Message.Result := 0;
        Exit;
      end;
    WM_INITMENUPOPUP:
      if HMENU(Message.WParam) = FStickyMenu then
      begin
        RefreshStickyMenu;
        Message.Result := 0;
        Exit;
      end;
    WM_MENUSELECT:
      begin
        KillTimer(FWindowHandle,1039);if FStickyHint<>nil then FStickyHint.ReleaseHandle;
        FStickyHintText:='';
        var Index:=Integer(LoWord(Message.WParam))-30000;
        if (HMENU(Message.LParam)=FStickyMenu) and ((HiWord(Message.WParam) and MF_POPUP)=0) and
          (Index>=0) and (Index<Length(FStickyMenuHints)) then begin
          FStickyHintText:=FStickyMenuHints[Index];SetTimer(FWindowHandle,1039,650,nil);
        end;
        Message.Result:=0;Exit;
      end;
    WM_EXITMENULOOP:
      begin KillTimer(FWindowHandle,1039);FStickyHintText:='';if FStickyHint<>nil then FStickyHint.ReleaseHandle;Message.Result:=0;Exit;end;
    WM_TIMER:
      if Message.WParam=1039 then begin
        KillTimer(FWindowHandle,1039);
        if FStickyHintText<>'' then begin
          if FStickyHint=nil then FStickyHint:=THintWindow.Create(nil);
          var P:TPoint;GetCursorPos(P);
          var R:=FStickyHint.CalcHintRect(520,FStickyHintText,nil);OffsetRect(R,P.X+16,P.Y+20);
          FStickyHint.ActivateHint(R,FStickyHintText);
        end;
        Message.Result:=0;Exit;
      end else if Message.WParam = TIMER_APPEARANCE then
      begin
        if LanguageRestartDue then begin FRestartRequested:=True;PostQuitMessage(0);end
        else RefreshAppearance;Message.Result := 0;Exit;end
      else if Message.WParam = TIMER_AUTO_UPDATE then
      begin
        KillTimer(FWindowHandle, TIMER_AUTO_UPDATE);
        StartAutomaticUpdateCheck;
        SetTimer(
          FWindowHandle,
          TIMER_AUTO_UPDATE,
          DAILY_UPDATE_INTERVAL_MS,
          nil
        );
        Message.Result := 0;
        Exit;
      end;

    WM_MAILNOTES_GRAPH_SIGNIN:
      begin
        SignInMicrosoftGraph;
        Message.Result := 0;
        Exit;
      end;

    WM_MAILNOTES_UPDATE_RESULT:
      begin
        HandleAutomaticUpdateResult(Pointer(Message.WParam));
        Message.Result := 0;
        Exit;
      end;

    WM_MAILNOTES_TRAY:
      case Message.LParam of
        WM_LBUTTONUP,
        WM_RBUTTONUP,
        WM_CONTEXTMENU:
          ShowTrayMenu;
      end;

    WM_COMMAND:
      ExecuteMenuCommand(LoWord(Message.WParam));

    WM_DESTROY:
      PostQuitMessage(0);
  else
    Message.Result := DefWindowProc(FWindowHandle, Message.Msg, Message.WParam, Message.LParam);
  end;
end;


procedure TTrayIcon.CreateTrayMenu;
begin
  FPopupMenu := CreatePopupMenu;

  if FPopupMenu = 0 then
    RaiseLastOSError;

  AppendMenu(FPopupMenu, MF_STRING or MF_GRAYED, MENU_STATUS, PChar(StatusText));
  AppendMenu(FPopupMenu, MF_STRING, MENU_SHOW_STATUS,
    PChar('MailNotes Agent v' + TAppInfo.Version));
  AppendMenu(FPopupMenu, MF_STRING, MENU_NEW_STICKY_NOTE, PChar(RSNewStickyNote));
  FStickyMenu:=CreatePopupMenu;AppendMenu(FPopupMenu,MF_POPUP,NativeUInt(FStickyMenu),PChar(RSStickyNotes));
  AppendMenu(FPopupMenu, MF_STRING, MENU_CHECK_UPDATES, PChar(RSTrayIconNachUpdatesSuchen));
  AppendMenu(FPopupMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(FPopupMenu, MF_STRING, MENU_OPEN_DATA, PChar(RSOpenDataDirectory));
  AppendMenu(FPopupMenu, MF_STRING, MENU_OPEN_LOG, PChar(RSOpenLogFile));
  AppendMenu(FPopupMenu, MF_STRING, MENU_CHANGE_DATABASE, PChar(RSChangeDatabasePath));
  AppendMenu(FPopupMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(FPopupMenu, MF_STRING, MENU_GRAPH_SIGN_IN, PChar(RSTrayIconMicrosoftGraphAnmelden));
  AppendMenu(FPopupMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(FPopupMenu, MF_STRING, MENU_BACKUP_DATABASE, PChar(RSTrayIconDatenbankSichern));
  AppendMenu(FPopupMenu, MF_STRING, MENU_RESTORE_DATABASE, PChar(RSTrayIconDatenbankWiederherstellen));
  AppendMenu(FPopupMenu, MF_STRING, MENU_CHANGE_BACKUP_DIRECTORY, PChar(RSChangeBackupDirectory));

  FBackupAutoMenu := CreatePopupMenu;
  if FBackupAutoMenu = 0 then
    RaiseLastOSError;
  AppendMenu(FPopupMenu, MF_POPUP, NativeUInt(FBackupAutoMenu), PChar(RSTrayIconAutomatischesBackup));
  UpdateAutoBackupMenu;

  AppendMenu(FPopupMenu, MF_SEPARATOR, 0, nil);
  AppendMenu(FPopupMenu, MF_STRING, MENU_EXIT, PChar(RSTrayIconMailNotesAgentBeenden));
end;


procedure TTrayIcon.DestroyTrayMenu;
begin
  KillTimer(FWindowHandle,1039);FreeAndNil(FStickyHint);
  if FPopupMenu <> 0 then
  begin
    DestroyMenu(FPopupMenu);
    FPopupMenu := 0;
  end;
end;


procedure TTrayIcon.AddTrayIcon;
var
  NotifyData: TNotifyIconData;
begin
  if FIconAdded then
    Exit;

  FillChar(NotifyData, SizeOf(NotifyData), 0);
  NotifyData.cbSize := SizeOf(NotifyData);
  NotifyData.Wnd := FWindowHandle;
  NotifyData.uID := 1;
  NotifyData.uFlags := NIF_MESSAGE or NIF_TIP;
  NotifyData.uCallbackMessage := WM_MAILNOTES_TRAY;
  StrPLCopy(NotifyData.szTip, 'MailNotes Agent', Length(NotifyData.szTip) - 1);

  if not Shell_NotifyIcon(NIM_ADD, @NotifyData) then
    RaiseLastOSError;

  FIconAdded := True;
  UpdateTrayIcon;
end;


procedure TTrayIcon.RemoveTrayIcon;
var
  NotifyData: TNotifyIconData;
begin
  if FIconAdded then
  begin
    FillChar(NotifyData, SizeOf(NotifyData), 0);
    NotifyData.cbSize := SizeOf(NotifyData);
    NotifyData.Wnd := FWindowHandle;
    NotifyData.uID := 1;
    Shell_NotifyIcon(NIM_DELETE, @NotifyData);
    FIconAdded := False;
  end;

  if FIconHandle <> 0 then
  begin
    DestroyIcon(FIconHandle);
    FIconHandle := 0;
  end;
end;


procedure TTrayIcon.UpdateTrayIcon;
var
  NewIcon: HICON;
  OldIcon: HICON;
  NotifyData: TNotifyIconData;
  BackupDirectory: string;
begin
  FIconStyle := TIconAppearance.Style;
  FUseLightInk := TIconAppearance.UseLightInk;
  FTrayImageSize:=CurrentTrayImageSize;
  var Badge:=0;if IconResourceID in [1,4] then Badge:=1 else if IconResourceID in [2,5] then Badge:=2;
  NewIcon:=LoadTrayImage(TIconAppearance.WindowsResourceName(FIconStyle,IconResourceID=6,FUseLightInk),FTrayImageSize,Badge);
  if NewIcon = 0 then NewIcon := CreateMailNotesIcon(IconResourceID);

  // CopyIcon liefert auch für das Fallback ein eigenes Handle. Dadurch kann
  // FIconHandle beim nächsten Wechsel immer gefahrlos freigegeben werden.
  if NewIcon = 0 then
    NewIcon := CopyIcon(LoadIcon(0, IDI_APPLICATION));

  FillChar(NotifyData, SizeOf(NotifyData), 0);
  NotifyData.cbSize := SizeOf(NotifyData);
  NotifyData.Wnd := FWindowHandle;
  NotifyData.uID := 1;
  NotifyData.uFlags := NIF_ICON or NIF_TIP;
  NotifyData.hIcon := NewIcon;

  StrPLCopy(
    NotifyData.szTip,
    PChar(RSTrayIconMailNotesAgent + StatusText),
    Length(NotifyData.szTip) - 1
  );

  if FIconAdded then
    Shell_NotifyIcon(NIM_MODIFY, @NotifyData);

  OldIcon := FIconHandle;
  FIconHandle := NewIcon;

  if OldIcon <> 0 then
    DestroyIcon(OldIcon);

  ModifyMenu(
    FPopupMenu,
    MENU_STATUS,
    MF_BYCOMMAND or MF_STRING or MF_GRAYED,
    MENU_STATUS,
    PChar(StatusText)
  );

  BackupDirectory := TAppPaths.BackupDirectory;
  if (BackupDirectory <> '') and TDirectory.Exists(BackupDirectory) then
    ModifyMenu(
      FPopupMenu, MENU_BACKUP_DATABASE, MF_BYCOMMAND or MF_STRING,
      MENU_BACKUP_DATABASE, PChar(RSTrayIconDatenbankSichern2)
    )
  else
    ModifyMenu(
      FPopupMenu, MENU_BACKUP_DATABASE, MF_BYCOMMAND or MF_STRING,
      MENU_BACKUP_DATABASE, PChar(RSTrayIconDatenbankSichern)
    );

  UpdateUpdateMenu;
end;


procedure TTrayIcon.ShowTrayMenu;
var
  CursorPosition: TPoint;
begin
  RefreshStickyMenu;
  GetCursorPos(CursorPosition);
  FTrayMenuPoint := CursorPosition;
  SetForegroundWindow(FWindowHandle);

  TrackPopupMenu(
    FPopupMenu,
    TPM_RIGHTBUTTON or TPM_BOTTOMALIGN or TPM_LEFTALIGN,
    CursorPosition.X,
    CursorPosition.Y,
    0,
    FWindowHandle,
    nil
  );

  PostMessage(FWindowHandle, WM_NULL, 0, 0);
end;


procedure TTrayIcon.ExecuteMenuCommand(const CommandID: NativeUInt);
begin
  if (CommandID >= MENU_DELETE_STICKY_FIRST) and
     (CommandID < MENU_DELETE_STICKY_FIRST + NativeUInt(Length(FStickyMenuIDs))) then begin
    var Index := CommandID - MENU_DELETE_STICKY_FIRST;
    var ID := FStickyMenuIDs[Index];
    var Prompt := Format(RSDeleteStickyPrompt, [FStickyMenuTitles[Index]]);
    if MessageBox(FWindowHandle, PChar(Prompt), PChar(RSTrayIconHaftnotizLoschen),
       MB_YESNO or MB_ICONWARNING or MB_DEFBUTTON2) = IDYES then begin
      try
        FHttpServer.DeleteStickyNote(ID);
      except
        on E: Exception do MessageBox(FWindowHandle, PChar(E.Message),
          PChar(RSTrayIconHaftnotizKonnteNichtGeloschtWerden), MB_OK or MB_ICONERROR);
      end;
    end;
    PostMessage(FWindowHandle, WM_MAILNOTES_REOPEN_STICKIES, 0, 0);
    Exit;
  end;
  if (CommandID>=30000) and (CommandID<30000+NativeUInt(Length(FStickyMenuIDs))) then begin
    try FHttpServer.ToggleStickyNote(FStickyMenuIDs[CommandID-30000]);except on E:Exception do TMNDiagnostics.Error('StickyMenu',E.Message);end;Exit;
  end;
  case CommandID of
    MENU_NEW_STICKY_NOTE:
      try
        FHttpServer.OpenNewStickyNote;
      except
        on E: Exception do MessageBox(FWindowHandle, PChar(E.Message),
          PChar(RSTrayIconHaftnotizKannNichtErstelltWerden), MB_OK or MB_ICONERROR);
      end;
    MENU_STICKY_NOTES:
      FHttpServer.OpenStickyManager;
    MENU_STICKY_SETTINGS:
      FHttpServer.OpenStickyToolbarSettings;
    MENU_SHOW_STATUS:
      ShowStatusDialog;

    MENU_CHECK_UPDATES:
      CheckForUpdates;

    MENU_OPEN_DATA:
      OpenDataDirectory;

    MENU_OPEN_LOG:
      OpenLogFile;

    MENU_CHANGE_DATABASE:
      ChangeDatabasePath;

    MENU_GRAPH_SIGN_IN:
      SignInMicrosoftGraph;


    MENU_BACKUP_DATABASE:
      CreateDatabaseBackup;

    MENU_RESTORE_DATABASE:
      RestoreDatabaseBackup;

    MENU_CHANGE_BACKUP_DIRECTORY:
      ChangeBackupDirectory;

    MENU_BACKUP_INTERVAL_1:
      SetAutoBackupIntervalByIndex(0);

    MENU_BACKUP_INTERVAL_2:
      SetAutoBackupIntervalByIndex(1);

    MENU_BACKUP_INTERVAL_3:
      SetAutoBackupIntervalByIndex(2);

    MENU_BACKUP_AUTO_OFF:
      begin
        TBackupSettings.SetSelectedIntervalHours(0);
        UpdateAutoBackupMenu;
      end;

    MENU_EXIT:
      begin
        RemoveTrayIcon;
        PostQuitMessage(0);
      end;
  end;
end;



procedure TTrayIcon.SetAutoBackupIntervalByIndex(const AIndex: Integer);
var
  Intervals: TBackupIntervals;
  Count: Integer;
begin
  Count := TBackupSettings.LoadIntervals(Intervals);
  if (AIndex < 0) or (AIndex >= Count) then
    Exit;
  TBackupSettings.SetSelectedIntervalHours(Intervals[AIndex]);
  UpdateAutoBackupMenu;
end;

procedure TTrayIcon.UpdateAutoBackupMenu;
const
  MenuIDs: array[0..MAX_BACKUP_INTERVALS - 1] of NativeUInt = (
    MENU_BACKUP_INTERVAL_1,
    MENU_BACKUP_INTERVAL_2,
    MENU_BACKUP_INTERVAL_3
  );
var
  Intervals: TBackupIntervals;
  Count, I, Selected: Integer;
  Flags: UINT;
begin
  if FBackupAutoMenu = 0 then
    Exit;

  while GetMenuItemCount(FBackupAutoMenu) > 0 do
    DeleteMenu(FBackupAutoMenu, 0, MF_BYPOSITION);

  Count := TBackupSettings.LoadIntervals(Intervals);
  Selected := TBackupSettings.SelectedIntervalHours;
  for I := 0 to Count - 1 do
  begin
    Flags := MF_STRING;
    if Selected = Intervals[I] then
      Flags := Flags or MF_CHECKED;
    AppendMenu(FBackupAutoMenu, Flags, MenuIDs[I],
      PChar(TBackupSettings.IntervalCaption(Intervals[I])));
  end;
  AppendMenu(FBackupAutoMenu, MF_SEPARATOR, 0, nil);
  Flags := MF_STRING;
  if Selected = 0 then
    Flags := Flags or MF_CHECKED;
  AppendMenu(FBackupAutoMenu, Flags, MENU_BACKUP_AUTO_OFF, PChar(RSTrayIconAus));
end;

function TTrayIcon.SelectBackupDirectory(out ADirectory: string): Boolean;
var
  BrowseInfo: TBrowseInfoW;
  ItemIDList: PItemIDList;
  PathBuffer: array[0..MAX_PATH] of WideChar;
begin
  Result := False;
  ADirectory := '';
  FillChar(BrowseInfo, SizeOf(BrowseInfo), 0);
  FillChar(PathBuffer, SizeOf(PathBuffer), 0);
  BrowseInfo.hwndOwner := FWindowHandle;
  BrowseInfo.lpszTitle := PChar(AgentText('Backup-Ziel für MailNotes auswählen'));
  BrowseInfo.ulFlags := BIF_RETURNONLYFSDIRS or BIF_NEWDIALOGSTYLE;

  ItemIDList := SHBrowseForFolderW(BrowseInfo);
  if ItemIDList = nil then
    Exit;
  try
    if SHGetPathFromIDListW(ItemIDList, PathBuffer) then
    begin
      ADirectory := PathBuffer;
      Result := ADirectory <> '';
    end;
  finally
    CoTaskMemFree(ItemIDList);
  end;
end;

procedure TTrayIcon.ChangeBackupDirectory;
var
  DirectoryName: string;
begin
  if not SelectBackupDirectory(DirectoryName) then
    Exit;

  TAppPaths.SetBackupDirectory(DirectoryName);
  UpdateTrayIcon;
  MessageBoxW(FWindowHandle, PWideChar(DirectoryName),
    PChar(RSTrayIconBackupZielGespeichert), MB_OK or MB_ICONINFORMATION);
end;

procedure TTrayIcon.QueueGraphSignIn;
begin
  // Der HTTP-Worker stellt nur eine Nachricht zu; der Browser-Dialog
  // startet spaeter in der normalen Windows-Nachrichtenschleife.
  if FWindowHandle <> 0 then
    PostMessage(FWindowHandle, WM_MAILNOTES_GRAPH_SIGNIN, 0, 0);
end;

procedure TTrayIcon.SignInMicrosoftGraph;
var
  Verifier: string;
  AuthResult: TGraphAuthorizationResult;
  Tokens: TGraphTokenResult;
  UserInfo: TGraphUserInfo;
  GraphAccounts: TGraphAccounts;
  ErrorText: string;
  MailboxAddress: string;
begin
  try
    if not TGraphAuth.Authorize(Verifier, AuthResult) then
    begin
      ErrorText := AuthResult.ErrorDescription;
      if ErrorText = '' then
        ErrorText := AuthResult.Error;
      if ErrorText = '' then
        ErrorText := RSTrayIconDieMicrosoftGraphAnmeldungWurdeAbgebrochen;
      MessageBox(FWindowHandle, PChar(ErrorText), PChar(RSTrayIconMailNotesMicrosoftGraph),
        MB_OK or MB_ICONWARNING);
      Exit;
    end;

    if not TGraphAuth.ExchangeAuthorizationCode(
      AuthResult.AuthorizationCode, Verifier, Tokens, ErrorText) then
    begin
      MessageBox(FWindowHandle, PChar(RSTrayIconDieGraphAnmeldungKonnteNichtAbgeschlossen +
        sLineBreak + sLineBreak + ErrorText), PChar(RSTrayIconMailNotesMicrosoftGraph),
        MB_OK or MB_ICONERROR);
      Exit;
    end;

    if not TGraphAuth.GetMe(Tokens.AccessToken, UserInfo, ErrorText) then
    begin
      MessageBox(FWindowHandle, PChar(RSTrayIconDasAngemeldeteGraphKontoKonnteNicht +
        sLineBreak + sLineBreak + ErrorText), PChar(RSTrayIconMailNotesMicrosoftGraph),
        MB_OK or MB_ICONERROR);
      Exit;
    end;

    MailboxAddress := Trim(UserInfo.Mail);
    if MailboxAddress = '' then
      MailboxAddress := Trim(UserInfo.UserPrincipalName);

    if MailboxAddress = '' then
    begin
      MessageBox(FWindowHandle,
        PChar(AgentText('Microsoft Graph hat keine Mailadresse für das angemeldete Konto geliefert.')),
        PChar(RSTrayIconMailNotesMicrosoftGraph), MB_OK or MB_ICONERROR);
      Exit;
    end;

    if Tokens.RefreshToken = '' then
    begin
      MessageBox(FWindowHandle,
        PChar(RSTrayIconMicrosoftGraphHatKeinRefreshToken),
        PChar(RSTrayIconMailNotesMicrosoftGraph), MB_OK or MB_ICONERROR);
      Exit;
    end;

    TGraphTokenStore.SaveRefreshToken(MailboxAddress, Tokens.RefreshToken);

    GraphAccounts := TGraphAccounts.Create(FHttpServer.Database);
    try
      GraphAccounts.MarkAvailable(
        MailboxAddress,
        TGraphAuth.ConfiguredTenantID,
        UserInfo.ID
      );
    finally
      GraphAccounts.Free;
    end;

    MessageBox(FWindowHandle,
      PChar(AgentText('Microsoft Graph ist jetzt für ') +
        MailboxAddress + AgentText(' eingerichtet.')),
      PChar(RSTrayIconMailNotesMicrosoftGraph), MB_OK or MB_ICONINFORMATION);
  except
    on E: Exception do
      MessageBox(FWindowHandle,
        PChar(RSTrayIconMicrosoftGraphKonnteNichtEingerichtetWerden +
          sLineBreak + sLineBreak + E.Message),
        PChar(RSTrayIconMailNotesMicrosoftGraph), MB_OK or MB_ICONERROR);
  end;
end;


procedure TTrayIcon.CreateDatabaseBackup;
var
  DirectoryName: string;
  BackupFile: string;
begin
  if FHttpServer = nil then
    Exit;

  DirectoryName := TAppPaths.BackupDirectory;
  if (DirectoryName = '') or not TDirectory.Exists(DirectoryName) then
  begin
    if not SelectBackupDirectory(DirectoryName) then
      Exit;
    TAppPaths.SetBackupDirectory(DirectoryName);
    UpdateTrayIcon;
  end;

  try
    BackupFile := FHttpServer.CreateDatabaseBackup(DirectoryName);
    MessageBoxW(FWindowHandle,
      PWideChar(AgentText('Backup erfolgreich:') + sLineBreak + sLineBreak + BackupFile),
      PChar(RSTrayIconMailNotesBackup), MB_OK or MB_ICONINFORMATION);
  except
    on E: Exception do
      MessageBoxW(FWindowHandle, PWideChar(E.Message), PChar(AgentText('Backup fehlgeschlagen')),
        MB_OK or MB_ICONERROR);
  end;
end;

procedure TTrayIcon.RestoreDatabaseBackup;
var
  Dialog: TOpenFilenameW;
  FileBuffer: array[0..32767] of WideChar;
  InitialDir, SelectedFile, FilterText: string;
begin
  if FHttpServer = nil then Exit;
  if MessageBoxW(FWindowHandle,
    PChar(RSTrayIconDieAktuelleDatenbankWirdDurchEine + sLineBreak +
    RSTrayIconBitteSchliessenSieVorherAlleMailNotes + sLineBreak +
    RSTrayIconMochtenSieFortfahren), PChar(RSTrayIconMailNotesDatenbankWiederherstellen),
    MB_YESNO or MB_ICONWARNING or MB_DEFBUTTON2) <> IDYES then Exit;

  FillChar(Dialog, SizeOf(Dialog), 0);
  FillChar(FileBuffer, SizeOf(FileBuffer), 0);
  InitialDir := TAppPaths.BackupDirectory;
  FilterText := AgentText('MailNotes-Sicherungen (*.zip;*.sqlite)') + #0 + '*.zip;*.sqlite' + #0 +
    AgentText('Alle Dateien (*.*)') + #0 + '*.*' + #0#0;
  Dialog.lStructSize := SizeOf(Dialog);
  Dialog.hwndOwner := FWindowHandle;
  Dialog.lpstrFilter := PWideChar(FilterText);
  Dialog.lpstrFile := @FileBuffer[0];
  Dialog.nMaxFile := Length(FileBuffer);
  if (InitialDir <> '') and TDirectory.Exists(InitialDir) then
    Dialog.lpstrInitialDir := PWideChar(InitialDir);
  Dialog.Flags := OFN_FILEMUSTEXIST or OFN_PATHMUSTEXIST or OFN_EXPLORER;
  if not GetOpenFileNameW(Dialog) then Exit;
  SelectedFile := string(PWideChar(@FileBuffer[0]));
  try
    FHttpServer.RestoreDatabaseBackup(SelectedFile);
    if MessageBoxW(FWindowHandle,
      PChar(RSTrayIconDatenbankWurdeWiederhergestellt + sLineBreak +
      RSTrayIconMailNotesAgentJetztNeuStartenEmpfohlen),
      PChar(RSTrayIconMailNotesRestore), MB_YESNO or MB_ICONINFORMATION or MB_DEFBUTTON1) = IDYES then
    begin
      FRestartRequested := True;
      PostQuitMessage(0);
    end;
  except
    on E: Exception do
      MessageBoxW(FWindowHandle, PWideChar(E.Message),
        PChar(RSTrayIconWiederherstellungFehlgeschlagen), MB_OK or MB_ICONERROR);
  end;
end;

procedure TTrayIcon.ChangeDatabasePath;
const
  FILE_BUFFER_CHARS = 32768;
var
  Dialog: TOpenFilenameW;
  FileBuffer: array[0..FILE_BUFFER_CHARS - 1] of WideChar;
  InitialDir: string;
  CurrentFile: string;
  NewPath: string;
  Mode: string;
  InfoText: string;
  Filter: string;
begin
  if FHttpServer = nil then
  begin
    MessageBoxW(
      FWindowHandle,
      PChar(AgentText('Der HTTP-Server ist nicht verfügbar.')),
      PChar(RSTrayIconDatenbankpfadKannNichtGeandertWerden),
      MB_OK or MB_ICONERROR
    );
    Exit;
  end;

  CurrentFile := TAppPaths.DatabaseFile;
  InitialDir := ExtractFilePath(CurrentFile);

  FillChar(FileBuffer, SizeOf(FileBuffer), 0);
  StrPLCopy(FileBuffer, ExtractFileName(CurrentFile), FILE_BUFFER_CHARS - 1);

  // Windows benötigt für die Filterliste eingebettete #0-Zeichen.
  Filter := AgentText('SQLite-Datenbank (*.sqlite)') + #0 + '*.sqlite' + #0 +
            AgentText('Alle Dateien (*.*)') + #0 + '*.*' + #0 + #0;

  FillChar(Dialog, SizeOf(Dialog), 0);
  Dialog.lStructSize := SizeOf(Dialog);
  Dialog.hwndOwner := FWindowHandle;
  Dialog.lpstrFilter := PWideChar(Filter);
  Dialog.nFilterIndex := 1;
  Dialog.lpstrFile := @FileBuffer[0];
  Dialog.nMaxFile := FILE_BUFFER_CHARS;
  Dialog.lpstrInitialDir := PWideChar(InitialDir);
  Dialog.lpstrTitle := PChar(AgentText('MailNotes-Datenbank auswählen'));
  Dialog.lpstrDefExt := 'sqlite';
  Dialog.Flags := OFN_EXPLORER or OFN_PATHMUSTEXIST or OFN_HIDEREADONLY;

  // GetSaveFileName ist hier bewusst gewählt: So kann entweder eine bereits
  // vorhandene Datenbank ausgewählt oder in einem neuen Zielordner eine neue
  // MailNotes.sqlite angegeben werden. Die Datei wird vom Dialog selbst nicht
  // angelegt oder überschrieben.
  if not GetSaveFileNameW(Dialog) then
    Exit;

  NewPath := FileBuffer;
  if Trim(NewPath) = '' then
    Exit;

  try
    NewPath := FHttpServer.ChangeDatabasePath(NewPath, Mode);

    if SameText(Mode, 'adopted') then
      InfoText := AgentText('Die vorhandene Datenbank wurde übernommen.')
    else if SameText(Mode, 'moved') then
      InfoText := AgentText('Die bisherige Datenbank wurde an den neuen Ort kopiert und übernommen.')
    else
      InfoText := AgentText('Der Datenbankpfad ist unverändert.');

    MessageBoxW(
      FWindowHandle,
      PWideChar(InfoText + sLineBreak + sLineBreak + NewPath),
      PChar(RSTrayIconDatenbankpfadAktualisiert),
      MB_OK or MB_ICONINFORMATION
    );
  except
    on E: Exception do
      MessageBoxW(
        FWindowHandle,
        PWideChar(E.Message),
        PChar(RSTrayIconDatenbankpfadKonnteNichtGeandertWerden),
        MB_OK or MB_ICONERROR
      );
  end;
end;


procedure TTrayIcon.ShowStatusDialog;
begin
  ShowMailNotesStatusDialog(FWindowHandle);
end;


procedure TTrayIcon.CheckForUpdates;
var
  CheckResult: TUpdateCheckResult;
  InstallerFile: string;
  Answer: Integer;
begin
  InstallerFile := '';
  SetCursor(LoadCursor(0, IDC_WAIT));
  try
    CheckResult := TMailNotesUpdater.CheckLatest;
  finally
    SetCursor(LoadCursor(0, IDC_ARROW));
  end;

  if CheckResult.Success then
    ApplyUpdateCheckResult(CheckResult);

  if not CheckResult.Success then
  begin
    MessageBoxW(
      FWindowHandle,
      PWideChar(AgentText('Die Updatesuche ist fehlgeschlagen.') + sLineBreak +
        sLineBreak + CheckResult.ErrorMessage),
      'MailNotes Agent',
      MB_OK or MB_ICONERROR
    );
    Exit;
  end;

  if not CheckResult.UpdateAvailable then
  begin
    MessageBoxW(
      FWindowHandle,
      PWideChar('MailNotes Agent ist aktuell.' + sLineBreak + sLineBreak +
        RSTrayIconInstallierteVersion + CheckResult.CurrentVersion + sLineBreak +
        RSTrayIconAktuelleVersion + CheckResult.LatestVersion),
      'MailNotes Agent',
      MB_OK or MB_ICONINFORMATION
    );
    Exit;
  end;

  if (FDownloadedVersion = CheckResult.LatestVersion) and
     (FDownloadedInstallerFile <> '') and
     FileExists(FDownloadedInstallerFile) then
  begin
    InstallerFile := FDownloadedInstallerFile;
  end
  else
  begin
    Answer := MessageBoxW(
      FWindowHandle,
      PWideChar(AgentText('Eine neue Version ist verfügbar.') + sLineBreak + sLineBreak +
        'Installiert: ' + CheckResult.CurrentVersion + sLineBreak +
        RSTrayIconVerfugbar + CheckResult.LatestVersion + sLineBreak + sLineBreak +
        RSTrayIconSollDasSetupJetztHeruntergeladenWerden),
      'MailNotes Agent',
      MB_YESNO or MB_ICONINFORMATION or MB_DEFBUTTON1
    );

    if Answer <> IDYES then
      Exit;
  end;

  try
    if InstallerFile = '' then
      InstallerFile := TMailNotesUpdater.DownloadInstaller(
        CheckResult.DownloadUrl,
        CheckResult.AssetName
      );

    Answer := MessageBoxW(
      FWindowHandle,
      PWideChar(AgentText('Das Setup ist bereit:') + sLineBreak +
        InstallerFile + sLineBreak + sLineBreak +
        RSTrayIconSollEsJetztGestartetWerden),
      'MailNotes Agent',
      MB_YESNO or MB_ICONINFORMATION or MB_DEFBUTTON1
    );

    if Answer = IDYES then
      if ShellExecuteW(
        FWindowHandle,
        'open',
        PWideChar(InstallerFile),
        nil,
        PWideChar(ExtractFilePath(InstallerFile)),
        SW_SHOWNORMAL
      ) <= 32 then
        RaiseLastOSError;
  except
    on E: Exception do
      MessageBoxW(
        FWindowHandle,
        PWideChar(AgentText('Das Update konnte nicht heruntergeladen oder gestartet werden.') +
          sLineBreak + sLineBreak + E.Message),
        'MailNotes Agent',
        MB_OK or MB_ICONERROR
      );
  end;
end;



procedure TTrayIcon.StartAutomaticUpdateCheck;
var
  TargetWindow: HWND;
  UpdateThread: TThread;
begin
  if FUpdateCheckRunning then
    Exit;

  FUpdateCheckRunning := True;
  TargetWindow := FWindowHandle;

  UpdateThread := TThread.CreateAnonymousThread(
    procedure
    var
      ResultPointer: PAutomaticUpdateResult;
    begin
      New(ResultPointer);
      ResultPointer^.CheckResult := TMailNotesUpdater.CheckLatest;
      ResultPointer^.InstallerFile := '';
      ResultPointer^.DownloadError := '';

      // Bei der automatischen Prüfung wird ein gefundenes Update bereits
      // im Hintergrund heruntergeladen. Installiert wird erst nach
      // ausdrücklicher Bestätigung durch den Benutzer.
      if ResultPointer^.CheckResult.Success and
         ResultPointer^.CheckResult.UpdateAvailable then
      begin
        try
          ResultPointer^.InstallerFile := TMailNotesUpdater.DownloadInstaller(
            ResultPointer^.CheckResult.DownloadUrl,
            ResultPointer^.CheckResult.AssetName
          );
        except
          on E: Exception do
            ResultPointer^.DownloadError := E.Message;
        end;
      end;

      if not PostMessage(
        TargetWindow,
        WM_MAILNOTES_UPDATE_RESULT,
        WPARAM(ResultPointer),
        0
      ) then
        Dispose(ResultPointer);
    end
  );
  UpdateThread.FreeOnTerminate := True;
  UpdateThread.Start;
end;


procedure TTrayIcon.HandleAutomaticUpdateResult(
  const ResultPointer: Pointer
);
var
  AutomaticResult: TAutomaticUpdateResult;
  CheckResult: TUpdateCheckResult;
  Answer: Integer;
begin
  FUpdateCheckRunning := False;

  if ResultPointer = nil then
    Exit;

  try
    AutomaticResult := PAutomaticUpdateResult(ResultPointer)^;
  finally
    Dispose(PAutomaticUpdateResult(ResultPointer));
  end;

  CheckResult := AutomaticResult.CheckResult;

  // Netzwerk- und Downloadfehler bleiben bei der automatischen Prüfung
  // bewusst still. Die manuelle Updatesuche zeigt weiterhin eine
  // verständliche Meldung und kann jederzeit erneut angestoßen werden.
  if not CheckResult.Success then
    Exit;

  ApplyUpdateCheckResult(CheckResult);

  if not CheckResult.UpdateAvailable then
    Exit;

  if AutomaticResult.InstallerFile <> '' then
  begin
    FDownloadedInstallerFile := AutomaticResult.InstallerFile;
    FDownloadedVersion := CheckResult.LatestVersion;
  end;

  // Falls der Download fehlgeschlagen ist, bleibt lediglich der bisherige
  // Status "Update verfügbar" bestehen. Es erscheint kein störender Dialog.
  if (FDownloadedInstallerFile = '') or
     (FDownloadedVersion <> CheckResult.LatestVersion) or
     not FileExists(FDownloadedInstallerFile) then
    Exit;

  // Pro Agent-Lauf und Version nur einmal automatisch nachfragen.
  // Lehnt der Benutzer ab, bleibt das Update über das Tray-Menü erreichbar.
  if SameText(FUpdatePromptedVersion, CheckResult.LatestVersion) then
    Exit;

  FUpdatePromptedVersion := CheckResult.LatestVersion;

  Answer := MessageBoxW(
    FWindowHandle,
    PWideChar('MailNotes Agent ' + CheckResult.LatestVersion +
      RSTrayIconWurdeHeruntergeladen + sLineBreak + sLineBreak +
      RSTrayIconSollDasUpdateJetztInstalliertWerden),
    'MailNotes Agent',
    MB_YESNO or MB_ICONINFORMATION or MB_DEFBUTTON1
  );

  if Answer = IDYES then
  begin
    if ShellExecuteW(
      FWindowHandle,
      'open',
      PWideChar(FDownloadedInstallerFile),
      nil,
      PWideChar(ExtractFilePath(FDownloadedInstallerFile)),
      SW_SHOWNORMAL
    ) <= 32 then
      MessageBoxW(
        FWindowHandle,
        PChar(RSTrayIconDasHeruntergeladeneSetupKonnteNichtGestartet),
        'MailNotes Agent',
        MB_OK or MB_ICONERROR
      );
  end;
end;


procedure TTrayIcon.ApplyUpdateCheckResult(const CheckResult: TUpdateCheckResult);
begin
  FUpdateAvailable := CheckResult.UpdateAvailable;
  TIconAppearance.SetUpdateAvailable(FUpdateAvailable);

  if FUpdateAvailable then
    FLatestVersion := CheckResult.LatestVersion
  else
    FLatestVersion := '';

  UpdateTrayIcon;
end;

procedure TTrayIcon.UpdateUpdateMenu;
var
  MenuText: string;
begin
  if FPopupMenu = 0 then
    Exit;

  if FUpdateAvailable then
  begin
    if FLatestVersion <> '' then
      MenuText := AgentText('Update verfügbar (') + FLatestVersion + ')...'
    else
      MenuText := AgentText('Update verfügbar...');

    ModifyMenuW(
      FPopupMenu,
      MENU_CHECK_UPDATES,
      MF_BYCOMMAND or MF_STRING,
      MENU_CHECK_UPDATES,
      PWideChar(MenuText)
    );

    SetMenuDefaultItem(
      FPopupMenu,
      MENU_CHECK_UPDATES,
      0
    );
  end
  else
  begin
    ModifyMenuW(
      FPopupMenu,
      MENU_CHECK_UPDATES,
      MF_BYCOMMAND or MF_STRING,
      MENU_CHECK_UPDATES,
      PWideChar('Nach Updates suchen...')
    );

    SetMenuDefaultItem(
      FPopupMenu,
      UINT(-1),
      0
    );
  end;
end;

function TTrayIcon.DisplayState: TTrayState;
begin
  // Fehler und Warnungen haben Vorrang vor einem verfügbaren Update.
  case FState of
    tsError:
      Exit(tsError);
    tsWarning:
      Exit(tsWarning);
  end;

  if FUpdateAvailable then
    Result := tsUpdateAvailable
  else
    Result := tsOK;
end;


procedure TTrayIcon.OpenDataDirectory;
begin
  TAppPaths.EnsureDataDirectory;
  ShellExecute(
    0,
    'open',
    PChar(TAppPaths.DataDirectory),
    nil,
    nil,
    SW_SHOWNORMAL
  );
end;


procedure TTrayIcon.OpenLogFile;
begin
  if TFile.Exists(TAppPaths.LogFile) then
  begin
    ShellExecute(
      0,
      'open',
      PChar(TAppPaths.LogFile),
      nil,
      nil,
      SW_SHOWNORMAL
    );
  end
  else
  begin
    MessageBox(
      FWindowHandle,
      PChar(RSTrayIconDieLogdateiWurdeNochNichtAngelegt),
      'MailNotes Agent',
      MB_OK or MB_ICONINFORMATION
    );
  end;
end;


function TTrayIcon.IconResourceID: Integer;
var
  CurrentState: TTrayState;
begin
  CurrentState := DisplayState;

  if CurrentState = tsUpdateAvailable then
    Exit(6);

  if FIconStyle = 'monochrome' then
  begin
    case CurrentState of
      tsWarning: Result := 4;
      tsError: Result := 5;
    else
      Result := 3;
    end;
  end
  else
  begin
    case CurrentState of
      tsWarning: Result := 1;
      tsError: Result := 2;
    else
      Result := 0;
    end;
  end;
end;

function TTrayIcon.StatusText: string;
begin
  case DisplayState of
    tsWarning:
      Result := RSTrayIconWarnung;

    tsError:
      Result := RSTrayIconFehler;

    tsUpdateAvailable:
      if FLatestVersion <> '' then
        Result := AgentText('Update ') + FLatestVersion + AgentText(' verfügbar')
      else
        Result := AgentText('Update verfügbar');
  else
    Result := RSTrayIconBereit;
  end;
end;

{$ELSEIF Defined(MACOS)}

constructor TMacMenuHandler.Create(const AOwner: TTrayIcon);
begin
  FOwner := AOwner;
  inherited Create;
end;


function TMacMenuHandler.GetObjectiveCClass: PTypeInfo;
begin
  Result := TypeInfo(IMailNotesMenuHandler);
end;


procedure TMacMenuHandler.refreshAppearance(Timer: NSTimer);
begin
  if FOwner <> nil then begin
    if LanguageRestartDue then FOwner.RestartAfterRestore else FOwner.RefreshAppearance;
  end;
end;

procedure TMacMenuHandler.menuWillOpen(menu:NSMenu);
begin if FOwner<>nil then FOwner.RefreshStickyMenu;end;
procedure TMacMenuHandler.showStickyNote(sender:Pointer);
var Item:NSMenuItem;ID:string;
begin
  if (FOwner=nil) or (FOwner.FHttpServer=nil) or (sender=nil) then Exit;
  try Item:=TNSMenuItem.Wrap(sender);if Item.representedObject=nil then Exit;
    ID:=NSStrToStr(TNSString.Wrap(Item.representedObject));FOwner.FHttpServer.ToggleStickyNote(ID);
  except on E:Exception do FOwner.ShowMacMessage(RSTrayIconHaftnotizKannNichtGeoeffnetWerden,E.Message);end;
end;
procedure TMacMenuHandler.askDeleteStickyNote(sender: Pointer);
begin
  if (FOwner = nil) or (FOwner.FHttpServer = nil) or (sender = nil) then Exit;
  var Item := TNSMenuItem.Wrap(sender);
  if Item.representedObject = nil then Exit;
  FOwner.FPendingStickyDelete := NSStrToStr(TNSString.Wrap(Item.representedObject));
  FOwner.ShowRestoreResult(RSTrayIconHaftnotizLoschen,
    Format(RSDeleteStickyPrompt, [NSStrToStr(Item.title)]), False, False, True);
end;

procedure TMacMenuHandler.deleteStickyNoteYes;
begin
  if FOwner = nil then Exit;
  var ID := FOwner.FPendingStickyDelete;
  FOwner.FPendingStickyDelete := '';
  FOwner.CloseRestoreResult;
  try
    if ID <> '' then FOwner.FHttpServer.DeleteStickyNote(ID);
  except
    on E: Exception do begin
      FOwner.ShowRestoreResult(RSTrayIconHaftnotizKonnteNichtGeloschtWerden, E.Message, False);
      Exit;
    end;
  end;
  FOwner.RefreshStickyMenu;
  if FOwner.FStatusItem <> nil then FOwner.FStatusItem.popUpStatusItemMenu(FOwner.FStickyMenu);
end;

procedure TMacMenuHandler.deleteStickyNoteNo;
begin
  if FOwner = nil then Exit;
  FOwner.FPendingStickyDelete := '';
  FOwner.CloseRestoreResult;
  FOwner.RefreshStickyMenu;
  if FOwner.FStatusItem <> nil then FOwner.FStatusItem.popUpStatusItemMenu(FOwner.FStickyMenu);
end;

procedure TMacMenuHandler.showStickyNotes;
begin if (FOwner<>nil) and (FOwner.FHttpServer<>nil) then FOwner.FHttpServer.OpenStickyManager;end;

procedure TMacMenuHandler.showStickyToolbarSettings;
begin
  if (FOwner<>nil) and (FOwner.FHttpServer<>nil) then FOwner.FHttpServer.OpenStickyToolbarSettings;
end;

procedure TMacMenuHandler.newStickyNote;
begin
  if (FOwner = nil) or (FOwner.FHttpServer = nil) then Exit;
  try
    FOwner.FHttpServer.OpenNewStickyNote;
  except
    on E: Exception do
      FOwner.ShowMacMessage(RSTrayIconHaftnotizKannNichtErstelltWerden, E.Message);
  end;
end;

procedure TMacMenuHandler.showAgentInfo;
begin
  if FOwner <> nil then
    FOwner.ShowAgentInfo;
end;


procedure TMacMenuHandler.revealAgentInFinder;
begin
  if FOwner <> nil then
    FOwner.RevealAgentInFinder;
end;


procedure TMacMenuHandler.revealDatabaseInFinder;
begin
  if FOwner <> nil then
    FOwner.RevealDatabaseInFinder;
end;


procedure TMacMenuHandler.revealConfigInFinder;
begin
  if FOwner <> nil then
    FOwner.RevealConfigInFinder;
end;


procedure TMacMenuHandler.revealBackupDirectoryInFinder;
begin
  if FOwner <> nil then
    FOwner.RevealBackupDirectoryInFinder;
end;


procedure TMacMenuHandler.changeDatabasePath;
begin
  if FOwner <> nil then
    FOwner.ChangeDatabasePath;
end;


procedure TMacMenuHandler.createDatabaseBackup;
begin
  if FOwner <> nil then
    FOwner.CreateDatabaseBackup;
end;


procedure TMacMenuHandler.restoreDatabaseBackup;
begin
  if FOwner <> nil then FOwner.RestoreDatabaseBackup;
end;

procedure TMacMenuHandler.restoreRestartYes;
begin
  if FOwner <> nil then FOwner.RestartAfterRestore;
end;

procedure TMacMenuHandler.restoreRestartNo;
begin
  if FOwner <> nil then FOwner.CloseRestoreResult;
end;

procedure TMacMenuHandler.restoreWarningYes;
begin
  if FOwner <> nil then FOwner.ChooseRestoreBackup;
end;

procedure TMacMenuHandler.restoreWarningNo;
begin
  if FOwner <> nil then FOwner.CloseRestoreResult;
end;

procedure TMacMenuHandler.changeBackupDirectory;
begin
  if FOwner <> nil then
    FOwner.ChangeBackupDirectory;
end;

procedure TMacMenuHandler.autoBackupInterval1;
begin
  if FOwner <> nil then
    FOwner.SetAutoBackupIntervalByIndex(0);
end;

procedure TMacMenuHandler.autoBackupInterval2;
begin
  if FOwner <> nil then
    FOwner.SetAutoBackupIntervalByIndex(1);
end;

procedure TMacMenuHandler.autoBackupInterval3;
begin
  if FOwner <> nil then
    FOwner.SetAutoBackupIntervalByIndex(2);
end;

procedure TMacMenuHandler.autoBackupOff;
begin
  if FOwner <> nil then
  begin
    TBackupSettings.SetSelectedIntervalHours(0);
    FOwner.UpdateAutoBackupMenu;
  end;
end;


constructor TTrayIcon.Create(AHttpServer: THttpServer);
var IconDetails: string;
begin
  inherited Create;
  try
    if TMacAppIdentity.Initialize(True, IconDetails) then
      TMNDiagnostics.Write(2, 'AppIcon', IconDetails)
    else TMNDiagnostics.Error('AppIcon', IconDetails);
  except on E: Exception do TMNDiagnostics.Error('AppIcon', E.Message);end;
  FState := tsOK;
  FStatusBar := nil;
  FStatusItem := nil;
  FPopupMenu := nil;
  FStatusImage := nil;
  FInfoWindow := nil;
  FRestoreResultWindow := nil;
  FReminderLock:=TObject.Create;FReminderQueue:=TQueue<TReminderTargets>.Create;
{$IFDEF MACOS}FReminderActions:=TMacReminderActions.Create(ActivateReminderTarget);{$ENDIF}
{$IFDEF MSWINDOWS}FWindowsReminderActions:=TWindowsReminderActions.Create;{$ENDIF}
  FHttpServer := AHttpServer;
  FRestartRequested := False;
  FDatabaseLink := nil;
  FBackupDirectoryLink := nil;
  FLastBackupLabel := nil;
  FBackupMenuItem := nil;
  FBackupScheduler := nil;
  FBackupAutoMenu := nil;
  FBackupOffMenuItem := nil;
  FBackupIntervalMenuItems[0] := nil;
  FBackupIntervalMenuItems[1] := nil;
  FBackupIntervalMenuItems[2] := nil;
  FMenuHandler := TMacMenuHandler.Create(Self);

  CreateStatusItem;
  FAppearanceTimer := TNSTimer.Wrap(TNSTimer.OCClass.scheduledTimerWithTimeInterval(
    1.0, FMenuHandler.GetObjectID, sel_getUid('refreshAppearance:'), nil, True));
  if FAppearanceTimer <> nil then FAppearanceTimer.retain;
  FBackupScheduler := TBackupScheduler.Create(FHttpServer);
  FBackupScheduler.Start;
  FHttpServer.SetStickyReminderTargetNotifier(QueueReminderTargets);
  FHttpServer.SetExchangeReceivedNotifier(QueueReminderTargets);
  FReminderScheduler := TReminderScheduler.Create(FHttpServer,
    procedure(const Targets:TReminderTargets)
    begin
      QueueReminderTargets(Targets);
    end);
  FReminderScheduler.Start;
end;


destructor TTrayIcon.Destroy;
begin
  if FHttpServer<>nil then begin FHttpServer.SetExchangeReceivedNotifier(nil);FHttpServer.SetStickyReminderTargetNotifier(nil);end;
  if FAppearanceTimer <> nil then
  begin FAppearanceTimer.invalidate;FAppearanceTimer.release;FAppearanceTimer := nil;end;
  FReminderScheduler.Free;
{$IFDEF MACOS}FReminderActions.Free;{$ENDIF}
{$IFDEF MSWINDOWS}FWindowsReminderActions.Free;{$ENDIF}
  FReminderQueue.Free;FReminderLock.Free;
  CloseRestoreResult;
  if FBackupScheduler <> nil then
  begin
    FBackupScheduler.Stop;
    FBackupScheduler.BackupOnExit;
    FBackupScheduler.Free;
    FBackupScheduler := nil;
  end;

  if FInfoWindow <> nil then
  begin
    FInfoWindow.close;
    FInfoWindow.release;
    FInfoWindow := nil;
    FDatabaseLink := nil;
    FBackupDirectoryLink := nil;
    FLastBackupLabel := nil;
  end;

  DestroyStatusItem;
  FreeAndNil(FMenuHandler);
  inherited;
end;


procedure TTrayIcon.CreateStatusItem;
begin
  FStatusBar := TNSStatusBar.Wrap(TNSStatusBar.OCClass.systemStatusBar);
  FStatusItem := FStatusBar.statusItemWithLength(NSVariableStatusItemLength);

  if FStatusItem = nil then
    raise Exception.Create(AgentText('Das macOS-Menüleistenicon konnte nicht angelegt werden.'));

  // NSStatusBar hält das Statusitem nicht selbst fest. Ohne retain kann es
  // deshalb wieder aus der Menüleiste verschwinden.
  FStatusItem.retain;
  FStatusItem.setHighlightMode(True);

  CreateTrayMenu;
  FStatusItem.setMenu(FPopupMenu);
  UpdateTrayIcon;
end;


procedure TTrayIcon.DestroyStatusItem;
begin
  if FStatusBar <> nil then
    if FStatusItem <> nil then
      FStatusBar.removeStatusItem(FStatusItem);

  if FStatusImage <> nil then
  begin
    FStatusImage.release;
    FStatusImage := nil;
  end;

  if FPopupMenu <> nil then
  begin
    FBackupMenuItem := nil;
    FBackupAutoMenu := nil;
    FBackupOffMenuItem := nil;
    FBackupIntervalMenuItems[0] := nil;
    FBackupIntervalMenuItems[1] := nil;
    FBackupIntervalMenuItems[2] := nil;
    FPopupMenu.release;
    FPopupMenu := nil;
  end;

  if FStatusItem <> nil then
  begin
    FStatusItem.release;
    FStatusItem := nil;
  end;

  FStatusBar := nil;
end;


procedure TTrayIcon.CreateTrayMenu;
var
  MenuItem: NSMenuItem;
  AutoMenuItem: NSMenuItem;
  BackupDirectory: string;
  BackupCaption: string;
begin
  FPopupMenu := TNSMenu.Wrap(
    TNSMenu.Alloc.initWithTitle(StrToNSStr('MailNotes Agent'))
  );

  MenuItem := TNSMenuItem.Wrap(
    TNSMenuItem.Alloc.initWithTitle(
      StrToNSStr(StatusText),
      nil,
      StrToNSStr('')
    )
  );
  MenuItem.setEnabled(False);
  FPopupMenu.addItem(MenuItem);
  MenuItem.release;

  MenuItem := TNSMenuItem.Wrap(
    TNSMenuItem.Alloc.initWithTitle(
      StrToNSStr('MailNotes Agent v' + TAppInfo.Version),
      sel_getUid('showAgentInfo'),
      StrToNSStr('')
    )
  );
  MenuItem.setTarget(FMenuHandler.GetObjectID);
  FPopupMenu.addItem(MenuItem);
  MenuItem.release;


  MenuItem := TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(
    StrToNSStr(RSNewStickyNote), sel_getUid('newStickyNote'), StrToNSStr('')));
  MenuItem.setTarget(FMenuHandler.GetObjectID);
  FPopupMenu.addItem(MenuItem);
  MenuItem.release;

  FStickyMenu:=TNSMenu.Wrap(TNSMenu.Alloc.initWithTitle(StrToNSStr(RSStickyNotes)));
  FStickyMenu.setAutoenablesItems(False);TStickyMenuDelegateTarget.Wrap((FStickyMenu as ILocalObject).GetObjectID).setMenuDelegate(FMenuHandler.GetObjectID);
  TStickyMenuDelegateTarget.Wrap((FPopupMenu as ILocalObject).GetObjectID).setMenuDelegate(FMenuHandler.GetObjectID);
  MenuItem:=TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(StrToNSStr(RSStickyNotes),nil,StrToNSStr('')));
  MenuItem.setSubmenu(FStickyMenu);FPopupMenu.addItem(MenuItem);MenuItem.release;FStickyMenu.release;

  FPopupMenu.addItem(TNSMenuItem.Wrap(TNSMenuItem.OCClass.separatorItem));

  BackupDirectory := TAppPaths.BackupDirectory;
  if (BackupDirectory <> '') then
    BackupCaption := RSTrayIconDatenbankSichern2
  else
    BackupCaption := AgentText('MailNotes sichern ') + WideChar($2026);

  MenuItem := TNSMenuItem.Wrap(
    TNSMenuItem.Alloc.initWithTitle(
      StrToNSStr(BackupCaption),
      sel_getUid('createDatabaseBackup'),
      StrToNSStr('')
    )
  );
  MenuItem.setTarget(FMenuHandler.GetObjectID);
  FBackupMenuItem := MenuItem;
  FPopupMenu.addItem(MenuItem);
  MenuItem.release;

  MenuItem := TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(
    StrToNSStr(AgentText('Datenbank wiederherstellen ') + WideChar($2026)),
    sel_getUid('restoreDatabaseBackup'), StrToNSStr('')));
  MenuItem.setTarget(FMenuHandler.GetObjectID);
  FPopupMenu.addItem(MenuItem);
  MenuItem.release;

  MenuItem := TNSMenuItem.Wrap(
    TNSMenuItem.Alloc.initWithTitle(
      StrToNSStr(AgentText('Backup-Ziel ändern ') + WideChar($2026)),
      sel_getUid('changeBackupDirectory'),
      StrToNSStr('')
    )
  );
  MenuItem.setTarget(FMenuHandler.GetObjectID);
  FPopupMenu.addItem(MenuItem);
  MenuItem.release;

  FBackupAutoMenu := TNSMenu.Wrap(TNSMenu.Alloc.initWithTitle(StrToNSStr(RSTrayIconAutomatischesBackup)));
  AutoMenuItem := TNSMenuItem.Wrap(
    TNSMenuItem.Alloc.initWithTitle(
      StrToNSStr(RSTrayIconAutomatischesBackup),
      nil,
      StrToNSStr('')
    )
  );
  AutoMenuItem.setSubmenu(FBackupAutoMenu);
  FPopupMenu.addItem(AutoMenuItem);
  AutoMenuItem.release;
  UpdateAutoBackupMenu;

  FPopupMenu.addItem(TNSMenuItem.Wrap(TNSMenuItem.OCClass.separatorItem));

  MenuItem := TNSMenuItem.Wrap(
    TNSMenuItem.Alloc.initWithTitle(
      StrToNSStr(RSTrayIconMailNotesAgentBeenden),
      sel_getUid('terminate:'),
      StrToNSStr('')
    )
  );
  FPopupMenu.addItem(MenuItem);
  MenuItem.release;
end;


procedure TTrayIcon.UpdateTrayIcon;
var
  ImagePath: string;
  NewImage: NSImage;
  StatusMenuItem: NSMenuItem;
  BackupDirectory: string;
begin
  FIconStyle := TIconAppearance.Style;
  ImagePath := TPath.Combine(
    TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..')),
    TPath.Combine(TPath.Combine('Resources', 'StartUp'), IconFileName)
  );

  NewImage := TNSImage.Wrap(
    TNSImage.Alloc.initWithContentsOfFile(StrToNSStr(ImagePath))
  );

  if NewImage = nil then
    raise Exception.CreateFmt(
      AgentText('Das Menüleistenicon wurde nicht gefunden: %s'),
      [ImagePath]
    );

  // Only the new alpha-only monochrome base is a template. Existing
  // warning/error artwork keeps its rendered colors and alpha semantics.
  if FState = tsOK then NewImage.setSize(NSMakeSize(22, 22))
  else NewImage.setSize(NSMakeSize(18, 18));
  if (FIconStyle='monochrome') and (FState=tsOK) then begin
    // Template artwork is tinted by macOS, so RGB gray alone would be ignored.
    // Keep native light/dark adaptation and soften only the image's ink alpha.
    var SoftImage:=TNSImage.Wrap(TNSImage.Alloc.initWithSize(NewImage.size));
    SoftImage.lockFocus;
    try NewImage.drawInRect(NSMakeRect(0,0,22,22),NSMakeRect(0,0,22,22),NSCompositeSourceOver,0.70);
    finally SoftImage.unlockFocus;end;
    NewImage.release;NewImage:=SoftImage;
  end;
  NewImage.setTemplate((FIconStyle = 'monochrome') and (FState = tsOK));
  FStatusItem.setImage(NewImage);

  if FStatusImage <> nil then
    FStatusImage.release;
  FStatusImage := NewImage;

  if (FPopupMenu <> nil) and (FPopupMenu.numberOfItems > 0) then
  begin
    StatusMenuItem := FPopupMenu.itemAtIndex(0);
    StatusMenuItem.setTitle(StrToNSStr(StatusText));
  end;

  if FBackupMenuItem <> nil then
  begin
    BackupDirectory := TAppPaths.BackupDirectory;
    if (BackupDirectory <> '') then
      FBackupMenuItem.setTitle(StrToNSStr(RSTrayIconDatenbankSichern2))
    else
      FBackupMenuItem.setTitle(StrToNSStr(AgentText('MailNotes sichern ') + WideChar($2026)));
  end;
end;




function LastBackupDisplayText(const AFileName: string): string;
var
  BackupTime: TDateTime;
begin
  if AFileName = '' then
    Exit(RSTrayIconLetztesBackupNochKeines);

  if TFile.Exists(AFileName) then
  begin
    BackupTime := TFile.GetLastWriteTime(AFileName);
    Result := RSTrayIconLetztesBackup +
      FormatDateTime('dd.mm.yyyy hh:nn', BackupTime) + sLineBreak +
      IncludeTrailingPathDelimiter(ExtractFileDir(AFileName)) + sLineBreak +
      ExtractFileName(AFileName);
  end
  else
    Result := RSTrayIconLetztesBackup + AFileName;
end;


procedure TTrayIcon.ShowAgentInfo;
var
  ContentView: NSView;
  CaptionLabel: NSTextField;
  VersionLabel: NSTextField;
  AgentLabel: NSTextField;
  DatabaseLabel: NSTextField;
  ConfigLabel: NSTextField;
  ConfigPathLabel: NSButton;
  AgentLink: NSButton;
  ChangeButton: NSButton;
  App: NSApplication;

  function NewLabel(const Text: string; const X, Y, W, H: Single): NSTextField;
  begin
    Result := TNSTextField.Wrap(
      TNSTextField.Alloc.initWithFrame(MakeNSRect(X, Y, W, H))
    );
    Result.setStringValue(StrToNSStr(Text));
    Result.setEditable(False);
    Result.setSelectable(False);
    Result.setBezeled(False);
    Result.setDrawsBackground(False);
  end;

  function NewLink(
    const Text: string;
    const SelectorName: PAnsiChar;
    const X, Y, W, H: Single
  ): NSButton;
  begin
    Result := TNSButton.Wrap(
      TNSButton.Alloc.initWithFrame(MakeNSRect(X, Y, W, H))
    );
    Result.setTitle(StrToNSStr(Text));
    Result.setToolTip(StrToNSStr(Text));
    Result.setBordered(False);
    Result.setFocusRingType(NSFocusRingTypeNone);
    Result.setAlignment(NSLeftTextAlignment);
    Result.setTarget(FMenuHandler.GetObjectID);
    Result.setAction(sel_getUid(SelectorName));
  end;

  function NewButton(
    const Text: string;
    const SelectorName: PAnsiChar;
    const X, Y, W, H: Single
  ): NSButton;
  begin
    Result := TNSButton.Wrap(
      TNSButton.Alloc.initWithFrame(MakeNSRect(X, Y, W, H))
    );
    Result.setTitle(StrToNSStr(Text));
    Result.setBezelStyle(NSRoundedBezelStyle);
    Result.setFocusRingType(NSFocusRingTypeNone);
    Result.setTarget(FMenuHandler.GetObjectID);
    Result.setAction(sel_getUid(SelectorName));
  end;

begin
  if FInfoWindow = nil then
  begin
    FInfoWindow := TNSWindow.Wrap(
      TNSWindow.Alloc.initWithContentRect(
        MakeNSRect(0, 0, 620, 444),
        NSTitledWindowMask or NSClosableWindowMask,
        NSBackingStoreBuffered,
        False
      )
    );

    FInfoWindow.setTitle(StrToNSStr('MailNotes Agent'));
    FInfoWindow.setReleasedWhenClosed(False);
    FInfoWindow.center;

    ContentView := TNSView.Wrap(FInfoWindow.contentView);

    CaptionLabel := NewLabel('MailNotes Agent', 24, 398, 570, 24);
    CaptionLabel.setFont(TNSFont.Wrap(TNSFont.OCClass.boldSystemFontOfSize(16)));
    ContentView.addSubview(CaptionLabel);
    CaptionLabel.release;

    VersionLabel := NewLabel('Version: ' + TAppInfo.Version, 24, 370, 570, 20);
    ContentView.addSubview(VersionLabel);
    VersionLabel.release;

    VersionLabel := NewLabel('Erstellt: ' + TAppInfo.BuildTimeText, 24, 347, 570, 20);
    ContentView.addSubview(VersionLabel);
    VersionLabel.release;

    VersionLabel := NewLabel('Idea & written by Gerhard Waldhelm  © Copyright 2026', 24, 324, 570, 20);
    ContentView.addSubview(VersionLabel);
    VersionLabel.release;

    VersionLabel := NewLabel(AISupportCredit, 24, 304, 570, 20);
    ContentView.addSubview(VersionLabel);
    VersionLabel.release;

    AgentLabel := NewLabel('Agent:', 24, 280, 570, 18);
    ContentView.addSubview(AgentLabel);
    AgentLabel.release;

    AgentLink := NewLink(
      MacAgentAppPath,
      'revealAgentInFinder',
      20, 253, 580, 26
    );
    ContentView.addSubview(AgentLink);
    AgentLink.release;

    DatabaseLabel := NewLabel(AgentText('Datenbank:'), 24, 218, 570, 18);
    ContentView.addSubview(DatabaseLabel);
    DatabaseLabel.release;

    FDatabaseLink := NewLink(
      TAppPaths.DatabaseFile,
      'revealDatabaseInFinder',
      20, 191, 430, 26
    );
    ContentView.addSubview(FDatabaseLink);
    FDatabaseLink.release;

    ChangeButton := NewButton(
      AgentText('Pfad ändern ') + WideChar($2026),
      'changeDatabasePath',
      465, 191, 130, 26
    );
    ContentView.addSubview(ChangeButton);
    ChangeButton.release;

    ConfigLabel := NewLabel('Konfiguration:', 24, 154, 570, 18);
    ContentView.addSubview(ConfigLabel);
    ConfigLabel.release;

    ConfigPathLabel := NewLink(
      TAppPaths.ConfigFile,
      'revealConfigInFinder',
      20, 127, 580, 26
    );
    ContentView.addSubview(ConfigPathLabel);
    ConfigPathLabel.release;

    DatabaseLabel := NewLabel(AgentText('Backup-Ziel:'), 24, 90, 570, 18);
    ContentView.addSubview(DatabaseLabel);
    DatabaseLabel.release;

    FBackupDirectoryLink := NewLink(
      TAppPaths.BackupDirectory,
      'revealBackupDirectoryInFinder',
      20, 63, 430, 26
    );
    ContentView.addSubview(FBackupDirectoryLink);
    FBackupDirectoryLink.release;

    ChangeButton := NewButton(
      AgentText('Ziel ändern ') + WideChar($2026),
      'changeBackupDirectory',
      465, 63, 130, 26
    );
    ContentView.addSubview(ChangeButton);
    ChangeButton.release;

    FLastBackupLabel := NewLabel('', 24, 4, 570, 54);
    ContentView.addSubview(FLastBackupLabel);
    FLastBackupLabel.release;
  end;

  if FDatabaseLink <> nil then
    FDatabaseLink.setTitle(StrToNSStr(TAppPaths.DatabaseFile));

  if FBackupDirectoryLink <> nil then
  begin
    if TAppPaths.BackupDirectory = '' then
      FBackupDirectoryLink.setTitle(StrToNSStr(RSTrayIconNochNichtFestgelegt))
    else
      FBackupDirectoryLink.setTitle(StrToNSStr(TAppPaths.BackupDirectory));
  end;

  if FLastBackupLabel <> nil then
    FLastBackupLabel.setStringValue(StrToNSStr(
      LastBackupDisplayText(TAppPaths.LastSuccessfulBackup)));

  App := TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication);
  App.activateIgnoringOtherApps(True);
  FInfoWindow.makeKeyAndOrderFront(nil);
end;


procedure TTrayIcon.RevealAgentInFinder;
var
  Workspace: NSWorkspace;
begin
  Workspace := TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace);
  Workspace.selectFile(
    StrToNSStr(MacAgentAppPath),
    StrToNSStr('')
  );
end;


procedure TTrayIcon.RevealDatabaseInFinder;
var
  Workspace: NSWorkspace;
begin
  TAppPaths.EnsureDataDirectory;
  Workspace := TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace);

  if TFile.Exists(TAppPaths.DatabaseFile) then
    Workspace.selectFile(
      StrToNSStr(TAppPaths.DatabaseFile),
      StrToNSStr('')
    )
  else
    Workspace.openFile(StrToNSStr(TAppPaths.DataDirectory));
end;


procedure TTrayIcon.RevealConfigInFinder;
var
  Workspace: NSWorkspace;
begin
  TAppPaths.EnsureDataDirectory;
  Workspace := TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace);

  if TFile.Exists(TAppPaths.ConfigFile) then
    Workspace.selectFile(
      StrToNSStr(TAppPaths.ConfigFile),
      StrToNSStr('')
    )
  else
    Workspace.openFile(StrToNSStr(TAppPaths.DataDirectory));
end;


function TTrayIcon.IconFileName: string;
begin
  if FState = tsWarning then
  begin
    if FIconStyle = 'color' then Result := 'MN-WARN.icns' else Result := 'MN-WARN-SW.icns';
  end else if FState = tsError then
  begin
    if FIconStyle = 'color' then Result := 'MN-ERR.icns' else Result := 'MN-ERR-SW.icns';
  end else if FIconStyle = 'color' then Result := 'MailNotes-color.icns'
  else Result := 'MailNotes-monochrome-menu.icns';
end;


procedure TTrayIcon.ShowMacMessage(const AMessage, ADetails: string);
var
  Alert: NSAlert;
begin
  Alert := TNSAlert.Wrap(TNSAlert.Alloc.init);
  try
    Alert.setMessageText(StrToNSStr(AMessage));
    if ADetails <> '' then
      Alert.setInformativeText(StrToNSStr(ADetails));
    Alert.addButtonWithTitle(StrToNSStr('OK'));
    Alert.runModal;
  finally
    Alert.release;
  end;
end;


procedure TTrayIcon.SetAutoBackupIntervalByIndex(const AIndex: Integer);
var
  Intervals: TBackupIntervals;
  Count: Integer;
begin
  Count := TBackupSettings.LoadIntervals(Intervals);
  if (AIndex < 0) or (AIndex >= Count) then
    Exit;
  TBackupSettings.SetSelectedIntervalHours(Intervals[AIndex]);
  UpdateAutoBackupMenu;
end;

procedure TTrayIcon.UpdateAutoBackupMenu;
var
  Intervals: TBackupIntervals;
  Count, I, Selected: Integer;
  MenuItem: NSMenuItem;
  Selector: SEL;
begin
  if FBackupAutoMenu = nil then
    Exit;

  FBackupAutoMenu.removeAllItems;
  FBackupIntervalMenuItems[0] := nil;
  FBackupIntervalMenuItems[1] := nil;
  FBackupIntervalMenuItems[2] := nil;
  FBackupOffMenuItem := nil;

  Count := TBackupSettings.LoadIntervals(Intervals);
  Selected := TBackupSettings.SelectedIntervalHours;
  for I := 0 to Count - 1 do
  begin
    case I of
      0: Selector := sel_getUid('autoBackupInterval1');
      1: Selector := sel_getUid('autoBackupInterval2');
    else
      Selector := sel_getUid('autoBackupInterval3');
    end;

    MenuItem := TNSMenuItem.Wrap(
      TNSMenuItem.Alloc.initWithTitle(
        StrToNSStr(TBackupSettings.IntervalCaption(Intervals[I])),
        Selector,
        StrToNSStr('')
      )
    );
    MenuItem.setTarget(FMenuHandler.GetObjectID);
    if Selected = Intervals[I] then
      MenuItem.setState(1)
    else
      MenuItem.setState(0);
    FBackupIntervalMenuItems[I] := MenuItem;
    FBackupAutoMenu.addItem(MenuItem);
    MenuItem.release;
  end;

  FBackupAutoMenu.addItem(TNSMenuItem.Wrap(TNSMenuItem.OCClass.separatorItem));
  MenuItem := TNSMenuItem.Wrap(
    TNSMenuItem.Alloc.initWithTitle(
      StrToNSStr(RSTrayIconAus),
      sel_getUid('autoBackupOff'),
      StrToNSStr('')
    )
  );
  MenuItem.setTarget(FMenuHandler.GetObjectID);
  if Selected = 0 then
    MenuItem.setState(1)
  else
    MenuItem.setState(0);
  FBackupOffMenuItem := MenuItem;
  FBackupAutoMenu.addItem(MenuItem);
  MenuItem.release;
end;

function TTrayIcon.SelectBackupDirectory(out ADirectory: string): Boolean;
var
  Panel: NSOpenPanel;
  SelectedURL: NSURL;
begin
  Result := False;
  ADirectory := '';

  Panel := TNSOpenPanel.Wrap(TNSOpenPanel.OCClass.openPanel);
  Panel.setTitle(StrToNSStr(AgentText('Backup-Ziel für MailNotes auswählen')));
  Panel.setPrompt(StrToNSStr(AgentText('Auswählen')));
  Panel.setCanChooseDirectories(True);
  Panel.setCanChooseFiles(False);
  Panel.setAllowsMultipleSelection(False);
  Panel.setCanCreateDirectories(True);

  if Panel.runModal <> 1 then
    Exit;

  SelectedURL := Panel.URL;
  if SelectedURL = nil then
    Exit;

  ADirectory := NSStrToStr(SelectedURL.path);
  Result := ADirectory <> '';
end;

procedure TTrayIcon.RevealBackupDirectoryInFinder;
var
  Workspace: NSWorkspace;
  DirectoryName: string;
begin
  DirectoryName := TAppPaths.BackupDirectory;
  if DirectoryName = '' then
    Exit;

  Workspace := TNSWorkspace.Wrap(TNSWorkspace.OCClass.sharedWorkspace);
  Workspace.openFile(StrToNSStr(DirectoryName));
end;

procedure TTrayIcon.ChangeBackupDirectory;
var
  DirectoryName: string;
begin
  if not SelectBackupDirectory(DirectoryName) then
    Exit;

  TAppPaths.SetBackupDirectory(DirectoryName);
  UpdateTrayIcon;
  if FBackupDirectoryLink <> nil then
    FBackupDirectoryLink.setTitle(StrToNSStr(DirectoryName));
  // Kein modaler NSAlert nach dem nativen Ordnerdialog: Unter macOS 27 kann
  // die Kombination aus Panel/Info-Fenster und direkt folgendem runModal
  // beim AppKit-Layout mit einer Objective-C-Exception abbrechen.
  // Der neue Pfad ist im Info-Fenster unmittelbar sichtbar.
end;

procedure TTrayIcon.CreateDatabaseBackup;
var
  DirectoryName: string;
  BackupFile: string;
begin
  if FHttpServer = nil then
  begin
    ShowMacMessage(AgentText('Backup fehlgeschlagen'), AgentText('Der HTTP-Server ist nicht verfügbar.'));
    Exit;
  end;

  DirectoryName := TAppPaths.BackupDirectory;
  if (DirectoryName = '') or not TDirectory.Exists(DirectoryName) then
  begin
    if not SelectBackupDirectory(DirectoryName) then
      Exit;
    TAppPaths.SetBackupDirectory(DirectoryName);
    UpdateTrayIcon;
  end;

  try
    BackupFile := FHttpServer.CreateDatabaseBackup(DirectoryName);
    if FBackupDirectoryLink <> nil then
      FBackupDirectoryLink.setTitle(StrToNSStr(DirectoryName));
    if FLastBackupLabel <> nil then
      FLastBackupLabel.setStringValue(StrToNSStr(
        LastBackupDisplayText(BackupFile)));
    // Erfolg nicht mit einem direkt folgenden modalen NSAlert quittieren.
    // Das vermeidet den unter macOS 27 reproduzierbaren AppKit-Crash;
    // der erfolgreiche Snapshot ist ueber 'Letztes Backup' sichtbar.
  except
    on E: Exception do
    begin
      // Diagnose vor jeder UI-Reaktion: Ein NSAlert kann unter macOS 27
      // selbst beim Layout abstuerzen und dadurch die eigentliche
      // Backup-Exception verdecken. Deshalb Fehler direkt protokollieren.
      try
        TFile.AppendAllText(TAppPaths.LogFile,
          FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) +
          ' [Backup] Manuelles Backup fehlgeschlagen: ' + E.ClassName +
          ': ' + E.Message + sLineBreak, TEncoding.UTF8);
      except
        // Logging darf den urspruenglichen Fehlerpfad niemals ueberdecken.
      end;
      // Bewusst kein ShowMacMessage/NSAlert in diesem Fehlerpfad.
    end;
  end;
end;

// Eigenes, nicht-modales Cocoa-Fenster statt NSAlert.runModal.
// Der Agent besitzt kein normales Hauptfenster; NSAlert scheitert hier
// unter macOS 27 beim AppKit/CoreUI-Layout (SIGTRAP).
procedure TTrayIcon.ShowRestoreResult(const ATitle, AText: string;
  const AAskRestart, AConfirmOverwrite, AConfirmStickyDelete: Boolean);
var
  ContentView: NSView;
  LabelText: NSTextField;
  Button: NSButton;

  procedure AddButton(const ACaption: string; const ASelector: PAnsiChar;
    const AX: Single);
  begin
    Button := TNSButton.Wrap(TNSButton.Alloc.initWithFrame(
      MakeNSRect(AX, 18, 100, 32)));
    Button.setTitle(StrToNSStr(ACaption));
    // Return/Enter aktiviert bei der Restore-Warnung sicher Abbrechen.
    if (AConfirmOverwrite or AConfirmStickyDelete) and ((string(AnsiString(ASelector)) = 'deleteStickyNoteNo') or
      (string(AnsiString(ASelector)) = 'restoreWarningNo')) then
      Button.setKeyEquivalent(StrToNSStr(#13));
    Button.setBezelStyle(NSRoundedBezelStyle);
    Button.setTarget(FMenuHandler.GetObjectID);
    Button.setAction(sel_getUid(ASelector));
    ContentView.addSubview(Button);
    Button.release;
  end;
begin
  CloseRestoreResult;
  FRestoreResultWindow := TNSWindow.Wrap(TNSWindow.Alloc.initWithContentRect(
    MakeNSRect(0, 0, 490, 160),
    NSTitledWindowMask or NSClosableWindowMask,
    NSBackingStoreBuffered, False));
  FRestoreResultWindow.setReleasedWhenClosed(False);
  FRestoreResultWindow.setTitle(StrToNSStr(ATitle));
  FRestoreResultWindow.center;
  ContentView := TNSView.Wrap(FRestoreResultWindow.contentView);
  LabelText := TNSTextField.Wrap(TNSTextField.Alloc.initWithFrame(
    MakeNSRect(22, 65, 446, 68)));
  LabelText.setStringValue(StrToNSStr(AText));
  LabelText.setEditable(False);
  LabelText.setSelectable(True);
  LabelText.setBezeled(False);
  LabelText.setDrawsBackground(False);
  ContentView.addSubview(LabelText);
  LabelText.release;
  if AConfirmStickyDelete then
  begin
    AddButton(RSDelete, 'deleteStickyNoteYes', 256);
    AddButton(RSCancel, 'deleteStickyNoteNo', 368);
  end
  else if AConfirmOverwrite then
  begin
    AddButton(RSTrayIconWeiter, 'restoreWarningYes', 256);
    AddButton(RSCancel, 'restoreWarningNo', 368);
  end
  else if AAskRestart then
  begin
    AddButton(AgentText('Ja'), 'restoreRestartYes', 256);
    AddButton(RSTrayIconNein, 'restoreRestartNo', 368);
  end
  else
    AddButton(RSTrayIconSchliessen, 'restoreRestartNo', 368);
  FRestoreResultWindow.makeKeyAndOrderFront(nil);
  TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).activateIgnoringOtherApps(True);
end;

procedure TTrayIcon.CloseRestoreResult;
begin
  if FRestoreResultWindow <> nil then
  begin
    FRestoreResultWindow.orderOut(nil);
    FRestoreResultWindow.release;
    FRestoreResultWindow := nil;
  end;
end;

procedure TTrayIcon.RestartAfterRestore;
begin
  CloseRestoreResult;
  FRestartRequested := True;
  TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).stop(nil);
end;

procedure TTrayIcon.RestoreDatabaseBackup;
begin
  if FHttpServer = nil then Exit;
  ShowRestoreResult(RSTrayIconDatenbankWiederherstellen2,
    RSTrayIconDieAktuelleDatenbankWirdDurchDie +
    RSTrayIconBitteSchliessenSieVorherAlleMailNotes,
    False, True);
end;

procedure TTrayIcon.ChooseRestoreBackup;
var
  Panel: NSOpenPanel;
  SelectedURL: NSURL;
  SelectedFile: string;
begin
  CloseRestoreResult;
  if FHttpServer = nil then Exit;
  Panel := TNSOpenPanel.Wrap(TNSOpenPanel.OCClass.openPanel);
  Panel.setTitle(StrToNSStr(RSTrayIconDatenbankWiederherstellen3));
  Panel.setPrompt(StrToNSStr(RSTrayIconWiederherstellen));
  Panel.setCanChooseFiles(True);
  Panel.setCanChooseDirectories(False);
  Panel.setAllowsMultipleSelection(False);
  if (TAppPaths.BackupDirectory <> '') and
     TDirectory.Exists(TAppPaths.BackupDirectory) then
    Panel.setDirectoryURL(TNSURL.Wrap(TNSURL.OCClass.fileURLWithPath(
      StrToNSStr(TAppPaths.BackupDirectory))));
  if Panel.runModal <> 1 then Exit;
  SelectedURL := Panel.URL;
  if SelectedURL = nil then Exit;
  SelectedFile := NSStrToStr(SelectedURL.path);
  try
    FHttpServer.RestoreDatabaseBackup(SelectedFile);
    ShowRestoreResult(RSTrayIconDatenbankWurdeWiederhergestellt,
      RSTrayIconMailNotesAgentJetztNeuStartenEmpfohlen, True);
  except
    on E: Exception do
      ShowRestoreResult(RSTrayIconWiederherstellungFehlgeschlagen, E.Message, False);
  end;
end;

procedure TTrayIcon.ChangeDatabasePath;
var
  Panel: NSOpenPanel;
  SelectedURL: NSURL;
  SelectedPath: string;
  NewPath: string;
  Mode: string;
  InfoText: string;
begin
  if FHttpServer = nil then
  begin
    ShowMacMessage(
      AgentText('Datenbankpfad kann nicht geändert werden.'),
      AgentText('Der HTTP-Server ist nicht verfügbar.')
    );
    Exit;
  end;

  Panel := TNSOpenPanel.Wrap(TNSOpenPanel.OCClass.openPanel);
  Panel.setTitle(StrToNSStr(AgentText('MailNotes-Datenbank auswählen')));
  Panel.setMessage(StrToNSStr(
    AgentText('Wähle einen Ordner für MailNotes.sqlite oder eine vorhandene SQLite-Datenbank aus.')
  ));
  Panel.setPrompt(StrToNSStr(AgentText('Auswählen')));
  Panel.setCanChooseDirectories(True);
  Panel.setCanChooseFiles(True);
  Panel.setAllowsMultipleSelection(False);
  Panel.setCanCreateDirectories(True);

  // NSModalResponseOK hat unter macOS den Wert 1. Die numerische Prüfung
  // vermeidet Abhängigkeiten von unterschiedlich benannten Delphi-SDK-Konstanten.
  if Panel.runModal <> 1 then
    Exit;

  SelectedURL := Panel.URL;
  if SelectedURL = nil then
    Exit;

  SelectedPath := NSStrToStr(SelectedURL.path);
  if SelectedPath = '' then
    Exit;

  try
    NewPath := FHttpServer.ChangeDatabasePath(SelectedPath, Mode);

    if FDatabaseLink <> nil then
      FDatabaseLink.setTitle(StrToNSStr(NewPath));

    if SameText(Mode, 'adopted') then
      InfoText := AgentText('Die vorhandene Datenbank wurde übernommen.')
    else if SameText(Mode, 'moved') then
      InfoText := AgentText('Die bisherige Datenbank wurde an den neuen Ort kopiert und übernommen.')
    else
      InfoText := AgentText('Der Datenbankpfad ist unverändert.');

    ShowMacMessage(
      RSTrayIconDatenbankpfadAktualisiert,
      InfoText + sLineBreak + sLineBreak + NewPath
    );
  except
    on E: Exception do
      ShowMacMessage(
        AgentText('Datenbankpfad konnte nicht geändert werden.'),
        E.Message
      );
  end;
end;


function TTrayIcon.StatusText: string;
begin
  case FState of
    tsWarning:
      Result := RSStatusWarning;

    tsError:
      Result := RSStatusError;

    tsUpdateAvailable:
      Result := RSStatusUpdateAvailable;
  else
    Result := RSStatusReady;
  end;
end;


procedure TTrayIcon.SetState(const State: TTrayState);
begin
  FState := State;
  UpdateTrayIcon;
end;


procedure TTrayIcon.Run;
begin
  TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).run;
end;

{$ELSE}

constructor TTrayIcon.Create;
begin
  inherited Create;
  FState := tsOK;
  FRestartRequested := False;
end;


destructor TTrayIcon.Destroy;
begin
  if FHttpServer<>nil then begin FHttpServer.SetExchangeReceivedNotifier(nil);FHttpServer.SetStickyReminderTargetNotifier(nil);end;
  FReminderScheduler.Free;
{$IFDEF MACOS}FReminderActions.Free;{$ENDIF}
{$IFDEF MSWINDOWS}FWindowsReminderActions.Free;{$ENDIF}
  FReminderQueue.Free;FReminderLock.Free;
  inherited;
end;


procedure TTrayIcon.SetState(const State: TTrayState);
begin
  FState := State;
end;


procedure TTrayIcon.Run;
begin
end;

{$ENDIF}

end.
