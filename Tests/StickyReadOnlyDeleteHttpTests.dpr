program StickyReadOnlyDeleteHttpTests;
{$APPTYPE CONSOLE}
uses {$IFDEF MSWINDOWS}Winapi.Windows,{$ELSE}Posix.Stdlib,{$ENDIF}System.SysUtils,System.IOUtils,System.Classes,System.JSON,System.NetEncoding,uAppPaths,uAppInfo,uDatabase,uNote,uHttpServer,IdHTTP;
procedure Check(Value:Boolean;const Message:string);
begin if not Value then raise Exception.Create(Message);end;
var Root,Original,ID,Token,EditorToken,Response,ImageID,InitialContent,LinkedFile,FileLinkID:string;DB:TDatabase;Server:THttpServer;Client:TIdHTTP;N:TNote;Images:TArray<TNoteImage>;Form:TStringList;O:TJSONObject;
function Request(const Path,Method,Body:string;Status:Integer):string;
var Stream:TStringStream;
begin
  Stream:=TStringStream.Create(Body,TEncoding.UTF8);
  try Client.Request.ContentType:='application/json';
    try if Method='GET' then Result:=Client.Get('http://127.0.0.1:48580'+Path)
      else if Method='DELETE' then Result:=Client.Delete('http://127.0.0.1:48580'+Path)
      else Result:=Client.Post('http://127.0.0.1:48580'+Path,Stream);
    except if Client.ResponseCode<>Status then raise;end;
    Check(Client.ResponseCode=Status,Path+' expected '+Status.ToString+' got '+Client.ResponseCode.ToString);
  finally Stream.Free;end;
end;
function Post(const Path:string;Status:Integer=200):string;
begin
  Client.Request.ContentType:='application/x-www-form-urlencoded';
  try Result:=Client.Post('http://127.0.0.1:48580'+Path,Form);except if Client.ResponseCode<>Status then raise;end;
  Check(Client.ResponseCode=Status,Path+' expected '+Status.ToString+' got '+Client.ResponseCode.ToString);
