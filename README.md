<h1 align="center">Isaac CPU Fix & Room Cache</h1>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a>
</p>

**Repentance+ 1.9.7.22** fixes the old CPU busy loop, but walking back into a room can still cause a hitch. **Isaac Room Cache** keeps common lighting and background textures in memory until you leave the floor.

Across five floors on Windows, the median peak frame interval during a room transition dropped from **32 ms to 20 ms**. [Test setup and results](docs/verification.md)

## Which version should I use?

- **1.9.7.19 through 1.9.7.22** — Run **Install**, then enable **Isaac Room Cache** in **Mods**. On a fresh save, beat Mom once before enabling mods to keep unlocks available.
- **1.9.7.17** — The same command installs the CPU patch. If Brimstone stops charging on a controller, we recommend **1.9.7.15**.
- **1.9.7.15** — You're good to go.

Close the game and run one command below. The scripts find your Steam library automatically and run without Python. Replace `install` with `status` to check the detected path and version first.

## Windows

Open **PowerShell** or a **PowerShell** tab in Windows Terminal. Use a regular window first. Only retry as administrator if Windows denies write access to the game folder.

**Install**

```powershell
$p=Join-Path $env:TEMP ('isaac-'+[guid]::NewGuid()+'.ps1'); try { curl.exe -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/windows/isaac-cpu-fix.ps1 -o $p; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p install } } finally { Remove-Item -LiteralPath $p -ErrorAction SilentlyContinue }
```

**Uninstall**

```powershell
$p=Join-Path $env:TEMP ('isaac-'+[guid]::NewGuid()+'.ps1'); try { curl.exe -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/windows/isaac-cpu-fix.ps1 -o $p; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p uninstall } } finally { Remove-Item -LiteralPath $p -ErrorAction SilentlyContinue }
```

**Downgrade to 1.9.7.15**

```powershell
$p=Join-Path $env:TEMP ('isaac-'+[guid]::NewGuid()+'.ps1'); try { curl.exe -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/windows/isaac-cpu-fix.ps1 -o $p; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p downgrade } } finally { Remove-Item -LiteralPath $p -ErrorAction SilentlyContinue }
```

## Linux / Steam Deck

Use the Windows build through Proton. On Steam Deck, switch to Desktop Mode and open **Konsole**. [Custom paths and options](docs/linux.md)

**Install**

```bash
(p=$(mktemp) && trap 'rm -f -- "$p"' EXIT && curl -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/steam-deck/isaac-cpu-fix.sh -o "$p" && bash "$p" install)
```

**Uninstall**

```bash
(p=$(mktemp) && trap 'rm -f -- "$p"' EXIT && curl -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/steam-deck/isaac-cpu-fix.sh -o "$p" && bash "$p" uninstall)
```

**Downgrade to 1.9.7.15**

```bash
(p=$(mktemp) && trap 'rm -f -- "$p"' EXIT && curl -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/steam-deck/isaac-cpu-fix.sh -o "$p" && bash "$p" downgrade)
```

## Downgrading and going back

Keep Steam online and signed in. The script downloads 1.9.7.15 through Steam, replaces the game files and verifies each copy. Saves and mods stay in place. No save backup is made.

**Uninstall** removes the mod or reverts the CPU patch. To return to the current game version after a downgrade, choose **Properties → Installed Files → Verify integrity of game files** in Steam.

[Download ZIP](https://github.com/noahhhi/isaac-repentance-plus-cpu-fix/archive/refs/tags/v0.3.0.zip) · [Script options](docs/technical-notes.md) · [Test results](docs/verification.md)
