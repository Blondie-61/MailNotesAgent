unit uStickyPolicy;
interface
uses System.SysUtils,System.JSON;
const StickyMinWidth=260;StickyMinHeight=120;
type
  TStickyDropPosition = record
    X,Y,WorkX,WorkY,WorkWidth,WorkHeight:Integer;
  end;
  TStickyReminder = record ID,DueUTC,Title:string;end;
  TStickyPolicy = class
  public
    class function NormalizeUTC(const Value:string):string;static;
    class function NormalizeContext(Value:TJSONObject):TJSONObject;static;
    class function Matches(Rule:TJSONObject;const ActiveApp,ActiveTitle:string;Windows:TJSONArray;TitleAccess:Boolean;const ActivePath:string='';const ActiveWindowID:string=''):Boolean;static;
    class function ParseSnooze(const Raw:string):TArray<Integer>;static;
    class function SnoozeMinutes:TArray<Integer>;static;
  end;
implementation
uses uAgentText, System.DateUtils,System.IniFiles,System.Generics.Collections,uAppPaths;
class function TStickyPolicy.NormalizeUTC(const Value:string):string;
var D:TDateTime;
begin
  if Value='' then Exit('');
  if not Value.EndsWith('Z') or not TryISO8601ToDate(Value,D,True) or (D<EncodeDate(2000,1,1)) or (D>=EncodeDate(2200,1,1)) then
    raise Exception.Create(RSStickyPolicyBitteEinGueltigesDatumMitUhrzeit);
  Result:=DateToISO8601(D,True);
end;
class function TStickyPolicy.NormalizeContext(Value:TJSONObject):TJSONObject;
var Enabled,Foreground:Boolean;AppID,AppName,Title,Path,WindowID,Mode:string;Targets,Normalized:TJSONArray;
  procedure Validate(const S:string;Max:Integer);
  begin
    if Length(S)>Max then raise Exception.Create(RSStickyPolicyDieFensterzuordnungIstZuLang);
    for var C in S do if Ord(C)<32 then raise Exception.Create(RSStickyPolicyUngueltigeZeichenInDerFensterzuordnung);
  end;
begin
  if Value=nil then raise Exception.Create(RSStickyPolicyKontextFehlt);
  Enabled:=Value.GetValue<Boolean>('enabled',False);Foreground:=Value.GetValue<Boolean>('foregroundOnly',True);
  Result:=TJSONObject.Create.AddPair('enabled',TJSONBool.Create(Enabled)).AddPair('foregroundOnly',TJSONBool.Create(Foreground));
  try
    Targets:=Value.GetValue<TJSONArray>('targets',nil);
    if Targets<>nil then begin
      if Targets.Count>32 then raise Exception.Create(RSStickyPolicyBitteHoechstens32FensterAuswaehlen);
      if Enabled and (Targets.Count=0) then raise Exception.Create(RSStickyPolicyBitteMindestensEinFensterAuswaehlen);
      Normalized:=TJSONArray.Create;Result.AddPair('targets',Normalized);
      for var Target in Targets do begin
        if not (Target is TJSONObject) then raise Exception.Create(RSStickyPolicyUngueltigeFensterzuordnung);
        AppID:=Trim(Target.GetValue<string>('appId',''));AppName:=Trim(Target.GetValue<string>('appName',''));
        Title:=Target.GetValue<string>('title','');Path:=Target.GetValue<string>('path','');WindowID:=Target.GetValue<string>('windowId','');
        Mode:=Target.GetValue<string>('titleMatch','exact');
        Validate(AppID,4096);Validate(AppName,256);Validate(Title,2048);Validate(Path,8192);Validate(WindowID,256);
        if (Mode<>'exact') and (Mode<>'contains') then raise Exception.Create(RSStickyPolicyUngueltigerTitelvergleich);
        if (AppID='') and ((Mode<>'contains') or (Title='')) then raise Exception.Create(RSStickyPolicyDieAppZurFensterzuordnungFehlt);
        if (Path='') and (Title='') and (WindowID='') and not (Foreground and (Mode='contains') and (AppID<>'')) then
          raise Exception.Create(RSStickyPolicyDasFensterKannNichtWiedererkanntWerden);
        Normalized.AddElement(TJSONObject.Create.AddPair('appId',AppID).AddPair('appName',AppName).AddPair('title',Title)
          .AddPair('path',Path).AddPair('windowId',WindowID).AddPair('titleMatch',Mode));
      end;
    end else begin
      // Existing manually entered app/title rules retain their original semantics.
      AppID:=Trim(Value.GetValue<string>('appId',''));AppName:=Trim(Value.GetValue<string>('appName',''));Title:=Trim(Value.GetValue<string>('titleContains',''));
      Validate(AppID,4096);Validate(AppName,256);Validate(Title,512);
      if Enabled and (AppID='') and (Title='') then raise Exception.Create(RSStickyPolicyBitteEineAppOderEinenFenstertitel);
      if Enabled and not Foreground and (Title='') then raise Exception.Create(RSStickyPolicyFuerHintergrundfensterBitteEinenFenstertitelAngeben);
      Result.AddPair('appId',AppID).AddPair('appName',AppName).AddPair('titleContains',Title);
    end;
  except Result.Free;raise;end;
