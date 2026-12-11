#!/bin/bash
# =============================================================================
#  Roblox Anti-AFK for macOS  ·  Roblox 防挂机
#  Version 1.0.0  ·  Made by GGBondBlueWhale  ·  https://github.com/GGBondBlueWhale/roblox-anti-afk-macos
#
#  Start: double-click this file.            启动：双击本文件。
#  Keys:  P pause · T test · S settings · H help · Q quit
#  按键： P 暂停 · T 测试 · S 设置 · H 说明书 · Q 退出
#
#  When Roblox has had no input for a while (15 min by default), this sends
#  → ← straight to the Roblox process, so Roblox's 20-minute idle kick never
#  fires. No window or desktop switching. It only simulates key presses: it
#  does not modify game files or read/write game memory.
#  Roblox 一段时间（默认 15 分钟）没收到操作时，直接给 Roblox 发送 → ←，
#  避免 20 分钟挂机被踢。不切换窗口和桌面；只模拟按键，不改游戏、不读写内存。
#
#  Requires only built-in macOS tools. Terminal needs Accessibility permission.
#  只用 macOS 自带工具。需要给「终端」开“辅助功能”权限。
# =============================================================================

VERSION="1.0.0"
AUTHOR="GGBondBlueWhale"
REPO="github.com/GGBondBlueWhale"
REPO_FULL="github.com/GGBondBlueWhale/roblox-anti-afk-macos"

ROBLOX_ID="com.roblox.RobloxPlayer"
ROBLOX_LOG_DIR="${AFK_LOG_DIR:-$HOME/Library/Logs/Roblox}"
CONF_DIR="${AFK_CONF_DIR:-$HOME/Library/Application Support/Roblox-AntiAFK}"
CONF_FILE="$CONF_DIR/settings.conf"
LOCK_FILE="$CONF_DIR/running.pid"
NAME_CACHE="$CONF_DIR/game-names"
KEYS=${NUDGE_KEYS:-"124 123"}          # macOS key codes: 124 = →, 123 = ←
GREP=/usr/bin/grep

# ----------------------------------------------------------------------------
#  Settings
# ----------------------------------------------------------------------------
LIMIT_MIN=15      # minutes without input before a key press (5/10/15/18)
KEEP_AWAKE=1      # keep the Mac and display awake while running
NOTIFY=1          # macOS notification when Roblox disconnects
SHOW_NAME=1       # look up the game's name on roblox.com
LANGUAGE=auto     # auto | zh | en   (auto = follow the system language)
UI_LANG=zh        # the language actually shown (worked out from LANGUAGE)

load_settings() {
  [ -f "$CONF_FILE" ] || return 0
  local k v
  while IFS='=' read -r k v; do
    case "$k" in
      LIMIT_MIN) case "$v" in 5|10|15|18) LIMIT_MIN=$v ;; esac ;;
      KEEP_AWAKE|NOTIFY|SHOW_NAME) case "$v" in 0|1) printf -v "$k" '%s' "$v" ;; esac ;;
      LANGUAGE) case "$v" in auto|zh|en) LANGUAGE=$v ;; esac ;;
    esac
  done < "$CONF_FILE"
}

save_settings() {
  mkdir -p "$CONF_DIR"
  printf 'LIMIT_MIN=%s\nKEEP_AWAKE=%s\nNOTIFY=%s\nSHOW_NAME=%s\nLANGUAGE=%s\n' \
    "$LIMIT_MIN" "$KEEP_AWAKE" "$NOTIFY" "$SHOW_NAME" "$LANGUAGE" > "$CONF_FILE"
}

update_limit() { LIMIT_SEC=${ROBLOX_IDLE_LIMIT:-$(( LIMIT_MIN * 60 ))}; }

# The Mac's primary language: English -> en, Chinese -> zh, anything else -> zh
detect_lang() {
  local first
  first=$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2p' | tr -d ' ",')
  case "$first" in en*) echo en ;; *) echo zh ;; esac
}

apply_lang() {
  if [ "$LANGUAGE" = auto ]; then UI_LANG=$SYS_LANG; else UI_LANG=$LANGUAGE; fi
  set_strings
}

lang_display() {  # what the Language setting shows
  local name="中文"
  [ "$UI_LANG" = en ] && name="English"
  if [ "$LANGUAGE" = auto ]; then printf "$S_LANG_AUTO" "$name"; else printf '%s' "$name"; fi
}

