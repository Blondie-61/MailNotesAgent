unit uExchangeService;
interface
uses System.SysUtils,System.Classes,System.JSON,System.SyncObjs,System.Generics.Collections,uExchangeData,uExchangeTransport,uExchangeDiscovery,
 IdHTTPServer,IdCustomHTTPServer,IdContext,IdHeaderList,IdSecOpenSSL;
type
 TExchangeImporter=reference to function(Package:TJSONObject;const PeerID,Hash:string):string;
 TExchangeService=class;
 TExchangeWorker=class(TThread)
 private FOwner:TExchangeService;
 protected procedure Execute;override;
 public constructor Create(Owner:TExchangeService);
 end;
 TExchangeService=class
 private
  FData:TExchangeData;FIdentity:TJSONObject;FLock:TObject;FServer:TIdHTTPServer;FSSL:TIdSecServerIOHandlerSSLOpenSSL;
  FTransport:IExchangeTransport;FImporter:TExchangeImporter;FReceived:TProc<string>;FWorker:TExchangeWorker;FWake,FStop:TEvent;
  FDiscoveryAttempts:TDictionary<string,UInt64>;
  FDiscovery:IExchangeDiscovery;FDiscoveryReady:Boolean;
  FCert,FKey,FError:string;FPort:Word;FPaused:Boolean;
  procedure HTTP(Context:TIdContext;Request:TIdHTTPRequestInfo;Response:TIdHTTPResponseInfo);
  procedure SSLPort(Port:Word;var UseSSL:Boolean);
  procedure CreateBody(Context:TIdContext;Headers:TIdHeaderList;var Stream:TStream);
  procedure SaveIdentity;
  function Probe(Request:TJSONObject;const Credential:string):TJSONObject;
  function SendWithRecovery(Contact,Package:TJSONObject):TJSONObject;
  function Receive(Package:TJSONObject;const Credential,Address:string):TJSONObject;
  function AcceptPair(Request:TJSONObject;const Credential,Address:string):TJSONObject;
 public
  constructor Create(const Root,Cert,Key:string;const Importer:TExchangeImporter;Port:Word=48572;const Transport:IExchangeTransport=nil;WorkerEnabled:Boolean=True;const Received:TProc<string>=nil;const Discovery:IExchangeDiscovery=nil);
  destructor Destroy;override;
  procedure Enable(Value:Boolean);
  procedure Configure(const Name,Host:string);
  procedure Pause(Value:Boolean);
  function Invitation:string;
  procedure Connect(const Code:string);
  function Queue(Package:TJSONObject;const ContactID:string):string;
  function State:TJSONObject;
  procedure Pump;
  function DeviceID:string;
  property Data:TExchangeData read FData;
 end;
implementation
uses System.IOUtils,System.StrUtils,System.NetEncoding,System.DateUtils,System.RegularExpressions,
 IdStack,IdSecOpenSSLOptions,uDiagnostics;
type
 TCappedPost=class(TMemoryStream)
 public function Write(const Buffer;Count:LongInt):LongInt;override;
 end;
function TCappedPost.Write(const Buffer;Count:LongInt):LongInt;
begin if Position+Count>ExchangeMaxBody then raise EExchange.Create('package_too_large');Result:=inherited;end;
function EqualSecret(const A,B:string):Boolean;
var Difference:Integer;
begin Difference:=Length(A) xor Length(B);for var I:=1 to Length(A) do if I<=Length(B) then Difference:=Difference or (Ord(A[I]) xor Ord(B[I]));Result:=Difference=0;end;
procedure Put(D:TJSONObject;const Key:string;Value:TJSONValue);
var Old:TJSONPair;
begin Old:=D.RemovePair(Key);Old.Free;D.AddPair(Key,Value);end;
constructor TExchangeWorker.Create(Owner:TExchangeService);
begin inherited Create(True);FreeOnTerminate:=False;FOwner:=Owner;end;
procedure TExchangeWorker.Execute;
begin
 while not Terminated do begin
  if FOwner.FStop.WaitFor(0)=wrSignaled then Exit;
  try FOwner.Pump;except { State retries preserve queued packets. }end;
  FOwner.FWake.WaitFor(2000);
 end;
