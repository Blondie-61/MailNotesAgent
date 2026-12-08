program NoteEditorHttpTests;
{$APPTYPE CONSOLE}
uses Winapi.Windows, System.SysUtils, System.IOUtils, System.Classes, System.JSON,
  uAppPaths, uRuntimeConfig, IdHTTP, uDatabase, uNote, uHttpServer;
procedure Check(Value: Boolean; const Message: string);
begin if not Value then raise Exception.Create(Message);end;
var DB:TDatabase;Server:THttpServer;Client:TIdHTTP;Folder,ID,Response,VersionBefore,FileID,BackupFile:string;N:TNote;Revision:Int64;
function Request(const Path,Method,Json:string;const Status:Integer):string;
var Body:TStringStream;
begin
  Body:=TStringStream.Create(Json,TEncoding.UTF8);
  try
    Client.Request.ContentType:='application/json';
    try
      if Method='GET' then Result:=Client.Get('http://127.0.0.1:48580'+Path)
      else if Method='DELETE' then Result:=Client.Delete('http://127.0.0.1:48580'+Path)
      else Result:=Client.Post('http://127.0.0.1:48580'+Path,Body);
    except on E:Exception do if Client.ResponseCode<>Status then raise;end;
    Check(Client.ResponseCode=Status,'HTTP '+Method+' '+Path+' expected '+Status.ToString+' got '+Client.ResponseCode.ToString);
  finally Body.Free;end;
end;
function PostLock(const Locked:Boolean;const Expected:Int64;const Status:Integer):string;
var Body:TStringList;
begin
 Body:=TStringList.Create;
 try
   Body.Values['mailNotesId']:=ID;Body.Values['locked']:=LowerCase(BoolToStr(Locked,True));Body.Values['expectedRevision']:=Expected.ToString;
   Client.Request.ContentType:='application/x-www-form-urlencoded';
   try Result:=Client.Post('http://127.0.0.1:48580/note/lock',Body);
   except on E:Exception do if Client.ResponseCode<>Status then raise;end;
   Check(Client.ResponseCode=Status,'Lock status expected '+Status.ToString+' got '+Client.ResponseCode.ToString);
 finally Body.Free;end;