end;
class function TStickyPolicy.Matches(Rule:TJSONObject;const ActiveApp,ActiveTitle:string;Windows:TJSONArray;TitleAccess:Boolean;const ActivePath,ActiveWindowID:string):Boolean;
var AppID,Title:string;Targets:TJSONArray;Foreground:Boolean;
  function SamePath(const A,B:string):Boolean;
  var Left,Right:string;
  begin
    Left:=A;Right:=B;
{$IFDEF MSWINDOWS}
    Left:=Left.Replace('/','\');Right:=Right.Replace('/','\');
    while (Length(Left)>3) and Left.EndsWith('\') do Delete(Left,Length(Left),1);
    while (Length(Right)>3) and Right.EndsWith('\') do Delete(Right,Length(Right),1);
    Result:=SameText(Left,Right);
{$ELSE}
    while (Length(Left)>1) and Left.EndsWith('/') do Delete(Left,Length(Left),1);
    while (Length(Right)>1) and Right.EndsWith('/') do Delete(Right,Length(Right),1);
    Result:=Left=Right;
{$ENDIF}
  end;
  function FitsTarget(Target:TJSONValue;const App,Caption,Path,WindowID:string):Boolean;
  var Wanted,Mode:string;
  begin
    Result:=False;Wanted:=Target.GetValue<string>('appId','');
    if (App='') or ((Wanted<>'') and not SameText(Wanted,App)) then Exit;
    Wanted:=Target.GetValue<string>('path','');
    if Wanted<>'' then Exit(TitleAccess and (Path<>'') and SamePath(Wanted,Path));
    Wanted:=Target.GetValue<string>('title','');Mode:=Target.GetValue<string>('titleMatch','exact');
    if Wanted<>'' then begin
      if not TitleAccess then Exit;
      if Mode='contains' then Exit(Caption.ToLower.Contains(Wanted.ToLower));
      Exit(Caption=Wanted);
    end;
    Wanted:=Target.GetValue<string>('windowId','');
    if Wanted<>'' then Exit(TitleAccess and (WindowID=Wanted));
    Result:=Foreground and (Mode='contains') and (Target.GetValue<string>('appId','')<>'');
  end;
  function Fits(const App,Caption:string):Boolean;
  begin Result:=((AppID='') or SameText(AppID,App)) and ((Title='') or (TitleAccess and Caption.ToLower.Contains(Title.ToLower)));end;
begin
  if (Rule=nil) or not Rule.GetValue<Boolean>('enabled',False) then Exit(True);
  Foreground:=Rule.GetValue<Boolean>('foregroundOnly',True);Targets:=Rule.GetValue<TJSONArray>('targets',nil);
  if Targets<>nil then begin
    for var Target in Targets do begin
      if Foreground then begin if FitsTarget(Target,ActiveApp,ActiveTitle,ActivePath,ActiveWindowID) then Exit(True);end
      else if TitleAccess and (Windows<>nil) then for var W in Windows do
        if FitsTarget(Target,W.GetValue<string>('appId',''),W.GetValue<string>('title',''),W.GetValue<string>('path',''),W.GetValue<string>('windowId','')) then Exit(True);
    end;
    Exit(False);
  end;
  AppID:=Rule.GetValue<string>('appId','');Title:=Rule.GetValue<string>('titleContains','');
  if (AppID='') and (Title='') then Exit(False);
  if Foreground then Exit((ActiveApp<>'') and Fits(ActiveApp,ActiveTitle));
  Result:=False;if (Title='') or not TitleAccess or (Windows=nil) then Exit;
  for var W in Windows do if Fits(W.GetValue<string>('appId',''),W.GetValue<string>('title','')) then Exit(True);
end;
class function TStickyPolicy.ParseSnooze(const Raw:string):TArray<Integer>;
const Defaults='5,15,30,60,120,300,480,1440';
var Values:TList<Integer>;N:Integer;
begin
  Values:=TList<Integer>.Create;try
    for var S in Raw.Split([',',';',' '],TStringSplitOptions.ExcludeEmpty) do
      if TryStrToInt(S,N) and (N>=1) and (N<=10080) and not Values.Contains(N) and (Values.Count<24) then Values.Add(N);
    if Values.Count=0 then for var S in Defaults.Split([',']) do Values.Add(StrToInt(S));
    Result:=Values.ToArray;
  finally Values.Free;end;
end;
class function TStickyPolicy.SnoozeMinutes:TArray<Integer>;
const Defaults='5,15,30,60,120,300,480,1440';
var Ini:TIniFile;Raw:string;
begin
  Ini:=TIniFile.Create(TAppPaths.ConfigFile);
  try
    Raw:=Ini.ReadString('DesktopNotes','SnoozeMinutes',Defaults);
    if not Ini.ValueExists('DesktopNotes','SnoozeMinutes') then begin Ini.WriteString('DesktopNotes','SnoozeMinutes',Defaults);Ini.UpdateFile;end;
    Result:=ParseSnooze(Raw);
  finally Ini.Free;end;
end;
end.