end;
begin
 try
  Root:=TPath.Combine(TPath.GetTempPath,'MailNotes-StickyHttp-'+TGUID.NewGuid.ToString);TDirectory.CreateDirectory(TPath.Combine(Root,'MailNotes'));{$IFDEF MSWINDOWS}SetEnvironmentVariable('LOCALAPPDATA',PChar(Root));SetEnvironmentVariable('MAILNOTES_TEST_ROOT',PChar(Root));{$ELSE}setenv('MAILNOTES_TEST_ROOT',PAnsiChar(UTF8String(Root)),1);{$ENDIF}
  TFile.Copy(ParamStr(1),TPath.Combine(TPath.Combine(Root,'MailNotes'),'MailNotes.sqlite'));Check(TAppPaths.DatabaseFile.StartsWith(Root+PathDelim),'Isolated database');
  DB:=TDatabase.Create;Server:=nil;Client:=nil;N:=nil;Form:=TStringList.Create;
  try
    DB.Open;N:=TNote.Create('<sticky-http@example.invalid>');N.Subject:='Independent copy';N.Links:='';N.MailboxAddress:='test@example.invalid';ImageID:='51cab944-0920-4f5e-a5e7-34672f3a01d1';
    InitialContent:='**Original** ![Bild](mailnotes-image:'+ImageID+')';N.Content:=InitialContent;
    SetLength(Images,1);Images[0].ImageID:=ImageID;Images[0].MediaType:='image/png';Images[0].Data:=TNetEncoding.Base64.DecodeStringToBytes('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=');
    DB.Save(N,0,Images);LinkedFile:=TPath.Combine(Root,'Reference.pdf');TFile.WriteAllText(LinkedFile,'Fixture');DB.AddFileLinks(N.MailNotesID,N.ID,[LinkedFile],TAppInfo.PlatformName);FileLinkID:=DB.FileLinks(N.MailNotesID)[0].ID;Original:=N.MailNotesID;N.Free;N:=nil;
    Server:=THttpServer.Create(DB);Server.Start;Client:=TIdHTTP.Create(nil);Client.ConnectTimeout:=2000;Client.ReadTimeout:=5000;
    Form.Values['mailNotesId']:=Original;Form.Values['color']:='white';Post('/sticky/create-direct',403);
    Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';
    Client.Request.CustomHeaders.Values['Origin']:='https://untrusted.invalid';Post('/sticky/create-direct',403);Client.Request.CustomHeaders.Values['Origin']:='';
    Response:=Post('/sticky/create-direct');O:=TJSONObject.ParseJSONValue(Response) as TJSONObject;try ID:=O.GetValue<string>('id');finally O.Free;end;
    Token:=Server.StickySnapshotForTest(ID).Token;
    Response:=Request('/sticky/note?id='+ID+'&token='+Token,'GET','',200);Check(Response.Contains('**Original**') and Response.Contains(ImageID),'Direct copy includes saved content/images without opening source editor');
    Request('/editor/state?mailNotesId='+Original,'GET','',403);
    Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;Form.Values['locked']:='true';Form.Values['expectedRevision']:='1';Post('/sticky/lock');
    Server.DeleteStickyNote(ID);Check(Request('/sticky/list','GET','',200).Contains('"notes":[]'),'Tray/menu entry point deletes a locked note');
    Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='';Form.Clear;Form.Values['mailNotesId']:=Original;
    Client.Request.CustomHeaders.Values['X-MailNotes-Editor']:='1';Response:=Post('/editor/open');
    O:=TJSONObject.ParseJSONValue(Response) as TJSONObject;try EditorToken:=O.GetValue<string>('token');finally O.Free;end;
    Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';Post('/sticky/create-direct',423);Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='';
    Form.Values['editorSession']:=EditorToken;Form.Values['color']:='mint';Post('/sticky/create',403);Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';Response:=Post('/sticky/create');
    O:=TJSONObject.ParseJSONValue(Response) as TJSONObject;try ID:=O.GetValue<string>('id');finally O.Free;end;
    Token:=Server.StickySnapshotForTest(ID).Token;
    Response:=Request('/sticky/files?id='+ID+'&token='+Token,'GET','',200);Check(Response.Contains('Reference.pdf'),'Source file link copied');
    DB.DeleteFileLink(Original,FileLinkID);
    Response:=Request('/sticky/files/check?id='+ID+'&token='+Token+'&linkId='+FileLinkID,'GET','',200);Check(Response.Contains('"available":true'),'Copied file reference independent from source');
    TFile.Delete(LinkedFile);Response:=Request('/sticky/files/check?id='+ID+'&token='+Token+'&linkId='+FileLinkID,'GET','',200);Check(Response.Contains('"available":false'),'Missing local file reported');
    N:=DB.FindByMailNotesID(Original);try DB.AddFileLinks(Original,N.ID,[TPath.Combine(Root,'Other.pdf')],TAppInfo.PlatformName);finally N.Free;N:=nil;end;
    Request('/sticky/files?id='+ID+'&token='+Token+'&linkId='+FileLinkID,'DELETE','',200);Check(Length(DB.FileLinks(Original))=1,'Copy link removal must not alter source links');

    Response:=Request('/sticky/note?id='+ID+'&token='+Token,'GET','',200);Check(Response.Contains('**Original**') and Response.Contains(ImageID),'Independent content and image references');
    Request('/sticky/note?id='+ID+'&token=wrong','GET','',409);
    var Payload:=TJSONObject.Create.AddPair('content',InitialContent+' changed in sticky').AddPair('links','').AddPair('expectedRevision',TJSONNumber.Create(1)).AddPair('imageUploads',TJSONArray.Create);
    try Response:=Request('/sticky/note?id='+ID+'&token='+Token,'POST',Payload.ToJSON,200);Request('/sticky/note?id='+ID+'&token='+Token,'POST',Payload.ToJSON,409);finally Payload.Free;end;
    N:=DB.FindByMailNotesID(Original);try Check(N.Content=InitialContent,'Sticky save never touches original note');finally N.Free;N:=nil;end;
    Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;Form.Values['color']:='blue';Form.Values['topmost']:='1';Post('/sticky/options');Check(Server.StickySnapshotForTest(ID).Topmost,'Pin applied to native model');
    Form.Clear;Form.Values['token']:=EditorToken;Post('/editor/close');Request('/note?mailNotesId='+Original,'DELETE','',200);
    Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='';Response:=Request('/sticky/image?id='+ID+'&token='+Token+'&imageId='+ImageID,'GET','',200);Check(Length(Response)>8,'Copied image survives original deletion');Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';
    Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;Post('/sticky/mail');Form.Clear;Form.Values['mailboxAddress']:='test@example.invalid';Response:=Post('/sticky/mail/take');Check(Response.Contains('mailnotes:'+Original),'Source mail queued');Check(Post('/sticky/mail/take').Contains('"url":""'),'Source mail delivered once');
    Server.Free;Server:=THttpServer.Create(DB);Server.Start;Token:=Server.StickySnapshotForTest(ID).Token;
    Check(Server.StickySnapshotForTest(ID).Topmost,'Visible sticky and pin restored after agent restart');
    Response:=Request('/sticky/note?id='+ID+'&token='+Token,'GET','',200);Check(Response.Contains('changed in sticky'),'Sticky content survives restart');
    Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;Post('/sticky/close');Check(Request('/sticky/list','GET','',200).Contains('"visible":false'),'Window close hides and preserves copy');
    Form.Clear;Form.Values['id']:=ID;Post('/sticky/open');Token:=Server.StickySnapshotForTest(ID).Token;Form.Values['token']:=Token;
    Response:=Request('/sticky/note?id='+ID+'&token='+Token,'GET','',200);O:=TJSONObject.ParseJSONValue(Response) as TJSONObject;
    try Form.Values['expectedRevision']:=O.GetValue<Int64>('revision').ToString;finally O.Free;end;
    Form.Values['locked']:='true';Post('/sticky/lock');
    Form.Values['title']:='Forbidden';Post('/sticky/title',423);
    Response:=Request('/sticky/note?id='+ID+'&token='+Token,'GET','',200);Check(Response.Contains('"isLocked":true'),'Lock remains set before deletion');
    Form.Values['enabled']:='1';Post('/sticky/delete-effect');Form.Values['enabled']:='0';Post('/sticky/delete-effect');
    Response:=Request('/sticky/note?id='+ID+'&token='+Token,'GET','',200);Check(Response.Contains('"isLocked":true'),'Effect never unlocks note');
    Post('/sticky/delete');Check(Request('/sticky/list','GET','',200).Contains('"notes":[]'),'Explicit deletion removes sticky copy');
    WriteLn('PASS read-only deletion from menu/direct, locked edit rejection and puff without unlocking; sticky HTTP: guarded copy, independent save/images, stale revision, original deletion, pin/restart/hide/reopen/delete and source mail relay');
  finally N.Free;Client.Free;Server.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
