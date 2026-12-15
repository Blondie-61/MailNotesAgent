unit uStickyLinks;
interface
uses System.SysUtils,System.JSON,uStickyNotes;
type
  TStickyLinks=class sealed
  public
    class function URL(const ID:string):string;static;
    class function TargetID(const Link:string):string;static;
    class function Backlinks(Store:TStickyNotes;const Link:string;out Revision:Int64):TJSONArray;static;
    class function Resolve(Store:TStickyNotes;const Link:string):TJSONObject;static;
  end;
implementation
uses System.Generics.Collections,System.Generics.Defaults,System.IOUtils,System.RegularExpressions,uAgentText;
class function TStickyLinks.TargetID(const Link:string):string;
const Prefix='mailnotes-sticky:';
begin
  if not Link.StartsWith(Prefix,True) then raise EStickyConflict.Create(AgentText('Ungültiger Notiz-Link.'));
  Result:=LowerCase(Link.Substring(Length(Prefix)));
  if not TRegEx.IsMatch(Result,'\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z') then
    raise EStickyConflict.Create(AgentText('Ungültiger Notiz-Link.'));
end;
class function TStickyLinks.URL(const ID:string):string;
begin Result:='mailnotes-sticky:'+LowerCase(ID);TargetID(Result);end;
class function TStickyLinks.Resolve(Store:TStickyNotes;const Link:string):TJSONObject;
var ID,Title:string;D:TJSONObject;Found:Boolean;
begin
  ID:=TargetID(Link);Title:='';Found:=TFile.Exists(TPath.Combine(TPath.Combine(Store.Root,ID),'note.json'));
  if Found then begin D:=Store.Get(ID);try Title:=D.GetValue<string>('title');finally D.Free;end;end;
  Result:=TJSONObject.Create.AddPair('found',TJSONBool.Create(Found)).AddPair('type','sticky').AddPair('id',ID).AddPair('url',URL(ID)).AddPair('title',Title);
end;
class function TStickyLinks.Backlinks(Store:TStickyNotes;const Link:string;out Revision:Int64):TJSONArray;
var Target,ID:string;Sources:TJSONArray;Matches:TObjectList<TJSONObject>;Found:Boolean;
begin
  Target:=TargetID(Link);Sources:=Store.LinkSources(Revision);Matches:=TObjectList<TJSONObject>.Create(True);
  try
    for var Source in Sources do begin
      ID:=Source.GetValue<string>('id');if SameText(ID,Target) then Continue;Found:=False;
      for var Value in Source.GetValue<string>('links','').Split([#10]) do begin
        if not Trim(Value).StartsWith('mailnotes-sticky:',True) then Continue;
        try Found:=SameText(TargetID(Trim(Value)),Target);except on E:EStickyConflict do Found:=False;end;
        if Found then Break;
      end;
      if Found then Matches.Add(TJSONObject.Create.AddPair('id',ID).AddPair('url',URL(ID)).AddPair('title',Source.GetValue<string>('title','')).AddPair('type','sticky'));
    end;
    Matches.Sort(TComparer<TJSONObject>.Construct(function(const A,B:TJSONObject):Integer
      begin Result:=CompareText(A.GetValue<string>('title'),B.GetValue<string>('title'));if Result=0 then Result:=CompareStr(A.GetValue<string>('id'),B.GetValue<string>('id'));end));
    Result:=TJSONArray.Create;
    try for var Item in Matches do Result.AddElement(Item.Clone as TJSONValue);except Result.Free;raise;end;
  finally Matches.Free;Sources.Free;end;
end;
end.
