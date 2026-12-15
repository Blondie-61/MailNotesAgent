program StickyBacklinksHttpTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.StrUtils,System.Classes,System.IOUtils,System.JSON,System.NetEncoding,
{$IFDEF MACOS}FireDAC.ConsoleUI.Wait,FireDAC.Phys.SQLiteWrapper.Stat,{$ENDIF}
uAppPaths,uDatabase,uStickyNotes,uStickyLinks,uHttpServer,IdHTTP;
procedure Check(V:Boolean;const M:string);begin if not V then raise Exception.Create(M);end;
var DB:TDatabase;Store:TStickyNotes;Server:THttpServer;Client:TIdHTTP;Form:TStringList;
 Root,A,B,C,D,TA,TB,TC,TD,Link,Archive:string;O,P:TJSONObject;Revision:Int64;
function Call(const Path:string;Status:Integer=200;Get:Boolean=False):TJSONObject;
var S:string;
begin
 Client.Request.ContentType:='application/x-www-form-urlencoded';
 try if Get then S:=Client.Get('http://127.0.0.1:48580'+Path) else S:=Client.Post('http://127.0.0.1:48580'+Path,Form);
 except on E:EIdHTTPProtocolException do begin if Client.ResponseCode<>Status then raise;S:=E.ErrorMessage;end;end;
 Check(Client.ResponseCode=Status,Path+' status '+Client.ResponseCode.ToString);Result:=TJSONObject.ParseJSONValue(S) as TJSONObject;
end;
procedure Source(const ID,Token:string);begin Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;end;
function Backlinks(Status:Integer=200;const Token:string=''):TJSONObject;
begin Result:=Call('/sticky/note-link/backlinks?id='+B+'&token='+IfThen(Token<>'',Token,TB),Status,True);end;
procedure Save(const ID,Token,Links,Content:string);
var Current,Payload,Reply:TJSONObject;Body:TStringStream;
begin
 Current:=Call('/sticky/note?id='+ID+'&token='+Token,200,True);
 try Payload:=TJSONObject.Create.AddPair('expectedRevision',TJSONNumber.Create(Current.GetValue<Int64>('revision'))).AddPair('links',Links).AddPair('content',Content).AddPair('imageUploads',TJSONArray.Create);finally Current.Free;end;
 try Body:=TStringStream.Create(Payload.ToJSON,TEncoding.UTF8);
  try Client.Request.ContentType:='application/json';Client.Post('http://127.0.0.1:48580/sticky/note?id='+ID+'&token='+Token,Body);finally Body.Free;end;
 finally Payload.Free;end;
