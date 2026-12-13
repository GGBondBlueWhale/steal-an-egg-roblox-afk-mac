#!/bin/bash
# =============================================================================
#  Roblox Anti-AFK for macOS  ·  Steal An Egg AFK for Mac  ·  Roblox 防挂机
#  Version 1.1.0  ·  Made by GGBondBlueWhale
#  https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac
#
#  Start: double-click this file.            启动：双击本文件。
#  Keys:  P pause · T test · S settings · L language · H help · Q quit
#
#  When Roblox has had no input for a while (about 15 min by default), this
#  taps ← → straight to the Roblox process, so Roblox's 20-minute idle kick
#  never fires. No window or desktop switching.
#  Human-like mode changes the wait, the number of taps and how long each tap
#  is held every time, always staying well inside the 20-minute limit.
#  It only simulates key presses: no game files, no game memory.
#  Works in any Roblox game. Made and tested with Steal An Egg.
#
#  Interface: English, 简体中文, 繁體中文, Español, Português, Français,
#  Deutsch, Русский, 日本語, 한국어, Bahasa Indonesia.
#
#  Requires only built-in macOS tools. Terminal needs Accessibility permission.
# =============================================================================

VERSION="1.2.0"
AUTHOR="GGBondBlueWhale"
REPO="github.com/GGBondBlueWhale"
REPO_FULL="github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac"

ROBLOX_ID="com.roblox.RobloxPlayer"
ROBLOX_LOG_DIR="${AFK_LOG_DIR:-$HOME/Library/Logs/Roblox}"
CONF_DIR="${AFK_CONF_DIR:-$HOME/Library/Application Support/Roblox-AntiAFK}"
CONF_FILE="$CONF_DIR/settings.conf"
STATS_FILE="$CONF_DIR/stats.conf"
LOCK_FILE="$CONF_DIR/running.pid"
NAME_CACHE="$CONF_DIR/game-names"
KEYS=${NUDGE_KEYS:-"124 123"}          # macOS key codes: 124 = →, 123 = ←
GREP=/usr/bin/grep

# Text is handled as UTF-8, so Chinese, Japanese and Korean text lines up
export LC_CTYPE=en_US.UTF-8
[ -n "$LC_ALL" ] && export LC_ALL=en_US.UTF-8

# ----------------------------------------------------------------------------
#  Settings
# ----------------------------------------------------------------------------
LIMIT_MIN=15      # about how many idle minutes before a key press (5/10/15/18)
HUMANIZE=1        # human-like: random timing, size and speed of every move
CAM_PCT=80        # how often (%) a move is a camera turn rather than quick ← → taps
KEEP_AWAKE=1      # keep the Mac and display awake while running
NOTIFY=1          # macOS notification when Roblox disconnects
SHOW_NAME=1       # look up the game's name on roblox.com
LANGUAGE=auto     # auto (follow the system) or one of LANG_CODES below
UI_LANG=zh        # the language actually shown (worked out from LANGUAGE)

LANG_CODES="en zh zh-Hant es pt fr de ru ja ko id"

load_settings() {
  [ -f "$CONF_FILE" ] || return 0
  local k v
  while IFS='=' read -r k v; do
    case "$k" in
      LIMIT_MIN) case "$v" in 5|10|15|18) LIMIT_MIN=$v ;; esac ;;
      HUMANIZE|KEEP_AWAKE|NOTIFY|SHOW_NAME) case "$v" in 0|1) printf -v "$k" '%s' "$v" ;; esac ;;
      CAM_PCT) case "$v" in 0|10|20|30|40|50|60|70|80|90|100) CAM_PCT=$v ;; esac ;;
      LANGUAGE) valid_lang "$v" && LANGUAGE=$v ;;
    esac
  done < "$CONF_FILE"
}

save_settings() {
  mkdir -p "$CONF_DIR"
  printf 'LIMIT_MIN=%s\nHUMANIZE=%s\nCAM_PCT=%s\nKEEP_AWAKE=%s\nNOTIFY=%s\nSHOW_NAME=%s\nLANGUAGE=%s\n' \
    "$LIMIT_MIN" "$HUMANIZE" "$CAM_PCT" "$KEEP_AWAKE" "$NOTIFY" "$SHOW_NAME" "$LANGUAGE" > "$CONF_FILE"
}

update_limit() { LIMIT_SEC=${ROBLOX_IDLE_LIMIT:-$(( LIMIT_MIN * 60 ))}; }

valid_lang() { case " auto $LANG_CODES " in *" $1 "*) [ -n "$1" ] ;; *) return 1 ;; esac; }

# The Mac's first language. Languages without a translation fall back to English.
detect_lang() {
  local first
  first=$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2p' | tr -d ' ",')
  case "$first" in
    en*) echo en ;;
    zh-Hant*|zh-TW*|zh-HK*|zh-MO*|yue*) echo zh-Hant ;;
    es*) echo es ;; pt*) echo pt ;; fr*) echo fr ;; de*) echo de ;;
    ru*) echo ru ;; ja*) echo ja ;; ko*) echo ko ;; id*) echo id ;;
    zh*) echo zh ;;
    *) echo en ;;
  esac
}

lang_name() {
  case "$1" in
    en) echo "English" ;; zh) echo "简体中文" ;; zh-Hant) echo "繁體中文" ;;
    es) echo "Español" ;; pt) echo "Português" ;; fr) echo "Français" ;;
    de) echo "Deutsch" ;; ru) echo "Русский" ;; ja) echo "日本語" ;;
    ko) echo "한국어" ;; id) echo "Bahasa Indonesia" ;; *) echo "$1" ;;
  esac
}

lang_display() {  # what the Language setting shows
  if [ "$LANGUAGE" = auto ]; then printf "$S_LANG_AUTO" "$(lang_name "$UI_LANG")"
  else lang_name "$LANGUAGE"; fi
}

apply_lang() {
  if [ "$LANGUAGE" = auto ]; then UI_LANG=$SYS_LANG; else UI_LANG=$LANGUAGE; fi
  lang_en                    # English first: anything a translation leaves out stays English
  case "$UI_LANG" in
    zh) lang_zh ;; zh-Hant) lang_zh_hant ;; es) lang_es ;; pt) lang_pt ;; fr) lang_fr ;;
    de) lang_de ;; ru) lang_ru ;; ja) lang_ja ;; ko) lang_ko ;; id) lang_id ;;
  esac
  # Line up the labels whatever their length
  max_width S_LBL_APP S_LBL_GAME S_LBL_STATUS S_LBL_IDLE S_LBL_NEXT S_LBL_PRESS S_LBL_RUN S_LBL_AWAKE
  pad_vars "$MW" S_LBL_APP S_LBL_GAME S_LBL_STATUS S_LBL_IDLE S_LBL_NEXT S_LBL_PRESS S_LBL_RUN S_LBL_AWAKE
  max_width S_SET_1 S_SET_2 S_SET_MIX S_SET_3 S_SET_4 S_SET_5 S_SET_6
  pad_vars "$MW" S_SET_1 S_SET_2 S_SET_MIX S_SET_3 S_SET_4 S_SET_5 S_SET_6
  dwidth "$S_TITLE"; TITLE_W=$DW
}

# ----------------------------------------------------------------------------
#  Text. To add a language: copy lang_en and help_en, translate, and add the
#  code to LANG_CODES, detect_lang, lang_name, apply_lang and help_page.
# ----------------------------------------------------------------------------
lang_en() {
  S_TITLE="ROBLOX ANTI-AFK  ·  for macOS"
  S_SUB="Stay in-game while AFK · Works in the background · No window switching"
  S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Anti-AFK"; S_SEC_LOG="Activity"
  S_LBL_APP="App"; S_LBL_GAME="Game"; S_LBL_STATUS="Status"; S_LBL_IDLE="Idle"
  S_LBL_NEXT="Next press"; S_LBL_PRESS="Presses"; S_LBL_RUN="Running for"; S_LBL_AWAKE="Keep awake"
  S_APP_FRONT="Running · in front"
  S_APP_BACK="Running · in background (no window switching)"
  S_APP_NONE="Not running"
  S_G_CONN="%s · Connected"; S_G_CONN_FOR="%s · Connected for %s"; S_G_JOIN="Joining %s…"
  S_G_HOME="On the Roblox home screen, not in a game"
  S_G_DISC="Disconnected: %s"; S_G_UNKNOWN="Unknown (no Roblox log found)"
  S_G_PLACE="Place %s"; S_G_GENERIC="the game"
  S_ST_OK="Working"; S_ST_PLAYING="You're playing — standing by"
  S_ST_PAUSED="Paused (press P to resume)"; S_ST_WAIT="Waiting for Roblox to open"
  S_ST_HOME="Not in a game — standing by"; S_ST_DISC="Disconnected — please rejoin the game"
  S_ST_NOPERM="No Accessibility permission — can't press keys"
  S_NEXT_FMT="in about %s"; S_PRESS_FMT="%s · last at %s"; S_PRESS_NONE="None yet"
  S_RUN_BEST="%s · record %s"; S_RUN_NEW="%s · new record!"
  S_ON="On"; S_OFF="Off"; S_OFF_PAUSED="Off (paused)"
  S_D_HM="%sh %sm"; S_D_MS="%sm %ss"; S_D_S="%ss"; S_DEC="."
  S_L_START="Started — just leave this window open"
  S_L_FOUND="Roblox detected"; S_L_GONE="Roblox closed"
  S_L_NUDGE="No input for %s — pressed %s"
  S_L_TEST="Test: pressed %s — check that Roblox's camera moved"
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
  S_K_LANG="Language"; S_K_HELP="Help"; S_K_QUIT="Quit"; S_K_BACK="Back"
  S_K_PAGE="Page"; S_K_MOVE="Move"; S_K_PICK="Choose"
  S_SET_TITLE="Settings"; S_SET_HINT="Press a number to change · saved automatically"
  S_SET_1="Press a key after idle"; S_SET_1_HINT="(5/10/15/18 min · Roblox kicks at 20)"
  S_SET_2="Human-like"; S_SET_2_HINT="(random %s–%s min; turns and taps vary too)"
  S_SET_2_OFF="(always exactly %s min, no randomness)"
  S_SET_3="Keep Mac awake"; S_SET_4="Alert on disconnect"
  S_SET_5="Show game name"; S_SET_5_HINT="(looks it up on roblox.com)"
  S_SET_6="Language"; S_SET_6_HINT="(press 7 or L to choose)"; S_LANG_AUTO="System (%s)"
  S_SET_MIX="Motion"; S_SET_MIX_HINT="(3 to cycle · ← → by 10%)"
  S_MIX_FMT="camera turns %s%% · taps %s%%"; S_MIX_CAM="camera turns only"; S_MIX_TAP="← → taps only"
  S_PRESS_KIND="(camera %s · taps %s)"; S_ST_CAM="Turning the camera…"; S_ST_TAP="Tapping ← →…"
  S_L_SWEEP="No input for %s — turned the camera %s"
  S_L_TEST_CAM="Test: turned the camera %s — check Roblox"
  S_L_EARLY="Roblox was already in the background — moved once now to be safe %s"
  S_MIN_FMT="%s min"; S_SET_FILE="Settings are saved in: "
  S_LANG_TITLE="Language"; S_LANG_HINT="↑ ↓ to move · Return to choose"
  S_HELP_FMT="Help  %s/3  ·  %s"
  S_H_T1="What it does · How to use"; S_H_T2="Reading the panel"; S_H_T3="FAQ"
  S_BYE="Anti-AFK stopped. You can close this window."
  S_BYE_RUN="Ran for %s · %s key presses"
  S_RUNNING="Anti-AFK is already running in another window (PID %s)."
  S_RUNNING_2="Use that window. Press any key to close this one."
  S_PERM_TITLE="First run: Terminal needs Accessibility permission"
  S_PERM_1="This lets the tool send key presses to Roblox. Turn it on in:"
  S_PERM_PATH="System Settings > Privacy & Security > Accessibility > Terminal"
  S_PERM_2="The settings page has been opened for you. This screen continues by itself."
  S_PERM_3="(If Terminal isn't listed, click + and add it from Applications > Utilities.)"
}

lang_zh() {
  S_TITLE="ROBLOX 防挂机  ·  Anti-AFK for macOS"
  S_SUB="挂机不被踢 · 后台也能用 · 不切换窗口 · 仿真转视角"
  S_SEC_ROBLOX="Roblox 状态"; S_SEC_GUARD="挂机保护"; S_SEC_LOG="最近记录"
  S_LBL_APP="程序"; S_LBL_GAME="游戏"; S_LBL_STATUS="状态"; S_LBL_IDLE="空闲"
  S_LBL_NEXT="下次按键"; S_LBL_PRESS="已按键"; S_LBL_RUN="已运行"; S_LBL_AWAKE="防睡眠"
  S_APP_FRONT="已打开 · 在前台"
  S_APP_BACK="已打开 · 在后台（不会切换窗口）"
  S_APP_NONE="未打开"
  S_G_CONN="%s · 已连接"; S_G_CONN_FOR="%s · 已连接 %s"; S_G_JOIN="正在进入 %s…"
  S_G_HOME="在 Roblox 主页，还没进游戏"
  S_G_DISC="已断开：%s"; S_G_UNKNOWN="读不到游戏状态（找不到 Roblox 日志）"
  S_G_PLACE="游戏 ID %s"; S_G_GENERIC="游戏"
  S_ST_OK="正常工作中"; S_ST_PLAYING="你正在玩，暂不干预"
  S_ST_PAUSED="已暂停（按 P 继续）"; S_ST_WAIT="等待 Roblox 打开"
  S_ST_HOME="不在游戏中，暂不按键"; S_ST_DISC="已掉线，请重新进入游戏"
  S_ST_NOPERM="没有辅助功能权限，按不了键"
  S_NEXT_FMT="约 %s 后"; S_PRESS_FMT="%s 次 · 上次 %s"; S_PRESS_NONE="还没有"
  S_RUN_BEST="%s · 最长纪录 %s"; S_RUN_NEW="%s · 新纪录！"
  S_ON="开"; S_OFF="关"; S_OFF_PAUSED="关（暂停中）"
  S_D_HM="%s 小时 %s 分"; S_D_MS="%s 分 %s 秒"; S_D_S="%s 秒"
  S_L_START="已启动，让这个窗口一直开着就行"
  S_L_FOUND="检测到 Roblox"; S_L_GONE="Roblox 已关闭"
  S_L_NUDGE="Roblox %s 没收到操作，已轻按 %s"
  S_L_TEST="测试：已轻按 %s，切到 Roblox 看视角有没有动"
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
  S_K_LANG="语言/Language"; S_K_HELP="说明书"; S_K_QUIT="退出"; S_K_BACK="返回"
  S_K_PAGE="翻页"; S_K_MOVE="选择"; S_K_PICK="确认"
  S_SET_TITLE="设置"; S_SET_HINT="按数字键修改，自动保存"
  S_SET_1="多久没操作就自动按键"; S_SET_1_HINT="（5/10/15/18 循环 · 20 分钟会被踢）"
  S_SET_2="仿真操作"; S_SET_2_HINT="（%s–%s 分钟随机，转动和按键也随机）"
  S_SET_2_OFF="（固定 %s 分钟一次，不随机）"
  S_SET_3="防止电脑睡眠和熄屏"; S_SET_4="掉线时弹通知提醒"
  S_SET_5="显示游戏名称"; S_SET_5_HINT="（联网向 Roblox 官网查询）"
  S_SET_6="语言 / Language"; S_SET_6_HINT="（按 7 或 L 选择）"; S_LANG_AUTO="跟随系统（%s）"
  S_SET_MIX="动作方式"; S_SET_MIX_HINT="（按 3 切换 · ← → 每次调 10%）"
  S_MIX_FMT="转视角 %s%% · 轻按 %s%%"; S_MIX_CAM="只转视角"; S_MIX_TAP="只轻按 ← →"
  S_PRESS_KIND="（转视角 %s · 轻按 %s）"; S_ST_CAM="正在转动视角…"; S_ST_TAP="正在轻按 ← →…"
  S_L_SWEEP="Roblox %s 没收到操作，已转动视角 %s"
  S_L_TEST_CAM="测试：已转动视角 %s，切到 Roblox 看看"
  S_L_EARLY="Roblox 已在后台，不知道空闲了多久，先操作一次以防万一 %s"
  S_MIN_FMT="%s 分钟"; S_SET_FILE="设置保存在："
  S_LANG_TITLE="语言 / Language"; S_LANG_HINT="上下方向键选择，回车确认"
  S_HELP_FMT="说明书  %s/3  ·  %s"
  S_H_T1="它是做什么的 · 怎么用"; S_H_T2="看懂面板"; S_H_T3="常见问题"
  S_BYE="防挂机已停止，可以关掉这个窗口了。"
  S_BYE_RUN="本次运行 %s · 帮你按了 %s 次"
  S_RUNNING="防挂机已经在另一个窗口运行了（进程 %s）。"
  S_RUNNING_2="请用那个窗口。按任意键关闭这个窗口。"
  S_PERM_TITLE="第一次使用：需要给「终端」开“辅助功能”权限"
  S_PERM_1="用途：让本工具可以给 Roblox 发送按键。请打开："
  S_PERM_PATH="系统设置 > 隐私与安全性 > 辅助功能 > 打开「终端」"
  S_PERM_2="已经帮你打开了设置页面。开好后，这里会自动继续。"
  S_PERM_3="（如果列表里没有「终端」，点左下角 + 号，在“应用程序 > 实用工具”里添加。）"
}

