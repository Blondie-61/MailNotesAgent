program StickyPolicyHttpTests;
{$APPTYPE CONSOLE}
uses Winapi.Windows,System.SysUtils,System.IOUtils,System.Classes,System.JSON,System.DateUtils,System.IniFiles,uAppPaths,uDatabase,uNote,uHttpServer,IdHTTP;
procedure Check(B:Boolean;const S:string);begin if not B then raise Exception.Create(S);end;
var Root,Original,ID,Token,Response,Expected:string;DB:TDatabase;Server:THttpServer;Client:TIdHTTP;N:TNote;Form:TStringList;O,Environment:TJSONObject;Counter:Integer;FailNotify:Boolean;
function Call(const Path:string;Status:Integer=200;Post:Boolean=True):string;
begin
 Client.Request.ContentType:='application/x-www-form-urlencoded';
 try if Post then Result:=Client.Post('http://127.0.0.1:48580'+Path,Form) else Result:=Client.Get('http://127.0.0.1:48580'+Path);except if Client.ResponseCode<>Status then raise;end;
 Check(Client.ResponseCode=Status,Path+' wrong HTTP status '+IntToStr(Client.ResponseCode));
end;
function Policy:TJSONObject;
begin Result:=TJSONObject.ParseJSONValue(Call('/sticky/policy?id='+ID+'&token='+Token,200,False)) as TJSONObject;end;
procedure Identity;
begin Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;end;
procedure Inject(const App,Title:string;Access,WindowMatches:Boolean);
var Windows:TJSONArray;
begin
 Windows:=TJSONArray.Create;if WindowMatches then Windows.AddElement(TJSONObject.Create.AddPair('appId','files').AddPair('title','Project A'));
 Environment:=TJSONObject.Create.AddPair('activeApp',App).AddPair('activeTitle',Title).AddPair('titleAccess',TJSONBool.Create(Access)).AddPair('windows',Windows)
  .AddPair('apps',TJSONArray.Create).AddPair('sampledAt',DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True));
 try Server.StickyContextForTest(Environment);finally Environment.Free;end;
