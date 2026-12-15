$ErrorActionPreference='Stop';$r=Split-Path $PSScriptRoot -Parent;$b=$env:BDS
if(!$b){$b=(Get-ItemProperty 'HKCU:\Software\Embarcadero\BDS\37.0' -ErrorAction SilentlyContinue).RootDir};if(!$b){$b=Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio\37.0'}
$out="$r\Build\Tests\ReminderActions";New-Item -ItemType Directory -Force $out | Out-Null
& "$b\bin\dcc64.exe" '-Q' '-B' '-DDEBUG;MAILNOTES_HTTP_TEST;MAILNOTES_STICKY_TEST;MAILNOTES_VERSION_TEST' '-NSSystem;Winapi;Vcl;Data;System.Win;Xml;Soap' "-I$r\Main;$r\ThirdParty\IndySecOpenSSL\src;$r\ThirdParty\IndySecOpenSSL\src\opensslHdrs" "-U$b\lib\win64\release;$r\Main;$r\Compatibility\IndySecOpenSSL;$r\ThirdParty\IndySecOpenSSL\src;$r\ThirdParty\IndySecOpenSSL\src\opensslHdrs" "-E$out" "-N0$out" "$r\Tests\ReminderActionsTests.dpr" > "$out\compile.log" 2>&1
if($LASTEXITCODE -ne 0){Get-Content "$out\compile.log" | Select-String 'error|fatal|Fehler';exit 1}
$before=$env:MAILNOTES_TEST_ROOT
try {
 $env:MAILNOTES_TEST_ROOT=Join-Path $out ([guid]::NewGuid().ToString())
 foreach($lang in @('de','en','nl')){
  $env:MAILNOTES_TEST_ROOT=Join-Path $out ([guid]::NewGuid().ToString())
  New-Item "$env:MAILNOTES_TEST_ROOT\MailNotes" -ItemType Directory -Force | Out-Null
  Set-Content "$env:MAILNOTES_TEST_ROOT\MailNotes\mailnotes.ini" "[General]`r`nLanguage=$lang" -Encoding ASCII
  & "$out\ReminderActionsTests.exe" "$r\Tests\Fixtures\Schema7.sqlite" $lang;if($LASTEXITCODE -ne 0){exit $LASTEXITCODE}
 };exit 0
}finally{$env:MAILNOTES_TEST_ROOT=$before}
