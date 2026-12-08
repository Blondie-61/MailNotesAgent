program NoteEditorUITests;
{$APPTYPE CONSOLE}
{$IFDEF MSWINDOWS}{$R '..\Resources\Windows\MailNotesIcons.res'}{$ENDIF}
uses
{$IFDEF MSWINDOWS}Winapi.Windows,{$ELSE}Posix.Stdlib,Macapi.AppKit,Macapi.Foundation,Macapi.Helpers,{$ENDIF}
 System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.DateUtils,
 uAppPaths,uRuntimeConfig,uDatabase,uNote,uHttpServer,IdHTTP;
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
var DB:TDatabase;Server:THttpServer;Client:TIdHTTP;N:TNote;Folder,ID,Token,Response,ImageFile,ReferenceFile,AddinDir:string;Form:TStringList;O:TJSONObject;Deadline:TDateTime;Ready,Closed:Boolean;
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
    ReferenceFile:=TPath.Combine(Folder,'reference.pdf');TFile.WriteAllText(ReferenceFile,'Isolated file-link test');
    Form.Clear;Form.Values['token']:=Token;Form.Values['path']:=ReferenceFile;Client.Post('http://localhost:48580/editor/test-files',Form);
    Deadline:=IncSecond(Now,2);repeat Pump;until Now>Deadline;
    Check(Length(DB.FileLinks(ID))=1,'Native file queue persisted file link');
    ImageFile:=ParamStr(3);Server.CaptureEditorPreview(ImageFile);Deadline:=IncSecond(Now,10);
    repeat Pump;until TFile.Exists(ImageFile) or (Now>Deadline);
    Check(TFile.Exists(ImageFile),'Native webview preview missing');
    Form.Clear;Form.Values['token']:=Token;Client.Post('http://localhost:48580/editor/close-request',Form);
    Closed:=False;Deadline:=IncSecond(Now,15);
    repeat Pump;Response:=Client.Get('http://localhost:48580/editor/session?token='+Token);Closed:=Response.Contains('"state":"closed"');until Closed or(Now>Deadline);
    Check(Closed,'Native close/save handshake failed');
    for var I:=1 to 5 do Pump;
    WriteLn('PASS actual native editor UI: shared page ready, native file queue, snapshot and safe close');
  finally N.Free;Client.Free;Server.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
