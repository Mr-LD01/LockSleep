#!/bin/zsh -f
set -eu
label='local.locksleep.displays'
folder="$HOME/Library/Application Support/LockSleep"
plist="$HOME/Library/LaunchAgents/$label.plist"
job="gui/$UID/$label"
if [[ "$(/usr/bin/uname -s)" != Darwin || $UID == 0 || -L "$folder" || -L "$plist" ]]; then
    print -u2 "Проверь путь установки и запусти файл на Mac без sudo."
    exit 1
fi
if [[ ! -f "$folder/.locksleep-installed" ]]; then
    print "Установка LockSleep не найдена. Ничего не удалено."
    exit 0
fi
if /bin/launchctl print "$job" >/dev/null 2>&1; then
    /bin/launchctl bootout "$job"
fi
if [[ ! -L "$folder/LockSleep.app" && -f "$folder/LockSleep.app/Contents/Resources/LockSleepMenu.version" ]]; then
    /bin/rm -rf "$folder/LockSleep.app"
fi
/bin/rm -f "$folder/menu.screen" "$folder/menu.ready" "$folder/menu.error"
/bin/rm -f "$plist" "$folder/watcher.js" "$folder/last-start.log" "$folder/paused.flag" "$folder/.locksleep-installed"
/bin/rmdir "$folder" 2>/dev/null || true
print "LockSleep удалён. Автозапуск отключён. Окно можно закрыть."
