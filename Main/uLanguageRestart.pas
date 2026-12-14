unit uLanguageRestart;
interface
procedure ScheduleLanguageRestart;
function LanguageRestartDue:Boolean;
procedure LaunchLanguageRestart;
function BuildLanguageRestartScript(const Executable:string;ParentId:Cardinal):string;
implementation
uses System.SysUtils,System.Classes,System.SyncObjs,System.IOUtils,
{$IFDEF MSWINDOWS}Winapi.Windows,Winapi.ShellAPI{$ELSE}Posix.Unistd{$ENDIF};
var Requested:Integer=0;RequestedAt:UInt64=0;
procedure ScheduleLanguageRestart;
begin
  if TInterlocked.CompareExchange(Requested,1,0)<>0 then Exit;
  RequestedAt:=TThread.GetTickCount64;
  TInterlocked.Exchange(Requested,2);
end;
function LanguageRestartDue:Boolean;
begin Result:=(TInterlocked.CompareExchange(Requested,2,2)=2) and (TThread.GetTickCount64-RequestedAt>=2000);end;
{$IFDEF MACOS}
function RestartSystem(Command:PAnsiChar):Integer;cdecl;external '/usr/lib/libSystem.B.dylib' name 'system';
function Quote(const S:string):string;
begin Result:=#39+StringReplace(S,#39,#39+'"'+#39+'"'+#39,[rfReplaceAll])+#39;end;
{$ENDIF}
function BuildLanguageRestartScript(const Executable:string;ParentId:Cardinal):string;
var Script:string;
begin
{$IFDEF MSWINDOWS}
  Script:='$ErrorActionPreference="Stop"'+sLineBreak+
    'Wait-Process -Id '+ParentId.ToString+' -ErrorAction SilentlyContinue'+sLineBreak+
    '$newOutlook=Get-Process olk -ErrorAction SilentlyContinue; $newPackage=Get-AppxPackage Microsoft.OutlookForWindows -ErrorAction SilentlyContinue'+sLineBreak+
    'if($newOutlook){$newOutlook | ForEach-Object {[void]$_.CloseMainWindow()}}'+sLineBreak+
    '$outlook=Get-Process OUTLOOK -ErrorAction SilentlyContinue'+sLineBreak+
    'if($outlook){try{$app=[Runtime.InteropServices.Marshal]::GetActiveObject("Outlook.Application");$app.Quit();[void][Runtime.InteropServices.Marshal]::ReleaseComObject($app)}catch{}; $outlook | Wait-Process -Timeout 30 -ErrorAction SilentlyContinue}'+sLineBreak+
    'Start-Process -FilePath '+#39+StringReplace(Executable,#39,#39#39,[rfReplaceAll])+#39+sLineBreak+
    'if($outlook -and !(Get-Process OUTLOOK -ErrorAction SilentlyContinue)){Start-Sleep -Seconds 2;Start-Process outlook.exe}'+sLineBreak+
    'if($newOutlook -and $newPackage){$manifest=$newPackage | Get-AppxPackageManifest; $id=($manifest.Package.Applications.Application | Select-Object -First 1).Id;Start-Process explorer.exe -ArgumentList ("shell:AppsFolder\"+$newPackage.PackageFamilyName+"!"+$id)}'+sLineBreak+
    'Remove-Item -LiteralPath $PSCommandPath -Force'+sLineBreak;
{$ELSE}
  Script:='#!/bin/sh'+sLineBreak+
    'while kill -0 '+ParentId.ToString+' 2>/dev/null; do sleep 0.2; done'+sLineBreak+
    'was_running=$(/usr/bin/osascript -e ''application "Microsoft Outlook" is running'')'+sLineBreak+
    'if [ "$was_running" = true ]; then /usr/bin/osascript -e ''tell application "Microsoft Outlook" to quit''; fi'+sLineBreak+
    '/usr/bin/open -n '+Quote(ExtractFileDir(ExtractFileDir(ExtractFileDir(Executable))))+sLineBreak+
    'if [ "$was_running" = true ]; then sleep 2; /usr/bin/open -a "Microsoft Outlook"; fi'+sLineBreak+
    '/bin/rm -f "$0"'+sLineBreak;
{$ENDIF}
  Result:=Script;
end;
procedure LaunchLanguageRestart;
var Script,FileName,Command:string;
{$IFDEF MACOS}Utf8:UTF8String;{$ENDIF}
begin
  FileName:=TPath.Combine(TPath.GetTempPath,'MailNotes-language-restart-'+TGUID.NewGuid.ToString);
{$IFDEF MSWINDOWS}
  FileName:=FileName+'.ps1';Script:=BuildLanguageRestartScript(ParamStr(0),GetCurrentProcessId);
{$ELSE}
  FileName:=FileName+'.sh';Script:=BuildLanguageRestartScript(ParamStr(0),getpid);
{$ENDIF}
{$IFDEF MSWINDOWS}
  TFile.WriteAllText(FileName,Script,TEncoding.UTF8);
{$ELSE}
  TFile.WriteAllBytes(FileName,TEncoding.UTF8.GetBytes(Script));
{$ENDIF}
{$IFDEF MSWINDOWS}
  Command:='-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "'+FileName+'"';
  if ShellExecute(0,'open','powershell.exe',PChar(Command),nil,SW_HIDE)<=32 then raise Exception.Create('Cannot start language restart helper');
{$ELSE}
  Utf8:=UTF8String('/bin/sh '+Quote(FileName)+' >/dev/null 2>&1 &');
  if RestartSystem(PAnsiChar(Utf8))<>0 then raise Exception.Create('Cannot start language restart helper');
{$ENDIF}
end;
end.
