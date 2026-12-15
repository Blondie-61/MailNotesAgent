program FullBackupTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.Zip,System.NetEncoding,
{$IFDEF MACOS}FireDAC.ConsoleUI.Wait,FireDAC.Phys.SQLiteWrapper.Stat,{$ENDIF}
  FireDAC.Comp.Client,uDatabase,uNote,uAppPaths,uStickyNotes,uFullBackup,uHttpServer;
procedure Check(Value:Boolean;const Message:string);
begin if not Value then raise Exception.Create(Message);end;
function NoteText(DB:TDatabase;const ID:string):string;
var N:TNote;
begin N:=DB.FindByMailNotesID(ID);try Result:=N.Content;finally N.Free;end;end;
procedure SetMail(DB:TDatabase;const ID,Text:string);
var N:TNote;
begin N:=DB.FindByMailNotesID(ID);try N.Content:=Text;DB.Save(N,N.Revision,nil);finally N.Free;end;end;
function Document(Store:TStickyNotes;const ID:string):string;
var D:TJSONObject;
begin D:=Store.Get(ID);try Result:=D.ToJSON;finally D.Free;end;end;
procedure SetText(Store:TStickyNotes;const ID,Text:string;const Image:TNoteImage);
var D,P,R:TJSONObject;Uploads:TJSONArray;
begin
  D:=Store.Get(ID);Uploads:=TJSONArray.Create;
  if Length(Image.Data)>0 then Uploads.AddElement(TJSONObject.Create.AddPair('imageId',Image.ImageID).AddPair('mediaType',Image.MediaType).AddPair('dataBase64',TNetEncoding.Base64.EncodeBytesToString(Image.Data)));
  P:=TJSONObject.Create.AddPair('expectedRevision',TJSONNumber.Create(D.GetValue<Int64>('revision'))).AddPair('content',Text).AddPair('links','https://example.invalid/reference').AddPair('imageUploads',Uploads);D.Free;
  try R:=Store.Save(ID,P);R.Free;finally P.Free;end;
end;
procedure ZipDirectory(const Folder,Target:string);
var Zip:TZipFile;
begin
  Zip:=TZipFile.Create;try Zip.Open(Target,zmWrite);for var P in TDirectory.GetFiles(Folder,'*',TSearchOption.soAllDirectories) do Zip.Add(P,P.Substring(Length(IncludeTrailingPathDelimiter(Folder))).Replace(PathDelim,'/'));Zip.Close;finally Zip.Free;end;
end;
function ReadSnapshotMail(const FileName:string):string;
var C:TFDConnection;
begin C:=TFDConnection.Create(nil);try C.DriverName:='SQLite';C.Params.Database:=FileName;C.LoginPrompt:=False;C.Connected:=True;Result:=C.ExecSQLScalar('SELECT Content FROM Note LIMIT 1');finally C.Free;end;end;
var Root,Backups,Safety,MailID,A,B,C,D,Snapshot,Rollback,BeforeA,BeforeB,BeforeState,Stage,Corrupt,Legacy:string;
  DB:TDatabase;Store:TStickyNotes;N:TNote;Image,EmptyImage:TNoteImage;Failed:Boolean;P:TJSONObject;Server:THttpServer;Zip:TZipFile;Capture:TProc<string>;
