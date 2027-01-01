#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Position=0)][ValidateSet('status','apply','install','revert','uninstall','downgrade')][string]$Command='status',
    [Parameter(Position=1)][string]$IsaacExe='',
    [string]$SteamPath='',
    [ValidateRange(30,86400)][int]$TimeoutSeconds=1800
)
$ErrorActionPreference='Stop'
$script:OriginalHash='3bdfc8bae0dc7e334b76009d0ad45dfbb16ee5f00c06ffbc3a0094e34d44616b'
$script:OldHash='f1c4a0e7448b8a05b653dd4535614a368fe0fcb24394cce3d4d587f10fd2c888'
$script:RoomBuilds=@{
    'b45abb39fe9a48eaeb975bc85f44c578c623ed0d555365cf76e4237254e6387e'='1.9.7.22.J527'
    'cf5d7c4c5b34ec97ed3ab590c6965ac78533f098899a3818d0121476b1645068'='1.9.7.21.J522'
    'c8337b957b7805aee1eac0c49cc7a8ea7ba2e195c7f84a0ab41051406df9426a'='1.9.7.20.J514'
    '024ed7300fbed8b65afa1fdd1e36f20b446ede65dcdda0c8375d0423aa9f078d'='1.9.7.19.J511'
}
$script:RoomFiles=[ordered]@{
    'main.lua'='ed8c27942c2a502eff7fa81a94b43c6d74690c5c7f5920b4ac20bb2ea3af65a3'
    'metadata.xml'='af69da3e2591494f02e4c2c4c974bc55b6b71b2d3bc8f1e35f9f4e8dcb353f95'
}
$script:RoomSource='https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/isaac-room-cache'
$script:OriginalBranch=[byte[]](0xe9,0xd3,0,0,0)
$script:OriginalCave=[byte[]](@(0xcc)*20)
$script:PatchedBranch=[byte[]](0xe9,0x99,0x15,0,0)
$script:PatchedCave=[byte[]](0xe8,0,0,0,0,0x58,5,0x6f,0x83,7,0,0x6a,1,0xff,0x10,0xe9,0x26,0xeb,0xff,0xff)

