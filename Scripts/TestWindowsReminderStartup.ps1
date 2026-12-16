[CmdletBinding()]
param()
$ErrorActionPreference='Stop';$r=Split-Path $PSScriptRoot -Parent;$b=$env:BDS
if([Security.Principal.WindowsIdentity]::GetCurrent().IsSystem){throw 'Run this test in the signed-in Windows account; Windows notifications require a user profile.'}
if(!$b){$b=(Get-ItemProperty 'HKCU:\Software\Embarcadero\BDS\37.0' -ErrorAction SilentlyContinue).RootDir};if(!$b){$b=Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio\37.0'}
$out="$r\Build\Tests\ReminderStartup";New-Item $out -ItemType Directory -Force | Out-Null
& "$b\bin\dcc64.exe" '-Q' '-B' '-DDEBUG;MAILNOTES_HTTP_TEST;MAILNOTES_STICKY_TEST;MAILNOTES_VERSION_TEST' '-NSSystem;Winapi;Vcl;Data;System.Win;Xml;Soap' "-U$b\lib\win64\release;$r\Main" "-E$out" "-N0$out" "$r\Tests\WindowsReminderStartupTests.dpr" > "$out\compile.log" 2>&1
if($LASTEXITCODE -ne 0){Get-Content "$out\compile.log" | Select-String 'error|fatal|Fehler';throw 'Compile failed'}
& "$out\WindowsReminderStartupTests.exe";if($LASTEXITCODE -ne 0){throw 'Windows reminder startup test failed'}
