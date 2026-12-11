# Roblox Anti-AFK for macOS · Roblox 防挂机

A tiny terminal tool that keeps you in your Roblox game while you're AFK, without switching windows.
一个 Mac 终端小工具：挂机时不被 Roblox 踢出，而且不会切换窗口。

Made by **[GGBondBlueWhale](https://github.com/GGBondBlueWhale)** · MIT License

![Panel screenshot · 面板截图](docs/screenshot.jpg)

**[⬇️ Download / 下载 (Releases)](https://github.com/GGBondBlueWhale/roblox-anti-afk-macos/releases/latest)**

[中文](#中文) · [English](#english)

---

## 中文

### 它做什么
- Roblox 连续 20 分钟没收到操作就会把你踢出游戏。
- 本工具在 Roblox 连续 15 分钟（可调）没收到操作时，直接给 Roblox 发送一次 `→` `←`：视角轻轻动一下又转回来，人物不会走动。
- 按键直接发给 Roblox 程序，**不切换窗口、不切换桌面**。Roblox 放在后台或另一个桌面都行，你用别的程序不受影响。
- 你在玩的时候不干预。
- 只模拟按键，不修改游戏文件，也不读写游戏内存。

### 功能
- 控制面板：Roblox 是否打开、是否在游戏中、是否掉线（含原因，例如代码 267 被踢、277 断网）
- 空闲进度条、下次按键倒计时、已按键次数和最近记录
- 掉线时弹出 macOS 通知
- 运行期间防止电脑睡眠和熄屏
- 内置说明书（按 `H`）、设置页（按 `S`）
- 中文 / English：默认跟随系统语言（英文系统显示英文，其他语言显示中文），也可在设置里手动选

### 使用
1. 在 [Releases](https://github.com/GGBondBlueWhale/roblox-anti-afk-macos/releases/latest) 下载 `Roblox-AntiAFK.zip`，解压后双击 `Roblox-AntiAFK.command`。
2. 第一次使用时，按提示给「终端」开“辅助功能”权限：
   系统设置 → 隐私与安全性 → 辅助功能 → 打开「终端」。
3. 进入 Roblox 游戏，让面板窗口一直开着就行。

| 按键 | 作用 |
| --- | --- |
| `P` | 暂停 / 继续 |
| `T` | 立即给 Roblox 按一下（测试用） |
| `S` | 设置 |
| `H` | 说明书 |
| `Q` | 退出 |

### 打不开怎么办
- **提示“无法打开 / Apple 无法验证”**：系统设置 → 隐私与安全性 → 拉到最下面点“仍要打开”（旧版 macOS：右键文件 → 打开）。
- **提示“没有权限 / 访问权限不正确”**：在终端输入 `chmod +x ` 后把文件拖进终端，回车。

### 常见问题
- **怎么确认有效？** 按 `T`，切到 Roblox 看视角有没有动一下。
- **合上笔记本会怎样？** 会睡眠，挂机就断了。请插电并保持开盖。
- **会被封号吗？** 只模拟按键，但有的游戏规定不许挂机，风险自负。

---

## English

### What it does
- Roblox kicks you after 20 minutes without input.
- When Roblox has had no input for 15 minutes (configurable), this sends `→` `←` straight to the Roblox process. The camera nudges and turns back; your character doesn't move.
- **No window or desktop switching.** Roblox can be in the background or on another desktop.
- Stays out of the way while you're playing.
- Only simulates key presses. It doesn't touch game files or memory.

### Features
- Live panel: Roblox running? In a game? Disconnected, and why (e.g. code 267 kicked, 277 lost connection)?
- Idle bar, countdown to the next press, press count, activity log
- macOS notification on disconnect
- Keeps your Mac awake while running
- Built-in help (`H`) and settings (`S`)
- Chinese / English: follows your Mac's language by default (English Macs get English, other languages get Chinese), or pick one in Settings

### Usage
1. Download `Roblox-AntiAFK.zip` from [Releases](https://github.com/GGBondBlueWhale/roblox-anti-afk-macos/releases/latest), unzip it and double-click `Roblox-AntiAFK.command`.
2. On first run, allow Terminal under System Settings → Privacy & Security → Accessibility.
3. Join your Roblox game and leave the panel open.

Keys: `P` pause/resume · `T` test press · `S` settings · `H` help · `Q` quit

### If it won't open
- **"Apple could not verify…"**: System Settings → Privacy & Security → scroll down → **Open Anyway** (older macOS: right-click the file → Open).
- **"You do not have appropriate access privileges"**: type `chmod +x ` in Terminal, drag the file in, press Return.

### Requirements
macOS with the Roblox app. Uses built-in tools only (bash, JavaScript for Automation, `lsappinfo`, `caffeinate`). Nothing to install.

### How it works
- Key presses are posted to the Roblox process with `CGEventPostToPid`, so no window has to be in front.
- Idle time comes from the system's HID idle timer while Roblox is in front.
- Game status (joined / home screen / disconnected + reason) is read from Roblox's own log in `~/Library/Logs/Roblox`.
- Settings are stored in `~/Library/Application Support/Roblox-AntiAFK`.

### Disclaimer
Not affiliated with Roblox Corporation. Some games don't allow AFK tools. Use at your own risk.
