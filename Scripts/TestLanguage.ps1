$ErrorActionPreference='Stop';$root=Split-Path $PSScriptRoot -Parent;$b=$env:BDS
if(!$b){$b=(Get-ItemProperty 'HKCU:\Software\Embarcadero\BDS\37.0' -ErrorAction SilentlyContinue).RootDir};if(!$b){$b=Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio\37.0'}
$out="$root\Build\Tests\Languages";New-Item -ItemType Directory -Force $out | Out-Null
$previous=$env:MAILNOTES_TEST_ROOT
function Compile([string]$name,[string]$defines){
 & "$b\bin\dcc64.exe" '-Q' '-B' "-D$defines" '-NSSystem;Winapi;Vcl;Data;System.Win;Xml;Soap' "-I$root\Main;$root\ThirdParty\IndySecOpenSSL\src;$root\ThirdParty\IndySecOpenSSL\src\opensslHdrs" "-U$b\lib\win64\release;$root\Main;$root\Compatibility\IndySecOpenSSL;$root\ThirdParty\IndySecOpenSSL\src;$root\ThirdParty\IndySecOpenSSL\src\opensslHdrs" "-E$out" "-N0$out" "$root\Tests\$name.dpr" > "$out\$name-build.log" 2>&1
 if($LASTEXITCODE -ne 0){Get-Content "$out\$name-build.log" | Select-String 'error|fatal';throw "Compile $name failed"}
}
try {
 Compile 'LanguageTests' 'MAILNOTES_VERSION_TEST'
 foreach($language in @('de','en','nl')){
  $env:MAILNOTES_TEST_ROOT=Join-Path $out ([guid]::NewGuid().ToString());$data=Join-Path $env:MAILNOTES_TEST_ROOT 'MailNotes';New-Item -ItemType Directory -Force $data | Out-Null
  [IO.File]::WriteAllText((Join-Path $data 'mailnotes.ini'),("[General]`r`nLanguage=$language`r`n[Test]`r`nKeep=unchanged`r`n"),(New-Object Text.UTF8Encoding($false)))
  & "$out\LanguageTests.exe" $language;if($LASTEXITCODE -ne 0){throw 'Language test failed'}
 }
 Compile 'LanguageHttpTests' 'DEBUG;MAILNOTES_HTTP_TEST;MAILNOTES_STICKY_TEST;MAILNOTES_VERSION_TEST'
 $env:MAILNOTES_TEST_ROOT=Join-Path $out ([guid]::NewGuid().ToString());& "$out\LanguageHttpTests.exe" "$root\Tests\Fixtures\Schema7.sqlite";if($LASTEXITCODE -ne 0){throw 'HTTP test failed'}
 Compile 'LanguageRestartTests' ''
 & "$out\LanguageRestartTests.exe" "$out\RestartHelper.ps1";if($LASTEXITCODE -ne 0){throw 'Restart script test failed'}
 $tokens=$null;$errors=$null;[void][System.Management.Automation.Language.Parser]::ParseFile("$out\RestartHelper.ps1",[ref]$tokens,[ref]$errors);if($errors.Count){throw 'Restart helper syntax error'}
 Write-Output 'PASS all isolated native language tests'
}finally{$env:MAILNOTES_TEST_ROOT=$previous}
