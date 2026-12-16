program ToolbarStateTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,uStickyNotes,uNote,
{$IFDEF MSWINDOWS}Winapi.Windows{$ELSE}Posix.Stdlib{$ENDIF};
procedure Check(Value:Boolean;const S:string);begin if not Value then raise Exception.Create(S);end;
var Root,ID:string;Store:TStickyNotes;N:TNote;D:TJSONObject;Y:Integer;
begin
 try
 Root:=TPath.Combine(TPath.GetTempPath,'mn-toolbar-'+TGUID.NewGuid.ToString);
 {$IFDEF MSWINDOWS}SetEnvironmentVariable('MAILNOTES_TEST_ROOT',PChar(Root));{$ELSE}setenv('MAILNOTES_TEST_ROOT',PAnsiChar(UTF8String(Root)),1);{$ENDIF}
 Store:=TStickyNotes.Create(TPath.Combine(Root,'notes'));N:=TNote.Create;
 try
 N.Subject:='Own toolbar test';N.Content:='Unchanged';
 for var TopAnchored in [False,True] do begin
  ID:=Store.CopyNote(N,nil,'white');Store.Options(ID,'',-1,-1,-1,-1,1);
  Store.Collapse(ID,True,36,80,100,420,480,TopAnchored);if TopAnchored then Y:=544 else Y:=100;
  Store.Collapse(ID,True,86,80,Y,420,36,TopAnchored);
  D:=Store.Get(ID);try Check(D.GetValue<Integer>('height')=86,'Collapsed header can grow for actions');Check(D.GetValue<Integer>('expandedHeight')=480,'Keep expanded height');Y:=D.GetValue<Integer>('y');finally D.Free;end;
  if TopAnchored then Check(Y+86=580,'Mac top edge preserved') else Check(Y=100,'Windows top edge preserved');
  Store.Collapse(ID,True,36,80,Y,420,86,TopAnchored);D:=Store.Get(ID);try Y:=D.GetValue<Integer>('y');Check(D.GetValue<Integer>('height')=36,'Header shrinks again');finally D.Free;end;
  Store.Collapse(ID,False,36,80,Y,420,36,TopAnchored);D:=Store.Get(ID);
  try Check((D.GetValue<Integer>('height')=480) and (D.GetValue<Integer>('y')=100),'Restore expanded geometry');Check(D.GetValue<Int64>('revision')=1,'Presentation does not create content revision');finally D.Free;end;
 end;
 Store.Free;Store:=TStickyNotes.Create(TPath.Combine(Root,'notes'));D:=Store.Get(ID);try Check(D.GetValue<Boolean>('toolsPinned'),'Pinned tools survive restart');finally D.Free;end;
 Store.Options(ID,'mint',1,-1);D:=Store.Get(ID);try Check(D.GetValue<Boolean>('toolsPinned'),'Other options preserve toolbar choice');finally D.Free;end;
 Store.Options(ID,'',-1,-1,-1,-1,0);D:=Store.Get(ID);try Check(not D.GetValue<Boolean>('toolsPinned'),'Auto mode persists');finally D.Free;end;
 WriteLn('PASS toolbar preference persistence and folded header grow/shrink on both platform anchors without changing expanded note');
 finally Store.Free;N.Free;TDirectory.Delete(Root,True);end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
