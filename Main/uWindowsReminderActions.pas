unit uWindowsReminderActions;
interface
uses System.SysUtils,uReminderTargets
{$IFDEF MSWINDOWS},Winapi.UI.Notifications,Winapi.WinRT,System.Win.WinRT{$ENDIF};
{$IFDEF MSWINDOWS}
type
 TWindowsReminderActions=class
 private FNotifier:IToastNotifier;FInitialized:Boolean;
 public
  constructor Create(const ApplicationID:string='de.mailnotes.agent';const ApplicationName:string='MailNotes Agent');
  destructor Destroy;override;
  procedure Deliver(const Targets:TReminderTargets;const MessageText:string);
 end;
{$ENDIF}
implementation
{$IFDEF MSWINDOWS}
uses Winapi.Windows,Winapi.ActiveX,Winapi.ShlObj,Winapi.PropKey,Winapi.PropSys,Winapi.KnownFolders,
 System.Win.ComObj,Winapi.DataRT,System.IOUtils,System.Hash,uReminderProtocol,uAgentText;
procedure RegisterReminderShortcut(const ApplicationID,ApplicationName:string);
const PKEY_AppUserModel_ToastActivatorCLSID:TPropertyKey=(fmtid:'{9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3}';pid:26);
 StubCLSID:TGUID='{F245EC44-1B33-492D-83A0-7F107E518093}';
var Path:PWideChar;Link:IShellLink;Store:Winapi.PropSys.IPropertyStore;Value:PROPVARIANT;FileName:string;
begin
 OleCheck(SHGetKnownFolderPath(FOLDERID_Programs,0,0,Path));
 try
  FileName:=string(Path);
  if ApplicationName='MailNotes Agent' then FileName:=TPath.Combine(FileName,'MailNotes');
  TDirectory.CreateDirectory(FileName);FileName:=TPath.Combine(FileName,ApplicationName+'.lnk');
 finally CoTaskMemFree(Path);end;
 OleCheck(CoCreateInstance(CLSID_ShellLink,nil,CLSCTX_INPROC_SERVER,IShellLink,Link));
 // Updating IPropertyStore requires a writable shell-link load.
 // STGM_READ (0) lets first creation work but fails on every later start.
 if TFile.Exists(FileName) then OleCheck((Link as IPersistFile).Load(PWideChar(FileName),STGM_READWRITE));
 OleCheck(Link.SetPath(PChar(ParamStr(0))));OleCheck(Link.SetWorkingDirectory(PChar(ExtractFilePath(ParamStr(0)))));
 Store:=Link as Winapi.PropSys.IPropertyStore;ZeroMemory(@Value,SizeOf(Value));OleCheck(InitPropVariantFromString(PWideChar(ApplicationID),Value));
 try OleCheck(Store.SetValue(PKEY_AppUserModel_ID,Value));finally PropVariantClear(Value);end;
 // A stub activator CLSID keeps unpackaged protocol-only toasts in Action
 // Center. No COM server is registered; every activation uses our own URI.
 OleCheck(InitPropVariantFromCLSID(StubCLSID,Value));
 try OleCheck(Store.SetValue(PKEY_AppUserModel_ToastActivatorCLSID,Value));OleCheck(Store.Commit);finally PropVariantClear(Value);end;
 OleCheck((Link as IPersistFile).Save(PWideChar(FileName),True));
end;
constructor TWindowsReminderActions.Create(const ApplicationID,ApplicationName:string);
var Status:HRESULT;AppID:TWindowsString;
begin
 inherited Create;Status:=RoInitialize(RO_INIT_SINGLETHREADED);
 if Status<>RPC_E_CHANGED_MODE then begin OleCheck(Status);FInitialized:=True;end;
 RegisterReminderShortcut(ApplicationID,ApplicationName);
 if ApplicationID='de.mailnotes.agent' then TReminderProtocol.RegisterHandler;
 AppID:=TWindowsString.Create(ApplicationID);FNotifier:=TToastNotificationManager.CreateToastNotifier(AppID);
end;
destructor TWindowsReminderActions.Destroy;
begin FNotifier:=nil;if FInitialized then RoUninitialize;inherited;end;
procedure TWindowsReminderActions.Deliver(const Targets:TReminderTargets;const MessageText:string);
var Doc:Xml_Dom_IXmlDocument;Nodes:Xml_Dom_IXmlNodeList;Key,Text:TWindowsString;Toast:IToastNotification;Details:IToastNotification2;Launch,Summary:string;Part:TReminderTargets;
begin
 Launch:=TReminderProtocol.URL(Targets);
 // Bound each toast payload, including non-ASCII subjects and batch targets.
 if (Length(Targets)>8) or ((Length(Launch)>3000) and (Length(Targets)>1)) then begin
  var Size:=Length(Targets) div 2;var Offset:=0;
  while Offset<Length(Targets) do begin
   Part:=Copy(Targets,Offset,Size);
   if Part[0].Kind='sticky' then begin
    if Length(Part)=1 then Summary:=RSTrayIconEineDesktopNotizErinnertDich else Summary:=Format(RSStickyReminderMany,[Length(Part)]);
   end else if Length(Part)=1 then Summary:=RSReminderDueOne else Summary:=Format(RSReminderDueMany,[Length(Part)]);
   Deliver(Part,Summary);Inc(Offset,Size);
  end;Exit;
 end;
 Doc:=TToastNotificationManager.GetTemplateContent(ToastTemplateType.ToastText02);
 Key:=TWindowsString.Create('activationType');Text:=TWindowsString.Create('protocol');Doc.DocumentElement.SetAttribute(Key,Text);
 Key:=TWindowsString.Create('launch');Text:=TWindowsString.Create(Launch);Doc.DocumentElement.SetAttribute(Key,Text);
 Key:=TWindowsString.Create('text');Nodes:=Doc.GetElementsByTagName(Key);
 Text:=TWindowsString.Create('MailNotes');(Nodes.Item(0) as Xml_Dom_IXmlNodeSerializer).InnerText:=Text;
 Text:=TWindowsString.Create(Copy(MessageText,1,200));(Nodes.Item(1) as Xml_Dom_IXmlNodeSerializer).InnerText:=Text;
 Toast:=TToastNotification.CreateToastNotification(Doc);
 if Supports(Toast,IToastNotification2,Details) then begin
  Text:=TWindowsString.Create(THashBobJenkins.GetHashString(Launch));Details.Tag:=Text;
  Text:=TWindowsString.Create('mailnotes-reminder');Details.Group:=Text;
 end;
 FNotifier.Show(Toast);
end;
{$ENDIF}
end.
