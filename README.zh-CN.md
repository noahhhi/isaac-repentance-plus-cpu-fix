<h1 align="center">Isaac CPU Fix & Room Cache</h1>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a>
</p>

《以撒的结合：忏悔+》**1.9.7.22** 已经修复了旧版的 CPU 空转，但进出同一个房间时，还是会卡一下。**Isaac Room Cache** 把这一层常用的光照和背景贴图留在内存里，换层时释放。

在 Windows 上跑了五个楼层，每次过门记录最慢的一帧。开了模组后，中位数从 **32 毫秒降到 20 毫秒**。[测试方法和数据](docs/verification.md)

## 选哪个版本？

- **1.9.7.19 至 1.9.7.22**：选「安装」，进游戏后在 **Mods** 里启用 **Isaac Room Cache**。新存档建议先打败妈腿再开模组，以免影响解锁。
- **1.9.7.17**：同一条命令会安装 CPU 补丁。如果用手柄时硫磺火会中断蓄力，推荐降到 **1.9.7.15**。
- **1.9.7.15**：直接玩就行。

先退出游戏，再按系统选一条命令。脚本会自动查找 Steam 游戏库，不用改盘符，也不用装 Python。把命令里的 `install` 换成 `status` 可以先看游戏路径和版本。

## Windows

打开普通 **PowerShell** 窗口，或在 Windows 终端里选 **PowerShell** 标签页。只有写入游戏目录时提示「拒绝访问」，才需要以管理员身份重试。

**安装**

```powershell
$p=Join-Path $env:TEMP ('isaac-'+[guid]::NewGuid()+'.ps1'); try { curl.exe -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/windows/isaac-cpu-fix.ps1 -o $p; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p install } } finally { Remove-Item -LiteralPath $p -ErrorAction SilentlyContinue }
```

**卸载**

```powershell
$p=Join-Path $env:TEMP ('isaac-'+[guid]::NewGuid()+'.ps1'); try { curl.exe -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/windows/isaac-cpu-fix.ps1 -o $p; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p uninstall } } finally { Remove-Item -LiteralPath $p -ErrorAction SilentlyContinue }
```

**降级到 1.9.7.15**

```powershell
$p=Join-Path $env:TEMP ('isaac-'+[guid]::NewGuid()+'.ps1'); try { curl.exe -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/windows/isaac-cpu-fix.ps1 -o $p; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p downgrade } } finally { Remove-Item -LiteralPath $p -ErrorAction SilentlyContinue }
```

## Linux / Steam Deck

使用 Proton 运行游戏。Steam Deck 切到桌面模式，打开 **Konsole**，直接粘贴命令即可。[手动指定游戏路径](docs/linux.md)

**安装**

```bash
(p=$(mktemp) && trap 'rm -f -- "$p"' EXIT && curl -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/steam-deck/isaac-cpu-fix.sh -o "$p" && bash "$p" install)
```

**卸载**

```bash
(p=$(mktemp) && trap 'rm -f -- "$p"' EXIT && curl -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/steam-deck/isaac-cpu-fix.sh -o "$p" && bash "$p" uninstall)
```

**降级到 1.9.7.15**

```bash
(p=$(mktemp) && trap 'rm -f -- "$p"' EXIT && curl -fsSL --retry 3 https://raw.githubusercontent.com/noahhhi/isaac-repentance-plus-cpu-fix/v0.3.0/steam-deck/isaac-cpu-fix.sh -o "$p" && bash "$p" downgrade)
```

## 降级和恢复

降级时保持 Steam 在线并登录。脚本从 Steam 下载 1.9.7.15，覆盖并校验游戏文件，保留存档和模组，不另做存档备份。

「卸载」移除模组或还原 CPU 补丁。要从旧版回到最新版，在 Steam 的 **属性 → 已安装文件** 中选择 **验证游戏文件的完整性**。

[下载 ZIP](https://github.com/noahhhi/isaac-repentance-plus-cpu-fix/archive/refs/tags/v0.3.0.zip) · [脚本参数](docs/technical-notes.md) · [测试记录](docs/verification.md)