function Get-BytesHash([byte[]]$Data) {
    $sha=[Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($Data))).Replace('-','').ToLowerInvariant() }
    finally { $sha.Dispose() }
}
function Get-IsaacFileHash([string]$Path) {
    $stream=[IO.File]::OpenRead($Path)
    try {
        $sha=[Security.Cryptography.SHA256]::Create()
        try { return ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-','').ToLowerInvariant() }
        finally { $sha.Dispose() }
    } finally { $stream.Dispose() }
}
function Get-PatchOffsets([byte[]]$Data) {
    if ($Data.Length -lt 64 -or $Data[0] -ne 0x4d -or $Data[1] -ne 0x5a) { throw 'Invalid MZ header.' }
    $pe=[long][BitConverter]::ToUInt32($Data,60)
    if ($pe+24 -gt $Data.Length -or [BitConverter]::ToUInt32($Data,[int]$pe) -ne 0x4550) { throw 'Invalid PE header.' }
    if ([BitConverter]::ToUInt16($Data,[int]$pe+4) -ne 0x14c) { throw 'Expected x86 PE.' }
    $count=[BitConverter]::ToUInt16($Data,[int]$pe+6)
    $optSize=[BitConverter]::ToUInt16($Data,[int]$pe+20)
    $opt=$pe+24
    if ($optSize -lt 32 -or $opt+$optSize+40*$count -gt $Data.Length) { throw 'Truncated PE header.' }
    if ([BitConverter]::ToUInt16($Data,[int]$opt) -ne 0x10b) { throw 'Expected PE32.' }
    $base=[long][BitConverter]::ToUInt32($Data,[int]$opt+28)
    foreach ($target in @(@(0xa9e9c6,5),@(0xa9ff64,20))) {
        $rva=[long]$target[0]-$base
        $found=$false
        for ($i=0; $i -lt $count; $i++) {
            $s=[int]($opt+$optSize+40*$i)
            $start=[long][BitConverter]::ToUInt32($Data,$s+12)
            $size=[long][BitConverter]::ToUInt32($Data,$s+16)
            $raw=[long][BitConverter]::ToUInt32($Data,$s+20)
            if ($rva -ge $start -and $rva+$target[1] -le $start+$size) {
                $offset=$raw+$rva-$start
                if ($offset -lt 0 -or $offset+$target[1] -gt $Data.Length) { throw 'Invalid section bounds.' }
                [int]$offset
                $found=$true
                break
            }
        }
        if (-not $found) { throw 'Patch address is not backed by file data.' }
    }
}
function Test-Bytes([byte[]]$Data,[int]$Offset,[byte[]]$Expected) {
    for ($i=0; $i -lt $Expected.Length; $i++) { if ($Data[$Offset+$i] -ne $Expected[$i]) { return $false } }
    return $true
}
function Get-PatchState([byte[]]$Data) {
    $hash=Get-BytesHash $Data
    if ($script:RoomBuilds.ContainsKey($hash)) { return $script:RoomBuilds[$hash] }
    if ($hash -eq $script:OldHash) { return '1.9.7.15 (no CPU patch needed)' }
    $o=@(Get-PatchOffsets $Data)
    if ($hash -eq $script:OriginalHash -and (Test-Bytes $Data $o[0] $script:OriginalBranch) -and (Test-Bytes $Data $o[1] $script:OriginalCave)) { return 'original' }
    if ((Test-Bytes $Data $o[0] $script:PatchedBranch) -and (Test-Bytes $Data $o[1] $script:PatchedCave)) {
        $restored=[byte[]]$Data.Clone()
        [Array]::Copy($script:OriginalBranch,0,$restored,$o[0],5)
        [Array]::Copy($script:OriginalCave,0,$restored,$o[1],20)
        if ((Get-BytesHash $restored) -eq $script:OriginalHash) { return 'patched' }
    }
    return 'unsupported'
}
function Find-Steam([string]$Explicit) {
    if ($Explicit) {
        $p=(Get-Item -LiteralPath $Explicit).FullName
        if (Test-Path -LiteralPath (Join-Path $p 'steam.exe')) { return $p }
        throw 'SteamPath must contain steam.exe.'
    }
    $candidates=@()
    if (Test-Path 'HKCU:\Software\Valve\Steam') { $candidates+=(Get-ItemProperty 'HKCU:\Software\Valve\Steam').SteamPath }
    if (${env:ProgramFiles(x86)}) { $candidates+=(Join-Path ${env:ProgramFiles(x86)} 'Steam') }
    foreach ($p in $candidates) { if ($p -and (Test-Path -LiteralPath (Join-Path $p 'steam.exe'))) { return (Get-Item -LiteralPath $p).FullName } }
    throw 'Steam not found. Pass -SteamPath.'
}
function Find-Isaac([string]$Explicit,[string]$SteamRoot) {
    if ($Explicit) { return (Get-Item -LiteralPath $Explicit).FullName }
    if ($env:ISAAC_EXE) { return (Get-Item -LiteralPath $env:ISAAC_EXE).FullName }
    if (Test-Path -LiteralPath (Join-Path (Get-Location).Path 'isaac-ng.exe')) { return (Join-Path (Get-Location).Path 'isaac-ng.exe') }
    if (-not $SteamRoot) { $SteamRoot=Find-Steam '' }
    $libraries=@($SteamRoot)
    $vdf=Join-Path $SteamRoot 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf),'"path"\s+"([^"]+)"')) { $libraries+=$m.Groups[1].Value.Replace('\\','\') }
    }
    $candidates=@($libraries | Sort-Object -Unique | ForEach-Object {
        $p=Join-Path $_ 'steamapps\common\The Binding of Isaac Rebirth\isaac-ng.exe'
        if ((Test-Path -LiteralPath (Join-Path $_ 'steamapps\appmanifest_250900.acf')) -and (Test-Path -LiteralPath $p)) { $p }
    })
    if ($candidates.Count -ne 1) { throw 'Could not identify one installed Isaac. Pass -IsaacExe.' }
    return $candidates[0]
}
function Assert-GameClosed {
    if (Get-Process -Name isaac-ng -ErrorAction SilentlyContinue) { throw 'Close Isaac before changing game files.' }
}
function Set-CpuPatch([string]$Path,[bool]$Apply) {
    Assert-GameClosed
    $data=[IO.File]::ReadAllBytes($Path)
    $state=Get-PatchState $data
    $wanted=if ($Apply) { 'patched' } else { 'original' }
    if ($state -eq $wanted) { return "Already $wanted" }
    if ($state -notin @('original','patched')) { throw "The native CPU patch requires 1.9.7.17.J460. Detected: $state." }
    if ($Apply) {
        $backup=$Path+'.cpu-fix-backup-'+$script:OriginalHash.Substring(0,12)
        if (Test-Path -LiteralPath $backup) {
            if ((Get-IsaacFileHash $backup) -ne $script:OriginalHash) { throw 'Existing backup has an unexpected hash.' }
        } else { [IO.File]::Copy($Path,$backup,$false) }
    }
    $o=@(Get-PatchOffsets $data)
    $branch=if ($Apply) { $script:PatchedBranch } else { $script:OriginalBranch }
    $cave=if ($Apply) { $script:PatchedCave } else { $script:OriginalCave }
    [Array]::Copy($branch,0,$data,$o[0],5)
    [Array]::Copy($cave,0,$data,$o[1],20)
    if ((Get-PatchState $data) -ne $wanted) { throw 'Pre-write verification failed.' }
    $temp=$Path+'.'+[Guid]::NewGuid().ToString('N')+'.tmp'
    try {
        [IO.File]::WriteAllBytes($temp,$data)
        [IO.File]::Replace($temp,$Path,[System.Management.Automation.Language.NullString]::Value)
    } finally { if (Test-Path -LiteralPath $temp) { [IO.File]::Delete($temp) } }
    if ((Get-BytesHash ([IO.File]::ReadAllBytes($Path))) -ne (Get-BytesHash $data)) { throw 'Post-write verification failed.' }
    return "CPU patch: $wanted"
}
function Get-RoomCacheState([string]$Path) {
    $mods=Join-Path (Split-Path -Parent $Path) 'mods'
    $dir=Join-Path $mods 'isaac-room-cache'
    foreach ($folder in @($mods,$dir)) {
        if (-not (Test-Path -LiteralPath $folder)) { return 'absent' }
        $item=Get-Item -LiteralPath $folder -Force
        if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'conflict' }
    }
    foreach ($name in $script:RoomFiles.Keys) {
        $file=Join-Path $dir $name
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return 'conflict' }
        if ((Get-Item -LiteralPath $file -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { return 'conflict' }
        if ((Get-IsaacFileHash $file) -ne $script:RoomFiles[$name]) { return 'conflict' }
    }
    if (Test-Path -LiteralPath (Join-Path $dir 'disable.it')) { return 'disabled' }
    return 'installed'
}

