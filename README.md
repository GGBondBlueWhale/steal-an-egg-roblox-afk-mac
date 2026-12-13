# 🥚 Steal An Egg AFK for Mac · Roblox Anti-AFK for macOS

**Stay in your Steal An Egg server for hours on a Mac without getting kicked for being idle.** Your pets keep earning and your treadmill keeps training while you're away. It runs in the background, never switches windows, and works in **any Roblox game**.

**English** · [简体中文](README.zh-CN.md) · [繁體中文 · Español · Português · Français · Deutsch · Русский · 日本語 · 한국어 · Bahasa Indonesia](#other-languages)

### [⬇️ Download for Mac (free)](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest)

![Steal An Egg AFK panel running on macOS](docs/screenshot.jpg)

- 🥚 **Made and tested with Steal An Egg.** It ran for 10+ hours on the treadmill without a single kick.
- 🍎 **Mac only, nothing to install.** Double-click and go. It uses only tools built into macOS.
- 🫥 **Runs in the background.** Roblox can sit behind other apps or on another desktop. No window switching, so you can keep using your Mac.
- 🎥 **Turns the camera like a person.** By default most moves are smooth camera turns, each with its own angle, speed curve and pause; the rest are quick ← → taps. Choose the mix in Settings.
- 🧑 **Human-like.** The wait, how far and how fast the camera turns, and the taps change every time, always well inside Roblox's 20-minute limit.
- 🛡️ **Not an executor or exploit.** It only sends ← → (Roblox's own camera keys) to Roblox. No injected scripts, no game files or memory touched.
- 📊 **Live panel.** In game or disconnected (and why), time connected, idle bar, next press, run time and your record.
- 🔔 Disconnect alerts · ☕ keeps your Mac awake · 🌍 11 languages

## Quick start

1. **Download** `Roblox-AntiAFK.zip` from [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest) and unzip it.
2. **Double-click** `Roblox-AntiAFK.command`.
   If macOS says it can't verify the developer: System Settings → Privacy & Security → scroll down → **Open Anyway**.
3. **Allow Terminal** when asked: System Settings → Privacy & Security → Accessibility → turn on **Terminal**.
4. **Join Steal An Egg** (or any game), get on your treadmill and leave the panel open. That's it.

| Key | What it does |
| --- | --- |
| `P` | Pause / resume |
| `T` | Do one move now (to test) |
| `S` | Settings |
| `L` | Language |
| `H` | Built-in help |
| `Q` | Quit |

## How it works

- Roblox kicks you after **20 minutes** without keyboard or mouse input.
- When Roblox has had no input for about **15 minutes** (5, 10, 15 or 18 in Settings), the tool sends ← → straight to the Roblox app: it turns the camera to one side and back, or taps a few times. Your character doesn't walk, so it stays on the treadmill.
- While you're playing, it stays out of the way. It only steps in when you're AFK.

### Camera turns and taps

- **Motion** (`S` → `3`): camera turns only, taps only, or a mix in 10% steps (`←` `→` adjust it). The default is **80% camera turns, 20% taps**.
- **Camera turn:** one or two looks to a random side, each about 15–60°. A turn is a train of short ← → pulses whose lengths rise and fall, so it speeds up and slows down like a hand on the keys, with a different speed curve every time. Sometimes it overshoots a little and corrects. Then it turns back, so the view ends up where it started.
- **Taps:** 1–3 pairs of quick ← → taps, each held 50–150 ms, with random pauses.

### Human-like mode (on by default)

- With the default 15 minutes, each move comes at a random moment between **13.5 and 15.8 minutes** of no input. It is never later than 18.5 minutes, even with the 18-minute setting.
- The angle, speed, pauses and taps are random every time, as described above.
- Turn it off in Settings (`S` → `2`) for fixed behaviour: exactly every N minutes, with fixed-size moves.
- **Why not the mouse?** Roblox ignores mouse input sent to it while it's in the background (we tested it), and a click could buy or sell something in Steal An Egg. ← → are Roblox's own camera keys, so the camera turns use them.

## Works with other Roblox games

Nothing in it is tied to one game. It reads the game's name from Roblox's own log and shows it in the panel. Any game where turning the camera a little is harmless works: simulators, tycoons, "Steal a …" games, AFK farms and hangouts.

| Game | Status |
| --- | --- |
| Steal An Egg | ✅ Tested for 10+ hours |
| Your game? | [Open an issue](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/issues) and tell us how it went |

## FAQ

- **Is this a cheat or an executor script?** No. It doesn't inject anything into Roblox and doesn't give you anything the game doesn't. It just keeps you from being kicked for idling, as if you tapped a key every 15 minutes yourself.
- **Can I get banned?** It only presses arrow keys like a person would, but some games forbid AFK tools. Use it at your own risk.
- **Windows?** No. This is a Mac tool.
- **Laptop?** Keep it plugged in with the lid open. Closing the lid puts the Mac to sleep and Roblox disconnects.
- **Can Roblox be minimized?** Not tested. Put Roblox on another desktop instead.
- **How do I stop it?** Press `Q` or close the window. Nothing keeps running afterwards.
- **"You do not have appropriate access privileges"?** In Terminal, type `chmod +x `, drag the file in and press Return.

## Other languages

The panel and its help come in all of these. It follows your Mac's language (English if yours isn't listed); press `L` to choose another.

<details><summary>繁體中文</summary>

在 Mac 上玩 **Steal An Egg** 掛機不被踢：Roblox 大約 15 分鐘沒收到操作時，自動幫你轉動視角再轉回來，或輕按幾下 ← →（預設 80% 轉視角，可在設定調整；模擬真人，時間、角度、速度都隨機）。在背景執行、不切換視窗，所有 Roblox 遊戲都能用。

1. 到 [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest) 下載 `Roblox-AntiAFK.zip`，解壓縮後按兩下 `Roblox-AntiAFK.command`。
2. 第一次使用時，到「系統設定 → 隱私權與安全性 → 輔助使用」開啟「終端機」。
3. 進入遊戲，讓面板視窗一直開著就好。
</details>

<details><summary>Español</summary>

AFK en **Steal An Egg** en Mac sin que te expulsen: cuando Roblox lleva unos 15 minutos sin actividad, gira la cámara y la devuelve, o pulsa ← → por ti (80% giros por defecto, ajustable; como una persona: momento, ángulo y velocidad aleatorios). Funciona en segundo plano, sin cambiar de ventana, en cualquier juego de Roblox.

1. Descarga `Roblox-AntiAFK.zip` desde [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest), descomprímelo y haz doble clic en `Roblox-AntiAFK.command`.
2. La primera vez, activa Terminal en Ajustes del Sistema → Privacidad y seguridad → Accesibilidad.
3. Entra al juego y deja la ventana del panel abierta.
</details>

<details><summary>Português</summary>

Fique AFK no **Steal An Egg** no Mac sem ser expulso: quando o Roblox fica uns 15 minutos sem atividade, ele gira a câmera e volta, ou aperta ← → por você (80% giros por padrão, ajustável; como uma pessoa: momento, ângulo e velocidade aleatórios). Funciona em segundo plano, sem trocar de janela, em qualquer jogo do Roblox.

1. Baixe `Roblox-AntiAFK.zip` em [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest), descompacte e dê dois cliques em `Roblox-AntiAFK.command`.
2. Na primeira vez, ative o Terminal em Ajustes do Sistema → Privacidade e Segurança → Acessibilidade.
3. Entre no jogo e deixe a janela do painel aberta.
</details>

<details><summary>Français</summary>

Restez AFK dans **Steal An Egg** sur Mac sans être expulsé : quand Roblox n'a reçu aucune action depuis environ 15 minutes, l'outil tourne la caméra puis la ramène, ou appuie sur ← → pour vous (80 % de rotations par défaut, réglable ; comme un humain : moment, angle et vitesse aléatoires). En arrière-plan, sans changer de fenêtre, dans tous les jeux Roblox.

1. Téléchargez `Roblox-AntiAFK.zip` depuis [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest), décompressez-le et double-cliquez sur `Roblox-AntiAFK.command`.
2. La première fois, activez Terminal dans Réglages Système → Confidentialité et sécurité → Accessibilité.
3. Rejoignez le jeu et laissez la fenêtre du panneau ouverte.
</details>

<details><summary>Deutsch</summary>

In **Steal An Egg** auf dem Mac AFK bleiben, ohne gekickt zu werden: Hat Roblox etwa 15 Minuten keine Eingabe bekommen, dreht das Tool die Kamera zur Seite und zurück oder tippt ← → für dich (standardmäßig 80 % Kameradrehungen, einstellbar; menschlich: Zeitpunkt, Winkel und Tempo zufällig). Läuft im Hintergrund, ohne Fensterwechsel, in jedem Roblox-Spiel.

1. `Roblox-AntiAFK.zip` unter [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest) laden, entpacken und `Roblox-AntiAFK.command` doppelklicken.
2. Beim ersten Mal Terminal unter Systemeinstellungen → Datenschutz & Sicherheit → Bedienungshilfen einschalten.
3. Dem Spiel beitreten und das Fenster offen lassen.
</details>

<details><summary>Русский</summary>

AFK в **Steal An Egg** на Mac без кика: если Roblox около 15 минут не получал действий, программа поворачивает камеру в сторону и обратно или нажимает ← → за вас (по умолчанию 80% — повороты камеры, можно изменить; как человек: время, угол и скорость случайные). Работает в фоне, без переключения окон, в любой игре Roblox.

1. Скачайте `Roblox-AntiAFK.zip` в [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest), распакуйте и дважды щёлкните `Roblox-AntiAFK.command`.
2. В первый раз включите Терминал: Системные настройки → Конфиденциальность и безопасность → Универсальный доступ.
3. Зайдите в игру и оставьте окно панели открытым.
</details>

<details><summary>日本語</summary>

Mac で **Steal An Egg** を放置してもキックされません。Roblox が約 15 分操作されていないと、視点を横に回して戻すか、← → を軽く押します（標準は視点 80%、設定で変更可。人間らしく、タイミング・角度・速さはランダム）。バックグラウンドで動き、ウインドウは切り替わりません。どの Roblox ゲームでも使えます。

1. [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest) から `Roblox-AntiAFK.zip` をダウンロードして展開し、`Roblox-AntiAFK.command` をダブルクリック。
2. 初回は「システム設定 → プライバシーとセキュリティ → アクセシビリティ」でターミナルをオン。
3. ゲームに入り、パネルのウインドウを開いたままにするだけです。
</details>

<details><summary>한국어</summary>

Mac에서 **Steal An Egg** 잠수해도 강퇴되지 않습니다. Roblox에 약 15분 동안 입력이 없으면 시점을 옆으로 돌렸다 되돌리거나 ← → 를 대신 눌러 줍니다(기본 시점 회전 80%, 설정에서 변경 가능; 사람처럼 시간·각도·속도 무작위). 백그라운드에서 동작하고 창을 전환하지 않으며, 모든 Roblox 게임에서 쓸 수 있습니다.

1. [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest)에서 `Roblox-AntiAFK.zip`을 받아 압축을 풀고 `Roblox-AntiAFK.command`를 더블 클릭하세요.
2. 처음에는 시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용에서 터미널을 켜세요.
3. 게임에 들어가서 패널 창을 열어 두면 됩니다.
</details>

<details><summary>Bahasa Indonesia</summary>

AFK di **Steal An Egg** di Mac tanpa dikeluarkan: kalau Roblox sekitar 15 menit tidak dapat input, alat ini memutar kamera ke samping lalu kembali, atau menekan ← → untukmu (bawaan 80% putar kamera, bisa diubah; seperti manusia: waktu, sudut, dan kecepatan acak). Jalan di latar belakang, tanpa pindah jendela, di game Roblox apa pun.

1. Unduh `Roblox-AntiAFK.zip` dari [Releases](https://github.com/GGBondBlueWhale/steal-an-egg-roblox-afk-mac/releases/latest), ekstrak, lalu klik dua kali `Roblox-AntiAFK.command`.
2. Pertama kali, nyalakan Terminal di Pengaturan Sistem → Privasi & Keamanan → Aksesibilitas.
3. Masuk ke game dan biarkan jendela panel tetap terbuka.
</details>

Want your language added, or spotted a mistake? Translations are welcome: copy `lang_en` and `help_en` in the script and send a pull request.

## Technical details

- ← → key events are posted to the Roblox process with `CGEventPostToPid` (JavaScript for Automation), so no window has to be in front.
- Roblox turns the camera at a fixed speed while ← or → is held. A camera turn is a train of pulses with rising and falling hold times, and the tool keeps a running total of the net turn, so the view always comes back to about where it started and never drifts away.
- Idle time comes from the system's input idle timer while Roblox is in front.
- Game status (joined, home screen, disconnected and the reason code) is read from Roblox's own log in `~/Library/Logs/Roblox`.
- Settings and your run-time record are kept in `~/Library/Application Support/Roblox-AntiAFK`.
- One Bash file, built-in macOS tools only: `osascript`, `lsappinfo`, `ioreg`, `caffeinate`.

## Disclaimer

Not affiliated with Roblox Corporation or the makers of Steal An Egg. Some games don't allow AFK tools. Use at your own risk.

Made by **[GGBondBlueWhale](https://github.com/GGBondBlueWhale)** · MIT License · ⭐ Star the repo if it kept your egg run going!
