program ReminderActionsTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.Classes,System.IOUtils,System.JSON,System.DateUtils,
{$IFDEF MACOS}FireDAC.ConsoleUI.Wait,FireDAC.Phys.SQLiteWrapper.Stat,uMacReminderNotificationsAPI,Macapi.Helpers,uMacReminderActions,{$ENDIF}
uReminderProtocol,uAppPaths,uDatabase,uNote,uHttpServer,uReminderTargets,uStickyNotes,uNoteEditorSession,uAgentText,uLanguageSettings;
procedure Check(Value:Boolean;const MessageText:string);
begin if not Value then raise Exception.Create(MessageText);end;
var DB:TDatabase;Server:THttpServer;Store:TStickyNotes;N:TNote;Root,ID,ID2,A,B,Stamp:string;
 Targets,StickyTargets:TReminderTargets;Target,Decoded:TReminderTarget;Calls:Integer;Failed:Boolean;S:TEditorSnapshot;D:TJSONObject;

{$IFDEF MACOS}Mac:TMacReminderActions;Category:UNNotificationCategory;Request:UNNotificationRequest;LastClose:Boolean;{$ENDIF}
begin
 try
  Root:=GetEnvironmentVariable('MAILNOTES_TEST_ROOT');Check((Root<>'') and TAppPaths.DataDirectory.StartsWith(Root),'Isolated storage required');
  TDirectory.CreateDirectory(TAppPaths.DataDirectory);TFile.Copy(ParamStr(1),TAppPaths.DefaultDatabaseFile,True);
  Target:=TReminderTarget.Create('sticky','51cab944-0920-4f5e-a5e7-34672f3a01d1','Title is never executable','2000-01-01T10:00:00Z');
  Check(TReminderTarget.Decode(Target.Encode,Decoded) and (Decoded.ID=Target.ID) and (Decoded.Kind='sticky'),'Payload roundtrip');
  Check(not TReminderTarget.Decode('{"kind":"url","id":"https://example.invalid","due":"x"}',Decoded),'Reject external URLs');
  Check(not TReminderTarget.Decode('{"kind":"mail","id":"../../other","due":"x"}',Decoded),'Reject paths');
  Check(not TReminderTarget.Decode('[]',Decoded),'Reject array payload');Check(not TReminderTarget.Decode('invalid',Decoded),'Reject malformed payload');
  var Other:=Target;Other.ID:='a1cab944-0920-4f5e-a5e7-34672f3a01d1';
  Check(TReminderProtocol.ParseURL(TReminderProtocol.URL([Target,Other]),Targets) and (Length(Targets)=2) and (Targets[0].ID=Target.ID) and (Targets[1].ID=Other.ID),'Persisted launch preserves distinct target IDs');
  Check(not TReminderProtocol.ParseURL('https://example.invalid/',Targets),'Protocol rejects external schemes');
  Check(not TReminderProtocol.ParseURL('mailnotes-agent:reminder/%22bad%22',Targets),'Protocol rejects malformed batch');
  TReminderProtocol.Enqueue([Target]);TReminderProtocol.Enqueue([Other]);Calls:=0;
  while TReminderProtocol.TakePending(Targets) do begin
    Check((Length(Targets)=1) and ((Targets[0].ID=Target.ID) or (Targets[0].ID=Other.ID)),'Pending invocation preserves target');Inc(Calls);
  end;Check(Calls=2,'Both pending invocations survive independent launches and are consumed once');

  Check(TLanguageSettings.ActiveLanguage=ParamStr(2),'Requested test language must be active');
  var Receipt:=TReminderTarget.Create('received',Target.ID,'TEST','2026-12-16T08:00:00Z');Receipt.Sender:='Blabla';
  Check(TReminderTarget.Decode(Receipt.Encode,Decoded) and (Decoded.Kind='received') and (Decoded.Sender='Blabla'),'Receipt payload preserves sender and kind');
  Check(TReminderProtocol.ParseURL(TReminderProtocol.URL([Receipt]),Targets) and (Targets[0].Sender='Blabla'),'Receipt activation protocol roundtrip');
  if TLanguageSettings.ActiveLanguage='de' then Check(Receipt.ReceivedText='Desktop-Notiz „TEST“ von „Blabla“ empfangen.','German receipt')
  else if TLanguageSettings.ActiveLanguage='en' then Check(Receipt.ReceivedText='Desktop note “TEST” received from “Blabla”.','English receipt')
  else Check(Receipt.ReceivedText='Desktopnotitie ‘TEST’ ontvangen van ‘Blabla’.','Dutch receipt');
  Receipt.Title:='Line'+#13#10+'two';Check(not Receipt.ReceivedText.Contains(#10),'Receipt is a single concise sentence');

  if TLanguageSettings.ActiveLanguage='en' then Check(AgentText('Notiz anzeigen')='Show note','English action text')
  else if TLanguageSettings.ActiveLanguage='nl' then Check(AgentText('Notiz anzeigen')='Notitie tonen','Dutch action text')
  else Check(AgentText('Notiz anzeigen')='Notiz anzeigen','German action text');
{$IFDEF MACOS}
  Category:=TMacReminderActions.BuildCategory;
  Check(Category.actions.count=2,'Mac has two notification options');
  Check(NSStrToStr(TUNNotificationAction.Wrap(Category.actions.objectAtIndex(0)).title)=AgentText('Notiz anzeigen'),'Mac localized show action');
  Check(NSStrToStr(TUNNotificationAction.Wrap(Category.actions.objectAtIndex(1)).title)=AgentText('Notiz schließen'),'Mac localized close action');
  Request:=TMacReminderActions.BuildRequest(Target,'Test only: not delivered');
  Check((NSStrToStr(Request.content.categoryIdentifier)='mailnotes-reminder') and
    (NSStrToStr(Request.content.subtitle)=Target.Title),'Mac request category and subject');
  Calls:=0;Mac:=TMacReminderActions.Create(procedure(const Value:TReminderTarget;CloseNote:Boolean)
    begin Check(Value.ID=Target.ID,'Mac notification routes exact ID');Inc(Calls);LastClose:=CloseNote;end,False);
  try
    Mac.RouteAction(Target.Encode,'invalid');Mac.ProcessActions;Check(Calls=0,'Ignore unknown actions');
    Mac.RouteAction(Target.Encode,'show');Check(Calls=0,'Mac native response waits for main-thread processing');
    Mac.ProcessActions;Check((Calls=1) and not LastClose,'Mac show action');
    Mac.RouteAction(Target.Encode,'close');Mac.ProcessActions;Check((Calls=2) and LastClose,'Mac close action');
    Mac.RouteAction('{"kind":"url"}','show');Mac.ProcessActions;Check(Calls=2,'Ignore malformed native target');
  finally Mac.Free;end;
{$ENDIF}
  if TLanguageSettings.ActiveLanguage='en' then Check(AgentText('Notiz schließen')='Close note','English close action')
  else if TLanguageSettings.ActiveLanguage='nl' then Check(AgentText('Notiz schließen')='Notitie sluiten','Dutch close action');
  DB:=TDatabase.Create;Server:=nil;Store:=nil;
  try
   DB.Open;N:=TNote.Create('<reminder-a@example.invalid>');
   try N.Content:='Unchanged **content**';N.Subject:='Mail A';N.ReminderUTC:='2000-01-01T10:00:00Z';DB.Save(N,0,nil);ID:=N.MailNotesID;finally N.Free;end;
   N:=TNote.Create('<reminder-b@example.invalid>');
   try N.Content:='Second note';N.Subject:='Mail B';N.ReminderUTC:='2000-01-02T10:00:00Z';DB.Save(N,0,nil);ID2:=N.MailNotesID;finally N.Free;end;
   Calls:=0;Failed:=False;
   try DB.NotifyDueReminderTargets(procedure(const Items:TReminderTargets) begin raise Exception.Create('delivery-failed');end);
   except on E:Exception do Failed:=E.Message='delivery-failed';end;Check(Failed,'Delivery failure reported');
   DB.NotifyDueReminderTargets(procedure(const Items:TReminderTargets) begin Targets:=Copy(Items);Inc(Calls);end);
   Check((Calls=1) and (Length(Targets)=2) and (Targets[0].ID=ID) and (Targets[1].ID=ID2),'Ordered immutable batch after retry');
   Check((Targets[0].Title='Mail A') and (Targets[0].Kind='mail'),'Display title and kind');Target:=Targets[0];
   DB.NotifyDueReminderTargets(procedure(const Items:TReminderTargets) begin Inc(Calls);end);Check(Calls=1,'No duplicate delivery');
   DB.Close;DB.Open;DB.NotifyDueReminderTargets(procedure(const Items:TReminderTargets) begin Inc(Calls);end);Check(Calls=1,'No duplicate after restart');
   Server:=THttpServer.Create(DB);Server.Start;
   N:=DB.FindByMailNotesID(ID);try DB.SetNoteLocked(ID,True,N.Revision);finally N.Free;end;
   Server.ActivateReminderTarget(Target,False);S:=Server.ReminderEditorSnapshotForTest;
   Check((S.MailID=ID) and (S.State='open'),'Mail reminder opens exact note');
   Server.ActivateReminderTarget(Target,False);Check(Server.ReminderEditorSnapshotForTest.Token=S.Token,'Repeated click reuses session');
   var OtherTarget:=Target;OtherTarget.ID:=ID2;Server.ActivateReminderTarget(OtherTarget,True);
   Check(not Server.ReminderEditorSnapshotForTest.CloseRequested,'Close cannot affect another mail note');
   Server.ActivateReminderTarget(Target,True);Check(Server.ReminderEditorSnapshotForTest.CloseRequested,'Close requests normal save-before-close');
   N:=DB.FindByMailNotesID(ID);try Check(N.IsLocked and (N.Content='Unchanged **content**') and (N.ReminderUTC=Target.DueUTC),'Opening and closing preserve content, lock and WVL');finally N.Free;end;
   Check(DB.DeleteNote(ID2,''),'Delete mail B');Failed:=False;
   try Server.ActivateReminderTarget(OtherTarget,False);except Failed:=True;end;Check(Failed,'Old notification cannot revive deleted mail note');
   Store:=TStickyNotes.Create(TPath.Combine(TAppPaths.DataDirectory,'StickyNotes'));A:=Store.CreateBlank;B:=Store.CreateBlank;
   Store.Rename(A,'Desktop A');Store.Rename(B,'Desktop B');Stamp:='2000-01-01T10:00:00.000Z';Store.SetReminder(A,Stamp,'');
   Server.SetStickyReminderTargetNotifier(procedure(const Items:TReminderTargets) begin StickyTargets:=Copy(Items);end);Server.StickyTickForTest;
   Check((Length(StickyTargets)=1) and (StickyTargets[0].ID=A) and (StickyTargets[0].Title='Desktop A'),'Desktop notifier preserves exact ID and title');
   Target:=StickyTargets[0];Server.ActivateReminderTarget(Target,False);S:=Server.StickySnapshotForTest(A);Check(S.State='open','Explicit notification opens desktop note');
   Store.SetReminder(A,'2099-01-01T10:00:00.000Z',Stamp);Server.ActivateReminderTarget(Target,True);
   Check(not Server.StickySnapshotForTest(A).CloseRequested,'Stale notification does not hide rescheduled note');
   Target.DueUTC:='2099-01-01T10:00:00.000Z';Server.ActivateReminderTarget(Target,True);Check(Server.StickySnapshotForTest(A).CloseRequested,'Desktop close follows normal save-before-close');
   D:=Store.Get(A);try Check(D.GetValue<string>('reminderUtc')=Target.DueUTC,'Closing does not clear reminder');finally D.Free;end;
   Server.DeleteStickyNote(B);OtherTarget:=TReminderTarget.Create('sticky',B,'Deleted',Stamp);Failed:=False;
   try Server.ActivateReminderTarget(OtherTarget,False);except Failed:=True;end;Check(Failed,'Old notification cannot recreate deleted desktop note');
   WriteLn('PASS reminder targets: retry/dedup/restart, exact mail/desktop routing, preserved locks/content/WVL, save-before-close, stale/deleted targets, ',TLanguageSettings.ActiveLanguage);
  finally Server.Free;Store.Free;DB.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