lang_zh_hant() {
  S_TITLE="ROBLOX 防掛機  ·  Anti-AFK for macOS"
  S_SUB="掛機不被踢 · 背景也能用 · 不切換視窗 · 模擬真人轉視角"
  S_SEC_ROBLOX="Roblox 狀態"; S_SEC_GUARD="掛機保護"; S_SEC_LOG="最近紀錄"
  S_LBL_APP="程式"; S_LBL_GAME="遊戲"; S_LBL_STATUS="狀態"; S_LBL_IDLE="閒置"
  S_LBL_NEXT="下次按鍵"; S_LBL_PRESS="已按鍵"; S_LBL_RUN="已執行"; S_LBL_AWAKE="防睡眠"
  S_APP_FRONT="已開啟 · 在前景"
  S_APP_BACK="已開啟 · 在背景（不會切換視窗）"
  S_APP_NONE="未開啟"
  S_G_CONN="%s · 已連線"; S_G_CONN_FOR="%s · 已連線 %s"; S_G_JOIN="正在進入 %s…"
  S_G_HOME="在 Roblox 首頁，還沒進遊戲"
  S_G_DISC="已中斷：%s"; S_G_UNKNOWN="讀不到遊戲狀態（找不到 Roblox 記錄檔）"
  S_G_PLACE="遊戲 ID %s"; S_G_GENERIC="遊戲"
  S_ST_OK="正常運作中"; S_ST_PLAYING="你正在玩，暫不干預"
  S_ST_PAUSED="已暫停（按 P 繼續）"; S_ST_WAIT="等待 Roblox 開啟"
  S_ST_HOME="不在遊戲中，暫不按鍵"; S_ST_DISC="已斷線，請重新進入遊戲"
  S_ST_NOPERM="沒有「輔助使用」權限，無法按鍵"
  S_NEXT_FMT="約 %s 後"; S_PRESS_FMT="%s 次 · 上次 %s"; S_PRESS_NONE="還沒有"
  S_RUN_BEST="%s · 最長紀錄 %s"; S_RUN_NEW="%s · 新紀錄！"
  S_ON="開"; S_OFF="關"; S_OFF_PAUSED="關（暫停中）"
  S_D_HM="%s 小時 %s 分"; S_D_MS="%s 分 %s 秒"; S_D_S="%s 秒"
  S_L_START="已啟動，讓這個視窗一直開著就好"
  S_L_FOUND="偵測到 Roblox"; S_L_GONE="Roblox 已關閉"
  S_L_NUDGE="Roblox %s 沒收到操作，已輕按 %s"
  S_L_TEST="測試：已輕按 %s，切到 Roblox 看視角有沒有動"
  S_L_PAUSE="已暫停：不會自動按鍵，電腦可以正常睡眠"; S_L_RESUME="已繼續"
  S_L_FAIL_PERM="傳送失敗：終端機沒有「輔助使用」權限"
  S_L_FAIL_NONE="Roblox 沒開啟，沒有傳送"
  S_L_JOINED="已進入遊戲：%s"; S_L_LEFT="已離開遊戲"; S_L_DISC="斷線了：%s"
  S_NOTIFY_DISC="Roblox 斷線了：%s"; S_NOTIFY_ON="斷線提醒已開啟"
  S_R267="被遊戲踢出（掛機太久或被管理員踢）"
  S_R277="網路中斷，與伺服器失去連線"; S_R266="連線逾時"
  S_R279="連線失敗"; S_R273="帳號在別的裝置進入了遊戲"
  S_R268="因異常行為被踢出"; S_RUNK="原因不明"
  S_CODE_FMT="%s（代碼 %s）"; S_CODE_ONLY="錯誤代碼 %s"
  S_K_PAUSE="暫停"; S_K_RESUME="繼續"; S_K_TEST="測試按鍵"; S_K_SET="設定"
  S_K_LANG="語言/Language"; S_K_HELP="說明書"; S_K_QUIT="結束"; S_K_BACK="返回"
  S_K_PAGE="翻頁"; S_K_MOVE="選擇"; S_K_PICK="確認"
  S_SET_TITLE="設定"; S_SET_HINT="按數字鍵修改，自動儲存"
  S_SET_1="多久沒操作就自動按鍵"; S_SET_1_HINT="（5/10/15/18 循環 · 20 分鐘會被踢）"
  S_SET_2="模擬真人操作"; S_SET_2_HINT="（%s–%s 分鐘隨機，轉動和按鍵也隨機）"
  S_SET_2_OFF="（固定每 %s 分鐘一次，不隨機）"
  S_SET_3="防止電腦睡眠和關閉螢幕"; S_SET_4="斷線時跳出通知"
  S_SET_5="顯示遊戲名稱"; S_SET_5_HINT="（連網向 Roblox 官網查詢）"
  S_SET_6="語言 / Language"; S_SET_6_HINT="（按 7 或 L 選擇）"; S_LANG_AUTO="跟隨系統（%s）"
  S_SET_MIX="動作方式"; S_SET_MIX_HINT="（按 3 切換 · ← → 每次調 10%）"
  S_MIX_FMT="轉視角 %s%% · 輕按 %s%%"; S_MIX_CAM="只轉視角"; S_MIX_TAP="只輕按 ← →"
  S_PRESS_KIND="（轉視角 %s · 輕按 %s）"; S_ST_CAM="正在轉動視角…"; S_ST_TAP="正在輕按 ← →…"
  S_L_SWEEP="Roblox %s 沒收到操作，已轉動視角 %s"
  S_L_TEST_CAM="測試：已轉動視角 %s，切到 Roblox 看看"
  S_L_EARLY="Roblox 已在背景，不知道閒置了多久，先操作一次以防萬一 %s"
  S_MIN_FMT="%s 分鐘"; S_SET_FILE="設定儲存在："
  S_LANG_TITLE="語言 / Language"; S_LANG_HINT="上下方向鍵選擇，Return 確認"
  S_HELP_FMT="說明書  %s/3  ·  %s"
  S_H_T1="它是做什麼的 · 怎麼用"; S_H_T2="看懂面板"; S_H_T3="常見問題"
  S_BYE="防掛機已停止，可以關閉這個視窗了。"
  S_BYE_RUN="本次執行 %s · 幫你按了 %s 次"
  S_RUNNING="防掛機已經在另一個視窗執行中（程序 %s）。"
  S_RUNNING_2="請使用那個視窗。按任意鍵關閉這個視窗。"
  S_PERM_TITLE="第一次使用：需要給「終端機」開啟「輔助使用」權限"
  S_PERM_1="用途：讓本工具可以傳送按鍵給 Roblox。請開啟："
  S_PERM_PATH="系統設定 > 隱私權與安全性 > 輔助使用 > 開啟「終端機」"
  S_PERM_2="已經幫你打開設定頁面。開好後，這裡會自動繼續。"
  S_PERM_3="（如果列表裡沒有「終端機」，按左下角 + 號，從「應用程式 > 工具程式」加入。）"
}

lang_es() {
  S_TITLE="ROBLOX ANTI-AFK  ·  para macOS"
  S_SUB="Sigue en el juego estando AFK · En segundo plano · Sin cambiar de ventana"
  S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Anti-AFK"; S_SEC_LOG="Actividad"
  S_LBL_APP="App"; S_LBL_GAME="Juego"; S_LBL_STATUS="Estado"; S_LBL_IDLE="Inactivo"
  S_LBL_NEXT="Próxima tecla"; S_LBL_PRESS="Pulsaciones"; S_LBL_RUN="Tiempo activo"; S_LBL_AWAKE="Evitar reposo"
  S_APP_FRONT="Abierta · en primer plano"
  S_APP_BACK="Abierta · en segundo plano (sin cambiar de ventana)"
  S_APP_NONE="No está abierta"
  S_G_CONN="%s · Conectado"; S_G_CONN_FOR="%s · Conectado (%s)"; S_G_JOIN="Entrando a %s…"
  S_G_HOME="En la pantalla de inicio de Roblox, fuera de un juego"
  S_G_DISC="Desconectado: %s"; S_G_UNKNOWN="Desconocido (no se encontró el registro de Roblox)"
  S_G_PLACE="Lugar %s"; S_G_GENERIC="el juego"
  S_ST_OK="Funcionando"; S_ST_PLAYING="Estás jugando — en espera"
  S_ST_PAUSED="En pausa (pulsa P para seguir)"; S_ST_WAIT="Esperando a que se abra Roblox"
  S_ST_HOME="No estás en un juego — en espera"; S_ST_DISC="Desconectado — vuelve a entrar al juego"
  S_ST_NOPERM="Sin permiso de Accesibilidad — no puede pulsar teclas"
  S_NEXT_FMT="en unos %s"; S_PRESS_FMT="%s · última a las %s"; S_PRESS_NONE="Ninguna aún"
  S_RUN_BEST="%s · récord %s"; S_RUN_NEW="%s · ¡nuevo récord!"
  S_ON="Activado"; S_OFF="Desactivado"; S_OFF_PAUSED="Desactivado (en pausa)"
  S_D_HM="%s h %s min"; S_D_MS="%s min %s s"; S_D_S="%s s"
  S_L_START="Iniciado — deja esta ventana abierta"
  S_L_FOUND="Roblox detectado"; S_L_GONE="Roblox se cerró"
  S_L_NUDGE="Sin actividad durante %s — pulsé %s"
  S_L_TEST="Prueba: pulsé %s — mira si la cámara de Roblox se movió"
  S_L_PAUSE="En pausa: no pulsa teclas, el Mac puede reposar"; S_L_RESUME="Reanudado"
  S_L_FAIL_PERM="Error: Terminal no tiene permiso de Accesibilidad"
  S_L_FAIL_NONE="Roblox no está abierto — no se envió nada"
  S_L_JOINED="Entraste a: %s"; S_L_LEFT="Saliste del juego"; S_L_DISC="Desconectado: %s"
  S_NOTIFY_DISC="Roblox se desconectó: %s"; S_NOTIFY_ON="Avisos de desconexión activados"
  S_R267="expulsado (inactivo demasiado tiempo o por un admin)"
  S_R277="se perdió la conexión con el servidor"; S_R266="se agotó el tiempo de conexión"
  S_R279="no se pudo conectar"; S_R273="tu cuenta entró desde otro dispositivo"
  S_R268="expulsado por comportamiento inesperado del cliente"; S_RUNK="motivo desconocido"
  S_CODE_FMT="%s (código %s)"; S_CODE_ONLY="código de error %s"
  S_K_PAUSE="Pausa"; S_K_RESUME="Seguir"; S_K_TEST="Probar"; S_K_SET="Ajustes"
  S_K_LANG="Idioma/Language"; S_K_HELP="Ayuda"; S_K_QUIT="Salir"; S_K_BACK="Volver"
  S_K_PAGE="Página"; S_K_MOVE="Mover"; S_K_PICK="Elegir"
  S_SET_TITLE="Ajustes"; S_SET_HINT="Pulsa un número para cambiar · se guarda solo"
  S_SET_1="Pulsar tras inactividad de"; S_SET_1_HINT="(5/10/15/18 min · Roblox expulsa a los 20)"
  S_SET_2="Modo humano"; S_SET_2_HINT="(al azar %s–%s min; los gestos también)"
  S_SET_2_OFF="(siempre %s min exactos, sin azar)"
  S_SET_3="Mantener el Mac despierto"; S_SET_4="Avisar si se desconecta"
  S_SET_5="Mostrar nombre del juego"; S_SET_5_HINT="(lo consulta en roblox.com)"
  S_SET_6="Idioma / Language"; S_SET_6_HINT="(pulsa 7 o L para elegir)"; S_LANG_AUTO="Sistema (%s)"
  S_SET_MIX="Movimiento"; S_SET_MIX_HINT="(3 cambia · ← → de 10 en 10%)"
  S_MIX_FMT="cámara %s%% · toques %s%%"; S_MIX_CAM="solo girar la cámara"; S_MIX_TAP="solo toques ← →"
  S_PRESS_KIND="(cámara %s · toques %s)"; S_ST_CAM="Girando la cámara…"; S_ST_TAP="Pulsando ← →…"
  S_L_SWEEP="Sin actividad durante %s — giré la cámara %s"
  S_L_TEST_CAM="Prueba: giré la cámara %s — mira Roblox"
  S_L_EARLY="Roblox ya estaba en segundo plano — moví una vez por si acaso %s"
  S_MIN_FMT="%s min"; S_SET_FILE="Los ajustes se guardan en: "
  S_LANG_TITLE="Idioma / Language"; S_LANG_HINT="↑ ↓ para moverte · Intro para elegir"
  S_HELP_FMT="Ayuda  %s/3  ·  %s"
  S_H_T1="Qué hace · Cómo se usa"; S_H_T2="Cómo leer el panel"; S_H_T3="Preguntas frecuentes"
  S_BYE="Anti-AFK detenido. Ya puedes cerrar esta ventana."
  S_BYE_RUN="Funcionó %s · %s pulsaciones"
  S_RUNNING="Anti-AFK ya se está ejecutando en otra ventana (PID %s)."
  S_RUNNING_2="Usa esa ventana. Pulsa cualquier tecla para cerrar esta."
  S_PERM_TITLE="Primer uso: Terminal necesita permiso de Accesibilidad"
  S_PERM_1="Así la herramienta puede enviar teclas a Roblox. Actívalo en:"
  S_PERM_PATH="Ajustes del Sistema > Privacidad y seguridad > Accesibilidad > Terminal"
  S_PERM_2="Ya abrimos esa página. Esta pantalla seguirá sola cuando lo actives."
  S_PERM_3="(Si Terminal no aparece, pulsa + y añádelo desde Aplicaciones > Utilidades.)"
}

lang_pt() {
  S_TITLE="ROBLOX ANTI-AFK  ·  para macOS"
  S_SUB="Fique no jogo enquanto está AFK · Em segundo plano · Sem trocar de janela"
  S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Anti-AFK"; S_SEC_LOG="Atividade"
  S_LBL_APP="App"; S_LBL_GAME="Jogo"; S_LBL_STATUS="Status"; S_LBL_IDLE="Inativo"
  S_LBL_NEXT="Próxima tecla"; S_LBL_PRESS="Toques"; S_LBL_RUN="Em execução"; S_LBL_AWAKE="Evitar repouso"
  S_APP_FRONT="Aberto · em primeiro plano"
  S_APP_BACK="Aberto · em segundo plano (sem trocar de janela)"
  S_APP_NONE="Não está aberto"
  S_G_CONN="%s · Conectado"; S_G_CONN_FOR="%s · Conectado (%s)"; S_G_JOIN="Entrando em %s…"
  S_G_HOME="Na tela inicial do Roblox, fora de um jogo"
  S_G_DISC="Desconectado: %s"; S_G_UNKNOWN="Desconhecido (log do Roblox não encontrado)"
  S_G_PLACE="Place %s"; S_G_GENERIC="o jogo"
  S_ST_OK="Funcionando"; S_ST_PLAYING="Você está jogando — aguardando"
  S_ST_PAUSED="Pausado (aperte P para continuar)"; S_ST_WAIT="Esperando o Roblox abrir"
  S_ST_HOME="Fora de um jogo — aguardando"; S_ST_DISC="Desconectado — entre no jogo de novo"
  S_ST_NOPERM="Sem permissão de Acessibilidade — não consegue apertar teclas"
  S_NEXT_FMT="em cerca de %s"; S_PRESS_FMT="%s · último às %s"; S_PRESS_NONE="Nenhum ainda"
  S_RUN_BEST="%s · recorde %s"; S_RUN_NEW="%s · novo recorde!"
  S_ON="Ligado"; S_OFF="Desligado"; S_OFF_PAUSED="Desligado (pausado)"
  S_D_HM="%s h %s min"; S_D_MS="%s min %s s"; S_D_S="%s s"; S_DEC=","
  S_L_START="Iniciado — deixe esta janela aberta"
  S_L_FOUND="Roblox detectado"; S_L_GONE="O Roblox foi fechado"
  S_L_NUDGE="Sem atividade por %s — apertei %s"
  S_L_TEST="Teste: apertei %s — veja se a câmera do Roblox mexeu"
  S_L_PAUSE="Pausado: sem teclas, o Mac pode dormir"; S_L_RESUME="Continuando"
  S_L_FAIL_PERM="Falhou: o Terminal não tem permissão de Acessibilidade"
  S_L_FAIL_NONE="O Roblox não está aberto — nada enviado"
  S_L_JOINED="Entrou em: %s"; S_L_LEFT="Saiu do jogo"; S_L_DISC="Desconectado: %s"
  S_NOTIFY_DISC="O Roblox desconectou: %s"; S_NOTIFY_ON="Alertas de desconexão ativados"
  S_R267="expulso (inativo por muito tempo ou por um admin)"
  S_R277="perdeu a conexão com o servidor"; S_R266="a conexão expirou"
  S_R279="falha ao conectar"; S_R273="sua conta entrou em outro dispositivo"
  S_R268="expulso por comportamento inesperado do cliente"; S_RUNK="motivo desconhecido"
  S_CODE_FMT="%s (código %s)"; S_CODE_ONLY="código de erro %s"
  S_K_PAUSE="Pausar"; S_K_RESUME="Continuar"; S_K_TEST="Testar"; S_K_SET="Ajustes"
  S_K_LANG="Idioma/Language"; S_K_HELP="Ajuda"; S_K_QUIT="Sair"; S_K_BACK="Voltar"
  S_K_PAGE="Página"; S_K_MOVE="Mover"; S_K_PICK="Escolher"
  S_SET_TITLE="Ajustes"; S_SET_HINT="Aperte um número para mudar · salvo automaticamente"
  S_SET_1="Apertar após inatividade de"; S_SET_1_HINT="(5/10/15/18 min · o Roblox expulsa aos 20)"
  S_SET_2="Modo humano"; S_SET_2_HINT="(aleatório %s–%s min; os gestos também)"
  S_SET_2_OFF="(sempre %s min exatos, sem acaso)"
  S_SET_3="Manter o Mac acordado"; S_SET_4="Avisar ao desconectar"
  S_SET_5="Mostrar nome do jogo"; S_SET_5_HINT="(consulta no roblox.com)"
  S_SET_6="Idioma / Language"; S_SET_6_HINT="(aperte 7 ou L para escolher)"; S_LANG_AUTO="Sistema (%s)"
  S_SET_MIX="Movimento"; S_SET_MIX_HINT="(3 troca · ← → de 10 em 10%)"
  S_MIX_FMT="câmera %s%% · toques %s%%"; S_MIX_CAM="só girar a câmera"; S_MIX_TAP="só toques ← →"
  S_PRESS_KIND="(câmera %s · toques %s)"; S_ST_CAM="Girando a câmera…"; S_ST_TAP="Apertando ← →…"
  S_L_SWEEP="Sem atividade por %s — girei a câmera %s"
  S_L_TEST_CAM="Teste: girei a câmera %s — veja o Roblox"
  S_L_EARLY="O Roblox já estava em segundo plano — mexi uma vez por garantia %s"
  S_MIN_FMT="%s min"; S_SET_FILE="Ajustes salvos em: "
  S_LANG_TITLE="Idioma / Language"; S_LANG_HINT="↑ ↓ para mover · Enter para escolher"
  S_HELP_FMT="Ajuda  %s/3  ·  %s"
  S_H_T1="O que faz · Como usar"; S_H_T2="Entendendo o painel"; S_H_T3="Perguntas frequentes"
  S_BYE="Anti-AFK parado. Pode fechar esta janela."
  S_BYE_RUN="Rodou por %s · %s toques"
  S_RUNNING="O Anti-AFK já está rodando em outra janela (PID %s)."
  S_RUNNING_2="Use aquela janela. Aperte qualquer tecla para fechar esta."
  S_PERM_TITLE="Primeiro uso: o Terminal precisa de permissão de Acessibilidade"
  S_PERM_1="Assim a ferramenta pode enviar teclas ao Roblox. Ative em:"
  S_PERM_PATH="Ajustes do Sistema > Privacidade e Segurança > Acessibilidade > Terminal"
  S_PERM_2="Essa página já foi aberta. Esta tela continua sozinha quando você ativar."
  S_PERM_3="(Se o Terminal não estiver na lista, clique em + e adicione de Aplicativos > Utilitários.)"
}

