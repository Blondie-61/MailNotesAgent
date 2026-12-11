program StickyContextProbe;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,uStickyContext;
var Monitor:TStickyContextMonitor;State:TJSONObject;Deadline:UInt64;Count:Integer;
begin
 try
  Monitor:=TStickyContextMonitor.Create;
  try
   Monitor.RequestInventory;Monitor.Start;Deadline:=TThread.GetTickCount64+10000;Count:=0;
   repeat
    Sleep(200);State:=Monitor.Snapshot;
    try
     if State.GetValue<Boolean>('windowsReady',False) then begin
      Inc(Count);TFile.WriteAllText(ParamStr(1),State.ToJSON,TEncoding.UTF8);
     end;
    finally State.Free;end;
   until (Count>=5) or (TThread.GetTickCount64>Deadline);
   if Count=0 then raise Exception.Create('No fresh window inventory available');
   WriteLn('PASS actual OS window inventory');
  finally Monitor.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
