unit uExchangeIdentity;
interface
procedure EnsureExchangeCertificate(const Root:string;out CertFile,KeyFile:string);
{$IFDEF MAILNOTES_EXCHANGE_TEST}
procedure CreateTestExchangeCertificate(const Root:string;out CertFile,KeyFile:string;BeforeSeconds,AfterSeconds:Integer);
{$ENDIF}
implementation
uses System.SysUtils,System.IOUtils,Openssl_types,Openssl_evp,Openssl_x509,Openssl_asn1,Openssl_pem,Openssl_bio,uExchangeData
{$IFNDEF MSWINDOWS},Posix.SysStat{$ENDIF};
procedure CreateCertificate(const Root:string;out CertFile,KeyFile:string;BeforeSeconds,AfterSeconds:Integer);
var Context:PEVP_PKEY_CTX;Key:PEVP_PKEY;Cert:PX509;Output:PBIO;TempCert,TempKey:string;
 procedure Require(Value:Boolean);begin if not Value then raise EExchange.Create('identity_unavailable');end;
 procedure SetTime(Value:PASN1_TIME;Seconds:Integer);
 var Days,Remainder:Integer;
 begin
  Days:=Seconds div 86400;Remainder:=Seconds mod 86400;if Remainder<0 then begin Dec(Days);Inc(Remainder,86400);end;
  // The bundled header declares C long offset_sec as a 32-bit integer.
  // On Darwin a negative value would be zero-extended into a 64-bit long.
  // Use the correctly-sized day argument and a nonnegative second remainder.
  Require(X509_time_adj_ex(Value,Days,Remainder,nil)<>nil);
 end;
begin
 TDirectory.CreateDirectory(Root);CertFile:=TPath.Combine(Root,'device-cert.pem');KeyFile:=TPath.Combine(Root,'device-key.pem');
 if TFile.Exists(CertFile) and TFile.Exists(KeyFile) then Exit;
 // Never silently replace an existing device key: trusted peers pin its certificate.
 if TFile.Exists(CertFile) or TFile.Exists(KeyFile) then raise EExchange.Create('identity_incomplete');
 Context:=nil;Key:=nil;Cert:=nil;Output:=nil;TempCert:=CertFile+'.tmp';TempKey:=KeyFile+'.tmp';
 try
  Context:=EVP_PKEY_CTX_new_id(EVP_PKEY_ED25519,nil);Require(Context<>nil);Require(EVP_PKEY_keygen_init(Context)=1);Require(EVP_PKEY_keygen(Context,@Key)=1);
  Cert:=X509_new;Require(Cert<>nil);Require(X509_set_version(Cert,2)=1);Require(ASN1_INTEGER_set(X509_get_serialNumber(Cert),1)=1);
  SetTime(X509_getm_notBefore(Cert),BeforeSeconds);SetTime(X509_getm_notAfter(Cert),AfterSeconds);
  Require(X509_set_pubkey(Cert,Key)=1);Require(X509_NAME_add_entry_by_txt(X509_get_subject_name(Cert),'CN',MBSTRING_ASC,PByte(PAnsiChar(AnsiString('MailNotes device'))),-1,-1,0)=1);
  Require(X509_set_issuer_name(Cert,X509_get_subject_name(Cert))=1);Require(X509_sign(Cert,Key,nil)>0);
  Output:=BIO_new_file(PAnsiChar(UTF8String(TempKey)),'wb');Require(Output<>nil);Require(PEM_write_bio_PrivateKey(Output,Key,nil,nil,0,nil,nil)=1);BIO_free(Output);Output:=nil;
  {$IFNDEF MSWINDOWS}Require(chmod(PAnsiChar(UTF8String(TempKey)),$180)=0);{$ENDIF}
  Output:=BIO_new_file(PAnsiChar(UTF8String(TempCert)),'wb');Require(Output<>nil);Require(PEM_write_bio_X509(Output,Cert)=1);BIO_free(Output);Output:=nil;
  TFile.Move(TempKey,KeyFile);TFile.Move(TempCert,CertFile);
 finally
  if Output<>nil then BIO_free(Output);if Cert<>nil then X509_free(Cert);if Key<>nil then EVP_PKEY_free(Key);if Context<>nil then EVP_PKEY_CTX_free(Context);
  if TFile.Exists(TempKey) then TFile.Delete(TempKey);if TFile.Exists(TempCert) then TFile.Delete(TempCert);
 end;
end;
procedure EnsureExchangeCertificate(const Root:string;out CertFile,KeyFile:string);
begin CreateCertificate(Root,CertFile,KeyFile,-300,10*365*24*60*60);end;
{$IFDEF MAILNOTES_EXCHANGE_TEST}
procedure CreateTestExchangeCertificate(const Root:string;out CertFile,KeyFile:string;BeforeSeconds,AfterSeconds:Integer);
begin CreateCertificate(Root,CertFile,KeyFile,BeforeSeconds,AfterSeconds);end;
{$ENDIF}
end.
