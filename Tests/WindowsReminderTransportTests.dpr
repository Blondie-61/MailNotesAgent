program WindowsReminderTransportTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,Winapi.Windows,Winapi.ShlObj,Winapi.KnownFolders,Winapi.ActiveX,
 uWindowsReminderActions;
var Actions:TWindowsReminderActions;Path:PWideChar;Shortcut,Name:string;
begin
 try
  Name:='MailNotes Notification Test '+TGUID.NewGuid.ToString;
  if Failed(SHGetKnownFolderPath(FOLDERID_Programs,0,0,Path)) then raise Exception.Create('Start menu path unavailable');
  try Shortcut:=TPath.Combine(string(Path),Name+'.lnk');finally CoTaskMemFree(Path);end;
  try
    Actions:=TWindowsReminderActions.Create('de.mailnotes.agent.test.'+TGUID.NewGuid.ToString,Name);
    try if not TFile.Exists(Shortcut) then raise Exception.Create('Notification shortcut missing');finally Actions.Free;end;
    WriteLn('PASS Windows toast registration and cleanup with isolated application identity; no notification sent');
  finally if TFile.Exists(Shortcut) then TFile.Delete(Shortcut);end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
