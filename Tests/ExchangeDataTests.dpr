program ExchangeDataTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,System.NetEncoding,uExchangeData,uStickyNotes;
procedure Check(Condition:Boolean;const MessageText:string);begin if not Condition then raise Exception.Create(MessageText);end;
var Root,Sender,Recipient,ID,Hash:string;Store:TExchangeData;P,D:TJSONObject;Failed:Boolean;IDs:TArray<string>;
begin
 try
  Root:=ParamStr(1);if Root='' then raise Exception.Create('Isolated root required');Sender:=TExchangeData.NewID;Recipient:=TExchangeData.NewID;Store:=TExchangeData.Create(Root);
  try
   Check(Length(TNetEncoding.Base64.DecodeStringToBytes(TExchangeData.RandomSecret))=32,'Strong secret length');
   ID:=TExchangeData.NewID;P:=TJSONObject.Create.AddPair('format','mailnotes-note').AddPair('version',TJSONNumber.Create(1)).AddPair('id',ID).AddPair('sender',Sender).AddPair('recipient',Recipient)
    .AddPair('title','Test title').AddPair('content','Original **content**').AddPair('links','').AddPair('color','white').AddPair('images',TJSONArray.Create).AddPair('documents',TJSONArray.Create);
   try
    TExchangeData.ValidatePackage(P);TStickyNotes.SetValue(P,'reminderUtc',TJSONString.Create('not-a-date'));Failed:=False;try TExchangeData.ValidatePackage(P);except Failed:=True;end;Check(Failed,'Reject invalid reminder time');TStickyNotes.SetValue(P,'reminderUtc',TJSONString.Create(''));
    Store.Queue(P,Recipient);TStickyNotes.SetValue(P,'content',TJSONString.Create('Changed original'));
    D:=Store.Load('outbox',ID);try Check(D.GetValue<TJSONObject>('package').GetValue<string>('content')='Original **content**','Queued copy is immutable');finally D.Free;end;
    Store.Free;Store:=TExchangeData.Create(Root);IDs:=Store.Due;Check((Length(IDs)=1) and (IDs[0]=ID),'Offline queue survives restart');
    Store.Retry(ID,False,'unreachable');D:=Store.Load('outbox',ID);try Check((D.GetValue<string>('status')='queued') and (D.GetValue<Integer>('attempts')=1),'Failed delivery remains queued');finally D.Free;end;
    Store.Retry(ID,True,'');Check(Length(Store.Due)=0,'Acknowledged packet not sent again');
    Hash:=TExchangeData.Digest(TEncoding.UTF8.GetBytes(P.ToJSON));Store.Receipt(ID,Sender,Hash,ID);Store.Free;Store:=TExchangeData.Create(Root);
    Check(Store.Received(ID,Sender,Hash)=ID,'Persistent receipt confirms retry without importing again');
    Failed:=False;try Store.Received(ID,Sender,'different');except Failed:=True;end;Check(Failed,'ID collision with changed payload rejected');
    TStickyNotes.SetValue(P,'id',TJSONString.Create(TExchangeData.NewID));ID:=Store.Queue(P,Recipient);Store.Cancel(ID);Check(Length(Store.Due)=0,'Cancelled item not retried');
    var B:=TJSONObject.Create.AddPair('id',TExchangeData.NewID).AddPair('name','../escape.txt').AddPair('sha256',TExchangeData.Digest(nil)).AddPair('data','');
    P.GetValue<TJSONArray>('documents').AddElement(B);Failed:=False;try TExchangeData.ValidatePackage(P);except Failed:=True;end;Check(Failed,'Reject unsafe recipient file names');
    TStickyNotes.SetValue(B,'name',TJSONString.Create('valid.txt'));TStickyNotes.SetValue(B,'sha256',TJSONString.Create('bad'));Failed:=False;try TExchangeData.ValidatePackage(P);except Failed:=True;end;Check(Failed,'Reject changed attachment bytes');
   finally P.Free;end;
   WriteLn('PASS immutable outbox, offline restart, retry/ack/cancel, persistent deduplication and packet/path validation');
  finally Store.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
