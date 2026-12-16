[CmdletBinding()]
param([ValidateSet('Win64','OSXARM64')][string]$Platform='Win64')
$ErrorActionPreference='Stop';$r=Split-Path $PSScriptRoot -Parent;$b=$env:BDS
if(!$b){$b=(Get-ItemProperty 'HKCU:\Software\Embarcadero\BDS\37.0' -ErrorAction SilentlyContinue).RootDir};if(!$b){$b=Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio\37.0'}
$beforeRoot=$env:MAILNOTES_TEST_ROOT;$resource=[IO.File]::ReadAllBytes("$r\Main\MailNotesAgent.res")
try {
 foreach($name in @('ExchangeImportTests','ExchangeHttpTests','ReminderActionsTests')) {
  $out="$r\Build\Tests\$name-$Platform";New-Item $out -ItemType Directory -Force | Out-Null
  if($Platform -eq 'Win64') {
   & "$b\bin\dcc64.exe" '-Q' '-B' '-DDEBUG;MAILNOTES_EXCHANGE_TEST;MAILNOTES_HTTP_TEST;MAILNOTES_STICKY_TEST;MAILNOTES_VERSION_TEST' '-NSSystem;Winapi;Vcl;Data;System.Win;Xml;Soap' "-I$r\Main;$r\ThirdParty\IndySecOpenSSL\src;$r\ThirdParty\IndySecOpenSSL\src\opensslHdrs" "-U$b\lib\win64\release;$r\Main;$r\Compatibility\IndySecOpenSSL;$r\ThirdParty\IndySecOpenSSL\src;$r\ThirdParty\IndySecOpenSSL\src\opensslHdrs" "-E$out" "-N0$out" "$r\Tests\$name.dpr" > "$out\compile.log" 2>&1
  } else {
   $env:BDS=$b
   & 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\MSBuild.exe' "$r\Main\MailNotesAgent.dproj" /t:Build /p:Config=Release /p:Platform=OSXARM64 /p:BDSPLATFORMSDKSDIR=C:\Delphi-SDKs "/p:MainSource=..\Tests\$name.dpr" '/p:DCC_Define=DEBUG%3BMAILNOTES_EXCHANGE_TEST%3BMAILNOTES_HTTP_TEST%3BMAILNOTES_STICKY_TEST%3BMAILNOTES_VERSION_TEST' "/p:DCC_ExeOutput=$out" "/p:DCC_DcuOutput=$out" /v:minimal /nologo > "$out\compile.log" 2>&1
  }
  if($LASTEXITCODE -ne 0){Get-Content "$out\compile.log" | Select-String 'error|fatal|Fehler';throw "Compile failed: $name"}
  if($Platform -eq 'Win64') {
   Copy-Item "$r\Setup\OpenSSL\*.dll" $out -Force;$testRoot=Join-Path ([IO.Path]::GetTempPath()) ('mn-x-'+[guid]::NewGuid().ToString());$env:MAILNOTES_TEST_ROOT=$testRoot
   if($name -eq 'ReminderActionsTests') {
    foreach($lang in @('de','en','nl')) {
     $env:MAILNOTES_TEST_ROOT=Join-Path ([IO.Path]::GetTempPath()) ('mn-r-'+[guid]::NewGuid().ToString());New-Item "$env:MAILNOTES_TEST_ROOT\MailNotes" -ItemType Directory -Force | Out-Null
     Set-Content "$env:MAILNOTES_TEST_ROOT\MailNotes\mailnotes.ini" "[General]`r`nLanguage=$lang" -Encoding ASCII
     & "$out\$name.exe" "$r\Tests\Fixtures\Schema7.sqlite" $lang;if($LASTEXITCODE -ne 0){throw "Reminder actions failed: $lang"}
    }
   } elseif($name -eq 'ExchangeHttpTests') {& "$out\$name.exe" "$r\Tests\Fixtures\Schema7.sqlite"} else {& "$out\$name.exe" $testRoot}
   if($LASTEXITCODE -ne 0){throw "Test failed: $name"}
  } else {Write-Output "Built $out\$name - run on macOS with an isolated MAILNOTES_TEST_ROOT"}
 }
}finally{$env:MAILNOTES_TEST_ROOT=$beforeRoot;[IO.File]::WriteAllBytes("$r\Main\MailNotesAgent.res",$resource)}
