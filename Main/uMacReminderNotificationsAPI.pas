unit uMacReminderNotificationsAPI;
// Minimal public UserNotifications bridge. Avoids the Delphi SDK unit's
// unrelated CoreLocation linkage; no private selectors or framework patches.
interface
{$IFDEF MACOS}
uses Macapi.ObjectiveC,Macapi.Foundation,Macapi.CocoaTypes;
const UNAuthorizationOptionAlert=4;UNAuthorizationOptionSound=2;UNNotificationActionOptionForeground=4;
type
 UNUserNotificationCenter=interface;UNNotificationRequest=interface;UNNotificationContent=interface;
 TNotificationAuthorization=procedure(Granted:Boolean;Error:NSError) of object;
 TNotificationDelivery=procedure(Error:NSError) of object;
 UNNotificationActionClass=interface(NSObjectClass)
 ['{31F10DF6-1CAF-4839-B45D-DD8573499853}']
 [MethodName('actionWithIdentifier:title:options:')]
 function actionWithIdentifier(identifier,title:NSString;options:NSInteger):Pointer;cdecl;
 end;
 UNNotificationAction=interface(NSObject)
 ['{04370B32-96BF-4DD4-B53F-27F92875B7D2}']
 function identifier:NSString;cdecl;function title:NSString;cdecl;
 end;
 TUNNotificationAction=class(TOCGenericImport<UNNotificationActionClass,UNNotificationAction>)end;
 UNNotificationCategoryClass=interface(NSObjectClass)
 ['{91D765A8-A668-4472-84F8-108EE4CB1ABA}']
 [MethodName('categoryWithIdentifier:actions:intentIdentifiers:options:')]
 function categoryWithIdentifier(identifier:NSString;actions,intentIdentifiers:NSArray;options:NSInteger):Pointer;cdecl;
 end;
 UNNotificationCategory=interface(NSObject)
 ['{AAEF9285-A966-4C60-8E0C-2E764A824115}']
 function actions:NSArray;cdecl;
 end;
 TUNNotificationCategory=class(TOCGenericImport<UNNotificationCategoryClass,UNNotificationCategory>)end;
 UNNotificationContent=interface(NSObject)
 ['{3B7EC0B5-FF86-4D0D-A0AA-DF2FAEEAD858}']
 function userInfo:NSDictionary;cdecl;function categoryIdentifier:NSString;cdecl;function subtitle:NSString;cdecl;
 end;
 UNMutableNotificationContentClass=interface(NSObjectClass)
 ['{651AA479-FACB-4CC3-944B-AF91EEAC6BF7}']
 end;
 UNMutableNotificationContent=interface(UNNotificationContent)
 ['{3FF49547-47DD-499F-A0BC-2CB8EF875983}']
 procedure setTitle(value:NSString);cdecl;procedure setSubtitle(value:NSString);cdecl;procedure setBody(value:NSString);cdecl;
 procedure setCategoryIdentifier(value:NSString);cdecl;procedure setUserInfo(value:NSDictionary);cdecl;
 end;
 TUNMutableNotificationContent=class(TOCGenericImport<UNMutableNotificationContentClass,UNMutableNotificationContent>)end;
 UNNotificationRequestClass=interface(NSObjectClass)
 ['{28E55952-F5C4-4055-B442-F32181D5FEB5}']
 [MethodName('requestWithIdentifier:content:trigger:')]
 function requestWithIdentifier(identifier:NSString;content:UNNotificationContent;trigger:Pointer):UNNotificationRequest;cdecl;
 end;
 UNNotificationRequest=interface(NSObject)
 ['{0EC94899-9DDF-415B-AA21-92B219F46A93}']
 function content:UNNotificationContent;cdecl;function identifier:NSString;cdecl;
 end;
 TUNNotificationRequest=class(TOCGenericImport<UNNotificationRequestClass,UNNotificationRequest>)end;
 UNNotification=interface(NSObject)
 ['{032DB651-A557-4C50-8833-C7AE1A452CD3}']
 function request:UNNotificationRequest;cdecl;
 end;
 UNNotificationResponse=interface(NSObject)
 ['{329F53FE-80F9-4BF6-AF79-2023E492BD69}']
 function actionIdentifier:NSString;cdecl;function notification:UNNotification;cdecl;
 end;
 UNUserNotificationCenterClass=interface(NSObjectClass)
 ['{7CEE4ABB-BD66-473A-85C0-D51918DC4ABD}']
 function currentNotificationCenter:UNUserNotificationCenter;cdecl;
 end;
 UNUserNotificationCenter=interface(NSObject)
 ['{713C253F-716A-483F-9D97-4E7D65C3D284}']
 procedure setDelegate(value:Pointer);cdecl;procedure setNotificationCategories(value:NSSet);cdecl;
 [MethodName('requestAuthorizationWithOptions:completionHandler:')]
 procedure requestAuthorizationWithOptions(options:NSInteger;completion:TNotificationAuthorization);cdecl;
 [MethodName('addNotificationRequest:withCompletionHandler:')]
 procedure addNotificationRequest(request:UNNotificationRequest;completion:TNotificationDelivery);cdecl;
 end;
 TUNUserNotificationCenter=class(TOCGenericImport<UNUserNotificationCenterClass,UNUserNotificationCenter>)end;
 function UNNotificationDefaultActionIdentifier:NSString;
{$ENDIF}
implementation
{$IFDEF MACOS}
uses System.SysUtils;
const Framework='/System/Library/Frameworks/UserNotifications.framework/UserNotifications';
var Module:THandle;
function UNNotificationDefaultActionIdentifier:NSString;
begin Result:=CocoaNSStringConst(Framework,'UNNotificationDefaultActionIdentifier');end;
initialization Module:=LoadLibrary(Framework);
finalization if Module<>0 then FreeLibrary(Module);
{$ENDIF}
end.
