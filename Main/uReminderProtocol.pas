unit uReminderProtocol;
interface
uses System.SysUtils,uReminderTargets;
type
 TReminderProtocol=class sealed
 public
  class function URL(const Targets:TReminderTargets):string;static;
  class function ParseURL(const Value:string;out Targets:TReminderTargets):Boolean;static;
  class procedure Enqueue(const Targets:TReminderTargets);static;
  class function TakePending(out Targets:TReminderTargets):Boolean;static;
  class function AcceptCommandLine:Boolean;static;
{$IFDEF MSWINDOWS}class procedure RegisterHandler;static;{$ENDIF}
 end;
implementation
uses System.JSON,System.IOUtils,System.NetEncoding,System.DateUtils,uAppPaths,uDiagnostics,uAgentText
{$IFDEF MSWINDOWS},System.Win.Registry,Winapi.Windows{$ENDIF};
const Prefix='mailnotes-agent:reminder/';
class function TReminderProtocol.URL(const Targets:TReminderTargets):string;
var A:TJSONArray;
begin
 A:=TJSONArray.Create;
 try for var Target in Targets do A.AddElement(TJSONObject.ParseJSONValue(Target.Encode));Result:=Prefix+TNetEncoding.URL.Encode(A.ToJSON);
 finally A.Free;end;
end;
class function TReminderProtocol.ParseURL(const Value:string;out Targets:TReminderTargets):Boolean;
var V:TJSONValue;Target:TReminderTarget;
begin
 Result:=False;Targets:=nil;
 if (Length(Value)>16384) or not Value.StartsWith(Prefix) then Exit;
 V:=nil;
 try
  try
   V:=TJSONObject.ParseJSONValue(TNetEncoding.URL.Decode(Value.Substring(Length(Prefix))));
   if not (V is TJSONArray) or (TJSONArray(V).Count=0) or (TJSONArray(V).Count>16) then Exit;
   for var Item in TJSONArray(V) do begin
    if not TReminderTarget.Decode(Item.ToJSON,Target) then begin Targets:=nil;Exit;end;
    Targets:=Targets+[Target];
   end;
   Result:=True;
  except Targets:=nil;Result:=False;end;
 finally V.Free;end;
end;
class procedure TReminderProtocol.Enqueue(const Targets:TReminderTargets);
var Root,FileName,Temp,Value:string;Checked:TReminderTargets;
begin
 Value:=URL(Targets);if not ParseURL(Value,Checked) then raise EArgumentException.Create(AgentText('Ungültiger Benachrichtigungsaufruf.'));
 Root:=TPath.Combine(TAppPaths.DataDirectory,'NotificationActions');TDirectory.CreateDirectory(Root);
 FileName:=TPath.Combine(Root,TGUID.NewGuid.ToString+'.json');Temp:=FileName+'.pending';
 try TFile.WriteAllText(Temp,Value,TEncoding.UTF8);TFile.Move(Temp,FileName);
 finally if TFile.Exists(Temp) then TFile.Delete(Temp);end;
end;
class function TReminderProtocol.TakePending(out Targets:TReminderTargets):Boolean;
var Root,Value:string;
begin
 Result:=False;Targets:=nil;Root:=TPath.Combine(TAppPaths.DataDirectory,'NotificationActions');if not TDirectory.Exists(Root) then Exit;
 for var FileName in TDirectory.GetFiles(Root,'*.json') do begin
  try
   if (TFile.GetSize(FileName)>65536) or (TFile.GetLastWriteTimeUtc(FileName)<TTimeZone.Local.ToUniversalTime(Now)-1) then begin TFile.Delete(FileName);Continue;end;
   Value:=TFile.ReadAllText(FileName,TEncoding.UTF8);TFile.Delete(FileName);
   if ParseURL(Value,Targets) then Exit(True);
  except on E:Exception do TMNDiagnostics.Error('NotificationLaunch',E.Message);end;
 end;
end;
class function TReminderProtocol.AcceptCommandLine:Boolean;
var Targets:TReminderTargets;
begin
 Result:=SameText(ParamStr(1),'--notification');if not Result then Exit;
 if (ParamCount<>2) or not ParseURL(ParamStr(2),Targets) then raise EArgumentException.Create(AgentText('Ungültiger Benachrichtigungsaufruf.'));
 Enqueue(Targets);
end;
{$IFDEF MSWINDOWS}
class procedure TReminderProtocol.RegisterHandler;
var R:TRegistry;
begin
 R:=TRegistry.Create(KEY_WRITE);
 try
  R.RootKey:=HKEY_CURRENT_USER;
  if not R.OpenKey('Software\Classes\mailnotes-agent',True) then RaiseLastOSError;
  R.WriteString('','URL:MailNotes');R.WriteString('URL Protocol','');R.CloseKey;
  if not R.OpenKey('Software\Classes\mailnotes-agent\shell\open\command',True) then RaiseLastOSError;
  R.WriteString('','"'+ParamStr(0)+'" --notification "%1"');
 finally R.Free;end;
end;
{$ENDIF}
end.
