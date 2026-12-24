unit uFullBackup;
interface
uses System.SysUtils,uDatabase,uStickyNotes;
type
  TFullBackup=class sealed
  public
    class function CreateArchive(const Destination:string;const Capture:TProc<string>;
      Retention:Integer=0;const Prefix:string='MailNotes-'):string;static;
    class function Restore(const Source,SafetyDirectory:string;Database:TDatabase;
      Sticky:TStickyNotes;const CaptureCurrent:TProc<string>):string;static;
    class procedure ExtractAndVerify(const Source,Destination:string;Database:TDatabase);static;
  end;
implementation
uses System.Classes,System.IOUtils,System.Zip,System.JSON,System.Hash,
  System.Generics.Collections,System.Generics.Defaults,System.RegularExpressions,
  System.DateUtils,uAgentText;
function NewWork:string;
begin Result:=TPath.Combine(TPath.GetTempPath,'MailNotes-full-'+TGUID.NewGuid.ToString);TDirectory.CreateDirectory(Result);end;
procedure RemoveWork(const Path:string);
begin try if TDirectory.Exists(Path) then TDirectory.Delete(Path,True);except end;end;
procedure InvalidBackup;
begin raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));end;
function PayloadPath(const Name:string):Boolean;
const GUID='[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}';
begin
  Result:=(Name='database.sqlite') or (Name='StickyNotes/stacks.json') or TRegEx.IsMatch(Name,'\AStickyNotes/'+GUID+'/(?:note\.json|images/'+GUID+'|files/'+GUID+'(?:\.[a-zA-Z0-9]{1,20})?)\z');
end;
procedure Rotate(const Directory:string;Keep:Integer);
var Files:TArray<string>;L:TList<string>;
begin
  if Keep<=0 then Exit;L:=TList<string>.Create;
  try
    for var FileName in TDirectory.GetFiles(Directory,'MailNotes-*',TSearchOption.soTopDirectoryOnly) do
      if SameText(TPath.GetExtension(FileName),'.zip') or SameText(TPath.GetExtension(FileName),'.sqlite') then L.Add(FileName);
    Files:=L.ToArray;
  finally L.Free;end;
  TArray.Sort<string>(Files,TComparer<string>.Construct(function(const A,B:string):Integer
    begin Result:=CompareStr(TPath.GetFileNameWithoutExtension(A),TPath.GetFileNameWithoutExtension(B));end));
  for var I:=0 to Length(Files)-Keep-1 do try TFile.Delete(Files[I]);except end;
end;
class function TFullBackup.CreateArchive(const Destination:string;const Capture:TProc<string>;
  Retention:Integer;const Prefix:string):string;
var Work,Payload,Archive,Directory,Pending,Name:string;Zip:TZipFile;Manifest:TJSONObject;Entries:TJSONArray;
begin
  Directory:=TPath.GetFullPath(Destination);Work:=NewWork;Pending:='';
  try
    Payload:=TPath.Combine(Work,'payload');TDirectory.CreateDirectory(Payload);
    Capture(Payload);
    if not TFile.Exists(TPath.Combine(Payload,'database.sqlite')) then InvalidBackup;
    TStickyNotes.ValidateSnapshot(TPath.Combine(Payload,'StickyNotes'));
    Entries:=TJSONArray.Create;
    Manifest:=TJSONObject.Create.AddPair('format','mailnotes-full-backup').AddPair('version',TJSONNumber.Create(1))
      .AddPair('createdUtc',DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True))
      .AddPair('desktopNotes',TJSONBool.Create(True)).AddPair('files',Entries);
    try
      for var FileName in TDirectory.GetFiles(Payload,'*',TSearchOption.soAllDirectories) do begin
        Name:=FileName.Substring(Length(IncludeTrailingPathDelimiter(Payload))).Replace(PathDelim,'/');
        if not PayloadPath(Name) then InvalidBackup;
        Entries.AddElement(TJSONObject.Create.AddPair('path',Name).AddPair('sha256',THashSHA2.GetHashStringFromFile(FileName)));
      end;
      TFile.WriteAllText(TPath.Combine(Payload,'manifest.json'),Manifest.ToJSON,TEncoding.UTF8);
    finally Manifest.Free;end;
    Archive:=TPath.Combine(Work,'snapshot.zip');Zip:=TZipFile.Create;
    try
      Zip.Open(Archive,zmWrite);
      for var FileName in TDirectory.GetFiles(Payload,'*',TSearchOption.soAllDirectories) do begin
        Name:=FileName.Substring(Length(IncludeTrailingPathDelimiter(Payload))).Replace(PathDelim,'/');Zip.Add(FileName,Name,zcDeflate);
      end;
      Zip.Close;
    finally Zip.Free;end;
    // Publish only a complete local archive; slow/cloud I/O is outside data locks.
    TDirectory.CreateDirectory(Directory);
    Result:=TPath.Combine(Directory,Prefix+FormatDateTime('yyyy-mm-dd-hhnnss-zzz',Now)+'-'+Copy(TGUID.NewGuid.ToString,2,8)+'.zip');
    Pending:=Result+'.partial';TFile.Copy(Archive,Pending,False);
    if not SameText(THashSHA2.GetHashStringFromFile(Archive),THashSHA2.GetHashStringFromFile(Pending)) then InvalidBackup;
    TFile.Move(Pending,Result);Pending:='';Rotate(Directory,Retention);
  finally
    if (Pending<>'') and TFile.Exists(Pending) then try TFile.Delete(Pending);except end;
    RemoveWork(Work);
  end;
