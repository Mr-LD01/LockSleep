# LockSleep 1.3 for macOS

**English** · [Русский](./README.md)

**Press Control + Command + Q to lock your Mac.** About a second later, LockSleep puts all connected displays to sleep without putting the Mac itself to sleep.

If your Mac mini runs Home Assistant overnight, downloads files, or renders video, you can leave it working without switching off each monitor by hand. LockSleep also works when you choose **Lock Screen** from the Apple menu.

### Keep your Mac mini running overnight

LockSleep leaves your Mac’s power settings unchanged. To keep your Mac mini awake after the displays turn off, go to **Apple menu → System Settings → Energy** and enable **Prevent automatic sleeping when the display is off**. [Apple’s guide to sleep settings](https://support.apple.com/en-us/guide/mac-help/mchlp1168/mac)

## Install and test

The installer, menu, and scripts in version 1.3 are in Russian. The filenames below match what you’ll see in Finder.

1. [**Download LockSleep for macOS (ZIP)**](https://github.com/Mr-LD01/LockSleep/archive/refs/heads/main.zip) and unzip it.
2. Open the [LockSleep-1.3 folder](./LockSleep-1.3/) and double-click **Установить 1.3.command** (Install). If you’re upgrading, you can install over the previous version.
3. Wait for **LockSleep 1.3 запущен** (LockSleep 1.3 is running) and a process ID. You can now close Terminal. LockSleep starts automatically when you log in.
4. Press **⌃⌘Q**, release the keys, and keep the mouse still. The displays should go to sleep. Press **Shift** to wake them.

The installer uses built-in macOS tools to build and sign the app locally. It has no Apple Developer ID signature. If macOS blocks the installer, review the [source code](./LockSleep-1.3/Установить%201.3.command) before allowing it to open. Leave system security protections enabled.

## Controls

| Action | What happens |
| --- | --- |
| Click **LS** in the menu bar | Pause or resume automatic display sleep on lock. Your choice survives a restart. |
| Right-click **LS** | Open the menu. You can quit LockSleep until your next login. |
| Run **Проверить.command** (Check) | Show the version, service status, and pause state without changing anything. |
| Run **Переключить.command** (Toggle) | Switch between paused and active, then restart the service. This works even if **LS** is hidden. |
| Run **Запустить.command** (Start) | Start LockSleep again after quitting. |
| Run **Удалить.command** (Uninstall) | Stop the service and remove the app, settings, and login agent. |

While paused, macOS uses its usual display sleep timer. If **LS** is missing, run **Проверить.command**. If the service is running, check **System Settings → Menu Bar → Allow in the Menu Bar** for LockSleep, if available.

## How it works

LockSleep listens for macOS session lock notifications. After a 0.85-second delay, it runs `/usr/bin/pmset displaysleepnow` once. Unlocking during that delay cancels the request. The displays enter standby and remain connected to power.

The [installer](./LockSleep-1.3/Установить%201.3.command) contains the zsh installation script and the JavaScript for Automation source. LockSleep does not log keystrokes, capture screen contents, or send data over the network.

- App and settings — `~/Library/Application Support/LockSleep/`
- Login agent — `~/Library/LaunchAgents/local.locksleep.displays.plist`

## If a display stays on

Display sleep depends on macOS notifications and how your monitors and dock handle standby. To test the displays independently, run `pmset displaysleepnow` in Terminal. This immediately asks all displays to sleep. If you [report an issue](https://github.com/Mr-LD01/LockSleep/issues), include your macOS version, how each monitor is connected, and the test result. Remove personal details from any logs.
