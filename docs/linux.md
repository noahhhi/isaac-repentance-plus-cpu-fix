# Linux / Steam Deck

Use the [one-line commands](../README.md#linux--steam-deck) in Bash. On Steam Deck, launch Konsole in Desktop Mode. The scripts work in the user account that owns the Steam library. Leave SteamOS read-only protection enabled.

## Local install

Extract the repository ZIP. From the extracted folder, run:

```bash
bash steam-deck/isaac-cpu-fix.sh status
bash steam-deck/isaac-cpu-fix.sh install
```

The script looks for the Windows build that Steam runs through Proton. It uses Bash 4+, GNU coreutils, sed, grep, find and procps. A standalone script also uses curl for the two mod files. Keeping the adjacent `isaac-room-cache` directory in the ZIP lets you install offline.

## Picking a library

Automatic detection checks the default Steam data directories, Flatpak and the libraries in `steamapps/libraryfolders.vdf`. If more than one installation is registered, open **Steam → Isaac → Manage → Browse local files** and pass the full path as the second argument:

```bash
bash steam-deck/isaac-cpu-fix.sh status '/run/media/deck/My SD/steamapps/common/The Binding of Isaac Rebirth/isaac-ng.exe'
```

Use `ISAAC_EXE` to keep the same executable across commands, or `STEAM_ROOT` to choose the Steam data directory. On a slow connection, `DOWNLOAD_TIMEOUT=3600` allows an hour for a downgrade.

## Removing the mod or rolling back

Use `uninstall` to remove Room Cache or revert the 1.9.7.17 CPU patch. A rollback keeps existing mods, so use `uninstall` first if you want to play 1.9.7.15 without Room Cache. The `downgrade` command uses your signed-in Steam client. See [technical notes](technical-notes.md) for the depot and file checks.

[Verification record](verification.md)
