program StickyLinksHttpTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.NetEncoding,
{$IFDEF MACOS}FireDAC.ConsoleUI.Wait,FireDAC.Phys.SQLiteWrapper.Stat,{$ENDIF}
uAppPaths,uDatabase,uNote,uLinkBuffer,uStickyNotes,uStickyLinks,uHttpServer,IdHTTP;
procedure Check(V:Boolean;const M:string);begin if not V then raise Exception.Create(M);end;
var DB:TDatabase;Store:TStickyNotes;Server:THttpServer;Client:TIdHTTP;Form:TStringList;
 Root,A,B,TA,TB,Link,Text:string;D,P:TJSONObject;Buffer:TLinkBuffer;N:TNote;
function Call(const Path:string;Status:Integer=200;Get:Boolean=False):TJSONObject;
var S:string;
begin
 Client.Request.ContentType:='application/x-www-form-urlencoded';
 try if Get then S:=Client.Get('http://127.0.0.1:48580'+Path) else S:=Client.Post('http://127.0.0.1:48580'+Path,Form);
 except on E:EIdHTTPProtocolException do begin if Client.ResponseCode<>Status then raise;S:=E.ErrorMessage;end;end;
 Check(Client.ResponseCode=Status,Path+' status '+Client.ResponseCode.ToString);Result:=TJSONObject.ParseJSONValue(S) as TJSONObject;
end;
procedure Source(const ID,Token:string);begin Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;end;
function Resolve(const URL:string;Status:Integer=200;Open:Boolean=False):TJSONObject;
begin Source(B,TB);Form.Values['url']:=URL;if Open then Result:=Call('/sticky/note-link/open',Status) else Result:=Call('/sticky/note-link/resolve',Status);end;
function Buffered(Status:Integer=200):TJSONObject;
begin Result:=Call('/sticky/note-link/buffer?id='+B+'&token='+TB,Status,True);end;
begin
 try
  Root:=GetEnvironmentVariable('MAILNOTES_TEST_ROOT');Check((Root<>'') and TAppPaths.DataDirectory.StartsWith(Root),'Isolated data');
  TDirectory.CreateDirectory(TAppPaths.DataDirectory);TFile.Copy(ParamStr(1),TAppPaths.DefaultDatabaseFile,True);
  DB:=TDatabase.Create;Store:=nil;Server:=nil;Client:=nil;Form:=TStringList.Create;
  try
   DB.Open;Store:=TStickyNotes.Create(TPath.Combine(TAppPaths.DataDirectory,'StickyNotes'));
   A:=Store.CreateBlank;B:=Store.CreateBlank;Store.Rename(A,'Project <b>one</b>');Store.Rename(B,'Overview');
   Server:=THttpServer.Create(DB);Server.Start;Server.OpenStickyNote(A);Server.OpenStickyNote(B);
   TA:=Server.StickySnapshotForTest(A).Token;TB:=Server.StickySnapshotForTest(B).Token;
   Client:=TIdHTTP.Create(nil);Client.ConnectTimeout:=2000;Client.ReadTimeout:=5000;
   Source(A,TA);D:=Call('/sticky/note-link/remember',403);D.Free;
   Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';
   Client.Request.CustomHeaders.Values['Origin']:='https://untrusted.invalid';D:=Call('/sticky/note-link/remember',403);D.Free;Client.Request.CustomHeaders.Values['Origin']:='';
   Source(A,'wrong');D:=Call('/sticky/note-link/remember',409);D.Free;
   Source(A,TA);D:=Call('/sticky/note-link/remember');try Link:=D.GetValue<string>('url');finally D.Free;end;
   Check(Link=TStickyLinks.URL(A),'Separate canonical desktop link scheme');
   N:=DB.FindMailByLinkToken(A);try Check(N=nil,'Remembering desktop note must not create mail identity');finally N.Free;end;
   D:=Buffered;try Check(D.GetValue<string>('url')=Link,'Buffer shared across desktop windows');finally D.Free;end;
   P:=TJSONObject.Create.AddPair('expectedRevision',TJSONNumber.Create(1)).AddPair('content','Source stays independent').AddPair('links',Link).AddPair('imageUploads',TJSONArray.Create);
   try D:=Store.Save(B,P);D.Free;finally P.Free;end;
   Store.Rename(A,'Renamed target');D:=Resolve(Link);try Check(D.GetValue<Boolean>('found') and (D.GetValue<string>('title')='Renamed target'),'Rename keeps identity and resolves current title');finally D.Free;end;
   Source(A,TA);D:=Call('/sticky/close');D.Free;
   Store.Options(A,'',-1,0,-1,1);Store.SetReminder(A,'2099-12-31T10:00:00Z','',False);
   P:=Store.Policy(A);try Text:=P.GetValue<string>('reminderUtc');finally P.Free;end;
   P:=TJSONObject.Create.AddPair('enabled',TJSONBool.Create(True)).AddPair('foregroundOnly',TJSONBool.Create(True)).AddPair('appId','not.running').AddPair('titleContains','Hidden target');
   try Store.SetContext(A,P);finally P.Free;end;
   D:=Resolve(Link,200,True);D.Free;
   D:=Store.Get(A);try Check(D.GetValue<Boolean>('visible') and not D.GetValue<Boolean>('ghost'),'Link reveals closed/waiting/ghost target');finally D.Free;end;
   D:=Store.Policy(A);try Check(D.GetValue<string>('reminderUtc')=Text,'Opening link preserves reminder');finally D.Free;end;
   D:=Store.Get(B);try Check((D.GetValue<string>('content')='Source stays independent') and (D.GetValue<string>('links')=Link),'No content sync or source changes');finally D.Free;end;
   Server.Free;Server:=nil;Server:=THttpServer.Create(DB);Server.Start;TB:=Server.StickySnapshotForTest(B).Token;
   D:=Buffered;try Check(D.GetValue<string>('url')=Link,'Remembered desktop link survives agent restart');finally D.Free;end;
   Buffer:=TLinkBuffer.Create;
   try Buffer.MessageID:='<remembered-mail@example.invalid>';Buffer.Subject:='Remembered mail';DB.SaveLinkBuffer(Buffer);finally Buffer.Free;end;
   D:=Buffered;try Check((D.GetValue<string>('type')='mail') and D.GetValue<string>('url').StartsWith('mailnotes:'),'New remembered mail replaces desktop buffer without mixing schemes');finally D.Free;end;
   TA:=Server.StickySnapshotForTest(A).Token;Source(A,TA);D:=Call('/sticky/note-link/remember');D.Free;
   Buffer:=DB.LoadLinkBuffer;try Check((Buffer<>nil) and (Buffer.Subject='Remembered mail'),'Desktop buffer does not overwrite mail identity');finally Buffer.Free;end;
   D:=Resolve('mailnotes-sticky:../escape',409);D.Free;D:=Resolve('mailnotes:'+A,409);D.Free;
   Server.DeleteStickyNote(A);D:=Resolve(Link);try Check(not D.GetValue<Boolean>('found'),'Deleted target reported without deleting source link');finally D.Free;end;
   D:=Resolve(Link,409,True);try Check(D.GetValue<string>('message').Contains('Desktop'),'Deleted target returns short message');finally D.Free;end;
   D:=Buffered(409);D.Free;
   D:=Store.Get(B);try Check(D.GetValue<string>('links')=Link,'Broken link retained for user to remove');finally D.Free;end;
   WriteLn('PASS desktop note links: authenticated remember/insert/resolve/open, stable rename, independent content, restart, mail coexistence, hidden/ghost target and deleted/invalid links');
  finally Client.Free;Server.Free;Store.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