procedure CaptureData(const Folder:string);
begin Store.ExportSnapshot(TPath.Combine(Folder,'StickyNotes'),procedure begin DB.WriteBackupSnapshot(TPath.Combine(Folder,'database.sqlite'));end);end;
begin
  try
    Root:=GetEnvironmentVariable('MAILNOTES_TEST_ROOT');Check(Root<>'','Isolated root required');Check(TAppPaths.DataDirectory.StartsWith(Root),'Isolation');
    TDirectory.CreateDirectory(TAppPaths.DataDirectory);TFile.Copy(ParamStr(1),TAppPaths.DefaultDatabaseFile,True);
    Backups:=TPath.Combine(Root,'Backups');Safety:=TPath.Combine(Root,'Safety');DB:=TDatabase.Create;Store:=nil;
    try
      DB.Open;Store:=TStickyNotes.Create(TPath.Combine(TAppPaths.DataDirectory,'StickyNotes'));
      Capture:=procedure(Folder:string) begin CaptureData(Folder);end;
      N:=TNote.Create('<full-backup@example.invalid>');try N.Content:='mail at snapshot';N.Subject:='Source mail';DB.Save(N,0,nil);MailID:=N.MailNotesID;B:=Store.CopyNote(N,nil,'blue');finally N.Free;end;
      A:=Store.CreateBlank;Store.Rename(A,'Independent € note');Image.ImageID:='51cab944-0920-4f5e-a5e7-34672f3a01d1';Image.MediaType:='image/png';
      Image.Data:=TNetEncoding.Base64.DecodeStringToBytes('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=');
      SetText(Store,A,'Independent text #Tag @Person'+sLineBreak+'![Image](mailnotes-image:'+Image.ImageID+')',Image);
      Store.Options(A,'lavender',1,0,60,1);Store.Bounds(A,42,63,480,620);Store.SetReminder(A,'2099-12-31T10:00:00Z','',False);
      P:=TJSONObject.Create.AddPair('enabled',TJSONBool.Create(True)).AddPair('foregroundOnly',TJSONBool.Create(False)).AddPair('appId','test.app').AddPair('titleContains','Backup test');
      try Store.SetContext(A,P);finally P.Free;end;
      var Ref:=TPath.Combine(Root,'Beleg #1.pdf');TFile.WriteAllText(Ref,'external reference remains external');Store.AddFileLinks(A,[Ref],'MacOS');
      Store.Options(B,'blue',0,1);BeforeA:=Document(Store,A);BeforeB:=Document(Store,B);
      Snapshot:=TFullBackup.CreateArchive(Backups,Capture,0);Check(SameText(TPath.GetExtension(Snapshot),'.zip'),'Single ZIP backup');
      SetMail(DB,MailID,'mail after snapshot');Store.Delete(A);Store.Rename(B,'copy after snapshot');C:=Store.CreateBlank;Store.Rename(C,'created after snapshot');BeforeState:=Store.BackupFingerprint;
      Rollback:=TFullBackup.Restore(Snapshot,Safety,DB,Store,Capture);
      Check(NoteText(DB,MailID)='mail at snapshot','Database restored');Check(Document(Store,A)=BeforeA,'Independent note and complete policy/appearance restored');Check(Document(Store,B)=BeforeB,'Mail copy restored');
      Failed:=False;try var Doc:=Store.Get(C);Doc.Free;except Failed:=True;end;Check(Failed,'Post-snapshot notes replaced, not merged');
      Check(TNetEncoding.Base64.EncodeBytesToString(Store.Image(A,Image.ImageID).Data)=TNetEncoding.Base64.EncodeBytesToString(Image.Data),'Image bytes restored');Check(TFile.ReadAllText(Ref)='external reference remains external','Linked original not copied or modified');
      Stage:=TPath.Combine(Root,'SafetyExtract');TFullBackup.ExtractAndVerify(Rollback,Stage,DB);
      Check(TDirectory.Exists(TPath.Combine(TPath.Combine(Stage,'StickyNotes'),C)),'Full recovery backup retains post-snapshot note');Check(ReadSnapshotMail(TPath.Combine(Stage,'database.sqlite'))='mail after snapshot','Recovery database captures previous state');
      WriteLn('PASS full snapshot/replacement: mail + independent/copied desktop notes, images, links, reminder, context, ghost, opacity, bounds and full recovery ZIP');
      // Reject a modified payload before creating or replacing live data.
      Stage:=TPath.Combine(Root,'Tampered');TFullBackup.ExtractAndVerify(Snapshot,Stage,DB);
      TFile.AppendAllText(TPath.Combine(TPath.Combine(TPath.Combine(Stage,'StickyNotes'),A),'note.json'),'tampered',TEncoding.UTF8);
      Corrupt:=TPath.Combine(Root,'corrupt.zip');ZipDirectory(Stage,Corrupt);BeforeState:=Store.BackupFingerprint;
      Failed:=False;try TFullBackup.Restore(Corrupt,Safety,DB,Store,Capture);except Failed:=True;end;
      Check(Failed and (BeforeState=Store.BackupFingerprint) and (NoteText(DB,MailID)='mail at snapshot'),'Corrupt archive leaves all live data unchanged');
      // Traversal must be rejected before extraction.
      Corrupt:=TPath.Combine(Root,'traversal.zip');Zip:=TZipFile.Create;
      try Zip.Open(Corrupt,zmWrite);Zip.Add(Ref,'../escape.pdf');Zip.Add(Ref,'manifest.json');Zip.Close;finally Zip.Free;end;
      Failed:=False;try TFullBackup.Restore(Corrupt,Safety,DB,Store,Capture);except Failed:=True;end;Check(Failed and not TFile.Exists(TPath.Combine(Root,'escape.pdf')),'Unsafe archive names rejected');
      // Simulated database failure after the desktop directory was swapped must roll it back.
      SetMail(DB,MailID,'current mail before failed restore');Store.Rename(B,'current desktop before failed restore');BeforeState:=Store.BackupFingerprint;
      var Blocker:=TAppPaths.DatabaseFile+'.restore-staging';TFile.WriteAllText(Blocker,'simulate blocked database restore');
      try Failed:=False;try TFullBackup.Restore(Snapshot,Safety,DB,Store,Capture);except Failed:=True;end;finally TFile.Delete(Blocker);end;
      Check(Failed and (BeforeState=Store.BackupFingerprint) and (NoteText(DB,MailID)='current mail before failed restore'),'Database failure rolls back desktop swap and preserves database');
      Blocker:=TAppPaths.DatabaseFile+'.restore-original';TDirectory.CreateDirectory(Blocker);
      try Failed:=False;try TFullBackup.Restore(Snapshot,Safety,DB,Store,Capture);except Failed:=True;end;finally TDirectory.Delete(Blocker);end;
      Check(Failed and (BeforeState=Store.BackupFingerprint) and (NoteText(DB,MailID)='current mail before failed restore'),'Blocked original destination preserves the open database and desktop');
      WriteLn('PASS corruption/traversal rejection and all-or-nothing desktop rollback on database failure');
      // An intentionally empty desktop snapshot is different from a legacy DB-only backup.
      Snapshot:=TFullBackup.CreateArchive(Backups,procedure(Folder:string) begin TDirectory.CreateDirectory(TPath.Combine(Folder,'StickyNotes'));DB.WriteBackupSnapshot(TPath.Combine(Folder,'database.sqlite'));end,0);
      TFullBackup.Restore(Snapshot,Safety,DB,Store,Capture);var Notes:=Store.List;try Check(Notes.Count=0,'Empty snapshot removes current desktop notes');finally Notes.Free;end;
      D:=Store.CreateBlank;Store.Rename(D,'Keep for legacy restore');BeforeState:=Store.BackupFingerprint;
      SetMail(DB,MailID,'legacy mail');Legacy:=DB.CreateBackup(TPath.Combine(Root,'Legacy'),0);SetMail(DB,MailID,'new mail');TFullBackup.Restore(Legacy,Safety,DB,Store,Capture);
      Check((Store.BackupFingerprint=BeforeState) and (NoteText(DB,MailID)='legacy mail'),'Legacy SQLite remains usable and leaves desktop notes unchanged');
      WriteLn('PASS empty desktop snapshot and compatible legacy SQLite restore');
      // Actual coordinator detects desktop-only edits and deletions, not only DB/WAL writes.
      Server:=THttpServer.Create(DB);
      try
        var Full:=Server.CreateDatabaseBackup(TPath.Combine(Root,'Coordinator'),10);Check(not Server.BackupDataChanged,'Captured state starts unchanged');
        Store.Rename(D,'desktop-only change');Check(Server.BackupDataChanged,'Desktop-only edit triggers backup');
        Full:=Server.CreateDatabaseBackup(TPath.Combine(Root,'Coordinator'),10);Check(not Server.BackupDataChanged,'Updated desktop captured');
        Store.Delete(D);Check(Server.BackupDataChanged,'Desktop-only deletion triggers backup');
        D:=Store.CreateBlank;Store.Options(D,'',-1,0);Full:=Server.CreateDatabaseBackup(TPath.Combine(Root,'Coordinator'),10);
        Server.OpenStickyNote(D);Server.StickyTickForTest;BeforeState:=Store.BackupFingerprint;Failed:=False;
        try Server.RestoreDatabaseBackup(Full);except Failed:=True;end;Check(Failed and (Store.BackupFingerprint=BeforeState),'Open editors prevent restore without modifying data');
        // A retained but context-hidden native session must not block recovery.
        P:=TJSONObject.Create.AddPair('enabled',TJSONBool.Create(True)).AddPair('foregroundOnly',TJSONBool.Create(True)).AddPair('appId','not.running.backup.test').AddPair('titleContains','Hidden restore regression');
        try Store.SetContext(D,P);finally P.Free;end;
        Server.StickyTickForTest;
        Server.RestoreDatabaseBackup(Full);
        var RestoredDoc:=Store.Get(D);try Check(RestoredDoc<>nil,'Context-hidden open session permits full restore');finally RestoredDoc.Free;end;
        WriteLn('PASS retained context-hidden session does not block restore; visible editor still blocks');
      finally Server.Free;end;
      for var I:=0 to 2 do begin Sleep(5);TFullBackup.CreateArchive(TPath.Combine(Root,'Rotation'),Capture,2);end;
      Check(Length(TDirectory.GetFiles(TPath.Combine(Root,'Rotation'),'*.zip'))=2,'Retention rotates complete archives');
      WriteLn('PASS desktop-only automatic change detection, open-editor guard and ZIP retention');
    finally Store.Free;DB.Free;end;
    WriteLn('PASS all full-backup tests (isolated data only)');
  except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