# ----------------------------------------------------------------------------
#  Text (中文 / English)
# ----------------------------------------------------------------------------
set_strings() {
  if [ "$UI_LANG" = en ]; then
    S_BANNER="ROBLOX ANTI-AFK  ·  for macOS                                   v$VERSION  "
    S_SUB="Stay in-game while AFK · Works in the background · No window switching"
    S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Anti-AFK"; S_SEC_LOG="Activity"
    S_LBL_APP="App       "; S_LBL_GAME="Game      "; S_LBL_STATUS="Status    "
    S_LBL_IDLE="Idle      "; S_LBL_NEXT="Next press"; S_LBL_PRESS="Presses   "
    S_LBL_AWAKE="Keep awake"
    S_APP_FRONT="Running · in front"
    S_APP_BACK="Running · in background (no window switching)"
    S_APP_NONE="Not running"
    S_G_CONN="%s · Connected"; S_G_JOIN="Joining %s…"
    S_G_HOME="On the Roblox home screen, not in a game"
    S_G_DISC="Disconnected: %s"; S_G_UNKNOWN="Unknown (no Roblox log found)"
    S_G_PLACE="Place %s"; S_G_GENERIC="the game"
    S_ST_OK="Working"; S_ST_PLAYING="You're playing — standing by"
    S_ST_PAUSED="Paused (press P to resume)"; S_ST_WAIT="Waiting for Roblox to open"
    S_ST_HOME="Not in a game — standing by"; S_ST_DISC="Disconnected — please rejoin the game"
    S_ST_NOPERM="No Accessibility permission — can't press keys"
    S_NEXT_FMT="in about %s"; S_PRESS_FMT="%s · last at %s"; S_PRESS_NONE="None yet"
    S_ON="On"; S_OFF="Off"; S_OFF_PAUSED="Off (paused)"
    S_L_START="Started — just leave this window open"
    S_L_FOUND="Roblox detected"; S_L_GONE="Roblox closed"
    S_L_NUDGE="No input for %s min — sent a key press"
    S_L_TEST="Test: sent → ← — check that Roblox's camera moved"
    S_L_PAUSE="Paused: no key presses, your Mac can sleep"; S_L_RESUME="Resumed"
    S_L_FAIL_PERM="Failed: Terminal has no Accessibility permission"
    S_L_FAIL_NONE="Roblox isn't running — nothing sent"
    S_L_JOINED="Joined: %s"; S_L_LEFT="Left the game"; S_L_DISC="Disconnected: %s"
    S_NOTIFY_DISC="Roblox disconnected: %s"; S_NOTIFY_ON="Disconnect alerts are on"
    S_R267="kicked (idle too long or by an admin)"
    S_R277="lost connection to the server"; S_R266="connection timed out"
    S_R279="failed to connect"; S_R273="your account joined from another device"
    S_R268="kicked for unexpected client behavior"; S_RUNK="unknown reason"
    S_CODE_FMT="%s (code %s)"; S_CODE_ONLY="error code %s"
    S_K_PAUSE="Pause"; S_K_RESUME="Resume"; S_K_TEST="Test"; S_K_SET="Settings"
    S_K_HELP="Help"; S_K_QUIT="Quit"; S_K_BACK="Back"; S_K_PAGE="Page"
    S_SET_TITLE="Settings"; S_SET_HINT="Press a number to change · saved automatically"
    S_SET_1="Press a key after idle  "; S_SET_1_HINT="(5/10/15/18 min · Roblox kicks at 20)"
    S_SET_2="Keep Mac awake          "; S_SET_3="Alert on disconnect     "
    S_SET_4="Show game name          "; S_SET_4_HINT="(looks it up on roblox.com)"
    S_SET_5="Language / 语言         "; S_LANG_AUTO="System (%s)"; S_SET_5_HINT="(press to cycle)"
    S_MIN_FMT="%s min"; S_SET_FILE="Settings are saved in: "
    S_HELP_FMT="Help  %s/3  ·  %s"
    S_H_T1="What it does · How to use"; S_H_T2="Reading the panel"; S_H_T3="FAQ"
    S_BYE="Anti-AFK stopped. You can close this window."
    S_RUNNING="Anti-AFK is already running in another window (PID %s)."
    S_RUNNING_2="Use that window. Press any key to close this one."
    S_PERM_TITLE="First run: Terminal needs Accessibility permission"
    S_PERM_1="This lets the tool send key presses to Roblox. Turn it on in:"
    S_PERM_PATH="System Settings > Privacy & Security > Accessibility > Terminal"
    S_PERM_2="The settings page has been opened for you. This screen continues by itself."
    S_PERM_3="(If Terminal isn't listed, click + and add it from Applications > Utilities.)"
  else
    S_BANNER="ROBLOX 防挂机  ·  Anti-AFK for macOS                            v$VERSION  "
    S_SUB="挂机不被踢 · 后台也能用 · 不切换窗口 · 只模拟按键"
    S_SEC_ROBLOX="Roblox 状态"; S_SEC_GUARD="挂机保护"; S_SEC_LOG="最近记录"
    S_LBL_APP="程序    "; S_LBL_GAME="游戏    "; S_LBL_STATUS="状态    "
    S_LBL_IDLE="空闲    "; S_LBL_NEXT="下次按键"; S_LBL_PRESS="已按键  "
    S_LBL_AWAKE="防睡眠  "
    S_APP_FRONT="已打开 · 在前台"
    S_APP_BACK="已打开 · 在后台（不会切换窗口）"
    S_APP_NONE="未打开"
    S_G_CONN="%s · 已连接"; S_G_JOIN="正在进入 %s…"
    S_G_HOME="在 Roblox 主页，还没进游戏"
    S_G_DISC="已断开：%s"; S_G_UNKNOWN="读不到游戏状态（找不到 Roblox 日志）"
    S_G_PLACE="游戏 ID %s"; S_G_GENERIC="游戏"
    S_ST_OK="正常工作中"; S_ST_PLAYING="你正在玩，暂不干预"
    S_ST_PAUSED="已暂停（按 P 继续）"; S_ST_WAIT="等待 Roblox 打开"
    S_ST_HOME="不在游戏中，暂不按键"; S_ST_DISC="已掉线，请重新进入游戏"
    S_ST_NOPERM="没有辅助功能权限，按不了键"
    S_NEXT_FMT="约 %s 后"; S_PRESS_FMT="%s 次 · 上次 %s"; S_PRESS_NONE="还没有"
    S_ON="开"; S_OFF="关"; S_OFF_PAUSED="关（暂停中）"
    S_L_START="已启动，让这个窗口一直开着就行"
    S_L_FOUND="检测到 Roblox"; S_L_GONE="Roblox 已关闭"
    S_L_NUDGE="Roblox %s 分钟没收到操作，已帮你轻按一下"
    S_L_TEST="测试：已发送 → ←，切到 Roblox 看视角有没有动一下"
    S_L_PAUSE="已暂停：不会自动按键，电脑可以正常睡眠"; S_L_RESUME="已继续"
    S_L_FAIL_PERM="发送失败：终端没有辅助功能权限"
    S_L_FAIL_NONE="Roblox 没打开，没有发送"
    S_L_JOINED="已进入游戏：%s"; S_L_LEFT="已离开游戏"; S_L_DISC="掉线了：%s"
    S_NOTIFY_DISC="Roblox 掉线了：%s"; S_NOTIFY_ON="掉线提醒已开启"
    S_R267="被游戏踢出（挂机太久或被管理员踢）"
    S_R277="网络断开，和服务器失去连接"; S_R266="连接超时"
    S_R279="连接失败"; S_R273="账号在别的地方进入了游戏"
    S_R268="因异常行为被踢出"; S_RUNK="原因未知"
    S_CODE_FMT="%s（代码 %s）"; S_CODE_ONLY="错误代码 %s"
    S_K_PAUSE="暂停"; S_K_RESUME="继续"; S_K_TEST="测试按键"; S_K_SET="设置"
    S_K_HELP="说明书"; S_K_QUIT="退出"; S_K_BACK="返回"; S_K_PAGE="翻页"
    S_SET_TITLE="设置"; S_SET_HINT="按数字键修改，自动保存"
    S_SET_1="多久没操作就自动按键  "; S_SET_1_HINT="（5/10/15/18 循环 · 20 分钟会被踢）"
    S_SET_2="防止电脑睡眠和熄屏    "; S_SET_3="掉线时弹通知提醒      "
    S_SET_4="显示游戏名称          "; S_SET_4_HINT="（联网向 Roblox 官网查询）"
    S_SET_5="语言 / Language       "; S_LANG_AUTO="跟随系统（%s）"; S_SET_5_HINT="（循环切换）"
    S_MIN_FMT="%s 分钟"; S_SET_FILE="设置保存在："
    S_HELP_FMT="说明书  %s/3  ·  %s"
    S_H_T1="它是做什么的 · 怎么用"; S_H_T2="看懂面板"; S_H_T3="常见问题"
    S_BYE="防挂机已停止，可以关掉这个窗口了。"
    S_RUNNING="防挂机已经在另一个窗口运行了（进程 %s）。"
    S_RUNNING_2="请用那个窗口。按任意键关闭这个窗口。"
    S_PERM_TITLE="第一次使用：需要给「终端」开“辅助功能”权限"
    S_PERM_1="用途：让本工具可以给 Roblox 发送按键。请打开："
    S_PERM_PATH="系统设置 > 隐私与安全性 > 辅助功能 > 打开「终端」"
    S_PERM_2="已经帮你打开了设置页面。开好后，这里会自动继续。"
    S_PERM_3="（如果列表里没有「终端」，点左下角 + 号，在“应用程序 > 实用工具”里添加。）"
  fi
}

