program ExchangeNetworkProbe;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,uExchangeData,uExchangeTransport,IdHTTP;
var Body,Reply:TJSONObject;Transport:IExchangeTransport;Endpoint,Pin:string;
begin
 try
  Endpoint:=ParamStr(1);Pin:=TLanExchangeTransport.CertificatePin(ParamStr(2));Transport:=TLanExchangeTransport.Create;Body:=TJSONObject.Create;
  try
   try Reply:=Transport.Request(Endpoint,Pin,TExchangeData.RandomSecret,'/v1/probe',Body);Reply.Free;
   except on E:EIdHTTPProtocolException do begin
    if (E.ErrorCode<>400) or not E.ErrorMessage.Contains('unsupported_route') then raise;
    WriteLn('PASS strict pinned TLS to running agent; expected probe rejection; no pairing or note changes');Exit;
   end;end;
   raise Exception.Create('Unexpected probe response');
  finally Body.Free;Transport:=nil;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