function Get-RoomCachePayload([string]$Name,[string]$Destination) {
    # A checkout or unpacked release works offline. Single-file installs fetch
    # the same two files from the release tag and verify both before activation.
    $local=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\isaac-room-cache\$Name"))
    if (Test-Path -LiteralPath $local -PathType Leaf) {
        [IO.File]::Copy($local,$Destination,$false)
    } else {
        & curl.exe -fsSL --retry 3 --max-time 90 "$script:RoomSource/$Name" -o $Destination
        if ($LASTEXITCODE -ne 0) { throw "Could not download $Name. Retry or use the repository ZIP." }
    }
}

function Set-RoomCache([string]$Path,[bool]$Install) {
    Assert-GameClosed
    $mods=Join-Path (Split-Path -Parent $Path) 'mods'
    $dir=Join-Path $mods 'isaac-room-cache'
    $state=Get-RoomCacheState $Path
    if ($state -eq 'conflict') { throw "Unexpected files or link at $dir. Check the folder manually." }
    if (-not $Install) {
        if ($state -eq 'absent') { return 'Isaac Room Cache is already uninstalled.' }
        foreach ($name in $script:RoomFiles.Keys) { [IO.File]::Delete((Join-Path $dir $name)) }
        $flag=Join-Path $dir 'disable.it'
        if ((Test-Path -LiteralPath $flag -PathType Leaf) -and (Get-Item -Force -LiteralPath $flag).Length -eq 0) {
            [IO.File]::Delete($flag)
        }
        if (-not (Get-ChildItem -LiteralPath $dir -Force)) { [IO.Directory]::Delete($dir) }
        return 'Isaac Room Cache uninstalled.'
    }
    if ($state -eq 'installed') { return 'Isaac Room Cache already installed.' }
    if ($state -eq 'disabled') { return 'Isaac Room Cache installed but disabled. Enable it in Mods.' }
    [void][IO.Directory]::CreateDirectory($mods)
    $stage=Join-Path $mods ('.isaac-room-cache-'+[Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    try {
        foreach ($name in $script:RoomFiles.Keys) {
            $file=Join-Path $stage $name
            Get-RoomCachePayload $name $file
            if ((Get-IsaacFileHash $file) -ne $script:RoomFiles[$name]) {
                throw "Unexpected SHA-256 for $name. Installation cancelled."
            }
        }
        Assert-GameClosed
        [IO.Directory]::Move($stage,$dir)
    } finally {
        if ([IO.Directory]::Exists($stage)) {
            foreach ($name in $script:RoomFiles.Keys) { [IO.File]::Delete((Join-Path $stage $name)) }
            [IO.Directory]::Delete($stage)
        }
    }
    return 'Installed Isaac Room Cache. Enable it in Mods and start or continue a run.'
}

function Invoke-IsaacDowngrade([string]$Path,[string]$SteamRoot,[int]$Timeout) {
    Assert-GameClosed
    if (-not (Get-Process -Name steam -ErrorAction SilentlyContinue)) { throw 'Open Steam and sign in to the account that owns Isaac first.' }
    $manifest='4926516310915821720'
    $log=Join-Path $SteamRoot 'logs\console_log.txt'
    $offset=if (Test-Path -LiteralPath $log) { (Get-Item -LiteralPath $log).Length } else { 0 }
    Start-Process -FilePath (Join-Path $SteamRoot 'steam.exe') -ArgumentList '-console','+download_depot','250900','3353471',$manifest -WindowStyle Hidden
    Write-Host 'Downloading official 1.9.7.15 depot through Steam...'
    $deadline=[DateTime]::UtcNow.AddSeconds($Timeout)
    $text=''
    $depot=$null
    while ([DateTime]::UtcNow -lt $deadline) {
        if (Test-Path -LiteralPath $log) {
            $stream=[IO.File]::Open($log,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
            try {
                if ($stream.Length -lt $offset) { throw 'Steam rotated its log. Retry the downgrade.' }
                [void]$stream.Seek($offset,[IO.SeekOrigin]::Begin)
                $reader=New-Object IO.StreamReader($stream)
                try { $text+=$reader.ReadToEnd(); $offset=$stream.Position } finally { $reader.Dispose() }
            } finally { $stream.Dispose() }
            $complete=[regex]::Match($text,'Depot download complete\s*:\s*"([^"]+)"\s*\(manifest '+$manifest+'\)')
            if ($complete.Success) { $depot=$complete.Groups[1].Value; break }
            if ($text -match '(?im)^.*(?:Depot download failed|Failed to download depot|Missing license|Access Denied).*$') { throw "Steam download failed: $($Matches[0])" }
        }
        Start-Sleep -Seconds 2
    }
    if (-not $depot) { throw 'Timed out waiting for Steam. Check its Console tab; installed files were not changed.' }
    $depot=(Get-Item -LiteralPath $depot).FullName.TrimEnd('\')
    $game=Split-Path -Parent $Path
    if ($depot -eq $game) { throw 'Download directory must differ from game directory.' }
    if ((Get-IsaacFileHash (Join-Path $depot 'isaac-ng.exe')) -ne $script:OldHash) { throw 'Downloaded EXE does not match 1.9.7.15.J374.' }
    Assert-GameClosed
    & robocopy.exe $depot $game /E /COPY:DAT /DCOPY:DAT /R:2 /W:1 /NFL /NDL /NP
    if ($LASTEXITCODE -gt 7) { throw "Copy failed ($LASTEXITCODE). Some files may be replaced; resolve the error and rerun." }
    # Robocopy success codes include 1-7; normalize for callers and CI shells.
    $global:LASTEXITCODE=0
    foreach ($file in Get-ChildItem -LiteralPath $depot -File -Recurse) {
        $relative=$file.FullName.Substring($depot.Length+1)
        if ((Get-IsaacFileHash $file.FullName) -ne (Get-IsaacFileHash (Join-Path $game $relative))) { throw "Verification failed: $relative" }
    }
    Write-Host 'Installed and verified 1.9.7.15.J374. Saves and mods preserved; no save backup made.'
    Write-Host 'Steam updates or Verify integrity can restore the newest version. Updates are not disabled.'
}
function Invoke-IsaacAction([string]$Action,[string]$Path) {
    $hash=Get-IsaacFileHash $Path
    $roomBuild=$script:RoomBuilds[$hash]
    $cache=Get-RoomCacheState $Path
    if ($Action -eq 'status') {
        $state=if ($roomBuild) { "$roomBuild (native worker wait)" }
               elseif ($hash -eq $script:OldHash) { '1.9.7.15.J374' }
               else {
                   try { $legacy=Get-PatchState ([IO.File]::ReadAllBytes($Path)) } catch { $legacy='unsupported' }
                   if ($legacy -in 'original','patched') { "1.9.7.17.J460 ($legacy)" } else { 'unsupported' }
               }
        return [pscustomobject]@{Path=$Path; State=$state; RoomCache=$cache; SHA256=$hash}
    }
    $install=$Action -in 'apply','install'
    if (!$install -and $cache -in 'installed','disabled') {
        Set-RoomCache $Path $false
        if (!$roomBuild -and $hash -ne $script:OldHash) {
            $legacy=try { Get-PatchState ([IO.File]::ReadAllBytes($Path)) } catch { 'unsupported' }
            if ($legacy -eq 'patched') { Set-CpuPatch $Path $false }
        }
        return
    }
    if ($roomBuild) {
        Write-Host "Repentance+ $roomBuild"
        Set-RoomCache $Path $install
    } elseif ($hash -eq $script:OldHash) {
        return 'Repentance+ 1.9.7.15.J374 already has the rollback build. No CPU patch needed.'
    } else {
        Set-CpuPatch $Path $install
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    $root=if ($SteamPath -or $Command -eq 'downgrade') { Find-Steam $SteamPath } else { '' }
    $path=Find-Isaac $IsaacExe $root
    if ($Command -eq 'downgrade') {
        Invoke-IsaacDowngrade $path $root $TimeoutSeconds
    } else {
        if ($Command -eq 'status') { Invoke-IsaacAction $Command $path | Format-List }
        else { Invoke-IsaacAction $Command $path }
    }
}
