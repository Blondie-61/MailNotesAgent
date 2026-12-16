unit uMacReminderActions;
interface
uses System.SysUtils,uReminderTargets
{$IFDEF MACOS},System.TypInfo,System.Generics.Collections,Macapi.ObjectiveC,Macapi.Foundation,uMacReminderNotificationsAPI{$ENDIF};
type TReminderActivation=reference to procedure(const Target:TReminderTarget;CloseNote:Boolean);
{$IFDEF MACOS}
type
  IReminderNotificationDelegate=interface(NSObject)
    ['{C7AAD802-F4E4-41EB-A98C-F48A2E3A0E59}']
    [MethodName('userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:')]
    procedure activated(Center:UNUserNotificationCenter;Response:UNNotificationResponse;Completion:Pointer);cdecl;
    [MethodName('userNotificationCenter:willPresentNotification:withCompletionHandler:')]
    procedure present(Center:UNUserNotificationCenter;Notification:UNNotification;Completion:Pointer);cdecl;
  end;
  TReminderAction=record Target:TReminderTarget;CloseNote:Boolean;end;
  TMacReminderActions=class(TOCLocal)
  private
    FActivate:TReminderActivation;FCenter:UNUserNotificationCenter;FLock:TObject;FClosed:Boolean;
    FActions:TQueue<TReminderAction>;
    procedure AuthorizationCompleted(Granted:Boolean;Error:NSError);
    procedure DeliveryCompleted(Error:NSError);
  protected function GetObjectiveCClass:PTypeInfo;override;
  public
    constructor Create(const Activate:TReminderActivation;RegisterWithSystem:Boolean=True);
    destructor Destroy;override;
    class function BuildCategory:UNNotificationCategory;static;
    class function BuildRequest(const Target:TReminderTarget;const MessageText:string):UNNotificationRequest;static;
    procedure Deliver(const Target:TReminderTarget;const MessageText:string);
    procedure RouteAction(const Payload,Action:string);
    procedure ProcessActions;
    procedure activated(Center:UNUserNotificationCenter;Response:UNNotificationResponse;Completion:Pointer);cdecl;
    procedure present(Center:UNUserNotificationCenter;Notification:UNNotification;Completion:Pointer);cdecl;
  end;
{$ENDIF}
implementation
{$IFDEF MACOS}
uses Macapi.Helpers,uAgentText,uDiagnostics;
const ReminderCategory='mailnotes-reminder';
type
  TNativeBlock=record Isa:Pointer;Flags,Reserved:Integer;Invoke,Descriptor:Pointer;end;
  PNativeBlock=^TNativeBlock;
  TCompletionInvoke=procedure(Block:Pointer);cdecl;
  TPresentationInvoke=procedure(Block:Pointer;Options:NativeInt);cdecl;
function TMacReminderActions.GetObjectiveCClass:PTypeInfo;
begin Result:=TypeInfo(IReminderNotificationDelegate);end;
constructor TMacReminderActions.Create(const Activate:TReminderActivation;RegisterWithSystem:Boolean);
var Categories:NSMutableArray;Category:UNNotificationCategory;
begin
  inherited Create;FActivate:=Activate;FLock:=TObject.Create;FActions:=TQueue<TReminderAction>.Create;
  if not RegisterWithSystem then Exit;
  FCenter:=TUNUserNotificationCenter.OCClass.currentNotificationCenter;
  FCenter.setDelegate(GetObjectID);
  Category:=BuildCategory;Categories:=TNSMutableArray.Create;
  try Categories.addObject((Category as ILocalObject).GetObjectID);FCenter.setNotificationCategories(TNSSet.Wrap(TNSSet.OCClass.setWithArray(Categories)));
  finally Categories.release;end;
  FCenter.requestAuthorizationWithOptions(UNAuthorizationOptionAlert or UNAuthorizationOptionSound,AuthorizationCompleted);
end;
destructor TMacReminderActions.Destroy;
begin
  if FCenter<>nil then FCenter.setDelegate(nil);
  if FLock<>nil then begin TMonitor.Enter(FLock);try FClosed:=True;FActivate:=nil;finally TMonitor.Exit(FLock);end;end;
  FActions.Free;FLock.Free;inherited;
end;
procedure TMacReminderActions.AuthorizationCompleted(Granted:Boolean;Error:NSError);
begin
  if Error<>nil then TMNDiagnostics.Error('NotificationPermission',NSStrToStr(Error.localizedDescription))
  else if not Granted then TMNDiagnostics.Write(1,'NotificationPermission','System notifications are disabled.');