help_page() {  # prints the lines of help page $1
  if [ "$UI_LANG" = en ]; then
    case "$1" in
      1)
        echo "${BOLD}What it does${C0}"
        echo "· Roblox kicks you after 20 minutes without keyboard or mouse input."
        echo "· When Roblox has had no input for 15 minutes (changeable in Settings),"
        echo "  this sends → ← to Roblox: the camera nudges and turns back."
        echo "  Your character doesn't walk, so it stays on the treadmill."
        echo "· Keys go straight to the Roblox app: no window or desktop switching."
        echo "  Typing or watching videos in other apps is not affected."
        echo "· While you are playing it stays out of the way."
        echo "· It only simulates key presses. No game files or memory are touched."
        echo ""
        echo "${BOLD}How to use${C0}"
        echo "· Open Roblox, join a game, and keep this window open. That's it."
        echo "· You can minimize this Terminal window. Roblox can be in the"
        echo "  background or on another desktop."
        echo "· On a laptop, stay plugged in with the lid open (closing it sleeps)."
        ;;
      2)
        echo "${BOLD}Roblox${C0}"
        echo "· App    Is Roblox running, and is it in front or in the background."
        echo "· Game   Connected = in a game · Home screen = not in a game ·"
        echo "         Disconnected = kicked or lost connection, with the reason."
        echo ""
        echo "${BOLD}Anti-AFK${C0}"
        echo "· ${GRN}●${C0} Green    Working, or you are playing (standing by)."
        echo "· ${YEL}●${C0} Yellow   Paused, waiting for Roblox, or not in a game."
        echo "· ${RED}●${C0} Red      Disconnected or no permission — needs you."
        echo "· Idle        How long Roblox has had no input. Full bar = key press."
        echo "· Next press  Time until the next automatic key press."
        echo "· Presses     How many times it pressed for you (about 1 per 15 min)."
        echo ""
        echo "${BOLD}Keys${C0}"
        echo "· P pause/resume   T press now   S settings   H help   Q quit"
        ;;
      3)
        echo "${BOLD}FAQ${C0}"
        echo "· Is it working? Press T, then look at Roblox: the camera should move."
        echo "  Or check that Presses goes up on schedule."
        echo "· \"No permission\"? System Settings > Privacy & Security >"
        echo "  Accessibility > turn on Terminal."
        echo "· Disconnected? The Game line shows why. Rejoin the game and this"
        echo "  tool carries on by itself. Turn on alerts to get a notification."
        echo "· Can Roblox be minimized? Not tested. Use another desktop instead."
        echo "· Can I get banned? It only simulates key presses, but some games"
        echo "  forbid AFK tools. Use at your own risk."
        echo "· What's left after quitting? Nothing. Your Mac sleeps normally again."
        echo "  Settings: ~/Library/Application Support/Roblox-AntiAFK"
        echo ""
        echo "${BOLD}Open source${C0}"
        echo "· $REPO_FULL"
        echo "  Stars, ideas and bug reports are welcome."
        ;;
    esac
  else
    case "$1" in
      1)
        echo "${BOLD}它是做什么的${C0}"
        echo "· Roblox 连续 20 分钟没收到键盘鼠标操作，就会把你踢出游戏。"
        echo "· 本工具在 Roblox 连续 15 分钟（可在设置里改）没收到操作时，"
        echo "  直接给 Roblox 发送一次 → ←：视角轻轻动一下又转回来，"
        echo "  人物不会走动，所以不会离开跑步机。"
        echo "· 按键直接发给 Roblox 程序：不切换窗口、不切换桌面，"
        echo "  你在别的程序里打字、看视频都不受影响。"
        echo "· 你在玩 Roblox 时它不干预，只在挂机时起作用。"
        echo "· 只模拟按键，不修改游戏文件，也不读写游戏内存。"
        echo ""
        echo "${BOLD}怎么用${C0}"
        echo "· 打开 Roblox 进入游戏，然后让这个窗口一直开着就行。"
        echo "· 这个终端窗口可以最小化；Roblox 可以放在后台或另一个桌面。"
        echo "· 笔记本请插电并保持开盖：合盖会睡眠，挂机就断了。"
        ;;
      2)
        echo "${BOLD}Roblox 状态${C0}"
        echo "· 程序   Roblox 有没有打开，在前台还是后台。"
        echo "· 游戏   已连接 = 在游戏里；在主页 = 还没进游戏；"
        echo "         已断开 = 掉线或被踢，会写出原因。"
        echo ""
        echo "${BOLD}挂机保护${C0}"
        echo "· ${GRN}●${C0} 绿色   正常工作中，或你正在玩（暂不干预）。"
        echo "· ${YEL}●${C0} 黄色   已暂停、等待 Roblox 打开、或不在游戏中。"
        echo "· ${RED}●${C0} 红色   掉线了或没有权限，需要你处理。"
        echo "· 空闲     Roblox 多久没收到操作了，进度条满了就自动按一下。"
        echo "· 下次按键 离下一次自动按键还有多久。"
        echo "· 已按键   一共帮你按了几次，挂机时大约每 15 分钟加 1。"
        echo ""
        echo "${BOLD}快捷键${C0}"
        echo "· P 暂停/继续   T 立即按一下   S 设置   H 说明书   Q 退出"
        ;;
      3)
        echo "${BOLD}常见问题${C0}"
        echo "· 怎么确认有效？按 T，再切到 Roblox 看视角有没有动一下；"
        echo "  或者看「已按键」次数有没有按时增加。"
        echo "· 提示没有权限？系统设置 > 隐私与安全性 > 辅助功能 > 打开「终端」。"
        echo "· 掉线了怎么办？看「游戏」一栏的原因，重新进入游戏就行，"
        echo "  本工具会自动继续。打开「掉线提醒」后会弹出通知。"
        echo "· Roblox 能最小化吗？没测试过，建议放到另一个桌面代替最小化。"
        echo "· 会被封号吗？只是模拟按键，但有的游戏规定不许挂机，风险自负。"
        echo "· 退出后会留下什么？不会留下后台程序，电脑恢复正常睡眠。"
        echo "  设置保存在：~/Library/Application Support/Roblox-AntiAFK"
        echo ""
        echo "${BOLD}开源${C0}"
        echo "· $REPO_FULL"
        echo "  欢迎 Star、提建议和反馈问题。"
        ;;
    esac
  fi
}

