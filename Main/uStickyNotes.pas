unit uStickyNotes;
interface
uses System.SysUtils,System.Classes,System.JSON,System.Generics.Collections,uNote,uDatabase,uStickyPolicy;
type
  EStickyConflict=class(Exception);
  TStickyNotes=class
  private
    FRoot:string;FLock:TObject;FBacklinksRevision:Int64;
    FStackPreviews:TObjectDictionary<string,TJSONObject>;
    function ReadStacks:TJSONArray;
    procedure WriteStacks(Stacks:TJSONArray);
    class function FindStack(Stacks:TJSONArray;const ID:string):TJSONObject;static;
    function Folder(const ID:string):string;
    procedure WriteDocument(const ID:string;Doc:TJSONObject);
    function ReadDocument(const ID:string):TJSONObject;
    procedure RememberTransfer(Doc:TJSONObject);
    procedure PlaceNew(Doc:TJSONObject; const ExcludeID:string=''; OriginX:Integer=0; OriginY:Integer=0; WorkWidth:Integer=0; WorkHeight:Integer=0);
    procedure RequireUnlocked(Doc:TJSONObject);
    procedure PutImage(const ID:string;Images:TJSONArray;const Image:TNoteImage);
    procedure PruneImages(const ID:string;Doc:TJSONObject;const Content:string);
  public
    constructor Create(const Root:string);
    destructor Destroy;override;
    class function ValidColor(const Color:string):Boolean;static;
    class procedure SetValue(Doc:TJSONObject;const Key:string;Value:TJSONValue);static;
    function ImportExchange(Package:TJSONObject;const PeerID,Hash:string):string;
    function CreateBlank: string;
    function SetLocked(const ID:string;Locked:Boolean;ExpectedRevision:Int64):Int64;
    procedure AutoLock(const ID:string);
    function Rename(const ID, NewTitle: string; const Markup: string = ''): string;
    function CopyNote(Note:TNote;const Images:TArray<TNoteImage>;const Color:string;const FileLinks:TArray<TNoteFileLink>=nil):string;
    function Get(const ID:string):TJSONObject;
    function List(IncludeSources:Boolean=False):TJSONArray;
    function StackView(const ID:string):TJSONObject;
    function IsStackFront(const ID:string):Boolean;
    function ActivateStack(const ID,Source:string):string;
    procedure SetStackFan(const ID:string;Fanned:Boolean);
    procedure ChangeStacks(const IDs:TArray<string>;Join:Boolean);
    procedure DropIntoStack(const Target,Source:string;ExpectedTarget:Integer=0;ExpectedSource:Integer=0);
    procedure DetachStackMember(const Front,Member:string);
    procedure ReorderStackMember(const Front,Member,BeforeMember:string);

    function Save(const ID:string;Payload:TJSONObject):TJSONObject;
    function Policy(const ID:string):TJSONObject;
    class function PolicyFromDocument(Doc:TJSONObject):TJSONObject;static;
    procedure SetContext(const ID:string;Rule:TJSONObject);
    procedure SetReminder(const ID,UTC,Expected:string;CheckExpected:Boolean=True);
    function ClaimDue(const NowUTC:string):TArray<TStickyReminder>;
    procedure RetryReminder(const ID,Expected:string);
    procedure Options(const ID,Color:string;Topmost,Visible:Integer;Opacity:Integer=-1;Ghost:Integer=-1;ToolsPinned:Integer=-1);
    procedure Collapse(const ID:string;Collapsed:Boolean;HeaderHeight,X,Y,Width,Height:Integer;TopAnchored:Boolean;CompactView:Integer=0);
    procedure ResetPlacement(const ID:string; X,Y,WorkWidth,WorkHeight:Integer;
      const AtDrop:Boolean=False; DropX:Integer=0; DropY:Integer=0);
    procedure Bounds(const ID:string;X,Y,Width,Height:Integer);
    function Image(const ID,ImageID:string):TNoteImage;
    procedure EnsureFileLinks(const ID:string;const Links:TArray<TNoteFileLink>);
    function AddFileLinks(const ID: string; const Paths: TArray<string>; const Platform: string): Integer;
    procedure DeleteFileLink(const ID,LinkID:string);
    procedure Delete(const ID:string);
    procedure ExportSnapshot(const Directory:string;const BeforeCopy:TProc=nil);
    class procedure ValidateSnapshot(const Directory:string);static;
    procedure ReplaceSnapshot(const Directory:string;const ApplyDatabase:TProc);
    function BackupFingerprint:string;
    function BacklinksRevision:Int64;
    function LinkSources(out Revision:Int64):TJSONArray;
    property Root:string read FRoot;
  end;
implementation
uses uNoteLockSettings,uAppInfo,uAgentText, uDiagnostics,System.StrUtils,System.IOUtils,System.DateUtils,System.RegularExpressions,System.NetEncoding,System.Hash,System.Math,
{$IFDEF MSWINDOWS}Winapi.Windows{$ELSE}Posix.Stdio{$ENDIF};
function NewID:string;
begin Result:=LowerCase(TGUID.NewGuid.ToString).Replace('{','').Replace('}','');end;
function ValidID(const ID:string):Boolean;
begin Result:=TRegEx.IsMatch(ID,'\A[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}\z');end;
function Stamp:string;
begin Result:=DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True);end;
constructor TStickyNotes.Create(const Root:string);
begin inherited Create;FRoot:=TPath.GetFullPath(Root);FLock:=TObject.Create;FStackPreviews:=TObjectDictionary<string,TJSONObject>.Create([doOwnsValues]);TDirectory.CreateDirectory(FRoot);end;
destructor TStickyNotes.Destroy;
begin FStackPreviews.Free;FLock.Free;inherited;end;
class function TStickyNotes.ValidColor(const Color:string):Boolean;
begin Result:=MatchText(Color,['cream','white','gray','mint','blue','lavender','rose','apricot']);end;
class procedure TStickyNotes.SetValue(Doc:TJSONObject;const Key:string;Value:TJSONValue);
var Pair:TJSONPair;
begin Pair:=Doc.RemovePair(Key);Pair.Free;Doc.AddPair(Key,Value);end;
function TStickyNotes.Folder(const ID:string):string;
begin if not ValidID(ID) then raise Exception.Create(RSStickyNotesUngueltigeHaftnotiz);Result:=TPath.Combine(FRoot,ID);end;
function TStickyNotes.ReadDocument(const ID:string):TJSONObject;
const LegacySquareSize=36; SquareReduction=4; MinCompactSize=32;
var V:TJSONValue;
begin
  V:=TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Folder(ID),'note.json'),TEncoding.UTF8));
  if not (V is TJSONObject) then begin V.Free;raise Exception.Create(RSStickyNotesHaftnotizKannNichtGelesenWerden);end;
  Result:=TJSONObject(V);
  if (Result.GetValue<Integer>('compactView',0)=1) and not Result.GetValue<Boolean>('reducedSquare',False) then begin
    var Size:=Result.GetValue<Integer>('squareSize',LegacySquareSize)-SquareReduction;
    if Size<MinCompactSize then Size:=MinCompactSize;
{$IFDEF MACOS}
    SetValue(Result,'y',TJSONNumber.Create(Result.GetValue<Integer>('y')+
      Result.GetValue<Integer>('height')-Size));
{$ENDIF}
    SetValue(Result,'width',TJSONNumber.Create(Size));
    SetValue(Result,'height',TJSONNumber.Create(Size));
    SetValue(Result,'squareSize',TJSONNumber.Create(Size));
    SetValue(Result,'reducedSquare',TJSONBool.Create(True));
  end;
  var Attachments:=Result.GetValue<TJSONArray>('attachments',nil);var Links:=Result.GetValue<TJSONArray>('fileLinks',nil);
  if (Attachments<>nil) and (Links<>nil) then for var Attachment in Attachments do begin
    var Blob:=Attachment.GetValue<string>('blob','');
    if not TRegEx.IsMatch(Blob,'\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}(?:\.[a-zA-Z0-9]{1,20})?\z') then begin Result.Free;raise Exception.Create('invalid_attachment');end;
    for var Link in Links do if Link.GetValue<string>('id','')=Attachment.GetValue<string>('id','') then begin
      SetValue(Link as TJSONObject,'path',TJSONString.Create(TPath.Combine(TPath.Combine(Folder(ID),'files'),Blob)));
      SetValue(Link as TJSONObject,'platform',TJSONString.Create(TAppInfo.PlatformName));
    end;
  end;
