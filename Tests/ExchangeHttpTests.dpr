program ExchangeHttpTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.NetEncoding,
{$IFDEF MACOS}FireDAC.ConsoleUI.Wait,FireDAC.Phys.SQLiteWrapper.Stat,{$ENDIF}
uReminderTargets,uAppPaths,uDatabase,uStickyNotes,uHttpServer,uExchangeData,uExchangeService,uExchangeIdentity,uExchangeReceiveSettings,IdHTTP;
procedure Check(Value:Boolean;const MessageText:string);begin if not Value then raise Exception.Create(MessageText);end;
var DB:TDatabase;Store:TStickyNotes;Server:THttpServer;Peer:TExchangeService;Client:TIdHTTP;Form:TStringList;Root,ID,Token,Cert,Key,Invite,Recipient,TransferID,LocalID,IncomingID:string;D,P:TJSONObject;Failed:Boolean;ReceiptCount:Integer;LastReceipt:TReminderTarget;
function Call(const Path:string;Status:Integer=200;Get:Boolean=False):TJSONObject;
var S:string;
begin
 Client.Request.ContentType:='application/x-www-form-urlencoded';
 try if Get then S:=Client.Get('http://127.0.0.1:48580'+Path) else S:=Client.Post('http://127.0.0.1:48580'+Path,Form);
 except on E:EIdHTTPProtocolException do begin if Client.ResponseCode<>Status then raise;S:=E.ErrorMessage;end;end;
 Check(Client.ResponseCode=Status,'HTTP status '+Path);Result:=TJSONObject.ParseJSONValue(S) as TJSONObject;
end;
procedure Incoming(const Title:string;ExpectedVisible:Boolean);
var Packet,Stored,Delivery:TJSONObject;
begin
 Packet:=TJSONObject.Create.AddPair('format','mailnotes-note').AddPair('version',TJSONNumber.Create(1)).AddPair('id',TExchangeData.NewID).AddPair('sender',Peer.DeviceID).AddPair('recipient',LocalID).AddPair('title',Title).AddPair('reminderUtc','2000-01-01T10:00:00Z').AddPair('content','Own incoming test').AddPair('links','').AddPair('color','white').AddPair('images',TJSONArray.Create).AddPair('documents',TJSONArray.Create);
 try
  var Before:=ReceiptCount;IncomingID:=Peer.Queue(Packet,LocalID);Peer.Pump;
  if Before>0 then begin Check(ReceiptCount=Before+1,'Exactly one receipt for each new import');Check((LastReceipt.Kind='received') and (LastReceipt.Title=Title) and (LastReceipt.Sender='Isolated recipient'),'Receipt carries title and paired sender');end;
  Delivery:=Peer.Data.Load('outbox',IncomingID);try Check(Delivery.GetValue<string>('status')='delivered','Incoming packet acknowledged');finally Delivery.Free;end;
  Stored:=Server.StickyStoredForTest(IncomingID);
  try Check(Stored.GetValue<Boolean>('visible')=ExpectedVisible,'Incoming appearance follows live opt-in');Check(Stored.GetValue<string>('reminderNotifiedUtc')=Stored.GetValue<string>('reminderUtc'),'Past-due copied reminder announced by receipt only');finally Stored.Free;end;
  if ExpectedVisible then begin
   var Snapshot:=Server.StickySnapshotForTest(IncomingID);Check((Snapshot.State='open') and (Snapshot.AttentionRevision>0),'Enabled reception opens the note and requests shake');
  end;
 finally Packet.Free;end;
