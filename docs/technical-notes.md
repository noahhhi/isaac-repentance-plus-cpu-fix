# Technical notes

## Room Cache on 1.9.7.19–1.9.7.22

The native worker waits when idle in J511, J514, J522 and J527. The 1.9.7.17 patch belongs to a different build. On these four builds, `install` adds a Lua mod in `mods/isaac-room-cache` and leaves `isaac-ng.exe` unchanged.

On J527, samples taken during room changes showed repeated PNG decoding on the main thread. This included the ray textures, backdrop, shading and overlays, even on a return trip. The mod keeps references to those shared textures in undrawn sprites. It creates at most one sprite per game update and loads assets for the current floor plus one extra overlay size after visiting a larger room. Leaving the floor or ending the run releases the sprites.

The mod uses the game's own files and standard Lua callbacks. See the [measurements](verification.md) and [mod source](../isaac-room-cache/main.lua).

## Using a local copy

Keep the directory structure from the ZIP. From PowerShell 5.1 or 7 at the top of the extracted folder:

```powershell
.\windows\isaac-cpu-fix.ps1 status
.\windows\isaac-cpu-fix.ps1 install
```

Use `-IsaacExe` followed by the quoted full path to `isaac-ng.exe` to select a specific installation. `-SteamPath` takes the folder containing `steam.exe`. The default downgrade timeout is 30 minutes. `-TimeoutSeconds 3600` allows one hour. See [Linux and Steam Deck](linux.md) for Bash options.

Both scripts accept `status`, `install`, `uninstall` and `downgrade`. They identify game versions by SHA-256. The standalone installers fetch `main.lua` and `metadata.xml` from the matching release tag. The ZIP includes both files. Each installer checks both hashes before activating the mod and preserves conflicting local edits. A `disabled` status means there is a `disable.it` file in the mod folder. Also check the global Mods setting in-game.

## Steam rollback

While signed in to Steam, run `downgrade` to request app `250900`, depot `3353471`, manifest `4926516310915821720`. The script waits for a new completion entry in the Steam log and checks the 1.9.7.15.J374 executable before copying. It then compares the files with the downloaded depot. If copying stops partway through, fix the reported error and rerun. Steam updates remain enabled.

## CPU patch on 1.9.7.17.J460

Repentance+ 1.9.7.17 contains an idle worker loop that immediately retries when
its task queue is empty. Profiling shows repeated
`RtlEnterCriticalSection`/`RtlLeaveCriticalSection` calls rather than a blocking
wait. The supported executable's empty-queue branch is at virtual address
`0x00A9E9C6`.

This patch redirects that branch to 20 bytes of unused `int3` alignment padding
at `0x00A9FF64`. The injected x86 code obtains its runtime address with a
`call`/`pop` pair, derives the relocated Sleep IAT slot, calls `Sleep(1)`, and
jumps back to `0x00A9EA9E`. It is therefore safe when Windows ASLR loads the
32-bit image away from its preferred `0x00400000` base.

The patcher requires both the known SHA-256 and the exact original bytes by
default. It writes through a temporary file in the game directory, atomically
replaces the executable, and verifies the result.

The native worker runs independently of Lua callbacks. This is why the older build needs a separate executable patch. The original executable's SHA-256 is `3bdfc8bae0dc7e334b76009d0ad45dfbb16ee5f00c06ffbc3a0094e34d44616b`. Both installers save a copy before patching. Uninstall reconstructs the original and checks its full hash.