end;
procedure WriteStickyJSON(const Target:string;Value:TJSONValue);
var Temp:string;
begin
  Temp:=Target+'.'+NewID+'.tmp';
  try
    TFile.WriteAllText(Temp,Value.ToJSON,TEncoding.UTF8);
{$IFDEF MSWINDOWS}
    if not MoveFileEx(PChar(Temp),PChar(Target),MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
{$ELSE}
    if not System.SysUtils.RenameFile(Temp,Target) then RaiseLastOSError;
{$ENDIF}
  finally if TFile.Exists(Temp) then TFile.Delete(Temp);end;
end;

procedure TStickyNotes.WriteDocument(const ID:string;Doc:TJSONObject);
begin
  WriteStickyJSON(TPath.Combine(Folder(ID),'note.json'),Doc);
  FStackPreviews.Remove(ID);
end;

function LoadStacks(const Directory:string):TJSONArray;
var FileName:string;Value:TJSONValue;
begin
  FileName:=TPath.Combine(Directory,'stacks.json');
  if not TFile.Exists(FileName) then Exit(TJSONArray.Create);
  Value:=TJSONObject.ParseJSONValue(TFile.ReadAllText(FileName,TEncoding.UTF8));
  if Value is TJSONArray then Exit(TJSONArray(Value));
  Value.Free;
  raise EStickyConflict.Create('sticky_stack_invalid');
end;

function AssignStackNumbers(Stacks:TJSONArray):Boolean;
var Used:TDictionary<Integer,Boolean>;Unnumbered:TList<TJSONObject>;Next:Integer;
begin
  Used:=TDictionary<Integer,Boolean>.Create;
  Unnumbered:=TList<TJSONObject>.Create;
  try
    for var Entry in Stacks do begin
      var Number:=Entry.GetValue<Integer>('number',0);
      if (Number<1) or Used.ContainsKey(Number) then Unnumbered.Add(Entry as TJSONObject)
      else Used.Add(Number,True);
    end;
    Result:=Unnumbered.Count>0;
    Next:=1;
    for var Stack in Unnumbered do begin
      while Used.ContainsKey(Next) do Inc(Next);
      TStickyNotes.SetValue(Stack,'number',TJSONNumber.Create(Next));
      Inc(Next);
    end;
  finally Unnumbered.Free;Used.Free;end;
end;

function TStickyNotes.ReadStacks:TJSONArray;
begin
  Result:=LoadStacks(FRoot);
  try
    if AssignStackNumbers(Result) then WriteStickyJSON(TPath.Combine(FRoot,'stacks.json'),Result);
  except
    Result.Free;
    raise;
  end;
end;

procedure TStickyNotes.WriteStacks(Stacks:TJSONArray);
begin
  AssignStackNumbers(Stacks);
  WriteStickyJSON(TPath.Combine(FRoot,'stacks.json'),Stacks);
end;

class function TStickyNotes.FindStack(Stacks:TJSONArray;const ID:string):TJSONObject;
begin
  for var Stack in Stacks do
    for var Member in Stack.GetValue<TJSONArray>('members') do
      if Member.Value=ID then Exit(Stack as TJSONObject);
  Result:=nil;
end;

function StackFront(Stack:TJSONObject;const Directory:string):string;
begin
  Result:='';
  if Stack=nil then Exit;
  var Front:=Stack.GetValue<string>('front');
  for var Member in Stack.GetValue<TJSONArray>('members') do begin
    var ID:=Member.Value;
    if not ValidID(ID) or not TFile.Exists(TPath.Combine(TPath.Combine(Directory,ID),'note.json')) then Continue;
    if ID=Front then Exit(ID);
    if Result='' then Result:=ID;
  end;
end;

function TStickyNotes.IsStackFront(const ID:string):Boolean;
begin
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      var Front:=StackFront(FindStack(Stacks,ID),FRoot);
      Result:=(Front='') or (Front=ID);
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

function TStickyNotes.ActivateStack(const ID,Source:string):string;
begin
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      var Stack:=FindStack(Stacks,ID);
      if (Source<>'') and ((Stack=nil) or (FindStack(Stacks,Source)<>Stack)) then
        raise EStickyConflict.Create('sticky_stack_invalid');
      Result:=StackFront(Stack,FRoot);
      if (Stack<>nil) and (Result<>ID) then begin
        SetValue(Stack,'front',TJSONString.Create(ID));
        WriteStacks(Stacks);
      end;
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

function TStickyNotes.StackView(const ID:string):TJSONObject;
begin
  Result:=nil;
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      var Stack:=FindStack(Stacks,ID);
      if Stack=nil then Exit;
      var Members:=TJSONArray.Create;
      try
        for var Member in Stack.GetValue<TJSONArray>('members') do begin
          var NoteID:=Member.Value;
          if not ValidID(NoteID) then Continue;
          var Preview:TJSONObject;
          if not FStackPreviews.TryGetValue(NoteID,Preview) then begin
            if not TFile.Exists(TPath.Combine(Folder(NoteID),'note.json')) then Continue;
            var Doc:=ReadDocument(NoteID);
            try
              Preview:=TJSONObject.Create.AddPair('id',NoteID)
                .AddPair('title',Doc.GetValue<string>('title','')).AddPair('color',Doc.GetValue<string>('color','cream'))
                .AddPair('preview',Copy(Doc.GetValue<string>('content',''),1,120));
              FStackPreviews.Add(NoteID,Preview);
            finally Doc.Free;end;
          end;
          Members.AddElement(Preview.Clone as TJSONObject);
        end;
        if Members.Count<2 then Exit;
        Result:=TJSONObject.Create.AddPair('front',StackFront(Stack,FRoot))
          .AddPair('fanned',TJSONBool.Create(Stack.GetValue<Boolean>('fanned',False)))
          .AddPair('number',TJSONNumber.Create(Stack.GetValue<Integer>('number'))).AddPair('members',Members);
        Members:=nil;
      finally Members.Free;end;
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyNotes.SetStackFan(const ID:string;Fanned:Boolean);
begin
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      var Stack:=FindStack(Stacks,ID);
      if (Stack=nil) or (StackFront(Stack,FRoot)<>ID) then raise EStickyConflict.Create('sticky_stack_invalid');
      SetValue(Stack,'fanned',TJSONBool.Create(Fanned));
      WriteStacks(Stacks);
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyNotes.ChangeStacks(const IDs:TArray<string>;Join:Boolean);
begin
  if (Length(IDs)=0) or (Join and (Length(IDs)<2)) then raise EStickyConflict.Create('sticky_stack_invalid');
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      if Join then begin
        var Group:=TJSONObject.Create;
        try
          var Members:=TJSONArray.Create;
          Group.AddPair('members',Members);
          var Front:=IDs[0];
          var FoundVisible:=False;
          for var ID in IDs do begin
            if (FindStack(Stacks,ID)<>nil) or MatchStr(ID,Copy(IDs,0,Members.Count)) then
              raise EStickyConflict.Create('sticky_stack_invalid');
            var Doc:=ReadDocument(ID);
            try
              if not FoundVisible and Doc.GetValue<Boolean>('visible',False) then begin
                Front:=ID;
                FoundVisible:=True;
              end;
              Members.Add(ID);
            finally Doc.Free;end;
          end;
          Group.AddPair('front',Front);
          Group.AddPair('fanned',TJSONBool.Create(False));
          Stacks.AddElement(Group);
          Group:=nil;
        finally Group.Free;end;
      end else begin
        for var I:=Stacks.Count-1 downto 0 do begin
          var Group:=Stacks.Items[I] as TJSONObject;
          var Members:=Group.GetValue<TJSONArray>('members');
          for var J:=Members.Count-1 downto 0 do begin
            var ID:=Members.Items[J].Value;
            if MatchStr(ID,IDs) or not ValidID(ID) or not TFile.Exists(TPath.Combine(Folder(ID),'note.json')) then
              Members.Remove(J).Free;
          end;
          if Members.Count<2 then Stacks.Remove(I).Free
          else SetValue(Group,'front',TJSONString.Create(StackFront(Group,FRoot)));
        end;
      end;
      WriteStacks(Stacks);
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyNotes.DropIntoStack(const Target,Source:string;ExpectedTarget,ExpectedSource:Integer);
begin
  if Target=Source then raise EStickyConflict.Create('sticky_stack_invalid');
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      var TargetGroup:=FindStack(Stacks,Target);
      var SourceGroup:=FindStack(Stacks,Source);
      var TargetCount:=1;
      var SourceCount:=1;
      if TargetGroup<>nil then TargetCount:=TargetGroup.GetValue<TJSONArray>('members').Count;
      if SourceGroup<>nil then SourceCount:=SourceGroup.GetValue<TJSONArray>('members').Count;
      if ((ExpectedTarget>0) and (TargetCount<>ExpectedTarget)) or
        ((ExpectedSource>0) and (SourceCount<>ExpectedSource)) then raise EStickyConflict.Create('sticky_stack_invalid');
      if TargetGroup=nil then begin
        if SourceGroup<>nil then raise EStickyConflict.Create('sticky_stack_invalid');
        ChangeStacks([Target,Source],True);
        Exit;
      end;
      if (TargetGroup=SourceGroup) or (StackFront(TargetGroup,FRoot)<>Target) or
        ((SourceGroup<>nil) and (StackFront(SourceGroup,FRoot)<>Source)) then
        raise EStickyConflict.Create('sticky_stack_invalid');
      var TargetMembers:=TargetGroup.GetValue<TJSONArray>('members');
      if SourceGroup=nil then begin
        ReadDocument(Source).Free;
        TargetMembers.Add(Source);
      end else begin
        for var Member in SourceGroup.GetValue<TJSONArray>('members') do begin
          ReadDocument(Member.Value).Free;
          TargetMembers.Add(Member.Value);
        end;
        for var I:=0 to Stacks.Count-1 do
          if Stacks.Items[I]=SourceGroup then begin Stacks.Remove(I).Free;Break;end;
      end;
      WriteStacks(Stacks);
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyNotes.DetachStackMember(const Front,Member:string);
begin
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      var Group:=FindStack(Stacks,Front);
      if (Group=nil) or (FindStack(Stacks,Member)<>Group) or (StackFront(Group,FRoot)<>Front) then
        raise EStickyConflict.Create('sticky_stack_invalid');
      ChangeStacks([Member],False);
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyNotes.ReorderStackMember(const Front,Member,BeforeMember:string);
begin
  TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
      var Group:=FindStack(Stacks,Front);
      if (Group=nil) or (StackFront(Group,FRoot)<>Front) or (FindStack(Stacks,Member)<>Group) or
        ((BeforeMember<>'') and (FindStack(Stacks,BeforeMember)<>Group)) then
        raise EStickyConflict.Create('sticky_stack_invalid');
      if Member=BeforeMember then Exit;
      var Members:=Group.GetValue<TJSONArray>('members');
      var Ordered:=TJSONArray.Create;
      try
        for var Entry in Members do begin
          if Entry.Value=BeforeMember then Ordered.Add(Member);
          if Entry.Value<>Member then Ordered.Add(Entry.Value);
        end;
        if BeforeMember='' then Ordered.Add(Member);
        if Ordered.ToJSON=Members.ToJSON then Exit;
        SetValue(Group,'members',Ordered);
        Ordered:=nil;
        WriteStacks(Stacks);
      finally Ordered.Free;end;
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyNotes.RequireUnlocked(Doc:TJSONObject);
begin
  if Doc.GetValue<Boolean>('isLocked',False) then raise ENoteLocked.Create('note_locked');
end;
procedure TStickyNotes.PlaceNew(Doc:TJSONObject; const ExcludeID:string; OriginX,OriginY,WorkWidth,WorkHeight:Integer);
var Index,OffsetX,OffsetY,Available:Integer;
begin
  Index:=0;
  for var Path in TDirectory.GetDirectories(FRoot) do
    if ValidID(ExtractFileName(Path)) and not SameText(ExtractFileName(Path),ExcludeID) and
       TFile.Exists(TPath.Combine(Path,'note.json')) then Inc(Index);
  OffsetX:=80+(Index mod 12)*24;
  OffsetY:=OffsetX;
  if WorkWidth>0 then begin
    Available:=WorkWidth-Doc.GetValue<Integer>('width');
    if Available<0 then Available:=0;
    if OffsetX>Available then OffsetX:=Available;
  end;
  if WorkHeight>0 then begin
    Available:=WorkHeight-Doc.GetValue<Integer>('height');
{$IFNDEF MACOS}
    if Available<0 then Available:=0;
{$ENDIF}
    if OffsetY>Available then OffsetY:=Available;
  end;
  SetValue(Doc,'x',TJSONNumber.Create(OriginX+OffsetX));
  SetValue(Doc,'y',TJSONNumber.Create(OriginY+OffsetY));
end;

procedure TStickyNotes.ResetPlacement(const ID:string; X,Y,WorkWidth,WorkHeight:Integer;
  const AtDrop:Boolean;DropX,DropY:Integer);
var Doc:TJSONObject; Width,Height:Integer;
begin
  TMonitor.Enter(FLock);
  try
    Doc:=ReadDocument(ID);
    try
      Width:=Doc.GetValue<Integer>('width');
      Height:=Doc.GetValue<Integer>('height');
      if Doc.GetValue<Integer>('compactView',0)>0 then
        Width:=Doc.GetValue<Integer>('expandedWidth',420);
      if Doc.GetValue<Boolean>('collapsed',False) then
        Height:=Doc.GetValue<Integer>('expandedHeight',480);
      if AtDrop then begin
        Width:=Min(Width,WorkWidth);
        Height:=Min(Height,WorkHeight);
      end;
      SetValue(Doc,'width',TJSONNumber.Create(Width));
      SetValue(Doc,'height',TJSONNumber.Create(Height));
      SetValue(Doc,'collapsed',TJSONBool.Create(False));
      SetValue(Doc,'compactView',TJSONNumber.Create(0));
      SetValue(Doc,'visible',TJSONBool.Create(True));
      SetValue(Doc,'ghost',TJSONBool.Create(False));
      if AtDrop then begin
{$IFDEF MACOS}
        Dec(DropY,Height);
{$ENDIF}
        SetValue(Doc,'x',TJSONNumber.Create(EnsureRange(DropX,X,X+WorkWidth-Width)));
        SetValue(Doc,'y',TJSONNumber.Create(EnsureRange(DropY,Y,Y+WorkHeight-Height)));
      end else PlaceNew(Doc,ID,X,Y,WorkWidth,WorkHeight);
      WriteDocument(ID,Doc);
    finally Doc.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

function TStickyNotes.SetLocked(const ID:string;Locked:Boolean;ExpectedRevision:Int64):Int64;
var D:TJSONObject;
begin
  TMonitor.Enter(FLock);try D:=ReadDocument(ID);try
    Result:=D.GetValue<Int64>('revision');
    if (ExpectedRevision>=0) and (Result<>ExpectedRevision) then raise EStickyConflict.Create('revision_conflict');
    if D.GetValue<Boolean>('isLocked',False)=Locked then Exit;
    Inc(Result);SetValue(D,'revision',TJSONNumber.Create(Result));
    SetValue(D,'isLocked',TJSONBool.Create(Locked));WriteDocument(ID,D);
  finally D.Free;end;finally TMonitor.Exit(FLock);end;
end;
procedure TStickyNotes.AutoLock(const ID:string);
begin
  if TNoteLockSettings.Enabled then SetLocked(ID,True,-1);
end;
procedure TStickyNotes.RememberTransfer(Doc:TJSONObject);
var Transfer:TJSONObject;Directory,Target,Temp:string;
begin
 Transfer:=Doc.GetValue<TJSONObject>('transfer',nil);if Transfer=nil then Exit;
 Directory:=FRoot+'.exchange-receipts';TDirectory.CreateDirectory(Directory);Target:=TPath.Combine(Directory,Doc.GetValue<string>('id')+'.json');
 if TFile.Exists(Target) then Exit;
 Temp:=Target+'.'+NewID+'.tmp';
 try
  TFile.WriteAllText(Temp,Transfer.ToJSON,TEncoding.UTF8);
  TFile.Move(Temp,Target);
 finally if TFile.Exists(Temp) then TFile.Delete(Temp);end;
end;
procedure TStickyNotes.PutImage(const ID:string;Images:TJSONArray;const Image:TNoteImage);
var Blob:string;Old:TJSONValue;
begin
  if not ValidID(Image.ImageID) or (Length(Image.Data)=0) or (Length(Image.Data)>5*1024*1024) then raise EInvalidNoteImage.Create(RSStickyNotesUngueltigesOderZuGrossesBild);
  if Image.MediaType='image/png' then begin
    if (Length(Image.Data)<8) or (Image.Data[0]<>$89) or (Image.Data[1]<>$50) or (Image.Data[2]<>$4E) or (Image.Data[3]<>$47) or (Image.Data[4]<>$0D) or (Image.Data[5]<>$0A) or (Image.Data[6]<>$1A) or (Image.Data[7]<>$0A) then raise EInvalidNoteImage.Create(RSStickyNotesUngueltigesPNG);
  end else if Image.MediaType='image/jpeg' then begin
    if (Length(Image.Data)<3) or (Image.Data[0]<>$FF) or (Image.Data[1]<>$D8) or (Image.Data[2]<>$FF) then raise EInvalidNoteImage.Create(RSStickyNotesUngueltigesJPEG);
  end else raise EInvalidNoteImage.Create(RSStickyNotesNurPNGUndJPEGWerdenUnterstuetzt);
  Blob:=NewID;TDirectory.CreateDirectory(TPath.Combine(Folder(ID),'images'));
  TFile.WriteAllBytes(TPath.Combine(TPath.Combine(Folder(ID),'images'),Blob),Image.Data);
  for var I:=Images.Count-1 downto 0 do if SameText(Images.Items[I].GetValue<string>('imageId'),Image.ImageID) then begin Old:=Images.Remove(I);Old.Free;end;
  Images.AddElement(TJSONObject.Create.AddPair('imageId',LowerCase(Image.ImageID)).AddPair('mediaType',Image.MediaType).AddPair('blob',Blob));
end;
procedure TStickyNotes.PruneImages(const ID:string;Doc:TJSONObject;const Content:string);
var Images:TJSONArray;Found:Boolean;Old:TJSONValue;
begin
  Images:=Doc.GetValue<TJSONArray>('images');
  for var I:=Images.Count-1 downto 0 do begin
    Found:=TRegEx.IsMatch(Content,'mailnotes-image:'+TRegEx.Escape(Images.Items[I].GetValue<string>('imageId')), [roIgnoreCase]);
    if not Found then begin Old:=Images.Remove(I);Old.Free;end;
  end;
  for var M in TRegEx.Matches(Content,'mailnotes-image:([a-fA-F0-9-]{36})') do begin
    Found:=False;for var Item in Images do if SameText(Item.GetValue<string>('imageId'),M.Groups[1].Value) then Found:=True;
    if not Found then raise EInvalidNoteImage.Create(RSStickyNotesEinBildFehltDieHaftnotizWurde);
  end;
end;
function FileLinksJson(const Links:TArray<TNoteFileLink>):TJSONArray;
begin
  Result:=TJSONArray.Create;
  for var L in Links do Result.AddElement(TJSONObject.Create.AddPair('id',L.ID).AddPair('path',L.Path).AddPair('platform',L.Platform));
end;
procedure TStickyNotes.EnsureFileLinks(const ID:string;const Links:TArray<TNoteFileLink>);
var D:TJSONObject;
begin
  TMonitor.Enter(FLock);try D:=ReadDocument(ID);try
    if D.GetValue('fileLinks')=nil then begin D.AddPair('fileLinks',FileLinksJson(Links));WriteDocument(ID,D);end;
  finally D.Free;end;finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.AddFileLinks(const ID: string; const Paths: TArray<string>; const Platform: string): Integer;
var Doc: TJSONObject; Links: TJSONArray; AlreadyLinked: Boolean;
begin
  Result := 0;
  if Length(Paths) > 100 then raise Exception.Create(RSStickyNotesBitteHochstens100DateienGleichzeitigVerknupfen);
  for var Path in Paths do
    if not TPath.IsPathRooted(Path) or not TFile.Exists(Path) then
      raise Exception.Create(RSStickyNotesBitteErreichbareDateienAuswahlenKeineOrdner);

  TMonitor.Enter(FLock);
  try
    Doc := ReadDocument(ID);
    try
      RequireUnlocked(Doc);
      Links := Doc.GetValue<TJSONArray>('fileLinks', nil);
      if Links = nil then begin
        Links := TJSONArray.Create;
        Doc.AddPair('fileLinks', Links);
      end;
      for var Path in Paths do begin
        AlreadyLinked := False;
        for var Link in Links do
          if (Link.GetValue<string>('path') = Path) and (Link.GetValue<string>('platform') = Platform) then begin
            AlreadyLinked := True;
            Break;
          end;
        if AlreadyLinked then Continue;
        Links.AddElement(TJSONObject.Create.AddPair('id', NewID).AddPair('path', Path).AddPair('platform', Platform));
        Inc(Result);
      end;
      if Result > 0 then begin
        SetValue(Doc, 'modifiedUtc', TJSONString.Create(Stamp));
        WriteDocument(ID, Doc);
      end;
    finally
      Doc.Free;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TStickyNotes.DeleteFileLink(const ID,LinkID:string);
var D:TJSONObject;A:TJSONArray;Removed:TJSONValue;
begin
  TMonitor.Enter(FLock);try D:=ReadDocument(ID);try
    RequireUnlocked(D);A:=D.GetValue<TJSONArray>('fileLinks');if A<>nil then for var I:=A.Count-1 downto 0 do
      if A.Items[I].GetValue<string>('id')=LinkID then begin Removed:=A.Remove(I);Removed.Free;SetValue(D,'modifiedUtc',TJSONString.Create(Stamp));WriteDocument(ID,D);Break;end;
  finally D.Free;end;finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.ImportExchange(Package:TJSONObject;const PeerID,Hash:string):string;
var StageRoot,StageID,Blob,Extension,SourceID:string;Stage:TStickyNotes;N:TNote;Images:TArray<TNoteImage>;D,Existing:TJSONObject;Owned,Links:TJSONArray;
begin
  Result:=Package.GetValue<string>('id');if not ValidID(Result) then raise Exception.Create('invalid_packet');
  TMonitor.Enter(FLock);
  try
    var ReceiptPath:=TPath.Combine(FRoot+'.exchange-receipts',Result+'.json');
    if TFile.Exists(ReceiptPath) then begin
      var ReceiptValue:=TJSONObject.ParseJSONValue(TFile.ReadAllText(ReceiptPath,TEncoding.UTF8));
      try if not (ReceiptValue is TJSONObject) or (ReceiptValue.GetValue<string>('peerId','')<>PeerID) or (ReceiptValue.GetValue<string>('hash','')<>Hash) then raise Exception.Create('packet_conflict');Exit;
      finally ReceiptValue.Free;end;
    end;
    if TDirectory.Exists(Folder(Result)) then begin
      Existing:=ReadDocument(Result);try
        var Transfer:=Existing.GetValue<TJSONObject>('transfer',nil);
        if (Transfer=nil) or (Transfer.GetValue<string>('peerId','')<>PeerID) or (Transfer.GetValue<string>('hash','')<>Hash) then raise Exception.Create('packet_conflict');RememberTransfer(Existing);Exit;
      finally Existing.Free;end;
    end;
    StageRoot:=TPath.Combine(FRoot,'.incoming-'+NewID);Stage:=TStickyNotes.Create(StageRoot);N:=TNote.Create;
    try
      N.Subject:=Package.GetValue<string>('title','');N.Content:=Package.GetValue<string>('content','');N.Links:=Package.GetValue<string>('links','');
      SourceID:=Package.GetValue<string>('sourceNote','');
      if ValidID(SourceID) then begin
        N.Content:=StringReplace(N.Content,'mailnotes-sticky:'+SourceID,'mailnotes-sticky:'+Result,[rfReplaceAll,rfIgnoreCase]);
        N.Links:=StringReplace(N.Links,'mailnotes-sticky:'+SourceID,'mailnotes-sticky:'+Result,[rfReplaceAll,rfIgnoreCase]);
      end;
      for var Image in Package.GetValue<TJSONArray>('images') do begin
        var I:TNoteImage;I.ImageID:=Image.GetValue<string>('id');I.MediaType:=Image.GetValue<string>('mediaType');I.Data:=TNetEncoding.Base64.DecodeStringToBytes(Image.GetValue<string>('data'));Images:=Images+[I];
      end;
      StageID:=Stage.CopyNote(N,Images,Package.GetValue<string>('color','white'));
      D:=Stage.Get(StageID);
      try
        SetValue(D,'id',TJSONString.Create(Result));SetValue(D,'visible',TJSONBool.Create(False));PlaceNew(D);
        SetValue(D,'collapsed',TJSONBool.Create(Package.GetValue<Boolean>('collapsed',False)));
        if Package.GetValue<Boolean>('collapsed',False) then begin SetValue(D,'expandedHeight',TJSONNumber.Create(480));SetValue(D,'height',TJSONNumber.Create(36));end;
        SetValue(D,'reminderUtc',TJSONString.Create(TStickyPolicy.NormalizeUTC(Package.GetValue<string>('reminderUtc',''))));
        var ImportedDue:TDateTime;var ImportedReminder:=D.GetValue<string>('reminderUtc','');
        if (ImportedReminder<>'') and TryISO8601ToDate(ImportedReminder,ImportedDue,True) and (ImportedDue<=TTimeZone.Local.ToUniversalTime(Now)) then
          SetValue(D,'reminderNotifiedUtc',TJSONString.Create(ImportedReminder))
        else SetValue(D,'reminderNotifiedUtc',TJSONString.Create(''));
        D.AddPair('transfer',TJSONObject.Create.AddPair('peerId',PeerID).AddPair('hash',Hash));Owned:=TJSONArray.Create;Links:=D.GetValue<TJSONArray>('fileLinks');D.AddPair('attachments',Owned);
        for var FileItem in Package.GetValue<TJSONArray>('documents') do begin
          var AttachmentID:=FileItem.GetValue<string>('id');var Name:=FileItem.GetValue<string>('name');Extension:=TPath.GetExtension(Name);
          if not TRegEx.IsMatch(Extension,'\A\.[a-zA-Z0-9]{1,20}\z') then Extension:='';Blob:=AttachmentID+Extension;
          if not ValidID(AttachmentID) then raise Exception.Create('invalid_attachment');
          TDirectory.CreateDirectory(TPath.Combine(Stage.Folder(StageID),'files'));
          TFile.WriteAllBytes(TPath.Combine(TPath.Combine(Stage.Folder(StageID),'files'),Blob),TNetEncoding.Base64.DecodeStringToBytes(FileItem.GetValue<string>('data')));
          Owned.AddElement(TJSONObject.Create.AddPair('id',AttachmentID).AddPair('name',Name).AddPair('blob',Blob).AddPair('sha256',FileItem.GetValue<string>('sha256')));
          Links.AddElement(TJSONObject.Create.AddPair('id',AttachmentID).AddPair('name',Name).AddPair('path',TPath.Combine(TPath.Combine(Folder(Result),'files'),Blob)).AddPair('platform',TAppInfo.PlatformName));
        end;
        Stage.WriteDocument(StageID,D);
      finally D.Free;end;
      TDirectory.Move(Stage.Folder(StageID),Folder(Result));Inc(FBacklinksRevision);
      D:=ReadDocument(Result);try RememberTransfer(D);finally D.Free;end;
    finally N.Free;Stage.Free;if TDirectory.Exists(StageRoot) then TDirectory.Delete(StageRoot,True);end;
  finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.CopyNote(Note:TNote;const Images:TArray<TNoteImage>;const Color:string;const FileLinks:TArray<TNoteFileLink>):string;
var Doc:TJSONObject;A:TJSONArray;Links:string;
begin
  if not ValidColor(Color) then raise Exception.Create(RSStickyNotesUngueltigeHintergrundfarbe);
  TMonitor.Enter(FLock);
  try
    Result:=NewID;TDirectory.CreateDirectory(Folder(Result));Doc:=TJSONObject.Create;
    try
      A:=TJSONArray.Create;Links:=Note.Links;if Trim(Links)='[]' then Links:='';Doc.AddPair('id',Result).AddPair('title',Note.Subject).AddPair('sourceMailId',Note.MailNotesID).AddPair('sourceMailbox',Note.MailboxAddress)
        .AddPair('content',Note.Content).AddPair('links',Links).AddPair('color',Color).AddPair('topmost',TJSONBool.Create(False)).AddPair('visible',TJSONBool.Create(True))
        .AddPair('isLocked',TJSONBool.Create(TNoteLockSettings.Enabled)).AddPair('revision',TJSONNumber.Create(1)).AddPair('createdUtc',Stamp).AddPair('modifiedUtc',Stamp).AddPair('x',TJSONNumber.Create(80)).AddPair('y',TJSONNumber.Create(80))
        .AddPair('width',TJSONNumber.Create(420)).AddPair('height',TJSONNumber.Create(480)).AddPair('images',A).AddPair('fileLinks',FileLinksJson(FileLinks));
      PlaceNew(Doc);
      for var Item in Images do PutImage(Result,A,Item);
      PruneImages(Result,Doc,Note.Content);WriteDocument(Result,Doc);Inc(FBacklinksRevision);
    except TDirectory.Delete(Folder(Result),True);Doc.Free;raise;end;
    Doc.Free;
  finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.CreateBlank: string;
var Note: TNote;
begin
  Note := TNote.Create;
  try
    Note.Subject := RSNewStickyNote;
    Result := CopyNote(Note, nil, 'cream');
  finally
    Note.Free;
  end;
end;

function TStickyNotes.Rename(const ID, NewTitle, Markup: string): string;
var Doc: TJSONObject;
begin
  if TRegEx.IsMatch(NewTitle, '[\x00-\x1F\x7F\x85\x{2028}\x{2029}]') or
     TRegEx.IsMatch(Markup, '[\x00-\x1F\x7F\x85\x{2028}\x{2029}]') then
    raise Exception.Create(RSStickyNotesDerTitelMussEinzeiligSein);
  Result := Trim(NewTitle);
  if (Result = '') or (Length(Result) > 200) or (Length(Markup) > 200) then
    raise Exception.Create(RSStickyNotesBitteEinenTitelMit1Bis);
  TMonitor.Enter(FLock);
  try
    Doc := ReadDocument(ID);
    try
      if (Doc.GetValue<string>('title') = Result) and (Doc.GetValue<string>('titleMarkup','') = Markup) then Exit;
      RequireUnlocked(Doc);
      SetValue(Doc, 'title', TJSONString.Create(Result));
      SetValue(Doc, 'titleMarkup', TJSONString.Create(Markup));
      SetValue(Doc, 'modifiedUtc', TJSONString.Create(Stamp));
      WriteDocument(ID, Doc);Inc(FBacklinksRevision);
    finally
      Doc.Free;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TStickyNotes.Get(const ID:string):TJSONObject;
begin TMonitor.Enter(FLock);try Result:=ReadDocument(ID);finally TMonitor.Exit(FLock);end;end;
function TStickyNotes.List(IncludeSources:Boolean):TJSONArray;
var ID:string;Doc:TJSONObject;
begin
  Result:=TJSONArray.Create;TMonitor.Enter(FLock);
  try
    var Stacks:=ReadStacks;
    try
    for var Path in TDirectory.GetDirectories(FRoot) do begin
      ID:=ExtractFileName(Path);if not ValidID(ID) then Continue;
      Doc:=nil;
      try
        Doc:=ReadDocument(ID);
        Result.AddElement(TJSONObject.Create.AddPair('id',ID).AddPair('title',Doc.GetValue<string>('title')).AddPair('color',Doc.GetValue<string>('color'))
          .AddPair('ghost',TJSONBool.Create(Doc.GetValue<Boolean>('ghost',False))).AddPair('opacity',TJSONNumber.Create(Doc.GetValue<Integer>('opacity',100))).AddPair('policy',PolicyFromDocument(Doc)).AddPair('closedUtc',Doc.GetValue<string>('closedUtc','')).AddPair('visible',TJSONBool.Create(Doc.GetValue<Boolean>('visible'))).AddPair('collapsed',TJSONBool.Create(Doc.GetValue<Boolean>('collapsed',False))).AddPair('compactView',TJSONNumber.Create(Doc.GetValue<Integer>('compactView',0))).AddPair('preview',Copy(Doc.GetValue<string>('content'),1,160)));
        var Item:=Result.Items[Result.Count-1] as TJSONObject;
        if IncludeSources then Item.AddPair('sourceMailId',Doc.GetValue<string>('sourceMailId',''));
        var Stack:=FindStack(Stacks,ID);
        if Stack<>nil then begin
          var Members:=Stack.GetValue<TJSONArray>('members');
          for var Index:=0 to Members.Count-1 do
            if Members.Items[Index].Value=ID then begin Item.AddPair('stackIndex',TJSONNumber.Create(Index));Break;end;
          Item.AddPair('stackSize',TJSONNumber.Create(Stack.GetValue<TJSONArray>('members').Count));
          Item.AddPair('stackNumber',TJSONNumber.Create(Stack.GetValue<Integer>('number')));
          Item.AddPair('stackFront',TJSONBool.Create(StackFront(Stack,FRoot)=ID));
        end;
      except
        Result.AddElement(TJSONObject.Create.AddPair('id',ID).AddPair('title',RSStickyNotesHaftnotizKannNichtGelesenWerden2).AddPair('color','gray').AddPair('visible',TJSONBool.Create(False)).AddPair('preview',RSStickyNotesDieDateiIstBeschaedigtAndereHaftnotizen));
      end;
      Doc.Free;
    end;
    finally Stacks.Free;end;
  finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.Save(const ID:string;Payload:TJSONObject):TJSONObject;
var Doc:TJSONObject;Images,Uploads:TJSONArray;Item:TNoteImage;Revision:Int64;Content,Base64:string;LinksChanged:Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Doc:=ReadDocument(ID);
    try
      RequireUnlocked(Doc);
      if (Payload.GetValue('lockAfterSave')<>nil) and not (Payload.GetValue('lockAfterSave') is TJSONBool) then raise Exception.Create('invalid_lock_after_save');
      Revision:=Payload.GetValue<Int64>('expectedRevision');if Revision<>Doc.GetValue<Int64>('revision') then raise EStickyConflict.Create(RSStickyNotesDieHaftnotizWurdeInzwischenGeaendert);
      Content:=Payload.GetValue<string>('content');if Length(Content)>2*1024*1024 then raise Exception.Create(RSStickyNotesDieHaftnotizIstZuGross);
      Images:=Doc.GetValue<TJSONArray>('images');Uploads:=Payload.GetValue<TJSONArray>('imageUploads');
      if Uploads<>nil then for var U in Uploads do begin
        Item.ImageID:=U.GetValue<string>('imageId');Item.MediaType:=U.GetValue<string>('mediaType');Base64:=U.GetValue<string>('dataBase64');
        if Length(Base64)>7*1024*1024 then raise ENoteImageTooLarge.Create(RSStickyNotesBildIstZuGross);
        Item.Data:=TNetEncoding.Base64.DecodeStringToBytes(Base64);PutImage(ID,Images,Item);
      end;
      LinksChanged:=Doc.GetValue<string>('links','')<>Payload.GetValue<string>('links','');
      PruneImages(ID,Doc,Content);SetValue(Doc,'content',TJSONString.Create(Content));SetValue(Doc,'links',TJSONString.Create(Payload.GetValue<string>('links','')));
      if Payload.GetValue<Boolean>('lockAfterSave',False) then SetValue(Doc,'isLocked',TJSONBool.Create(True));
      SetValue(Doc,'revision',TJSONNumber.Create(Revision+1));SetValue(Doc,'modifiedUtc',TJSONString.Create(Stamp));WriteDocument(ID,Doc);if LinksChanged then Inc(FBacklinksRevision);
      Result:=TJSONObject.Create.AddPair('saved',TJSONBool.Create(True)).AddPair('revision',TJSONNumber.Create(Revision+1)).AddPair('mailNotesId',ID)
        .AddPair('isLocked',TJSONBool.Create(Doc.GetValue<Boolean>('isLocked',False))).AddPair('modifiedAt',Doc.GetValue<string>('modifiedUtc'));
      // Delete only unreferenced blobs after the new document is durable.
      try if TDirectory.Exists(TPath.Combine(Folder(ID),'images')) then for var P in TDirectory.GetFiles(TPath.Combine(Folder(ID),'images')) do begin
        var Keep:=False;for var I in Images do if I.GetValue<string>('blob')=ExtractFileName(P) then Keep:=True;
        if not Keep then try TFile.Delete(P);except end;
      end;except { Cleanup cannot turn a committed save into a reported failure. }end;
    finally Doc.Free;end;
  finally TMonitor.Exit(FLock);end;
end;
class function TStickyNotes.PolicyFromDocument(Doc:TJSONObject):TJSONObject;
var Rule:TJSONValue;
begin
  Rule:=Doc.GetValue('context');
  if Rule=nil then Rule:=TJSONObject.Create.AddPair('enabled',TJSONBool.Create(False)).AddPair('foregroundOnly',TJSONBool.Create(True))
  else Rule:=Rule.Clone as TJSONValue;
  Result:=TJSONObject.Create.AddPair('context',Rule).AddPair('reminderUtc',Doc.GetValue<string>('reminderUtc',''))
    .AddPair('reminderNotifiedUtc',Doc.GetValue<string>('reminderNotifiedUtc',''));
end;

function TStickyNotes.Policy(const ID:string):TJSONObject;
begin
  var Doc:=Get(ID);
  try Result:=PolicyFromDocument(Doc);finally Doc.Free;end;
end;
procedure TStickyNotes.SetContext(const ID:string;Rule:TJSONObject);
var D,C:TJSONObject;
begin
  C:=TStickyPolicy.NormalizeContext(Rule);
  try TMonitor.Enter(FLock);try D:=ReadDocument(ID);try SetValue(D,'context',C);C:=nil;WriteDocument(ID,D);finally D.Free;end;finally TMonitor.Exit(FLock);end;finally C.Free;end;
end;
procedure TStickyNotes.SetReminder(const ID,UTC,Expected:string;CheckExpected:Boolean);
var D:TJSONObject;Value:string;
begin
  Value:=TStickyPolicy.NormalizeUTC(UTC);TMonitor.Enter(FLock);
  try D:=ReadDocument(ID);try
    if CheckExpected and (D.GetValue<string>('reminderUtc','')<>Expected) then raise EStickyConflict.Create(RSStickyNotesDieErinnerungWurdeInzwischenGeaendertBitte);
    SetValue(D,'reminderUtc',TJSONString.Create(Value));SetValue(D,'reminderNotifiedUtc',TJSONString.Create(''));WriteDocument(ID,D);
  finally D.Free;end;finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.ClaimDue(const NowUTC:string):TArray<TStickyReminder>;
var Current,Due:TDateTime;D:TJSONObject;R:TStickyReminder;Found:TList<TStickyReminder>;
begin
  Result:=nil;if not TryISO8601ToDate(NowUTC,Current,True) then raise Exception.Create(RSStickyNotesUngueltigeAktuelleZeit);
  Found:=TList<TStickyReminder>.Create;TMonitor.Enter(FLock);
  try
    for var P in TDirectory.GetDirectories(FRoot) do begin
      R.ID:=ExtractFileName(P);if not ValidID(R.ID) then Continue;D:=nil;
      try
        try
        D:=ReadDocument(R.ID);R.DueUTC:=D.GetValue<string>('reminderUtc','');
        if (R.DueUTC='') or not TryISO8601ToDate(R.DueUTC,Due,True) or (Due>Current) or (D.GetValue<string>('reminderNotifiedUtc','')=R.DueUTC) then Continue;
        R.Title:=D.GetValue<string>('title',RSStickyNote);SetValue(D,'reminderNotifiedUtc',TJSONString.Create(R.DueUTC));WriteDocument(R.ID,D);Found.Add(R);
        except on E:Exception do TMNDiagnostics.Write(2,'StickyReminder',E.Message);end;
      finally D.Free;end;
    end;
    Result:=Found.ToArray;
  finally TMonitor.Exit(FLock);Found.Free;end;
end;
procedure TStickyNotes.RetryReminder(const ID,Expected:string);
var D:TJSONObject;
begin
  TMonitor.Enter(FLock);try D:=ReadDocument(ID);try
    if (D.GetValue<string>('reminderUtc','')=Expected) and (D.GetValue<string>('reminderNotifiedUtc','')=Expected) then begin
      SetValue(D,'reminderNotifiedUtc',TJSONString.Create(''));WriteDocument(ID,D);
    end;
  finally D.Free;end;finally TMonitor.Exit(FLock);end;
end;
procedure TStickyNotes.Options(const ID,Color:string;Topmost,Visible,Opacity,Ghost,ToolsPinned:Integer);
var Doc:TJSONObject;
begin
  if (Color<>'') and not ValidColor(Color) then raise Exception.Create(RSStickyNotesUngueltigeHintergrundfarbe);
  if (Opacity<>-1) and ((Opacity<10) or (Opacity>100) or (Opacity mod 10<>0)) then raise Exception.Create(RSStickyNotesDeckkraftMuss10Bis100Prozent);
  if (Ghost<>-1) and (Ghost<>0) and (Ghost<>1) then raise Exception.Create(RSStickyNotesUngueltigerGhostmode);
  TMonitor.Enter(FLock);try Doc:=ReadDocument(ID);try
    if Color<>'' then SetValue(Doc,'color',TJSONString.Create(Color));
    if Opacity>=0 then SetValue(Doc,'opacity',TJSONNumber.Create(Opacity));
    if Ghost>=0 then SetValue(Doc,'ghost',TJSONBool.Create(Ghost=1));
    if ToolsPinned>=0 then SetValue(Doc,'toolsPinned',TJSONBool.Create(ToolsPinned=1));
    if Topmost>=0 then SetValue(Doc,'topmost',TJSONBool.Create(Topmost=1));
    if (Visible=0) and Doc.GetValue<Boolean>('visible') then SetValue(Doc,'closedUtc',TJSONString.Create(Stamp));
    if Visible>=0 then SetValue(Doc,'visible',TJSONBool.Create(Visible=1));
    WriteDocument(ID,Doc);
  finally Doc.Free;end;finally TMonitor.Exit(FLock);end;
end;
procedure TStickyNotes.Collapse(const ID:string;Collapsed:Boolean;HeaderHeight,X,Y,Width,Height:Integer;TopAnchored:Boolean;CompactView:Integer);
var Doc:TJSONObject;NewHeight,NewWidth,ExpandedHeight,ExpandedWidth,OldCompact:Integer;WasCollapsed:Boolean;
begin
  if (HeaderHeight<32) or (HeaderHeight>120) or (Height<32) or
     (CompactView<0) or (CompactView>3) or ((CompactView>0) and not Collapsed) then
    raise Exception.Create(RSStickyNotesUngueltigeHaftnotizgroesse);
  TMonitor.Enter(FLock);
  try
    Doc:=ReadDocument(ID);
    try
      WasCollapsed:=Doc.GetValue<Boolean>('collapsed',False);
      OldCompact:=Doc.GetValue<Integer>('compactView',0);
      if (OldCompact=0) and (Width<StickyMinWidth) then
        raise Exception.Create(RSStickyNotesUngueltigeHaftnotizgroesse);
      if (WasCollapsed=Collapsed) and (OldCompact=CompactView) and
         ((CompactView>0) or not Collapsed or (Height=HeaderHeight)) then Exit;
      ExpandedHeight:=Height;
      if WasCollapsed then ExpandedHeight:=Doc.GetValue<Integer>('expandedHeight',480);
      if ExpandedHeight<StickyMinHeight then ExpandedHeight:=StickyMinHeight;
      ExpandedWidth:=Width;
      if OldCompact>0 then ExpandedWidth:=Doc.GetValue<Integer>('expandedWidth',420);
      if ExpandedWidth<StickyMinWidth then ExpandedWidth:=StickyMinWidth;
      NewWidth:=ExpandedWidth;
      if not Collapsed then NewHeight:=ExpandedHeight
      else case CompactView of
        1: begin
          NewHeight:=HeaderHeight;
          if WasCollapsed and (OldCompact=0) then NewHeight:=Height;
          Dec(NewHeight,4);
          if NewHeight<32 then NewHeight:=32;
          NewWidth:=NewHeight;
          SetValue(Doc,'squareSize',TJSONNumber.Create(NewWidth));
          SetValue(Doc,'reducedSquare',TJSONBool.Create(True));
        end;
        2: begin NewWidth:=44;NewHeight:=44;end;
        3: begin NewWidth:=144;NewHeight:=130;end;
      else NewHeight:=HeaderHeight;
      end;
      if TopAnchored then Y:=Y+Height-NewHeight;
      SetValue(Doc,'collapsed',TJSONBool.Create(Collapsed));
      SetValue(Doc,'compactView',TJSONNumber.Create(CompactView));
      SetValue(Doc,'expandedHeight',TJSONNumber.Create(ExpandedHeight));
      SetValue(Doc,'expandedWidth',TJSONNumber.Create(ExpandedWidth));
      SetValue(Doc,'x',TJSONNumber.Create(X));SetValue(Doc,'y',TJSONNumber.Create(Y));
      SetValue(Doc,'width',TJSONNumber.Create(NewWidth));SetValue(Doc,'height',TJSONNumber.Create(NewHeight));
      WriteDocument(ID,Doc);
    finally Doc.Free;end;
  finally TMonitor.Exit(FLock);end;
end;

procedure TStickyNotes.Bounds(const ID:string;X,Y,Width,Height:Integer);
var Doc:TJSONObject;
begin
  if (Height<32) or (Width>16000) or (Height>16000) then Exit;
  TMonitor.Enter(FLock);try Doc:=ReadDocument(ID);try
    if Doc.GetValue<Integer>('compactView',0)>0 then begin
      Width:=Doc.GetValue<Integer>('width');
      Height:=Doc.GetValue<Integer>('height');
    end else if Width<StickyMinWidth then Exit;
    if not Doc.GetValue<Boolean>('collapsed',False) and (Height<StickyMinHeight) then Exit;
    if (Doc.GetValue<Integer>('x')=X) and (Doc.GetValue<Integer>('y')=Y) and (Doc.GetValue<Integer>('width')=Width) and (Doc.GetValue<Integer>('height')=Height) then Exit;
    SetValue(Doc,'x',TJSONNumber.Create(X));SetValue(Doc,'y',TJSONNumber.Create(Y));
    SetValue(Doc,'width',TJSONNumber.Create(Width));SetValue(Doc,'height',TJSONNumber.Create(Height));WriteDocument(ID,Doc);
  finally Doc.Free;end;finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.Image(const ID,ImageID:string):TNoteImage;
var Doc:TJSONObject;Blob:string;
begin
  if not ValidID(ImageID) then raise Exception.Create(RSStickyNotesUngueltigesBild);
  Result:=Default(TNoteImage);TMonitor.Enter(FLock);try Doc:=ReadDocument(ID);try
    for var I in Doc.GetValue<TJSONArray>('images') do if SameText(I.GetValue<string>('imageId'),ImageID) then begin
      Blob:=I.GetValue<string>('blob');if not ValidID(Blob) then raise Exception.Create(RSStickyNotesUngueltigeBilddatei);
      Result.ImageID:=ImageID;Result.MediaType:=I.GetValue<string>('mediaType');Result.Data:=TFile.ReadAllBytes(TPath.Combine(TPath.Combine(Folder(ID),'images'),Blob));Exit;
    end;
    raise Exception.Create(RSStickyNotesBildNichtGefunden);
  finally Doc.Free;end;finally TMonitor.Exit(FLock);end;
end;
procedure TStickyNotes.Delete(const ID:string);
var Trash:string;
begin TMonitor.Enter(FLock);try
  var Doc:=ReadDocument(ID);try RememberTransfer(Doc);finally Doc.Free;end;
  var Stacks:=ReadStacks;
  try
    if FindStack(Stacks,ID)<>nil then ChangeStacks([ID],False);
  finally Stacks.Free;end;
  Trash:=TPath.Combine(FRoot,'.deleted-'+NewID);TDirectory.Move(Folder(ID),Trash);FStackPreviews.Remove(ID);Inc(FBacklinksRevision);
  try TDirectory.Delete(Trash,True);except { The committed deletion remains hidden even if cleanup is delayed. }end;
finally TMonitor.Exit(FLock);end;end;

class procedure TStickyNotes.ValidateSnapshot(const Directory:string);
var Doc:TJSONObject;Value:TJSONValue;Images:TJSONArray;Blobs,ImageIDs:TDictionary<string,Boolean>;ID,Blob,ImageID,Content,Relative:string;
begin
  if not TDirectory.Exists(Directory) then raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));
  for var FileName in TDirectory.GetFiles(Directory,'*',TSearchOption.soAllDirectories) do begin
    Relative:=FileName.Substring(Length(IncludeTrailingPathDelimiter(Directory))).Replace(PathDelim,'/');
    if Relative='stacks.json' then Continue;
    if not TRegEx.IsMatch(Relative,'\A[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}/(?:note\.json|images/[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}|files/[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}(?:\.[a-zA-Z0-9]{1,20})?)\z') then
      raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));
  end;
  var Stacks:=LoadStacks(Directory);
  var Seen:=TDictionary<string,Boolean>.Create;
  try
    for var Stack in Stacks do begin
      var Members:=Stack.GetValue<TJSONArray>('members');
      if (Members.Count<2) or (FindStack(Stacks,Stack.GetValue<string>('front'))<>Stack) then
        raise EStickyConflict.Create('sticky_stack_invalid');
      for var Member in Members do begin
        ID:=Member.Value;
        if not ValidID(ID) or Seen.ContainsKey(ID) or
          not TFile.Exists(TPath.Combine(TPath.Combine(Directory,ID),'note.json')) then
          raise EStickyConflict.Create('sticky_stack_invalid');
        Seen.Add(ID,True);
      end;
    end;
  finally Seen.Free;Stacks.Free;end;
  for var FolderName in TDirectory.GetDirectories(Directory) do begin
    ID:=ExtractFileName(FolderName);if not ValidID(ID) then raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));
    Value:=TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(FolderName,'note.json'),TEncoding.UTF8));
    if not (Value is TJSONObject) then begin Value.Free;raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));end;
    Doc:=TJSONObject(Value);Blobs:=TDictionary<string,Boolean>.Create;ImageIDs:=TDictionary<string,Boolean>.Create;
    try
      if not SameText(Doc.GetValue<string>('id',''),ID) or (Doc.GetValue('content')=nil) or (Doc.GetValue('title')=nil) then
        raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));
      Images:=Doc.GetValue<TJSONArray>('images',nil);Content:=Doc.GetValue<string>('content');
      if Images<>nil then for var Image in Images do begin
        ImageID:=LowerCase(Image.GetValue<string>('imageId',''));Blob:=Image.GetValue<string>('blob','');
        if not ValidID(ImageID) or not ValidID(Blob) or ImageIDs.ContainsKey(ImageID) or
          not TFile.Exists(TPath.Combine(TPath.Combine(FolderName,'images'),Blob)) then
          raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));
        ImageIDs.Add(ImageID,True);Blobs.AddOrSetValue(Blob,True);
      end;
      var Attachments:=Doc.GetValue<TJSONArray>('attachments',nil);
      if Attachments<>nil then for var Attachment in Attachments do begin
        var FileBlob:=Attachment.GetValue<string>('blob','');
        if not TRegEx.IsMatch(FileBlob,'\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}(?:\.[a-zA-Z0-9]{1,20})?\z') then raise Exception.Create('invalid_attachment');
        var FilePath:=TPath.Combine(TPath.Combine(FolderName,'files'),FileBlob);
        if not TFile.Exists(FilePath) or not SameText(THashSHA2.GetHashStringFromFile(FilePath),Attachment.GetValue<string>('sha256','')) then raise Exception.Create('invalid_attachment');
      end;
      for var Match in TRegEx.Matches(Content,'mailnotes-image:([a-fA-F0-9-]{36})') do
        if not ImageIDs.ContainsKey(LowerCase(Match.Groups[1].Value)) then raise Exception.Create(AgentText('Die MailNotes-Sicherung ist unvollständig oder beschädigt.'));
    finally ImageIDs.Free;Blobs.Free;Doc.Free;end;
  end;
