program StickyManagerRecoveryUITests;
{$APPTYPE CONSOLE}
{$IFDEF MSWINDOWS}{$R '..\Resources\Windows\MailNotesIcons.res'}{$ENDIF}
uses
{$IFDEF MSWINDOWS}Winapi.Windows,{$ELSE}Posix.Stdlib,Macapi.AppKit,Macapi.Foundation,Macapi.Helpers,{$ENDIF}
 System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.DateUtils,
 uAppPaths,uRuntimeConfig,uDatabase,uNote,uHttpServer,uTrayIcon,IdHTTP;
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
var DB:TDatabase;Server:THttpServer;Client:TIdHTTP;N:TNote;Folder,ID,Token,Response,ImageFile,ReferenceFile,AddinDir:string;Form:TStringList;O:TJSONObject;Deadline:TDateTime;Ready,Closed:Boolean;StickyID,StickyToken:string;
begin
 try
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
      try Ready:=Server.StickySnapshotForTest(StickyID).Ready;except Ready:=False;end;
    until Ready or (Now>Deadline);
    if not Ready then begin var Failure:=Server.StickySnapshotForTest(StickyID);WriteLn('INITIAL ',Failure.State,' ',Failure.Feedback);end;
    Check(Ready,'Sticky native page did not initialize');
Check(Server.StickyFrameForTest(StickyID),'Caption, resize edge or keyboard focus incorrect');
    StickyToken:=Server.StickySnapshotForTest(StickyID).Token;
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;
    Form.Values['title']:='Projektplan';
    Response:=Client.Post('http://localhost:48580/sticky/title',Form);
    Check(Response.Contains('"title":"Projektplan"'),'Rename returns saved title');
    ReferenceFile := TPath.Combine(Folder, 'Beispiel.pdf');
    TFile.WriteAllText(ReferenceFile, 'Original');
    Check(Server.StickyImageFileForTest(StickyID, ReferenceFile), 'Desktop drop accepts non-image file');
    Check(Server.StickyImageFileForTest(StickyID, ReferenceFile), 'Repeated file drop is accepted');
    Check(Server.StickySnapshotForTest(StickyID).FilesRevision = 1, 'Only the first drop refreshes the link list');
    var Query := '?id=' + StickyID + '&token=' + StickyToken;
    O := TJSONObject.ParseJSONValue(Client.Get('http://localhost:48580/sticky/files' + Query)) as TJSONObject;
    try
      var Files := O.GetValue<TJSONArray>('files');
      Check(Files.Count = 1, 'Duplicate drop must not create another link');
      Check(Files.Items[0].GetValue<string>('name') = 'Beispiel.pdf', 'Linked file appears in sticky list');
      Check(Files.Items[0].GetValue<string>('path') = ReferenceFile, 'Path targets the original');
    finally
      O.Free;
    end;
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
    for var CompactView:=1 to 2 do begin
      var Size:=Geometry.WindowHeight-4;if Size<32 then Size:=32;if CompactView=2 then Size:=44;
      Form.Values['compactView']:=IntToStr(CompactView);
      Client.Post('http://localhost:48580/sticky/collapse',Form);
      Deadline:=IncSecond(Now,5);
      repeat Pump;Geometry:=Server.StickySnapshotForTest(StickyID);
      until ((Geometry.WindowWidth=Size) and (Geometry.WindowHeight=Size)) or (Now>Deadline);
      WriteLn('Compact ',CompactView,': ',Geometry.WindowWidth,'x',Geometry.WindowHeight);
      Check((Geometry.WindowWidth=Size) and (Geometry.WindowHeight=Size),'Native window must adopt compact dimensions');
      Check(Geometry.WindowX=Expanded.WindowX,'Compact view moved the left edge');
{$IFDEF MACOS}
      Check(Server.StickyAppearanceForTest(StickyID,100,False),'Compact WebView must occupy the entire borderless window and accept focus; the pin must stay transparent and shadowless');
{$ENDIF}
{$IFDEF MSWINDOWS}Check(Geometry.WindowY=Expanded.WindowY,'Compact view moved the Windows top edge');
{$ELSE}Check(Geometry.WindowY+Geometry.WindowHeight=Expanded.WindowY+Expanded.WindowHeight,'Compact view moved the Mac top edge');{$ENDIF}
    end;
    Form.Clear;Form.Values['id']:=StickyID;Form.Values['token']:=StickyToken;
    Client.Post('http://localhost:48580/sticky/close',Form);
    Deadline:=IncSecond(Now,8);
    repeat Pump;Geometry:=Server.StickySnapshotForTest(StickyID);until (Geometry.State='closed') or (Now>Deadline);
    Check(Geometry.State='closed','Pin must be hidden before recovery');

    Server.OpenStickyManager;
    Deadline:=IncSecond(Now,8);
    var ManagerToken:='';
    repeat
      Pump;
      try ManagerToken:=Server.StickySnapshotForTest('manager').Token;except end;
    until (ManagerToken<>'') or (Now>Deadline);
    Check(ManagerToken<>'','Manager session did not start');
    Form.Clear;Form.Values['id']:='manager';Form.Values['token']:=ManagerToken;Form.Values['noteId']:=StickyID;
    Client.Post('http://localhost:48580/sticky/reset-placement',Form);
    Deadline:=IncSecond(Now,10);
    repeat
      Pump;Geometry:=Server.StickySnapshotForTest(StickyID);
    until ((Geometry.State='open') and Geometry.Ready) or (Now>Deadline);
    Check((Geometry.State='open') and Geometry.Ready,'Recovery must reopen the hidden pin');
    Check((Geometry.WindowWidth=Expanded.WindowWidth) and (Geometry.WindowHeight=Expanded.WindowHeight),'Recovery must retain the previous expanded size');
    O:=Server.StickyStoredForTest(StickyID);
    try
      Check(O.GetValue<Boolean>('visible') and not O.GetValue<Boolean>('collapsed') and (O.GetValue<Integer>('compactView')=0),'Recovery saves the normal visible state');
      Check(Server.StickyVisibleForTest(StickyID),'Recovered note must be visible in the native window');
    finally O.Free;end;
    WriteLn('PASS manager recovers a hidden pin in native UI and restores its previous size');
  finally N.Free;Client.Free;Server.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