# ----------------------------------------------------------------------------
#  Colors and drawing helpers
# ----------------------------------------------------------------------------
C0=$'\033[0m'; BOLD=$'\033[1m'; DIM=$'\033[2m'
RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; MAG=$'\033[35m'; CYN=$'\033[36m'; GRY=$'\033[90m'
BANNER_C=$'\033[1;97;44m'
CHIP_C=$'\033[1;30;46m'
CHIP_Q=$'\033[1;97;41m'
EL=$'\033[K'

FRAME=""
out() { FRAME+="$1${EL}"$'\n'; }
chip() { printf '%s %s %s' "$CHIP_C" "$1" "$C0"; }
chipq() { printf '%s %s %s' "$CHIP_Q" "$1" "$C0"; }
banner() { out "${BANNER_C}  $S_BANNER${EL}${C0}"; }
section() { out "  ${CYN}${BOLD}▍$1${C0}"; }
row() { out "    ${GRY}$1${C0}  $2"; }
watermark() { out "  ${DIM}Made by${C0} ${MAG}${BOLD}$AUTHOR${C0}  ${DIM}·  $REPO  ·  v$VERSION${C0}"; }
dot() { printf '%s●%s' "$1" "$C0"; }
onoff() { if [ "$1" = 1 ]; then printf '%s● %s%s' "$GRN" "$S_ON" "$C0"; else printf '%s○ %s%s' "$GRY" "$S_OFF" "$C0"; fi; }

fmt_dur() {  # seconds -> "6 分 12 秒" / "6m 12s"
  local s=$1 m
  [ "$s" -lt 0 ] && s=0
  m=$(( s / 60 )); s=$(( s % 60 ))
  if [ "$UI_LANG" = en ]; then
    if [ "$m" -gt 0 ]; then echo "${m}m ${s}s"; else echo "${s}s"; fi
  else
    if [ "$m" -gt 0 ]; then echo "$m 分 $s 秒"; else echo "$s 秒"; fi
  fi
}

bar() {  # bar <value> <max> <width>
  local v=$1 m=$2 w=$3 f i s col
  [ "$m" -le 0 ] && m=1
  f=$(( v * w / m )); [ "$f" -gt "$w" ] && f=$w; [ "$f" -lt 0 ] && f=0
  col=$GRN; [ $(( v * 100 / m )) -ge 80 ] && col=$YEL
  s=$col
  for (( i = 0; i < f; i++ )); do s+="█"; done
  s+=$GRY
  for (( i = f; i < w; i++ )); do s+="░"; done
  printf '%s%s' "$s" "$C0"
}

clean_text() { printf '%s' "$1" | tr -d '\000-\037\177' | cut -c1-200; }

