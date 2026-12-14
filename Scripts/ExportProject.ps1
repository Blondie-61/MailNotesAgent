param([Parameter(Mandatory=$true)][string]$Destination)
$ErrorActionPreference='Stop';$root=Split-Path $PSScriptRoot -Parent;$target=[IO.Path]::GetFullPath($Destination)
if($target.StartsWith($root.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Ziel muss außerhalb des Projekts liegen.'}
if(Test-Path $target){throw 'Ziel existiert bereits; vorhandene Übergaben werden nicht überschrieben.'}
New-Item -ItemType Directory -Path $target | Out-Null
$exclude=@('Build','Win32','Win64','OSX64','OSXARM64','__history','__recovery','.DAV','Temp')
& robocopy $root $target /E /XJ /R:1 /W:1 /NFL /NDL /NJH /NJS /XD $exclude /XF 'SOURCE-SHA256.json' '._*' '.DS_Store' '*.dcu' '*.o' '*.map' '*.drc' '*.dsk' '*.dsv' '*.local' '*.~*' '*.before-*' | Out-Null
if($LASTEXITCODE -ge 8){throw 'Kopieren fehlgeschlagen.'}
$hashes=Get-ChildItem $target -Recurse -File -Force | Where-Object {$_.FullName -notlike "$target\.git\*"} | ForEach-Object {[pscustomobject]@{path=$_.FullName.Substring($target.Length+1);sha256=(Get-FileHash $_.FullName -Algorithm SHA256).Hash}}
$hashes | ConvertTo-Json -Depth 3 | Set-Content (Join-Path $target 'SOURCE-SHA256.json') -Encoding UTF8
Write-Output "PASS vollständige Agent-Übergabe: $target (inkl. .git, Fremdquellen, Runtime und lokal geändertem Code)"
exit 0