lang_fr() {
  S_TITLE="ROBLOX ANTI-AFK  ·  pour macOS"
  S_SUB="Restez en jeu pendant l'AFK · En arrière-plan · Sans changer de fenêtre"
  S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Anti-AFK"; S_SEC_LOG="Activité"
  S_LBL_APP="App"; S_LBL_GAME="Jeu"; S_LBL_STATUS="État"; S_LBL_IDLE="Inactif"
  S_LBL_NEXT="Prochain appui"; S_LBL_PRESS="Appuis"; S_LBL_RUN="En marche"; S_LBL_AWAKE="Anti-veille"
  S_APP_FRONT="Ouverte · au premier plan"
  S_APP_BACK="Ouverte · en arrière-plan (sans changer de fenêtre)"
  S_APP_NONE="Pas ouverte"
  S_G_CONN="%s · Connecté"; S_G_CONN_FOR="%s · Connecté depuis %s"; S_G_JOIN="Connexion à %s…"
  S_G_HOME="Sur l'accueil de Roblox, pas dans un jeu"
  S_G_DISC="Déconnecté : %s"; S_G_UNKNOWN="Inconnu (journal Roblox introuvable)"
  S_G_PLACE="Place %s"; S_G_GENERIC="le jeu"
  S_ST_OK="En marche"; S_ST_PLAYING="Vous jouez — en attente"
  S_ST_PAUSED="En pause (P pour reprendre)"; S_ST_WAIT="En attente de l'ouverture de Roblox"
  S_ST_HOME="Pas dans un jeu — en attente"; S_ST_DISC="Déconnecté — rejoignez le jeu"
  S_ST_NOPERM="Pas d'autorisation Accessibilité — impossible d'appuyer"
  S_NEXT_FMT="dans environ %s"; S_PRESS_FMT="%s · dernier à %s"; S_PRESS_NONE="Aucun pour l'instant"
  S_RUN_BEST="%s · record %s"; S_RUN_NEW="%s · nouveau record !"
  S_ON="Activé"; S_OFF="Désactivé"; S_OFF_PAUSED="Désactivé (en pause)"
  S_D_HM="%s h %s min"; S_D_MS="%s min %s s"; S_D_S="%s s"; S_DEC=","
  S_L_START="Démarré — laissez cette fenêtre ouverte"
  S_L_FOUND="Roblox détecté"; S_L_GONE="Roblox fermé"
  S_L_NUDGE="Aucune action depuis %s — appui %s"
  S_L_TEST="Test : appui %s — vérifiez que la caméra de Roblox a bougé"
  S_L_PAUSE="En pause : aucun appui, le Mac peut se mettre en veille"; S_L_RESUME="Reprise"
  S_L_FAIL_PERM="Échec : Terminal n'a pas l'autorisation Accessibilité"
  S_L_FAIL_NONE="Roblox n'est pas ouvert — rien envoyé"
  S_L_JOINED="Connecté à : %s"; S_L_LEFT="Jeu quitté"; S_L_DISC="Déconnecté : %s"
  S_NOTIFY_DISC="Roblox déconnecté : %s"; S_NOTIFY_ON="Alertes de déconnexion activées"
  S_R267="expulsé (inactif trop longtemps ou par un admin)"
  S_R277="connexion au serveur perdue"; S_R266="délai de connexion dépassé"
  S_R279="échec de la connexion"; S_R273="votre compte s'est connecté sur un autre appareil"
  S_R268="expulsé pour comportement inattendu du client"; S_RUNK="raison inconnue"
  S_CODE_FMT="%s (code %s)"; S_CODE_ONLY="code d'erreur %s"
  S_K_PAUSE="Pause"; S_K_RESUME="Reprendre"; S_K_TEST="Tester"; S_K_SET="Réglages"
  S_K_LANG="Langue/Language"; S_K_HELP="Aide"; S_K_QUIT="Quitter"; S_K_BACK="Retour"
  S_K_PAGE="Page"; S_K_MOVE="Déplacer"; S_K_PICK="Choisir"
  S_SET_TITLE="Réglages"; S_SET_HINT="Appuyez sur un chiffre pour changer · enregistré tout seul"
  S_SET_1="Appui après inactivité de"; S_SET_1_HINT="(5/10/15/18 min · Roblox expulse à 20)"
  S_SET_2="Mode humain"; S_SET_2_HINT="(au hasard %s–%s min ; gestes aussi)"
  S_SET_2_OFF="(toujours %s min pile, sans hasard)"
  S_SET_3="Empêcher la veille du Mac"; S_SET_4="Alerte en cas de déconnexion"
  S_SET_5="Afficher le nom du jeu"; S_SET_5_HINT="(recherché sur roblox.com)"
  S_SET_6="Langue / Language"; S_SET_6_HINT="(7 ou L pour choisir)"; S_LANG_AUTO="Système (%s)"
  S_SET_MIX="Mouvement"; S_SET_MIX_HINT="(3 ou ← → pour changer)"
  S_MIX_FMT="caméra %s %% · appuis %s %%"; S_MIX_CAM="caméra seulement"; S_MIX_TAP="appuis ← → seulement"
  S_PRESS_KIND="(caméra %s · appuis %s)"; S_ST_CAM="Rotation de la caméra…"; S_ST_TAP="Appuis ← →…"
  S_L_SWEEP="Aucune action depuis %s — caméra tournée %s"
  S_L_TEST_CAM="Test : caméra tournée %s — regardez Roblox"
  S_L_EARLY="Roblox déjà en arrière-plan : un mouvement par sécurité %s"
  S_MIN_FMT="%s min"; S_SET_FILE="Réglages enregistrés dans : "
  S_LANG_TITLE="Langue / Language"; S_LANG_HINT="↑ ↓ pour se déplacer · Entrée pour choisir"
  S_HELP_FMT="Aide  %s/3  ·  %s"
  S_H_T1="À quoi ça sert · Utilisation"; S_H_T2="Lire le panneau"; S_H_T3="FAQ"
  S_BYE="Anti-AFK arrêté. Vous pouvez fermer cette fenêtre."
  S_BYE_RUN="A tourné %s · %s appuis"
  S_RUNNING="Anti-AFK tourne déjà dans une autre fenêtre (PID %s)."
  S_RUNNING_2="Utilisez cette fenêtre-là. Appuyez sur une touche pour fermer celle-ci."
  S_PERM_TITLE="Premier lancement : Terminal a besoin de l'autorisation Accessibilité"
  S_PERM_1="Elle permet d'envoyer des touches à Roblox. Activez-la dans :"
  S_PERM_PATH="Réglages Système > Confidentialité et sécurité > Accessibilité > Terminal"
  S_PERM_2="La page a été ouverte pour vous. Cet écran continue tout seul ensuite."
  S_PERM_3="(Si Terminal n'est pas listé, cliquez sur + et ajoutez-le depuis Applications > Utilitaires.)"
}

lang_de() {
  S_TITLE="ROBLOX ANTI-AFK  ·  für macOS"
  S_SUB="Im Spiel bleiben, wenn du AFK bist · Im Hintergrund · Kein Fensterwechsel"
  S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Anti-AFK"; S_SEC_LOG="Verlauf"
  S_LBL_APP="App"; S_LBL_GAME="Spiel"; S_LBL_STATUS="Status"; S_LBL_IDLE="Inaktiv"
  S_LBL_NEXT="Nächste Taste"; S_LBL_PRESS="Tastendrücke"; S_LBL_RUN="Laufzeit"; S_LBL_AWAKE="Wach halten"
  S_APP_FRONT="Geöffnet · im Vordergrund"
  S_APP_BACK="Geöffnet · im Hintergrund (kein Fensterwechsel)"
  S_APP_NONE="Nicht geöffnet"
  S_G_CONN="%s · Verbunden"; S_G_CONN_FOR="%s · Verbunden seit %s"; S_G_JOIN="Betrete %s…"
  S_G_HOME="Auf dem Roblox-Startbildschirm, in keinem Spiel"
  S_G_DISC="Getrennt: %s"; S_G_UNKNOWN="Unbekannt (kein Roblox-Protokoll gefunden)"
  S_G_PLACE="Place %s"; S_G_GENERIC="das Spiel"
  S_ST_OK="Läuft"; S_ST_PLAYING="Du spielst — wartet ab"
  S_ST_PAUSED="Pausiert (P zum Fortsetzen)"; S_ST_WAIT="Wartet, bis Roblox geöffnet ist"
  S_ST_HOME="In keinem Spiel — wartet ab"; S_ST_DISC="Getrennt — bitte erneut beitreten"
  S_ST_NOPERM="Keine Bedienungshilfen-Berechtigung — kann keine Tasten drücken"
  S_NEXT_FMT="in etwa %s"; S_PRESS_FMT="%s · zuletzt um %s"; S_PRESS_NONE="Noch keine"
  S_RUN_BEST="%s · Rekord %s"; S_RUN_NEW="%s · neuer Rekord!"
  S_ON="An"; S_OFF="Aus"; S_OFF_PAUSED="Aus (pausiert)"
  S_D_HM="%s h %s min"; S_D_MS="%s min %s s"; S_D_S="%s s"; S_DEC=","
  S_L_START="Gestartet — lass dieses Fenster einfach offen"
  S_L_FOUND="Roblox erkannt"; S_L_GONE="Roblox beendet"
  S_L_NUDGE="%s keine Eingabe — %s gedrückt"
  S_L_TEST="Test: %s gedrückt — schau, ob sich die Roblox-Kamera bewegt hat"
  S_L_PAUSE="Pausiert: keine Tastendrücke, der Mac darf schlafen"; S_L_RESUME="Fortgesetzt"
  S_L_FAIL_PERM="Fehlgeschlagen: Terminal hat keine Bedienungshilfen-Berechtigung"
  S_L_FAIL_NONE="Roblox läuft nicht — nichts gesendet"
  S_L_JOINED="Im Spiel: %s"; S_L_LEFT="Spiel verlassen"; S_L_DISC="Getrennt: %s"
  S_NOTIFY_DISC="Roblox getrennt: %s"; S_NOTIFY_ON="Hinweise bei Verbindungsabbruch sind an"
  S_R267="gekickt (zu lange inaktiv oder von einem Admin)"
  S_R277="Verbindung zum Server verloren"; S_R266="Zeitüberschreitung der Verbindung"
  S_R279="Verbindung fehlgeschlagen"; S_R273="dein Konto ist auf einem anderen Gerät beigetreten"
  S_R268="wegen unerwarteten Client-Verhaltens gekickt"; S_RUNK="unbekannter Grund"
  S_CODE_FMT="%s (Code %s)"; S_CODE_ONLY="Fehlercode %s"
  S_K_PAUSE="Pause"; S_K_RESUME="Weiter"; S_K_TEST="Testen"; S_K_SET="Einstellungen"
  S_K_LANG="Sprache/Language"; S_K_HELP="Hilfe"; S_K_QUIT="Beenden"; S_K_BACK="Zurück"
  S_K_PAGE="Seite"; S_K_MOVE="Bewegen"; S_K_PICK="Auswählen"
  S_SET_TITLE="Einstellungen"; S_SET_HINT="Zahl drücken zum Ändern · wird automatisch gespeichert"
  S_SET_1="Drücken nach Inaktivität"; S_SET_1_HINT="(5/10/15/18 min · Roblox kickt nach 20)"
  S_SET_2="Menschlicher Modus"; S_SET_2_HINT="(zufällig %s–%s min; Drehen/Tippen auch)"
  S_SET_2_OFF="(immer genau %s min, ohne Zufall)"
  S_SET_3="Mac wach halten"; S_SET_4="Hinweis bei Verbindungsabbruch"
  S_SET_5="Spielname anzeigen"; S_SET_5_HINT="(fragt roblox.com ab)"
  S_SET_6="Sprache / Language"; S_SET_6_HINT="(7 oder L zum Auswählen)"; S_LANG_AUTO="System (%s)"
  S_SET_MIX="Bewegung"; S_SET_MIX_HINT="(3 oder ← → ändern)"
  S_MIX_FMT="Kamera %s %% · Tippen %s %%"; S_MIX_CAM="nur Kamera drehen"; S_MIX_TAP="nur ← → tippen"
  S_PRESS_KIND="(Kamera %s · Tippen %s)"; S_ST_CAM="Kamera dreht sich…"; S_ST_TAP="Tippe ← →…"
  S_L_SWEEP="%s keine Eingabe — Kamera gedreht %s"
  S_L_TEST_CAM="Test: Kamera gedreht %s — schau in Roblox"
  S_L_EARLY="Roblox lief schon im Hintergrund — zur Sicherheit einmal bewegt %s"
  S_MIN_FMT="%s min"; S_SET_FILE="Einstellungen gespeichert in: "
  S_LANG_TITLE="Sprache / Language"; S_LANG_HINT="↑ ↓ zum Bewegen · Return zum Auswählen"
  S_HELP_FMT="Hilfe  %s/3  ·  %s"
  S_H_T1="Was es macht · So geht's"; S_H_T2="Das Panel verstehen"; S_H_T3="Häufige Fragen"
  S_BYE="Anti-AFK beendet. Du kannst dieses Fenster schließen."
  S_BYE_RUN="Lief %s · %s Tastendrücke"
  S_RUNNING="Anti-AFK läuft bereits in einem anderen Fenster (PID %s)."
  S_RUNNING_2="Nutze dieses Fenster. Drücke eine Taste, um dieses hier zu schließen."
  S_PERM_TITLE="Erster Start: Terminal braucht die Bedienungshilfen-Berechtigung"
  S_PERM_1="Damit kann das Tool Tasten an Roblox senden. Schalte sie hier ein:"
  S_PERM_PATH="Systemeinstellungen > Datenschutz & Sicherheit > Bedienungshilfen > Terminal"
  S_PERM_2="Die Seite wurde schon geöffnet. Danach geht es hier von selbst weiter."
  S_PERM_3="(Fehlt Terminal in der Liste, klicke auf + und füge es aus Programme > Dienstprogramme hinzu.)"
}

lang_ru() {
  S_TITLE="ROBLOX ANTI-AFK  ·  для macOS"
  S_SUB="Остаётесь в игре в AFK · Работает в фоне · Без переключения окон"
  S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Анти-AFK"; S_SEC_LOG="Журнал"
  S_LBL_APP="Программа"; S_LBL_GAME="Игра"; S_LBL_STATUS="Статус"; S_LBL_IDLE="Простой"
  S_LBL_NEXT="След. нажатие"; S_LBL_PRESS="Нажатий"; S_LBL_RUN="Работает"; S_LBL_AWAKE="Без сна"
  S_APP_FRONT="Открыт · на переднем плане"
  S_APP_BACK="Открыт · в фоне (без переключения окон)"
  S_APP_NONE="Не открыт"
  S_G_CONN="%s · Подключено"; S_G_CONN_FOR="%s · Подключено (%s)"; S_G_JOIN="Вход: %s…"
  S_G_HOME="На главном экране Roblox, не в игре"
  S_G_DISC="Отключено: %s"; S_G_UNKNOWN="Неизвестно (журнал Roblox не найден)"
  S_G_PLACE="Место %s"; S_G_GENERIC="игра"
  S_ST_OK="Работает"; S_ST_PLAYING="Вы играете — ждём"
  S_ST_PAUSED="Пауза (P — продолжить)"; S_ST_WAIT="Ждём запуска Roblox"
  S_ST_HOME="Не в игре — ждём"; S_ST_DISC="Отключено — зайдите в игру снова"
  S_ST_NOPERM="Нет разрешения «Универсальный доступ» — нажимать нельзя"
  S_NEXT_FMT="примерно через %s"; S_PRESS_FMT="%s · последнее в %s"; S_PRESS_NONE="Пока нет"
  S_RUN_BEST="%s · рекорд %s"; S_RUN_NEW="%s · новый рекорд!"
  S_ON="Вкл"; S_OFF="Выкл"; S_OFF_PAUSED="Выкл (пауза)"
  S_D_HM="%s ч %s мин"; S_D_MS="%s мин %s с"; S_D_S="%s с"; S_DEC=","
  S_L_START="Запущено — просто оставьте это окно открытым"
  S_L_FOUND="Roblox найден"; S_L_GONE="Roblox закрыт"
  S_L_NUDGE="Нет действий %s — нажато %s"
  S_L_TEST="Тест: нажато %s — проверьте, сдвинулась ли камера"
  S_L_PAUSE="Пауза: нажатий нет, Mac может уснуть"; S_L_RESUME="Продолжено"
  S_L_FAIL_PERM="Ошибка: у Терминала нет разрешения «Универсальный доступ»"
  S_L_FAIL_NONE="Roblox не запущен — ничего не отправлено"
  S_L_JOINED="Вход в игру: %s"; S_L_LEFT="Вы вышли из игры"; S_L_DISC="Отключено: %s"
  S_NOTIFY_DISC="Roblox отключился: %s"; S_NOTIFY_ON="Уведомления об отключении включены"
  S_R267="выгнали (слишком долгий AFK или админ)"
  S_R277="потеряно соединение с сервером"; S_R266="истекло время ожидания соединения"
  S_R279="не удалось подключиться"; S_R273="в аккаунт вошли с другого устройства"
  S_R268="выгнали за необычное поведение клиента"; S_RUNK="причина неизвестна"
  S_CODE_FMT="%s (код %s)"; S_CODE_ONLY="код ошибки %s"
  S_K_PAUSE="Пауза"; S_K_RESUME="Продолжить"; S_K_TEST="Тест"; S_K_SET="Настройки"
  S_K_LANG="Язык/Language"; S_K_HELP="Справка"; S_K_QUIT="Выход"; S_K_BACK="Назад"
  S_K_PAGE="Страница"; S_K_MOVE="Выбор"; S_K_PICK="Подтвердить"
  S_SET_TITLE="Настройки"; S_SET_HINT="Нажмите цифру, чтобы изменить · сохраняется само"
  S_SET_1="Нажимать после простоя"; S_SET_1_HINT="(5/10/15/18 мин · Roblox выгоняет через 20)"
  S_SET_2="Как человек"; S_SET_2_HINT="(случайно %s–%s мин; повороты и нажатия тоже)"
  S_SET_2_OFF="(всегда ровно %s мин, без случайностей)"
  S_SET_3="Не давать Mac уснуть"; S_SET_4="Уведомлять об отключении"
  S_SET_5="Показывать название игры"; S_SET_5_HINT="(запрос на roblox.com)"
  S_SET_6="Язык / Language"; S_SET_6_HINT="(7 или L — выбрать)"; S_LANG_AUTO="Системный (%s)"
  S_SET_MIX="Действие"; S_SET_MIX_HINT="(3 — сменить · ← → шаг 10%)"
  S_MIX_FMT="камера %s%% · нажатия %s%%"; S_MIX_CAM="только поворот камеры"; S_MIX_TAP="только нажатия ← →"
  S_PRESS_KIND="(камера %s · нажатия %s)"; S_ST_CAM="Поворачиваю камеру…"; S_ST_TAP="Нажимаю ← →…"
  S_L_SWEEP="Нет действий %s — камера повёрнута %s"
  S_L_TEST_CAM="Тест: камера повёрнута %s — проверьте Roblox"
  S_L_EARLY="Roblox уже был в фоне — на всякий случай сразу одно действие %s"
  S_MIN_FMT="%s мин"; S_SET_FILE="Настройки хранятся в: "
  S_LANG_TITLE="Язык / Language"; S_LANG_HINT="↑ ↓ — выбор · Return — подтвердить"
  S_HELP_FMT="Справка  %s/3  ·  %s"
  S_H_T1="Что делает · Как пользоваться"; S_H_T2="Как читать панель"; S_H_T3="Вопросы и ответы"
  S_BYE="Анти-AFK остановлен. Окно можно закрыть."
  S_BYE_RUN="Работал %s · нажатий: %s"
  S_RUNNING="Анти-AFK уже запущен в другом окне (PID %s)."
  S_RUNNING_2="Используйте то окно. Нажмите любую клавишу, чтобы закрыть это."
  S_PERM_TITLE="Первый запуск: Терминалу нужно разрешение «Универсальный доступ»"
  S_PERM_1="Так программа сможет отправлять нажатия в Roblox. Включите здесь:"
  S_PERM_PATH="Системные настройки > Конфиденциальность и безопасность > Универсальный доступ > Терминал"
  S_PERM_2="Эта страница уже открыта. После включения всё продолжится само."
  S_PERM_3="(Если Терминала нет в списке, нажмите + и добавьте его из Программы > Утилиты.)"
}

