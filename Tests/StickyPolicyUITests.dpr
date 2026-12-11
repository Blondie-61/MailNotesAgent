program StickyPolicyUITests;
{$APPTYPE CONSOLE}
{$IFDEF MSWINDOWS}{$R '..\Resources\Windows\MailNotesIcons.res'}{$ENDIF}
uses
{$IFDEF MSWINDOWS}Winapi.Windows,{$ELSE}Posix.Stdlib,Macapi.AppKit,Macapi.Foundation,Macapi.Helpers,{$ENDIF}
 System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.DateUtils,System.NetEncoding,
 uAppPaths,uRuntimeConfig,uDatabase,uNote,uHttpServer,uTrayIcon,uStickyContext,IdHTTP;
procedure Check(Value:Boolean;const Message:string);
begin if not Value then raise Exception.Create(Message);end;
procedure Pump;
{$IFDEF MSWINDOWS}var M:TMsg;{$ELSE}var App:NSApplication;Event:NSEvent;{$ENDIF}
begin
{$IFDEF MSWINDOWS}
 while PeekMessage(M,0,0,0,PM_REMOVE) do begin TranslateMessage(M);DispatchMessage(M);end;Sleep(10);
{$ELSE}
 App:=TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication);
 Event:=App.nextEventMatchingMask(NSAnyEventMask,TNSDate.Wrap(TNSDate.OCClass.dateWithTimeIntervalSinceNow(0.02)),NSDefaultRunLoopMode,True);
 if Event<>nil then App.sendEvent(Event);
{$ENDIF}
 CheckSynchronize(0);
end;
var NotificationCount:Integer;
procedure InjectContext(Server:THttpServer;const ActiveApp,Title:string;BackgroundMatch:Boolean;const ActivePath:string='');
var E:TJSONObject;Windows:TJSONArray;
begin
 Windows:=TJSONArray.Create;if BackgroundMatch then Windows.AddElement(TJSONObject.Create.AddPair('appId','files').AddPair('title','Project A').AddPair('path','/Projects/One').AddPair('windowId','bg-file'));
 E:=TJSONObject.Create.AddPair('activeApp',ActiveApp).AddPair('activeTitle',Title).AddPair('activePath',ActivePath).AddPair('activeWindowId','foreground').AddPair('apps',TJSONArray.Create).AddPair('windows',Windows).AddPair('titleAccess',TJSONBool.Create(True)).AddPair('sampledAt',DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True));
 try Server.StickyContextForTest(E);finally E.Free;end;
