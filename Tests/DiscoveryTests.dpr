program DiscoveryTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,uExchangeDiscovery,uExchangeData,uExchangeTransport;
const A='11111111-1111-1111-1111-111111111111';B='22222222-2222-2222-2222-222222222222';N='33333333-3333-3333-3333-333333333333';
procedure Check(Value:Boolean;const S:string);begin if not Value then raise Exception.Create(S);end;
var Secret,Packet:string;Port:Word;Listener,Finder:IExchangeDiscovery;Addresses:TArray<TDiscoveryInterface>;Found:TArray<string>;
begin
 try
 Secret:=TExchangeData.RandomSecret;Packet:=TLanExchangeDiscovery.Message('offer',B,A,N,48572,Secret);
 Check(TLanExchangeDiscovery.Verify(Packet,'offer',B,A,N,Secret,Port) and (Port=48572),'Valid authenticated offer');
 Check(not TLanExchangeDiscovery.Verify(Packet,'offer',B,A,A,Secret,Port),'Reject replayed nonce');
 Check(not TLanExchangeDiscovery.Verify(Packet,'offer',B,A,N,TExchangeData.RandomSecret,Port),'Reject forged offer');
 Check(not TLanExchangeDiscovery.Verify(Packet.Replace('48572','48574'),'offer',B,A,N,Secret,Port),'Reject changed port');
 Check(not TLanExchangeDiscovery.Verify(Packet+'extra','offer',B,A,N,Secret,Port),'Reject extra data');
 Addresses:=TLanExchangeDiscovery.Interfaces;for var Item in Addresses do begin Check(not Item.IP.StartsWith('127.'),'Enumerate real adapters');Check(TLanExchangeTransport.ValidEndpoint('https://'+Item.Broadcast+':48572'),'Private directed broadcast');end;
 SetLength(Addresses,1);Addresses[0].IP:='127.0.0.1';Addresses[0].Broadcast:='127.0.0.1';
 Listener:=TLanExchangeDiscovery.Create(B,48592,function(const ID:string):string begin if ID=A then Result:=Secret else Result:='';end,48594,Addresses);
 Finder:=TLanExchangeDiscovery.Create(A,48591,function(const ID:string):string begin if ID=B then Result:=Secret else Result:='';end,48594,Addresses);
 Listener.Enable(True);Found:=Finder.FindPeer(B,Secret);Check((Length(Found)=1) and (Found[0]='https://127.0.0.1:48592'),'Real UDP exchange');
 Found:=Finder.FindPeer(B,TExchangeData.RandomSecret);Check(Length(Found)=0,'Wrong key cannot discover partner');
 Listener.Enable(False);Found:=Finder.FindPeer(B,Secret);Check(Length(Found)=0,'Disabled exchange does not respond');Listener:=nil;Finder:=nil;
 WriteLn('PASS authenticated UDP discovery, private interfaces, replay/tamper rejection and off switch');
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