end;
procedure Source;begin Form.Clear;Form.Values['id']:=ID;Form.Values['token']:=Token;end;
begin
 try
  Root:=GetEnvironmentVariable('MAILNOTES_TEST_ROOT');Check((Root<>'') and TAppPaths.DataDirectory.StartsWith(Root),'Isolated root required');TDirectory.CreateDirectory(TAppPaths.DataDirectory);TFile.Copy(ParamStr(1),TAppPaths.DefaultDatabaseFile,True);
  DB:=TDatabase.Create;Store:=nil;Server:=nil;Peer:=nil;Client:=nil;Form:=TStringList.Create;
  try
   DB.Open;Store:=TStickyNotes.Create(TPath.Combine(TAppPaths.DataDirectory,'StickyNotes'));ID:=Store.CreateBlank;Store.Rename(ID,'HTTP send test');Server:=THttpServer.Create(DB);Server.Start;Server.OpenStickyNote(ID);Token:=Server.StickySnapshotForTest(ID).Token;
   Client:=TIdHTTP.Create(nil);Client.ConnectTimeout:=2000;Client.ReadTimeout:=10000;
   Source;D:=Call('/sticky/exchange/invitation',400);D.Free;
   Client.Request.CustomHeaders.Values['X-MailNotes-Sticky']:='1';Form.Values['token']:='wrong';D:=Call('/sticky/exchange/invitation',400);D.Free;
   Source;Client.Request.CustomHeaders.Values['Origin']:='https://untrusted.invalid';D:=Call('/sticky/exchange/invitation',400);D.Free;Client.Request.CustomHeaders.Values['Origin']:='';
   D:=Call('/sticky/exchange/state?id='+ID+'&token='+Token,200,True);try Check(not D.GetValue<Boolean>('enabled'),'LAN listener off by default');LocalID:=D.GetValue<string>('id');finally D.Free;end;
   EnsureExchangeCertificate(TPath.Combine(Root,'peer'),Cert,Key);Peer:=TExchangeService.Create(TPath.Combine(Root,'peer'),Cert,Key,nil,48587,nil,False);Peer.Configure('Isolated recipient','127.0.0.1');Recipient:=Peer.DeviceID;
   Source;D:=Call('/sticky/exchange/invitation');try Invite:=D.GetValue<string>('code');finally D.Free;end;Peer.Connect(Invite);
   Source;Form.Values['contact']:=Recipient;D:=Call('/sticky/exchange/send');try TransferID:=D.GetValue<string>('id');finally D.Free;end;
   D:=Call('/sticky/exchange/state?id='+ID+'&token='+Token,200,True);try Check(D.GetValue<TJSONArray>('outbox').Count=1,'Local send queues copy');Check(not D.ToJSON.Contains('token'),'No credential exposure');finally D.Free;end;
   Source;Form.Values['contact']:=TExchangeData.NewID;D:=Call('/sticky/exchange/send',400);D.Free;
   Source;D:=Call('/sticky/exchange/send',400);D.Free;
   Form.Clear;D:=Call('/exchange/receive/settings',200,True);try Check(not D.GetValue<Boolean>('enabled'),'Incoming appearance opt-in defaults off');finally D.Free;end;
   Form.Values['enabled']:='1';D:=Call('/exchange/receive/settings',403);D.Free;
   Client.Request.CustomHeaders.Values['X-MailNotes-Exchange']:='1';Client.Request.CustomHeaders.Values['Origin']:='https://untrusted.invalid';D:=Call('/exchange/receive/settings',403);D.Free;Client.Request.CustomHeaders.Values['Origin']:='';
   Incoming('Opt-out copy',False);
   Check(ReceiptCount=0,'Receipt waits until tray subscribes');
   Server.SetExchangeReceivedNotifier(procedure(const Items:TReminderTargets) begin Inc(ReceiptCount,Length(Items));LastReceipt:=Items[0];end);
   Check((ReceiptCount=1) and (LastReceipt.Title='Opt-out copy') and (LastReceipt.Sender='Isolated recipient'),'Pending receipt delivered after subscriber registration');
   Form.Values['enabled']:='invalid';D:=Call('/exchange/receive/settings',400);D.Free;Check(not TExchangeReceiveSettings.Enabled,'Invalid update leaves preference unchanged');
   Form.Values['enabled']:='1';D:=Call('/exchange/receive/settings');D.Free;Check(TExchangeReceiveSettings.Enabled,'Preference persisted');
   Incoming('Opt-in copy',True);
   Form.Values['enabled']:='0';D:=Call('/exchange/receive/settings');D.Free;Incoming('Opt-out again',False);
   WriteLn('PASS incoming appearance: default off, protected setting, persistence, immediate enable/disable, new copy opened with attention');
   WriteLn('PASS local exchange API: session, origin and owner header required, listener opt-in, pairing and queued desktop copy');
  finally Client.Free;Peer.Free;Server.Free;Store.Free;DB.Free;Form.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
