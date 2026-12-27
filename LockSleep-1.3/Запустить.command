#!/bin/zsh -f
set -eu
label='local.locksleep.displays'
domain="gui/$UID"
plist="$HOME/Library/LaunchAgents/$label.plist"
if [[ ! -f "$HOME/Library/Application Support/LockSleep/.locksleep-installed" || ! -f "$plist" ]]; then
    print -u2 "Сначала запусти Установить 1.3.command."
    exit 1
fi
if /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
    /bin/launchctl kickstart "$domain/$label"
else
    /bin/launchctl bootstrap "$domain" "$plist"
fi
/bin/sleep 1
if /bin/launchctl print "$domain/$label" 2>/dev/null | /usr/bin/grep -q 'state = running'; then
    print "LockSleep работает. Текущий режим виден в строке меню."
else
    print -u2 "Не удалось подтвердить запуск. Попробуй повторить установку."
    exit 1
fi