# ----------------------------------------------------------------------------
#  Sending keys straight to Roblox (JavaScript for Automation, built into macOS)
# ----------------------------------------------------------------------------
read -r -d '' SEND_KEYS_JS <<'EOF'
ObjC.import('CoreGraphics');
ObjC.import('ApplicationServices');
function run(argv) {
  if (argv.length && argv[0] === 'prompt') {
    return $.AXIsProcessTrustedWithOptions($({AXTrustedCheckOptionPrompt: true})) ? 'ok' : 'not-trusted';
  }
  if (!$.AXIsProcessTrusted()) return 'not-trusted';
  if (argv.length < 2) return 'ok';
  var pid = parseInt(argv[0], 10);
  for (var i = 1; i < argv.length; i++) {
    var code = parseInt(argv[i], 10);
    var down = $.CGEventCreateKeyboardEvent(null, code, true);
    var up = $.CGEventCreateKeyboardEvent(null, code, false);
    $.CGEventPostToPid(pid, down);
    delay(0.08);
    $.CGEventPostToPid(pid, up);
    delay(0.25);
  }
  return 'ok';
}
EOF

perm_check() { [ "$(osascript -l JavaScript -e "$SEND_KEYS_JS" 2>/dev/null)" = "ok" ]; }

roblox_pids() {
  local asn
  asn=$(lsappinfo find bundleID=$ROBLOX_ID)
  [ -z "$asn" ] && return 0
  lsappinfo info -only pid $asn 2>/dev/null | sed -n 's/.*pid = \([0-9][0-9]*\).*/\1/p'
}

roblox_in_front() {
  lsappinfo info -only bundleid "$(lsappinfo front)" 2>/dev/null | $GREP -q "$ROBLOX_ID"
}

user_idle() {  # seconds since the last keyboard/mouse input on this Mac
  ioreg -c IOHIDSystem -d 4 | awk '/HIDIdleTime/ {printf "%d", $NF/1000000000; exit}'
}

send_keys() {  # 0 = sent, 1 = no permission, 2 = Roblox not running
  local pids pid res
  pids=$(roblox_pids)
  [ -z "$pids" ] && return 2
  for pid in $pids; do
    res=$(osascript -l JavaScript -e "$SEND_KEYS_JS" "$pid" $KEYS 2>&1)
    [ "$res" = "ok" ] || return 1
  done
  return 0
}

notify() {
  [ "$NOTIFY" = 1 ] || return 0
  local msg title
  msg=$(clean_text "$1"); msg=${msg//\"/}; msg=${msg//\\/}
  title="Roblox Anti-AFK"
  osascript -e "display notification \"$msg\" with title \"$title\" sound name \"Glass\"" >/dev/null 2>&1 &
}

# ----------------------------------------------------------------------------
#  Keep-awake (caffeinate stops by itself when this script ends)
# ----------------------------------------------------------------------------
CAF_PID=""
keep_awake_on()  { [ -n "$CAF_PID" ] && return 0; caffeinate -dis -w $$ & CAF_PID=$!; }
keep_awake_off() { [ -z "$CAF_PID" ] && return 0; kill "$CAF_PID" 2>/dev/null; CAF_PID=""; }
apply_keep_awake() {
  if [ "$KEEP_AWAKE" = 1 ] && [ "$PAUSED" = 0 ]; then keep_awake_on; else keep_awake_off; fi
}

# ----------------------------------------------------------------------------
#  Game status from Roblox's own log (joined / home screen / disconnected)
# ----------------------------------------------------------------------------
GAME_STATE=unknown     # unknown | home | joining | connected | disconnected
PLACE_ID=""; DISC_CODE=""; LOG_FILE=""; LOG_OFFSET=0; LOG_LIVE=0; FETCHED_FOR=""
LOG_PATTERN='! Joining game|Connection accepted from|Disconnection Notification|Lost connection|setStage: \(stage:'
RE_PLACE='place ([0-9]+)'
RE_REASON='[Rr]eason:? *([0-9]+)'

reason_text() {
  local c=$1 t
  case "$c" in
    267) t=$S_R267 ;; 277) t=$S_R277 ;; 266) t=$S_R266 ;;
    279) t=$S_R279 ;; 273) t=$S_R273 ;; 268) t=$S_R268 ;;
    "")  printf '%s' "$S_RUNK"; return ;;
    *)   printf "$S_CODE_ONLY" "$c"; return ;;
  esac
  printf "$S_CODE_FMT" "$t" "$c"
}

game_label() {
  local n=""
  if [ "$SHOW_NAME" = 1 ] && [ -n "$PLACE_ID" ] && [ -s "$NAME_CACHE/$PLACE_ID" ]; then
    n=$(clean_text "$(cat "$NAME_CACHE/$PLACE_ID")")
  fi
  if [ -n "$n" ]; then printf '%s' "$n"
  elif [ -n "$PLACE_ID" ]; then printf "$S_G_PLACE" "$PLACE_ID"
  else printf '%s' "$S_G_GENERIC"; fi
}

set_game_state() {
  local new=$1 old=$GAME_STATE
  GAME_STATE=$new
  [ "$new" = "$old" ] && return 0
  [ "$new" = connected ] && roblox_last=$(date +%s)
  [ "$LOG_LIVE" = 1 ] || return 0
  case "$new" in
    connected) add_log "$GRN" "$(printf "$S_L_JOINED" "$(game_label)")" ;;
    home) case "$old" in connected|joining|disconnected) add_log "$GRY" "$S_L_LEFT" ;; esac ;;
    disconnected)
      add_log "$RED" "$(printf "$S_L_DISC" "$(reason_text "$DISC_CODE")")"
      notify "$(printf "$S_NOTIFY_DISC" "$(reason_text "$DISC_CODE")")"
      ;;
  esac
}

handle_log_line() {
  local line=$1
  case "$line" in
    *"! Joining game"*)
      [[ $line =~ $RE_PLACE ]] && PLACE_ID=${BASH_REMATCH[1]}
      set_game_state joining ;;
    *"Connection accepted from"*)
      DISC_CODE=""; set_game_state connected ;;
    *"Disconnection Notification"*|*"Lost connection"*)
      local code=""
      [[ $line =~ $RE_REASON ]] && code=${BASH_REMATCH[1]}
      # 285 = the player left on purpose; leaving is reported as "home" instead
      if [ "$code" != 285 ] && [ "$GAME_STATE" != home ]; then
        DISC_CODE=$code; set_game_state disconnected
      fi ;;
    *"setStage: (stage:UGCGame)"*)
      case "$GAME_STATE" in connected|disconnected) ;; *) set_game_state joining ;; esac ;;
    *"setStage: (stage:"*)
      set_game_state home ;;
  esac
}

