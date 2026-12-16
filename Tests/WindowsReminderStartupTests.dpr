program WindowsReminderStartupTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,Winapi.Windows,Winapi.ShlObj,Winapi.KnownFolders,Winapi.ActiveX,Winapi.WinRT,System.Win.WinRT,System.Win.ComObj,uWindowsReminderActions;
var Name,AppID,FileName:string;Path:PWideChar;Notifier:TWindowsReminderActions;
begin
 try
  OleCheck(RoInitialize(RO_INIT_SINGLETHREADED));
  Name:='MailNotes Startup Test '+TGUID.NewGuid.ToString;AppID:='de.mailnotes.startup-test';Path:=nil;
  OleCheck(SHGetKnownFolderPath(FOLDERID_Programs,0,0,Path));try FileName:=TPath.Combine(string(Path),Name+'.lnk');finally CoTaskMemFree(Path);end;
  try
   for var I:=1 to 3 do begin
    WriteLn('Startup ',I);Notifier:=TWindowsReminderActions.Create(AppID,Name);Notifier.Free;
   end;
   WriteLn('PASS Windows reminder initialization three times without sending any notification');
  finally if TFile.Exists(FileName) then TFile.Delete(FileName);RoUninitialize;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
