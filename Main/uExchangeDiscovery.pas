unit uExchangeDiscovery;
interface
uses System.SysUtils,System.Classes,System.SyncObjs,IdUDPServer,IdGlobal,IdSocketHandle;
type
 TDiscoveryInterface=record IP,Broadcast:string;end;
 TDiscoverySecret=reference to function(const PeerID:string):string;
 IExchangeDiscovery=interface
 ['{C36AB299-E00F-40F0-96A7-21BCA80E9EE5}']
  procedure Enable(Value:Boolean);
  function FindPeer(const PeerID,Secret:string):TArray<string>;
 end;
 TLanExchangeDiscovery=class(TInterfacedObject,IExchangeDiscovery)
 private
  FID:string;FPort,FDiscoveryPort:Word;FServer:TIdUDPServer;FLookup:TDiscoverySecret;
  FLock:TObject;FLastReply:UInt64;FInterfaces:TArray<TDiscoveryInterface>;
  procedure ReadPacket(Thread:TIdUDPListenerThread;const Data:TIdBytes;Binding:TIdSocketHandle);
 public
  constructor Create(const ID:string;Port:Word;const Lookup:TDiscoverySecret;DiscoveryPort:Word=48573;const Interfaces:TArray<TDiscoveryInterface>=nil);
  destructor Destroy;override;
  procedure Enable(Value:Boolean);
  function FindPeer(const PeerID,Secret:string):TArray<string>;
  class function Interfaces:TArray<TDiscoveryInterface>;static;
  class function Message(const Kind,FromID,ToID,Nonce:string;Port:Word;const Secret:string):string;static;
  class function Verify(const Packet,Kind,FromID,ToID,Nonce,Secret:string;out Port:Word):Boolean;static;
 end;
implementation
uses System.Hash,System.StrUtils,System.Generics.Collections,IdUDPClient,uExchangeData,uExchangeTransport,
{$IFDEF MSWINDOWS}Winapi.Windows,Winapi.IpHlpApi,Winapi.IpTypes{$ELSE}Posix.SysSocket{$ENDIF};
{$IFDEF MACOS}
type PDiscoveryIf=^TDiscoveryIf;
 TDiscoveryIf=record Next:PDiscoveryIf;Name:MarshaledAString;Flags:Cardinal;Address,Mask,Destination,Data:Pointer;end;
function getifaddrs(var Interfaces:PDiscoveryIf):Integer;cdecl;external '/usr/lib/libSystem.B.dylib' name 'getifaddrs';
procedure freeifaddrs(Interfaces:PDiscoveryIf);cdecl;external '/usr/lib/libSystem.B.dylib' name 'freeifaddrs';
{$ENDIF}
function SameMAC(const A,B:string):Boolean;
var Difference:Integer;
begin Difference:=Length(A) xor Length(B);for var I:=1 to Length(A) do if I<=Length(B) then Difference:=Difference or (Ord(A[I]) xor Ord(B[I]));Result:=Difference=0;end;
class function TLanExchangeDiscovery.Message(const Kind,FromID,ToID,Nonce:string;Port:Word;const Secret:string):string;
begin
 Result:='MN-D1|'+Kind+'|'+FromID+'|'+ToID+'|'+Nonce+'|'+Port.ToString;
 Result:=Result+'|'+LowerCase(THashSHA2.GetHMAC(Result,Secret));
end;
class function TLanExchangeDiscovery.Verify(const Packet,Kind,FromID,ToID,Nonce,Secret:string;out Port:Word):Boolean;
var Parts:TArray<string>;Number:Integer;Expected:string;
begin
 Result:=False;Port:=0;if (Length(Packet)>512) or (Length(Secret)<40) then Exit;
 Parts:=Packet.Split(['|']);if (Length(Parts)<>7) or (Parts[0]<>'MN-D1') or (Parts[1]<>Kind) or
  (Parts[2]<>FromID) or (Parts[3]<>ToID) or (Parts[4]<>Nonce) or not TExchangeData.ValidID(FromID) or
  not TExchangeData.ValidID(ToID) or not TExchangeData.ValidID(Nonce) or not TryStrToInt(Parts[5],Number) or (Number<1) or (Number>65535) then Exit;
 Expected:=Message(Kind,FromID,ToID,Nonce,Word(Number),Secret);
 Result:=SameMAC(Packet,Expected);if Result then Port:=Number;
