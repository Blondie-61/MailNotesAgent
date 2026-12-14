unit uLanguageSettings;
interface
uses System.SysUtils, System.JSON;
type TLanguageSettings = class sealed
public
  class function Selected: string; static;
  class function Resolve(const Value, SystemLanguage: string): string; static;
  class function SystemLanguage: string; static;
  class function Language: string; static;
  class function ActiveLanguage: string; static;
  class procedure SetLanguage(const Value: string); static;
  class function Json: string; static;
  class function FormatTimestamp(Value:TDateTime):string; static;
end;
implementation
uses System.IniFiles,uAppPaths,
{$IFDEF MSWINDOWS}Winapi.Windows{$ELSE}Macapi.Foundation,Macapi.Helpers{$ENDIF};
var Lock:TObject;Active:string;
class function TLanguageSettings.Resolve(const Value,SystemLanguage:string):string;
var V:string;
begin
  V:=LowerCase(Trim(Value));if (V='') or (V='auto') then V:=LowerCase(SystemLanguage);
  if (V='en') or V.StartsWith('en-') or V.StartsWith('en_') then Exit('en');
  if (V='nl') or V.StartsWith('nl-') or V.StartsWith('nl_') then Exit('nl');
  Result:='de';
end;
class function TLanguageSettings.SystemLanguage:string;
begin
{$IFDEF MSWINDOWS}
  case GetUserDefaultUILanguage and $3FF of 9:Result:='en';19:Result:='nl';else Result:='de';end;
{$ELSE}
  Result:='de';
  try var Languages:=TNSLocale.OCClass.preferredLanguages;if (Languages<>nil) and (Languages.count>0) then Result:=NSStrToStr(TNSString.Wrap(Languages.objectAtIndex(0)));except end;
{$ENDIF}
end;
class function TLanguageSettings.Selected:string;
var Ini:TIniFile;
begin
  TMonitor.Enter(Lock);try
    Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Result:=LowerCase(Trim(Ini.ReadString('General','Language','auto')));finally Ini.Free;end;
    if Result='' then Result:='auto';
    if (Result<>'auto') and (Result<>'de') and (Result<>'en') and (Result<>'nl') then Result:='de';
  finally TMonitor.Exit(Lock);end;
end;
class function TLanguageSettings.Language:string;
begin Result:=Resolve(Selected,SystemLanguage);end;
class function TLanguageSettings.ActiveLanguage:string;
begin Result:=Active;end;
class procedure TLanguageSettings.SetLanguage(const Value:string);
var Ini:TIniFile;
begin
  if (Value<>'auto') and (Value<>'de') and (Value<>'en') and (Value<>'nl') then raise EArgumentException.Create('Unsupported language');
  TMonitor.Enter(Lock);try
    TAppPaths.EnsureDataDirectory;Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Ini.WriteString('General','Language',Value);finally Ini.Free;end;
  finally TMonitor.Exit(Lock);end;
end;
class function TLanguageSettings.FormatTimestamp(Value:TDateTime):string;
begin
  if Active='en' then Result:=FormatDateTime('dd"/"mm"/"yyyy, hh:nn',Value)
  else if Active='nl' then Result:=FormatDateTime('dd"-"mm"-"yyyy, hh:nn',Value)
  else Result:=FormatDateTime('dd"."mm"."yyyy, hh:nn',Value);
end;
class function TLanguageSettings.Json:string;
var O:TJSONObject;L:string;
begin
  L:=Language;O:=TJSONObject.Create.AddPair('selected',Selected).AddPair('language',L).AddPair('activeLanguage',Active)
    .AddPair('restartRequired',TJSONBool.Create(L<>Active));try Result:=O.ToJSON;finally O.Free;end;
end;
initialization
  Lock:=TObject.Create;
  try Active:=TLanguageSettings.Language;except Active:='de';end;
finalization
  Lock.Free;
end.
