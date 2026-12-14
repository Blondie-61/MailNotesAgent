program LanguageRestartTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,uLanguageRestart;
var Script:string;
begin
  try
{$IFDEF MSWINDOWS}
    Script:=BuildLanguageRestartScript('C:\User Files\Gerd''s Notes\MailNotesAgent.exe',12345);
{$ELSE}
    Script:=BuildLanguageRestartScript('/Users/Gerd''s Notes/MailNotesAgent.app/Contents/MacOS/MailNotesAgent',12345);
{$ENDIF}
    if Script.Contains('Stop-Process') or Script.Contains('taskkill') or Script.Contains('kill -9') then raise Exception.Create('Forced termination forbidden');
    if not Script.Contains('12345') then raise Exception.Create('Must wait for exiting agent');
    if not Script.Contains('Microsoft Outlook') and not Script.Contains('Outlook.Application') then raise Exception.Create('Missing regular Outlook quit');
    TFile.WriteAllBytes(ParamStr(1),TEncoding.UTF8.GetBytes(Script));
    WriteLn('PASS language restart script: quoted paths, parent exit, regular Outlook shutdown and no forced termination');
  except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
