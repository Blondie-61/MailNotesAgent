program StickyRevealTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,System.DateUtils,uStickyWindows;
procedure Check(V:Boolean;const M:string);
begin if not V then raise Exception.Create(M);end;
procedure Context(W:TStickyWindows;const App:string);
var E:TJSONObject;
begin
 E:=TJSONObject.Create.AddPair('activeApp',App).AddPair('activeTitle','Project').AddPair('activePath','').AddPair('activeWindowId','test')
 .AddPair('apps',TJSONArray.Create).AddPair('windows',TJSONArray.Create).AddPair('titleAccess',TJSONBool.Create(True))
 .AddPair('sampledAt',DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True));
 try W.TestContext(E);finally E.Free;end;
 W.Tick;
end;
function Displayed(W:TStickyWindows):Boolean;
var L:TJSONArray;
begin L:=W.List;try Result:=L.Items[0].GetValue<Boolean>('displayed');finally L.Free;end;end;
var W:TStickyWindows;Root,ID,Token:string;P:TJSONObject;Blocked:Boolean;
begin
 try
  Root:=GetEnvironmentVariable('MAILNOTES_TEST_ROOT');Check(Root<>'','Isolated test root required');
  W:=TStickyWindows.Create(TPath.Combine(Root,'StickyNotes'),'http://localhost:48580/');
  try
   ID:=W.Store.CreateBlank;W.Store.Options(ID,'',-1,1);
   P:=TJSONObject.Create.AddPair('enabled',TJSONBool.Create(True)).AddPair('foregroundOnly',TJSONBool.Create(True)).AddPair('appId','target.app').AddPair('titleContains','Project');
   try W.Store.SetContext(ID,P);finally P.Free;end;
   Context(W,'other.app');W.Restore;Context(W,'other.app');
   Check(not Displayed(W),'Startup preserves waiting context without forcing reveal');
   W.BeginBackupRestore;W.EndBackupRestore(False);
   W.Toggle(ID);Token:=W.TestSnapshot(ID).Token;
   Check(Displayed(W),'Menu click reveals waiting note without matching context');
   Check(not W.TestSnapshot(ID).CloseRequested,'Waiting note is not toggled closed');
   Blocked:=False;try W.BeginBackupRestore;except Blocked:=True;end;Check(Blocked,'Manually revealed editor still protects unsaved work');
   Context(W,'other.app');Check(Displayed(W),'Manual reveal remains visible while context is unmatched');
   W.Toggle(ID);Check(W.TestSnapshot(ID).CloseRequested,'Second click on visible local note requests safe save and close');
   W.Hide(ID,Token);Check(not Displayed(W),'Closed note is hidden');
   W.Toggle(ID);Token:=W.TestSnapshot(ID).Token;
   W.Store.Options(ID,'',-1,-1,-1,1);W.Apply(ID);W.Toggle(ID);
   P:=W.Store.Get(ID);try Check(not P.GetValue<Boolean>('ghost'),'Menu exits ghost mode');finally P.Free;end;
   Check(not W.TestSnapshot(ID).CloseRequested and Displayed(W),'Ghost menu click reveals rather than hides');
   Context(W,'target.app');Check(Displayed(W),'Matching context resumes normal attachment');
   Context(W,'other.app');Check(not Displayed(W),'Normal attachment hides after leaving matching context');
   W.Toggle(ID);Check(Displayed(W),'Waiting note can be manually revealed again');
   WriteLn('PASS waiting menu reveal, safe second-click close, ghost exit, attachment resumption and passive startup');
  finally W.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