scan_log() {
  local f size line
  f=$(ls -t "$ROBLOX_LOG_DIR"/*_Player_*_last.log 2>/dev/null | $GREP -v CrashHandler | head -1)
  if [ -z "$f" ]; then GAME_STATE=unknown; return 0; fi
  if [ "$f" != "$LOG_FILE" ]; then
    LOG_FILE=$f; LOG_OFFSET=0; PLACE_ID=""; DISC_CODE=""; GAME_STATE=home
  fi
  size=$(stat -f %z "$f" 2>/dev/null) || return 0
  [ "$size" -lt "$LOG_OFFSET" ] && LOG_OFFSET=0
  [ "$size" -eq "$LOG_OFFSET" ] && return 0
  while IFS= read -r line; do
    handle_log_line "$line"
  done < <(tail -c +$(( LOG_OFFSET + 1 )) "$f" | head -c $(( size - LOG_OFFSET )) | $GREP -a -E "$LOG_PATTERN")
  LOG_OFFSET=$size
}

fetch_game_name() {  # runs in the background; caches the name of place $1
  local place=$1 uni json name
  uni=$(curl -s -m 8 "https://apis.roblox.com/universes/v1/places/$place/universe" \
        | sed -n 's/.*"universeId":\([0-9][0-9]*\).*/\1/p')
  [ -z "$uni" ] && return 0
  json=$(curl -s -m 8 "https://games.roblox.com/v1/games?universeIds=$uni")
  name=$(osascript -l JavaScript \
         -e 'function run(a){ try { return JSON.parse(a[0]).data[0].name || "" } catch (e) { return "" } }' \
         "$json" 2>/dev/null)
  [ -n "$name" ] && printf '%s' "$name" > "$NAME_CACHE/$place"
}

maybe_fetch_name() {
  [ "$SHOW_NAME" = 1 ] && [ -n "$PLACE_ID" ] || return 0
  [ -s "$NAME_CACHE/$PLACE_ID" ] && return 0
  [ "$FETCHED_FOR" = "$PLACE_ID" ] && return 0
  FETCHED_FOR=$PLACE_ID
  mkdir -p "$NAME_CACHE"
  fetch_game_name "$PLACE_ID" >/dev/null 2>&1 &
}

# ----------------------------------------------------------------------------
#  Activity log shown in the panel
# ----------------------------------------------------------------------------
LOGS=()
add_log() {  # add_log <color> <text>
  LOGS[${#LOGS[@]}]="${GRY}$(date '+%H:%M:%S')${C0}  $1$(clean_text "$2")${C0}"
  while [ ${#LOGS[@]} -gt 5 ]; do LOGS=("${LOGS[@]:1}"); done
}

# ----------------------------------------------------------------------------
#  State
# ----------------------------------------------------------------------------
PAUSED=0; PERM_OK=1; NUDGES=0; LAST_NUDGE=""
APP_STATE=none; QUIET=0; roblox_last=$(date +%s); front_since=0
VIEW=${AFK_VIEW:-main}; HELP_PAGE=1

update_roblox() {
  local now=$1 idle last_input pids
  pids=$(roblox_pids)
  if [ -z "$pids" ]; then
    [ "$APP_STATE" != none ] && add_log "$GRY" "$S_L_GONE"
    APP_STATE=none; roblox_last=$now; front_since=0
  else
    [ "$APP_STATE" = none ] && add_log "$GRN" "$S_L_FOUND"
    if roblox_in_front; then
      APP_STATE=front
      [ "$front_since" = 0 ] && front_since=$now
      idle=$(user_idle); [ -z "$idle" ] && idle=0
      # While Roblox is in front, your keyboard/mouse input goes to Roblox
      last_input=$(( now - idle ))
      if [ "$last_input" -ge "$front_since" ] && [ "$last_input" -gt "$roblox_last" ]; then
        roblox_last=$last_input
      fi
    else
      APP_STATE=back; front_since=0
    fi
  fi
  QUIET=$(( now - roblox_last ))
}

can_nudge() {  # is automatic pressing active right now?
  [ "$PAUSED" = 0 ] && [ "$PERM_OK" = 1 ] && [ "$APP_STATE" != none ] || return 1
  case "$GAME_STATE" in home|disconnected) return 1 ;; esac
  return 0
}

do_nudge() {  # do_nudge auto|test
  local rc
  send_keys; rc=$?
  case $rc in
    0)
      NUDGES=$(( NUDGES + 1 )); LAST_NUDGE=$(date '+%H:%M:%S')
      if [ "$1" = test ]; then
        add_log "$CYN" "$S_L_TEST"
      else
        add_log "$GRN" "$(printf "$S_L_NUDGE" $(( QUIET / 60 )))"
      fi
      roblox_last=$(date +%s)
      ;;
    1) PERM_OK=0; add_log "$RED" "$S_L_FAIL_PERM" ;;
    2) add_log "$YEL" "$S_L_FAIL_NONE" ;;
  esac
  return $rc
}

auto_nudge() {
  local now=$1
  can_nudge || return 0
  [ "$QUIET" -ge "$LIMIT_SEC" ] || return 0
  if ! do_nudge auto; then
    roblox_last=$(( now - LIMIT_SEC + 30 ))     # retry in 30 seconds
  fi
  QUIET=$(( $(date +%s) - roblox_last ))
}

# ----------------------------------------------------------------------------
#  Views
# ----------------------------------------------------------------------------
draw_main() {
  local app game st idle next press awake i

  case "$APP_STATE" in
    front) app="$(dot "$GRN") $S_APP_FRONT" ;;
    back)  app="$(dot "$GRN") $S_APP_BACK" ;;
    *)     app="$(dot "$YEL") $S_APP_NONE" ;;
  esac

  if [ "$APP_STATE" = none ]; then
    game="${GRY}—${C0}"
  else
    case "$GAME_STATE" in
      connected)    game="$(dot "$GRN") $(printf "$S_G_CONN" "${BOLD}$(game_label)${C0}")" ;;
      joining)      game="$(dot "$YEL") $(printf "$S_G_JOIN" "$(game_label)")" ;;
      home)         game="$(dot "$YEL") $S_G_HOME" ;;
      disconnected) game="$(dot "$RED") ${RED}$(printf "$S_G_DISC" "$(reason_text "$DISC_CODE")")${C0}" ;;
      *)            game="$(dot "$GRY") $S_G_UNKNOWN" ;;
    esac
  fi

  if [ "$PERM_OK" != 1 ]; then st="$(dot "$RED") ${RED}${BOLD}$S_ST_NOPERM${C0}"
  elif [ "$PAUSED" = 1 ]; then st="$(dot "$YEL") ${YEL}${BOLD}$S_ST_PAUSED${C0}"
  elif [ "$APP_STATE" = none ]; then st="$(dot "$YEL") ${YEL}${BOLD}$S_ST_WAIT${C0}"
  elif [ "$GAME_STATE" = disconnected ]; then st="$(dot "$RED") ${RED}${BOLD}$S_ST_DISC${C0}"
  elif [ "$GAME_STATE" = home ]; then st="$(dot "$YEL") ${YEL}${BOLD}$S_ST_HOME${C0}"
  elif [ "$APP_STATE" = front ] && [ "$QUIET" -lt 60 ]; then st="$(dot "$GRN") ${GRN}${BOLD}$S_ST_PLAYING${C0}"
  else st="$(dot "$GRN") ${GRN}${BOLD}$S_ST_OK${C0}"; fi

  if can_nudge; then
    idle="$(bar "$QUIET" "$LIMIT_SEC" 24)  $(fmt_dur "$QUIET") / $(printf "$S_MIN_FMT" $(( LIMIT_SEC / 60 )))"
    next=$(printf "$S_NEXT_FMT" "$(fmt_dur $(( LIMIT_SEC - QUIET )))")
  else
    idle="${GRY}$(bar 0 1 24)  —${C0}"
    next="${GRY}—${C0}"
  fi

  if [ "$NUDGES" -gt 0 ]; then press=$(printf "$S_PRESS_FMT" "$NUDGES" "$LAST_NUDGE")
  else press="${GRY}$S_PRESS_NONE${C0}"; fi

  if [ "$PAUSED" = 1 ] && [ "$KEEP_AWAKE" = 1 ]; then awake="${GRY}○ $S_OFF_PAUSED${C0}"
  else awake=$(onoff "$KEEP_AWAKE"); fi

  FRAME=""
  banner
  out "  ${DIM}$S_SUB${C0}"
  out ""
  section "$S_SEC_ROBLOX"
  row "$S_LBL_APP" "$app"
  row "$S_LBL_GAME" "$game"
  out ""
  section "$S_SEC_GUARD"
  row "$S_LBL_STATUS" "$st"
  row "$S_LBL_IDLE" "$idle"
  row "$S_LBL_NEXT" "$next"
  row "$S_LBL_PRESS" "$press"
  row "$S_LBL_AWAKE" "$awake"
  out ""
  section "$S_SEC_LOG"
  for i in 0 1 2 3 4; do
    if [ -n "${LOGS[$i]}" ]; then out "    ${LOGS[$i]}"; else out ""; fi
  done
  out ""
  local pkey=$S_K_PAUSE; [ "$PAUSED" = 1 ] && pkey=$S_K_RESUME
  out "  $(chip P) $pkey   $(chip T) $S_K_TEST   $(chip S) $S_K_SET   $(chip H) $S_K_HELP   $(chipq Q) $S_K_QUIT"
  watermark
}