end;
constructor TExchangeService.Create(const Root,Cert,Key:string;const Importer:TExchangeImporter;Port:Word;const Transport:IExchangeTransport;WorkerEnabled:Boolean;const Received:TProc<string>;const Discovery:IExchangeDiscovery);
var Host,Name:string;
begin
 inherited Create;FLock:=TObject.Create;FDiscoveryAttempts:=TDictionary<string,UInt64>.Create;FData:=TExchangeData.Create(Root);FCert:=Cert;FKey:=Key;FPort:=Port;FImporter:=Importer;FReceived:=Received;
 FWake:=TEvent.Create(nil,False,False,'');FStop:=TEvent.Create(nil,True,False,'');
 FServer:=TIdHTTPServer.Create(nil);FServer.OnCommandGet:=HTTP;FServer.OnCommandOther:=HTTP;FServer.OnCreatePostStream:=CreateBody;FServer.OnQuerySSLPort:=SSLPort;FServer.MaxConnections:=4;
 FSSL:=TIdSecServerIOHandlerSSLOpenSSL.Create(nil);FSSL.SSLOptions.CertFile:=Cert;FSSL.SSLOptions.KeyFile:=Key;FSSL.SSLOptions.SSLVersions:=[sslvTLSv1_2,sslvTLSv1_3];FServer.IOHandler:=FSSL;
 if TFile.Exists(TPath.Combine(Root,'device.json')) then FIdentity:=TExchangeData.ReadObject(TPath.Combine(Root,'device.json')) else begin
  Host:=GStack.LocalAddress;if not TLanExchangeTransport.ValidEndpoint('https://'+Host+':'+Port.ToString) then Host:='127.0.0.1';Name:=GStack.HostName;
  FIdentity:=TJSONObject.Create.AddPair('id',TExchangeData.NewID).AddPair('name',Name).AddPair('host',Host).AddPair('enabled',TJSONBool.Create(False));SaveIdentity;
 end;
 if not TExchangeData.ValidID(FIdentity.GetValue<string>('id','')) then raise EExchange.Create('invalid_identity');
 if Transport=nil then FTransport:=TLanExchangeTransport.Create else FTransport:=Transport;
 if Discovery<>nil then FDiscovery:=Discovery else FDiscovery:=TLanExchangeDiscovery.Create(DeviceID,FPort,
  function(const PeerID:string):string
  var Contact:TJSONObject;
  begin Result:='';try Contact:=FData.Load('contacts',PeerID);try Result:=Contact.GetValue<string>('token','');finally Contact.Free;end;except end;end);
 if FIdentity.GetValue<Boolean>('enabled',False) then try Enable(True);except FError:='listener_unavailable';end;
 if WorkerEnabled then begin FWorker:=TExchangeWorker.Create(Self);FWorker.Start;end;
end;
destructor TExchangeService.Destroy;
begin
 if FStop<>nil then FStop.SetEvent;if FWake<>nil then FWake.SetEvent;
 if FWorker<>nil then begin FWorker.Terminate;FWorker.WaitFor;FWorker.Free;end;
 if FDiscovery<>nil then begin try FDiscovery.Enable(False);except end;FDiscovery:=nil;end;
 if FServer<>nil then FServer.Active:=False;FServer.Free;FSSL.Free;FIdentity.Free;FData.Free;FWake.Free;FStop.Free;FDiscoveryAttempts.Free;FLock.Free;inherited;
end;
function TExchangeService.DeviceID:string;
begin TMonitor.Enter(FLock);try Result:=FIdentity.GetValue<string>('id');finally TMonitor.Exit(FLock);end;end;
procedure TExchangeService.SaveIdentity;
begin TExchangeData.WriteObject(TPath.Combine(FData.Root,'device.json'),FIdentity);end;
procedure TExchangeService.SSLPort(Port:Word;var UseSSL:Boolean);
begin UseSSL:=True;end;
procedure TExchangeService.CreateBody(Context:TIdContext;Headers:TIdHeaderList;var Stream:TStream);
begin Stream:=TCappedPost.Create;end;
procedure TExchangeService.Enable(Value:Boolean);
begin
 // Stop waits for in-flight request handlers; never hold their import lock.
 if Value and not FServer.Active then begin
  if not TFile.Exists(FCert) or not TFile.Exists(FKey) then raise EExchange.Create('certificate_missing');
  FServer.Bindings.Clear;with FServer.Bindings.Add do begin IP:='0.0.0.0';Port:=FPort;end;FServer.DefaultPort:=FPort;FServer.Active:=True;
 end else if not Value then FServer.Active:=False;
 FDiscoveryReady:=False;try FDiscovery.Enable(Value);FDiscoveryReady:=Value;except { Explicit endpoint delivery still works without UDP. }end;
 TMonitor.Enter(FLock);try Put(FIdentity,'enabled',TJSONBool.Create(Value));SaveIdentity;FError:='';FWake.SetEvent;finally TMonitor.Exit(FLock);end;