lang_ja() {
  S_TITLE="ROBLOX 放置キック防止  ·  Anti-AFK for macOS"
  S_SUB="放置してもキックされない · バックグラウンドで動作 · ウインドウ切替なし"
  S_SEC_ROBLOX="Roblox の状態"; S_SEC_GUARD="放置対策"; S_SEC_LOG="最近の記録"
  S_LBL_APP="アプリ"; S_LBL_GAME="ゲーム"; S_LBL_STATUS="状態"; S_LBL_IDLE="放置時間"
  S_LBL_NEXT="次のキー"; S_LBL_PRESS="キー送信"; S_LBL_RUN="実行時間"; S_LBL_AWAKE="スリープ防止"
  S_APP_FRONT="起動中 · 最前面"
  S_APP_BACK="起動中 · バックグラウンド（ウインドウは切り替えません）"
  S_APP_NONE="起動していません"
  S_G_CONN="%s · 接続中"; S_G_CONN_FOR="%s · 接続中（%s）"; S_G_JOIN="%s に参加中…"
  S_G_HOME="Roblox のホーム画面（ゲーム外）"
  S_G_DISC="切断：%s"; S_G_UNKNOWN="不明（Roblox のログが見つかりません）"
  S_G_PLACE="プレイス %s"; S_G_GENERIC="ゲーム"
  S_ST_OK="動作中"; S_ST_PLAYING="プレイ中 — 待機しています"
  S_ST_PAUSED="一時停止中（P で再開）"; S_ST_WAIT="Roblox の起動を待っています"
  S_ST_HOME="ゲーム外 — 待機しています"; S_ST_DISC="切断されました — ゲームに入り直してください"
  S_ST_NOPERM="アクセシビリティの許可がないため、キーを送れません"
  S_NEXT_FMT="約 %s 後"; S_PRESS_FMT="%s 回 · 最後 %s"; S_PRESS_NONE="まだありません"
  S_RUN_BEST="%s · 最長記録 %s"; S_RUN_NEW="%s · 新記録！"
  S_ON="オン"; S_OFF="オフ"; S_OFF_PAUSED="オフ（一時停止中）"
  S_D_HM="%s時間%s分"; S_D_MS="%s分%s秒"; S_D_S="%s秒"
  S_L_START="起動しました。このウインドウを開いたままにしてください"
  S_L_FOUND="Roblox を検出しました"; S_L_GONE="Roblox が終了しました"
  S_L_NUDGE="%s 操作なし — %s を送信"
  S_L_TEST="テスト：%s を送信 — Roblox の視点が動いたか確認"
  S_L_PAUSE="一時停止：キーは送りません。Mac はスリープできます"; S_L_RESUME="再開しました"
  S_L_FAIL_PERM="失敗：ターミナルにアクセシビリティの許可がありません"
  S_L_FAIL_NONE="Roblox が起動していないため送信しませんでした"
  S_L_JOINED="参加しました：%s"; S_L_LEFT="ゲームを退出しました"; S_L_DISC="切断されました：%s"
  S_NOTIFY_DISC="Roblox が切断されました：%s"; S_NOTIFY_ON="切断通知はオンです"
  S_R267="キックされました（放置しすぎ、または管理者）"
  S_R277="サーバーとの接続が切れました"; S_R266="接続がタイムアウトしました"
  S_R279="接続に失敗しました"; S_R273="別のデバイスから同じアカウントで参加しました"
  S_R268="クライアントの異常な動作によりキックされました"; S_RUNK="原因不明"
  S_CODE_FMT="%s（コード %s）"; S_CODE_ONLY="エラーコード %s"
  S_K_PAUSE="一時停止"; S_K_RESUME="再開"; S_K_TEST="テスト"; S_K_SET="設定"
  S_K_LANG="言語/Language"; S_K_HELP="ヘルプ"; S_K_QUIT="終了"; S_K_BACK="戻る"
  S_K_PAGE="ページ"; S_K_MOVE="移動"; S_K_PICK="決定"
  S_SET_TITLE="設定"; S_SET_HINT="数字キーで変更 · 自動で保存されます"
  S_SET_1="キーを送るまでの放置時間"; S_SET_1_HINT="（5/10/15/18 分 · 20 分でキック）"
  S_SET_2="人間らしい操作"; S_SET_2_HINT="（%s–%s 分でランダム、回し方とキーもランダム）"
  S_SET_2_OFF="（常にちょうど %s 分、ランダムなし）"
  S_SET_3="Mac をスリープさせない"; S_SET_4="切断時に通知する"
  S_SET_5="ゲーム名を表示"; S_SET_5_HINT="（roblox.com で調べます）"
  S_SET_6="言語 / Language"; S_SET_6_HINT="（7 か L で選択）"; S_LANG_AUTO="システムに合わせる（%s）"
  S_SET_MIX="動作"; S_SET_MIX_HINT="（3 で切替 · ← → で 10% ずつ）"
  S_MIX_FMT="視点 %s%% · キー %s%%"; S_MIX_CAM="視点を回すだけ"; S_MIX_TAP="← → キーだけ"
  S_PRESS_KIND="（視点 %s · キー %s）"; S_ST_CAM="視点を回しています…"; S_ST_TAP="← → を押しています…"
  S_L_SWEEP="%s 操作なし — 視点を回転 %s"
  S_L_TEST_CAM="テスト：視点を回転 %s — Roblox を確認"
  S_L_EARLY="Roblox は既に背面にあったため、念のためすぐ 1 回動かしました %s"
  S_MIN_FMT="%s 分"; S_SET_FILE="設定の保存先："
  S_LANG_TITLE="言語 / Language"; S_LANG_HINT="↑ ↓ で移動 · Return で決定"
  S_HELP_FMT="ヘルプ  %s/3  ·  %s"
  S_H_T1="できること · 使い方"; S_H_T2="パネルの見方"; S_H_T3="よくある質問"
  S_BYE="Anti-AFK を停止しました。このウインドウは閉じて構いません。"
  S_BYE_RUN="実行時間 %s · キー送信 %s 回"
  S_RUNNING="Anti-AFK はすでに別のウインドウで動いています（PID %s）。"
  S_RUNNING_2="そちらを使ってください。何かキーを押すとこのウインドウを閉じます。"
  S_PERM_TITLE="初回のみ：ターミナルにアクセシビリティの許可が必要です"
  S_PERM_1="Roblox にキーを送るために使います。次の場所でオンにしてください："
  S_PERM_PATH="システム設定 > プライバシーとセキュリティ > アクセシビリティ > ターミナル"
  S_PERM_2="設定画面を開きました。オンにすると、この画面は自動で進みます。"
  S_PERM_3="（ターミナルがない場合は + を押して「アプリケーション > ユーティリティ」から追加。）"
}

lang_ko() {
  S_TITLE="ROBLOX 잠수 방지  ·  Anti-AFK for macOS"
  S_SUB="잠수해도 강퇴 안 됨 · 백그라운드 동작 · 창 전환 없음"
  S_SEC_ROBLOX="Roblox 상태"; S_SEC_GUARD="잠수 방지"; S_SEC_LOG="최근 기록"
  S_LBL_APP="앱"; S_LBL_GAME="게임"; S_LBL_STATUS="상태"; S_LBL_IDLE="대기 시간"
  S_LBL_NEXT="다음 입력"; S_LBL_PRESS="입력 횟수"; S_LBL_RUN="실행 시간"; S_LBL_AWAKE="잠자기 방지"
  S_APP_FRONT="실행 중 · 앞에 있음"
  S_APP_BACK="실행 중 · 백그라운드 (창 전환 안 함)"
  S_APP_NONE="실행 안 됨"
  S_G_CONN="%s · 접속 중"; S_G_CONN_FOR="%s · 접속 중 (%s)"; S_G_JOIN="%s 입장 중…"
  S_G_HOME="Roblox 홈 화면 (게임 밖)"
  S_G_DISC="연결 끊김: %s"; S_G_UNKNOWN="알 수 없음 (Roblox 로그를 찾을 수 없음)"
  S_G_PLACE="플레이스 %s"; S_G_GENERIC="게임"
  S_ST_OK="작동 중"; S_ST_PLAYING="플레이 중 — 대기"
  S_ST_PAUSED="일시 정지 (P로 다시 시작)"; S_ST_WAIT="Roblox 실행을 기다리는 중"
  S_ST_HOME="게임 밖 — 대기"; S_ST_DISC="연결 끊김 — 게임에 다시 들어가세요"
  S_ST_NOPERM="손쉬운 사용 권한이 없어 키를 보낼 수 없음"
  S_NEXT_FMT="약 %s 후"; S_PRESS_FMT="%s회 · 마지막 %s"; S_PRESS_NONE="아직 없음"
  S_RUN_BEST="%s · 최장 기록 %s"; S_RUN_NEW="%s · 새 기록!"
  S_ON="켬"; S_OFF="끔"; S_OFF_PAUSED="끔 (일시 정지)"
  S_D_HM="%s시간 %s분"; S_D_MS="%s분 %s초"; S_D_S="%s초"
  S_L_START="시작됨 — 이 창을 열어 두기만 하세요"
  S_L_FOUND="Roblox 감지됨"; S_L_GONE="Roblox 종료됨"
  S_L_NUDGE="%s 동안 입력 없음 — %s 입력함"
  S_L_TEST="테스트: %s 입력함 — Roblox 시점이 움직였는지 확인하세요"
  S_L_PAUSE="일시 정지: 키를 보내지 않으며 Mac이 잠자기할 수 있음"; S_L_RESUME="다시 시작됨"
  S_L_FAIL_PERM="실패: 터미널에 손쉬운 사용 권한이 없음"
  S_L_FAIL_NONE="Roblox가 실행 중이 아니라 보내지 않음"
  S_L_JOINED="입장: %s"; S_L_LEFT="게임에서 나감"; S_L_DISC="연결 끊김: %s"
  S_NOTIFY_DISC="Roblox 연결 끊김: %s"; S_NOTIFY_ON="연결 끊김 알림이 켜졌습니다"
  S_R267="강퇴됨 (너무 오래 잠수했거나 관리자)"
  S_R277="서버와 연결이 끊어짐"; S_R266="연결 시간 초과"
  S_R279="연결 실패"; S_R273="다른 기기에서 같은 계정으로 접속함"
  S_R268="비정상적인 클라이언트 동작으로 강퇴됨"; S_RUNK="원인 알 수 없음"
  S_CODE_FMT="%s (코드 %s)"; S_CODE_ONLY="오류 코드 %s"
  S_K_PAUSE="일시 정지"; S_K_RESUME="다시 시작"; S_K_TEST="테스트"; S_K_SET="설정"
  S_K_LANG="언어/Language"; S_K_HELP="도움말"; S_K_QUIT="종료"; S_K_BACK="뒤로"
  S_K_PAGE="페이지"; S_K_MOVE="이동"; S_K_PICK="선택"
  S_SET_TITLE="설정"; S_SET_HINT="숫자 키로 변경 · 자동 저장"
  S_SET_1="자동 입력까지 대기 시간"; S_SET_1_HINT="(5/10/15/18분 · 20분이면 강퇴)"
  S_SET_2="사람처럼 입력"; S_SET_2_HINT="(%s–%s분 사이 무작위, 회전과 키 입력도 무작위)"
  S_SET_2_OFF="(항상 정확히 %s분, 무작위 없음)"
  S_SET_3="Mac 잠자기 방지"; S_SET_4="연결 끊김 알림"
  S_SET_5="게임 이름 표시"; S_SET_5_HINT="(roblox.com에서 조회)"
  S_SET_6="언어 / Language"; S_SET_6_HINT="(7 또는 L로 선택)"; S_LANG_AUTO="시스템 설정 (%s)"
  S_SET_MIX="동작 방식"; S_SET_MIX_HINT="(3으로 변경 · ← → 10%씩)"
  S_MIX_FMT="시점 회전 %s%% · 키 %s%%"; S_MIX_CAM="시점 회전만"; S_MIX_TAP="← → 키만"
  S_PRESS_KIND="(시점 %s · 키 %s)"; S_ST_CAM="시점을 돌리는 중…"; S_ST_TAP="← → 누르는 중…"
  S_L_SWEEP="%s 동안 입력 없음 — 시점 회전 %s"
  S_L_TEST_CAM="테스트: 시점 회전 %s — Roblox를 확인하세요"
  S_L_EARLY="Roblox가 이미 뒤에 있어서 혹시 몰라 바로 한 번 움직였습니다 %s"
  S_MIN_FMT="%s분"; S_SET_FILE="설정 저장 위치: "
  S_LANG_TITLE="언어 / Language"; S_LANG_HINT="↑ ↓ 이동 · Return 선택"
  S_HELP_FMT="도움말  %s/3  ·  %s"
  S_H_T1="하는 일 · 사용법"; S_H_T2="패널 보는 법"; S_H_T3="자주 묻는 질문"
  S_BYE="Anti-AFK를 멈췄습니다. 이 창을 닫아도 됩니다."
  S_BYE_RUN="실행 시간 %s · 입력 %s회"
  S_RUNNING="Anti-AFK가 이미 다른 창에서 실행 중입니다 (PID %s)."
  S_RUNNING_2="그 창을 사용하세요. 아무 키나 누르면 이 창을 닫습니다."
  S_PERM_TITLE="처음 실행: 터미널에 손쉬운 사용 권한이 필요합니다"
  S_PERM_1="Roblox에 키를 보내는 데 필요합니다. 다음에서 켜세요:"
  S_PERM_PATH="시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용 > 터미널"
  S_PERM_2="설정 화면을 열어 두었습니다. 켜면 이 화면이 자동으로 계속됩니다."
  S_PERM_3="(목록에 터미널이 없으면 + 를 눌러 응용 프로그램 > 유틸리티에서 추가하세요.)"
}

lang_id() {
  S_TITLE="ROBLOX ANTI-AFK  ·  untuk macOS"
  S_SUB="Tetap di game saat AFK · Jalan di latar belakang · Tanpa pindah jendela"
  S_SEC_ROBLOX="Roblox"; S_SEC_GUARD="Anti-AFK"; S_SEC_LOG="Aktivitas"
  S_LBL_APP="Aplikasi"; S_LBL_GAME="Game"; S_LBL_STATUS="Status"; S_LBL_IDLE="Diam"
  S_LBL_NEXT="Tekan berikut"; S_LBL_PRESS="Jumlah tekan"; S_LBL_RUN="Sudah jalan"; S_LBL_AWAKE="Cegah tidur"
  S_APP_FRONT="Terbuka · di depan"
  S_APP_BACK="Terbuka · di latar belakang (tanpa pindah jendela)"
  S_APP_NONE="Tidak terbuka"
  S_G_CONN="%s · Terhubung"; S_G_CONN_FOR="%s · Terhubung (%s)"; S_G_JOIN="Masuk ke %s…"
  S_G_HOME="Di layar utama Roblox, belum masuk game"
  S_G_DISC="Terputus: %s"; S_G_UNKNOWN="Tidak diketahui (log Roblox tidak ditemukan)"
  S_G_PLACE="Place %s"; S_G_GENERIC="game"
  S_ST_OK="Berjalan"; S_ST_PLAYING="Kamu sedang main — menunggu"
  S_ST_PAUSED="Dijeda (tekan P untuk lanjut)"; S_ST_WAIT="Menunggu Roblox dibuka"
  S_ST_HOME="Tidak di dalam game — menunggu"; S_ST_DISC="Terputus — silakan masuk game lagi"
  S_ST_NOPERM="Tidak ada izin Aksesibilitas — tidak bisa menekan tombol"
  S_NEXT_FMT="sekitar %s lagi"; S_PRESS_FMT="%s · terakhir %s"; S_PRESS_NONE="Belum ada"
  S_RUN_BEST="%s · rekor %s"; S_RUN_NEW="%s · rekor baru!"
  S_ON="Nyala"; S_OFF="Mati"; S_OFF_PAUSED="Mati (dijeda)"
  S_D_HM="%s jam %s mnt"; S_D_MS="%s mnt %s dtk"; S_D_S="%s dtk"; S_DEC=","
  S_L_START="Dimulai — biarkan jendela ini tetap terbuka"
  S_L_FOUND="Roblox terdeteksi"; S_L_GONE="Roblox ditutup"
  S_L_NUDGE="Tidak ada input %s — menekan %s"
  S_L_TEST="Tes: menekan %s — cek apakah kamera Roblox bergerak"
  S_L_PAUSE="Dijeda: tidak menekan tombol, Mac boleh tidur"; S_L_RESUME="Dilanjutkan"
  S_L_FAIL_PERM="Gagal: Terminal tidak punya izin Aksesibilitas"
  S_L_FAIL_NONE="Roblox tidak terbuka — tidak ada yang dikirim"
  S_L_JOINED="Masuk game: %s"; S_L_LEFT="Keluar dari game"; S_L_DISC="Terputus: %s"
  S_NOTIFY_DISC="Roblox terputus: %s"; S_NOTIFY_ON="Notifikasi terputus aktif"
  S_R267="dikeluarkan (AFK terlalu lama atau oleh admin)"
  S_R277="koneksi ke server terputus"; S_R266="koneksi habis waktu"
  S_R279="gagal terhubung"; S_R273="akunmu masuk dari perangkat lain"
  S_R268="dikeluarkan karena perilaku klien tidak wajar"; S_RUNK="alasan tidak diketahui"
  S_CODE_FMT="%s (kode %s)"; S_CODE_ONLY="kode error %s"
  S_K_PAUSE="Jeda"; S_K_RESUME="Lanjut"; S_K_TEST="Tes"; S_K_SET="Pengaturan"
  S_K_LANG="Bahasa/Language"; S_K_HELP="Bantuan"; S_K_QUIT="Keluar"; S_K_BACK="Kembali"
  S_K_PAGE="Halaman"; S_K_MOVE="Pindah"; S_K_PICK="Pilih"
  S_SET_TITLE="Pengaturan"; S_SET_HINT="Tekan angka untuk mengubah · tersimpan otomatis"
  S_SET_1="Tekan tombol setelah diam"; S_SET_1_HINT="(5/10/15/18 mnt · Roblox mengeluarkan di 20)"
  S_SET_2="Mode manusia"; S_SET_2_HINT="(acak %s–%s mnt; putaran dan tekanan juga)"
  S_SET_2_OFF="(selalu tepat %s mnt, tanpa acak)"
  S_SET_3="Jaga Mac tetap menyala"; S_SET_4="Notifikasi saat terputus"
  S_SET_5="Tampilkan nama game"; S_SET_5_HINT="(dicek di roblox.com)"
  S_SET_6="Bahasa / Language"; S_SET_6_HINT="(tekan 7 atau L untuk memilih)"; S_LANG_AUTO="Sistem (%s)"
  S_SET_MIX="Gerakan"; S_SET_MIX_HINT="(3 untuk ganti · ← → per 10%)"
  S_MIX_FMT="putar kamera %s%% · tekan %s%%"; S_MIX_CAM="hanya putar kamera"; S_MIX_TAP="hanya tekan ← →"
  S_PRESS_KIND="(kamera %s · tekan %s)"; S_ST_CAM="Memutar kamera…"; S_ST_TAP="Menekan ← →…"
  S_L_SWEEP="Tidak ada input %s — kamera diputar %s"
  S_L_TEST_CAM="Tes: kamera diputar %s — cek Roblox"
  S_L_EARLY="Roblox sudah di latar belakang — digerakkan sekali agar aman %s"
  S_MIN_FMT="%s mnt"; S_SET_FILE="Pengaturan disimpan di: "
  S_LANG_TITLE="Bahasa / Language"; S_LANG_HINT="↑ ↓ untuk pindah · Enter untuk memilih"
  S_HELP_FMT="Bantuan  %s/3  ·  %s"
  S_H_T1="Fungsinya · Cara pakai"; S_H_T2="Membaca panel"; S_H_T3="Tanya jawab"
  S_BYE="Anti-AFK berhenti. Jendela ini boleh ditutup."
  S_BYE_RUN="Berjalan %s · %s kali tekan"
  S_RUNNING="Anti-AFK sudah berjalan di jendela lain (PID %s)."
  S_RUNNING_2="Pakai jendela itu. Tekan tombol apa saja untuk menutup jendela ini."
  S_PERM_TITLE="Pertama kali: Terminal perlu izin Aksesibilitas"
  S_PERM_1="Agar alat ini bisa mengirim tombol ke Roblox. Nyalakan di:"
  S_PERM_PATH="Pengaturan Sistem > Privasi & Keamanan > Aksesibilitas > Terminal"
  S_PERM_2="Halamannya sudah dibuka. Setelah dinyalakan, layar ini lanjut sendiri."
  S_PERM_3="(Kalau Terminal tidak ada di daftar, klik + lalu tambahkan dari Aplikasi > Utilitas.)"
}

# ----------------------------------------------------------------------------
#  Built-in help (3 pages per language)
# ----------------------------------------------------------------------------
help_page() {
  case "$UI_LANG" in
    zh) help_zh "$1" ;; zh-Hant) help_zh_hant "$1" ;; es) help_es "$1" ;; pt) help_pt "$1" ;;
    fr) help_fr "$1" ;; de) help_de "$1" ;; ru) help_ru "$1" ;; ja) help_ja "$1" ;;
    ko) help_ko "$1" ;; id) help_id "$1" ;; *) help_en "$1" ;;
  esac
}