end;
procedure TStickyNotes.ExportSnapshot(const Directory:string;const BeforeCopy:TProc);
var Doc:TJSONObject;Images:TJSONArray;Destination,Blob:string;
begin
  TMonitor.Enter(FLock);
  try
    TDirectory.CreateDirectory(Directory);
    if Assigned(BeforeCopy) then BeforeCopy;
    for var Path in TDirectory.GetDirectories(FRoot) do begin
      var ID:=ExtractFileName(Path);if not ValidID(ID) then Continue;
      Doc:=ReadDocument(ID);
      try
        Destination:=TPath.Combine(Directory,ID);TDirectory.CreateDirectory(Destination);
        var Attachments:=Doc.GetValue<TJSONArray>('attachments',nil);
        if Attachments<>nil then for var Attachment in Attachments do begin
          var FileBlob:=Attachment.GetValue<string>('blob');
          if not TRegEx.IsMatch(FileBlob,'\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}(?:\.[a-zA-Z0-9]{1,20})?\z') then raise Exception.Create('invalid_attachment');
          TDirectory.CreateDirectory(TPath.Combine(Destination,'files'));
          TFile.Copy(TPath.Combine(TPath.Combine(Folder(ID),'files'),FileBlob),TPath.Combine(TPath.Combine(Destination,'files'),FileBlob),False);
          SetValue(Attachment as TJSONObject,'sha256',TJSONString.Create(THashSHA2.GetHashStringFromFile(TPath.Combine(TPath.Combine(Destination,'files'),FileBlob))));
        end;
        TFile.WriteAllText(TPath.Combine(Destination,'note.json'),Doc.ToJSON,TEncoding.UTF8);
        Images:=Doc.GetValue<TJSONArray>('images',nil);
        if Images<>nil then for var Image in Images do begin
          Blob:=Image.GetValue<string>('blob','');if not ValidID(Blob) then raise Exception.Create(RSStickyNotesUngueltigeBilddatei);
          TDirectory.CreateDirectory(TPath.Combine(Destination,'images'));
          var Output:=TPath.Combine(TPath.Combine(Destination,'images'),Blob);
          if not TFile.Exists(Output) then TFile.Copy(TPath.Combine(TPath.Combine(Path,'images'),Blob),Output,False);
        end;
      finally Doc.Free;end;
    end;
    var StackFile:=TPath.Combine(FRoot,'stacks.json');
    if TFile.Exists(StackFile) then TFile.Copy(StackFile,TPath.Combine(Directory,'stacks.json'),False);
    ValidateSnapshot(Directory);
  finally TMonitor.Exit(FLock);end;
