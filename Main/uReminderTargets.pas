unit uReminderTargets;
interface
uses System.SysUtils, System.JSON;
type
  TReminderTarget = record
    Kind, ID, Title, DueUTC, Sender: string;
    function ReceivedText:string;
    class function Create(const AKind,AID,ATitle,ADueUTC:string):TReminderTarget;static;
    function Encode:string;
    class function Decode(const Value:string;out Target:TReminderTarget):Boolean;static;
  end;
  TReminderTargets = TArray<TReminderTarget>;
  TReminderTargetNotifier = reference to procedure(const Targets:TReminderTargets);
implementation
uses uAgentText;
function TReminderTarget.ReceivedText:string;
function LabelText(const Value:string):string;
begin
 Result:=Copy(Value.Replace(#13,' ').Replace(#10,' ').Replace(#9,' '),1,120);
 if (Result<>'') and (Ord(Result[Length(Result)])>=$D800) and (Ord(Result[Length(Result)])<=$DBFF) then Delete(Result,Length(Result),1);
end;
begin Result:=Format(RSDesktopNoteReceived,[LabelText(Title),LabelText(Sender)]);end;
class function TReminderTarget.Create(const AKind,AID,ATitle,ADueUTC:string):TReminderTarget;
begin Result.Sender:='';Result.Kind:=AKind;Result.ID:=AID;Result.Title:=ATitle;Result.DueUTC:=ADueUTC;end;
function TReminderTarget.Encode:string;
var J:TJSONObject;LabelText:string;
begin
  LabelText:=Copy(Title,1,120);
  if (LabelText<>'') and (Ord(LabelText[Length(LabelText)])>=$D800) and (Ord(LabelText[Length(LabelText)])<=$DBFF) then Delete(LabelText,Length(LabelText),1);
  J:=TJSONObject.Create;
  try J.AddPair('sender',Copy(Sender,1,120));J.AddPair('title',LabelText);J.AddPair('kind',Kind);J.AddPair('id',ID);J.AddPair('due',DueUTC);Result:=J.ToJSON;
  finally J.Free;end;
end;
class function TReminderTarget.Decode(const Value:string;out Target:TReminderTarget):Boolean;
var V:TJSONValue;J:TJSONObject;G:TGUID;
begin
  Result:=False;Target:=Default(TReminderTarget);V:=TJSONObject.ParseJSONValue(Value);
  try
   try
    if not (V is TJSONObject) then Exit;J:=TJSONObject(V);
    Target.Sender:=Copy(J.GetValue<string>('sender',''),1,120);Target.Title:=Copy(J.GetValue<string>('title',''),1,120);Target.Kind:=J.GetValue<string>('kind','');Target.ID:=J.GetValue<string>('id','');Target.DueUTC:=J.GetValue<string>('due','');
    if not ((Target.Kind='sticky') or (Target.Kind='mail') or (Target.Kind='received')) then Exit;
    if not (Length(Target.ID) in [36,38]) then Exit;
    if Length(Target.ID)=36 then G:=StringToGUID('{'+Target.ID+'}') else G:=StringToGUID(Target.ID);
    Result:=Target.DueUTC<>'';
  except Result:=False;end;
  finally V.Free;end;
end;
end.