draw_settings() {
  FRAME=""
  banner
  out ""
  out "  ${CYN}${BOLD}▍$S_SET_TITLE${C0}   ${DIM}$S_SET_HINT${C0}"
  out ""
  out "   $(chip 1) $S_SET_1 ${BOLD}$(printf "$S_MIN_FMT" "$LIMIT_MIN")${C0}  ${DIM}$S_SET_1_HINT${C0}"
  out "   $(chip 2) $S_SET_2 $(onoff "$KEEP_AWAKE")"
  out "   $(chip 3) $S_SET_3 $(onoff "$NOTIFY")"
  out "   $(chip 4) $S_SET_4 $(onoff "$SHOW_NAME")  ${DIM}$S_SET_4_HINT${C0}"
  out "   $(chip 5) $S_SET_5 ${BOLD}$(lang_display)${C0}  ${DIM}$S_SET_5_HINT${C0}"
  out ""
  out "  ${DIM}$S_SET_FILE~/Library/Application Support/Roblox-AntiAFK${C0}"
  out ""
  out "  $(chip B) $S_K_BACK   $(chipq Q) $S_K_QUIT"
  out ""
  watermark
}

draw_help() {
  local title line
  case "$HELP_PAGE" in 1) title=$S_H_T1 ;; 2) title=$S_H_T2 ;; *) title=$S_H_T3 ;; esac
  FRAME=""
  banner
  out ""
  out "  ${CYN}${BOLD}▍$(printf "$S_HELP_FMT" "$HELP_PAGE" "$title")${C0}"
  out ""
  while IFS= read -r line; do out "    $line"; done < <(help_page "$HELP_PAGE")
  out ""
  out "  $(chip ←) $(chip →) $S_K_PAGE   $(chip B) $S_K_BACK   $(chipq Q) $S_K_QUIT"
  watermark
}

draw() {
  case "$VIEW" in
    settings) draw_settings ;;
    help) draw_help ;;
    *) draw_main ;;
  esac
  printf '\033[H%s\033[J' "$FRAME"
}

switch_view() { VIEW=$1; printf '\033[2J'; }