end;
function TStickyNotes.BacklinksRevision:Int64;
begin TMonitor.Enter(FLock);try Result:=FBacklinksRevision;finally TMonitor.Exit(FLock);end;end;
function TStickyNotes.LinkSources(out Revision:Int64):TJSONArray;
var D:TJSONObject;ID:string;
begin
  Result:=TJSONArray.Create;TMonitor.Enter(FLock);
  try
    for var Path in TDirectory.GetDirectories(FRoot) do begin
      ID:=ExtractFileName(Path);if not ValidID(ID) then Continue;D:=nil;
      try
        try D:=ReadDocument(ID);
          Result.AddElement(TJSONObject.Create.AddPair('id',ID).AddPair('title',D.GetValue<string>('title',''))
            .AddPair('links',D.GetValue<string>('links','')));
        except { A damaged unrelated note must not suppress all other backlinks. }end;
      finally D.Free;end;
    end;
    Revision:=FBacklinksRevision;
  finally TMonitor.Exit(FLock);end;
end;

function TStickyNotes.BackupFingerprint:string;
var Paths:TArray<string>;Text:TStringBuilder;Doc:TJSONObject;Images:TJSONArray;Blob:string;
begin
  TMonitor.Enter(FLock);Text:=TStringBuilder.Create;
  try
    Paths:=TDirectory.GetDirectories(FRoot);TArray.Sort<string>(Paths);
    for var Path in Paths do begin
      var ID:=ExtractFileName(Path);if not ValidID(ID) then Continue;
      Text.Append(ID).Append(':').Append(THashSHA2.GetHashStringFromFile(TPath.Combine(Path,'note.json'))).Append(';');
      Doc:=ReadDocument(ID);
      try
        var Attachments:=Doc.GetValue<TJSONArray>('attachments',nil);
        if Attachments<>nil then for var Attachment in Attachments do begin
          var OwnedPath:=TPath.Combine(TPath.Combine(Path,'files'),Attachment.GetValue<string>('blob'));
          Text.Append(Attachment.GetValue<string>('id')).Append(':').Append(THashSHA2.GetHashStringFromFile(OwnedPath)).Append(';');
        end;
        Images:=Doc.GetValue<TJSONArray>('images',nil);
        if Images<>nil then for var Image in Images do begin
          Blob:=Image.GetValue<string>('blob','');if not ValidID(Blob) then raise Exception.Create(RSStickyNotesUngueltigeBilddatei);
          // Image blobs are immutable; edits always receive a new blob GUID.
          Text.Append(Blob).Append(':').Append(TFile.GetSize(TPath.Combine(TPath.Combine(Path,'images'),Blob))).Append(';');
        end;
      finally Doc.Free;end;
    end;
    var StackFile:=TPath.Combine(FRoot,'stacks.json');
    if TFile.Exists(StackFile) then Text.Append(THashSHA2.GetHashStringFromFile(StackFile));
    Result:=THashSHA2.GetHashString(Text.ToString);
  finally Text.Free;TMonitor.Exit(FLock);end;