end;
class procedure TFullBackup.ExtractAndVerify(const Source,Destination:string;Database:TDatabase);
var Zip:TZipFile;Names,Listed:TDictionary<string,string>;Comparer:IEqualityComparer<string>;Name,Path,Hash:string;
  Manifest:TJSONObject;Value:TJSONValue;Entries:TJSONArray;
begin
  if TDirectory.Exists(Destination) and ((Length(TDirectory.GetFiles(Destination))>0) or (Length(TDirectory.GetDirectories(Destination))>0)) then InvalidBackup;
  TDirectory.CreateDirectory(Destination);
  Comparer:=TEqualityComparer<string>.Construct(
    function(const A,B:string):Boolean begin Result:=SameText(A,B);end,
    function(const Value:string):Integer begin Result:=StrToInt('$'+Copy(THashSHA2.GetHashString(LowerCase(Value)),1,7));end);
  Zip:=TZipFile.Create;Names:=TDictionary<string,string>.Create(Comparer);
  Listed:=TDictionary<string,string>.Create(Comparer);
  try
    Zip.Open(Source,zmRead);
    if (Zip.FileCount<2) or (Zip.FileCount>200000) then InvalidBackup;
    for var I:=0 to Zip.FileCount-1 do begin
      Name:=Zip.FileNames[I];
      // A deliberately narrow layout also rejects traversal, aliases and duplicate paths.
      if ((Name<>'manifest.json') and not PayloadPath(Name)) or Names.ContainsKey(Name) then InvalidBackup;
      Names.Add(Name,'');
    end;
    if not Names.ContainsKey('manifest.json') or not Names.ContainsKey('database.sqlite') then InvalidBackup;
    Zip.Extract('manifest.json',Destination,False);
    Path:=TPath.Combine(Destination,'manifest.json');if TFile.GetSize(Path)>32*1024*1024 then InvalidBackup;
    Value:=TJSONObject.ParseJSONValue(TFile.ReadAllText(Path,TEncoding.UTF8));
    if not (Value is TJSONObject) then begin Value.Free;InvalidBackup;end;
    Manifest:=TJSONObject(Value);
    try
      if (Manifest.GetValue<string>('format','')<>'mailnotes-full-backup') or
        (Manifest.GetValue<Integer>('version',0)<>1) or not Manifest.GetValue<Boolean>('desktopNotes',False) then InvalidBackup;
      Entries:=Manifest.GetValue<TJSONArray>('files',nil);if Entries=nil then InvalidBackup;
      for var Entry in Entries do begin
        Name:=Entry.GetValue<string>('path','');Hash:=Entry.GetValue<string>('sha256','');
        if not PayloadPath(Name) or not Names.ContainsKey(Name) or Listed.ContainsKey(Name) or
          not TRegEx.IsMatch(Hash,'\A[a-fA-F0-9]{64}\z') then InvalidBackup;
        Listed.Add(Name,Hash);
      end;
      if Listed.Count<>Names.Count-1 then InvalidBackup;
      TDirectory.CreateDirectory(TPath.Combine(Destination,'StickyNotes'));
      for Name in Listed.Keys do begin
        Zip.Extract(Name,Destination,True);Path:=TPath.Combine(Destination,Name.Replace('/',PathDelim));
        if not SameText(THashSHA2.GetHashStringFromFile(Path),Listed[Name]) then InvalidBackup;
      end;
      Database.VerifyBackupFile(TPath.Combine(Destination,'database.sqlite'));
      TStickyNotes.ValidateSnapshot(TPath.Combine(Destination,'StickyNotes'));
    finally Manifest.Free;end;
  finally Listed.Free;Names.Free;Zip.Free;end;
end;
class function TFullBackup.Restore(const Source,SafetyDirectory:string;Database:TDatabase;
  Sticky:TStickyNotes;const CaptureCurrent:TProc<string>):string;
var Work:string;
begin
  Work:=NewWork;
  try
    if SameText(TPath.GetExtension(Source),'.sqlite') then begin
      Database.VerifyBackupFile(Source);
      Result:=CreateArchive(SafetyDirectory,CaptureCurrent,0,'MailNotes-before-restore-');
      Database.RestoreBackup(Source);Exit;
    end;
    ExtractAndVerify(Source,Work,Database);
    Result:=CreateArchive(SafetyDirectory,CaptureCurrent,0,'MailNotes-before-restore-');
    Sticky.ReplaceSnapshot(TPath.Combine(Work,'StickyNotes'),procedure
      begin Database.RestoreBackup(TPath.Combine(Work,'database.sqlite'));end);
  finally RemoveWork(Work);end;
end;
end.
