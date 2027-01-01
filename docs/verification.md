# Verification record

## Room transitions on 1.9.7.22.J527 · 2027-01-01

[Raw timings, including warm-ups](room-transition-timings.csv) · [Steam build 27665785](https://steamdb.info/patchnotes/27665785/)

The last two columns count transitions whose **longest** render callback gap exceeded 25 ms. Each floor contributed 16 crossings with the cache off and 16 with it on.

| Floor | Median peak, off | Median peak, on | Off >25 ms | On >25 ms |
| --- | ---: | ---: | ---: | ---: |
| Basement | 30.5 ms | 22 ms | 12 | 2 |
| Cellar | 30 ms | 20 ms | 12 | 0 |
| Caves | 34 ms | 19.5 ms | 12 | 0 |
| Depths | 35.5 ms | 20 ms | 12 | 0 |
| Womb | 34.5 ms | 20 ms | 12 | 0 |
| **All crossings** | **32 ms** | **20 ms** | **60/80** | **2/80** |

The 95th percentile of peak gaps fell from 39 to 23 ms. The results describe repeated trips through ordinary doors on this PC. They measure game render callbacks, not monitor presentation times or startup latency.

### Method

- Windows 11, Ryzen 7 9800X3D, RTX 5090 D. Windowed 960×540, VSync off, Steam offline, default game renderer. No gameplay or high-FPS mods. The executable matched depot 3353471, manifest `4779309118783681096`, SHA-256 `b45abb39fe9a48eaeb975bc85f44c578c623ed0d555365cf76e4237254e6387e`.
- A separate local test mod moved and fired between crossings. Every 48 game updates it requested a walk transition through a normal door to the adjacent room or back. It timed successive `MC_POST_RENDER` callbacks with `Isaac.GetTime()`, recording the largest gap from the transition request through eight updates in the destination room.
- Each floor used one pair of rooms in the same run. The first round trip warmed up both rooms. Those two crossings per floor are marked `warmup=yes` in the CSV and excluded from both groups. For the remaining 32 crossings, repeat **off, off, on, on, on, on, off, off** four times. Both directions occur equally often in each group.
- The test driver cleared the cache and paused its load callback when off. It restarted the floor queue when on. The release differs from this timed build only in two resource names for Necropolis and Mines, neither in the five measured floors. The driver is separate from the shipped mod.
- Median and nearest-rank p95 use all 80 individual peak intervals per condition, not the five floor medians.

### Fresh-process check

A second test used the release files and two separate game launches. The mod was uninstalled for the first launch and installed for the second. Both used Caves I, seed `MH2P FMSH`, stage seed `1353616614`, alternating between rooms 1.2 and 1.543. After one warm-up round trip, the median peak gap was **42 ms without the mod and 21 ms with it** (20 crossings each). On the first trip into the adjacent room, the peak gaps were 70 ms and 35 ms respectively. [Individual readings](fixed-seed-timings.csv) are separate from the five-floor results.

### Version checks

In comparable one-minute combat tests, the busiest thread used 97.5% of one logical CPU on unpatched 1.9.7.17.J460 and 22.45% on stock 1.9.7.22.J527. The newer worker already waits when idle. The room cache targets a different problem.

The PowerShell installer placed the release mod in separate copies of 1.9.7.19.J511, 1.9.7.20.J514, 1.9.7.21.J522 and 1.9.7.22.J527. All four games completed 27 stage changes and exited normally. No Lua or texture errors appeared in the game logs. The four EXE hashes stayed unchanged.

Installer tests ran on Windows PowerShell 5.1, PowerShell 7 and Fedora Linux under WSL. The Linux results here concern the script. The gameplay timings above were collected on Windows.

### Running the tests

Run `./tests/test-powershell.ps1` or `bash tests/test-linux.sh` from the repository root. The Bash test also runs the cache fixture if Lua is installed. To check every texture name against an extracted resource list, run `lua5.3 tests/test-room-cache.lua path/to/filelist.txt`. Use `./tests/build-release.ps1 -OutputDirectory new-directory` to check the release tag and both payload hashes before creating an offline ZIP.

## Original CPU patch · 2026-09-02

Original test setup:

- Windows 11
- AMD Ryzen 7 9800X3D (8 cores / 16 logical processors)
- Repentance+ 1.9.7.17
- Original executable SHA-256
  `3bdfc8bae0dc7e334b76009d0ad45dfbb16ee5f00c06ffbc3a0094e34d44616b`

The unpatched process consumed 8.24% of the whole machine, equivalent to 1.32
fully occupied logical processors. One worker accumulated 3031.2 ms of CPU time
in a three-second sample.

After applying the patch on disk and launching a fresh process, Windows loaded
the image at `0x00480000` rather than its preferred base. The process remained
responsive and consumed 2.81% of the machine, equivalent to 0.45 logical
processors. No thread accumulated five seconds of CPU time in the five-second
sample. This verifies both the busy-loop reduction and ASLR-safe code path.

The patcher was also tested through a complete apply, status, revert, status,
apply, status cycle. Every transition passed byte-level and SHA-256 validation.

## Native script verification (2026-10-05)

- Windows PowerShell 5.1 and PowerShell 7: synthetic PE tests cover installation,
  idempotence, uninstall, full-file tamper rejection, invalid headers, backup
  validation, library path case handling and simulated Steam downgrade copying.
- A temporary copy of the real supported 1.9.7.17 EXE was patched and reverted
  with PowerShell, returning to the exact original SHA-256.
- Bash tests passed under WSL Ubuntu and on a physical Steam Deck; a real
  1.9.7.17 EXE temporary copy also completed the patch/revert hash round trip.
- On the Deck, the signed-in Steam client completed manifest 4926516310915821720.
  The Bash downgrade implementation copied it into a temporary game target and
  verified all file hashes. The running-game guard was overridden only for this
  isolated target; its refusal was separately checked against the running game.
- The Deck's installed EXE remained 1.9.7.15 throughout. No installed files or
  saves were modified. These are script/installation tests, not new performance
  measurements or gameplay compatibility tests.
