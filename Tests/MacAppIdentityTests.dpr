program MacAppIdentityTests;
{$APPTYPE CONSOLE}
uses System.SysUtils, Macapi.AppKit, Macapi.Foundation, Macapi.Helpers, uMacAppIdentity;
var Details,FirstID,SecondID:string;Loaded:Boolean;Image:NSImage;Notification:NSUserNotification;
begin
  try
    Loaded:=TMacAppIdentity.Initialize(False,Details);
    if FindCmdLineSwitch('expect-missing',True) then begin
      if Loaded or (Pos('fehlt',Details)=0) then raise Exception.Create('missing app icon not detected');
      WriteLn('PASS missing app icon detected without changing registration');
    end else begin
      if not Loaded then raise Exception.Create(Details);
      Image:=TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).applicationIconImage;
      if (Image=nil) or (Image.size.width<=0) or (Image.size.height<=0) then raise Exception.Create('application icon not installed');
      Notification:=TNSUserNotification.Create;
      try
        TMacAppIdentity.IdentifyNotification(Notification);
        FirstID:=NSStrToStr(TNSString.Wrap(Notification.valueForKey(StrToNSStr('identifier'))));
        TMacAppIdentity.IdentifyNotification(Notification);
        SecondID:=NSStrToStr(TNSString.Wrap(Notification.valueForKey(StrToNSStr('identifier'))));
        if (Pos('mailnotes-reminder-',FirstID)<>1) or (FirstID=SecondID) then raise Exception.Create('notification identifier not assigned uniquely');
      finally Notification.release;end;
      WriteLn('PASS app icon loaded into NSApplication and unique notification identifiers; no notification sent and no database touched');
    end;
  except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
