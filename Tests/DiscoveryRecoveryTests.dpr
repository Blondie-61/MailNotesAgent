program DiscoveryRecoveryTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,uExchangeIdentity,uExchangeData,uExchangeTransport,uExchangeDiscovery,uExchangeService,uStickyNotes,OpenSSLAPI;
type
 TFakeDiscovery=class(TInterfacedObject,IExchangeDiscovery)
  Endpoints:TArray<string>;Enabled:Boolean;Calls:Integer;
  procedure Enable(Value:Boolean);
  function FindPeer(const PeerID,Secret:string):TArray<string>;
 end;
 TCheckedTransport=class(TInterfacedObject,IExchangeTransport)
  Real:IExchangeTransport;WrongIdentity:Boolean;Verified,NotesSent:Integer;
  function Request(const Endpoint,Pin,Credential,Route:string;Body:TJSONObject):TJSONObject;
 end;
procedure TFakeDiscovery.Enable(Value:Boolean);begin Enabled:=Value;end;
function TFakeDiscovery.FindPeer(const PeerID,Secret:string):TArray<string>;
begin Inc(Calls);Result:=Endpoints;end;
function TCheckedTransport.Request(const Endpoint,Pin,Credential,Route:string;Body:TJSONObject):TJSONObject;
begin
 Result:=Real.Request(Endpoint,Pin,Credential,Route,Body);
 if Route='/v1/ping' then begin Inc(Verified);if WrongIdentity then TStickyNotes.SetValue(Result,'id',TJSONString.Create('33333333-3333-3333-3333-333333333333'));end;
 if Route='/v1/notes' then Inc(NotesSent);
end;
procedure Check(Value:Boolean;const S:string);begin if not Value then raise Exception.Create(S);end;
var A,B,C:TExchangeService;Root,Cert,Key,ACert,AKey,CCert,CKey,BID,PacketID,Old,NewEndpoint:string;
 Discovery:TFakeDiscovery;DiscoveryRef,Silent:IExchangeDiscovery;Transport:TCheckedTransport;Network:IExchangeTransport;D,P:TJSONObject;Imports:Integer;
function Import(Package:TJSONObject;const Peer,Hash:string):string;begin Inc(Imports);Result:=Package.GetValue<string>('id');end;
function PackageValue:TJSONObject;
begin Result:=TJSONObject.Create.AddPair('format','mailnotes-note').AddPair('version',TJSONNumber.Create(1)).AddPair('id',TExchangeData.NewID).AddPair('sender',A.DeviceID).AddPair('recipient',BID).AddPair('title','Own discovery test').AddPair('content','Do not send externally').AddPair('links','').AddPair('color','white').AddPair('images',TJSONArray.Create).AddPair('documents',TJSONArray.Create);end;
procedure Queue;
begin P:=PackageValue;try PacketID:=A.Queue(P,BID);finally P.Free;end;end;
procedure BreakAddress;
begin D:=A.Data.Load('contacts',BID);try TStickyNotes.SetValue(D,'endpoint',TJSONString.Create(Old));A.Data.Save('contacts',BID,D);finally D.Free;end;end;
procedure RestartSender;
begin A.Free;A:=TExchangeService.Create(TPath.Combine(Root,'A'),ACert,AKey,nil,48586,Network,False,nil,DiscoveryRef);end;
begin
 try
 Root:=ParamStr(1);Check(Root<>'','Isolated root required');TDirectory.CreateDirectory(Root);GetIOpenSSLDDL.SetOpenSSLPath(ExtractFilePath(ParamStr(0)));
 EnsureExchangeCertificate(TPath.Combine(Root,'certA'),ACert,AKey);EnsureExchangeCertificate(TPath.Combine(Root,'certB'),Cert,Key);EnsureExchangeCertificate(TPath.Combine(Root,'certC'),CCert,CKey);
 Discovery:=TFakeDiscovery.Create;DiscoveryRef:=Discovery;Silent:=TFakeDiscovery.Create;Transport:=TCheckedTransport.Create;Transport.Real:=TLanExchangeTransport.Create;Network:=Transport;A:=nil;B:=nil;C:=nil;
 Old:='https://127.0.0.1:48585';NewEndpoint:='https://127.0.0.1:48587';
 try
 A:=TExchangeService.Create(TPath.Combine(Root,'A'),ACert,AKey,nil,48586,Network,False,nil,DiscoveryRef);
 B:=TExchangeService.Create(TPath.Combine(Root,'B'),Cert,Key,Import,48587,nil,False,nil,Silent);
 A.Configure('Sender','127.0.0.1');B.Configure('Receiver','127.0.0.1');BID:=B.DeviceID;A.Connect(B.Invitation);
 BreakAddress;Discovery.Endpoints:=[NewEndpoint];Queue;A.Pump;
 D:=A.Data.Load('outbox',PacketID);try Check(D.GetValue<string>('status')='delivered','Queued packet resumes on recovered endpoint');finally D.Free;end;
 D:=A.Data.Load('contacts',BID);try Check(D.GetValue<string>('endpoint')=NewEndpoint,'Verified endpoint persisted');finally D.Free;end;
 Check((Imports=1) and (Transport.Verified=1) and (Transport.NotesSent=1),'Probe before one actual delivery');
 BreakAddress;RestartSender;Transport.WrongIdentity:=True;Queue;A.Pump;
 D:=A.Data.Load('contacts',BID);try Check(D.GetValue<string>('endpoint')=Old,'Wrong device ID cannot overwrite endpoint');finally D.Free;end;
 Check(Imports=1,'No note sent after wrong-ID probe');Transport.WrongIdentity:=False;
 C:=TExchangeService.Create(TPath.Combine(Root,'C'),CCert,CKey,Import,48589,nil,False,nil,Silent);C.Configure('Other certificate','127.0.0.1');C.Enable(True);
 BreakAddress;RestartSender;Discovery.Endpoints:=['https://127.0.0.1:48589'];Queue;A.Pump;
 D:=A.Data.Load('contacts',BID);try Check(D.GetValue<string>('endpoint')=Old,'Untrusted certificate cannot overwrite endpoint');finally D.Free;end;Check(Imports=1,'No note sent to untrusted certificate');
 D:=A.Data.Load('outbox',PacketID);try Check(D.GetValue<string>('status')='queued','Unreachable or untrusted candidate preserves queued note');finally D.Free;end;
 RestartSender;Discovery.Endpoints:=nil;Queue;A.Pump;var Before:=Discovery.Calls;Queue;A.Pump;Check(Discovery.Calls=Before,'Search rate bounded per peer');
 A.Enable(False);Check(not Discovery.Enabled,'Disabled exchange disables discovery');
 WriteLn('PASS recovery and queued delivery, pinned probe before address persistence, wrong identity/certificate rejection, retry preservation and bounded search');
 finally A.Free;B.Free;C.Free;Network:=nil;DiscoveryRef:=nil;Silent:=nil;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
