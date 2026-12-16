unit uExchangeTransport;
interface
uses System.SysUtils,System.JSON;
type
 IExchangeTransport=interface
 ['{DDA6A83D-71DE-4E36-AB76-A49062B18980}']
  function Request(const Endpoint,Pin,Credential,Route:string;Body:TJSONObject):TJSONObject;
 end;
 TLanExchangeTransport=class(TInterfacedObject,IExchangeTransport)
 public
  class function ValidEndpoint(const Value:string):Boolean;static;
  class function CertificatePin(const FileName:string):string;static;
  function Request(const Endpoint,Pin,Credential,Route:string;Body:TJSONObject):TJSONObject;
 end;
implementation
uses System.Classes,System.IOUtils,System.RegularExpressions,System.NetEncoding,System.DateUtils,
 IdHTTP,IdSecOpenSSL,IdSecOpenSSLOptions,IdSecOpenSSLX509,Openssl_x509,uExchangeData;
type
 TBoundedResponse=class(TStringStream)
 public function Write(const Buffer;Count:LongInt):LongInt;override;
 end;
 TPinnedConnection=class
  Pin:string;Verified:Boolean;
  function Verify(Certificate:TIdX509;AOk:Boolean;ADepth,AError:Integer):Boolean;
 end;
function TBoundedResponse.Write(const Buffer;Count:LongInt):LongInt;
begin if Position+Count>1024*1024 then raise EExchange.Create('invalid_response');Result:=inherited;end;
function TPinnedConnection.Verify(Certificate:TIdX509;AOk:Boolean;ADepth,AError:Integer):Boolean;
begin
 Result:=(ADepth=0) and (Certificate<>nil) and (Length(Pin)=64);
 if Result then Result:=SameText(TRegEx.Replace(Certificate.Fingerprints.SHA256AsString,'[^0-9a-fA-F]',''),Pin);
 // Check BOTH date limits directly in OpenSSL. Its ASN.1 time representation
 // must not pass through the Delphi wrapper's platform-dependent date decoder.
 // -1 means before/equal, +1 after, 0 is an error and must fail closed.
 if Result then Result:=(X509_cmp_current_time(X509_get0_notBefore(Certificate.Certificate))=-1) and
   (X509_cmp_current_time(X509_get0_notAfter(Certificate.Certificate))=1);
 Verified:=Result;
end;
class function TLanExchangeTransport.ValidEndpoint(const Value:string):Boolean;
var M:TMatch;Parts:TArray<string>;A,B,Port:Integer;
begin
 Result:=False;M:=TRegEx.Match(Value,'\Ahttps://([0-9]{1,3}(?:\.[0-9]{1,3}){3}):([0-9]{1,5})\z');if not M.Success then Exit;
 Parts:=M.Groups[1].Value.Split(['.']);for var Part in Parts do if not TryStrToInt(Part,A) or (A<0) or (A>255) then Exit;
 A:=StrToInt(Parts[0]);B:=StrToInt(Parts[1]);Port:=StrToInt(M.Groups[2].Value);
 Result:=(Port>0) and (Port<=65535) and ((A=10) or (A=127) or ((A=192) and (B=168)) or ((A=172) and (B>=16) and (B<=31)));
end;
class function TLanExchangeTransport.CertificatePin(const FileName:string):string;
var M:TMatch;
begin
 M:=TRegEx.Match(TFile.ReadAllText(FileName),'-----BEGIN CERTIFICATE-----(.*?)-----END CERTIFICATE-----',[roSingleLine]);
 if not M.Success then raise EExchange.Create('certificate_missing');
 Result:=TExchangeData.Digest(TNetEncoding.Base64.DecodeStringToBytes(TRegEx.Replace(M.Groups[1].Value,'\s','')));
end;
function TLanExchangeTransport.Request(const Endpoint,Pin,Credential,Route:string;Body:TJSONObject):TJSONObject;
var HTTP:TIdHTTP;SSL:TIdSecIOHandlerSocketOpenSSL;Verifier:TPinnedConnection;Stream:TStringStream;Received:TBoundedResponse;Text:string;Value:TJSONValue;
begin
 if not ValidEndpoint(Endpoint) or not TRegEx.IsMatch(Pin,'\A[a-fA-F0-9]{64}\z') or not Route.StartsWith('/v1/') then raise EExchange.Create('invalid_endpoint');
 if not TRegEx.IsMatch(Credential,'\A[A-Za-z0-9+/]{43}=\z') then raise EExchange.Create('unauthorized');
 HTTP:=TIdHTTP.Create(nil);SSL:=TIdSecIOHandlerSocketOpenSSL.Create(nil);Verifier:=TPinnedConnection.Create;
 try
  Verifier.Pin:=Pin;SSL.SSLOptions.SSLVersions:=[sslvTLSv1_2,sslvTLSv1_3];SSL.SSLOptions.VerifyMode:=[sslvrfPeer];SSL.OnVerifyPeer:=Verifier.Verify;
  HTTP.IOHandler:=SSL;HTTP.HandleRedirects:=False;HTTP.ConnectTimeout:=2000;if Route='/v1/ping' then HTTP.ReadTimeout:=2500 else HTTP.ReadTimeout:=15000;
  HTTP.Request.ContentType:='application/json';HTTP.Request.CharSet:='utf-8';HTTP.Request.Accept:='application/json';HTTP.Request.CustomHeaders.Values['X-MailNotes-Exchange-Key']:=Credential;
  Stream:=TStringStream.Create(Body.ToJSON,TEncoding.UTF8);
  Received:=TBoundedResponse.Create('',TEncoding.UTF8);
  try HTTP.Post(Endpoint+Route,Stream,Received);Text:=Received.DataString;finally Received.Free;Stream.Free;end;
  if not Verifier.Verified then raise EExchange.Create('untrusted_device');
  if Length(Text)>1024*1024 then raise EExchange.Create('invalid_response');Value:=TJSONObject.ParseJSONValue(Text);
  if not (Value is TJSONObject) then begin Value.Free;raise EExchange.Create('invalid_response');end;Result:=TJSONObject(Value);
 finally HTTP.Free;SSL.Free;Verifier.Free;end;
end;
end.