help_en() {
  case "$1" in
    1)
      echo "${BOLD}What it does${C0}"
      echo "· Roblox kicks you after 20 minutes without keyboard or mouse input."
      echo "· When Roblox has had no input for about 15 minutes (see Settings),"
      echo "  this turns Roblox's camera to one side and back, or taps ← → a"
      echo "  few times. Your character doesn't walk, so it stays where it is."
      echo "· Motion (Settings): camera turns, taps, or a mix. Default: 80% turns."
      echo "· Human-like mode: the wait, how far and how fast the camera turns,"
      echo "  and the taps change every time, always well under 20 minutes."
      echo "· Keys go straight to the Roblox app: no window or desktop switching."
      echo "  Typing or watching videos in other apps is not affected."
      echo "· While you are playing it stays out of the way."
      echo "· It only simulates key presses. No game files or memory are touched."
      echo "· Works in any Roblox game."
      echo ""
      echo "${BOLD}How to use${C0}"
      echo "· Open Roblox, join a game and keep this window open. That's it."
      echo "· You can minimize this window. Roblox can be in the background or"
      echo "  on another desktop."
      echo "· On a laptop, stay plugged in with the lid open (closing it sleeps)."
      ;;
    2)
      echo "${BOLD}Roblox${C0}"
      echo "· App          Is Roblox running, in front or in the background."
      echo "· Game         Connected (and for how long) · Home screen = not in a"
      echo "               game · Disconnected = kicked or lost connection, and why."
      echo ""
      echo "${BOLD}Anti-AFK${C0}"
      echo "· ${GRN}●${C0} Green      Working, or you are playing (standing by)."
      echo "· ${YEL}●${C0} Yellow     Paused, waiting for Roblox, or not in a game."
      echo "· ${RED}●${C0} Red        Disconnected or no permission — needs you."
      echo "· Idle         How long Roblox has had no input. Full bar = key press."
      echo "· Next press   Time until the next automatic press. In human-like"
      echo "               mode it varies a little every time."
      echo "· Presses      How many times it acted for you: camera turns · taps."
      echo "· Running for  How long this window has been running, and your record."
      echo ""
      echo "${BOLD}Keys${C0}"
      echo "· P pause/resume  T press now  S settings  L language  H help  Q quit"
      ;;
    3)
      echo "${BOLD}FAQ${C0}"
      echo "· Is it working? Press T, then look at Roblox: the camera should move."
      echo "  Or check that Presses goes up on schedule."
      echo "· “No permission”? System Settings > Privacy & Security >"
      echo "  Accessibility > turn on Terminal."
      echo "· Disconnected? The Game line shows why. Rejoin the game and this"
      echo "  tool carries on by itself. Turn on alerts to get a notification."
      echo "· Why not the mouse? Roblox ignores mouse input from the background,"
      echo "  so camera turns use Roblox's own camera keys ← →."
      echo "· Can Roblox be minimized? Not tested. Use another desktop instead."
      echo "· Can I get banned? It only simulates key presses, but some games"
      echo "  forbid AFK tools. Use at your own risk."
      echo "· What's left after quitting? Nothing. Your Mac sleeps normally again."
      echo "  Settings: ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}Open source${C0}"
      echo "· $REPO_FULL"
      echo "  Stars, ideas, translations and bug reports are welcome."
      ;;
  esac
}

help_zh() {
  case "$1" in
    1)
      echo "${BOLD}它是做什么的${C0}"
      echo "· Roblox 连续 20 分钟没收到键盘鼠标操作，就会把你踢出游戏。"
      echo "· 本工具在 Roblox 大约 15 分钟（可在设置里改）没收到操作时，"
      echo "  直接帮 Roblox 转动视角（转向一边再转回来），或轻按几下 ← →。"
      echo "  人物不会走动，所以会留在原地。"
      echo "· 动作方式（设置里）：只转视角、只轻按，或按比例混合，默认转视角 80%。"
      echo "· 仿真操作：等待时间、视角转多远多快、按键次数和时长每次都随机，"
      echo "  更像真人，但始终远低于 20 分钟。"
      echo "· 按键直接发给 Roblox 程序：不切换窗口、不切换桌面，"
      echo "  你在别的程序里打字、看视频都不受影响。"
      echo "· 你在玩 Roblox 时它不干预，只在挂机时起作用。"
      echo "· 只模拟按键，不修改游戏文件，也不读写游戏内存。"
      echo "· 适用于所有 Roblox 游戏。"
      echo ""
      echo "${BOLD}怎么用${C0}"
      echo "· 打开 Roblox 进入游戏，然后让这个窗口一直开着就行。"
      echo "· 这个终端窗口可以最小化；Roblox 可以放在后台或另一个桌面。"
      echo "· 笔记本请插电并保持开盖：合盖会睡眠，挂机就断了。"
      ;;
    2)
      echo "${BOLD}Roblox 状态${C0}"
      echo "· 程序     Roblox 有没有打开，在前台还是后台。"
      echo "· 游戏     已连接（以及连了多久）；在主页 = 还没进游戏；"
      echo "           已断开 = 掉线或被踢，会写出原因。"
      echo ""
      echo "${BOLD}挂机保护${C0}"
      echo "· ${GRN}●${C0} 绿色   正常工作中，或你正在玩（暂不干预）。"
      echo "· ${YEL}●${C0} 黄色   已暂停、等待 Roblox 打开、或不在游戏中。"
      echo "· ${RED}●${C0} 红色   掉线了或没有权限，需要你处理。"
      echo "· 空闲     Roblox 多久没收到操作了，进度条满了就自动按一下。"
      echo "· 下次按键 离下一次自动按键还有多久；仿真模式下每次略有不同。"
      echo "· 已按键   一共帮你操作了几次（括号里是转视角和轻按各几次）。"
      echo "· 已运行   这个窗口连续运行了多久，以及你的最长纪录。"
      echo ""
      echo "${BOLD}快捷键${C0}"
      echo "· P 暂停/继续  T 立即按一下  S 设置  L 语言  H 说明书  Q 退出"
      ;;
    3)
      echo "${BOLD}常见问题${C0}"
      echo "· 怎么确认有效？按 T，再切到 Roblox 看视角有没有动一下；"
      echo "  或者看「已按键」次数有没有按时增加。"
      echo "· 提示没有权限？系统设置 > 隐私与安全性 > 辅助功能 > 打开「终端」。"
      echo "· 掉线了怎么办？看「游戏」一栏的原因，重新进入游戏就行，"
      echo "  本工具会自动继续。打开「掉线提醒」后会弹出通知。"
      echo "· 为什么不用鼠标转视角？Roblox 在后台时不接收鼠标操作，"
      echo "  所以转视角用的是 Roblox 自带的视角键 ← →。"
      echo "· Roblox 能最小化吗？没测试过，建议放到另一个桌面代替最小化。"
      echo "· 会被封号吗？只是模拟按键，但有的游戏规定不许挂机，风险自负。"
      echo "· 退出后会留下什么？不会留下后台程序，电脑恢复正常睡眠。"
      echo "  设置保存在：~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}开源${C0}"
      echo "· $REPO_FULL"
      echo "  欢迎 Star、提建议、帮忙翻译和反馈问题。"
      ;;
  esac
}

help_zh_hant() {
  case "$1" in
    1)
      echo "${BOLD}它是做什麼的${C0}"
      echo "· Roblox 連續 20 分鐘沒收到鍵盤滑鼠操作，就會把你踢出遊戲。"
      echo "· 本工具在 Roblox 大約 15 分鐘（可在設定裡改）沒收到操作時，"
      echo "  直接幫 Roblox 轉動視角（轉向一邊再轉回來），或輕按幾下 ← →。"
      echo "  角色不會走動，所以會待在原地。"
      echo "· 動作方式（設定裡）：只轉視角、只輕按，或按比例混合，預設轉視角 80%。"
      echo "· 模擬真人操作：等待時間、視角轉多遠多快、按鍵次數和長度每次都隨機，"
      echo "  更像真人，但始終遠低於 20 分鐘。"
      echo "· 按鍵直接傳給 Roblox 程式：不切換視窗、不切換桌面，"
      echo "  你在其他程式打字、看影片都不受影響。"
      echo "· 你在玩 Roblox 時它不干預，只在掛機時發揮作用。"
      echo "· 只模擬按鍵，不修改遊戲檔案，也不讀寫遊戲記憶體。"
      echo "· 適用於所有 Roblox 遊戲。"
      echo ""
      echo "${BOLD}怎麼用${C0}"
      echo "· 打開 Roblox 進入遊戲，然後讓這個視窗一直開著就好。"
      echo "· 這個終端機視窗可以縮到最小；Roblox 可以放在背景或另一個桌面。"
      echo "· 筆電請接上電源並保持開蓋：闔上會睡眠，掛機就中斷了。"
      ;;
    2)
      echo "${BOLD}Roblox 狀態${C0}"
      echo "· 程式     Roblox 有沒有開啟，在前景還是背景。"
      echo "· 遊戲     已連線（以及連了多久）；在首頁 = 還沒進遊戲；"
      echo "           已中斷 = 斷線或被踢，會寫出原因。"
      echo ""
      echo "${BOLD}掛機保護${C0}"
      echo "· ${GRN}●${C0} 綠色   正常運作中，或你正在玩（暫不干預）。"
      echo "· ${YEL}●${C0} 黃色   已暫停、等待 Roblox 開啟、或不在遊戲中。"
      echo "· ${RED}●${C0} 紅色   斷線了或沒有權限，需要你處理。"
      echo "· 閒置     Roblox 多久沒收到操作了，進度條滿了就自動按一下。"
      echo "· 下次按鍵 距離下一次自動按鍵還有多久；模擬模式下每次略有不同。"
      echo "· 已按鍵   總共幫你操作了幾次（括號裡是轉視角和輕按各幾次）。"
      echo "· 已執行   這個視窗連續執行了多久，以及你的最長紀錄。"
      echo ""
      echo "${BOLD}快速鍵${C0}"
      echo "· P 暫停/繼續  T 立即按一下  S 設定  L 語言  H 說明書  Q 結束"
      ;;
    3)
      echo "${BOLD}常見問題${C0}"
      echo "· 怎麼確認有效？按 T，再切到 Roblox 看視角有沒有動一下；"
      echo "  或看「已按鍵」次數有沒有按時增加。"
      echo "· 顯示沒有權限？系統設定 > 隱私權與安全性 > 輔助使用 > 開啟「終端機」。"
      echo "· 斷線了怎麼辦？看「遊戲」一欄的原因，重新進入遊戲就好，"
      echo "  本工具會自動繼續。開啟「斷線提醒」後會跳出通知。"
      echo "· 為什麼不用滑鼠轉視角？Roblox 在背景時不接收滑鼠操作，"
      echo "  所以轉視角用的是 Roblox 內建的視角鍵 ← →。"
      echo "· Roblox 能縮到最小嗎？沒測試過，建議改放到另一個桌面。"
      echo "· 會被停權嗎？只是模擬按鍵，但有些遊戲規定不能掛機，風險自負。"
      echo "· 結束後會留下什麼？不會留下背景程式，電腦恢復正常睡眠。"
      echo "  設定儲存在：~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}開源${C0}"
      echo "· $REPO_FULL"
      echo "  歡迎 Star、提建議、幫忙翻譯和回報問題。"
      ;;
  esac
}

help_es() {
  case "$1" in
    1)
      echo "${BOLD}Qué hace${C0}"
      echo "· Roblox te expulsa tras 20 minutos sin usar el teclado ni el ratón."
      echo "· Cuando Roblox lleva unos 15 minutos sin actividad (ver Ajustes),"
      echo "  gira la cámara de Roblox hacia un lado y la devuelve, o pulsa ← →"
      echo "  unas veces. Tu personaje no camina, así que se queda donde está."
      echo "· Movimiento (Ajustes): girar la cámara, toques o una mezcla (80% giros)."
      echo "· Modo humano: la espera, cuánto y qué tan rápido gira la cámara y los"
      echo "  toques cambian cada vez, siempre muy por debajo de 20 minutos."
      echo "· Las teclas van directo a Roblox: sin cambiar de ventana ni de"
      echo "  escritorio. Puedes escribir o ver videos en otras apps."
      echo "· Mientras juegas, no interviene."
      echo "· Solo simula teclas. No toca archivos ni memoria del juego."
      echo "· Funciona en cualquier juego de Roblox."
      echo ""
      echo "${BOLD}Cómo se usa${C0}"
      echo "· Abre Roblox, entra a un juego y deja esta ventana abierta. Listo."
      echo "· Puedes minimizar esta ventana. Roblox puede estar en segundo plano"
      echo "  o en otro escritorio."
      echo "· En un portátil, déjalo enchufado y con la tapa abierta."
      ;;
    2)
      echo "${BOLD}Roblox${C0}"
      echo "· App            Si Roblox está abierto, al frente o en segundo plano."
      echo "· Juego          Conectado (y cuánto tiempo) · Inicio = fuera de un"
      echo "                 juego · Desconectado = expulsado o sin conexión, y por qué."
      echo ""
      echo "${BOLD}Anti-AFK${C0}"
      echo "· ${GRN}●${C0} Verde        Funcionando, o estás jugando (en espera)."
      echo "· ${YEL}●${C0} Amarillo     En pausa, esperando a Roblox o fuera de un juego."
      echo "· ${RED}●${C0} Rojo         Desconectado o sin permiso: te necesita."
      echo "· Inactivo       Tiempo sin actividad en Roblox. Barra llena = pulsación."
      echo "· Próxima tecla  Tiempo hasta la próxima pulsación (varía un poco)."
      echo "· Pulsaciones    Cuántas veces actuó por ti: giros de cámara · toques."
      echo "· Tiempo activo  Cuánto lleva abierta esta ventana, y tu récord."
      echo ""
      echo "${BOLD}Teclas${C0}"
      echo "· P pausa  T probar  S ajustes  L idioma  H ayuda  Q salir"
      ;;
    3)
      echo "${BOLD}Preguntas frecuentes${C0}"
      echo "· ¿Funciona? Pulsa T y mira Roblox: la cámara debería moverse."
      echo "  O comprueba que Pulsaciones sube a su hora."
      echo "· ¿“Sin permiso”? Ajustes del Sistema > Privacidad y seguridad >"
      echo "  Accesibilidad > activa Terminal."
      echo "· ¿Desconectado? La línea Juego dice por qué. Vuelve a entrar y la"
      echo "  herramienta sigue sola. Activa los avisos para recibir una alerta."
      echo "· ¿Por qué no el ratón? Roblox ignora el ratón en segundo plano, así"
      echo "  que los giros usan las teclas de cámara de Roblox ← →."
      echo "· ¿Se puede minimizar Roblox? No está probado. Usa otro escritorio."
      echo "· ¿Me pueden banear? Solo simula teclas, pero algunos juegos prohíben"
      echo "  herramientas AFK. Úsala bajo tu responsabilidad."
      echo "· ¿Qué queda al salir? Nada. Tu Mac vuelve a reposar con normalidad."
      echo "  Ajustes: ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}Código abierto${C0}"
      echo "· $REPO_FULL"
      echo "  Se agradecen estrellas, ideas, traducciones y reportes de errores."
      ;;
  esac
}

help_pt() {
  case "$1" in
    1)
      echo "${BOLD}O que faz${C0}"
      echo "· O Roblox te expulsa depois de 20 minutos sem teclado nem mouse."
      echo "· Quando o Roblox fica uns 15 minutos sem atividade (veja Ajustes),"
      echo "  a ferramenta gira a câmera do Roblox para um lado e volta, ou aperta"
      echo "  ← → algumas vezes. Seu personagem não anda, então fica no lugar."
      echo "· Movimento (Ajustes): girar a câmera, toques ou uma mistura (80% giros)."
      echo "· Modo humano: a espera, quanto e quão rápido a câmera gira e os"
      echo "  toques mudam toda vez, sempre bem abaixo de 20 minutos."
      echo "· As teclas vão direto para o Roblox: sem trocar de janela nem de"
      echo "  mesa. Dá para digitar ou ver vídeos em outros apps."
      echo "· Enquanto você joga, ela não interfere."
      echo "· Só simula teclas. Não mexe em arquivos nem na memória do jogo."
      echo "· Funciona em qualquer jogo do Roblox."
      echo ""
      echo "${BOLD}Como usar${C0}"
      echo "· Abra o Roblox, entre num jogo e deixe esta janela aberta. Pronto."
      echo "· Pode minimizar esta janela. O Roblox pode ficar em segundo plano"
      echo "  ou em outra mesa."
      echo "· No notebook, deixe na tomada e com a tampa aberta."
      ;;
    2)
      echo "${BOLD}Roblox${C0}"
      echo "· App             Se o Roblox está aberto, na frente ou em segundo plano."
      echo "· Jogo            Conectado (e há quanto tempo) · Tela inicial = fora de"
      echo "                  um jogo · Desconectado = expulso ou sem conexão, e o motivo."
      echo ""
      echo "${BOLD}Anti-AFK${C0}"
      echo "· ${GRN}●${C0} Verde         Funcionando, ou você está jogando (aguardando)."
      echo "· ${YEL}●${C0} Amarelo       Pausado, esperando o Roblox ou fora de um jogo."
      echo "· ${RED}●${C0} Vermelho      Desconectado ou sem permissão: precisa de você."
      echo "· Inativo         Tempo sem atividade no Roblox. Barra cheia = toque."
      echo "· Próxima tecla   Tempo até o próximo toque (varia um pouco)."
      echo "· Toques          Quantas vezes ela agiu por você: giros de câmera · toques."
      echo "· Em execução     Há quanto tempo esta janela está aberta, e seu recorde."
      echo ""
      echo "${BOLD}Teclas${C0}"
      echo "· P pausar  T testar  S ajustes  L idioma  H ajuda  Q sair"
      ;;
    3)
      echo "${BOLD}Perguntas frequentes${C0}"
      echo "· Está funcionando? Aperte T e olhe o Roblox: a câmera deve mexer."
      echo "  Ou veja se Toques aumenta no horário."
      echo "· “Sem permissão”? Ajustes do Sistema > Privacidade e Segurança >"
      echo "  Acessibilidade > ative o Terminal."
      echo "· Desconectou? A linha Jogo mostra o motivo. Entre de novo e a"
      echo "  ferramenta continua sozinha. Ative os alertas para ser avisado."
      echo "· Por que não o mouse? O Roblox ignora o mouse em segundo plano, então"
      echo "  os giros usam as teclas de câmera do próprio Roblox ← →."
      echo "· Dá para minimizar o Roblox? Não testado. Use outra mesa."
      echo "· Posso ser banido? Só simula teclas, mas alguns jogos proíbem"
      echo "  ferramentas AFK. Use por sua conta e risco."
      echo "· O que fica depois de sair? Nada. O Mac volta a dormir normalmente."
      echo "  Ajustes: ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}Código aberto${C0}"
      echo "· $REPO_FULL"
      echo "  Estrelas, ideias, traduções e relatos de bugs são bem-vindos."
      ;;
  esac
}

