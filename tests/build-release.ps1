#requires -Version 5.1
param([Parameter(Mandatory=$true)][string]$OutputDirectory)
$ErrorActionPreference='Stop'
$repo=Split-Path $PSScriptRoot -Parent
. (Join-Path $repo 'windows\isaac-cpu-fix.ps1')
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
[xml]$metadata=Get-Content -LiteralPath (Join-Path $repo 'isaac-room-cache\metadata.xml') -Raw
$tag='v'+$metadata.metadata.version
if ($tag -notmatch '^v\d+\.\d+\.\d+$' -or !$script:RoomSource.EndsWith("/$tag/isaac-room-cache")) {
    throw 'The installer and mod version must agree.'
}
$files=@('LICENSE','README.md','README.zh-CN.md','windows/isaac-cpu-fix.ps1',
    'windows/isaac-downgrade.ps1','steam-deck/isaac-cpu-fix.sh','isaac-room-cache/main.lua',
    'isaac-room-cache/metadata.xml','docs/technical-notes.md','docs/linux.md','docs/verification.md',
    'docs/room-transition-timings.csv','docs/fixed-seed-timings.csv')
$bash=[IO.File]::ReadAllText((Join-Path $repo 'steam-deck/isaac-cpu-fix.sh'))
if (!$bash.Contains($script:RoomSource)) { throw 'Bash source tag mismatch.' }
foreach ($name in $script:RoomFiles.Keys) {
    $expected=$script:RoomFiles[$name]
    if (!$bash.Contains("[$name]=$expected") -or (Get-IsaacFileHash (Join-Path $repo "isaac-room-cache/$name")) -ne $expected) {
        throw "Stale installer checksum for $name."
    }
}
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Choose a new output directory.' }
$out=New-Item -ItemType Directory -Path $OutputDirectory
$zipPath=Join-Path $out.FullName "isaac-cpu-fix-$tag.zip"
$zip=[IO.Compression.ZipFile]::Open($zipPath,[IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($name in $files) {
        $file=Join-Path $repo $name
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$file,$name)
    }
} finally { $zip.Dispose() }
foreach ($name in 'windows/isaac-cpu-fix.ps1','steam-deck/isaac-cpu-fix.sh') {
    Copy-Item -LiteralPath (Join-Path $repo $name) -Destination $out.FullName
}
$lines=@(Get-ChildItem -LiteralPath $out.FullName -File | Sort-Object Name | ForEach-Object {
    (Get-IsaacFileHash $_.FullName)+'  '+$_.Name
})
[IO.File]::WriteAllText((Join-Path $out.FullName 'SHA256SUMS.txt'),($lines -join [char]10)+[char]10,[Text.Encoding]::ASCII)
Get-ChildItem -LiteralPath $out.FullName | Select-Object Name,Length