end;
procedure TMacReminderActions.DeliveryCompleted(Error:NSError);
begin if Error<>nil then TMNDiagnostics.Error('NotificationDelivery',NSStrToStr(Error.localizedDescription));end;
class function TMacReminderActions.BuildCategory:UNNotificationCategory;
var Actions,Intents:NSMutableArray;
begin
  Actions:=TNSMutableArray.Create;Intents:=TNSMutableArray.Create;
  try
    Actions.addObject(TUNNotificationAction.OCClass.actionWithIdentifier(StrToNSStr('show'),StrToNSStr(AgentText('Notiz anzeigen')),UNNotificationActionOptionForeground));
    Actions.addObject(TUNNotificationAction.OCClass.actionWithIdentifier(StrToNSStr('close'),StrToNSStr(AgentText('Notiz schließen')),0));
    Result:=TUNNotificationCategory.Wrap(TUNNotificationCategory.OCClass.categoryWithIdentifier(StrToNSStr(ReminderCategory),Actions,Intents,0));
  finally Intents.release;Actions.release;end;
end;
class function TMacReminderActions.BuildRequest(const Target:TReminderTarget;const MessageText:string):UNNotificationRequest;
var Content:UNMutableNotificationContent;Info:NSMutableDictionary;
begin
  Content:=TUNMutableNotificationContent.Create;
  try
    Content.setTitle(StrToNSStr('MailNotes'));
    if Target.Kind='received' then Content.setSubtitle(StrToNSStr('')) else Content.setSubtitle(StrToNSStr(Target.Title));Content.setBody(StrToNSStr(MessageText));
    Content.setCategoryIdentifier(StrToNSStr(ReminderCategory));
    Info:=TNSMutableDictionary.Create;
    try Info.setObject((StrToNSStr(Target.Encode) as ILocalObject).GetObjectID,
      (StrToNSStr('mailnotesTarget') as ILocalObject).GetObjectID);Content.setUserInfo(Info);
    finally Info.release;end;
    // Stable per reminder occurrence: delivery retry replaces the same request.
    Result:=TUNNotificationRequest.OCClass.requestWithIdentifier(StrToNSStr('mailnotes-'+Target.Kind+'-'+Target.ID+'-'+Target.DueUTC),Content,nil);
  finally Content.release;end;
end;
procedure TMacReminderActions.Deliver(const Target:TReminderTarget;const MessageText:string);
begin FCenter.addNotificationRequest(BuildRequest(Target,MessageText),DeliveryCompleted);end;
procedure TMacReminderActions.RouteAction(const Payload,Action:string);
var A:TReminderAction;
begin
  if not TReminderTarget.Decode(Payload,A.Target) then Exit;
  if not ((Action='show') or (Action='close') or (Action=NSStrToStr(UNNotificationDefaultActionIdentifier))) then Exit;
  A.CloseNote:=Action='close';TMonitor.Enter(FLock);
  try if not FClosed then FActions.Enqueue(A);finally TMonitor.Exit(FLock);end;
end;
procedure TMacReminderActions.ProcessActions;
var A:TReminderAction;
begin
  while True do begin
    TMonitor.Enter(FLock);try if FClosed or (FActions.Count=0) then Exit;A:=FActions.Dequeue;finally TMonitor.Exit(FLock);end;
    if Assigned(FActivate) then FActivate(A.Target,A.CloseNote);
  end;
end;
procedure TMacReminderActions.activated(Center:UNUserNotificationCenter;Response:UNNotificationResponse;Completion:Pointer);
var Value:Pointer;Info:NSDictionary;
begin
  try
    try
      if (Response=nil) or (Response.notification=nil) then Exit;
      Info:=Response.notification.request.content.userInfo;if Info=nil then Exit;
      Value:=Info.objectForKey((StrToNSStr('mailnotesTarget') as ILocalObject).GetObjectID);
      if Value<>nil then RouteAction(NSStrToStr(TNSString.Wrap(Value)),NSStrToStr(Response.actionIdentifier));
    except on E:Exception do TMNDiagnostics.Error('NotificationAction',E.Message);end;
  finally if Completion<>nil then TCompletionInvoke(PNativeBlock(Completion).Invoke)(Completion);end;
end;
procedure TMacReminderActions.present(Center:UNUserNotificationCenter;Notification:UNNotification;Completion:Pointer);
begin
  // Banner + list (macOS 11+), also when an editor is in the foreground.
  if Completion<>nil then TPresentationInvoke(PNativeBlock(Completion).Invoke)(Completion,8 or 16);
end;
{$ENDIF}
end.