help_fr() {
  case "$1" in
    1)
      echo "${BOLD}À quoi ça sert${C0}"
      echo "· Roblox vous expulse après 20 minutes sans clavier ni souris."
      echo "· Quand Roblox n'a reçu aucune action depuis environ 15 minutes"
      echo "  (voir Réglages), l'outil tourne la caméra de Roblox d'un côté puis"
      echo "  la ramène, ou appuie sur ← →. Votre personnage ne marche pas."
      echo "· Mouvement (Réglages) : caméra, appuis ou un mélange (80 % caméra)."
      echo "· Mode humain : l'attente, l'angle et la vitesse de la caméra et les"
      echo "  appuis changent à chaque fois, toujours bien sous les 20 minutes."
      echo "· Les touches vont directement à Roblox : pas de changement de"
      echo "  fenêtre ni de bureau. Vous pouvez écrire ou regarder des vidéos."
      echo "· Pendant que vous jouez, il ne fait rien."
      echo "· Il simule seulement des touches. Ni fichiers ni mémoire du jeu."
      echo "· Fonctionne dans tous les jeux Roblox."
      echo ""
      echo "${BOLD}Utilisation${C0}"
      echo "· Ouvrez Roblox, rejoignez un jeu et laissez cette fenêtre ouverte."
      echo "· Vous pouvez réduire cette fenêtre. Roblox peut être en arrière-plan"
      echo "  ou sur un autre bureau."
      echo "· Sur un portable, restez branché avec l'écran ouvert."
      ;;
    2)
      echo "${BOLD}Roblox${C0}"
      echo "· App             Roblox est-il ouvert, au premier plan ou en arrière-plan."
      echo "· Jeu             Connecté (et depuis quand) · Accueil = pas dans un jeu ·"
      echo "                  Déconnecté = expulsé ou connexion perdue, avec la raison."
      echo ""
      echo "${BOLD}Anti-AFK${C0}"
      echo "· ${GRN}●${C0} Vert          En marche, ou vous jouez (en attente)."
      echo "· ${YEL}●${C0} Jaune         En pause, en attente de Roblox, ou pas dans un jeu."
      echo "· ${RED}●${C0} Rouge         Déconnecté ou sans autorisation : il faut agir."
      echo "· Inactif         Depuis quand Roblox n'a rien reçu. Barre pleine = appui."
      echo "· Prochain appui  Temps avant le prochain appui (varie un peu)."
      echo "· Appuis          Combien de fois il a agi pour vous : caméra · appuis."
      echo "· En marche       Depuis quand cette fenêtre tourne, et votre record."
      echo ""
      echo "${BOLD}Touches${C0}"
      echo "· P pause  T tester  S réglages  L langue  H aide  Q quitter"
      ;;
    3)
      echo "${BOLD}FAQ${C0}"
      echo "· Ça marche ? Appuyez sur T puis regardez Roblox : la caméra bouge."
      echo "  Ou vérifiez que le nombre d'appuis augmente à l'heure prévue."
      echo "· « Pas d'autorisation » ? Réglages Système > Confidentialité et"
      echo "  sécurité > Accessibilité > activez Terminal."
      echo "· Déconnecté ? La ligne Jeu indique pourquoi. Rejoignez le jeu,"
      echo "  l'outil reprend tout seul. Activez les alertes pour être prévenu."
      echo "· Pourquoi pas la souris ? Roblox ignore la souris en arrière-plan,"
      echo "  donc la caméra tourne avec ses propres touches ← →."
      echo "· Peut-on réduire Roblox ? Pas testé. Utilisez plutôt un autre bureau."
      echo "· Risque de ban ? Il simule seulement des touches, mais certains jeux"
      echo "  interdisent les outils AFK. À vos risques."
      echo "· Que reste-t-il après avoir quitté ? Rien. Le Mac se met en veille"
      echo "  normalement. Réglages : ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}Open source${C0}"
      echo "· $REPO_FULL"
      echo "  Étoiles, idées, traductions et signalements de bugs bienvenus."
      ;;
  esac
}

help_de() {
  case "$1" in
    1)
      echo "${BOLD}Was es macht${C0}"
      echo "· Roblox kickt dich nach 20 Minuten ohne Tastatur- oder Mauseingabe."
      echo "· Wenn Roblox etwa 15 Minuten (siehe Einstellungen) keine Eingabe"
      echo "  bekommen hat, dreht das Tool die Roblox-Kamera zur Seite und zurück"
      echo "  oder tippt ← →. Deine Figur läuft nicht los."
      echo "· Bewegung (Einstellungen): Kamera, Tippen oder gemischt (80 % Kamera)."
      echo "· Menschlicher Modus: Wartezeit, Weite und Tempo der Drehung und das"
      echo "  Tippen ändern sich jedes Mal, immer deutlich unter 20 Minuten."
      echo "· Die Tasten gehen direkt an Roblox: kein Fenster- oder Schreib-"
      echo "  tischwechsel. Tippen oder Videos in anderen Apps stört nichts."
      echo "· Während du spielst, hält es sich raus."
      echo "· Es simuliert nur Tastendrücke. Keine Spieldateien, kein Speicher."
      echo "· Funktioniert in jedem Roblox-Spiel."
      echo ""
      echo "${BOLD}So geht's${C0}"
      echo "· Roblox öffnen, einem Spiel beitreten, dieses Fenster offen lassen."
      echo "· Dieses Fenster darf minimiert sein. Roblox kann im Hintergrund oder"
      echo "  auf einem anderen Schreibtisch sein."
      echo "· Laptop am Strom lassen und nicht zuklappen (sonst schläft er)."
      ;;
    2)
      echo "${BOLD}Roblox${C0}"
      echo "· App            Läuft Roblox, im Vordergrund oder im Hintergrund."
      echo "· Spiel          Verbunden (und seit wann) · Startbildschirm = in keinem"
      echo "                 Spiel · Getrennt = gekickt oder Verbindung weg, mit Grund."
      echo ""
      echo "${BOLD}Anti-AFK${C0}"
      echo "· ${GRN}●${C0} Grün         Läuft, oder du spielst gerade (wartet ab)."
      echo "· ${YEL}●${C0} Gelb         Pausiert, wartet auf Roblox oder in keinem Spiel."
      echo "· ${RED}●${C0} Rot          Getrennt oder keine Berechtigung: du bist gefragt."
      echo "· Inaktiv        Wie lange Roblox keine Eingabe hatte. Voll = Tastendruck."
      echo "· Nächste Taste  Zeit bis zum nächsten Druck (schwankt etwas)."
      echo "· Tastendrücke   Wie oft es für dich aktiv wurde: Kamera · Tippen."
      echo "· Laufzeit       Wie lange dieses Fenster läuft, und dein Rekord."
      echo ""
      echo "${BOLD}Tasten${C0}"
      echo "· P Pause  T testen  S Einstellungen  L Sprache  H Hilfe  Q beenden"
      ;;
    3)
      echo "${BOLD}Häufige Fragen${C0}"
      echo "· Funktioniert es? Drücke T und schau zu Roblox: Die Kamera bewegt"
      echo "  sich. Oder prüfe, ob „Tastendrücke“ pünktlich steigt."
      echo "· „Keine Berechtigung“? Systemeinstellungen > Datenschutz &"
      echo "  Sicherheit > Bedienungshilfen > Terminal einschalten."
      echo "· Getrennt? Die Zeile „Spiel“ zeigt den Grund. Tritt wieder bei, das"
      echo "  Tool macht von selbst weiter. Mit Hinweisen bekommst du eine Meldung."
      echo "· Warum nicht die Maus? Roblox ignoriert die Maus im Hintergrund,"
      echo "  daher nutzt die Drehung Roblox' eigene Kameratasten ← →."
      echo "· Darf Roblox minimiert sein? Nicht getestet. Nimm lieber einen"
      echo "  anderen Schreibtisch."
      echo "· Kann ich gebannt werden? Es simuliert nur Tasten, aber manche Spiele"
      echo "  verbieten AFK-Tools. Nutzung auf eigenes Risiko."
      echo "· Was bleibt nach dem Beenden? Nichts. Der Mac schläft wieder normal."
      echo "  Einstellungen: ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}Open Source${C0}"
      echo "· $REPO_FULL"
      echo "  Sterne, Ideen, Übersetzungen und Fehlerberichte sind willkommen."
      ;;
  esac
}

help_ru() {
  case "$1" in
    1)
      echo "${BOLD}Что делает${C0}"
      echo "· Roblox выгоняет из игры после 20 минут без клавиатуры и мыши."
      echo "· Если Roblox около 15 минут (см. Настройки) не получал действий,"
      echo "  программа поворачивает камеру Roblox в сторону и обратно или"
      echo "  нажимает ← →. Персонаж не идёт, а остаётся на месте."
      echo "· Действие (Настройки): камера, нажатия или смесь (80% — камера)."
      echo "· Режим «как человек»: пауза, угол и скорость поворота и нажатия"
      echo "  каждый раз разные, но всегда намного меньше 20 минут."
      echo "· Нажатия идут прямо в Roblox: окна и рабочие столы не"
      echo "  переключаются. Можно печатать или смотреть видео в других программах."
      echo "· Пока вы играете, она не вмешивается."
      echo "· Она только имитирует нажатия. Файлы и память игры не трогает."
      echo "· Работает в любой игре Roblox."
      echo ""
      echo "${BOLD}Как пользоваться${C0}"
      echo "· Откройте Roblox, зайдите в игру и оставьте это окно открытым."
      echo "· Это окно можно свернуть. Roblox может быть в фоне или на другом"
      echo "  рабочем столе."
      echo "· Ноутбук держите на зарядке и с открытой крышкой."
      ;;
    2)
      echo "${BOLD}Roblox${C0}"
      echo "· Программа      Запущен ли Roblox, впереди или в фоне."
      echo "· Игра           Подключено (и как давно) · Главный экран = не в игре ·"
      echo "                 Отключено = выгнали или пропала связь, с причиной."
      echo ""
      echo "${BOLD}Анти-AFK${C0}"
      echo "· ${GRN}●${C0} Зелёный      Работает, или вы играете (ждёт)."
      echo "· ${YEL}●${C0} Жёлтый       Пауза, ждёт Roblox или вы не в игре."
      echo "· ${RED}●${C0} Красный      Отключено или нет разрешения — нужны вы."
      echo "· Простой        Сколько Roblox без действий. Полная полоса = нажатие."
      echo "· След. нажатие  Время до следующего нажатия (немного меняется)."
      echo "· Нажатий        Сколько раз программа сработала: камера · нажатия."
      echo "· Работает       Сколько уже работает это окно, и ваш рекорд."
      echo ""
      echo "${BOLD}Клавиши${C0}"
      echo "· P пауза  T тест  S настройки  L язык  H справка  Q выход"
      ;;
    3)
      echo "${BOLD}Вопросы и ответы${C0}"
      echo "· Работает ли? Нажмите T и посмотрите на Roblox: камера сдвинется."
      echo "  Или проверьте, что «Нажатий» растёт по расписанию."
      echo "· «Нет разрешения»? Системные настройки > Конфиденциальность и"
      echo "  безопасность > Универсальный доступ > включите Терминал."
      echo "· Отключило? Строка «Игра» покажет причину. Зайдите снова — программа"
      echo "  продолжит сама. Включите уведомления, чтобы узнать сразу."
      echo "· Почему не мышь? В фоне Roblox не принимает мышь, поэтому камера"
      echo "  поворачивается его собственными клавишами ← →."
      echo "· Можно свернуть Roblox? Не проверялось. Лучше другой рабочий стол."
      echo "· Могут забанить? Это лишь нажатия клавиш, но некоторые игры"
      echo "  запрещают AFK-программы. На ваш страх и риск."
      echo "· Что остаётся после выхода? Ничего. Mac снова засыпает как обычно."
      echo "  Настройки: ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}Открытый код${C0}"
      echo "· $REPO_FULL"
      echo "  Звёзды, идеи, переводы и сообщения об ошибках приветствуются."
      ;;
  esac
}

help_ja() {
  case "$1" in
    1)
      echo "${BOLD}できること${C0}"
      echo "· Roblox はキーボードやマウスの操作が 20 分ないとキックします。"
      echo "· Roblox が約 15 分（設定で変更可）操作されていないと、"
      echo "  このツールが Roblox の視点を横に回して戻すか、← → を軽く押します。"
      echo "  キャラクターは歩かず、その場にとどまります。"
      echo "· 動作（設定）：視点を回す、キーを押す、または混ぜる（標準は視点 80%）。"
      echo "· 人間らしい操作：待ち時間、視点を回す角度と速さ、キーの押し方が"
      echo "  毎回変わります。それでも必ず 20 分より十分短い間隔です。"
      echo "· キーは Roblox に直接届きます。ウインドウやデスクトップは"
      echo "  切り替わらず、ほかのアプリでの入力や動画の邪魔をしません。"
      echo "· プレイ中は何もしません。"
      echo "· キー入力をまねるだけで、ゲームのファイルやメモリには触れません。"
      echo "· どの Roblox ゲームでも使えます。"
      echo ""
      echo "${BOLD}使い方${C0}"
      echo "· Roblox でゲームに入り、このウインドウを開いたままにするだけです。"
      echo "· このウインドウは最小化できます。Roblox は背面や"
      echo "  別のデスクトップにあっても大丈夫です。"
      echo "· ノートの場合は電源につなぎ、ふたを開けたままにしてください。"
      ;;
    2)
      echo "${BOLD}Roblox の状態${C0}"
      echo "· アプリ       Roblox が起動しているか、最前面か背面か。"
      echo "· ゲーム       接続中（とその時間）· ホーム画面 = ゲーム外 ·"
      echo "               切断 = キックや回線切れ。理由も表示します。"
      echo ""
      echo "${BOLD}放置対策${C0}"
      echo "· ${GRN}●${C0} 緑         動作中、またはプレイ中（待機）。"
      echo "· ${YEL}●${C0} 黄         一時停止中、Roblox 待ち、またはゲーム外。"
      echo "· ${RED}●${C0} 赤         切断または許可なし。対応が必要です。"
      echo "· 放置時間     Roblox が操作されていない時間。バーが満タンでキー送信。"
      echo "· 次のキー     次の自動送信までの時間（毎回少し変わります）。"
      echo "· キー送信     代わりに操作した回数（視点 · キーの内訳つき）。"
      echo "· 実行時間     このウインドウが動いている時間と最長記録。"
      echo ""
      echo "${BOLD}キー${C0}"
      echo "· P 一時停止  T テスト  S 設定  L 言語  H ヘルプ  Q 終了"
      ;;
    3)
      echo "${BOLD}よくある質問${C0}"
      echo "· 動いている？ T を押して Roblox を見てください。視点が動けば OK。"
      echo "  または「キー送信」の回数が予定どおり増えているか確認します。"
      echo "· 「許可がない」と出る？ システム設定 > プライバシーとセキュリティ >"
      echo "  アクセシビリティ > ターミナルをオン。"
      echo "· 切断された？「ゲーム」欄に理由が出ます。入り直せば自動で続きます。"
      echo "  通知をオンにすると知らせてくれます。"
      echo "· なぜマウスを使わない？ 背面の Roblox はマウス操作を受け付けないため、"
      echo "  視点は Roblox の視点キー ← → で回します。"
      echo "· Roblox を最小化してもいい？ 未検証です。別のデスクトップを使ってください。"
      echo "· BAN されない？ キー入力をまねるだけですが、放置ツールを禁止する"
      echo "  ゲームもあります。自己責任で使ってください。"
      echo "· 終了後に何か残る？ 何も残りません。Mac は普段どおりスリープします。"
      echo "  設定：~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}オープンソース${C0}"
      echo "· $REPO_FULL"
      echo "  スター、アイデア、翻訳、バグ報告を歓迎します。"
      ;;
  esac
}

help_ko() {
  case "$1" in
    1)
      echo "${BOLD}하는 일${C0}"
      echo "· Roblox는 키보드나 마우스 입력이 20분 동안 없으면 강퇴합니다."
      echo "· Roblox에 약 15분(설정에서 변경) 동안 입력이 없으면 이 도구가"
      echo "  Roblox 시점을 옆으로 돌렸다 되돌리거나 ← → 를 몇 번 누릅니다."
      echo "  캐릭터는 걷지 않고 제자리에 있습니다."
      echo "· 동작 방식(설정): 시점 회전, 키 입력, 또는 섞어서(기본 시점 80%)."
      echo "· 사람처럼 입력: 기다리는 시간, 시점을 돌리는 각도와 속도, 키 입력이"
      echo "  매번 달라집니다. 그래도 항상 20분보다 충분히 짧습니다."
      echo "· 키는 Roblox에 바로 전달됩니다. 창이나 데스크탑을 바꾸지 않아서"
      echo "  다른 앱에서 타이핑하거나 영상을 봐도 괜찮습니다."
      echo "· 플레이 중에는 끼어들지 않습니다."
      echo "· 키 입력만 흉내 냅니다. 게임 파일이나 메모리는 건드리지 않습니다."
      echo "· 모든 Roblox 게임에서 쓸 수 있습니다."
      echo ""
      echo "${BOLD}사용법${C0}"
      echo "· Roblox에서 게임에 들어가고 이 창을 열어 두면 끝입니다."
      echo "· 이 창은 최소화해도 됩니다. Roblox는 뒤에 있거나 다른 데스크탑에"
      echo "  있어도 됩니다."
      echo "· 노트북은 전원을 연결하고 덮개를 열어 두세요(닫으면 잠자기)."
      ;;
    2)
      echo "${BOLD}Roblox 상태${C0}"
      echo "· 앱           Roblox가 실행 중인지, 앞에 있는지 뒤에 있는지."
      echo "· 게임         접속 중(과 접속 시간) · 홈 화면 = 게임 밖 ·"
      echo "               연결 끊김 = 강퇴 또는 연결 끊김, 원인도 표시."
      echo ""
      echo "${BOLD}잠수 방지${C0}"
      echo "· ${GRN}●${C0} 초록       작동 중, 또는 플레이 중(대기)."
      echo "· ${YEL}●${C0} 노랑       일시 정지, Roblox 기다리는 중, 또는 게임 밖."
      echo "· ${RED}●${C0} 빨강       연결 끊김 또는 권한 없음 — 확인이 필요합니다."
      echo "· 대기 시간    Roblox에 입력이 없었던 시간. 막대가 차면 입력."
      echo "· 다음 입력    다음 자동 입력까지 남은 시간(매번 조금씩 다름)."
      echo "· 입력 횟수    대신 동작한 횟수(시점 회전 · 키 입력 내역 포함)."
      echo "· 실행 시간    이 창이 실행된 시간과 최장 기록."
      echo ""
      echo "${BOLD}키${C0}"
      echo "· P 일시 정지  T 테스트  S 설정  L 언어  H 도움말  Q 종료"
      ;;
    3)
      echo "${BOLD}자주 묻는 질문${C0}"
      echo "· 잘 되나요? T를 누르고 Roblox를 보세요. 시점이 움직이면 정상입니다."
      echo "  또는 '입력 횟수'가 제때 늘어나는지 확인하세요."
      echo "· '권한 없음'이 뜨나요? 시스템 설정 > 개인정보 보호 및 보안 >"
      echo "  손쉬운 사용 > 터미널을 켜세요."
      echo "· 연결이 끊겼나요? '게임' 줄에 원인이 나옵니다. 다시 들어가면"
      echo "  알아서 계속합니다. 알림을 켜면 바로 알려 줍니다."
      echo "· 왜 마우스를 안 쓰나요? 뒤에 있는 Roblox는 마우스 입력을 받지 않아서"
      echo "  Roblox의 시점 키 ← → 로 시점을 돌립니다."
      echo "· Roblox를 최소화해도 되나요? 테스트하지 않았습니다. 다른 데스크탑을 쓰세요."
      echo "· 정지당할 수 있나요? 키 입력만 흉내 내지만, 잠수 도구를 금지하는"
      echo "  게임도 있습니다. 사용 책임은 본인에게 있습니다."
      echo "· 종료하면 뭐가 남나요? 없습니다. Mac은 평소처럼 잠자기합니다."
      echo "  설정: ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}오픈 소스${C0}"
      echo "· $REPO_FULL"
      echo "  스타, 아이디어, 번역, 버그 제보 모두 환영합니다."
      ;;
  esac
}

