unit uExchangeData;
interface
uses System.SysUtils,System.Classes,System.JSON,System.Generics.Collections,uStickyNotes;
const ExchangeProtocol=1;ExchangeMaxBytes=25*1024*1024;ExchangeMaxBody=36*1024*1024;
type
 EExchange=class(Exception);
 TExchangeData=class
 private FRoot:string;FLock:TObject;
  function Directory(const Name:string):string;
 public
  constructor Create(const Root:string);destructor Destroy;override;
  class function NewID:string;static;
  class function ValidID(const ID:string):Boolean;static;
  class function UTC:string;static;
  class function Digest(const Bytes:TBytes):string;static;
  class function RandomSecret:string;static;
  class function ReadObject(const FileName:string):TJSONObject;static;
  class procedure WriteObject(const FileName:string;Value:TJSONObject);static;
  class function MakePackage(Store:TStickyNotes;const SourceID,SenderID,RecipientID:string;const Documents:TArray<string>):TJSONObject;static;
  class procedure ValidatePackage(Package:TJSONObject);static;
  function Queue(Package:TJSONObject;const ContactID:string):string;
  function List(const Kind:string):TJSONArray;
  function Load(const Kind,ID:string;IncludePackage:Boolean=True):TJSONObject;
  procedure Save(const Kind,ID:string;Value:TJSONObject);
  function Due:TArray<string>;
  procedure Retry(const ID:string;Success:Boolean;const ErrorCode:string);
  procedure Cancel(const ID:string);
  procedure Receipt(const PacketID,SenderID,Hash,NoteID:string);
  function Received(const PacketID,SenderID,Hash:string):string;
  property Root:string read FRoot;
  property Lock:TObject read FLock;
 end;
