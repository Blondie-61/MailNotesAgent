program NoteEditorSessionTests;
{$APPTYPE CONSOLE}
uses System.SysUtils, System.IOUtils, uNoteEditorSession, uNoteEditorWindow;
procedure Check(Value:Boolean;const Message:string);
begin if not Value then raise Exception.Create(Message);end;
var S:TNoteEditorSession;Token,Other:string;Failed:Boolean;Paths:TArray<string>;
begin
 try
  S:=TNoteEditorSession.Create;
  try
   Token:=S.BeginEdit('mail-A','Test','http://localhost:48580/',1,7,True);
   Check(S.Snapshot(Token).EditedBeforeOpen,'Source dirty state transferred');
   Check(S.BeginEdit('mail-A','Test','http://localhost:48580/',1,7)=Token,'Reopening same note reuses session');
   Failed:=False;try S.BeginEdit('mail-B','Other','http://localhost:48580/',2,7);except on E:Exception do Failed:=True;end;Check(Failed,'Different note cannot replace active session');
   Check(S.AcceptFiles([TPath.Combine(TPath.GetTempPath,'reference.pdf')]),'Absolute native file accepted');
   Check(not S.AcceptFiles(['relative.pdf']),'Relative path rejected');
   Paths:=S.TakeFiles(Token);Check((Length(Paths)=1) and (Length(S.TakeFiles(Token))=0),'Drop batch delivered only once');
   S.FilesSaved(Token,'saved',True);Check(S.Snapshot(Token).FilesRevision=1,'Native file changes have their own revision');
   S.MarkReady(Token);Check(S.Snapshot(Token).Ready,'Webview readiness acknowledged');
   S.QueueMailLink(Token,'mailnotes:target-A');Check(S.Snapshot(Token).MailLinkPending,'Mail link queued');
   Check(S.TakeMailLink(Token)='mailnotes:target-A','Outlook receives exact link');Check(S.TakeMailLink(Token)='','Mail link delivered once');
   Failed:=False;try S.QueueMailLink(Token,'https://example.invalid');except Failed:=True;end;Check(Failed,'Only mail links can be handed to Outlook');
   S.RequestClose;Check(S.Snapshot(Token).CloseRequested and (S.Snapshot(Token).CloseRevision=1),'Close waits for save acknowledgement');
   Check(not S.AcceptFiles([TPath.Combine(TPath.GetTempPath,'late.pdf')]),'Closing session rejects late drop');
   S.RequestClose;Check(S.Snapshot(Token).CloseRevision=2,'User can retry a failed close');
   S.AdvanceGeneration(Token,8);Check(S.Snapshot(Token).Generation=8,'Own version restore advances session generation');
   S.Close(Token);Check(S.Snapshot(Token).State='closed','Close acknowledged');
   Other:=S.BeginEdit('mail-B','Other','http://localhost:48580/',2,8);
   Check((Other<>Token) and not S.Snapshot(Other).EditedBeforeOpen,'New note gets independent token/state');
   Failed:=False;try S.Snapshot(Token);except on E:Exception do Failed:=True;end;Check(Failed,'Stale session token rejected');
   S.Fail('test failure');Check(S.Snapshot(Other).State='error','Native initialization failure visible');
  finally S.Free;end;
  WriteLn('PASS editor session: pinned identity, reuse, native paths, single drop batch, close/save handshake, generation and stale tokens');
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
