program LanguageHttpTests;
{$APPTYPE CONSOLE}
uses Winapi.Windows,System.SysUtils,System.IOUtils,System.Classes,System.JSON,System.IniFiles,uAppPaths,uDatabase,uHttpServer,uLanguageSettings,uLanguageRestart,IdHTTP;
procedure Check(Value:Boolean;const Message:string);begin if not Value then raise Exception.Create(Message);end;
var Root,Response:string;DB:TDatabase;Server:THttpServer;Client:TIdHTTP;Form:TStringList;O:TJSONObject;Ini:TIniFile;
function Call(Post:Boolean;Expected:Integer=200;const Endpoint:string='/language'):string;
begin
  Client.Request.ContentType:='application/x-www-form-urlencoded';
  try if Post then Result:=Client.Post('http://127.0.0.1:48580'+Endpoint,Form) else Result:=Client.Get('http://127.0.0.1:48580'+Endpoint);except if Client.ResponseCode<>Expected then raise;end;
  Check(Client.ResponseCode=Expected,'Language endpoint HTTP status');
end;
begin
 try
  Root:=GetEnvironmentVariable('MAILNOTES_TEST_ROOT');Check(Root<>'','Test root required');TDirectory.CreateDirectory(TPath.Combine(Root,'MailNotes'));
  Check(TAppPaths.ConfigFile.StartsWith(Root),'Isolated configuration');
  TFile.Copy(ParamStr(1),TAppPaths.DefaultDatabaseFile,True);
  Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Ini.WriteString('Test','Keep','value');finally Ini.Free;end;
  DB:=TDatabase.Create;Server:=nil;Client:=nil;Form:=TStringList.Create;
  try
    DB.Open;Server:=THttpServer.Create(DB);Server.Start;Client:=TIdHTTP.Create(nil);Client.ConnectTimeout:=2000;Client.ReadTimeout:=5000;
    O:=TJSONObject.ParseJSONValue(Call(False)) as TJSONObject;try Check(O.GetValue<string>('selected')='auto','Default system language');finally O.Free;end;
    Form.Values['language']:='en';Call(True,403);
    Client.Request.CustomHeaders.Values['X-MailNotes-Language']:='1';Client.Request.CustomHeaders.Values['Origin']:='https://untrusted.invalid';Call(True,403);
    Client.Request.CustomHeaders.Values['Origin']:='';Form.Values['language']:='fr';Call(True,400);Check(TLanguageSettings.Selected='auto','Rejected request did not write');
    for var Language in TArray<string>.Create('en','nl','de','auto') do begin
      Form.Values['language']:=Language;O:=TJSONObject.ParseJSONValue(Call(True)) as TJSONObject;
      try Check(O.GetValue<string>('selected')=Language,'Shared preference persisted');Check(O.GetValue<string>('language')=TLanguageSettings.Resolve(Language,TLanguageSettings.SystemLanguage),'Resolved language returned');finally O.Free;end;
    end;
    Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Check(Ini.ReadString('Test','Keep','')='value','Preserved other INI fields');finally Ini.Free;end;
    Call(False,405,'/language/restart');Check(not LanguageRestartDue,'GET cannot restart');
    Client.Request.CustomHeaders.Values['X-MailNotes-Language']:='';Call(True,403,'/language/restart');
    Client.Request.CustomHeaders.Values['X-MailNotes-Language']:='1';Client.Request.CustomHeaders.Values['Origin']:='https://untrusted.invalid';Call(True,403,'/language/restart');
    Check(not LanguageRestartDue,'Rejected requests cannot restart');
    Client.Request.CustomHeaders.Values['Origin']:='';Call(True,200,'/language/restart');
    Check(not LanguageRestartDue,'Response must arrive before restart');Sleep(2100);Check(LanguageRestartDue,'Restart scheduled after response');
    WriteLn('PASS delayed restart endpoint: method/header/origin guards and delayed activation');
    WriteLn('PASS language HTTP: GET/POST, explicit/system languages, origin/header guard, validation and preserved INI');
  finally Client.Free;Server.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
