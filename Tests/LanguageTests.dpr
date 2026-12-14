program LanguageTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.JSON,System.IniFiles,uLanguageSettings,uAgentText,uAppPaths;
procedure Check(Value:Boolean;const Message:string);begin if not Value then raise Exception.Create(Message);end;
begin
  try
    Check(TLanguageSettings.Resolve('auto','en-US')='en','English system language');
    Check(TLanguageSettings.Resolve('auto','nl-BE')='nl','Dutch regional system language');
    Check(TLanguageSettings.Resolve('auto','fr-FR')='de','German fallback for unsupported system language');
    Check(TLanguageSettings.Resolve('de','en-US')='de','Explicit language overrides system');
    Check(TLanguageSettings.Resolve('nl','de-DE')='nl','Explicit Dutch');
    var Expected:=ParamStr(1);Check(TLanguageSettings.ActiveLanguage=Expected,'Startup language loaded before native texts');
    if Expected='en' then Check(RSCancel='Cancel','Native English text')
    else if Expected='nl' then Check(RSCancel='Annuleren','Native Dutch text')
    else Check(RSCancel='Abbrechen','Native German text');
    var Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Check(Ini.ReadString('Test','Keep','')='unchanged','Existing configuration present');finally Ini.Free;end;
    var Before:=TLanguageSettings.Selected;var Rejected:=False;
    try TLanguageSettings.SetLanguage('fr');except on E:EArgumentException do Rejected:=True;end;
    Check(Rejected and (TLanguageSettings.Selected=Before),'Reject invalid values without writing');
    TLanguageSettings.SetLanguage('nl');Check(TLanguageSettings.Selected='nl','Persist selected language');
    Ini:=TIniFile.Create(TAppPaths.ConfigFile);try Check(Ini.ReadString('Test','Keep','')='unchanged','Preserve other settings');finally Ini.Free;end;
    Check(TLanguageSettings.ActiveLanguage=Expected,'Do not mutate native labels in running process');
    Check(AgentText('File, title or user text not in catalog')='File, title or user text not in catalog','Fallback preserves unknown/user text');
    WriteLn('PASS language ',Expected,': system detection, fallback, native text, persistence, invalid values and unchanged settings');
  except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
