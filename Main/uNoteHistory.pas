unit uNoteHistory;
interface
uses System.SysUtils, System.Classes, System.JSON, System.DateUtils, System.Hash,
  System.IniFiles, System.Math, System.NetEncoding, System.Generics.Collections, Data.DB, FireDAC.Comp.Client, uAppPaths;
type
  TVersioningSettings = record
    Enabled: Boolean;
    MaxVersionsPerNote, RetentionDays: Integer;
    function Json: string;
  end;
  TNoteHistory = class
  private
    FDB: TFDConnection;
    procedure Atomic(const Work: TProc);
    function Query(const SQL: string): TFDQuery;
    function NowUTC: string;
    procedure Refs(const Owner, Payload: string);
    procedure ResolveNumber(const ID: Integer; const Payload: string; out Number: Integer; out Stamp: string);
    procedure EnsureNumber(const ID: Integer; const Baseline: string);
    procedure FinishNumber(const ID: Integer; const Session, Baseline, Payload: string);
    procedure Archive(const NoteID: Integer; const Session, Payload: string);
  public
    constructor Create(DB: TFDConnection);
    class function Settings: TVersioningSettings; static;
    class procedure SetEnabled(const Value: Boolean); static;
    procedure EnsureSchema;
    function Capture(const NoteID: Integer): string;
    function MailIDForMessage(const MessageID:string):string;
    function NoteID(const MailID: string): Integer;
    procedure BeginEdit(const ID: Integer; const Session: string; const Baseline: string);
    procedure Observe(const ID: Integer; const Session, Baseline: string);
    procedure Touch(const ID: Integer; const Session: string);
    procedure Finish(const Session: string);
    procedure Maintain;
    procedure Suspend;
    procedure PreserveForRestore(const ID: Integer);
    procedure BeforeDelete(const ID: Integer);
    function Current(const ID: Integer): string;
    function List(const ID: Integer): string;
    function Payload(const ID: Integer; const Version: string): string;
    function Image(const Hash: string; out MediaType: string; out Bytes: TBytes): Boolean;
    procedure Prune;
  end;
implementation
function TVersioningSettings.Json: string;
begin
  Result := '{"enabled":'+LowerCase(BoolToStr(Enabled,True))+',"maxVersionsPerNote":'+MaxVersionsPerNote.ToString+',"retentionDays":'+RetentionDays.ToString+'}';
end;
constructor TNoteHistory.Create(DB: TFDConnection);
begin inherited Create; FDB:=DB; end;
procedure TNoteHistory.Atomic(const Work:TProc);
var Own:Boolean;
begin
  Own:=not FDB.InTransaction;if Own then FDB.StartTransaction;
  try Work();if Own then FDB.Commit;
  except if Own and FDB.InTransaction then FDB.Rollback;raise;end;
end;
function TNoteHistory.Query(const SQL: string): TFDQuery;
begin Result:=TFDQuery.Create(nil);Result.Connection:=FDB;Result.SQL.Text:=SQL;end;
function TNoteHistory.NowUTC: string;
begin Result:=DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True);end;
class function TNoteHistory.Settings: TVersioningSettings;
var I:TIniFile;
begin
  I:=TIniFile.Create(TAppPaths.ConfigFile);
  try
    Result.Enabled:=I.ReadBool('Versioning','Enabled',False);
    Result.MaxVersionsPerNote:=I.ReadInteger('Versioning','MaxVersionsPerNote',50);
    Result.RetentionDays:=I.ReadInteger('Versioning','RetentionDays',365);
    if (Result.MaxVersionsPerNote<>-1) and (Result.MaxVersionsPerNote<1) then Result.MaxVersionsPerNote:=50;
    if (Result.RetentionDays<>-1) and (Result.RetentionDays<1) then Result.RetentionDays:=365;
  finally I.Free;end;