end;
class function TLanExchangeDiscovery.Interfaces:TArray<TDiscoveryInterface>;
var Items:TList<TDiscoveryInterface>;
 procedure Add(const IP,Mask:string);
 var A,M:TArray<string>;Entry:TDiscoveryInterface;B,MaskByte,Prefix:Integer;ZeroSeen:Boolean;
 begin
  if not TLanExchangeTransport.ValidEndpoint('https://'+IP+':48572') or IP.StartsWith('127.') then Exit;
  A:=IP.Split(['.']);M:=Mask.Split(['.']);if (Length(A)<>4) or (Length(M)<>4) then Exit;
  Entry.IP:=IP;Entry.Broadcast:='';Prefix:=0;ZeroSeen:=False;
  for var I:=0 to 3 do begin
   if not TryStrToInt(M[I],MaskByte) or (MaskByte<0) or (MaskByte>255) then Exit;
   for var Bit:=7 downto 0 do if (MaskByte and (1 shl Bit))<>0 then begin if ZeroSeen then Exit;Inc(Prefix);end else ZeroSeen:=True;
   B:=StrToInt(A[I]) or (255 xor MaskByte);if I>0 then Entry.Broadcast:=Entry.Broadcast+'.';Entry.Broadcast:=Entry.Broadcast+B.ToString;
  end;
  if (Prefix<8) or (Prefix>30) or not TLanExchangeTransport.ValidEndpoint('https://'+Entry.Broadcast+':48572') then Exit;
  for var Existing in Items do if Existing.IP=IP then Exit;
  if Items.Count<16 then Items.Add(Entry);
 end;
{$IFDEF MSWINDOWS}
var Size:ULONG;Buffer:TBytes;Adapter:PIP_ADAPTER_INFO;Address:PIP_ADDR_STRING;
{$ELSE}
var First,Current:PDiscoveryIf;
 function IPv4(P:Pointer):string;
 begin Result:='';for var I:=0 to 3 do begin if I>0 then Result:=Result+'.';Result:=Result+PByte(NativeUInt(P)+4+NativeUInt(I))^.ToString;end;end;
{$ENDIF}
begin
 Items:=TList<TDiscoveryInterface>.Create;
 try
{$IFDEF MSWINDOWS}
  Size:=0;GetAdaptersInfo(nil,Size);if Size=0 then Exit(nil);SetLength(Buffer,Size);
  Adapter:=PIP_ADAPTER_INFO(@Buffer[0]);if GetAdaptersInfo(Adapter,Size)<>ERROR_SUCCESS then Exit(nil);
  while Adapter<>nil do begin
   Address:=@Adapter.IpAddressList;
   while Address<>nil do begin Add(string(AnsiString(PAnsiChar(@Address.IpAddress.S[0]))),string(AnsiString(PAnsiChar(@Address.IpMask.S[0]))));Address:=Address.Next;end;
   Adapter:=Adapter.Next;
  end;
{$ELSE}
  First:=nil;if getifaddrs(First)=0 then try
   Current:=First;while Current<>nil do begin
    if (Current.Address<>nil) and (Current.Mask<>nil) and ((Current.Flags and 3)=3) and
      (PByte(NativeUInt(Current.Address)+1)^=AF_INET) then Add(IPv4(Current.Address),IPv4(Current.Mask));
    Current:=Current.Next;
   end;
  finally freeifaddrs(First);end;
{$ENDIF}
  Result:=Items.ToArray;
 finally Items.Free;end;
end;
constructor TLanExchangeDiscovery.Create(const ID:string;Port:Word;const Lookup:TDiscoverySecret;DiscoveryPort:Word;const Interfaces:TArray<TDiscoveryInterface>);
begin
 inherited Create;FID:=ID;FPort:=Port;FDiscoveryPort:=DiscoveryPort;FLookup:=Lookup;FInterfaces:=Copy(Interfaces);FLock:=TObject.Create;
 FServer:=TIdUDPServer.Create(nil);FServer.ThreadedEvent:=True;FServer.BufferSize:=513;FServer.OnUDPRead:=ReadPacket;
 FServer.Bindings.Clear;with FServer.Bindings.Add do begin IP:='0.0.0.0';Port:=FDiscoveryPort;end;