end;
procedure TExchangeService.Configure(const Name,Host:string);
begin
 if (Trim(Name)='') or (Length(Name)>100) or not TLanExchangeTransport.ValidEndpoint('https://'+Host+':'+FPort.ToString) then raise EExchange.Create('invalid_settings');
 TMonitor.Enter(FLock);try Put(FIdentity,'name',TJSONString.Create(Trim(Name)));Put(FIdentity,'host',TJSONString.Create(Host));SaveIdentity;finally TMonitor.Exit(FLock);end;
end;
procedure TExchangeService.Pause(Value:Boolean);
begin TMonitor.Enter(FLock);try FPaused:=Value;finally TMonitor.Exit(FLock);end;end;
function TExchangeService.Invitation:string;
var D:TJSONObject;
begin
 Enable(True);TMonitor.Enter(FLock);
 try
  // Keep the user's selected adapter while it exists. If it disappeared,
  // newly generated invitations must not keep advertising the obsolete IP.
  var Host:=FIdentity.GetValue<string>('host');var Addresses:=TLanExchangeDiscovery.Interfaces;var StillLocal:=Host.StartsWith('127.');
  for var Address in Addresses do if Address.IP=Host then StillLocal:=True;
  if not StillLocal and (Length(Addresses)>0) then begin Put(FIdentity,'host',TJSONString.Create(Addresses[0].IP));SaveIdentity;end;
  D:=TJSONObject.Create.AddPair('version',TJSONNumber.Create(1)).AddPair('id',DeviceID).AddPair('name',FIdentity.GetValue<string>('name'))
   .AddPair('endpoint','https://'+FIdentity.GetValue<string>('host')+':'+FPort.ToString).AddPair('pin',TLanExchangeTransport.CertificatePin(FCert)).AddPair('secret',TExchangeData.RandomSecret)
   .AddPair('expiresUtc',DateToISO8601(TTimeZone.Local.ToUniversalTime(Now)+10/MinsPerDay,True));
  try TExchangeData.WriteObject(TPath.Combine(FData.Root,'invitation.json'),D);Result:='MN1:'+TNetEncoding.Base64.Encode(D.ToJSON).Replace(#13,'').Replace(#10,'');finally D.Free;end;
 finally TMonitor.Exit(FLock);end;
end;
function TExchangeService.AcceptPair(Request:TJSONObject;const Credential,Address:string):TJSONObject;
var Invite,Contact:TJSONObject;ID,Pin,Name,Endpoint:string;
begin
 TMonitor.Enter(FLock);
 try
  if FPaused then raise EExchange.Create('temporarily_unavailable');
  Invite:=TExchangeData.ReadObject(TPath.Combine(FData.Root,'invitation.json'));
  try
   if (Invite.GetValue<string>('expiresUtc')<TExchangeData.UTC) or not EqualSecret(Invite.GetValue<string>('secret'),Credential) then raise EExchange.Create('invitation_expired');
   ID:=Request.GetValue<string>('id','');Pin:=Request.GetValue<string>('pin','');Name:=Request.GetValue<string>('name','');Endpoint:='https://'+Address+':'+Request.GetValue<Integer>('port',0).ToString;
   if not TExchangeData.ValidID(ID) or (ID=DeviceID) or not TRegEx.IsMatch(Pin,'\A[a-f0-9]{64}\z') or (Name='') or (Length(Name)>100) or not TLanExchangeTransport.ValidEndpoint(Endpoint) then raise EExchange.Create('invalid_contact');
   if (Invite.GetValue<string>('pairedId','')<>'') and (Invite.GetValue<string>('pairedId')<>ID) then raise EExchange.Create('invitation_used');
   if Invite.GetValue<string>('pairedId','')=ID then Contact:=FData.Load('contacts',ID) else begin
    Contact:=TJSONObject.Create.AddPair('id',ID).AddPair('name',Name).AddPair('pin',Pin).AddPair('endpoint',Endpoint).AddPair('token',TExchangeData.RandomSecret);
    FData.Save('contacts',ID,Contact);Put(Invite,'pairedId',TJSONString.Create(ID));TExchangeData.WriteObject(TPath.Combine(FData.Root,'invitation.json'),Invite);
   end;
   try
    if Contact.GetValue<string>('pin')<>Pin then raise EExchange.Create('untrusted_device');
    Result:=TJSONObject.Create.AddPair('id',DeviceID).AddPair('name',FIdentity.GetValue<string>('name')).AddPair('token',Contact.GetValue<string>('token'));
   finally Contact.Free;end;
  finally Invite.Free;end;
 finally TMonitor.Exit(FLock);end;
end;
procedure TExchangeService.Connect(const Code:string);
var Value:TJSONValue;Invite,Request,Reply,Contact:TJSONObject;
begin
 if not Code.StartsWith('MN1:') or (Length(Code)>8192) then raise EExchange.Create('invalid_invitation');
 Value:=TJSONObject.ParseJSONValue(TNetEncoding.Base64.Decode(Code.Substring(4)));if not (Value is TJSONObject) then begin Value.Free;raise EExchange.Create('invalid_invitation');end;Invite:=TJSONObject(Value);
 try
  if Invite.GetValue<string>('id','')=DeviceID then raise EExchange.Create('own_invitation');
  if (Invite.GetValue<Integer>('version',0)<>1) or not TExchangeData.ValidID(Invite.GetValue<string>('id','')) or (Invite.GetValue<string>('expiresUtc','')<TExchangeData.UTC) then raise EExchange.Create('invalid_invitation');
  Enable(True);
  Request:=TJSONObject.Create.AddPair('id',DeviceID).AddPair('name',FIdentity.GetValue<string>('name')).AddPair('pin',TLanExchangeTransport.CertificatePin(FCert)).AddPair('port',TJSONNumber.Create(FPort));
  try Reply:=FTransport.Request(Invite.GetValue<string>('endpoint'),Invite.GetValue<string>('pin'),Invite.GetValue<string>('secret'),'/v1/pair',Request);finally Request.Free;end;
  try
   if (Reply.GetValue<string>('id','')<>Invite.GetValue<string>('id')) or (Length(Reply.GetValue<string>('token',''))<40) then raise EExchange.Create('invalid_response');
   Contact:=TJSONObject.Create.AddPair('id',Reply.GetValue<string>('id')).AddPair('name',Reply.GetValue<string>('name')).AddPair('pin',Invite.GetValue<string>('pin')).AddPair('endpoint',Invite.GetValue<string>('endpoint')).AddPair('token',Reply.GetValue<string>('token'));
   try FData.Save('contacts',Contact.GetValue<string>('id'),Contact);finally Contact.Free;end;
  finally Reply.Free;end;
 finally Invite.Free;end;
end;
function TExchangeService.Probe(Request:TJSONObject;const Credential:string):TJSONObject;
var Contact:TJSONObject;ID:string;
begin
 ID:=Request.GetValue<string>('id','');
 if not TExchangeData.ValidID(ID) or (Request.GetValue<string>('recipient','')<>DeviceID) then raise EExchange.Create('unauthorized');
 Contact:=FData.Load('contacts',ID);
 try if not EqualSecret(Contact.GetValue<string>('token'),Credential) then raise EExchange.Create('unauthorized');finally Contact.Free;end;
 Result:=TJSONObject.Create.AddPair('id',DeviceID);
end;
function TExchangeService.SendWithRecovery(Contact,Package:TJSONObject):TJSONObject;
var Candidates:TArray<string>;Request,Reply,Current:TJSONObject;ID,Pin,Token,Original:string;CanSearch:Boolean;
begin
 ID:=Contact.GetValue<string>('id');Pin:=Contact.GetValue<string>('pin');Token:=Contact.GetValue<string>('token');Original:=Contact.GetValue<string>('endpoint');
 try Result:=FTransport.Request(Original,Pin,Token,'/v1/notes',Package);Exit;
 except on E:Exception do begin
  if not FDiscoveryReady or (FStop.WaitFor(0)=wrSignaled) then raise;
  TMonitor.Enter(FLock);
  try
   var Last:UInt64;CanSearch:=not FDiscoveryAttempts.TryGetValue(ID,Last) or (TThread.GetTickCount64-Last>=15000);
   if CanSearch then FDiscoveryAttempts.AddOrSetValue(ID,TThread.GetTickCount64);
  finally TMonitor.Exit(FLock);end;
  if not CanSearch then raise;
  Candidates:=FDiscovery.FindPeer(ID,Token);
  for var Endpoint in Candidates do begin
   if (Endpoint=Original) or not TLanExchangeTransport.ValidEndpoint(Endpoint) then Continue;
   if FStop.WaitFor(0)=wrSignaled then Break;
   Request:=TJSONObject.Create.AddPair('id',DeviceID).AddPair('recipient',ID);Reply:=nil;
   try
    try
     // Discovery authenticates the hint; pinned HTTPS independently authenticates
     // the actual endpoint before any note or persisted address is changed.
     Reply:=FTransport.Request(Endpoint,Pin,Token,'/v1/ping',Request);
     if Reply.GetValue<string>('id','')<>ID then Continue;
     TMonitor.Enter(FData.Lock);
     try
      Current:=FData.Load('contacts',ID);
      try
       if (Current.GetValue<string>('pin')<>Pin) or not EqualSecret(Current.GetValue<string>('token'),Token) then raise EExchange.Create('untrusted_device');
       Put(Current,'endpoint',TJSONString.Create(Endpoint));FData.Save('contacts',ID,Current);
      finally Current.Free;end;
     finally TMonitor.Exit(FData.Lock);end;
     Result:=FTransport.Request(Endpoint,Pin,Token,'/v1/notes',Package);Exit;
    except { Try another authenticated interface, preserving the original queue. }end;
   finally Reply.Free;Request.Free;end;
  end;
  raise;
 end;end;
end;
function TExchangeService.Receive(Package:TJSONObject;const Credential,Address:string):TJSONObject;
var Contact:TJSONObject;Hash,NoteID,ID,PeerID:string;
begin
 ID:=Package.GetValue<string>('id');PeerID:=Package.GetValue<string>('sender');
 if Package.GetValue<string>('recipient')<>DeviceID then raise EExchange.Create('wrong_recipient');Contact:=FData.Load('contacts',PeerID);
 try if not EqualSecret(Contact.GetValue<string>('token'),Credential) then raise EExchange.Create('unauthorized');finally Contact.Free;end;
 TExchangeData.ValidatePackage(Package);
 Hash:=TExchangeData.Digest(TEncoding.UTF8.GetBytes(Package.ToJSON));
 TMonitor.Enter(FLock);
 try
  if FPaused then raise EExchange.Create('temporarily_unavailable');NoteID:=FData.Received(ID,PeerID,Hash);
  if NoteID='' then begin
   if not Assigned(FImporter) then raise EExchange.Create('receiver_unavailable');NoteID:=FImporter(Package,PeerID,Hash);
   FData.Receipt(ID,PeerID,Hash,NoteID);
   var D:=FData.Load('inbox',ID);try D.AddPair('title',Package.GetValue<string>('title',''));FData.Save('inbox',ID,D);finally D.Free;end;
   // Only a new, durably imported copy triggers appearance. A repeated ACK
   // must never reopen a note the user has already closed.
   if Assigned(FReceived) then try FReceived(NoteID);except on E:Exception do TMNDiagnostics.Error('ExchangeAppearance',E.ClassName+': '+E.Message);end;
  end;
  Result:=TJSONObject.Create.AddPair('id',ID).AddPair('sha256',Hash).AddPair('stored',TJSONBool.Create(True));
 finally TMonitor.Exit(FLock);end;
end;
procedure TExchangeService.HTTP(Context:TIdContext;Request:TIdHTTPRequestInfo;Response:TIdHTTPResponseInfo);
var Stream:TStringStream;Value:TJSONValue;Reply:TJSONObject;Credential:string;
begin
 Response.ContentType:='application/json';Response.CharSet:='utf-8';Response.CloseConnection:=True;Reply:=nil;Value:=nil;
 try
  if (Request.RawHeaders.Values['Origin']<>'') or not TLanExchangeTransport.ValidEndpoint('https://'+Context.Binding.PeerIP+':'+FPort.ToString) or (Request.Command<>'POST') then raise EExchange.Create('unauthorized');
  Credential:=Request.RawHeaders.Values['X-MailNotes-Exchange-Key'];if not TRegEx.IsMatch(Credential,'\A[A-Za-z0-9+/]{43}=\z') then raise EExchange.Create('unauthorized');
  if (Request.PostStream=nil) or (Request.PostStream.Size>ExchangeMaxBody) then raise EExchange.Create('invalid_package');
  Stream:=TStringStream.Create('',TEncoding.UTF8);try Request.PostStream.Position:=0;Stream.CopyFrom(Request.PostStream,0);Value:=TJSONObject.ParseJSONValue(Stream.DataString);finally Stream.Free;end;
  if not (Value is TJSONObject) then raise EExchange.Create('invalid_package');
  if Request.Document='/v1/pair' then Reply:=AcceptPair(TJSONObject(Value),Credential,Context.Binding.PeerIP)
  else if Request.Document='/v1/ping' then Reply:=Probe(TJSONObject(Value),Credential)
  else if Request.Document='/v1/notes' then Reply:=Receive(TJSONObject(Value),Credential,Context.Binding.PeerIP)
  else raise EExchange.Create('unsupported_route');
  Response.ContentText:=Reply.ToJSON;
 except on E:Exception do begin Response.ResponseNo:=400;Reply.Free;Reply:=TJSONObject.Create.AddPair('error',IfThen(E is EExchange,E.Message,'request_failed'));Response.ContentText:=Reply.ToJSON;end;end;
 Reply.Free;Value.Free;
end;
function TExchangeService.Queue(Package:TJSONObject;const ContactID:string):string;
var Contact:TJSONObject;
begin
 Contact:=FData.Load('contacts',ContactID);Contact.Free;
 if (Package.GetValue<string>('sender')<>DeviceID) or (Package.GetValue<string>('recipient')<>ContactID) then raise EExchange.Create('invalid_package');
 Result:=FData.Queue(Package,ContactID);FWake.SetEvent;
end;
procedure TExchangeService.Pump;
var RecordValue,Contact,Reply:TJSONObject;ID:string;
begin
 if not FServer.Active or FPaused then Exit;
 for ID in FData.Due do begin
  if FStop.WaitFor(0)=wrSignaled then Exit;RecordValue:=nil;Contact:=nil;Reply:=nil;
  try
  try
   TMonitor.Enter(FData.Lock);
   try RecordValue:=FData.Load('outbox',ID);if RecordValue.GetValue<string>('status')='cancelled' then Continue;
    Put(RecordValue,'status',TJSONString.Create('sending'));Put(RecordValue,'nextUtc',TJSONString.Create(DateToISO8601(TTimeZone.Local.ToUniversalTime(Now)+1/MinsPerDay,True)));FData.Save('outbox',ID,RecordValue);
   finally TMonitor.Exit(FData.Lock);end;
   Contact:=FData.Load('contacts',RecordValue.GetValue<string>('contact'));var Package:=RecordValue.GetValue<TJSONObject>('package');
   Reply:=SendWithRecovery(Contact,Package);
   if not Reply.GetValue<Boolean>('stored',False) or (Reply.GetValue<string>('id','')<>ID) or (Reply.GetValue<string>('sha256','')<>TExchangeData.Digest(TEncoding.UTF8.GetBytes(Package.ToJSON))) then raise EExchange.Create('invalid_receipt');
   FData.Retry(ID,True,'');
  except on E:Exception do try FData.Retry(ID,False,IfThen(E is EExchange,E.Message,'unreachable'));except end;end;
  finally Reply.Free;Contact.Free;RecordValue.Free;end;
 end;
end;
function TExchangeService.State:TJSONObject;
var A,PublicItems:TJSONArray;
begin
 TMonitor.Enter(FLock);
 try Result:=TJSONObject.Create.AddPair('id',DeviceID).AddPair('name',FIdentity.GetValue<string>('name')).AddPair('host',FIdentity.GetValue<string>('host')).AddPair('enabled',TJSONBool.Create(FServer.Active)).AddPair('error',FError).AddPair('discoveryEnabled',TJSONBool.Create(FDiscoveryReady));
 finally TMonitor.Exit(FLock);end;
 A:=FData.List('contacts');PublicItems:=TJSONArray.Create;try for var D in A do PublicItems.AddElement(TJSONObject.Create.AddPair('id',D.GetValue<string>('id')).AddPair('name',D.GetValue<string>('name')).AddPair('endpoint',D.GetValue<string>('endpoint')));finally A.Free;end;Result.AddPair('contacts',PublicItems);
 A:=FData.List('outbox');PublicItems:=TJSONArray.Create;try for var D in A do PublicItems.AddElement(TJSONObject.Create.AddPair('id',D.GetValue<string>('id')).AddPair('contact',D.GetValue<string>('contact')).AddPair('title',D.GetValue<string>('title','')).AddPair('status',D.GetValue<string>('status')).AddPair('error',D.GetValue<string>('error','')));finally A.Free;end;Result.AddPair('outbox',PublicItems);
 Result.AddPair('inbox',FData.List('inbox'));
end;
end.