# ----------------------------------------------------------------------------
#  Keys
# ----------------------------------------------------------------------------
handle_key() {
  local k=$1 rest=""
  [ -z "$k" ] && return 0
  if [ "$k" = $'\033' ]; then           # Esc or an arrow key
    IFS= read -rsn2 -t 1 rest
    case "$rest" in "[C") k=RIGHT ;; "[D") k=LEFT ;; *) k=ESC ;; esac
  fi
  case "$k" in q|Q) cleanup ;; esac

  case "$VIEW" in
    main)
      case "$k" in
        p|P)
          if [ "$PAUSED" = 1 ]; then PAUSED=0; roblox_last=$(date +%s); add_log "$GRN" "$S_L_RESUME"
          else PAUSED=1; add_log "$YEL" "$S_L_PAUSE"; fi
          apply_keep_awake ;;
        t|T) do_nudge test ;;
        s|S) switch_view settings ;;
        h|H|'?') HELP_PAGE=1; switch_view help ;;
      esac ;;
    settings)
      case "$k" in
        1) case "$LIMIT_MIN" in 5) LIMIT_MIN=10 ;; 10) LIMIT_MIN=15 ;; 15) LIMIT_MIN=18 ;; *) LIMIT_MIN=5 ;; esac
           update_limit; save_settings ;;
        2) KEEP_AWAKE=$(( 1 - KEEP_AWAKE )); apply_keep_awake; save_settings ;;
        3) NOTIFY=$(( 1 - NOTIFY )); save_settings; [ "$NOTIFY" = 1 ] && notify "$S_NOTIFY_ON" ;;
        4) SHOW_NAME=$(( 1 - SHOW_NAME )); save_settings; maybe_fetch_name ;;
        5) case "$LANGUAGE" in auto) LANGUAGE=zh ;; zh) LANGUAGE=en ;; *) LANGUAGE=auto ;; esac
           apply_lang; save_settings; switch_view settings ;;
        b|B|s|S|ESC) switch_view main ;;
      esac ;;
    help)
      case "$k" in
        RIGHT|n|N|' ') [ "$HELP_PAGE" -lt 3 ] && HELP_PAGE=$(( HELP_PAGE + 1 )); switch_view help ;;
        LEFT) [ "$HELP_PAGE" -gt 1 ] && HELP_PAGE=$(( HELP_PAGE - 1 )); switch_view help ;;
        1|2|3) HELP_PAGE=$k; switch_view help ;;
        b|B|h|H|ESC) switch_view main ;;
      esac ;;
  esac
}

# ----------------------------------------------------------------------------
#  Start / stop
# ----------------------------------------------------------------------------
cleanup() {
  keep_awake_off
  [ "$(cat "$LOCK_FILE" 2>/dev/null)" = "$$" ] && rm -f "$LOCK_FILE"
  printf '%s\033[2J\033[H' "$C0"
  tput cnorm 2>/dev/null
  echo
  echo "  $S_BYE"
  echo "  ${DIM}Made by $AUTHOR · $REPO${C0}"
  echo
  exit 0
}

check_lock() {
  local other
  other=$(cat "$LOCK_FILE" 2>/dev/null)
  if [ -n "$other" ] && [ "$other" != "$$" ] && kill -0 "$other" 2>/dev/null \
     && ps -p "$other" -o command= 2>/dev/null | $GREP -q bash; then
    clear
    echo
    echo "  ${YEL}${BOLD}$(printf "$S_RUNNING" "$other")${C0}"
    echo "  $S_RUNNING_2"
    read -rsn1
    exit 0
  fi
  echo $$ > "$LOCK_FILE"
}

permission_screen() {
  local k
  FRAME=""
  banner
  out ""
  out "  ${YEL}${BOLD}$S_PERM_TITLE${C0}"
  out ""
  out "  $S_PERM_1"
  out ""
  out "     ${BOLD}$S_PERM_PATH${C0}"
  out ""
  out "  $S_PERM_2"
  out "  ${DIM}$S_PERM_3${C0}"
  out ""
  out "  $(chipq Q) $S_K_QUIT"
  out ""
  watermark
  printf '\033[2J\033[H%s' "$FRAME"
  osascript -l JavaScript -e "$SEND_KEYS_JS" prompt >/dev/null 2>&1
  open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" >/dev/null 2>&1
  while ! perm_check; do
    k=""; read -rsn1 -t 2 k
    case "$k" in q|Q) cleanup ;; esac
  done
  printf '\033[2J'
}

main() {
  local now key last_scan=0 last_perm cols lines

  mkdir -p "$CONF_DIR"
  load_settings
  SYS_LANG=$(detect_lang)
  apply_lang
  update_limit

  printf '\033]0;%s\007' "Roblox Anti-AFK · by $AUTHOR"
  cols=$(tput cols 2>/dev/null); lines=$(tput lines 2>/dev/null)
  if [ "${cols:-80}" -lt 84 ] || [ "${lines:-24}" -lt 26 ]; then
    printf '\033[8;26;86t'                        # ask Terminal for a bit more room
  fi

  check_lock
  trap cleanup INT TERM HUP
  tput civis 2>/dev/null
  printf '\033[2J'

  perm_check || permission_screen
  PERM_OK=1
  last_perm=$(date +%s)

  scan_log                                        # read the current game status first
  LOG_LIVE=1
  maybe_fetch_name
  apply_keep_awake
  add_log "$CYN" "$S_L_START"

  while true; do
    now=$(date +%s)
    update_roblox "$now"
    if [ $(( now - last_scan )) -ge 3 ]; then
      scan_log; maybe_fetch_name; last_scan=$now
    fi
    if [ $(( now - last_perm )) -ge 30 ]; then
      if perm_check; then PERM_OK=1; else PERM_OK=0; fi
      last_perm=$now
    fi
    auto_nudge "$now"
    draw
    key=""
    IFS= read -rsn1 -t 1 key
    handle_key "$key"
  done
}

main "$@"