end;
var DB:TDatabase;Server:THttpServer;Client:TIdHTTP;N:TNote;Folder,ID,Token,Response,ImageFile,ReferenceFile,AddinDir:string;Form:TStringList;O:TJSONObject;Deadline:TDateTime;Ready,Closed:Boolean;StickyID,StickyToken:string;
begin
 try
{$IFDEF MACOS}
  for var AccessAttempt:=1 to 100 do TStickyContextMonitor.QueryAccessibility(False);
  WriteLn('PASS macOS accessibility options: valid Objective-C key, no prompt, 100 calls');
{$ENDIF}
  Folder:=TPath.Combine(TPath.GetTempPath,'MailNotesEditorUI-'+TGUID.NewGuid.ToString);TDirectory.CreateDirectory(TPath.Combine(Folder,'MailNotes'));
{$IFDEF MSWINDOWS}
  SetEnvironmentVariable('MAILNOTES_TEST_ROOT',PChar(Folder));SetEnvironmentVariable('LOCALAPPDATA',PChar(Folder));
{$ELSE}setenv('MAILNOTES_TEST_ROOT',PAnsiChar(UTF8String(Folder)),1);{$ENDIF}
  TFile.Copy(ParamStr(1),TPath.Combine(Folder,'MailNotes'+PathDelim+'MailNotes.sqlite'));
  Check(TAppPaths.DatabaseFile.StartsWith(Folder+PathDelim),'Isolated native UI database');
  AddinDir:=TPath.Combine(Folder,'MailNotes'+PathDelim+'Addin');
{$IFDEF MSWINDOWS}SetEnvironmentVariable('MAILNOTES_EDITOR_TEST_ADDIN',PChar(AddinDir));{$ELSE}setenv('MAILNOTES_EDITOR_TEST_ADDIN',PAnsiChar(UTF8String(AddinDir)),1);{$ENDIF}
  TDirectory.Copy(ParamStr(2),AddinDir);
  Check(TAppPaths.ConfigFile.StartsWith(Folder+PathDelim),'Isolated native UI config/runtime');
  Check(TRuntimeConfig.HttpPort=48580,'Dedicated native UI HTTP port');
  DB:=TDatabase.Create;Server:=nil;Client:=nil;N:=nil;Form:=TStringList.Create;
  try
    DB.Open;N:=TNote.Create('<native-editor-ui@example.invalid>');N.Subject:='MailNotes - nativer Editor-Test';N.Content:='**Nativer Editor**'+sLineBreak+sLineBreak+'Dies ist eine isolierte Testnotiz.';N.MailDate:='2026-12-08T08:00:00Z';DB.Save(N,0,nil);ID:=N.MailNotesID;N.Free;N:=nil;
    Server:=THttpServer.Create(DB);Server.Start;Client:=TIdHTTP.Create(nil);Client.ConnectTimeout:=2000;Client.ReadTimeout:=4000;
    Client.Request.CustomHeaders.Values['X-MailNotes-Editor']:='1';Form.Values['mailNotesId']:=ID;
    Response:=Client.Post('http://localhost:48580/editor/open',Form);O:=TJSONObject.ParseJSONValue(Response) as TJSONObject;
    try Token:=O.GetValue<string>('token');finally O.Free;end;
    Ready:=False;Deadline:=IncSecond(Now,45);
    repeat
      Pump;
      Response:=Client.Get('http://localhost:48580/editor/session?token='+Token);
      if Response.Contains('"state":"error"') then raise Exception.Create(Response);
      Ready:=Response.Contains('"ready":true');
    until Ready or (Now>Deadline);
    Check(Ready,'Native webview did not initialize shared editor page');
    Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';
    Form.Clear;Form.Values['editorSession']:=Token;Form.Values['mailNotesId']:=ID;Form.Values['color']:='mint';
    Response:=Client.Post('http://localhost:48580/sticky/create',Form);O:=TJSONObject.ParseJSONValue(Response) as TJSONObject;
    try StickyID:=O.GetValue<string>('id');finally O.Free;end;
    Deadline:=IncSecond(Now,45);Ready:=False;
    repeat
      Pump;
      try var Reopened:=Server.StickySnapshotForTest(StickyID);Ready:=Reopened.Ready and (Reopened.State='open') and (Reopened.Token<>StickyToken);except Ready:=False;end;
    until Ready or (Now>Deadline);
    if not Ready then begin var Failure:=Server.StickySnapshotForTest(StickyID);WriteLn('INITIAL ',Failure.State,' ',Failure.Feedback);end;
    Check(Ready,'Sticky native page did not initialize');
    Check(Server.StickyAppearanceForTest(StickyID,100,False),'Old/new notes default to opaque and interactive');
    var AppearanceToken:=Server.StickySnapshotForTest(StickyID).Token;
    var BeforeAppearance:=Server.StickySnapshotForTest(StickyID);
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=AppearanceToken;Form.Values['opacity']:='15';
    var Rejected:=False;try Client.Post('http://localhost:48580/sticky/options',Form);except on E:EIdHTTPProtocolException do Rejected:=E.ErrorCode=400;end;
    Check(Rejected,'Non-step opacity must be rejected');
    Form.Values['opacity']:='40';Form.Values['ghost']:='1';Client.Post('http://localhost:48580/sticky/options',Form);
    Deadline:=IncSecond(Now,8);Ready:=False;repeat Pump;Ready:=Server.StickyAppearanceForTest(StickyID,40,True);until Ready or(Now>Deadline);
    Check(Ready,'Native ghost must apply opacity and click-through');
    var AppearanceDoc:=Server.StickyStoredForTest(StickyID);try Check((AppearanceDoc.GetValue<Integer>('opacity')=40) and AppearanceDoc.GetValue<Boolean>('ghost'),'Appearance must persist in independent document');finally AppearanceDoc.Free;end;
    Check(TTrayIcon.TestStickyMenu(Server,StickyID,True),'Ghost must be recoverable through tray menu');
    Deadline:=IncSecond(Now,8);Ready:=False;repeat Pump;Ready:=Server.StickyAppearanceForTest(StickyID,40,False);until Ready or(Now>Deadline);
    Check(Ready and Server.StickyVisibleForTest(StickyID),'Menu recovery must restore interaction while preserving opacity and visibility');
    var AfterAppearance:=Server.StickySnapshotForTest(StickyID);
    Check((BeforeAppearance.WindowWidth=AfterAppearance.WindowWidth) and (BeforeAppearance.WindowHeight=AfterAppearance.WindowHeight),'Ghost options must preserve window size');
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=AppearanceToken;Form.Values['opacity']:='100';Form.Values['ghost']:='0';Client.Post('http://localhost:48580/sticky/options',Form);
    Deadline:=IncSecond(Now,8);Ready:=False;repeat Pump;Ready:=Server.StickyAppearanceForTest(StickyID,100,False);until Ready or(Now>Deadline);Check(Ready,'Opaque interactive state must restore');
    WriteLn('PASS native opacity, click-through, persistence, invalid-step rejection and tray recovery without hiding');
    var Picture:=TNetEncoding.Base64.DecodeStringToBytes('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC');
    var PicturePath:=TPath.Combine(Folder,'tiny.png');TFile.WriteAllBytes(PicturePath,Picture);
    Check(Server.StickyImageFileForTest(StickyID,PicturePath),'Desktop image drop must accept PNG');
    Deadline:=IncSecond(Now,15);Ready:=False;
    repeat Pump;var ImageDoc:=Server.StickyStoredForTest(StickyID);try Ready:=ImageDoc.GetValue<TJSONArray>('images').Count=1;finally ImageDoc.Free;end;until Ready or(Now>Deadline);
    Check(Ready,'Native dropped image must reach sticky image storage');
    Check(Server.StickyClipboardImageForTest(StickyID,Picture),'Native clipboard image must be accepted');
    Deadline:=IncSecond(Now,15);Ready:=False;
    repeat Pump;var ImageDoc:=Server.StickyStoredForTest(StickyID);try Ready:=ImageDoc.GetValue<TJSONArray>('images').Count=2;finally ImageDoc.Free;end;until Ready or(Now>Deadline);
    Check(Ready,'Native clipboard image must reach sticky image storage');
    var ImageDoc:=Server.StickyStoredForTest(StickyID);var StoredImageID:string;
    try StoredImageID:=ImageDoc.GetValue<TJSONArray>('images').Items[0].GetValue<string>('imageId');finally ImageDoc.Free;end;
    var ImageBytes:=TMemoryStream.Create;
    try Client.Get('http://localhost:48580/sticky/image?id='+StickyID+'&token='+Server.StickySnapshotForTest(StickyID).Token+'&imageId='+StoredImageID,ImageBytes);Check(ImageBytes.Size=Length(Picture),'Stored sticky PNG must be readable after autosave');finally ImageBytes.Free;end;
    WriteLn('PASS actual native desktop image drop and clipboard, independent save and retrieval');

    var CompactToken:=Server.StickySnapshotForTest(StickyID).Token;
    Server.ResizeStickyForTest(StickyID,260,120);Deadline:=IncSecond(Now,1);repeat Pump;until Now>Deadline;
    var Small:=Server.StickySnapshotForTest(StickyID);Check((Small.WindowWidth=260) and (Small.WindowHeight=120),'Native sticky must allow 260x120');
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=CompactToken;Form.Values['expanded']:='1';Client.Post('http://localhost:48580/sticky/popup',Form);
    var Popup:=Server.StickySnapshotForTest(StickyID);Deadline:=IncSecond(Now,3);repeat Pump;Popup:=Server.StickySnapshotForTest(StickyID);until (Popup.WindowWidth>=360) and (Popup.WindowHeight>=420) or(Now>Deadline);
    Check((Popup.WindowWidth>=360) and (Popup.WindowHeight>=420),'Small note must expand for dialog');
    Client.Get('http://localhost:48580/sticky/session?id='+StickyID+'&token='+CompactToken);
    var Stored:=Server.StickyStoredForTest(StickyID);try Check((Stored.GetValue<Integer>('width')=260) and (Stored.GetValue<Integer>('height')=120),'Temporary dialog size must not overwrite remembered size');finally Stored.Free;end;
    Form.Values['expanded']:='0';Client.Post('http://localhost:48580/sticky/popup',Form);Deadline:=IncSecond(Now,3);repeat Pump;Popup:=Server.StickySnapshotForTest(StickyID);until (Popup.WindowWidth=260) and (Popup.WindowHeight=120) or(Now>Deadline);
    Check((Popup.WindowWidth=260) and (Popup.WindowHeight=120) and (Popup.WindowX=Small.WindowX) and (Popup.WindowY=Small.WindowY),'Dialog close restores exact size and position');
    Server.ResizeStickyForTest(StickyID,420,480);Deadline:=IncSecond(Now,1);repeat Pump;until Now>Deadline;

