program RestoreWindowGuardTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.DateUtils,
 Macapi.AppKit,Macapi.Foundation,Macapi.Helpers,uNoteEditorWindow;
procedure Check(V:Boolean;const M:string);
begin if not V then raise Exception.Create(M);end;
procedure Pump;
var App:NSApplication;E:NSEvent;
begin
 App:=TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication);
 E:=App.nextEventMatchingMask(NSAnyEventMask,TNSDate.Wrap(TNSDate.OCClass.dateWithTimeIntervalSinceNow(0.02)),NSDefaultRunLoopMode,True);
 if E<>nil then App.sendEvent(E);CheckSynchronize(0);
end;
var W:TNoteEditorWindow;Token:string;Deadline:TDateTime;
begin
 try
  TNSApplication.Wrap(TNSApplication.OCClass.sharedApplication).setActivationPolicy(NSApplicationActivationPolicyAccessory);
  W:=TNoteEditorWindow.Create;
  try
   Token:=W.Session.BeginEdit('isolated-window-test','MailNotes - Restore window test','about:blank#',1,1,False);
   W.Show;Deadline:=IncSecond(Now,5);repeat Pump;until W.TestVisible or (Now>Deadline);
   Check(W.TestVisible,'Native test window is visible');W.Session.MarkReady(Token);
   Check(W.BlocksBackupRestore,'Visible native editor blocks restore');
   W.MoveToCurrentSpace;W.Show;Deadline:=IncSecond(Now,2);repeat Pump;until Now>Deadline;
   Check(W.VisibleOnCurrentDesktop,'Explicit reveal is visible on the active Mac Space');
   W.SetContextVisible(False);Check(not W.TestVisible,'Context hides native window');
   Check(W.Session.Snapshot.State='open','Hidden session retained');
   Check(not W.BlocksBackupRestore,'Context-hidden session permits restore');
   W.SetContextVisible(True);Check(W.BlocksBackupRestore,'Shown context window blocks again');
   W.Close;Deadline:=IncSecond(Now,5);repeat Pump;until not W.TestVisible or (Now>Deadline);
   Check(not W.TestVisible,'Native close hides window');
   Check(W.Session.Snapshot.State='open','Reproduce retained session after native hide');
   Check(not W.BlocksBackupRestore,'Closed native window permits restore despite retained session');
   W.Session.Close(Token);
  finally W.Free;end;
  WriteLn('PASS actual Mac native visibility: shown blocks; context-hidden and closed retained sessions permit restore');
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