implementation
uses System.StrUtils,System.IOUtils,System.Hash,System.NetEncoding,System.RegularExpressions,System.DateUtils,uDatabase,uStickyPolicy
{$IFDEF MSWINDOWS},Winapi.Windows{$ELSE},Posix.SysStat{$ENDIF};
{$IFDEF MSWINDOWS}
function BCryptGenRandom(Algorithm:Pointer;Buffer:Pointer;Length,Flags:Cardinal):LongInt;stdcall;external 'bcrypt.dll';
{$ELSE}
function SecRandomCopyBytes(Random:Pointer;Count:NativeUInt;Bytes:Pointer):Integer;cdecl;external '/System/Library/Frameworks/Security.framework/Security';
{$ENDIF}
class function TExchangeData.NewID:string;
begin Result:=LowerCase(TGUID.NewGuid.ToString).Trim(['{','}']);end;
class function TExchangeData.ValidID(const ID:string):Boolean;
begin Result:=TRegEx.IsMatch(ID,'\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z');end;
class function TExchangeData.UTC:string;
begin Result:=DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True);end;
class function TExchangeData.Digest(const Bytes:TBytes):string;
var Hash:THashSHA2;
begin Hash:=THashSHA2.Create;Hash.Update(Bytes);Result:=LowerCase(Hash.HashAsString);end;
class function TExchangeData.RandomSecret:string;
var Bytes:TBytes;
begin
 SetLength(Bytes,32);
{$IFDEF MSWINDOWS}if BCryptGenRandom(nil,@Bytes[0],Length(Bytes),2)<>0 then raise EExchange.Create('random_unavailable');
{$ELSE}if SecRandomCopyBytes(nil,Length(Bytes),@Bytes[0])<>0 then raise EExchange.Create('random_unavailable');{$ENDIF}
 Result:=TNetEncoding.Base64.EncodeBytesToString(Bytes).Replace(#13,'').Replace(#10,'');
end;
constructor TExchangeData.Create(const Root:string);
begin inherited Create;FRoot:=TPath.GetFullPath(Root);FLock:=TObject.Create;TDirectory.CreateDirectory(FRoot);{$IFNDEF MSWINDOWS}chmod(PAnsiChar(UTF8String(FRoot)),$1C0);{$ENDIF}end;
destructor TExchangeData.Destroy;begin FLock.Free;inherited;end;
function TExchangeData.Directory(const Name:string):string;
begin if not MatchText(Name,['outbox','inbox','contacts','requests','packages']) then raise EExchange.Create('invalid_collection');Result:=TPath.Combine(FRoot,Name);TDirectory.CreateDirectory(Result);end;
class function TExchangeData.ReadObject(const FileName:string):TJSONObject;
var Value:TJSONValue;
begin
 if TFile.GetSize(FileName)>ExchangeMaxBody then raise EExchange.Create('package_too_large');
 Value:=TJSONObject.ParseJSONValue(TFile.ReadAllText(FileName,TEncoding.UTF8));
 if not (Value is TJSONObject) then begin Value.Free;raise EExchange.Create('invalid_package');end;Result:=TJSONObject(Value);
end;
class procedure TExchangeData.WriteObject(const FileName:string;Value:TJSONObject);
var Temp:string;
begin
 Temp:=FileName+'.'+NewID+'.tmp';
 try
  TFile.WriteAllText(Temp,Value.ToJSON,TEncoding.UTF8);
{$IFDEF MSWINDOWS}if not MoveFileEx(PChar(Temp),PChar(FileName),MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
{$ELSE}chmod(PAnsiChar(UTF8String(Temp)),$180);if not RenameFile(Temp,FileName) then RaiseLastOSError;{$ENDIF}
 finally if TFile.Exists(Temp) then TFile.Delete(Temp);end;
end;
class function TExchangeData.MakePackage(Store:TStickyNotes;const SourceID,SenderID,RecipientID:string;const Documents:TArray<string>):TJSONObject;
var Doc,Latest:TJSONObject;Images,Files:TJSONArray;Bytes:TBytes;Total:Int64;
 procedure AddBlob(A:TJSONArray;const ID,Name,Media:string;const Data:TBytes);
 begin
  Inc(Total,Length(Data));if Total>ExchangeMaxBytes then raise EExchange.Create('package_too_large');
  A.AddElement(TJSONObject.Create.AddPair('id',ID).AddPair('name',Name).AddPair('mediaType',Media).AddPair('sha256',Digest(Data)).AddPair('data',TNetEncoding.Base64.EncodeBytesToString(Data)));
 end;
begin
 Doc:=Store.Get(SourceID);Result:=nil;
 try
 try
  Images:=TJSONArray.Create;Files:=TJSONArray.Create;Total:=0;
  Result:=TJSONObject.Create.AddPair('format','mailnotes-note').AddPair('version',TJSONNumber.Create(1)).AddPair('id',NewID)
   .AddPair('sourceNote',SourceID).AddPair('sender',SenderID).AddPair('recipient',RecipientID).AddPair('createdUtc',UTC)
   .AddPair('title',Doc.GetValue<string>('title','')).AddPair('content',Doc.GetValue<string>('content',''))
   .AddPair('collapsed',TJSONBool.Create(Doc.GetValue<Boolean>('collapsed',False))).AddPair('links',Doc.GetValue<string>('links','')).AddPair('reminderUtc',Doc.GetValue<string>('reminderUtc','')).AddPair('color',Doc.GetValue<string>('color','white')).AddPair('images',Images).AddPair('documents',Files);
  for var Image in Doc.GetValue<TJSONArray>('images') do begin
   var ID:=Image.GetValue<string>('imageId');var Data:=Store.Image(SourceID,ID);AddBlob(Images,ID,'',Data.MediaType,Data.Data);
  end;
  for var ID in Documents do begin
   var Found:=False;var Links:=Doc.GetValue<TJSONArray>('fileLinks',nil);
   if Links<>nil then for var Link in Links do if Link.GetValue<string>('id')=ID then begin
    var Path:=Link.GetValue<string>('path');var Stream:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
    try if Stream.Size>ExchangeMaxBytes-Total then raise EExchange.Create('package_too_large');SetLength(Bytes,Stream.Size);if Length(Bytes)>0 then Stream.ReadBuffer(Bytes[0],Length(Bytes));finally Stream.Free;end;
    AddBlob(Files,NewID,Link.GetValue<string>('name',TPath.GetFileName(Path)),'application/octet-stream',Bytes);Found:=True;Break;
   end;
   if not Found then raise EExchange.Create('document_not_found');
  end;
  Latest:=Store.Get(SourceID);try if Latest.GetValue<Int64>('revision')<>Doc.GetValue<Int64>('revision') then raise EExchange.Create('note_changed');finally Latest.Free;end;
  ValidatePackage(Result);
 except Result.Free;Result:=nil;raise;end;
 finally Doc.Free;end;
end;
class procedure TExchangeData.ValidatePackage(Package:TJSONObject);
var Total:Int64;IDs:TDictionary<string,Boolean>;
begin
 if Length(TEncoding.UTF8.GetBytes(Package.ToJSON))>ExchangeMaxBody then raise EExchange.Create('package_too_large');
 if (Package.GetValue<string>('format','')<>'mailnotes-note') or (Package.GetValue<Integer>('version',0)<>1) then raise EExchange.Create('unsupported_package');
 for var Key in ['id','sender','recipient'] do if not ValidID(Package.GetValue<string>(Key,'')) then raise EExchange.Create('invalid_package');
 if (Length(Package.GetValue<string>('title',''))>2048) or (Length(Package.GetValue<string>('content',''))>1024*1024) or (Length(Package.GetValue<string>('links',''))>256*1024) or not TStickyNotes.ValidColor(Package.GetValue<string>('color','white')) then raise EExchange.Create('invalid_package');
 try TStickyPolicy.NormalizeUTC(Package.GetValue<string>('reminderUtc',''));except raise EExchange.Create('invalid_package');end;
 if (Package.GetValue('collapsed')<>nil) and not (Package.GetValue('collapsed') is TJSONBool) then raise EExchange.Create('invalid_package');
 Total:=0;IDs:=TDictionary<string,Boolean>.Create;
 try for var Kind in ['images','documents'] do begin
  var A:=Package.GetValue<TJSONArray>(Kind,nil);if (A=nil) or (A.Count>100) then raise EExchange.Create('invalid_package');
  for var Blob in A do begin
   var ID:=Blob.GetValue<string>('id','');if not ValidID(ID) or IDs.ContainsKey(ID) then raise EExchange.Create('invalid_package');IDs.Add(ID,True);
   var Encoded:=Blob.GetValue<string>('data','');if Length(Encoded)>ExchangeMaxBody then raise EExchange.Create('package_too_large');
   var Data:=TNetEncoding.Base64.DecodeStringToBytes(Encoded);Inc(Total,Length(Data));if Total>ExchangeMaxBytes then raise EExchange.Create('package_too_large');
   if Digest(Data)<>Blob.GetValue<string>('sha256','') then raise EExchange.Create('checksum_mismatch');
   if Kind='documents' then begin
    var Name:=Blob.GetValue<string>('name','');if (Name='') or (Length(Name)>200) or (Name='.') or (Name='..') or TRegEx.IsMatch(Name,'[\x00-\x1f<>:"/\\|?*]') or TRegEx.IsMatch(Name,'\A(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|\z)',[roIgnoreCase]) or Name.EndsWith('.') or Name.EndsWith(' ') then raise EExchange.Create('invalid_filename');
   end else begin
    var Mime:=Blob.GetValue<string>('mediaType','');
    if Mime='image/png' then begin if (Length(Data)<8) or (Data[0]<>$89) or (Data[1]<>$50) or (Data[2]<>$4E) or (Data[3]<>$47) then raise EExchange.Create('invalid_image');end
    else if Mime='image/jpeg' then begin if (Length(Data)<3) or (Data[0]<>$FF) or (Data[1]<>$D8) or (Data[2]<>$FF) then raise EExchange.Create('invalid_image');end else raise EExchange.Create('invalid_image');
   end;
  end;
 end;finally IDs.Free;end;
end;
function TExchangeData.Queue(Package:TJSONObject;const ContactID:string):string;
var RecordValue:TJSONObject;
begin
 ValidatePackage(Package);Result:=Package.GetValue<string>('id');
 TMonitor.Enter(FLock);
 try
  if TFile.Exists(TPath.Combine(Directory('packages'),Result+'.json')) then raise EExchange.Create('duplicate_packet');
  Save('packages',Result,Package);
  RecordValue:=TJSONObject.Create.AddPair('id',Result).AddPair('contact',ContactID).AddPair('title',Package.GetValue<string>('title',''))
   .AddPair('status','queued').AddPair('attempts',TJSONNumber.Create(0)).AddPair('nextUtc','').AddPair('error','');
  try Save('outbox',Result,RecordValue);finally RecordValue.Free;end;
 finally TMonitor.Exit(FLock);end;
end;
function TExchangeData.List(const Kind:string):TJSONArray;
begin
 Result:=TJSONArray.Create;TMonitor.Enter(FLock);
 try try for var FileName in TDirectory.GetFiles(Directory(Kind),'*.json') do begin
  if not ValidID(TPath.GetFileNameWithoutExtension(FileName)) then Continue;
  try var RecordValue:=ReadObject(FileName);Result.AddElement(RecordValue);except end;
 end;except Result.Free;raise;end;finally TMonitor.Exit(FLock);end;
end;
function TExchangeData.Load(const Kind,ID:string;IncludePackage:Boolean):TJSONObject;
begin
 if not ValidID(ID) then raise EExchange.Create('invalid_id');TMonitor.Enter(FLock);
 try
  Result:=ReadObject(TPath.Combine(Directory(Kind),ID+'.json'));
  try if (Kind='outbox') and IncludePackage then Result.AddPair('package',Load('packages',ID));except Result.Free;raise;end;
 finally TMonitor.Exit(FLock);end;
end;
procedure TExchangeData.Save(const Kind,ID:string;Value:TJSONObject);
var Pair:TJSONPair;
begin
 if not ValidID(ID) then raise EExchange.Create('invalid_id');TMonitor.Enter(FLock);
 try
  Pair:=nil;if Kind='outbox' then Pair:=Value.RemovePair('package');
  try WriteObject(TPath.Combine(Directory(Kind),ID+'.json'),Value);finally if Pair<>nil then Value.AddPair(Pair);end;
 finally TMonitor.Exit(FLock);end;
end;
function TExchangeData.Due:TArray<string>;
var A:TJSONArray;
begin
 Result:=nil;A:=List('outbox');try for var D in A do if MatchText(D.GetValue<string>('status'),['queued','sending']) and (D.GetValue<string>('nextUtc','')<=UTC) then Result:=Result+[D.GetValue<string>('id')];finally A.Free;end;
end;
procedure TExchangeData.Retry(const ID:string;Success:Boolean;const ErrorCode:string);
var D:TJSONObject;
begin
 TMonitor.Enter(FLock);try D:=Load('outbox',ID,False);try
  if D.GetValue<string>('status')='cancelled' then Exit;
  TStickyNotes.SetValue(D,'status',TJSONString.Create(IfThen(Success,'delivered','queued')));
  TStickyNotes.SetValue(D,'error',TJSONString.Create(ErrorCode));TStickyNotes.SetValue(D,'attempts',TJSONNumber.Create(D.GetValue<Integer>('attempts',0)+1));
  TStickyNotes.SetValue(D,'nextUtc',TJSONString.Create(DateToISO8601(TTimeZone.Local.ToUniversalTime(Now)+30/SecsPerDay,True)));Save('outbox',ID,D);
 finally D.Free;end;finally TMonitor.Exit(FLock);end;
end;
procedure TExchangeData.Cancel(const ID:string);
var D:TJSONObject;
begin
 TMonitor.Enter(FLock);try D:=Load('outbox',ID,False);try
  if D.GetValue<string>('status')<>'queued' then raise EExchange.Create('already_sending');TStickyNotes.SetValue(D,'status',TJSONString.Create('cancelled'));Save('outbox',ID,D);
 finally D.Free;end;finally TMonitor.Exit(FLock);end;
end;
procedure TExchangeData.Receipt(const PacketID,SenderID,Hash,NoteID:string);
var D:TJSONObject;
begin
 D:=TJSONObject.Create.AddPair('id',PacketID).AddPair('sender',SenderID).AddPair('sha256',Hash).AddPair('noteId',NoteID).AddPair('receivedUtc',UTC);
 try Save('inbox',PacketID,D);finally D.Free;end;
end;
function TExchangeData.Received(const PacketID,SenderID,Hash:string):string;
var D:TJSONObject;
begin
 Result:='';if not ValidID(PacketID) or not ValidID(SenderID) then raise EExchange.Create('invalid_id');TMonitor.Enter(FLock);
 try if not TFile.Exists(TPath.Combine(Directory('inbox'),PacketID+'.json')) then Exit;D:=Load('inbox',PacketID);
 try if (D.GetValue<string>('sender')<>SenderID) or (D.GetValue<string>('sha256')<>Hash) then raise EExchange.Create('packet_conflict');Result:=D.GetValue<string>('noteId');finally D.Free;end;
 finally TMonitor.Exit(FLock);end;
end;
end.