end;
class procedure TNoteHistory.SetEnabled(const Value: Boolean);
var I:TIniFile;
begin
  I:=TIniFile.Create(TAppPaths.ConfigFile);
  try
    I.WriteBool('Versioning','Enabled',Value);
    if not I.ValueExists('Versioning','MaxVersionsPerNote') then I.WriteInteger('Versioning','MaxVersionsPerNote',50);
    if not I.ValueExists('Versioning','RetentionDays') then I.WriteInteger('Versioning','RetentionDays',365);
    I.UpdateFile;
  finally I.Free;end;
end;
procedure TNoteHistory.EnsureSchema;
var Q:TFDQuery;Number:Integer;Stamp:string;
begin
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS NoteHistoryNumber (NoteID INTEGER PRIMARY KEY REFERENCES Note(ID) ON DELETE CASCADE, Number INTEGER NOT NULL, PayloadHash TEXT NOT NULL, FinalizedUTC TEXT NOT NULL, LastSession TEXT NOT NULL DEFAULT '''', PreviousNumber INTEGER NOT NULL DEFAULT 0, PreviousHash TEXT NOT NULL DEFAULT '''', PreviousUTC TEXT NOT NULL DEFAULT '''')');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS NoteHistoryBlob (Hash TEXT PRIMARY KEY, MediaType TEXT NOT NULL, ImageData BLOB NOT NULL)');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS NoteHistoryVersion (ID TEXT PRIMARY KEY, NoteID INTEGER NOT NULL REFERENCES Note(ID) ON DELETE CASCADE, SessionID TEXT NOT NULL, CreatedUTC TEXT NOT NULL, Payload TEXT NOT NULL, UNIQUE(NoteID,SessionID))');
  FDB.ExecSQL('CREATE INDEX IF NOT EXISTS IX_NoteHistoryVersion_Note ON NoteHistoryVersion(NoteID,CreatedUTC)');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS NoteHistorySession (NoteID INTEGER NOT NULL REFERENCES Note(ID) ON DELETE CASCADE, SessionID TEXT NOT NULL, Baseline TEXT NOT NULL, CurrentPayload TEXT NOT NULL, Closed INTEGER NOT NULL DEFAULT 0, TouchedUTC TEXT NOT NULL, PRIMARY KEY(NoteID,SessionID))');
  FDB.ExecSQL('CREATE INDEX IF NOT EXISTS IX_NoteHistorySession_Lease ON NoteHistorySession(Closed,TouchedUTC)');
  FDB.ExecSQL('CREATE INDEX IF NOT EXISTS IX_NoteHistorySession_Session ON NoteHistorySession(SessionID)');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS NoteHistoryClose (SessionID TEXT PRIMARY KEY, ClosedUTC TEXT NOT NULL)');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS NoteHistoryBlobRef (Owner TEXT NOT NULL, Hash TEXT NOT NULL REFERENCES NoteHistoryBlob(Hash), PRIMARY KEY(Owner,Hash))');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS NoteHistoryVersionInfo (VersionID TEXT PRIMARY KEY REFERENCES NoteHistoryVersion(ID) ON DELETE CASCADE, Number INTEGER NOT NULL, FinalizedUTC TEXT NOT NULL)');
  Q:=Query('SELECT V.ID,V.NoteID,V.Payload FROM NoteHistoryVersion V LEFT JOIN NoteHistoryVersionInfo I ON I.VersionID=V.ID WHERE I.VersionID IS NULL');
  try Q.Open;while not Q.Eof do begin
    ResolveNumber(Q.Fields[1].AsInteger,Q.Fields[2].AsWideString,Number,Stamp);
    if Number>0 then FDB.ExecSQL('INSERT OR IGNORE INTO NoteHistoryVersionInfo(VersionID,Number,FinalizedUTC) VALUES(:I,:N,:T)',[Q.Fields[0].AsString,Number,Stamp]);
    Q.Next;
  end;finally Q.Free;end;
end;
function TNoteHistory.MailIDForMessage(const MessageID:string):string;
begin Result:=FDB.ExecSQLScalar('SELECT COALESCE((SELECT MailNotesID FROM Mail WHERE InternetMessageID=:M LIMIT 1),'''')',[MessageID]);end;
function TNoteHistory.NoteID(const MailID: string): Integer;
begin Result:=FDB.ExecSQLScalar('SELECT COALESCE((SELECT ID FROM Note WHERE MailNotesID=:M),0)',[MailID]);end;
function TNoteHistory.Capture(const NoteID: Integer): string;
var Q,B:TFDQuery;O,F:TJSONObject;A:TJSONArray;Bytes:TBytes;Hash:string;BlobStream:TBytesStream;
begin
  Result:=''; if NoteID=0 then Exit;
  Q:=Query('SELECT Content,Links FROM Note WHERE ID=:N AND IsDeleted=0');
  O:=TJSONObject.Create;
  try
    Q.ParamByName('N').AsInteger:=NoteID;Q.Open;if Q.Eof then Exit;
    O.AddPair('content',Q.FieldByName('Content').AsWideString);O.AddPair('links',Q.FieldByName('Links').AsString);Q.Close;
    A:=TJSONArray.Create;O.AddPair('images',A);
    Q.SQL.Text:='SELECT ImageID,MediaType,ImageData FROM NoteImages WHERE NoteID=:N ORDER BY ImageID';Q.ParamByName('N').AsInteger:=NoteID;Q.Open;
    while not Q.Eof do begin
      Bytes:=Q.FieldByName('ImageData').AsBytes;Hash:=THashSHA2.GetHashString(TNetEncoding.Base64.EncodeBytesToString(Bytes).Replace(#13,'').Replace(#10,''));
      B:=Query('INSERT OR IGNORE INTO NoteHistoryBlob(Hash,MediaType,ImageData) VALUES(:H,:M,:D)');
      try B.ParamByName('H').AsString:=Hash;B.ParamByName('M').AsString:=Q.FieldByName('MediaType').AsString;BlobStream:=TBytesStream.Create(Bytes);try B.ParamByName('D').LoadFromStream(BlobStream,ftBlob);finally BlobStream.Free;end;B.ExecSQL;finally B.Free;end;
      F:=TJSONObject.Create;F.AddPair('imageId',Q.FieldByName('ImageID').AsString);F.AddPair('hash',Hash);F.AddPair('mediaType',Q.FieldByName('MediaType').AsString);A.AddElement(F);Q.Next;
    end;Q.Close;
    A:=TJSONArray.Create;O.AddPair('fileLinks',A);Q.SQL.Text:='SELECT LinkID,Path,Platform,CreatedUTC FROM NoteFileLink WHERE NoteID=:N ORDER BY Path,Platform';Q.ParamByName('N').AsInteger:=NoteID;Q.Open;
    while not Q.Eof do begin
      F:=TJSONObject.Create;F.AddPair('path',Q.FieldByName('Path').AsString);F.AddPair('platform',Q.FieldByName('Platform').AsString);A.AddElement(F);Q.Next;
    end;
    Result:=O.ToJSON;
  finally Q.Free;O.Free;end;
end;
procedure TNoteHistory.Refs(const Owner, Payload: string);
var V:TJSONValue;A:TJSONArray;E:TJSONValue;
begin
  FDB.ExecSQL('DELETE FROM NoteHistoryBlobRef WHERE Owner=:O',[Owner]);if Payload='' then Exit;
  V:=TJSONObject.ParseJSONValue(Payload);
  try A:=TJSONObject(V).GetValue<TJSONArray>('images');for E in A do FDB.ExecSQL('INSERT OR IGNORE INTO NoteHistoryBlobRef(Owner,Hash) VALUES(:O,:H)',[Owner,E.GetValue<string>('hash')]);finally V.Free;end;
end;
procedure TNoteHistory.ResolveNumber(const ID:Integer;const Payload:string;out Number:Integer;out Stamp:string);
var Q:TFDQuery;Hash:string;
begin
  Number:=0;Stamp:='';Hash:=THashSHA2.GetHashString(Payload);
  Q:=Query('SELECT Number,PayloadHash,FinalizedUTC,PreviousNumber,PreviousHash,PreviousUTC FROM NoteHistoryNumber WHERE NoteID=:N');
  try Q.ParamByName('N').AsInteger:=ID;Q.Open;if Q.Eof then Exit;
    if Q.Fields[1].AsString=Hash then begin Number:=Q.Fields[0].AsInteger;Stamp:=Q.Fields[2].AsString;end
    else if Q.Fields[4].AsString=Hash then begin Number:=Q.Fields[3].AsInteger;Stamp:=Q.Fields[5].AsString;end;
  finally Q.Free;end;
end;
procedure TNoteHistory.EnsureNumber(const ID:Integer; const Baseline:string);
var Number:Integer;Stamp:string;
begin
  if ID=0 then Exit;
  if Baseline='' then begin Number:=0;Stamp:='';end
  else begin
    Number:=FDB.ExecSQLScalar('SELECT COUNT(*)+1 FROM NoteHistoryVersion WHERE NoteID=:N',[ID]);
    Stamp:=FDB.ExecSQLScalar('SELECT ModifiedUTC FROM Note WHERE ID=:N',[ID]);
  end;
  FDB.ExecSQL('INSERT OR IGNORE INTO NoteHistoryNumber(NoteID,Number,PayloadHash,FinalizedUTC) VALUES(:N,:V,:H,:T)',[ID,Number,THashSHA2.GetHashString(Baseline),Stamp]);
end;
procedure TNoteHistory.FinishNumber(const ID:Integer; const Session,Baseline,Payload:string);
var Q:TFDQuery;Hash,Last:string;Number,Previous:Integer;
begin
  EnsureNumber(ID,Baseline);Hash:=THashSHA2.GetHashString(Payload);
  Q:=Query('SELECT * FROM NoteHistoryNumber WHERE NoteID=:N');
  try
    Q.ParamByName('N').AsInteger:=ID;Q.Open;
    Last:=Q.FieldByName('LastSession').AsString;Number:=Q.FieldByName('Number').AsInteger;Previous:=Q.FieldByName('PreviousNumber').AsInteger;
    if Baseline=Payload then begin
      if Last=Session then FDB.ExecSQL('UPDATE NoteHistoryNumber SET Number=PreviousNumber,PayloadHash=PreviousHash,FinalizedUTC=PreviousUTC WHERE NoteID=:N',[ID]);
      Exit;
    end;
    if Q.FieldByName('PayloadHash').AsString=Hash then Exit;
    if Last=Session then Number:=Previous+1
    else begin
      FDB.ExecSQL('UPDATE NoteHistoryNumber SET PreviousNumber=Number,PreviousHash=PayloadHash,PreviousUTC=FinalizedUTC WHERE NoteID=:N',[ID]);
      Inc(Number);
    end;
    FDB.ExecSQL('UPDATE NoteHistoryNumber SET Number=:V,PayloadHash=:H,FinalizedUTC=:T,LastSession=:S WHERE NoteID=:N',[Number,Hash,NowUTC,Session,ID]);
  finally Q.Free;end;
end;
function TNoteHistory.Current(const ID:Integer):string;
var Q,S:TFDQuery;Number:Integer;Stamp,Hash:string;Pending:Boolean;O:TJSONObject;
begin
  Atomic(procedure begin
    if Settings.Enabled then EnsureNumber(ID,Capture(ID));
  end);
  Q:=Query('SELECT Number,FinalizedUTC,PayloadHash FROM NoteHistoryNumber WHERE NoteID=:N');O:=TJSONObject.Create;
  try
    Q.ParamByName('N').AsInteger:=ID;Q.Open;Number:=0;Stamp:='';Hash:='';Pending:=False;
    if not Q.Eof then begin Number:=Q.Fields[0].AsInteger;Stamp:=Q.Fields[1].AsString;Hash:=Q.Fields[2].AsString;end;
    S:=Query('SELECT CurrentPayload FROM NoteHistorySession WHERE NoteID=:N AND Closed=0 AND Baseline<>CurrentPayload ORDER BY TouchedUTC DESC LIMIT 1');
    try S.ParamByName('N').AsInteger:=ID;S.Open;if not S.Eof then Pending:=THashSHA2.GetHashString(S.Fields[0].AsWideString)<>Hash;finally S.Free;end;
    if Pending then begin Inc(Number);Stamp:='';end;
    O.AddPair('number',TJSONNumber.Create(Number));O.AddPair('finalizedUtc',Stamp);O.AddPair('pending',TJSONBool.Create(Pending));Result:=O.ToJSON;
  finally Q.Free;O.Free;end;
end;
procedure TNoteHistory.BeginEdit(const ID: Integer; const Session, Baseline: string);
var Closed:Integer;
begin
  Atomic(procedure
  begin
  if not Settings.Enabled or (ID=0) or (Session='') then Exit;
  EnsureNumber(ID,Baseline);
  Closed:=FDB.ExecSQLScalar('SELECT COUNT(*) FROM NoteHistoryClose WHERE SessionID=:S',[Session]);
  if FDB.ExecSQL('INSERT OR IGNORE INTO NoteHistorySession(NoteID,SessionID,Baseline,CurrentPayload,Closed,TouchedUTC) VALUES(:N,:S,:B,:B,:C,:T)',[ID,Session,Baseline,Closed,NowUTC])>0 then begin Refs('B:'+ID.ToString+':'+Session,Baseline);Refs('D:'+ID.ToString+':'+Session,Baseline);end;
  end);
end;
procedure TNoteHistory.Archive(const NoteID: Integer; const Session, Payload: string);
var ID,Stamp:string;Number:Integer;Q:TFDQuery;
begin
  // One previous state per completed edit. Returning to the original state
  // removes that edit's checkpoint, including late saves after pagehide.
  ID:=NoteID.ToString+':'+Session;
  ResolveNumber(NoteID,Payload,Number,Stamp);
  Q:=Query('SELECT Number,FinalizedUTC FROM NoteHistoryVersionInfo WHERE VersionID=:I');
  try Q.ParamByName('I').AsString:=ID;Q.Open;if not Q.Eof then begin Number:=Q.Fields[0].AsInteger;Stamp:=Q.Fields[1].AsString;end;finally Q.Free;end;
  FDB.ExecSQL('DELETE FROM NoteHistoryVersion WHERE ID=:I',[ID]);Refs('V:'+ID,'');
  if Payload='' then Exit;
  if FDB.ExecSQLScalar('SELECT COUNT(*) FROM NoteHistoryVersion WHERE NoteID=:N AND Payload=:P',[NoteID,Payload])>0 then Exit;
  FDB.ExecSQL('INSERT INTO NoteHistoryVersion(ID,NoteID,SessionID,CreatedUTC,Payload) VALUES(:I,:N,:S,:T,:P)',[ID,NoteID,Session,NowUTC,Payload]);Refs('V:'+ID,Payload);
  if Number>0 then FDB.ExecSQL('INSERT INTO NoteHistoryVersionInfo(VersionID,Number,FinalizedUTC) VALUES(:I,:N,:T)',[ID,Number,Stamp]);
end;
procedure TNoteHistory.Observe(const ID: Integer; const Session, Baseline: string);
var S,P,B,Name:string;Q:TFDQuery;Closed:Integer;
begin
  if not Settings.Enabled then Exit;
  S:=Session;if S='' then begin
    S:=FDB.ExecSQLScalar('SELECT COALESCE((SELECT SessionID FROM NoteHistorySession WHERE NoteID=:N AND Closed=0 ORDER BY TouchedUTC DESC LIMIT 1),'''')',[ID]);
    if S='' then S:='agent:'+ID.ToString;
  end;
  BeginEdit(ID,S,Baseline);P:=Capture(ID);
  Q:=Query('SELECT SessionID,Baseline,Closed FROM NoteHistorySession WHERE NoteID=:N AND (Closed=0 OR SessionID=:S)');
  try
    Q.ParamByName('N').AsInteger:=ID;Q.ParamByName('S').AsString:=S;Q.Open;
    while not Q.Eof do begin
      Name:=Q.FieldByName('SessionID').AsString;B:=Q.FieldByName('Baseline').AsWideString;Closed:=Q.FieldByName('Closed').AsInteger;
      FDB.ExecSQL('UPDATE NoteHistorySession SET CurrentPayload=:P,TouchedUTC=:T WHERE NoteID=:N AND SessionID=:S',[P,NowUTC,ID,Name]);Refs('D:'+ID.ToString+':'+Name,P);
      if Closed<>0 then begin if P<>B then Archive(ID,Name,B) else Archive(ID,Name,'');FinishNumber(ID,Name,B,P);end;
      Q.Next;
    end;
  finally Q.Free;end;
  Prune;
end;
procedure TNoteHistory.Touch(const ID: Integer; const Session: string);
begin
  if not Settings.Enabled then Exit;
  FDB.ExecSQL('UPDATE NoteHistorySession SET TouchedUTC=:T WHERE NoteID=:N AND SessionID=:S AND Closed=0',[NowUTC,ID,Session]);
end;
procedure TNoteHistory.Finish(const Session: string);
var Q:TFDQuery;ID:Integer;B,P:string;
begin
  Atomic(procedure
  begin
  if not Settings.Enabled or (Session='') then Exit;
  FDB.ExecSQL('INSERT OR REPLACE INTO NoteHistoryClose(SessionID,ClosedUTC) VALUES(:S,:T)',[Session,NowUTC]);
  Q:=Query('SELECT NoteID,Baseline,CurrentPayload FROM NoteHistorySession WHERE SessionID=:S AND Closed=0');
  try Q.ParamByName('S').AsString:=Session;Q.Open;while not Q.Eof do begin
    ID:=Q.FieldByName('NoteID').AsInteger;B:=Q.FieldByName('Baseline').AsWideString;P:=Q.FieldByName('CurrentPayload').AsWideString;
    if B<>P then Archive(ID,Session,B) else Archive(ID,Session,'');FinishNumber(ID,Session,B,P);Q.Next;
  end;finally Q.Free;end;
  FDB.ExecSQL('UPDATE NoteHistorySession SET Closed=1,TouchedUTC=:T WHERE SessionID=:S',[NowUTC,Session]);Prune;
  end);
end;
procedure TNoteHistory.Suspend;
var Q:TFDQuery;IDs:TList<Integer>;Sessions:TList<string>;
begin
  if not Settings.Enabled then Exit;
  Atomic(procedure
  begin
    IDs:=TList<Integer>.Create;Sessions:=TList<string>.Create;Q:=Query('SELECT DISTINCT NoteID FROM NoteHistorySession UNION SELECT DISTINCT NoteID FROM NoteHistoryVersion');
    try
      Q.Open;while not Q.Eof do begin IDs.Add(Q.Fields[0].AsInteger);Q.Next;end;Q.Close;
      Q.SQL.Text:='SELECT DISTINCT SessionID FROM NoteHistorySession WHERE Closed=0';Q.Open;while not Q.Eof do begin Sessions.Add(Q.Fields[0].AsString);Q.Next;end;Q.Close;
      // Freeze both the original and the last recorded state without applying
      // retention. Later edits with versioning disabled must not erase them.
      for var ID in IDs do begin
        Q.SQL.Text:='SELECT SessionID,Baseline,CurrentPayload FROM NoteHistorySession WHERE NoteID=:N AND Closed=0';Q.ParamByName('N').AsInteger:=ID;Q.Open;
        while not Q.Eof do begin
          if Q.Fields[1].AsWideString<>Q.Fields[2].AsWideString then Archive(ID,Q.Fields[0].AsString,Q.Fields[1].AsWideString);
          FinishNumber(ID,Q.Fields[0].AsString,Q.Fields[1].AsWideString,Q.Fields[2].AsWideString);Q.Next;
        end;Q.Close;
        Archive(ID,'disabled:'+TGUID.NewGuid.ToString,Capture(ID));
      end;
      FDB.ExecSQL('UPDATE NoteHistorySession SET Closed=1 WHERE Closed=0');
      for var Session in Sessions do FDB.ExecSQL('INSERT OR REPLACE INTO NoteHistoryClose(SessionID,ClosedUTC) VALUES(:S,:T)',[Session,NowUTC]);
    finally Q.Free;IDs.Free;Sessions.Free;end;
  end);
end;
procedure TNoteHistory.Maintain;
var Q:TFDQuery;Names:TList<string>;S,Owner:string;ID:Integer;
begin
  Atomic(procedure
  begin
  if not Settings.Enabled then Exit;
  Names:=TList<string>.Create;Q:=Query('SELECT DISTINCT SessionID FROM NoteHistorySession WHERE Closed=0 AND TouchedUTC<:T');
  try
    Q.ParamByName('T').AsString:=DateToISO8601(TTimeZone.Local.ToUniversalTime(IncMinute(Now,-5)),True);Q.Open;while not Q.Eof do begin Names.Add(Q.Fields[0].AsString);Q.Next;end;Q.Close;
    for var SessionName in Names do Finish(SessionName);
    Q.SQL.Text:='SELECT NoteID,SessionID FROM NoteHistorySession WHERE Closed=1 AND TouchedUTC<:T';Q.ParamByName('T').AsString:=DateToISO8601(TTimeZone.Local.ToUniversalTime(IncDay(Now,-1)),True);Q.Open;
    while not Q.Eof do begin ID:=Q.Fields[0].AsInteger;S:=Q.Fields[1].AsString;Refs('B:'+ID.ToString+':'+S,'');Refs('D:'+ID.ToString+':'+S,'');Q.Next;end;Q.Close;
    FDB.ExecSQL('DELETE FROM NoteHistorySession WHERE Closed=1 AND TouchedUTC<:T',[DateToISO8601(TTimeZone.Local.ToUniversalTime(IncDay(Now,-1)),True)]);
    FDB.ExecSQL('DELETE FROM NoteHistoryClose WHERE ClosedUTC<:T',[DateToISO8601(TTimeZone.Local.ToUniversalTime(IncDay(Now,-1)),True)]);Prune;
  finally Q.Free;Names.Free;end;
  end);
end;
procedure TNoteHistory.PreserveForRestore(const ID:Integer);
begin
  Atomic(procedure begin Archive(ID,'restore-backup:'+TGUID.NewGuid.ToString,Capture(ID));end);
end;
procedure TNoteHistory.BeforeDelete(const ID: Integer);
var P:string;
begin if not Settings.Enabled then Exit;P:=Capture(ID);Archive(ID,'delete:'+TGUID.NewGuid.ToString,P);end;
procedure TNoteHistory.Prune;
var Q:TFDQuery;S:TVersioningSettings;LastNote,Rank,ID:Integer;Remove:TList<string>;Key,Cutoff:string;
begin
  Atomic(procedure
  begin
  S:=Settings;if not S.Enabled then Exit;
  Cutoff:=DateToISO8601(TTimeZone.Local.ToUniversalTime(IncDay(Now,-Max(0,S.RetentionDays))),True);
  Q:=Query('SELECT ID,NoteID,CreatedUTC FROM NoteHistoryVersion ORDER BY NoteID,CreatedUTC DESC,rowid DESC');Remove:=TList<string>.Create;
  try Q.Open;LastNote:=-1;Rank:=0;while not Q.Eof do begin
    ID:=Q.FieldByName('NoteID').AsInteger;if ID<>LastNote then begin LastNote:=ID;Rank:=0;end;Inc(Rank);
    if (Rank>1) and (((S.MaxVersionsPerNote<>-1) and (Rank>S.MaxVersionsPerNote)) or ((S.RetentionDays<>-1) and (Q.FieldByName('CreatedUTC').AsString<Cutoff))) then Remove.Add(Q.FieldByName('ID').AsString);Q.Next;
  end;Q.Close;for var VersionKey in Remove do begin Refs('V:'+VersionKey,'');FDB.ExecSQL('DELETE FROM NoteHistoryVersion WHERE ID=:I',[VersionKey]);end;
  FDB.ExecSQL('DELETE FROM NoteHistoryBlob WHERE NOT EXISTS(SELECT 1 FROM NoteHistoryBlobRef R WHERE R.Hash=NoteHistoryBlob.Hash)');
  finally Q.Free;Remove.Free;end;
  end);
end;
function TNoteHistory.List(const ID: Integer): string;
var Q:TFDQuery;A:TJSONArray;O:TJSONObject;P:string;
begin
  Maintain;A:=TJSONArray.Create;Q:=Query('SELECT V.ID,V.CreatedUTC,V.Payload,COALESCE(I.Number,0),COALESCE(I.FinalizedUTC,V.CreatedUTC) FROM NoteHistoryVersion V LEFT JOIN NoteHistoryVersionInfo I ON I.VersionID=V.ID WHERE V.NoteID=:N ORDER BY V.CreatedUTC DESC,V.rowid DESC');
  try
    Q.ParamByName('N').AsInteger:=ID;Q.Open;while not Q.Eof do begin
      O:=TJSONObject.Create;O.AddPair('id',Q.Fields[0].AsString);O.AddPair('createdUtc',Q.Fields[1].AsString);O.AddPair('number',TJSONNumber.Create(Q.Fields[3].AsInteger));O.AddPair('finalizedUtc',Q.Fields[4].AsString);O.AddPair('provisional',TJSONBool.Create(False));A.AddElement(O);Q.Next;
    end;Q.Close;
    Q.SQL.Text:='SELECT SessionID,TouchedUTC,Baseline,CurrentPayload FROM NoteHistorySession WHERE NoteID=:N AND Closed=0 AND Baseline<>CurrentPayload ORDER BY TouchedUTC DESC';Q.ParamByName('N').AsInteger:=ID;Q.Open;
    while not Q.Eof do begin
      for var Part in ['B','D'] do begin
        P:=Q.Fields[IfThen(Part='B',2,3)].AsWideString;if P='' then Continue;
        O:=TJSONObject.Create;O.AddPair('id',Part+':'+Q.Fields[0].AsString);O.AddPair('createdUtc',Q.Fields[1].AsString);O.AddPair('provisional',TJSONBool.Create(True));A.AddElement(O);
      end;Q.Next;
    end;
    Result:=A.ToJSON;
  finally Q.Free;A.Free;end;
end;
function TNoteHistory.Payload(const ID: Integer; const Version: string): string;
var Q:TFDQuery;
begin
  if Version.StartsWith('B:') or Version.StartsWith('D:') then begin
    if Version.StartsWith('B:') then Q:=Query('SELECT Baseline FROM NoteHistorySession WHERE NoteID=:N AND SessionID=:I') else Q:=Query('SELECT CurrentPayload FROM NoteHistorySession WHERE NoteID=:N AND SessionID=:I');
    Q.ParamByName('I').AsString:=Version.Substring(2);
  end else begin Q:=Query('SELECT Payload FROM NoteHistoryVersion WHERE NoteID=:N AND ID=:I');Q.ParamByName('I').AsString:=Version;end;
  try Q.ParamByName('N').AsInteger:=ID;Q.Open;if Q.Eof then raise Exception.Create('version_not_found');Result:=Q.Fields[0].AsWideString;if Result='' then raise Exception.Create('version_not_found');finally Q.Free;end;
end;
function TNoteHistory.Image(const Hash: string; out MediaType: string; out Bytes:TBytes): Boolean;
var Q:TFDQuery;
begin Q:=Query('SELECT MediaType,ImageData FROM NoteHistoryBlob WHERE Hash=:H');try Q.ParamByName('H').AsString:=Hash;Q.Open;Result:=not Q.Eof;if Result then begin MediaType:=Q.Fields[0].AsString;Bytes:=Q.Fields[1].AsBytes;end;finally Q.Free;end;end;
end.