help_id() {
  case "$1" in
    1)
      echo "${BOLD}Fungsinya${C0}"
      echo "· Roblox mengeluarkanmu setelah 20 menit tanpa input keyboard/mouse."
      echo "· Kalau Roblox sekitar 15 menit (lihat Pengaturan) tidak dapat input,"
      echo "  alat ini memutar kamera Roblox ke samping lalu kembali, atau menekan"
      echo "  ← → beberapa kali. Karaktermu tidak berjalan, jadi tetap di tempat."
      echo "· Gerakan (Pengaturan): putar kamera, tekan, atau campuran (80% kamera)."
      echo "· Mode manusia: waktu tunggu, jauh dan cepatnya putaran kamera, dan"
      echo "  tekanan berubah setiap kali, tapi selalu jauh di bawah 20 menit."
      echo "· Tombol dikirim langsung ke Roblox: tanpa pindah jendela atau"
      echo "  desktop. Mengetik atau nonton video di aplikasi lain tetap aman."
      echo "· Saat kamu bermain, alat ini tidak ikut campur."
      echo "· Hanya meniru tombol. Tidak menyentuh file atau memori game."
      echo "· Bisa dipakai di game Roblox apa pun."
      echo ""
      echo "${BOLD}Cara pakai${C0}"
      echo "· Buka Roblox, masuk ke game, dan biarkan jendela ini terbuka."
      echo "· Jendela ini boleh diperkecil. Roblox boleh di latar belakang atau"
      echo "  di desktop lain."
      echo "· Di laptop, colokkan charger dan jangan tutup layarnya."
      ;;
    2)
      echo "${BOLD}Roblox${C0}"
      echo "· Aplikasi       Apakah Roblox terbuka, di depan atau di belakang."
      echo "· Game           Terhubung (dan sudah berapa lama) · Layar utama = belum"
      echo "                 masuk game · Terputus = dikeluarkan/koneksi putus, dan alasannya."
      echo ""
      echo "${BOLD}Anti-AFK${C0}"
      echo "· ${GRN}●${C0} Hijau        Berjalan, atau kamu sedang main (menunggu)."
      echo "· ${YEL}●${C0} Kuning       Dijeda, menunggu Roblox, atau tidak di dalam game."
      echo "· ${RED}●${C0} Merah        Terputus atau tidak ada izin — perlu kamu cek."
      echo "· Diam           Berapa lama Roblox tanpa input. Bar penuh = tekan."
      echo "· Tekan berikut  Waktu sampai tekan otomatis berikutnya (sedikit acak)."
      echo "· Jumlah tekan   Berapa kali alat ini bertindak: putar kamera · tekan."
      echo "· Sudah jalan    Berapa lama jendela ini berjalan, dan rekormu."
      echo ""
      echo "${BOLD}Tombol${C0}"
      echo "· P jeda  T tes  S pengaturan  L bahasa  H bantuan  Q keluar"
      ;;
    3)
      echo "${BOLD}Tanya jawab${C0}"
      echo "· Sudah jalan? Tekan T lalu lihat Roblox: kameranya harus bergerak."
      echo "  Atau cek apakah Jumlah tekan naik sesuai jadwal."
      echo "· “Tidak ada izin”? Pengaturan Sistem > Privasi & Keamanan >"
      echo "  Aksesibilitas > nyalakan Terminal."
      echo "· Terputus? Baris Game menunjukkan alasannya. Masuk lagi, alat ini"
      echo "  lanjut sendiri. Nyalakan notifikasi supaya diberi tahu."
      echo "· Kenapa tidak pakai mouse? Roblox mengabaikan mouse di latar belakang,"
      echo "  jadi kamera diputar dengan tombol kamera Roblox sendiri ← →."
      echo "· Roblox boleh diperkecil? Belum dites. Pakai desktop lain saja."
      echo "· Bisa kena ban? Ini hanya meniru tombol, tapi ada game yang melarang"
      echo "  alat AFK. Risiko ditanggung sendiri."
      echo "· Apa yang tersisa setelah keluar? Tidak ada. Mac tidur seperti biasa."
      echo "  Pengaturan: ~/Library/Application Support/Roblox-AntiAFK"
      echo ""
      echo "${BOLD}Open source${C0}"
      echo "· $REPO_FULL"
      echo "  Bintang, ide, terjemahan, dan laporan bug sangat diterima."
      ;;
  esac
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
TERM_COLS=100; TERM_ROWS=32

# Terminal columns a piece of text takes: Chinese, Japanese and Korean characters take 2.
# Works from the first UTF-8 byte of each character (bash 3.2 gives no code points).
dwidth() {  # sets DW
  local s=$1 i c b n=0 len=${#1}
  for (( i = 0; i < len; i++ )); do
    c=${s:i:1}
    printf -v b '%d' "'$c"
    (( b < 0 )) && b=$(( b + 256 ))
    if (( (b >= 0xE3 && b <= 0xED) || b == 0xEF || b >= 0xF0 )); then n=$(( n + 2 )); else n=$(( n + 1 )); fi
  done
  DW=$n
}
max_width() { local v m=0; for v in "$@"; do dwidth "${!v}"; [ "$DW" -gt "$m" ] && m=$DW; done; MW=$m; }
pad_vars() {  # pad_vars <columns> VAR... : pad each variable's text with spaces to <columns>
  local w=$1 v t n; shift
  for v in "$@"; do
    t=${!v}; dwidth "$t"; n=$(( w - DW ))
    while [ "$n" -gt 0 ]; do t+=" "; n=$(( n - 1 )); done
    printf -v "$v" '%s' "$t"
  done
}

FRAME=""
out() { FRAME+="$1${EL}"$'\n'; }
chip() { printf '%s %s %s' "$CHIP_C" "$1" "$C0"; }
chipq() { printf '%s %s %s' "$CHIP_Q" "$1" "$C0"; }
banner() {
  local right="v$VERSION" w gap sp
  w=$(( TERM_COLS - 4 )); [ "$w" -gt 92 ] && w=92
  gap=$(( w - 4 - TITLE_W - ${#right} )); [ "$gap" -lt 2 ] && gap=2
  printf -v sp '%*s' "$gap" ''
  out "${BANNER_C}  $S_TITLE$sp$right  ${C0}"
}
section() { out "  ${CYN}${BOLD}▍$1${C0}"; }
row() { out "    ${GRY}$1${C0}  $2"; }
watermark() { out "  ${DIM}Made by${C0} ${MAG}${BOLD}$AUTHOR${C0}  ${DIM}·  $REPO  ·  v$VERSION${C0}"; }
dot() { printf '%s●%s' "$1" "$C0"; }
onoff() { if [ "$1" = 1 ]; then printf '%s● %s%s' "$GRN" "$S_ON" "$C0"; else printf '%s○ %s%s' "$GRY" "$S_OFF" "$C0"; fi; }

fmt_dur() {  # fmt_dur <seconds> [tenths] -> "1h 5m" / "6m 12s" / "12.4s" in the current language
  local s=$1 h m sec
  [ "$s" -lt 0 ] && s=0
  h=$(( s / 3600 )); m=$(( s % 3600 / 60 )); sec=$(( s % 60 ))
  [ -n "$2" ] && sec="$sec$S_DEC$2"
  if [ "$h" -gt 0 ]; then printf "$S_D_HM" "$h" "$m"
  elif [ "$m" -gt 0 ]; then printf "$S_D_MS" "$m" "$sec"
  else printf "$S_D_S" "$sec"; fi
}

fmt_min() {  # seconds -> minutes with one decimal, e.g. 945 -> 15.8
  local t=$(( ($1 + 3) / 6 ))
  printf '%d%s%d' $(( t / 10 )) "$S_DEC" $(( t % 10 ))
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
#  Each step is "w:<ms>" (wait) or "k:<key code>:<hold ms>:<pause after ms>".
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
    var p = String(argv[i]).split(':');
    if (p[0] === 'w') {
      var w = parseInt(p[1], 10);
      if (w > 0) delay(Math.min(w, 2000) / 1000);
      continue;
    }
    if (p[0] !== 'k' || p.length < 4) continue;
    var code = parseInt(p[1], 10), hold = parseInt(p[2], 10), after = parseInt(p[3], 10);
    if (isNaN(code)) continue;
    if (isNaN(hold) || hold < 20) hold = 20;
    if (hold > 1000) hold = 1000;
    $.CGEventPostToPid(pid, $.CGEventCreateKeyboardEvent(null, code, true));
    delay(hold / 1000);
    $.CGEventPostToPid(pid, $.CGEventCreateKeyboardEvent(null, code, false));
    if (after > 0) delay(Math.min(after, 2000) / 1000);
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

send_keys() {  # sends $PLAN. 0 = sent, 1 = no permission, 2 = Roblox not running
  local pids pid res
  pids=$(roblox_pids)
  [ -z "$pids" ] && return 2
  for pid in $pids; do
    res=$(osascript -l JavaScript -e "$SEND_KEYS_JS" "$pid" $PLAN 2>&1)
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
#  Human-like timing and taps
#  The next press comes at a random point between 90% and 105% of the chosen
#  time, never later than SAFE_MAX (Roblox kicks at 20 min; a failed press is
#  retried 30 s later, which still lands before 20 min). Each press is 1-3
#  pairs of ← → taps, with random hold and pause times. The return tap of
#  each pair is timed so the camera ends up where it started.
# ----------------------------------------------------------------------------
SAFE_MAX=1110       # 18.5 minutes
TARGET=0            # idle seconds at which the next automatic press happens
DRIFT=0             # ms the camera has been turned right overall (kept near 0)
PLAN=""; GESTURE=""; PRE_MS=0

rand() { R=$(( $1 + RANDOM % ( $2 - $1 + 1 ) )); }   # R = random whole number from $1 to $2

target_range() {  # sets T_LO and T_HI
  if [ "$HUMANIZE" = 1 ]; then
    T_LO=$(( LIMIT_SEC * 90 / 100 )); T_HI=$(( LIMIT_SEC * 105 / 100 ))
  else
    T_LO=$LIMIT_SEC; T_HI=$LIMIT_SEC
  fi
  [ "$T_HI" -gt "$SAFE_MAX" ] && T_HI=$SAFE_MAX
  [ "$T_HI" -lt 1 ] && T_HI=1
  [ "$T_LO" -gt "$T_HI" ] && T_LO=$T_HI
  [ "$T_LO" -lt 1 ] && T_LO=1
}

new_target() {
  local r
  target_range
  r=$(( (RANDOM + RANDOM) / 2 ))          # 0-32767, more often near the middle
  TARGET=$(( T_LO + (T_HI - T_LO) * r / 32767 ))
}

key_label() {  # sets KL
  case "$1" in 124) KL="→" ;; 123) KL="←" ;; *) KL="#$1" ;; esac
}

plan_gesture() {  # sets PLAN (what send_keys sends), GESTURE (for the log) and PRE_MS
  local pairs p first second h1 h2 want lo hi gap code
  PLAN=""; GESTURE=""; PRE_MS=0
  if [ -n "$NUDGE_KEYS" ] || [ "$HUMANIZE" != 1 ]; then     # fixed taps, as in v1.0
    for code in $KEYS; do PLAN+=" k:$code:80:250"; key_label "$code"; GESTURE+=$KL; done
    return
  fi
  rand 0 950; PRE_MS=$R; PLAN="w:$PRE_MS"                    # start up to 0.95 s later
  rand 1 100
  if [ "$R" -le 60 ]; then pairs=1; elif [ "$R" -le 90 ]; then pairs=2; else pairs=3; fi
  for (( p = 1; p <= pairs; p++ )); do
    rand 0 1
    if [ "$R" = 0 ]; then first=124; second=123; else first=123; second=124; fi
    rand 50 150; h1=$R                                       # how long the first tap is held
    rand 0 16; want=$(( R - 8 ))                             # tiny leftover turn, ±8 ms
    if [ "$first" = 124 ]; then h2=$(( h1 + DRIFT - want )); else h2=$(( h1 - DRIFT + want )); fi
    lo=$(( h1 - 40 )); [ "$lo" -lt 35 ] && lo=35
    hi=$(( h1 + 40 )); [ "$hi" -gt 220 ] && hi=220
    [ "$h2" -lt "$lo" ] && h2=$lo
    [ "$h2" -gt "$hi" ] && h2=$hi
    if [ "$first" = 124 ]; then DRIFT=$(( DRIFT + h1 - h2 )); else DRIFT=$(( DRIFT - h1 + h2 )); fi
    rand 90 420; gap=$R
    PLAN+=" k:$first:$h1:$gap"
    if [ "$p" -lt "$pairs" ]; then rand 200 700; else R=0; fi
    PLAN+=" k:$second:$h2:$R"
    key_label "$first"; GESTURE+=$KL; key_label "$second"; GESTURE+="$KL "
  done
  GESTURE=${GESTURE% }
}

# ----------------------------------------------------------------------------
#  Camera turns
#  Roblox ignores mouse input while it is in the background, so the camera is
#  turned with Roblox's own camera keys ← →, the way a person looks around: to
#  one side, a short look, and back. Each turn is cut into short pulses whose
#  lengths rise and fall, so the camera speeds up and slows down. How far, how
#  fast, the speed curve, the pause, the number of looks and the occasional
#  overshoot change every time. The way back is timed so the camera ends up
#  where it started (DRIFT, as for taps).
# ----------------------------------------------------------------------------
KIND=tap; MIX_ACC=0; SW=0; SHAPE=inout

choose_kind() {  # sets KIND: cam (camera turn) or tap (quick ← → taps)
  if [ -n "$NUDGE_KEYS" ] || [ "$CAM_PCT" -le 0 ]; then KIND=tap; return; fi
  if [ "$CAM_PCT" -ge 100 ]; then KIND=cam; return; fi
  if [ "$HUMANIZE" = 1 ]; then
    rand 1 100; if [ "$R" -le "$CAM_PCT" ]; then KIND=cam; else KIND=tap; fi
  else                                                       # fixed mode: an even, exact pattern
    MIX_ACC=$(( MIX_ACC + CAM_PCT ))
    if [ "$MIX_ACC" -ge 100 ]; then MIX_ACC=$(( MIX_ACC - 100 )); KIND=cam; else KIND=tap; fi
  fi
}

pick_shape() {  # SHAPE: how the speed changes during one turn
  rand 1 10
  case $R in 1|2|3|4|5) SHAPE=inout ;; 6|7) SHAPE=in ;; 8|9) SHAPE=out ;; *) SHAPE=even ;; esac
}

sweep_pulses() {  # <key> <ms of turning> <pause after ms>: adds one turn to PLAN, sets SW, moves DRIFT
  local key=$1 total=$2 after=$3 n i w sum=0 maxw=0 h g
  local -a ws
  n=$(( total / 65 )); rand -1 1; n=$(( n + R ))
  [ "$n" -lt 2 ] && n=2; [ "$n" -gt 7 ] && n=7
  for (( i = 0; i < n; i++ )); do
    case "$SHAPE" in
      in)   w=$(( i + 1 )) ;;                                 # speeds up
      out)  w=$(( n - i )) ;;                                 # slows down
      even) w=2 ;;                                            # steady
      *)    w=$(( i + 1 )); [ $(( n - i )) -lt "$w" ] && w=$(( n - i )) ;;   # speeds up, then slows down
    esac
    rand 80 125; w=$(( w * R ))                               # ±20% wobble
    ws[i]=$w; sum=$(( sum + w )); [ "$w" -gt "$maxw" ] && maxw=$w
  done
  SW=0
  for (( i = 0; i < n; i++ )); do
    h=$(( total * ws[i] / sum )); [ "$h" -lt 30 ] && h=30
    if [ "$i" -lt $(( n - 1 )) ]; then
      rand 12 30; g=$(( R + (maxw - ws[i]) * 24 / maxw ))    # shorter gaps where it's fastest
    else
      g=$after
    fi
    PLAN+=" k:$key:$h:$g"; SW=$(( SW + h ))
  done
  if [ "$key" = 124 ]; then DRIFT=$(( DRIFT + SW )); else DRIFT=$(( DRIFT - SW )); fi
}

plan_sweep() {  # sets PLAN, GESTURE and PRE_MS for one camera move (1 or 2 looks)
  local looks l first back t1 t2 want pause next over mid corr r a1 a2
  PLAN=""; GESTURE=""; PRE_MS=0
  if [ "$HUMANIZE" != 1 ]; then                               # fixed: the same turn every time
    PLAN="k:124:60:25 k:124:60:25 k:124:60:25 k:124:60:25 k:124:60:600"
    PLAN+=" k:123:60:25 k:123:60:25 k:123:60:25 k:123:60:25 k:123:60:0"
    GESTURE="→←"; return
  fi
  rand 0 950; PRE_MS=$R; PLAN="w:$PRE_MS"                    # start up to 0.95 s later
  rand 1 100; if [ "$R" -le 70 ]; then looks=1; else looks=2; fi
  for (( l = 1; l <= looks; l++ )); do
    rand 0 1; if [ "$R" = 0 ]; then first=124; back=123; else first=123; back=124; fi
    r=$(( (RANDOM + RANDOM) / 2 )); t1=$(( 120 + 360 * r / 32767 ))   # how far: 120-480 ms of turning
    rand 250 900; pause=$R                                    # a short look before turning back
    pick_shape; sweep_pulses "$first" "$t1" "$pause"; t1=$SW
    rand 0 20; want=$(( R - 10 ))                             # tiny leftover turn, ±10 ms
    if [ "$back" = 123 ]; then t2=$(( DRIFT - want )); else t2=$(( want - DRIFT )); fi
    [ "$t2" -lt $(( t1 * 2 / 3 )) ] && t2=$(( t1 * 2 / 3 ))
    [ "$t2" -gt $(( t1 * 3 / 2 )) ] && t2=$(( t1 * 3 / 2 ))
    [ "$t2" -lt 60 ] && t2=60
    if [ "$l" -lt "$looks" ]; then rand 300 700; next=$R; else next=0; fi
    key_label "$first"; a1=$KL; key_label "$back"; a2=$KL
    rand 1 100
    if [ "$R" -le 25 ]; then                                  # a bit too far, then corrected
      rand 40 100; over=$R; rand 120 250; mid=$R
      pick_shape; sweep_pulses "$back" $(( t2 + over )) "$mid"
      rand -10 10; corr=$(( over + R )); [ "$corr" -lt 30 ] && corr=30
      PLAN+=" k:$first:$corr:$next"
      if [ "$first" = 124 ]; then DRIFT=$(( DRIFT + corr )); else DRIFT=$(( DRIFT - corr )); fi
      GESTURE+="$a1$a2$a1 "
    else
      pick_shape; sweep_pulses "$back" "$t2" "$next"
      GESTURE+="$a1$a2 "
    fi
  done
  GESTURE=${GESTURE% }
}

mix_label() {  # the Motion setting as text
  case "$CAM_PCT" in
    100) printf '%s' "$S_MIX_CAM" ;;
    0)   printf '%s' "$S_MIX_TAP" ;;
    *)   printf "$S_MIX_FMT" "$CAM_PCT" $(( 100 - CAM_PCT )) ;;
  esac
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
#  Run time and records (kept in stats.conf)
# ----------------------------------------------------------------------------
START_TS=0; BEST_RUN=0; TOTAL_RUN=0; TOTAL_PRESSES=0

load_stats() {
  [ -f "$STATS_FILE" ] || return 0
  local k v
  while IFS='=' read -r k v; do
    case "$k" in
      BEST_RUN|TOTAL_RUN|TOTAL_PRESSES) case "$v" in ''|*[!0-9]*) ;; *) printf -v "$k" '%s' "$v" ;; esac ;;
    esac
  done < "$STATS_FILE"
}

save_stats() {
  [ "$START_TS" -gt 0 ] || return 0
  local run best=$BEST_RUN
  run=$(( $(date +%s) - START_TS ))
  [ "$run" -gt "$best" ] && best=$run
  printf 'BEST_RUN=%s\nTOTAL_RUN=%s\nTOTAL_PRESSES=%s\n' \
    "$best" $(( TOTAL_RUN + run )) $(( TOTAL_PRESSES + NUDGES )) > "$STATS_FILE.tmp" \
    && mv -f "$STATS_FILE.tmp" "$STATS_FILE"
}

