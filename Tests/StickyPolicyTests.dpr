program StickyPolicyTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,uStickyPolicy,uStickyNotes,uNote;
procedure Check(B:Boolean;const S:string);begin if not B then raise Exception.Create(S);end;
var Root,ID,UTC:string;Store:TStickyNotes;N:TNote;D,R:TJSONObject;Windows:TJSONArray;Failed:Boolean;
begin
 try
  Root:=TPath.Combine(TPath.GetTempPath,'MailNotes-Policy-'+TGUID.NewGuid.ToString);Store:=TStickyNotes.Create(Root);N:=TNote.Create;
  try
   N.MailNotesID:='51cab944-0920-4f5e-a5e7-34672f3a01d1';N.Content:='Unchanged original';N.Subject:='Reminder copy';ID:=Store.CopyNote(N,nil,'white');
   R:=TJSONObject.Create.AddPair('enabled',TJSONBool.Create(True)).AddPair('appId','files').AddPair('titleContains','project').AddPair('foregroundOnly',TJSONBool.Create(True));
   Windows:=TJSONArray.Create;Windows.AddElement(TJSONObject.Create.AddPair('appId','files').AddPair('title','Project A'));
   try
    Check(TStickyPolicy.Matches(nil,'','',Windows,False),'Legacy copies always match');
    Check(TStickyPolicy.Matches(R,'FILES','Project A',Windows,True),'App/title match case insensitive');
    Check(not TStickyPolicy.Matches(R,'browser','Project A',Windows,True),'App/title combine as AND');
    Check(not TStickyPolicy.Matches(R,'files','Other folder',Windows,True),'Foreground title required');
    TStickyNotes.SetValue(R,'foregroundOnly',TJSONBool.Create(False));
    Check(TStickyPolicy.Matches(R,'browser','Other',Windows,True),'Background window title matches when opt-out selected');
    Check(not TStickyPolicy.Matches(R,'browser','Other',Windows,False),'No title permission must fail closed');
    var Multi:=TJSONObject.ParseJSONValue('{"enabled":true,"foregroundOnly":true,"targets":[{"appId":"files","appName":"Files","title":"Old title","path":"/Projects/One","windowId":"old-id"},{"appId":"editor","title":"Other document","path":"","windowId":"older"},{"appId":"app","title":"","path":"","windowId":"untitled-session"}]}') as TJSONObject;
    try
      var Normalized:=TStickyPolicy.NormalizeContext(Multi);Normalized.Free;
      Check(TStickyPolicy.Matches(Multi,'files','Renamed window',Windows,True,'/Projects/One/','new-id'),'Path restores association after title and window ID change');
      Check(not TStickyPolicy.Matches(Multi,'files','Old title',Windows,True,'/Projects/Two','old-id'),'Same title or ID must never override a different path');
      Check(not TStickyPolicy.Matches(Multi,'other-app','Old title',Windows,True,'/Projects/One','old-id'),'Path and app combine as AND');
      Check(TStickyPolicy.Matches(Multi,'editor','Other document',Windows,True,'','new-window'),'Alternative title target matches after reopening');
      Check(not TStickyPolicy.Matches(Multi,'editor','Other document extra',Windows,True),'Picked title uses exact matching');
      Check(TStickyPolicy.Matches(Multi,'app','',Windows,True,'','untitled-session'),'Untitled current window can match');
      Check(not TStickyPolicy.Matches(Multi,'app','',Windows,True,'','new-session'),'Untitled window identity must not match another session');
      Check(not TStickyPolicy.Matches(Multi,'files','Old title',Windows,False,'/Projects/One','old-id'),'Missing access fails closed for path targets');
      TStickyNotes.SetValue(Multi,'foregroundOnly',TJSONBool.Create(False));
      var Candidates:=TJSONArray.Create;
      try
        Candidates.AddElement(TJSONObject.Create.AddPair('appId','files').AddPair('title','New title').AddPair('path','/Projects/One').AddPair('windowId','reopened'));
        Check(TStickyPolicy.Matches(Multi,'browser','Other',Candidates,True),'Background path matches when opt-out selected');
        Check(not TStickyPolicy.Matches(Multi,'browser','Other',nil,True),'Background needs an actual matching window');
      finally Candidates.Free;end;
      Store.SetContext(ID,Multi);D:=Store.Policy(ID);try Check(D.GetValue<TJSONObject>('context').GetValue<TJSONArray>('targets').Count=3,'Multiple targets persist separately from content');finally D.Free;end;
      var Invalid:=TJSONObject.ParseJSONValue('{"enabled":true,"targets":[]}') as TJSONObject;
      try Failed:=False;try Normalized:=TStickyPolicy.NormalizeContext(Invalid);Normalized.Free;except Failed:=True;end;Check(Failed,'Enabled empty selection must be rejected');finally Invalid.Free;end;
    finally Multi.Free;end;
    Store.SetContext(ID,R);D:=Store.Policy(ID);try Check(D.GetValue<TJSONObject>('context').GetValue<string>('titleContains')='project','Context persists');finally D.Free;end;
    Store.SetReminder(ID,'2030-01-02T03:04:00Z','');D:=Store.Policy(ID);try UTC:=D.GetValue<string>('reminderUtc');finally D.Free;end;
    Check(Length(Store.ClaimDue('2030-01-02T03:03:59Z'))=0,'Future reminder never fires early');
    Check(Length(Store.ClaimDue('2030-01-02T03:04:00Z'))=1,'Reminder fires exactly at due time');
    Check(Length(Store.ClaimDue('2030-01-03T03:04:00Z'))=0,'Same term never repeats');
    Store.Free;Store:=TStickyNotes.Create(Root);Check(Length(Store.ClaimDue('2030-01-03T03:04:00Z'))=0,'Notification claim survives restart');
    Store.SetReminder(ID,'2030-01-02T03:19:00Z',UTC);D:=Store.Policy(ID);try UTC:=D.GetValue<string>('reminderUtc');finally D.Free;end;
    Store.RetryReminder(ID,'2030-01-02T03:04:00.000Z');Check(Length(Store.ClaimDue('2030-01-02T03:18:59Z'))=0,'Old delivery failure must not undo new snooze');
    Check(Length(Store.ClaimDue('2030-01-02T03:19:00Z'))=1,'Snoozed reminder fires at new term');
    Store.RetryReminder(ID,UTC);Check(Length(Store.ClaimDue('2030-01-02T03:19:01Z'))=1,'Failed system delivery can retry');
    Failed:=False;try Store.SetReminder(ID,'2030-01-04T00:00:00Z','old');except on E:EStickyConflict do Failed:=True;end;Check(Failed,'Stale dialog cannot overwrite changed reminder');
    Store.SetReminder(ID,'',UTC);Check(Length(Store.ClaimDue('2099-01-01T00:00:00Z'))=0,'Removed reminder stays removed');
    D:=Store.Get(ID);try Check(D.GetValue<Integer>('revision')=1,'Policy changes do not create content versions');Check(D.GetValue<string>('content')='Unchanged original','Policies do not change note text');finally D.Free;end;
    var Presets:=TStickyPolicy.ParseSnooze('5,15;120 5,0,-1,bad,99999');Check((Length(Presets)=3) and(Presets[0]=5) and(Presets[2]=120),'INI intervals validate, preserve order and deduplicate');Check(Length(TStickyPolicy.ParseSnooze('bad'))=8,'Invalid INI falls back to eight defaults');
   finally Windows.Free;R.Free;end;
   Store.Bounds(ID,80,90,StickyMinWidth,StickyMinHeight);D:=Store.Get(ID);try Check((D.GetValue<Integer>('width')=StickyMinWidth) and (D.GetValue<Integer>('height')=StickyMinHeight),'Compact dimensions persist');finally D.Free;end;
   Store.Collapse(ID,True,48,80,90,StickyMinWidth,StickyMinHeight,False);Store.Collapse(ID,False,48,80,90,StickyMinWidth,48,False);D:=Store.Get(ID);
   try Check(D.GetValue<Integer>('height')=StickyMinHeight,'Unfold restores compact height instead of old 240 minimum');finally D.Free;end;
   WriteLn('PASS sticky policies: foreground/background AND matching, fail-closed permissions, UTC reminders, snooze/restart/delivery retry, stale updates, separate content revision and INI presets');
  finally N.Free;Store.Free;if TDirectory.Exists(Root) then TDirectory.Delete(Root,True);end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
