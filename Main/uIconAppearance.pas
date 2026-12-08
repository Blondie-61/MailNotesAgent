unit uIconAppearance;

interface

type
  TIconAppearance = class sealed
  private
    class var FLock: TObject;
    class var FUpdateAvailable: Boolean;
  public
    class constructor Create;
    class destructor Destroy;
    class function Style: string; static;
    class function Json: string; static;
{$IF Defined(MSWINDOWS)}
    class function UseLightInk: Boolean; static;
    class function WindowsResourceName(const IconStyle: string; const IsUpdate, LightInk: Boolean): string; static;
{$ENDIF}
    class procedure SetUpdateAvailable(const Value: Boolean); static;
    class procedure SetStyle(const Value: string); static;
  end;

implementation

uses System.SysUtils, System.IniFiles, uAppPaths
{$IF Defined(MSWINDOWS)}
  , Winapi.Windows, System.Win.Registry
{$ENDIF}
  ;

class constructor TIconAppearance.Create;
begin FLock := TObject.Create; end;
class destructor TIconAppearance.Destroy;
begin FLock.Free; end;

class function TIconAppearance.Style: string;
var Ini: TIniFile;
begin
  TMonitor.Enter(FLock);
  try
    Ini := TIniFile.Create(TAppPaths.ConfigFile);
    try Result := LowerCase(Trim(Ini.ReadString('Appearance', 'IconStyle', 'monochrome')));
    finally Ini.Free; end;
    if Result <> 'color' then Result := 'monochrome';
  finally TMonitor.Exit(FLock); end;
end;

class function TIconAppearance.Json: string;
var CurrentStyle: string;
begin
  CurrentStyle := Style;
  TMonitor.Enter(FLock);
  try Result := '{"iconStyle":"' + CurrentStyle + '","updateAvailable":' + LowerCase(BoolToStr(FUpdateAvailable, True)) + '}';
  finally TMonitor.Exit(FLock); end;
end;

class procedure TIconAppearance.SetUpdateAvailable(const Value: Boolean);
begin
  TMonitor.Enter(FLock);
  try FUpdateAvailable := Value;
  finally TMonitor.Exit(FLock); end;
end;

{$IF Defined(MSWINDOWS)}
class function TIconAppearance.WindowsResourceName(const IconStyle: string; const IsUpdate, LightInk: Boolean): string;
begin
  if IconStyle = 'color' then
  begin
    if IsUpdate then Exit('MN_UPDATE_COLOR') else Exit('MN_BASE_COLOR');
  end;
  if IsUpdate then Result := 'MN_UPDATE_MONO' else Result := 'MN_BASE_MONO';
  if LightInk then Result := Result + '_LIGHT';
end;

class function TIconAppearance.UseLightInk: Boolean;
var Registry: TRegistry;
begin
  Result := False;
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.OpenKeyReadOnly('Software\Microsoft\Windows\CurrentVersion\Themes\Personalize') and
       Registry.ValueExists('SystemUsesLightTheme') then
      Result := Registry.ReadInteger('SystemUsesLightTheme') = 0;
  finally Registry.Free;end;
end;
{$ENDIF}

class procedure TIconAppearance.SetStyle(const Value: string);
var Ini: TIniFile;
begin
  if (Value <> 'monochrome') and (Value <> 'color') then
    raise EArgumentException.Create('invalid_icon_style');
  TMonitor.Enter(FLock);
  try
    Ini := TIniFile.Create(TAppPaths.ConfigFile);
    try Ini.WriteString('Appearance', 'IconStyle', Value);Ini.UpdateFile;
    finally Ini.Free; end;
  finally TMonitor.Exit(FLock); end;
end;
end.