end;
procedure Close(const ID,Token:string);begin Source(ID,Token);O:=Call('/sticky/close');O.Free;end;
begin
 try
  Root:=GetEnvironmentVariable('MAILNOTES_TEST_ROOT');Check((Root<>'') and TAppPaths.DataDirectory.StartsWith(Root),'Isolated data');
  TDirectory.CreateDirectory(TAppPaths.DataDirectory);TFile.Copy(ParamStr(1),TAppPaths.DefaultDatabaseFile,True);
  DB:=TDatabase.Create;Store:=nil;Server:=nil;Client:=nil;Form:=TStringList.Create;
  try
   DB.Open;Store:=TStickyNotes.Create(TPath.Combine(TAppPaths.DataDirectory,'StickyNotes'));
   A:=Store.CreateBlank;B:=Store.CreateBlank;C:=Store.CreateBlank;D:=Store.CreateBlank;
   Store.Rename(A,'Alpha <source>');Store.Rename(C,'Zulu source');Link:=TStickyLinks.URL(B);
   Server:=THttpServer.Create(DB);Server.Start;
   Server.OpenStickyNote(A);Server.OpenStickyNote(B);Server.OpenStickyNote(C);Server.OpenStickyNote(D);
   TA:=Server.StickySnapshotForTest(A).Token;TB:=Server.StickySnapshotForTest(B).Token;TC:=Server.StickySnapshotForTest(C).Token;TD:=Server.StickySnapshotForTest(D).Token;
   Client:=TIdHTTP.Create(nil);Client.ConnectTimeout:=2000;Client.ReadTimeout:=5000;
   O:=Backlinks(403);O.Free;Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';
   O:=Backlinks(409,'wrong');O.Free;
   Client.Request.CustomHeaders.Values['Origin']:='https://untrusted.invalid';O:=Backlinks(403);O.Free;Client.Request.CustomHeaders.Values['Origin']:='';
   O:=Backlinks;try Check(O.GetValue<TJSONArray>('items').Count=0,'Initially no backlinks');finally O.Free;end;
   Save(A,TA,Link+#13#10+UpperCase(Link),'Source A');Save(C,TC,Link,'Source C');Save(B,TB,Link,'Self reference');
   Save(D,TD,'mailnotes:'+B+sLineBreak+'https://example.invalid/'+Link+sLineBreak+Link+'?invalid','Not a desktop reference');
   O:=Backlinks;
   try
    var Items:=O.GetValue<TJSONArray>('items');Check(Items.Count=2,'Deduplicate each source and exclude mail/web/invalid/self links');
    Check((Items.Items[0].GetValue<string>('id')=A) and (Items.Items[1].GetValue<string>('id')=C),'Stable title ordering');
    Check(Items.Items[0].GetValue<string>('title')='Alpha <source>','Literal source title');Revision:=O.GetValue<Int64>('revision');
   finally O.Free;end;
   Save(A,TA,Link+#13#10+UpperCase(Link),'Text-only edit');
   O:=Backlinks;try Check(O.GetValue<Int64>('revision')=Revision,'Text-only autosave must not invalidate backlink queries');finally O.Free;end;
   Close(C,TC);Store.Options(C,'',-1,0,-1,1);
   O:=Backlinks;try Check(O.GetValue<TJSONArray>('items').Count=2,'Closed/ghost source remains an incoming reference');finally O.Free;end;
   Source(A,TA);Form.Values['title']:='Beta source';O:=Call('/sticky/title');O.Free;
   O:=Backlinks;try Check((O.GetValue<Int64>('revision')>Revision) and (O.GetValue<TJSONArray>('items').Items[0].GetValue<string>('title')='Beta source'),'Rename invalidates metadata and preserves identity');Revision:=O.GetValue<Int64>('revision');finally O.Free;end;
   Save(A,TA,'','Text-only edit');O:=Backlinks;try Check((O.GetValue<TJSONArray>('items').Count=1) and (O.GetValue<Int64>('revision')>Revision),'Removing source link removes backlink');Revision:=O.GetValue<Int64>('revision');finally O.Free;end;
   Server.DeleteStickyNote(C);O:=Backlinks;try Check((O.GetValue<TJSONArray>('items').Count=0) and (O.GetValue<Int64>('revision')>Revision),'Deleted source removed without orphan backlink');finally O.Free;end;
   Save(A,TA,Link,'Restored reference');Archive:=Server.CreateDatabaseBackup(TPath.Combine(Root,'Backup'),10);
   Save(A,TA,'','Later reference removed');Close(A,TA);Close(B,TB);Close(D,TD);
   Server.RestoreDatabaseBackup(Archive);TB:=Server.StickySnapshotForTest(B).Token;
   O:=Backlinks;try Check(O.GetValue<TJSONArray>('items').Count=1,'Restore reconstructs backlinks directly from restored documents');finally O.Free;end;
   Server.Free;Server:=nil;DB.Close;DB.Open;Server:=THttpServer.Create(DB);Server.Start;TB:=Server.StickySnapshotForTest(B).Token;
   O:=Backlinks;try Check(O.GetValue<TJSONArray>('items').Count=1,'Restart derives backlinks without stale reverse index');finally O.Free;end;
   WriteLn('PASS desktop backlinks: session/origin guards, exact IDs, dedup/self exclusion, closed sources, rename, unlink/delete, stable text autosave, full restore and restart');
  finally Client.Free;Server.Free;Store.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