end;
procedure TStickyNotes.ReplaceSnapshot(const Directory:string;const ApplyDatabase:TProc);
var Stage,Original:string;Moved,Swapped:Boolean;
begin
  ValidateSnapshot(Directory);
  Stage:=FRoot+'.restore-staging-'+NewID;Original:=FRoot+'.restore-original-'+NewID;
  try
    TDirectory.Copy(Directory,Stage);ValidateSnapshot(Stage);
  except
    try if TDirectory.Exists(Stage) then TDirectory.Delete(Stage,True);except end;
    raise;
  end;
  Moved:=False;Swapped:=False;
  TMonitor.Enter(FLock);
  try
    try
      for var ExistingPath in TDirectory.GetDirectories(FRoot) do if ValidID(ExtractFileName(ExistingPath)) then begin
        var ExistingDoc:=ReadDocument(ExtractFileName(ExistingPath));try RememberTransfer(ExistingDoc);finally ExistingDoc.Free;end;
      end;
      TDirectory.Move(FRoot,Original);Moved:=True;
      TDirectory.Move(Stage,FRoot);Swapped:=True;
      ApplyDatabase;FStackPreviews.Clear;Inc(FBacklinksRevision);
    except
      if Swapped then TDirectory.Move(FRoot,Stage);
      if Moved then TDirectory.Move(Original,FRoot);
      raise;
    end;
    try TDirectory.Delete(Original,True);except end;
  finally
    TMonitor.Exit(FLock);
    try if TDirectory.Exists(Stage) then TDirectory.Delete(Stage,True);except end;
  end;
end;

end.