end;
begin
 try
  Folder:=TPath.Combine(TPath.GetTempPath,'MailNotesLock-'+TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(Folder,'MailNotes'));
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Folder));
  TFile.Copy(ParamStr(1),TPath.Combine(Folder,'MailNotes\MailNotes.sqlite'));
  Check(TRuntimeConfig.HttpPort=48580,'Dedicated test port');
  DB:=TDatabase.Create;
  try
   DB.Open;Server:=THttpServer.Create(DB);Client:=TIdHTTP.Create(nil);
   try
    Server.Start;
    Check(Request('/version','GET','',200).Contains('"noteLock":true'),'Lock capability');
    Response:=Request('/note','POST','{"messageId":"<lock@example.invalid>","content":"Original **Text**","links":"[]","expectedRevision":0,"reminderUtc":"2030-01-01T10:00:00.000Z","completedUtc":"","imageUploads":[]}',200);
    var O:=TJSONObject.ParseJSONValue(Response);
    try ID:=O.GetValue<string>('mailNotesId');Revision:=O.GetValue<Int64>('revision');finally O.Free;end;
    N:=DB.FindByMailNotesID(ID);
    try
      Check(not N.IsLocked,'Migrated notes default unlocked');VersionBefore:=N.ModifiedAt;
      DB.AddFileLinks(ID,N.ID,[TPath.Combine(Folder,'example.txt')],'Windows');
    finally N.Free;end;
    FileID:=DB.FileLinks(ID)[0].ID;
    PostLock(True,Revision,403);
    Client.Request.CustomHeaders.Values['X-MailNotes-Lock']:='1';
    PostLock(True,Revision+20,409);Check(not DB.IsNoteLocked(ID),'Conflict did not lock note');
    PostLock(True,Revision,200);Inc(Revision);
    DB.Close;DB.Open;Check(DB.IsNoteLocked(ID),'Lock survives DB reopen');
    Response:=Request('/note?mailNotesId='+ID,'GET','',200);Check(Response.Contains('"isLocked":true'),'GET exposes lock');
    N:=DB.FindByMailNotesID(ID);
    try Check((N.Content='Original **Text**') and (N.ModifiedAt=VersionBefore),'Lock preserves content and save timestamp');finally N.Free;end;
    Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Overwrite","expectedRevision":'+Revision.ToString+',"imageUploads":[]}',423);
    Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Stale overwrite","expectedRevision":1,"imageUploads":[]}',423);
    Request('/note?mailNotesId='+ID,'DELETE','',423);
    Client.Request.ContentType:='application/x-www-form-urlencoded';
    var Form:=TStringList.Create;
    try
      Form.Values['mailNotesId']:=ID;Form.Values['favorite']:='true';
      var Denied:=False;try Client.Post('http://127.0.0.1:48580/favorite',Form);except on E:Exception do Denied:=Client.ResponseCode=423;end;Check(Denied,'Favorite protected');
      Form.Clear;Form.Values['mailNotesId']:=ID;Form.Values['versionId']:='missing';Form.Values['expectedRevision']:=Revision.ToString;
      Denied:=False;try Client.Post('http://127.0.0.1:48580/note/versions/restore',Form);except on E:Exception do Denied:=Client.ResponseCode=423;end;Check(Denied,'Restore protected before snapshot mutations');
    finally Form.Free;end;
    Client.Request.CustomHeaders.Values['X-MailNotes-FileLinks']:='1';
    Request('/filelinks?mailNotesId='+ID+'&linkId='+FileID,'DELETE','',423);
    Request('/filelinks/window?mailNotesId='+ID,'POST','',423);
    Check(Length(DB.FileLinks(ID))=1,'Protected file link retained');
    var Denied:=False;
    try DB.AddFileLinks(ID,DB.History.NoteID(ID),[TPath.Combine(Folder,'late-drop.txt')],'Windows');except on E:ENoteLocked do Denied:=True;end;
    Check(Denied and (Length(DB.FileLinks(ID))=1),'Already-open drop window cannot add to locked note');
    N:=DB.FindByMailNotesID(ID);try Check(N.Content='Original **Text**','No failed save changed content');finally N.Free;end;
    PostLock(False,Revision-1,409);Check(DB.IsNoteLocked(ID),'Stale unlock rejected');
    Client.Request.CustomHeaders.Values['Origin']:='https://unrelated.invalid';PostLock(False,Revision,403);
    Client.Request.CustomHeaders.Values['Origin']:='';PostLock(False,Revision,200);Inc(Revision);
    Check(not DB.IsNoteLocked(ID),'Explicit unlock');
    Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Changed after unlock","expectedRevision":'+Revision.ToString+',"imageUploads":[]}',200);
    Inc(Revision);PostLock(True,Revision,200);Inc(Revision);
    BackupFile:=DB.CreateBackup(TPath.Combine(Folder,'Backups'),3);
    PostLock(False,Revision,200);DB.RestoreBackup(BackupFile);Check(DB.IsNoteLocked(ID),'Backup/restore preserves lock');
    N:=DB.FindByMailNotesID(ID);try Revision:=N.Revision;finally N.Free;end;
    PostLock(False,Revision,200);Request('/note?mailNotesId='+ID,'DELETE','',200);
    // Automatic locking is an opt-in and only part of the final checked save.
    Check(Request('/note/lock/settings','GET','',200).Contains('"enabled":false'),'Auto lock defaults off');
    Client.Request.ContentType:='application/x-www-form-urlencoded';
    var SettingsForm:=TStringList.Create;
    try
      SettingsForm.Values['enabled']:='1';
      Client.Request.CustomHeaders.Values['X-MailNotes-Lock']:='';
      var Refused:=False;try Client.Post('http://127.0.0.1:48580/note/lock/settings',SettingsForm);except on E:Exception do Refused:=Client.ResponseCode=403;end;Check(Refused,'Auto lock opt-in requires header');
      Client.Request.CustomHeaders.Values['X-MailNotes-Lock']:='1';
      SettingsForm.Values['enabled']:='invalid';Refused:=False;try Client.Post('http://127.0.0.1:48580/note/lock/settings',SettingsForm);except on E:Exception do Refused:=Client.ResponseCode=400;end;Check(Refused,'Invalid auto lock setting rejected');
      SettingsForm.Values['enabled']:='1';Client.Post('http://127.0.0.1:48580/note/lock/settings',SettingsForm);
      Check(Request('/note/lock/settings','GET','',200).Contains('"enabled":true'),'Opt-in persisted');
      DB.Close;DB.Open;Check(Request('/note/lock/settings','GET','',200).Contains('"enabled":true'),'Opt-in survives database reopen');
      Response:=Request('/note','POST','{"messageId":"<auto-lock@example.invalid>","content":"Draft","links":"[]","expectedRevision":0,"imageUploads":[]}',200);
      var AutoObject:=TJSONObject.ParseJSONValue(Response);
      try ID:=AutoObject.GetValue<string>('mailNotesId');Revision:=AutoObject.GetValue<Int64>('revision');finally AutoObject.Free;end;
      Check(not DB.IsNoteLocked(ID),'Intermediate autosave stays editable');
      Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Bad ![Bild](mailnotes-image:aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa)","expectedRevision":'+Revision.ToString+',"lockAfterSave":true,"imageUploads":[]}',400);
      Check(not DB.IsNoteLocked(ID),'Failed image save never locks');
      N:=DB.FindByMailNotesID(ID);try Check(N.Content='Draft','Failed final save preserves old content');finally N.Free;end;
      Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Stale","expectedRevision":0,"lockAfterSave":true,"imageUploads":[]}',409);
      Check(not DB.IsNoteLocked(ID),'Conflicting final save never locks');
      Response:=Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Final content","expectedRevision":'+Revision.ToString+',"lockAfterSave":true,"imageUploads":[]}',200);
      Check(Response.Contains('"isLocked":true') and DB.IsNoteLocked(ID),'Final content and lock committed atomically');
      Inc(Revision);PostLock(False,Revision,200);Inc(Revision);
      SettingsForm.Values['enabled']:='0';Client.Request.ContentType:='application/x-www-form-urlencoded';Client.Post('http://127.0.0.1:48580/note/lock/settings',SettingsForm);
      Response:=Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Opted out","expectedRevision":'+Revision.ToString+',"lockAfterSave":true,"imageUploads":[]}',200);
      Check(not DB.IsNoteLocked(ID),'Opt-out takes precedence over stale client intent');
    finally SettingsForm.Free;end;
    Writeln('PASS automatic lock HTTP: opt-in persistence, intermediate/final saves, failed image/conflict rollback, explicit unlock and opt-out');
    var EditorForm:=TStringList.Create;var EditorToken:string;
    try
      EditorForm.Values['mailNotesId']:=ID;EditorForm.Values['edited']:='1';
      Client.Request.ContentType:='application/x-www-form-urlencoded';
      var Refused:=False;try Client.Post('http://127.0.0.1:48580/editor/open',EditorForm);except on E:Exception do Refused:=Client.ResponseCode=403;end;Check(Refused,'Native window launch requires header');
      Client.Request.CustomHeaders.Values['X-MailNotes-Editor']:='1';
      Response:=Client.Post('http://127.0.0.1:48580/editor/open',EditorForm);
      var EObj:=TJSONObject.ParseJSONValue(Response);try EditorToken:=EObj.GetValue<string>('token');finally EObj.Free;end;
      Response:=Client.Get('http://127.0.0.1:48580/editor/session?token='+EditorToken);Check(Response.Contains('"editedBeforeOpen":true'),'Source edit intent transferred');Check(Response.Contains(ID),'Session pins correct note');

      Check(Client.Get('http://127.0.0.1:48580/editor/state?mailNotesId='+ID).Contains('"externallyEdited":true'),'New taskpanes discover external editor');
      Check(Request('/note?mailNotesId='+ID,'GET','',200).Contains('"isExternallyEdited":true'),'Read response protects new windows from first load');
      Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Unowned overwrite","expectedRevision":'+(Revision+1).ToString+',"imageUploads":[]}',423);
      Request('/note?mailNotesId='+ID,'DELETE','',423);
      Request('/favorite?mailNotesId='+ID+'&favorite=true','POST','',423);
      PostLock(False,Revision+1,423);
      Request('/filelinks?mailNotesId='+ID+'&linkId='+FileID,'DELETE','',423);
      Request('/note/versions/restore?mailNotesId='+ID+'&versionId=missing&expectedRevision='+(Revision+1).ToString,'POST','',423);
      Client.Request.CustomHeaders.Values['X-MailNotes-Editor-Session']:=EditorToken;
      Check(Request('/note?mailNotesId='+ID,'GET','',200).Contains('"isExternallyEdited":false'),'Owning editor stays editable');
      Client.Request.CustomHeaders.Values['X-MailNotes-Editor-Session']:='';
      Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Native edit","expectedRevision":'+(Revision+1).ToString+',"editorSession":"'+EditorToken+'","imageUploads":[]}',200);
      N:=DB.FindByMailNotesID(ID);try Revision:=N.Revision;finally N.Free;end;
      Request('/note','POST','{"messageId":"<wrong-native@example.invalid>","content":"Wrong note","expectedRevision":0,"editorSession":"'+EditorToken+'","imageUploads":[]}',409);
      EditorForm.Clear;EditorForm.Values['token']:=EditorToken;
      Client.Request.ContentType:='application/x-www-form-urlencoded';Client.Post('http://127.0.0.1:48580/editor/ready',EditorForm);
      Check(Client.Get('http://127.0.0.1:48580/editor/session?token='+EditorToken).Contains('"ready":true'),'Webview ready acknowledged');
      EditorForm.Values['url']:='mailnotes:target-test';Client.Post('http://127.0.0.1:48580/editor/mail-link',EditorForm);
      Check(Client.Get('http://127.0.0.1:48580/editor/session?token='+EditorToken).Contains('"mailLinkPending":true'),'Mail-link pending for source');
      Response:=Client.Post('http://127.0.0.1:48580/editor/mail-link/take',EditorForm);Check(Response.Contains('mailnotes:target-test'),'Mail-link handed to Outlook');
      Response:=Client.Post('http://127.0.0.1:48580/editor/mail-link/take',EditorForm);Check(Response.Contains('"url":""'),'Mail-link claimed only once');
      EditorForm.Values['url']:='https://example.invalid';Refused:=False;try Client.Post('http://127.0.0.1:48580/editor/mail-link',EditorForm);except Refused:=Client.ResponseCode=400;end;Check(Refused,'Non-mail URL rejected');EditorForm.Delete(EditorForm.IndexOfName('url'));

      Client.Post('http://127.0.0.1:48580/editor/close-request',EditorForm);
      Check(Client.Get('http://127.0.0.1:48580/editor/session?token='+EditorToken).Contains('"closeRequested":true'),'Window close waits for final save');
      Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Final native edit","expectedRevision":'+Revision.ToString+',"editorSession":"'+EditorToken+'","imageUploads":[]}',200);
      Client.Request.ContentType:='application/x-www-form-urlencoded';Client.Post('http://127.0.0.1:48580/editor/close',EditorForm);
      Check(Client.Get('http://127.0.0.1:48580/editor/session?token='+EditorToken).Contains('"state":"closed"'),'Native close acknowledged');
      Check(Client.Get('http://127.0.0.1:48580/editor/state?mailNotesId='+ID).Contains('"externallyEdited":false'),'All windows released after close');
      Request('/note','POST','{"mailNotesId":"'+ID+'","content":"Late native edit","expectedRevision":'+(Revision+1).ToString+',"editorSession":"'+EditorToken+'","imageUploads":[]}',409);
      EditorForm.Clear;EditorForm.Values['mailNotesId']:=ID;Client.Request.ContentType:='application/x-www-form-urlencoded';Response:=Client.Post('http://127.0.0.1:48580/editor/open',EditorForm);
      EObj:=TJSONObject.ParseJSONValue(Response);try EditorToken:=EObj.GetValue<string>('token');finally EObj.Free;end;
      var EditorBackup:=Server.CreateDatabaseBackup(TPath.Combine(Folder,'EditorBackup'),3);Server.RestoreDatabaseBackup(EditorBackup);
      Refused:=False;try Client.Get('http://127.0.0.1:48580/editor/session?token='+EditorToken);except on E:Exception do Refused:=Client.ResponseCode=409;end;Check(Refused,'Whole database restore invalidates editor');
      EditorForm.Clear;EditorForm.Values['token']:=EditorToken;Client.Request.ContentType:='application/x-www-form-urlencoded';Client.Post('http://127.0.0.1:48580/editor/close',EditorForm);
      N:=DB.FindByMailNotesID(ID);try Check(N.Content='Final native edit','No rejected editor request changed content');finally N.Free;end;
    finally EditorForm.Free;end;
    Writeln('PASS native editor HTTP: guarded launch, pinned identity/session, close/save handshake, late writes and database replacement');
    Writeln('PASS note lock: migration ',ParamStr(1),', capability, explicit header/origin, revision conflicts, read/persistence, save/delete/favorite/file links/restore guards, pending drop, unlock and backup restore');
   finally Client.Free;Server.Free;end;
  finally DB.Free;end;
 except on E:Exception do begin Writeln(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
