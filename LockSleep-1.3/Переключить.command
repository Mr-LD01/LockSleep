#!/bin/zsh -f
set -eu
umask 077
base="$HOME/Library/Application Support/LockSleep"
flag="$base/paused.flag"
job="gui/$UID/local.locksleep.displays"
if [[ -L "$base" || -L "$flag" || ! -f "$base/.locksleep-installed" || ! -f "$base/LockSleep.app/Contents/Resources/LockSleepMenu.version" ]]; then
  print -u2 "Сначала установи LockSleep 1.3."
  exit 1
fi
if [[ -f "$flag" ]]; then
  /bin/rm -f "$flag"
  mode="включено"
else
  : > "$flag"
  mode="на паузе"
fi
print "Автоматическое отключение экранов — $mode."
/bin/launchctl kickstart -k "$job" || { print -u2 "Выбор сохранён. Запусти Запустить.command для перезапуска."; exit 1; }
