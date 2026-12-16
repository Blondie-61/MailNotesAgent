program DesktopPolishTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,uAppPaths,uNote,uDatabase,uStickyNotes,uExchangeData,uNoteLockSettings,
{$IFDEF MSWINDOWS}Winapi.Windows{$ELSE}Posix.Stdlib{$ENDIF};
procedure Check(B:Boolean;const S:string);begin if not B then raise Exception.Create(S);end;
var Root,ID,ID2,Received:string;Store,Receiver:TStickyNotes;N:TNote;D,P,R,Packet:TJSONObject;Revision:Int64;Failed:Boolean;
begin
 try
 Root:=TPath.Combine(TPath.GetTempPath,'mn-polish-'+TGUID.NewGuid.ToString);
 {$IFDEF MSWINDOWS}SetEnvironmentVariable('MAILNOTES_TEST_ROOT',PChar(Root));{$ELSE}setenv('MAILNOTES_TEST_ROOT',PAnsiChar(UTF8String(Root)),1);{$ENDIF}
 TDirectory.CreateDirectory(TPath.GetDirectoryName(TAppPaths.ConfigFile));TNoteLockSettings.SetEnabled(False);
 Store:=TStickyNotes.Create(TPath.Combine(Root,'source'));Receiver:=TStickyNotes.Create(TPath.Combine(Root,'receiver'));N:=TNote.Create;
 try
 N.Subject:='Own test';N.Content:='Before';ID:=Store.CopyNote(N,nil,'white');ID2:=Store.CopyNote(N,nil,'white');
 D:=Store.Get(ID);R:=Store.Get(ID2);try Check((D.GetValue<Integer>('x')<>R.GetValue<Integer>('x')) and (D.GetValue<Integer>('y')<>R.GetValue<Integer>('y')),'New notes must be offset');finally D.Free;R.Free;end;
 Revision:=Store.SetLocked(ID,True,1);Check(Revision=2,'Lock revision');
 Failed:=False;try Store.Rename(ID,'Forbidden');except on E:ENoteLocked do Failed:=True;end;Check(Failed,'Locked title');
 P:=TJSONObject.Create.AddPair('content','Forbidden').AddPair('links','').AddPair('imageUploads',TJSONArray.Create).AddPair('expectedRevision',TJSONNumber.Create(Revision));
 try Failed:=False;try R:=Store.Save(ID,P);R.Free;except on E:ENoteLocked do Failed:=True;end;Check(Failed,'Locked content');finally P.Free;end;
 Revision:=Store.SetLocked(ID,False,Revision);
 P:=TJSONObject.Create.AddPair('content','After').AddPair('links','').AddPair('imageUploads',TJSONArray.Create).AddPair('expectedRevision',TJSONNumber.Create(Revision)).AddPair('lockAfterSave',TJSONBool.Create(True));
 try R:=Store.Save(ID,P);try Check(R.GetValue<Boolean>('isLocked'),'Save and lock atomic');Revision:=R.GetValue<Int64>('revision');finally R.Free;end;finally P.Free;end;
 Store.SetLocked(ID,False,Revision);TNoteLockSettings.SetEnabled(True);Store.AutoLock(ID);D:=Store.Get(ID);try Check(D.GetValue<Boolean>('isLocked'),'Auto lock after unlock/read');finally D.Free;end;
 ID2:=Receiver.CreateBlank;D:=Receiver.Get(ID2);try Check(D.GetValue<Boolean>('isLocked'),'New note honors global option');finally D.Free;end;
 Store.Collapse(ID,True,36,125,155,550,680,False);
 Packet:=TExchangeData.MakePackage(Store,ID,'11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222',nil);
 try Check(Packet.GetValue<Boolean>('collapsed'),'Package preserves collapse');TExchangeData.ValidatePackage(Packet);
 Received:=Receiver.ImportExchange(Packet,'11111111-1111-1111-1111-111111111111','test-hash');D:=Receiver.Get(Received);
 try Check(D.GetValue<Boolean>('collapsed'),'Receiver preserves collapse');Check(D.GetValue<Integer>('width')=420,'Receiver keeps local width');Check(D.GetValue<Integer>('expandedHeight')=480,'Receiver keeps local expanded height');Check(D.GetValue<Integer>('x')=104,'Received notes cascade too');finally D.Free;end;
 TStickyNotes.SetValue(Packet,'collapsed',TJSONString.Create('true'));Failed:=False;try TExchangeData.ValidatePackage(Packet);except on E:EExchange do Failed:=True;end;Check(Failed,'Reject invalid collapse field');
 finally Packet.Free;end;
 WriteLn('PASS offsets, native locks, auto-lock, atomic save, collapsed exchange and local bounds');
 finally N.Free;Receiver.Free;Store.Free;TDirectory.Delete(Root,True);end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
