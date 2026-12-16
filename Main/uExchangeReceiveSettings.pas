unit uExchangeReceiveSettings;
interface
type TExchangeReceiveSettings = class sealed
private
  class var FLock: TObject;
public
  class constructor Create;
  class destructor Destroy;
  class function Enabled: Boolean; static;
  class function Json: string; static;
  class procedure SetEnabled(const Value: Boolean); static;
end;
implementation
uses System.SysUtils, System.IniFiles, uAppPaths;
class constructor TExchangeReceiveSettings.Create;
begin FLock := TObject.Create;end;
class destructor TExchangeReceiveSettings.Destroy;
begin FLock.Free;end;
class function TExchangeReceiveSettings.Enabled: Boolean;
var Ini:TIniFile;
begin
  TMonitor.Enter(FLock);
  try
    Ini:=TIniFile.Create(TAppPaths.ConfigFile);
    try Result:=Ini.ReadBool('Exchange','ShowReceivedOnDesktop',False);finally Ini.Free;end;
  finally TMonitor.Exit(FLock);end;
end;
class function TExchangeReceiveSettings.Json: string;
begin Result:='{"enabled":'+LowerCase(BoolToStr(Enabled,True))+'}';end;
class procedure TExchangeReceiveSettings.SetEnabled(const Value: Boolean);
var Ini:TIniFile;
begin
  TMonitor.Enter(FLock);
  try
    Ini:=TIniFile.Create(TAppPaths.ConfigFile);
    try Ini.WriteBool('Exchange','ShowReceivedOnDesktop',Value);Ini.UpdateFile;finally Ini.Free;end;
  finally TMonitor.Exit(FLock);end;
end;
end.