end;
destructor TLanExchangeDiscovery.Destroy;
begin FServer.Active:=False;FServer.Free;FLock.Free;inherited;end;
procedure TLanExchangeDiscovery.Enable(Value:Boolean);
begin FServer.Active:=Value;end;
procedure TLanExchangeDiscovery.ReadPacket(Thread:TIdUDPListenerThread;const Data:TIdBytes;Binding:TIdSocketHandle);
var Packet,Secret:string;Parts:TArray<string>;Port:Word;
begin
 try
  if (Length(Data)>512) or not TLanExchangeTransport.ValidEndpoint('https://'+Binding.PeerIP+':'+FPort.ToString) then Exit;
  Packet:=BytesToString(Data,IndyTextEncoding_UTF8);Parts:=Packet.Split(['|']);
  if (Length(Parts)<>7) or (Parts[0]<>'MN-D1') or (Parts[1]<>'ask') or (Parts[3]<>FID) or not TExchangeData.ValidID(Parts[2]) then Exit;
  Secret:=FLookup(Parts[2]);if not Verify(Packet,'ask',Parts[2],FID,Parts[4],Secret,Port) then Exit;
  TMonitor.Enter(FLock);try if TThread.GetTickCount64-FLastReply<100 then Exit;FLastReply:=TThread.GetTickCount64;finally TMonitor.Exit(FLock);end;
  Binding.SendTo(Binding.PeerIP,Binding.PeerPort,ToBytes(Message('offer',FID,Parts[2],Parts[4],FPort,Secret),IndyTextEncoding_UTF8));
 except { Malformed or unknown broadcasts never affect the HTTPS listener. }end;
end;
function TLanExchangeDiscovery.FindPeer(const PeerID,Secret:string):TArray<string>;
var Clients:TObjectList<TIdUDPClient>;Found:TList<string>;Addresses:TArray<TDiscoveryInterface>;Client:TIdUDPClient;
 Nonce,Peer,Packet,Endpoint:string;PeerPort,Port:TIdPort;Deadline:UInt64;Buffer:TIdBytes;Count:Integer;
begin
 Result:=nil;if not TExchangeData.ValidID(PeerID) or (Length(Secret)<40) then Exit;
 Clients:=TObjectList<TIdUDPClient>.Create;Found:=TList<string>.Create;
 try
  Addresses:=FInterfaces;if Length(Addresses)=0 then Addresses:=Interfaces;
  Nonce:=TExchangeData.NewID;
  for var Address in Addresses do begin
   Client:=TIdUDPClient.Create(nil);
   try Client.BoundIP:=Address.IP;Client.BoundPort:=0;Client.Broadcast(Message('ask',FID,PeerID,Nonce,FPort,Secret),FDiscoveryPort,Address.Broadcast,IndyTextEncoding_UTF8);Clients.Add(Client);
   except Client.Free;end;
  end;
  Deadline:=TThread.GetTickCount64+1200;
  while (Clients.Count>0) and (TThread.GetTickCount64<Deadline) and (Found.Count<4) do for Client in Clients do begin
   try
    SetLength(Buffer,513);Count:=Client.ReceiveBuffer(Buffer,Peer,PeerPort,20);
    if (Count<1) or (Count>512) or (PeerPort<>FDiscoveryPort) then Continue;
    Packet:=BytesToString(Buffer,0,Count,IndyTextEncoding_UTF8);
    if not Verify(Packet,'offer',PeerID,FID,Nonce,Secret,Port) then Continue;
    Endpoint:='https://'+Peer+':'+Port.ToString;
    if TLanExchangeTransport.ValidEndpoint(Endpoint) and not Found.Contains(Endpoint) then Found.Add(Endpoint);
   except { Missing interfaces and unrelated datagrams do not stop other NICs. }end;
  end;
  Result:=Found.ToArray;
 finally Found.Free;Clients.Free;end;
end;
end.
