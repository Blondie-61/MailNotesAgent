unit uMacAppIdentity;

interface

{$IF Defined(MACOS)}
uses Macapi.Foundation;
{$ENDIF}

type
  TMacAppIdentity = class sealed
  public
{$IF Defined(MACOS)}
    class procedure IdentifyNotification(const Notification: NSUserNotification); static;
{$ENDIF}
    class function Initialize(const RegisterWithSystem: Boolean;
      out Details: string): Boolean; static;
  end;

implementation

uses System.SysUtils, System.IOUtils
{$IF Defined(MACOS)}
  , Macapi.AppKit, Macapi.ObjectiveC, Macapi.Helpers
{$ENDIF}
  ;

{$IF Defined(MACOS)}
type
  // Public identifier property is absent from the bundled Delphi headers.
  IMNIdentifiedNotification = interface(NSUserNotification)
    ['{9E3D0C59-2598-455C-BBC7-793BA768BD8E}']
    procedure setIdentifier(Value: NSString); cdecl;
  end;
  TMNIdentifiedNotification = class(TOCGenericImport<NSUserNotificationClass, IMNIdentifiedNotification>);

class procedure TMacAppIdentity.IdentifyNotification(const Notification:NSUserNotification);
begin
  TMNIdentifiedNotification.Wrap((Notification as ILocalObject).GetObjectID).setIdentifier(
    StrToNSStr('mailnotes-reminder-' + TGUID.NewGuid.ToString));
end;

function MNRegisterApplication(URL: Pointer; Update: Boolean): Integer; cdecl;
  external '/System/Library/Frameworks/CoreServices.framework/CoreServices'
  name 'LSRegisterURL';
{$ENDIF}

class function TMacAppIdentity.Initialize(const RegisterWithSystem: Boolean;
  out Details: string): Boolean;
{$IF Defined(MACOS)}
var
  Bundle: NSBundle;
  Image: NSImage;
  IconPath, IconName: string;
  Value: Pointer;
  Status: Integer;
{$ENDIF}
begin
  Result := True;
  Details := '';
{$IF Defined(MACOS)}
  // Called on the main thread, before reminders can be delivered. A
  // console-style AppKit application must also establish its app icon,
  // independently of the monochrome status-item image.
  Bundle := TNSBundle.Wrap(TNSBundle.OCClass.mainBundle);
  Value := Bundle.objectForInfoDictionaryKey(StrToNSStr('CFBundleIconFile'));
  if Value = nil then
  begin
    Details := 'CFBundleIconFile fehlt.';
    Exit(False);
  end;
  IconName := NSStrToStr(TNSString.Wrap(Value));
  if TPath.GetExtension(IconName) = '' then IconName := IconName + '.icns';
  IconPath := TPath.Combine(NSStrToStr(Bundle.resourcePath), IconName);
  if not TFile.Exists(IconPath) then
  begin
    Details := 'App-Icon fehlt: ' + IconPath;
    Exit(False);
  end;
  Image := TNSImage.Wrap(TNSImage.Alloc.initWithContentsOfFile(StrToNSStr(IconPath)));
  if Image = nil then
  begin
    Details := 'App-Icon nicht lesbar: ' + IconPath;
    Exit(False);
  end;
  try
    TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).setApplicationIconImage(Image);
  finally Image.release;end;
  Details := 'App-Icon geladen: ' + IconPath;
  if RegisterWithSystem then
  begin
    Status := MNRegisterApplication((Bundle.bundleURL as ILocalObject).GetObjectID, True);
    Details := Details + '; LaunchServices=' + Status.ToString;
    Result := Status = 0;
  end;
{$ENDIF}
end;
end.
