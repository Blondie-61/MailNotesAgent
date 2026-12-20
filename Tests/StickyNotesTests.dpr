program StickyNotesTests;
{$APPTYPE CONSOLE}
uses System.SysUtils,System.IOUtils,System.JSON,System.NetEncoding,uNote,uDatabase,uStickyNotes;
procedure Check(Value:Boolean;const Message:string);
begin if not Value then raise Exception.Create(Message);end;
var Root,ID,ImageID,Before:string;Store:TStickyNotes;N:TNote;Images:TArray<TNoteImage>;D,P,R:TJSONObject;Failed:Boolean;
begin
 try
  Root:=TPath.Combine(TPath.GetTempPath,'MailNotes-Sticky-'+TGUID.NewGuid.ToString);Store:=TStickyNotes.Create(Root);N:=TNote.Create;
  try
    ImageID:='51cab944-0920-4f5e-a5e7-34672f3a01d1';N.MailNotesID:='cf4930e6-8886-443a-bf58-5c918392db17';N.Subject:='Original mail';N.MailboxAddress:='test@example.invalid';
    N.Content:='**Original**'+sLineBreak+'![Bild](mailnotes-image:'+ImageID+')';N.ReminderUTC:='2030-01-01';N.CompletedUTC:='2029-01-01';N.IsLocked:=True;
    SetLength(Images,1);Images[0].ImageID:=ImageID;Images[0].MediaType:='image/png';Images[0].Data:=TNetEncoding.Base64.DecodeStringToBytes('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=');
    ID:=Store.CopyNote(N,Images,'mint');N.Content:='Changed original';Images[0].Data[0]:=0;
    D:=Store.Get(ID);try Check(D.GetValue<string>('content').Contains('**Original**'),'Independent text copy');Check(D.GetValue('reminderUtc')=nil,'No copied WVL workflow');Check(D.GetValue<string>('color')='mint','Chosen background persisted');finally D.Free;end;
    Check(Store.Image(ID,ImageID).Data[0]=$89,'Image bytes independent from source');
    // Simulate a copy made by the first prototype, before file references existed.
    D:=Store.Get(ID);try D.RemovePair('fileLinks').Free;TFile.WriteAllText(TPath.Combine(TPath.Combine(Root,ID),'note.json'),D.ToJSON,TEncoding.UTF8);finally D.Free;end;
    var FileRefs:TArray<TNoteFileLink>;SetLength(FileRefs,1);FileRefs[0].ID:='legacy-file';FileRefs[0].Path:='/original/reference.pdf';FileRefs[0].Platform:='MacOS';
    Store.EnsureFileLinks(ID,FileRefs);FileRefs[0].Path:='/later/change.pdf';Store.EnsureFileLinks(ID,FileRefs);
    D:=Store.Get(ID);try Check(D.GetValue<TJSONArray>('fileLinks').Items[0].GetValue<string>('path')='/original/reference.pdf','Legacy links captured once, never synced');finally D.Free;end;

    Store.Options(ID,'blue',1,0);
    D:=Store.Get(ID);try Before:=D.GetValue<string>('closedUtc');Check(Before<>'','Close timestamp captured');finally D.Free;end;
    Store.Options(ID,'mint',-1,0);D:=Store.Get(ID);try Check(D.GetValue<string>('closedUtc')=Before,'Repeated hide/options preserve close timestamp');finally D.Free;end;
    Store.Options(ID,'',-1,1);D:=Store.Get(ID);try Check(D.GetValue<string>('closedUtc')=Before,'Reopening preserves last close timestamp');finally D.Free;end;
    Store.Options(ID,'blue',1,0);Store.Bounds(ID,42,63,480,620);Store.Free;Store:=TStickyNotes.Create(Root);
    D:=Store.Get(ID);try Check(not D.GetValue<Boolean>('visible') and D.GetValue<Boolean>('topmost'),'Hide/pin survives restart');Check((D.GetValue<Integer>('x')=42) and (D.GetValue<Integer>('height')=620),'Window bounds survive restart');finally D.Free;end;
    Store.Collapse(ID,True,48,42,63,480,620,True);
    D:=Store.Get(ID);try Check(D.GetValue<Boolean>('collapsed'),'Collapse flag');Check((D.GetValue<Integer>('height')=48) and (D.GetValue<Integer>('y')=635),'Mac top edge preserved');Check(D.GetValue<Integer>('revision')=1,'Folding must not change content revision');finally D.Free;end;
    Store.Free;Store:=TStickyNotes.Create(Root);Store.Collapse(ID,False,48,42,635,480,48,True);
    D:=Store.Get(ID);try Check((D.GetValue<Integer>('height')=620) and (D.GetValue<Integer>('y')=63),'Expand restores original top/height after restart');finally D.Free;end;
    Store.Collapse(ID,True,48,42,63,480,620,False);
    D:=Store.Get(ID);try Check(D.GetValue<Integer>('y')=63,'Windows top edge preserved');finally D.Free;end;
    Store.Collapse(ID,False,48,42,63,480,48,False);
    for var TopAnchored in [False,True] do begin
      var HeaderY:=63;
      if TopAnchored then HeaderY:=635;
      Store.Collapse(ID,True,48,42,63,480,620,TopAnchored);
      Store.Collapse(ID,True,48,42,HeaderY,480,48,TopAnchored,1);
      D:=Store.Get(ID);try
        Check((D.GetValue<Integer>('compactView')=1) and (D.GetValue<Integer>('width')=52) and (D.GetValue<Integer>('height')=52),'Square dimensions');
        Check(not TopAnchored or (D.GetValue<Integer>('y')=HeaderY-4),'Square preserves the top edge');
        HeaderY:=D.GetValue<Integer>('y');
      finally D.Free;end;
      Store.Bounds(ID,88,HeaderY+10,52,52);
      Store.Collapse(ID,True,48,88,HeaderY+10,52,52,TopAnchored,2);
      Store.Free;Store:=TStickyNotes.Create(Root);
      D:=Store.Get(ID);try
        Check((D.GetValue<Integer>('compactView')=2) and (D.GetValue<Integer>('width')=44) and (D.GetValue<Integer>('height')=44),'Pin dimensions persist across restart');
        HeaderY:=D.GetValue<Integer>('y');
      finally D.Free;end;
      Store.Bounds(ID,125,HeaderY+20,44,44);
      Store.Collapse(ID,False,48,125,HeaderY+20,44,44,TopAnchored);
      D:=Store.Get(ID);try
        Check(not D.GetValue<Boolean>('collapsed') and (D.GetValue<Integer>('compactView')=0),'Pin unrolls to a normal note');
        Check((D.GetValue<Integer>('width')=480) and (D.GetValue<Integer>('height')=620) and (D.GetValue<Integer>('x')=125),'Restore expanded size at the dragged position');
        Check(D.GetValue<Integer>('y')=93,'Preserve the dragged top edge');
      finally D.Free;end;
    end;

    Store.Collapse(ID,True,48,125,93,480,620,False);
    Store.Collapse(ID,True,48,125,93,480,48,False,1);
    Store.Collapse(ID,True,48,125,93,52,52,False,2);
    Store.Options(ID,'',-1,0,-1,1);
    Store.ResetPlacement(ID,1000,200,800,760);
    D:=Store.Get(ID);try
      Check(D.GetValue<Boolean>('visible') and not D.GetValue<Boolean>('ghost'),'Hidden ghost pin is shown and can be clicked');
      Check(not D.GetValue<Boolean>('collapsed') and (D.GetValue<Integer>('compactView')=0),'Reset unrolls the pin');
      Check((D.GetValue<Integer>('width')=480) and (D.GetValue<Integer>('height')=620),'Reset restores expanded size');
      Check((D.GetValue<Integer>('x')=1080) and (D.GetValue<Integer>('y')=280),'Reset uses the default offset on the management screen');
      Check(D.GetValue<Integer>('revision')=1,'Reset preserves the content revision');
    finally D.Free;end;
    P:=TJSONObject.Create.AddPair('content','Sticky changed').AddPair('links','').AddPair('expectedRevision',TJSONNumber.Create(1)).AddPair('imageUploads',TJSONArray.Create);
    try R:=Store.Save(ID,P);R.Free;Check(N.Content='Changed original','Sticky edits do not affect original');
      Before:=TFile.ReadAllText(TPath.Combine(TPath.Combine(Root,ID),'note.json'));
      Failed:=False;try R:=Store.Save(ID,P);R.Free;except on E:EStickyConflict do Failed:=True;end;Check(Failed,'Stale save rejected');
      Check(Before=TFile.ReadAllText(TPath.Combine(TPath.Combine(Root,ID),'note.json')),'Rejected save is atomic');
      TStickyNotes.SetValue(P,'expectedRevision',TJSONNumber.Create(2));TStickyNotes.SetValue(P,'content',TJSONString.Create('![missing](mailnotes-image:'+ImageID+')'));
      Failed:=False;try R:=Store.Save(ID,P);R.Free;except on E:EInvalidNoteImage do Failed:=True;end;Check(Failed,'Missing images cannot erase last saved note');
      Check(Before=TFile.ReadAllText(TPath.Combine(TPath.Combine(Root,ID),'note.json')),'Image failure preserves old document');
    finally P.Free;end;
    Failed:=False;try D:=Store.Get('../outside');D.Free;except Failed:=True;end;Check(Failed,'Path traversal rejected');
    Store.Delete(ID);var A:=Store.List;try Check(A.Count=0,'Explicit deletion removes only sticky copy');finally A.Free;end;
    Check(N.Content='Changed original','Deleting copy leaves source intact');
    var BlankID := Store.CreateBlank;
    var SecondID := Store.CreateBlank;
    Check(BlankID <> SecondID, 'Each free sticky note has its own ID');
    D := Store.Get(BlankID);
    try
      Check(D.GetValue<string>('sourceMailId') = '', 'Free sticky has no source message');
      Check(D.GetValue<string>('sourceMailbox') = '', 'Free sticky has no mailbox');
      Check(D.GetValue<string>('content') = '', 'Free sticky starts empty');
    finally
      D.Free;
    end;
    var Reference := TPath.Combine(Root, 'Beispiel.pdf');
    TFile.WriteAllText(Reference, 'original');
    Check(Store.AddFileLinks(BlankID, [Reference, Reference], 'MacOS') = 1, 'Duplicate file links are ignored');
    Check(Store.Rename(BlankID, '  Projektplan  ') = 'Projektplan', 'Rename trims the title');
    Failed := False;
    try
      Store.Rename(BlankID, '   ');
    except
      on E: Exception do Failed := True;
    end;
    Check(Failed, 'Blank title rejected');
    Failed := False;
    try
      Store.Rename(BlankID, 'Erste' + #10 + 'Zweite');
    except
      on E: Exception do Failed := True;
    end;
    Check(Failed, 'Multiline title rejected');
    P := TJSONObject.Create.AddPair('content', 'Freie Notiz')
      .AddPair('expectedRevision', TJSONNumber.Create(1)).AddPair('imageUploads', TJSONArray.Create);
    try
      R := Store.Save(BlankID, P);
      R.Free;
    finally
      P.Free;
    end;
    Store.Free;
    Store := TStickyNotes.Create(Root);
    D := Store.Get(BlankID);
    try
      Check(D.GetValue<string>('content') = 'Freie Notiz', 'Free sticky persists after restart');
      Check(D.GetValue<string>('title') = 'Projektplan', 'Autosave and restart preserve the renamed title');
      var LinkedFile := D.GetValue<TJSONArray>('fileLinks').Items[0];
      Check(LinkedFile.GetValue<string>('path') = Reference, 'Free sticky retains the original path');
      Store.DeleteFileLink(BlankID, LinkedFile.GetValue<string>('id'));
      Check(TFile.ReadAllText(Reference) = 'original', 'Removing a link preserves the original file');
    finally
      D.Free;
    end;
    D := Store.Get(SecondID);
    try
      Check(D.GetValue<string>('content') = '', 'Editing one free sticky leaves the other empty');
    finally
      D.Free;
    end;
    WriteLn('PASS free sticky creation, storage and reopen without a source message');
    for var Color in ['cream','white','gray','mint','blue','lavender','rose','apricot'] do Check(TStickyNotes.ValidColor(Color),'Palette whitelist');Check(not TStickyNotes.ValidColor('black'),'Non-palette background rejected');
    WriteLn('PASS sticky copies: independent text/images, no workflow sync, colors, pin/hide/bounds persistence, atomic save/conflict/image failure, path validation and deletion');
  finally N.Free;Store.Free;if TDirectory.Exists(Root) then TDirectory.Delete(Root,True);end;
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