Check(Server.StickyFrameForTest(StickyID),'Caption, resize edge or keyboard focus incorrect');
    StickyToken:=Server.StickySnapshotForTest(StickyID).Token;
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;Form.Values['topmost']:='1';Form.Values['color']:='blue';
    Client.Post('http://localhost:48580/sticky/options',Form);
    Deadline:=IncSecond(Now,2);repeat Pump;until Now>Deadline;
    Check(Server.StickySnapshotForTest(StickyID).Topmost,'Native pin state missing');
    var Geometry:=Server.StickySnapshotForTest(StickyID);WriteLn('Geometry ',Geometry.WindowWidth,'x',Geometry.WindowHeight);
    Check((Geometry.WindowWidth>=300) and (Geometry.WindowWidth<=500),'Sticky must retain compact dimensions');
    var Expanded:=Geometry;
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;Form.Values['collapsed']:='1';Form.Values['height']:='48';
    Client.Post('http://localhost:48580/sticky/collapse',Form);
    Deadline:=IncSecond(Now,5);repeat Pump;Geometry:=Server.StickySnapshotForTest(StickyID);until (Geometry.WindowHeight=48) or(Now>Deadline);
    Check(Geometry.WindowHeight=48,'Native window must fold to header height');
    Check(Geometry.WindowX=Expanded.WindowX,'Folding moved horizontal position');
{$IFDEF MSWINDOWS}Check(Geometry.WindowY=Expanded.WindowY,'Folding moved Windows top edge');
{$ELSE}Check(Geometry.WindowY+Geometry.WindowHeight=Expanded.WindowY+Expanded.WindowHeight,'Folding moved Mac top edge');{$ENDIF}
    Form.Values['collapsed']:='0';Client.Post('http://localhost:48580/sticky/collapse',Form);
    Deadline:=IncSecond(Now,5);repeat Pump;Geometry:=Server.StickySnapshotForTest(StickyID);until (Geometry.WindowHeight=Expanded.WindowHeight) or(Now>Deadline);
    Check((Geometry.WindowHeight=Expanded.WindowHeight) and (Geometry.WindowY=Expanded.WindowY),'Native expand must restore height and position');
    InjectContext(Server,'browser','Other',False);
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;
    Form.Values['context']:='{"enabled":true,"appId":"files","appName":"Files","titleContains":"project","foregroundOnly":true}';
    Client.Post('http://localhost:48580/sticky/context',Form);
    Deadline:=IncSecond(Now,4);repeat Pump;until not Server.StickyVisibleForTest(StickyID) or(Now>Deadline);
    Check(not Server.StickyVisibleForTest(StickyID),'Mismatched native window must hide');Check(Server.StickySpacesForTest(StickyID),'Context-attached note must join target Spaces');
    Check(Server.StickySnapshotForTest(StickyID).State='open','Context hide must retain live editing session');
{$IFDEF MSWINDOWS}
    var BeforeFocus:=GetForegroundWindow;
{$ELSE}var BeforeFocus:=0;var Key:=TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).keyWindow;if Key<>nil then BeforeFocus:=Key.windowNumber;{$ENDIF}
    InjectContext(Server,'files','Project A',True);Server.StickyTickForTest;
    Deadline:=IncSecond(Now,2);repeat Pump;until Server.StickyVisibleForTest(StickyID) or(Now>Deadline);
    Check(Server.StickyVisibleForTest(StickyID),'Matching native window must show');
{$IFDEF MSWINDOWS}WriteLn('Focus before=',BeforeFocus,' after=',GetForegroundWindow);Check(not Server.StickyFocusedForTest(StickyID),'Context show must not steal Windows keyboard focus');
{$ELSE}Key:=TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).keyWindow;Check((Key=nil) or(Key.windowNumber=BeforeFocus),'Context show must not steal Mac keyboard focus');{$ENDIF}
    InjectContext(Server,'browser','Other',True);Server.StickyTickForTest;Check(not Server.StickyVisibleForTest(StickyID),'Foreground-only rule must reject background match');
    NotificationCount:=0;Server.SetStickyReminderNotifier(procedure(Count:Integer)begin Inc(NotificationCount,Count);end);
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;Form.Values['expected']:='';Form.Values['reminderUtc']:=DateToISO8601(IncMinute(TTimeZone.Local.ToUniversalTime(Now),-1),True);
    Client.Post('http://localhost:48580/sticky/reminder',Form);Server.StickyTickForTest;Server.StickyTickForTest;
    Check(NotificationCount=1,'Native reminder must notify once');Check(not Server.StickyVisibleForTest(StickyID),'Reminder must not override context');
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;
    Form.Values['context']:='{"enabled":true,"appId":"files","appName":"Files","titleContains":"project","foregroundOnly":false}';
    Client.Post('http://localhost:48580/sticky/context',Form);Deadline:=IncSecond(Now,2);repeat Pump;until Server.StickyVisibleForTest(StickyID) or(Now>Deadline);
    Check(Server.StickyVisibleForTest(StickyID),'Opted-out foreground rule must show background target');
    Form.Values['context']:='{"enabled":true,"foregroundOnly":true,"targets":[{"appId":"files","title":"Old name","path":"/Projects/One","windowId":"old"},{"appId":"other","title":"Alternative","path":"","windowId":"other"}]}';
    Client.Post('http://localhost:48580/sticky/context',Form);
    InjectContext(Server,'files','Renamed',False,'/Projects/One');Server.StickyTickForTest;Check(Server.StickyVisibleForTest(StickyID),'Picked path survives title/window identity changes');
    InjectContext(Server,'files','Old name',False,'/Projects/Other');Server.StickyTickForTest;Check(not Server.StickyVisibleForTest(StickyID),'Same title must not substitute a different picked path');
    InjectContext(Server,'other','Alternative',False);Server.StickyTickForTest;Check(Server.StickyVisibleForTest(StickyID),'Alternative picked title matches as OR');
    Form.Values['context']:='{"enabled":false}';Client.Post('http://localhost:48580/sticky/context',Form);Deadline:=IncSecond(Now,1);repeat Pump;until Now>Deadline;Check(Server.StickySpacesForTest(StickyID),'Detaching restores original Spaces behavior');
    O:=TJSONObject.ParseJSONValue(Client.Get('http://localhost:48580/sticky/policy?id='+StickyID+'&token='+StickyToken)) as TJSONObject;
    try Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;Form.Values['expected']:=O.GetValue<string>('reminderUtc');Form.Values['reminderUtc']:='';finally O.Free;end;
    Client.Post('http://localhost:48580/sticky/reminder',Form);
    Check(Server.StickySnapshotForTest(StickyID).Token=StickyToken,'Policy changes must preserve editor session token');
    Deadline:=IncSecond(Now,1);repeat Pump;until Now>Deadline;
    ImageFile:=ParamStr(3);Server.CaptureStickyForTest(StickyID,ImageFile);Deadline:=IncSecond(Now,10);
    repeat Pump;until TFile.Exists(ImageFile) or (Now>Deadline);
    Check(TFile.Exists(ImageFile),'Sticky native preview missing');
    Form.Clear;Form.Values['token']:=Token;Client.Post('http://localhost:48580/editor/close-request',Form);
    Deadline:=IncSecond(Now,15);
    repeat Pump;Response:=Client.Get('http://localhost:48580/editor/session?token='+Token);Closed:=Response.Contains('"state":"closed"');until Closed or(Now>Deadline);
    Check(Closed,'Source editor close handshake failed');
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;
    var BeforeSnooze:=Client.Get('http://localhost:48580/sticky/policy?id='+StickyID+'&token='+StickyToken);
    var SnoozePolicy:=TJSONObject.ParseJSONValue(BeforeSnooze) as TJSONObject;
    try Form.Values['expected']:=SnoozePolicy.GetValue<string>('reminderUtc','');finally SnoozePolicy.Free;end;
    Form.Values['reminderUtc']:=DateToISO8601(IncMinute(TTimeZone.Local.ToUniversalTime(Now),5),True);Client.Post('http://localhost:48580/sticky/reminder',Form);
    Deadline:=IncSecond(Now,15);Closed:=False;
    repeat Pump;Closed:=(Server.StickySnapshotForTest(StickyID).State='closed') and not Server.StickyVisibleForTest(StickyID);until Closed or(Now>Deadline);
    Check(Closed,'Scheduled date reminder must save and close the sticky window');
    Check(not Server.StickyVisibleForTest(StickyID),'Scheduled date reminder must hide sticky from desktop');
    Check(Client.Get('http://localhost:48580/sticky/list').Contains('"visible":false'),'Sticky close must preserve hidden copy');
    Check(TTrayIcon.TestStickyMenu(Server,StickyID),'Closed copy must appear in menu and reopen through native action');
    Ready:=False;Deadline:=IncSecond(Now,30);
    repeat Pump;try var Reopened:=Server.StickySnapshotForTest(StickyID);Ready:=Reopened.Ready and (Reopened.State='open') and (Reopened.Token<>StickyToken);except Ready:=False;end;until Ready or (Now>Deadline);
    if not Ready then begin var Failure:=Server.StickySnapshotForTest(StickyID);WriteLn('REOPEN ',Failure.State,' feedback=',Failure.Feedback,' url=',Failure.URL);Server.CaptureStickyForTest(StickyID,ImageFile);Deadline:=IncSecond(Now,2);repeat Pump;until Now>Deadline;end;
    Check(Ready,'Hidden sticky could not reopen');
    var ReopenedImages:=Server.StickyStoredForTest(StickyID);try Check(ReopenedImages.GetValue<TJSONArray>('images').Count=2,'Sticky images must survive closing and reopening');finally ReopenedImages.Free;end;
    var Snoozed:=Server.StickyStoredForTest(StickyID);try Check(Snoozed.GetValue<string>('reminderUtc','')<>'','Manual reopen must preserve snooze reminder');finally Snoozed.Free;end;
    Check(Server.StickySnapshotForTest(StickyID).Token<>StickyToken,'Reopening must create fresh session');
    Geometry:=Server.StickySnapshotForTest(StickyID);Check(Geometry.WindowWidth<=500,'Reopened window lost compact size');
{$IFDEF MSWINDOWS}Check((Geometry.WindowX=80) and (Geometry.WindowY=80),'Windows remembered position was overridden by centering');{$ENDIF}
    Server.CaptureStickyForTest(StickyID,ImageFile);Deadline:=IncSecond(Now,1);repeat Pump;until Now>Deadline;
    Check(TTrayIcon.TestStickyMenu(Server,StickyID,True),'Visible copy menu must toggle off');Deadline:=IncSecond(Now,15);
    repeat Pump;Closed:=Server.StickySnapshotForTest(StickyID).State='closed';until Closed or(Now>Deadline);
    Check(Closed,'Reopened sticky could not close');

    Check(Client.Get('http://localhost:48580/sticky/list').Contains('"visible":false'),'Menu hide must preserve the copy');
    Server.OpenStickyManager;Ready:=False;Deadline:=IncSecond(Now,15);
    repeat Pump;try Ready:=(Server.StickySnapshotForTest('manager').State='open') and Server.StickyVisibleForTest('manager');except Ready:=False;end;until Ready or(Now>Deadline);
    Check(Ready,'Manager must open after explicit invocation');
{$IFDEF MACOS}Check(Server.StickySpacesForTest('manager'),'Manager must move to active Space without joining all Spaces');{$ENDIF}
    Server.CaptureStickyForTest('manager','');Deadline:=IncSecond(Now,15);
    repeat Pump;Closed:=Server.StickySnapshotForTest('manager').State='closed';until Closed or(Now>Deadline);
    Check(Closed,'Manager close handshake failed');
    Server.OpenStickyManager;Ready:=False;Deadline:=IncSecond(Now,15);
    repeat Pump;Ready:=(Server.StickySnapshotForTest('manager').State='open') and Server.StickyVisibleForTest('manager');until Ready or(Now>Deadline);
    Check(Ready,'Manager must reopen after being hidden');
{$IFDEF MACOS}Check(Server.StickySpacesForTest('manager'),'Reopened manager must still follow active Space');{$ENDIF}
    Server.CaptureStickyForTest('manager','');Deadline:=IncSecond(Now,15);
    repeat Pump;Closed:=Server.StickySnapshotForTest('manager').State='closed';until Closed or(Now>Deadline);
    Check(Closed,'Reopened manager close handshake failed');
    WriteLn('PASS menu toggle opens and closes with save handshake; manager opens and reopens on active Space');
    for var I:=1 to 5 do Pump;
    WriteLn('PASS actual sticky policy UI: hide/show retains session, no focus steal, foreground/background conditions, due notification once with context precedence, pin/color, fold, capture and reopen');
  finally N.Free;Client.Free;Server.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