# ----------------------------------------------------------------------------
#  Game status from Roblox's own log (joined / home screen / disconnected)
# ----------------------------------------------------------------------------
GAME_STATE=unknown     # unknown | home | joining | connected | disconnected
PLACE_ID=""; DISC_CODE=""; LOG_FILE=""; LOG_OFFSET=0; LOG_LIVE=0; FETCHED_FOR=""; CONN_SINCE=0
LOG_PATTERN='! Joining game|Connection accepted from|Disconnection Notification|Lost connection|setStage: \(stage:'
RE_PLACE='place ([0-9]+)'
RE_REASON='[Rr]eason:? *([0-9]+)'
RE_TS='^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})'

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
      DISC_CODE=""; CONN_SINCE=0
      # Roblox log lines start with a UTC time: when we got into the game
      if [[ $line =~ $RE_TS ]]; then
        CONN_SINCE=$(date -j -u -f '%Y-%m-%dT%H:%M:%S' "${BASH_REMATCH[1]}" +%s 2>/dev/null)
        case "$CONN_SINCE" in ''|*[!0-9]*) CONN_SINCE=0 ;; esac
      fi
      [ "$CONN_SINCE" = 0 ] && CONN_SINCE=$(date +%s)
      set_game_state connected ;;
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
LOGS=(); LOG_KEEP=10
add_log() {  # add_log <color> <text>
  LOGS[${#LOGS[@]}]="${GRY}$(date '+%H:%M:%S')${C0}  $1$(clean_text "$2")${C0}"
  while [ ${#LOGS[@]} -gt "$LOG_KEEP" ]; do LOGS=("${LOGS[@]:1}"); done
}

# ----------------------------------------------------------------------------
#  State
# ----------------------------------------------------------------------------
PAUSED=0; PERM_OK=1; NUDGES=0; N_CAM=0; N_TAP=0; LAST_NUDGE=""; SENDING=""; NOW=$(date +%s)
APP_STATE=none; QUIET=0; roblox_last=$(date +%s); front_since=0; CHECKED=0; EARLY=0
VIEW=${AFK_VIEW:-main}; HELP_PAGE=1; LANG_CUR=0; LANG_BACK=main

update_roblox() {
  local now=$1 idle last_input pids
  pids=$(roblox_pids)
  if [ -z "$pids" ]; then
    [ "$APP_STATE" != none ] && add_log "$GRY" "$S_L_GONE"
    APP_STATE=none; roblox_last=$now; front_since=0
  else
    [ "$APP_STATE" = none ] && add_log "$GRN" "$S_L_FOUND"
    if roblox_in_front; then
      APP_STATE=front; EARLY=0
      [ "$front_since" = 0 ] && front_since=$now
      idle=$(user_idle); [ -z "$idle" ] && idle=0
      # While Roblox is in front, your keyboard/mouse input goes to Roblox
      last_input=$(( now - idle ))
      if [ "$last_input" -ge "$front_since" ] && [ "$last_input" -gt "$roblox_last" ]; then
        roblox_last=$last_input
      fi
    else
      APP_STATE=back; front_since=0
      # At launch there is no way to tell how long a background Roblox has gone without
      # input (the 20-minute kick may be close), so make the first move in a few seconds.
      if [ "$CHECKED" = 0 ]; then roblox_last=$(( now - TARGET + 8 )); EARLY=1; fi
    fi
  fi
  CHECKED=1
  QUIET=$(( now - roblox_last ))
}

can_nudge() {  # is automatic pressing active right now?
  [ "$PAUSED" = 0 ] && [ "$PERM_OK" = 1 ] && [ "$APP_STATE" != none ] || return 1
  case "$GAME_STATE" in home|disconnected) return 1 ;; esac
  return 0
}

do_nudge() {  # do_nudge auto|test
  local rc quiet=$QUIET drift0=$DRIFT tenths="" msg
  choose_kind
  if [ "$KIND" = cam ]; then plan_sweep; else plan_gesture; fi
  SENDING=$KIND; [ "$VIEW" = main ] && draw              # show "Turning the camera…" while it runs
  send_keys; rc=$?
  SENDING=""
  case $rc in
    0)
      NUDGES=$(( NUDGES + 1 )); LAST_NUDGE=$(date '+%H:%M:%S')
      if [ "$KIND" = cam ]; then N_CAM=$(( N_CAM + 1 )); else N_TAP=$(( N_TAP + 1 )); fi
      if [ "$1" = test ]; then
        if [ "$KIND" = cam ]; then msg=$S_L_TEST_CAM; else msg=$S_L_TEST; fi
        add_log "$CYN" "$(printf "$msg" "$GESTURE")"
      else
        [ "$HUMANIZE" = 1 ] && [ -z "$NUDGE_KEYS" ] && tenths=$(( PRE_MS / 100 ))
        if [ "$EARLY" = 1 ]; then
          add_log "$GRN" "$(printf "$S_L_EARLY" "$GESTURE")"
        else
          if [ "$KIND" = cam ]; then msg=$S_L_SWEEP; else msg=$S_L_NUDGE; fi
          add_log "$GRN" "$(printf "$msg" "$(fmt_dur "$quiet" "$tenths")" "$GESTURE")"
        fi
      fi
      EARLY=0
      roblox_last=$(date +%s); new_target
      ;;
    1) DRIFT=$drift0; PERM_OK=0; add_log "$RED" "$S_L_FAIL_PERM" ;;
    2) DRIFT=$drift0; add_log "$YEL" "$S_L_FAIL_NONE" ;;
  esac
  return $rc
}

auto_nudge() {
  local now=$1
  QUIET=$(( now - roblox_last ))             # the log scan may have just reset it (game joined)
  can_nudge || return 0
  [ "$QUIET" -ge "$TARGET" ] || return 0
  if ! do_nudge auto; then
    roblox_last=$(( now - TARGET + 30 ))     # retry in 30 seconds
  fi
  QUIET=$(( $(date +%s) - roblox_last ))
}

# ----------------------------------------------------------------------------
#  Views
# ----------------------------------------------------------------------------
draw_main() {
  local app game st idle next press run runtxt awake i rows
  local pkey=$S_K_PAUSE

  case "$APP_STATE" in
    front) app="$(dot "$GRN") $S_APP_FRONT" ;;
    back)  app="$(dot "$GRN") $S_APP_BACK" ;;
    *)     app="$(dot "$YEL") $S_APP_NONE" ;;
  esac

  if [ "$APP_STATE" = none ]; then
    game="${GRY}—${C0}"
  else
    case "$GAME_STATE" in
      connected)
        if [ "$CONN_SINCE" -gt 0 ]; then
          game="$(dot "$GRN") $(printf "$S_G_CONN_FOR" "${BOLD}$(game_label)${C0}" "$(fmt_dur $(( NOW - CONN_SINCE )))")"
        else
          game="$(dot "$GRN") $(printf "$S_G_CONN" "${BOLD}$(game_label)${C0}")"
        fi ;;
      joining)      game="$(dot "$YEL") $(printf "$S_G_JOIN" "$(game_label)")" ;;
      home)         game="$(dot "$YEL") $S_G_HOME" ;;
      disconnected) game="$(dot "$RED") ${RED}$(printf "$S_G_DISC" "$(reason_text "$DISC_CODE")")${C0}" ;;
      *)            game="$(dot "$GRY") $S_G_UNKNOWN" ;;
    esac
  fi

  if [ "$SENDING" = cam ]; then st="$(dot "$GRN") ${GRN}${BOLD}$S_ST_CAM${C0}"
  elif [ "$SENDING" = tap ]; then st="$(dot "$GRN") ${GRN}${BOLD}$S_ST_TAP${C0}"
  elif [ "$PERM_OK" != 1 ]; then st="$(dot "$RED") ${RED}${BOLD}$S_ST_NOPERM${C0}"
  elif [ "$PAUSED" = 1 ]; then st="$(dot "$YEL") ${YEL}${BOLD}$S_ST_PAUSED${C0}"
  elif [ "$APP_STATE" = none ]; then st="$(dot "$YEL") ${YEL}${BOLD}$S_ST_WAIT${C0}"
  elif [ "$GAME_STATE" = disconnected ]; then st="$(dot "$RED") ${RED}${BOLD}$S_ST_DISC${C0}"
  elif [ "$GAME_STATE" = home ]; then st="$(dot "$YEL") ${YEL}${BOLD}$S_ST_HOME${C0}"
  elif [ "$APP_STATE" = front ] && [ "$QUIET" -lt 60 ]; then st="$(dot "$GRN") ${GRN}${BOLD}$S_ST_PLAYING${C0}"
  else st="$(dot "$GRN") ${GRN}${BOLD}$S_ST_OK${C0}"; fi

  if can_nudge; then
    idle="$(bar "$QUIET" "$TARGET" 24)  $(fmt_dur "$QUIET") / $(fmt_dur "$TARGET")"
    next=$(printf "$S_NEXT_FMT" "$(fmt_dur $(( TARGET - QUIET )))")
  else
    idle="${GRY}$(bar 0 1 24)  —${C0}"
    next="${GRY}—${C0}"
  fi

  if [ "$NUDGES" -gt 0 ]; then
    press="$(printf "$S_PRESS_FMT" "$NUDGES" "$LAST_NUDGE")  ${DIM}$(printf "$S_PRESS_KIND" "$N_CAM" "$N_TAP")${C0}"
  else press="${GRY}$S_PRESS_NONE${C0}"; fi

  run=$(( NOW - START_TS )); [ "$START_TS" -gt 0 ] || run=0
  if [ "$BEST_RUN" -gt 0 ] && [ "$run" -gt "$BEST_RUN" ]; then
    runtxt="$(printf "$S_RUN_NEW" "${BOLD}$(fmt_dur "$run")${C0}${GRN}")${C0}"
    runtxt="${GRN}$runtxt"
  elif [ "$BEST_RUN" -gt 0 ]; then
    runtxt="$(printf "$S_RUN_BEST" "${BOLD}$(fmt_dur "$run")${C0}${DIM}" "$(fmt_dur "$BEST_RUN")")${C0}"
  else
    runtxt="${BOLD}$(fmt_dur "$run")${C0}"
  fi

  if [ "$PAUSED" = 1 ] && [ "$KEEP_AWAKE" = 1 ]; then awake="${GRY}○ $S_OFF_PAUSED${C0}"
  else awake=$(onoff "$KEEP_AWAKE"); fi

  # As many activity lines as the window has room for (3 to 10)
  rows=$(( TERM_ROWS - 20 )); [ "$rows" -gt "$LOG_KEEP" ] && rows=$LOG_KEEP; [ "$rows" -lt 3 ] && rows=3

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
  row "$S_LBL_RUN" "$runtxt"
  row "$S_LBL_AWAKE" "$awake"
  out ""
  section "$S_SEC_LOG"
  local first=$(( ${#LOGS[@]} - rows )); [ "$first" -lt 0 ] && first=0
  for (( i = first; i < first + rows; i++ )); do
    if [ -n "${LOGS[$i]}" ]; then out "    ${LOGS[$i]}"; else out ""; fi
  done
  out ""
  [ "$PAUSED" = 1 ] && pkey=$S_K_RESUME
  out "  $(chip P) $pkey  $(chip T) $S_K_TEST  $(chip S) $S_K_SET  $(chip L) $S_K_LANG  $(chip H) $S_K_HELP  $(chipq Q) $S_K_QUIT"
  watermark
}

draw_settings() {
  local h2
  target_range
  if [ "$HUMANIZE" = 1 ]; then h2=$(printf "$S_SET_2_HINT" "$(fmt_min "$T_LO")" "$(fmt_min "$T_HI")")
  else h2=$(printf "$S_SET_2_OFF" "$(fmt_min "$T_HI")"); fi
  FRAME=""
  banner
  out ""
  out "  ${CYN}${BOLD}▍$S_SET_TITLE${C0}   ${DIM}$S_SET_HINT${C0}"
  out ""
  out "   $(chip 1) $S_SET_1 ${BOLD}$(printf "$S_MIN_FMT" "$LIMIT_MIN")${C0}  ${DIM}$S_SET_1_HINT${C0}"
  out "   $(chip 2) $S_SET_2 $(onoff "$HUMANIZE")  ${DIM}$h2${C0}"
  out "   $(chip 3) $S_SET_MIX ${BOLD}$(mix_label)${C0}  ${DIM}$S_SET_MIX_HINT${C0}"
  out "   $(chip 4) $S_SET_3 $(onoff "$KEEP_AWAKE")"
  out "   $(chip 5) $S_SET_4 $(onoff "$NOTIFY")"
  out "   $(chip 6) $S_SET_5 $(onoff "$SHOW_NAME")  ${DIM}$S_SET_5_HINT${C0}"
  out "   $(chip 7) $S_SET_6 ${BOLD}$(lang_display)${C0}  ${DIM}$S_SET_6_HINT${C0}"
  out ""
  out "  ${DIM}$S_SET_FILE~/Library/Application Support/Roblox-AntiAFK${C0}"
  out ""
  out "  $(chip B) $S_K_BACK   $(chipq Q) $S_K_QUIT"
  out ""
  watermark
}

lang_list() { echo "auto $LANG_CODES"; }
lang_at() { local i=0 c; for c in $(lang_list); do [ "$i" = "$1" ] && { echo "$c"; return; }; i=$(( i + 1 )); done; }
lang_count() { set -- $(lang_list); echo $#; }
lang_index() { local i=0 c; for c in $(lang_list); do [ "$c" = "$1" ] && { echo "$i"; return; }; i=$(( i + 1 )); done; echo 0; }

draw_lang() {
  local i=0 code name mark
  FRAME=""
  banner
  out ""
  out "  ${CYN}${BOLD}▍$S_LANG_TITLE${C0}   ${DIM}$S_LANG_HINT${C0}"
  out ""
  for code in $(lang_list); do
    if [ "$code" = auto ]; then name=$(printf "$S_LANG_AUTO" "$(lang_name "$SYS_LANG")")
    else name=$(lang_name "$code"); fi
    mark=""; [ "$code" = "$LANGUAGE" ] && mark="  ${GRN}✓${C0}"
    if [ "$i" = "$LANG_CUR" ]; then out "   ${CHIP_C} ▸ $name ${C0}$mark"
    else out "      $name$mark"; fi
    i=$(( i + 1 ))
  done
  out ""
  out "  $(chip ↑) $(chip ↓) $S_K_MOVE   $(chip Return) $S_K_PICK   $(chip B) $S_K_BACK   $(chipq Q) $S_K_QUIT"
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
    lang) draw_lang ;;
    *) draw_main ;;
  esac
  printf '\033[H%s\033[J' "$FRAME"
}

switch_view() { VIEW=$1; printf '\033[2J'; }

open_lang() { LANG_BACK=$VIEW; LANG_CUR=$(lang_index "$LANGUAGE"); switch_view lang; }

# ----------------------------------------------------------------------------
#  Keys
# ----------------------------------------------------------------------------
handle_key() {
  local k=$1 rest=""
  [ -z "$k" ] && return 0
  if [ "$k" = $'\033' ]; then           # Esc or an arrow key
    IFS= read -rsn2 -t 1 rest
    case "$rest" in "[A") k=UP ;; "[B") k=DOWN ;; "[C") k=RIGHT ;; "[D") k=LEFT ;; *) k=ESC ;; esac
  fi
  case "$k" in q|Q) cleanup ;; esac

  case "$VIEW" in
    main)
      case "$k" in
        p|P)
          if [ "$PAUSED" = 1 ]; then PAUSED=0; EARLY=0; roblox_last=$(date +%s); new_target; add_log "$GRN" "$S_L_RESUME"
          else PAUSED=1; add_log "$YEL" "$S_L_PAUSE"; fi
          apply_keep_awake ;;
        t|T) do_nudge test ;;
        s|S) switch_view settings ;;
        l|L) open_lang ;;
        h|H|'?') HELP_PAGE=1; switch_view help ;;
      esac ;;
    settings)
      case "$k" in
        1) case "$LIMIT_MIN" in 5) LIMIT_MIN=10 ;; 10) LIMIT_MIN=15 ;; 15) LIMIT_MIN=18 ;; *) LIMIT_MIN=5 ;; esac
           update_limit; new_target; save_settings ;;
        2) HUMANIZE=$(( 1 - HUMANIZE )); new_target; save_settings ;;
        3) case "$CAM_PCT" in                       # 80 → 60 → 50 → 40 → 20 → 0 → 100 → 80
             100) CAM_PCT=80 ;; 80|90) CAM_PCT=60 ;; 60|70) CAM_PCT=50 ;; 50) CAM_PCT=40 ;;
             30|40) CAM_PCT=20 ;; 10|20) CAM_PCT=0 ;; *) CAM_PCT=100 ;;
           esac
           MIX_ACC=0; save_settings ;;
        RIGHT) [ "$CAM_PCT" -lt 100 ] && CAM_PCT=$(( CAM_PCT + 10 )); MIX_ACC=0; save_settings ;;
        LEFT)  [ "$CAM_PCT" -gt 0 ] && CAM_PCT=$(( CAM_PCT - 10 )); MIX_ACC=0; save_settings ;;
        4) KEEP_AWAKE=$(( 1 - KEEP_AWAKE )); apply_keep_awake; save_settings ;;
        5) NOTIFY=$(( 1 - NOTIFY )); save_settings; [ "$NOTIFY" = 1 ] && notify "$S_NOTIFY_ON" ;;
        6) SHOW_NAME=$(( 1 - SHOW_NAME )); save_settings; maybe_fetch_name ;;
        7|l|L) open_lang ;;
        b|B|s|S|ESC) switch_view main ;;
      esac ;;
    lang)
      case "$k" in
        UP) [ "$LANG_CUR" -gt 0 ] && LANG_CUR=$(( LANG_CUR - 1 )) ;;
        DOWN) [ "$LANG_CUR" -lt $(( $(lang_count) - 1 )) ] && LANG_CUR=$(( LANG_CUR + 1 )) ;;
        ENTER|' ') LANGUAGE=$(lang_at "$LANG_CUR"); apply_lang; save_settings; switch_view "$LANG_BACK" ;;
        b|B|l|L|ESC) switch_view "$LANG_BACK" ;;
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
  local run=0
  keep_awake_off
  save_stats
  [ "$START_TS" -gt 0 ] && run=$(( $(date +%s) - START_TS ))
  [ "$(cat "$LOCK_FILE" 2>/dev/null)" = "$$" ] && rm -f "$LOCK_FILE"
  printf '%s\033[2J\033[H' "$C0"
  tput cnorm 2>/dev/null
  echo
  echo "  $S_BYE"
  [ "$START_TS" -gt 0 ] && echo "  $(printf "$S_BYE_RUN" "$(fmt_dur "$run")" "$NUDGES")"
  echo "  ${DIM}Made by $AUTHOR · $REPO_FULL${C0}"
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

term_size() {
  local c r
  c=$(tput cols 2>/dev/null); r=$(tput lines 2>/dev/null)
  case "$c" in ''|*[!0-9]*) ;; *) TERM_COLS=$c ;; esac
  case "$r" in ''|*[!0-9]*) ;; *) TERM_ROWS=$r ;; esac
}

main() {
  local now key rc last_scan=0 last_perm last_stats

  mkdir -p "$CONF_DIR"
  load_settings
  load_stats
  SYS_LANG=$(detect_lang)
  update_limit

  printf '\033]0;%s\007' "Roblox Anti-AFK · by $AUTHOR"
  term_size
  if [ "$TERM_COLS" -lt 100 ] || [ "$TERM_ROWS" -lt 32 ]; then
    printf '\033[8;32;100t'                       # ask Terminal for a roomier window
    sleep 0.3; term_size
  fi
  apply_lang

  check_lock
  trap cleanup INT TERM HUP
  tput civis 2>/dev/null
  printf '\033[2J'

  perm_check || permission_screen
  PERM_OK=1
  last_perm=$(date +%s)

  START_TS=$(date +%s); last_stats=$START_TS
  scan_log                                        # read the current game status first
  LOG_LIVE=1
  maybe_fetch_name
  apply_keep_awake
  new_target
  add_log "$CYN" "$S_L_START"

  while true; do
    now=$(date +%s); NOW=$now
    update_roblox "$now"
    if [ $(( now - last_scan )) -ge 3 ]; then
      scan_log; maybe_fetch_name; term_size; last_scan=$now
    fi
    if [ $(( now - last_perm )) -ge 30 ]; then
      if perm_check; then PERM_OK=1; else PERM_OK=0; fi
      last_perm=$now
    fi
    if [ $(( now - last_stats )) -ge 300 ]; then
      save_stats; last_stats=$now
    fi
    auto_nudge "$now"
    draw
    key=""
    IFS= read -rsn1 -t 1 key; rc=$?
    [ "$rc" = 0 ] && [ -z "$key" ] && key=ENTER
    handle_key "$key"
  done
}

main "$@"
