program VersioningTests;
{$APPTYPE CONSOLE}
uses {$IFDEF MSWINDOWS}Winapi.Windows,{$ELSE}Posix.Stdlib,{$ENDIF} System.SysUtils, System.Classes, System.IOUtils, System.JSON,
  System.IniFiles, System.NetEncoding, FireDAC.Comp.Client, uDatabase, uNote, uNoteHistory, uAppPaths;
procedure Check(Value:Boolean;const Text:string);
begin if not Value then raise Exception.Create(Text);end;
var DB:TDatabase;N:TNote;C:TFDConnection;I:TIniFile;Folder,ID,ImageID,FirstVersion,Backup,TextBefore:string;
    Images:TArray<TNoteImage>;A:TJSONArray;CountBefore,RevisionBefore:Integer;Failed:Boolean;
function Versions:TJSONArray;
begin Result:=TJSONObject.ParseJSONValue(DB.History.List(DB.History.NoteID(ID))) as TJSONArray;end;
function Committed:Integer;
var L:TJSONArray;V:TJSONValue;
begin Result:=0;L:=Versions;try for V in L do if not V.GetValue<Boolean>('provisional') then Inc(Result);finally L.Free;end;end;
function CurrentNumber:Integer;
var V:TJSONObject;
begin V:=TJSONObject.ParseJSONValue(DB.History.Current(N.ID)) as TJSONObject;try Result:=V.GetValue<Integer>('number');finally V.Free;end;end;
procedure SaveText(const Session,Text:string);
begin N.HistorySessionID:=Session;N.Content:=Text;DB.Save(N,N.Revision,nil);end;
procedure Limits(Maximum,Days:Integer);
begin I:=TIniFile.Create(TAppPaths.ConfigFile);try I.WriteInteger('Versioning','MaxVersionsPerNote',Maximum);I.WriteInteger('Versioning','RetentionDays',Days);I.UpdateFile;finally I.Free;end;end;
begin
 try
  Folder:=TPath.Combine(TPath.GetTempPath,'MailNotesVersions-'+TGUID.NewGuid.ToString);TDirectory.CreateDirectory(TPath.Combine(Folder,'MailNotes'));
  {$IFDEF MSWINDOWS}SetEnvironmentVariable('LOCALAPPDATA',PChar(Folder));{$ELSE}setenv('MAILNOTES_TEST_ROOT',PAnsiChar(UTF8String(Folder)),1);{$ENDIF}
  TFile.Copy(ParamStr(1),TPath.Combine(TPath.Combine(Folder,'MailNotes'),'MailNotes.sqlite'));
  Check(TAppPaths.DatabaseFile.StartsWith(Folder+PathDelim),'isolated database path');
  DB:=TDatabase.Create;N:=nil;C:=TFDConnection.Create(nil);
  try
   DB.Open;C.DriverName:='SQLite';C.Params.Database:=TAppPaths.DatabaseFile;C.Connected:=True;
   Check(C.ExecSQLScalar('SELECT SchemaVersion FROM SchemaInfo')=12,'schema migration to 12');
   Check(not TNoteHistory.Settings.Enabled,'opt-in default');Check(TNoteHistory.Settings.MaxVersionsPerNote=50,'count default');Check(TNoteHistory.Settings.RetentionDays=365,'age default');
   N:=TNote.Create('<versions@example.invalid>');ImageID:='51cab944-0920-4f5e-a5e7-34672f3a01d1';
   SetLength(Images,1);Images[0].ImageID:=ImageID;Images[0].MediaType:='image/png';Images[0].Data:=TNetEncoding.Base64.DecodeStringToBytes('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl6VU0AAAAASUVORK5CYII=');
   N.Content:='A ![Bild](mailnotes-image:'+ImageID+')';DB.Save(N,0,Images);ID:=N.MailNotesID;DB.AddFileLinks(ID,N.ID,[TPath.Combine(Folder,'reference.pdf')],{$IFDEF MSWINDOWS}'windows'{$ELSE}'macos'{$ENDIF});
   Check(Committed=0,'disabled save has no version');
   TNoteHistory.SetEnabled(True);DB.History.BeginEdit(N.ID,'s1',DB.History.Capture(N.ID));
   Check(CurrentNumber=1,'initial number');
   for var J:=1 to 15 do SaveText('s1','B'+J.ToString+' ![Bild](mailnotes-image:'+ImageID+')');
   Check(Committed=0,'autosaves are provisional, not 15 versions');A:=Versions;try Check(A.Count=2,'base and current provisional recovery');finally A.Free;end;
   Check(CurrentNumber=2,'pending number increments once');
   DB.History.Finish('s1');A:=Versions;try Check(A.Items[0].GetValue<Integer>('number')=1,'history keeps original version number');Check(A.Items[0].GetValue<string>('finalizedUtc')<>'','history keeps original timestamp');finally A.Free;end;Check(CurrentNumber=2,'closed number');DB.History.Finish('s1');Check(CurrentNumber=2,'repeated close is idempotent');Check(Committed=1,'one checkpoint per edit');SaveText('s1','A ![Bild](mailnotes-image:'+ImageID+')');Check(Committed=0,'net-zero edits including late save leave no checkpoint');Check(CurrentNumber=1,'late net-zero restores prior number');
   DB.History.BeginEdit(N.ID,'s2',DB.History.Capture(N.ID));SaveText('s2','B');
   var Files:=DB.FileLinks(ID);DB.DeleteFileLink(ID,Files[0].ID);SaveText('s2','C');DB.History.Finish('s2');Check(Committed=1,'text and file changes coalesce');var StableNumber:=CurrentNumber;DB.History.Finish('s1');Check(CurrentNumber=StableNumber,'old repeated close never changes current number');
   Check(C.ExecSQLScalar('SELECT COUNT(*) FROM NoteHistoryBlob')=1,'shared image stored once');
   A:=Versions;try FirstVersion:=A.Items[0].GetValue<string>('id');finally A.Free;end;
   N.ReminderUTC:='2099-12-31T12:00:00Z';SaveText('workflow','C');DB.History.Finish('workflow');
   DB.RestoreNoteVersion(ID,FirstVersion,N.Revision);N.Free;N:=DB.FindByMailNotesID(ID);
   Check(N.Content='A ![Bild](mailnotes-image:'+ImageID+')','restore historical content');Check(Length(DB.GetNoteImages(N.ID))=1,'restore historical image');Check(Length(DB.FileLinks(ID))=1,'restore historical file link');Check(N.ReminderUTC='2099-12-31T12:00:00Z','restore keeps current workflow');Check(Committed=2,'restore keeps previous live state');
   CountBefore:=Committed;TextBefore:=N.Content;RevisionBefore:=N.Revision;Failed:=False;
   try DB.RestoreNoteVersion(ID,FirstVersion,N.Revision-1);except on E:ENoteImageConflict do Failed:=True;end;
   Check(Failed and (Committed=CountBefore),'restore conflict is atomic');
   N.Content:='invalid ![Bild](mailnotes-image:aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa)';N.HistorySessionID:='failure';Failed:=False;
   try DB.Save(N,N.Revision,nil);except on E:ENoteImageConflict do Failed:=True;on E:EInvalidNoteImage do Failed:=True;end;Check(Failed and (Committed=CountBefore),'failed image save rolls back history');N.Free;N:=DB.FindByMailNotesID(ID);Check(N.Content=TextBefore,'failed upload keeps live note');
   TNoteHistory.SetEnabled(False);Limits(1,1);DB.History.Prune;Check(Committed=CountBefore,'disabled feature does not prune');
   DB.RestoreNoteVersion(ID,FirstVersion,N.Revision);N.Free;N:=DB.FindByMailNotesID(ID);Check(N.Content=TextBefore,'restore remains available while disabled');
   TNoteHistory.SetEnabled(True);Limits(3,-1);
   for var J:=1 to 8 do begin DB.History.BeginEdit(N.ID,'retain'+J.ToString,DB.History.Capture(N.ID));SaveText('retain'+J.ToString,'R'+J.ToString);DB.History.Finish('retain'+J.ToString);end;
   Check(Committed=3,'count retention cap');var NumberBefore:=CurrentNumber;C.ExecSQL('UPDATE NoteHistoryVersion SET CreatedUTC=''2000-01-01T00:00:00Z''');Limits(-1,1);DB.History.Prune;Check(Committed=1,'age retention retains newest fallback');Check(CurrentNumber=NumberBefore,'pruning never renumbers');A:=Versions;try Check(A.Items[0].GetValue<Integer>('number')=NumberBefore-1,'retained historical number never renumbers');finally A.Free;end;
   Limits(-1,-1);for var J:=1 to 4 do begin SaveText('unlimited'+J.ToString,'U'+J.ToString);DB.History.Finish('unlimited'+J.ToString);end;Check(Committed=5,'unlimited retention');Check(CurrentNumber=NumberBefore+4,'number keeps increasing after pruning');
   C.ExecSQL('UPDATE NoteHistorySession SET TouchedUTC=''2000-01-01T00:00:00Z'' WHERE Closed=1');DB.History.Maintain;Check(C.ExecSQLScalar('SELECT COUNT(*) FROM NoteHistoryBlob')=0,'unreferenced historical blobs collected after session cleanup');
   Limits(3,1);DB.History.Prune;Check(Committed=3,'combined retention bounds');
   CountBefore:=Committed;Backup:=DB.CreateBackup(TPath.Combine(Folder,'Backups'),3);C.Connected:=False;DB.RestoreBackup(Backup);C.Connected:=True;Check(Committed=CountBefore,'backup/restore retains history');
   DB.DeleteNote(ID,'');A:=Versions;try FirstVersion:=A.Items[0].GetValue<string>('id');finally A.Free;end;DB.RestoreNoteVersion(ID,FirstVersion,0);N.Free;N:=DB.FindByMailNotesID(ID);Check(Assigned(N) and (N.ID<>0),'deleted note can be recovered from history');
   Check(C.ExecSQLScalar('PRAGMA integrity_check')='ok','database integrity');
   WriteLn('PASS versioning ',ExtractFileName(ParamStr(1)),': opt-in, provisional saves, net zero/late save, shared blobs, files, restore/conflict, rollback, retention and backup');
  finally N.Free;C.Free;DB.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
