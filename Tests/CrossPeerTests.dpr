program CrossPeerTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.NetEncoding,
uExchangeIdentity,uExchangeData,uExchangeService,uStickyNotes;
procedure Check(Value:Boolean;const MessageText:string);begin if not Value then raise Exception.Create(MessageText);end;
var Root,Host,Mode,Shared,Cert,Key,Source,FileID,Recipient,ID:string;Store:TStickyNotes;Service:TExchangeService;D,P:TJSONObject;Success:Boolean;
begin
 try
  Mode:=ParamStr(1);Root:=ParamStr(2);Host:=ParamStr(3);Shared:=ParamStr(4);Check((Root<>'') and (Shared<>''),'Own isolated roots required');TDirectory.CreateDirectory(Root);TDirectory.CreateDirectory(Shared);
  EnsureExchangeCertificate(TPath.Combine(Root,'exchange'),Cert,Key);Store:=TStickyNotes.Create(TPath.Combine(Root,'notes'));Service:=nil;
  try
   Service:=TExchangeService.Create(TPath.Combine(Root,'exchange'),Cert,Key,
    function(Packet:TJSONObject;const Peer,Hash:string):string
    begin Result:=Store.ImportExchange(Packet,Peer,Hash);TFile.WriteAllText(TPath.Combine(Shared,'received.txt'),Result);end,48588,nil,False);
   Service.Configure('Own '+Mode+' test',Host);
   if Mode='receive' then begin
    TFile.WriteAllText(TPath.Combine(Shared,'invitation.txt'),Service.Invitation);WriteLn('READY');
    for var I:=1 to 1800 do begin if TFile.Exists(TPath.Combine(Shared,'stop.txt')) then Break;Sleep(100);end;
    var Items:=Store.List;try Check(Items.Count=1,'Exactly one received copy');ID:=Items.Items[0].GetValue<string>('id');finally Items.Free;end;
    D:=Store.Get(ID);try Check(D.GetValue<string>('content').StartsWith('Cross-platform **copy**'),'Content preserved');var ImageID:=D.GetValue<TJSONArray>('images').Items[0].GetValue<string>('imageId');var Image:=Store.Image(ID,ImageID);Check((Image.MediaType='image/png') and (Length(Image.Data)>8),'Embedded image preserved');var Files:=D.GetValue<TJSONArray>('fileLinks');Check(Files.Count=1,'Optional document received');Check(TFile.ReadAllText(Files.Items[0].GetValue<string>('path'))='Own cross-platform document','Document bytes');finally D.Free;end;
    WriteLn('PASS cross-platform reception and document ownership');
   end else begin
    Service.Connect(TFile.ReadAllText(TPath.Combine(Shared,'invitation.txt')).Trim);D:=Service.State;try Recipient:=D.GetValue<TJSONArray>('contacts').Items[0].GetValue<string>('id');finally D.Free;end;
    Source:=Store.CreateBlank;var ImageID:=TExchangeData.NewID;
    var Uploads:=TJSONArray.Create;Uploads.AddElement(TJSONObject.Create.AddPair('imageId',ImageID).AddPair('mediaType','image/png').AddPair('dataBase64','iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a0uUAAAAASUVORK5CYII='));
    P:=TJSONObject.Create.AddPair('expectedRevision',TJSONNumber.Create(1)).AddPair('content','Cross-platform **copy**'+sLineBreak+'![Image](mailnotes-image:'+ImageID+')').AddPair('links','').AddPair('imageUploads',Uploads);
    try D:=Store.Save(Source,P);D.Free;finally P.Free;end;
    TFile.WriteAllText(TPath.Combine(Root,'example.txt'),'Own cross-platform document');Store.AddFileLinks(Source,[TPath.Combine(Root,'example.txt')],'own-test');
    D:=Store.Get(Source);try FileID:=D.GetValue<TJSONArray>('fileLinks').Items[0].GetValue<string>('id');finally D.Free;end;
    P:=TExchangeData.MakePackage(Store,Source,Service.DeviceID,Recipient,[FileID]);try ID:=Service.Queue(P,Recipient);finally P.Free;end;
    Service.Pump;D:=Service.Data.Load('outbox',ID);try Check(D.GetValue<string>('status')='delivered','Cross-platform delivery acknowledged: '+D.ToJSON);finally D.Free;end;
    TFile.WriteAllText(TPath.Combine(Shared,'stop.txt'),'done');WriteLn('PASS cross-platform TLS pairing, independent note and optional document delivery');
   end;
  finally Service.Free;Store.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
