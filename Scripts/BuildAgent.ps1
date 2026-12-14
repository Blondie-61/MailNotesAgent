param([ValidateSet('Win64','OSXARM64','Both')][string]$Platform='Both',[ValidateSet('Release','Debug')][string]$Configuration='Release')
$ErrorActionPreference='Stop';$root=Split-Path $PSScriptRoot -Parent
$bds=$env:BDS
if(!$bds -or !(Test-Path "$bds\bin\rsvars.bat")){
 $key=Get-ItemProperty 'HKCU:\Software\Embarcadero\BDS\37.0' -ErrorAction SilentlyContinue;$bds=$key.RootDir
 if(!$bds){$bds=Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio\37.0'}
}
if(!(Test-Path "$bds\bin\rsvars.bat")){throw 'Delphi 13 (BDS 37.0) fehlt. BDS setzen oder Delphi installieren.'}
$env:BDS=$bds;$env:PATH="$bds\bin;$env:PATH"
# Normal builds use the current user's SDK profile. VM automation can run as SYSTEM.
if($env:MAILNOTES_DELPHI_APPDATA){$env:APPDATA=$env:MAILNOTES_DELPHI_APPDATA}
if($Platform -ne 'Win64' -and !(Get-ChildItem "$env:APPDATA\Embarcadero\BDS\37.0" -Filter '*.sdk' -ErrorAction SilentlyContinue)){
 $profiles=@(Get-ChildItem (Join-Path $env:SystemDrive 'Users') -Directory | ForEach-Object {
  $candidate=Join-Path $_.FullName 'AppData\Roaming'
  if(Get-ChildItem "$candidate\Embarcadero\BDS\37.0" -Filter '*.sdk' -ErrorAction SilentlyContinue){$candidate}
 })
 if($profiles.Count -eq 1){$env:APPDATA=$profiles[0]}
 else {throw 'Mac-SDK-Profil nicht eindeutig gefunden. MAILNOTES_DELPHI_APPDATA auf das Delphi-Benutzerprofil (AppData\Roaming) setzen.'}
}
$sdkRoot=$env:MAILNOTES_SDK_ROOT
if(!$sdkRoot -and (Test-Path 'C:\Delphi-SDKs\MacOSX26.5.sdk')){$sdkRoot='C:\Delphi-SDKs'}
$msbuild=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\MSBuild.exe'
if(!(Test-Path "$root\ThirdParty\IndySecOpenSSL\src\IdSecOpenSSL.pas")){throw 'Projektlokales ThirdParty\IndySecOpenSSL fehlt.'}
& "$root\Setup\GenerateAgentTexts.ps1"
if($LASTEXITCODE -and $LASTEXITCODE -ne 0){throw 'Sprachdateien konnten nicht erzeugt werden.'}
$platforms=@($Platform);if($Platform -eq 'Both'){$platforms=@('Win64','OSXARM64')}
$resource="$root\Main\MailNotesAgent.res";$before=[IO.File]::ReadAllBytes($resource)
try {
 foreach($target in $platforms){
  $logdir="$root\Build\Logs";New-Item -ItemType Directory -Force $logdir | Out-Null
  $log=Join-Path $logdir "$target-$Configuration.log"
  $sdkArguments=@();if($target -eq 'OSXARM64' -and $sdkRoot){$sdkArguments=@("/p:BDSPLATFORMSDKSDIR=$sdkRoot")}
  & $msbuild "$root\Main\MailNotesAgent.dproj" @sdkArguments /t:Build "/p:Config=$Configuration" "/p:Platform=$target" /v:minimal /nologo > $log 2>&1
  if($LASTEXITCODE -ne 0){Get-Content $log | Select-String 'error|fatal';throw "Build fehlgeschlagen: $log"}
  $product="$root\Build\Products\$target";New-Item -ItemType Directory -Force $product | Out-Null
  if($target -eq 'Win64'){Copy-Item "$root\Main\$target\$Configuration\MailNotesAgent.exe" $product -Force}
  else {Copy-Item "$root\Main\$target\$Configuration\MailNotesAgent" $product -Force}
  Write-Output "PASS $target $Configuration -> Build\Products\$target"
 }
}finally{[IO.File]::WriteAllBytes($resource,$before)}
