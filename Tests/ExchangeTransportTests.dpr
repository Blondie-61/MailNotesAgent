program ExchangeTransportTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,uExchangeIdentity,uExchangeData,uExchangeTransport,uExchangeService,uStickyNotes,OpenSSLAPI;
type
 TLostReply=class(TInterfacedObject,IExchangeTransport)
  Real:IExchangeTransport;Lose:Boolean;
  function Request(const Endpoint,Pin,Credential,Route:string;Body:TJSONObject):TJSONObject;
 end;
function TLostReply.Request(const Endpoint,Pin,Credential,Route:string;Body:TJSONObject):TJSONObject;
begin
 Result:=Real.Request(Endpoint,Pin,Credential,Route,Body);
 if Lose and (Route='/v1/notes') then begin Lose:=False;Result.Free;raise Exception.Create('Simulated lost acknowledgement');end;
end;
procedure Check(Value:Boolean;const MessageText:string);begin if not Value then raise Exception.Create(MessageText);end;
var A,B:TExchangeService;Root,Cert,Key,ACert,AKey,Invite,ID,BID:string;Network:TLostReply;Transport:IExchangeTransport;P,D,State:TJSONObject;Imports,Arrivals:Integer;Failed:Boolean;
function Import(Package:TJSONObject;const Peer,Hash:string):string;
begin Inc(Imports);Result:=Package.GetValue<string>('id');TFile.WriteAllText(TPath.Combine(Root,Result+'.note'),Package.GetValue<string>('content'));end;
function PackageValue:TJSONObject;
begin Result:=TJSONObject.Create.AddPair('format','mailnotes-note').AddPair('version',TJSONNumber.Create(1)).AddPair('id',TExchangeData.NewID).AddPair('sender',A.DeviceID).AddPair('recipient',BID).AddPair('title','Private test').AddPair('content','Original note').AddPair('links','').AddPair('color','white').AddPair('images',TJSONArray.Create).AddPair('documents',TJSONArray.Create);end;
procedure ReadyAgain;
begin D:=A.Data.Load('outbox',ID);try TStickyNotes.SetValue(D,'nextUtc',TJSONString.Create(''));A.Data.Save('outbox',ID,D);finally D.Free;end;end;
begin
 try
  Root:=ParamStr(1);Cert:=ParamStr(2);Key:=ParamStr(3);Check(Root<>'','Isolated root required');TDirectory.CreateDirectory(Root);GetIOpenSSLDDL.SetOpenSSLPath(ExtractFilePath(ParamStr(0)));
  EnsureExchangeCertificate(TPath.Combine(Root,'certA'),ACert,AKey);EnsureExchangeCertificate(TPath.Combine(Root,'certB'),Cert,Key);Check(TLanExchangeTransport.CertificatePin(ACert)<>TLanExchangeTransport.CertificatePin(Cert),'Each device has its own identity');
  Network:=TLostReply.Create;Network.Real:=TLanExchangeTransport.Create;Transport:=Network;A:=nil;B:=nil;
  try
   A:=TExchangeService.Create(TPath.Combine(Root,'A'),ACert,AKey,nil,48586,Transport,False);
   B:=TExchangeService.Create(TPath.Combine(Root,'B'),Cert,Key,Import,48587,nil,False,procedure(NoteID:string) begin Inc(Arrivals);end);
   A.Configure('Sender','127.0.0.1');B.Configure('Receiver','127.0.0.1');Failed:=False;try A.Connect(A.Invitation);except on E:EExchange do Failed:=E.Message='own_invitation';end;Check(Failed,'Own invitation must explain use on the other device');BID:=B.DeviceID;Invite:=B.Invitation;A.Connect(Invite);
   State:=A.State;try Check(State.GetValue<TJSONArray>('contacts').Count=1,'Contact saved after pairing');Check(not State.ToJSON.Contains('token'),'Public state must not expose contact credentials');finally State.Free;end;
   Network.Lose:=True;P:=PackageValue;try ID:=A.Queue(P,BID);finally P.Free;end;A.Pump;
   D:=A.Data.Load('outbox',ID);try Check(D.GetValue<string>('status')='queued','Lost acknowledgement leaves sender queued');finally D.Free;end;Check((Imports=1) and (Arrivals=1),'New receipt invokes appearance once');
   TFile.Delete(TPath.Combine(Root,ID+'.note'));ReadyAgain;A.Pump;
   D:=A.Data.Load('outbox',ID);try Check(D.GetValue<string>('status')='delivered','Repeated delivery returns durable receipt');finally D.Free;end;
   Check((Imports=1) and (Arrivals=1) and not TFile.Exists(TPath.Combine(Root,ID+'.note')),'Retry does not recreate deliberately removed received note');
   B.Free;B:=nil;P:=PackageValue;try ID:=A.Queue(P,BID);finally P.Free;end;A.Pump;
   D:=A.Data.Load('outbox',ID);try Check(D.GetValue<string>('status')='queued','Offline receiver retains packet');finally D.Free;end;
   B:=TExchangeService.Create(TPath.Combine(Root,'B'),Cert,Key,Import,48587,nil,False,procedure(NoteID:string) begin Inc(Arrivals);end);ReadyAgain;A.Pump;Check((Imports=2) and (Arrivals=2),'Receiver restart preserves trust and invokes only new arrival');
   D:=A.Data.Load('contacts',BID);P:=PackageValue;
   try
    Failed:=False;try var Reply:=Transport.Request(D.GetValue<string>('endpoint'),StringOfChar('0',64),D.GetValue<string>('token'),'/v1/notes',P);Reply.Free;except Failed:=True;end;Check(Failed and (Imports=2),'Reject changed server certificate before sending data');
    Failed:=False;try var Reply:=Transport.Request(D.GetValue<string>('endpoint'),D.GetValue<string>('pin'),TExchangeData.RandomSecret,'/v1/notes',P);Reply.Free;except Failed:=True;end;Check(Failed and (Imports=2),'Reject unpaired credential');
   finally P.Free;D.Free;end;
   {$IFDEF MAILNOTES_EXCHANGE_TEST}
   for var Kind in ['expired','future'] do begin
    var TestCert,TestKey:string;
    if Kind='expired' then CreateTestExchangeCertificate(TPath.Combine(Root,Kind),TestCert,TestKey,-7200,-3600)
    else CreateTestExchangeCertificate(TPath.Combine(Root,Kind),TestCert,TestKey,3600,7200);
    var InvalidPeer:=TExchangeService.Create(TPath.Combine(Root,Kind),TestCert,TestKey,nil,48589,nil,False);
    try InvalidPeer.Configure('Invalid dates','127.0.0.1');InvalidPeer.Enable(True);P:=PackageValue;
     try Failed:=False;try var Reply:=Transport.Request('https://127.0.0.1:48589',TLanExchangeTransport.CertificatePin(TestCert),TExchangeData.RandomSecret,'/v1/notes',P);Reply.Free;except on E:Exception do Failed:=E.Message.Contains('certificate verify failed');end;Check(Failed,'Reject '+Kind+' certificate even with matching pin');finally P.Free;end;
    finally InvalidPeer.Free;end;
   end;
   {$ENDIF}
   Check(not TLanExchangeTransport.ValidEndpoint('https://8.8.8.8:48572'),'First transport restricted to private/loopback networks');
   Check(not TLanExchangeTransport.ValidEndpoint('http://127.0.0.1:48572'),'No plaintext fallback');
   WriteLn('PASS TLS pairing, private contact state, offline retry/restart, lost ACK and duplicate suppression, certificate pinning and authentication');
  finally A.Free;B.Free;Transport:=nil;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
