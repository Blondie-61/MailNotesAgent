program IconAppearanceTests;
{$APPTYPE CONSOLE}
{$IF Defined(MSWINDOWS)}
{$R '..\Resources\Windows\MailNotesIcons.res'}
{$ENDIF}
uses System.SysUtils, System.IOUtils, System.IniFiles, uAppPaths, uIconAppearance
{$IF Defined(MSWINDOWS)}
  , Winapi.Windows
{$ELSEIF Defined(MACOS)}
  , Posix.Stdlib, Macapi.AppKit, Macapi.CocoaTypes, Macapi.Helpers, Macapi.Foundation
{$ENDIF}
  ;
procedure Check(Value: Boolean; const Message: string);
begin if not Value then raise Exception.Create(Message);end;
var Root, Assets, Style: string; Ini: TIniFile;
{$IF Defined(MSWINDOWS)} var Icon: HICON; {$ELSE} var Image: NSImage; {$ENDIF}
begin
  try
    Root := TPath.Combine(TPath.GetTempPath, 'MailNotesAppearance-' + TGUID.NewGuid.ToString);
    TDirectory.CreateDirectory(TPath.Combine(Root, 'MailNotes'));
{$IF Defined(MSWINDOWS)}
    SetEnvironmentVariable('LOCALAPPDATA', PChar(Root));
    SetEnvironmentVariable('MAILNOTES_TEST_ROOT', PChar(Root));
{$ELSE}
    setenv('MAILNOTES_TEST_ROOT', PAnsiChar(UTF8String(Root)), 1);
{$ENDIF}
    Check(TAppPaths.ConfigFile.StartsWith(Root + PathDelim), 'Isolated INI');
    Check(TIconAppearance.Style = 'monochrome', 'Default monochrome');
    TIconAppearance.SetStyle('color');Check(TIconAppearance.Style = 'color', 'Color persisted');
    var Rejected := False;
    try TIconAppearance.SetStyle('invalid');except on E: EArgumentException do Rejected := True;end;
    Check(Rejected and (TIconAppearance.Style = 'color'), 'Invalid choice never overwrites INI');
    Ini := TIniFile.Create(TAppPaths.ConfigFile);
    try Ini.WriteString('Appearance', 'IconStyle', 'invalid');Ini.UpdateFile;finally Ini.Free;end;
    Check(TIconAppearance.Style = 'monochrome', 'Invalid INI safely defaults to monochrome');
    TIconAppearance.SetStyle('monochrome');Check(TIconAppearance.Style = 'monochrome', 'Switch back persisted');
    Assets := ParamStr(1);
    for var Index := 0 to 1 do
    begin
      if Index = 0 then Style := 'monochrome' else Style := 'color';
{$IF Defined(MSWINDOWS)}
      if Style = 'monochrome' then
        Icon := LoadImage(HInstance, 'MN_BASE_MONO', IMAGE_ICON, 16, 16, LR_DEFAULTCOLOR)
      else Icon := LoadImage(HInstance, 'MN_BASE_COLOR', IMAGE_ICON, 16, 16, LR_DEFAULTCOLOR);
      Check(Icon <> 0, 'Embedded icon loads: ' + Style);DestroyIcon(Icon);
{$ELSE}
      Image := TNSImage.Wrap(TNSImage.Alloc.initWithContentsOfFile(StrToNSStr(TPath.Combine(Assets, 'MailNotes-' + Style + '.icns'))));
      Check(Image <> nil, 'ICNS loads: ' + Style);
      try
        Image.setSize(NSMakeSize(18,18));Image.setTemplate(Style = 'monochrome');
        Check(Image.isTemplate = (Style = 'monochrome'), 'Correct template mode: ' + Style);
      finally Image.release;end;
{$ENDIF}
    end;
{$IF Defined(MSWINDOWS)}
    Icon := LoadImage(HInstance, 'MN_BASE_MONO_LIGHT', IMAGE_ICON, 16, 16, LR_DEFAULTCOLOR);
    Check(Icon <> 0, 'White template variant loads');DestroyIcon(Icon);
{$ENDIF}
{$IF Defined(MACOS)}
    Image := TNSImage.Wrap(TNSImage.Alloc.initWithContentsOfFile(StrToNSStr(TPath.Combine(Assets, 'MailNotes-monochrome-menu.icns'))));
    Check(Image <> nil, 'Outline menu icon loads');
    try Image.setSize(NSMakeSize(22,22));Image.setTemplate(True);Check(Image.isTemplate, 'Outline is template');finally Image.release;end;
{$ENDIF}
{$IF Defined(MSWINDOWS)}
    for var Choice := 0 to 1 do
      for var Updated := 0 to 1 do
        for var Light := 0 to 1 do
        begin
          if Choice = 0 then Style := 'monochrome' else Style := 'color';
          var Resource := TIconAppearance.WindowsResourceName(Style, Updated = 1, Light = 1);
          Check(Resource.Contains('UPDATE') = (Updated = 1), 'Update icon resource mapping');
          Check(Resource.Contains('LIGHT') = ((Choice = 0) and (Light = 1)), 'Theme resource mapping');
          Icon := LoadImage(HInstance, PChar(Resource), IMAGE_ICON, 16, 16, LR_DEFAULTCOLOR);
          Check(Icon <> 0, 'Mapped resource loads: ' + Resource);DestroyIcon(Icon);
        end;
{$ENDIF}
    Writeln('PASS icon appearance: isolated INI default/persistence/validation, both native icons and template mode');
  except on E:Exception do begin Writeln(E.ClassName, ': ', E.Message);Halt(1);end;end;
end.
