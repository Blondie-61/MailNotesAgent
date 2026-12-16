program ExchangeImportTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,System.NetEncoding,uExchangeIdentity,uExchangeTransport,uExchangeData,uStickyNotes;
procedure Check(Value:Boolean;const MessageText:string);begin if not Value then raise Exception.Create(MessageText);end;
var Root,Cert,Key,ID,Peer,Recipient,Source,FileID,Hash,Imported,Owned,Before:string;Store,Receiver,Restored:TStickyNotes;P,D:TJSONObject;
begin
 try
  Root:=ParamStr(1);Check(Root<>'','Isolated root required');TDirectory.CreateDirectory(Root);
  WriteLn('identity');EnsureExchangeCertificate(TPath.Combine(Root,'identity'),Cert,Key);Before:=TLanExchangeTransport.CertificatePin(Cert);EnsureExchangeCertificate(TPath.Combine(Root,'identity'),Cert,Key);Check(Before=TLanExchangeTransport.CertificatePin(Cert),'Identity stays stable');
  Store:=TStickyNotes.Create(TPath.Combine(Root,'sender'));Receiver:=TStickyNotes.Create(TPath.Combine(Root,'receiver'));Restored:=TStickyNotes.Create(TPath.Combine(Root,'restored'));
  try
   WriteLn('source');Source:=Store.CreateBlank;Store.SetReminder(Source,'2000-01-01T07:00:00Z','',False);TFile.WriteAllText(TPath.Combine(Root,'document.txt'),'Original document');Store.AddFileLinks(Source,[TPath.Combine(Root,'document.txt')],'Windows');
   D:=Store.Get(Source);try FileID:=D.GetValue<TJSONArray>('fileLinks').Items[0].GetValue<string>('id');finally D.Free;end;
   Peer:=TExchangeData.NewID;Recipient:=TExchangeData.NewID;P:=TExchangeData.MakePackage(Store,Source,Peer,Recipient,[FileID]);
   try
    TExchangeData.ValidatePackage(P);ID:=P.GetValue<string>('id');Hash:=TExchangeData.Digest(TEncoding.UTF8.GetBytes(P.ToJSON));WriteLn('import');Imported:=Receiver.ImportExchange(P,Peer,Hash);Check(Imported=ID,'Deterministic import');Check(Receiver.ImportExchange(P,Peer,Hash)=ID,'Retry reuses durable imported copy');
    D:=Receiver.Get(ID);try Owned:=D.GetValue<TJSONArray>('fileLinks').Items[0].GetValue<string>('path');Check(TFile.ReadAllText(Owned)='Original document','Owned document bytes');Check(D.GetValue<string>('sourceMailId','')='','No sender mail anchor');Check(D.GetValue<string>('reminderUtc','')='2000-01-01T07:00:00.000Z','Reminder instant copied');Check(D.GetValue<string>('reminderNotifiedUtc','')=D.GetValue<string>('reminderUtc'),'Past-due copied reminder is covered by receipt');Check(not D.GetValue<Boolean>('topmost',False),'Pin remains local');Check(not D.GetValue<Boolean>('ghost',False),'Ghost mode remains local');finally D.Free;end;
    Before:=Receiver.BackupFingerprint;TFile.WriteAllText(Owned,'Locally edited document');Check(Before<>Receiver.BackupFingerprint,'Owned document edits trigger backup');
    WriteLn('snapshot');Receiver.ExportSnapshot(TPath.Combine(Root,'snapshot'));TStickyNotes.ValidateSnapshot(TPath.Combine(Root,'snapshot'));Restored.ReplaceSnapshot(TPath.Combine(Root,'snapshot'),procedure begin end);
    D:=Restored.Get(ID);try Owned:=D.GetValue<TJSONArray>('fileLinks').Items[0].GetValue<string>('path');Check(Owned.StartsWith(Restored.Root),'Restored attachment path rebased');Check(TFile.ReadAllText(Owned)='Locally edited document','Edited attachment survives snapshot');finally D.Free;end;
    Receiver.Delete(ID);Check(Receiver.ImportExchange(P,Peer,Hash)=ID,'Deleted received packet remains acknowledged');var Remaining:=Receiver.List;try Check(Remaining.Count=0,'A repeated packet must not resurrect a deleted note');finally Remaining.Free;end;
   finally P.Free;end;
   Store.SetReminder(Source,'2099-12-31T07:00:00Z','',False);P:=TExchangeData.MakePackage(Store,Source,Peer,Recipient,[]);
   try
    ID:=P.GetValue<string>('id');Hash:=TExchangeData.Digest(TEncoding.UTF8.GetBytes(P.ToJSON));Receiver.ImportExchange(P,Peer,Hash);
    D:=Receiver.Get(ID);try Check(D.GetValue<string>('reminderNotifiedUtc','')='','Future imported reminder remains eligible for normal notification');finally D.Free;end;
   finally P.Free;end;
  finally Restored.Free;Receiver.Free;Store.Free;end;
  WriteLn('PASS stable private identity, immutable document import, duplicate recovery, edited document backup and relocated restore');
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