end;
begin
 try
 Root:=TPath.Combine(TPath.GetTempPath,'MailNotes-PolicyHTTP-'+TGUID.NewGuid.ToString);TDirectory.CreateDirectory(TPath.Combine(Root,'MailNotes'));SetEnvironmentVariable('MAILNOTES_TEST_ROOT',PChar(Root));SetEnvironmentVariable('LOCALAPPDATA',PChar(Root));
 TFile.Copy(ParamStr(1),TPath.Combine(Root,'MailNotes\MailNotes.sqlite'));Check(TAppPaths.ConfigFile.StartsWith(Root+PathDelim),'Isolated INI');
 DB:=TDatabase.Create;Server:=nil;Client:=nil;Form:=TStringList.Create;N:=nil;
 try
 DB.Open;N:=TNote.Create('<policy-http@example.invalid>');N.Subject:='Context fixture';N.Content:='Unchanged note';DB.Save(N,0,nil);Original:=N.MailNotesID;N.Free;N:=nil;
 Server:=THttpServer.Create(DB);Server.Start;Client:=TIdHTTP.Create(nil);Client.ConnectTimeout:=2000;Client.ReadTimeout:=5000;
 Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';Form.Values['mailNotesId']:=Original;Form.Values['color']:='white';Response:=Call('/sticky/create-direct');
 O:=TJSONObject.ParseJSONValue(Response) as TJSONObject;try ID:=O.GetValue<string>('id');finally O.Free;end;Token:=Server.StickySnapshotForTest(ID).Token;
 O:=Policy;try Check(O.GetValue<TJSONArray>('snoozeMinutes').Count=8,'Default presets');Check(O.GetValue<string>('reminderUtc')='','Legacy reminder empty');finally O.Free;end;
 Identity;Form.Values['context']:='{"enabled":true,"appId":"files","appName":"Files","titleContains":"project","foregroundOnly":false}';
 Inject('browser','Other',False,False);Call('/sticky/context',400);
 O:=TJSONObject.ParseJSONValue(Call('/sticky/access-state',200,False)) as TJSONObject;try Check(not O.GetValue<Boolean>('trusted'),'Diagnostic state reports actual denied permission');Check(O.GetValue<TJSONArray>('windows',nil)=nil,'Diagnostic state never exposes window titles or paths');finally O.Free;end;
 O:=Policy;try Check(not O.GetValue<TJSONObject>('context').GetValue<Boolean>('enabled'),'Denied title permission cannot silently enable context');finally O.Free;end;
 Inject('browser','Other',True,False);Call('/sticky/context');Response:=Call('/sticky/list',200,False);Check(Response.Contains('"displayed":false'),'Unmatched context must stay hidden');
 Inject('browser','Other',True,True);Response:=Call('/sticky/list',200,False);Check(Response.Contains('"displayed":true'),'Background title match displays when opted out');
 O:=TJSONObject.ParseJSONValue(Call('/sticky/context/windows?id='+ID+'&token='+Token,200,False)) as TJSONObject;
 try Check(O.GetValue<TJSONArray>('windows').Count=1,'Authorized inventory exposes windows for selection');finally O.Free;end;
 Call('/sticky/context/windows',405);
 Identity;Form.Values['context']:='{"enabled":true,"foregroundOnly":false,"targets":[{"appId":"files","title":"Project A","path":"/Projects/One","windowId":"old"},{"appId":"browser","title":"Other","path":"","windowId":"other"}]}';
 Inject('browser','Other',False,True);Call('/sticky/context',400);
 Inject('browser','Other',True,True);Call('/sticky/context');O:=Policy;try Check(O.GetValue<TJSONObject>('context').GetValue<TJSONArray>('targets').Count=2,'Multi-window targets roundtrip');finally O.Free;end;
 Identity;Form.Values['context']:='{"enabled":true,"appId":"files","titleContains":"project","foregroundOnly":false}';Call('/sticky/context');
 var Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Ini.WriteString('DesktopNotes','SnoozeMinutes','7,90,120');Ini.WriteString('Backup','UnrelatedFixture','keep');Ini.UpdateFile;finally Ini.Free;end;
 O:=Policy;try Check(O.GetValue<TJSONArray>('snoozeMinutes').Count=3,'INI reloaded on dialog');finally O.Free;end;
 Identity;Form.Values['minutes']:='15';Form.Values['expected']:='';Call('/sticky/reminder',400);
 Form.Values['minutes']:='90';Call('/sticky/reminder');O:=Policy;try Expected:=O.GetValue<string>('reminderUtc');finally O.Free;end;
 var Due:TDateTime;Check(TryISO8601ToDate(Expected,Due,True) and(MinutesBetween(Due,TTimeZone.Local.ToUniversalTime(Now))>=89),'Snooze is relative to now');
 Identity;Form.Values['expected']:='stale';Form.Values['reminderUtc']:='';Call('/sticky/reminder',409);
 Form.Values['expected']:=Expected;Form.Values['reminderUtc']:='bad date';Call('/sticky/reminder',400);
 Form.Values['reminderUtc']:='';Call('/sticky/reminder');
 Identity;Form.Values['expected']:='';Form.Values['reminderUtc']:=DateToISO8601(IncMinute(TTimeZone.Local.ToUniversalTime(Now),-1),True);Call('/sticky/reminder');
 Counter:=0;FailNotify:=True;Server.SetStickyReminderNotifier(procedure(Count:Integer)begin if FailNotify then raise Exception.Create('Fixture delivery failure');Inc(Counter,Count);end);
 try Server.StickyTickForTest;except end;O:=Policy;try Check(O.GetValue<string>('reminderNotifiedUtc')='','Failed delivery re-arms exact term');finally O.Free;end;
 FailNotify:=False;Inject('browser','Other',True,False);Server.StickyTickForTest;Server.StickyTickForTest;Check(Counter=1,'Each term notifies once');
 Response:=Call('/sticky/list',200,False);Check(Response.Contains('"displayed":false'),'Due alarm does not override unmatched context');
 N:=DB.FindByMailNotesID(Original);try Check(N.Content='Unchanged note','No original note mutation');finally N.Free;N:=nil;end;
 Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Check(Ini.ReadString('Backup','UnrelatedFixture','')='keep','INI settings preserved');finally Ini.Free;end;
 WriteLn('PASS sticky policy HTTP: guarded title access, background conditions, live INI presets, relative snooze, stale/invalid saves, delivery retry, no duplicate and context precedence');
 finally N.Free;Client.Free;Server.Free;DB.Free;Form.Free;if TDirectory.Exists(Root) then TDirectory.Delete(Root,True);end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
