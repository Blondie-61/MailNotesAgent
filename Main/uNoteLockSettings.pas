unit uNoteLockSettings;
interface
type TNoteLockSettings = class sealed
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
class constructor TNoteLockSettings.Create;
begin FLock := TObject.Create;end;
class destructor TNoteLockSettings.Destroy;
begin FLock.Free;end;
class function TNoteLockSettings.Enabled: Boolean;
var Ini:TIniFile;
begin
  TMonitor.Enter(FLock);
  try
    Ini:=TIniFile.Create(TAppPaths.ConfigFile);
    try Result:=Ini.ReadBool('Notes','AutoLockAfterEdit',False);finally Ini.Free;end;
  finally TMonitor.Exit(FLock);end;
end;
class function TNoteLockSettings.Json: string;
begin Result:='{"enabled":'+LowerCase(BoolToStr(Enabled,True))+'}';end;
class procedure TNoteLockSettings.SetEnabled(const Value: Boolean);
var Ini:TIniFile;
begin
  TMonitor.Enter(FLock);
  try
    Ini:=TIniFile.Create(TAppPaths.ConfigFile);
    try Ini.WriteBool('Notes','AutoLockAfterEdit',Value);Ini.UpdateFile;finally Ini.Free;end;
  finally TMonitor.Exit(FLock);end;
end;
end.
