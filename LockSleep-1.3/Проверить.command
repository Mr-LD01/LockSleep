#!/bin/zsh -f
# Read-only diagnostic. No start, stop or settings changes.
base="$HOME/Library/Application Support/LockSleep"
job="gui/$UID/local.locksleep.displays"
ver='неизвестна'
if [[ -r "$base/watcher.js" ]]; then
    ver=$(/usr/bin/head -n 1 "$base/watcher.js" | /usr/bin/awk '{print ($3=="Menu" ? $4 : $3)}')
fi
print "LockSleep   $ver"
if ! info=$(/bin/launchctl print "$job" 2>/dev/null); then
    print "НЕ ЗАПУЩЕН через автозапуск. Служба не загружена."
    exit 0
fi
state=$(print -r -- "$info" | /usr/bin/awk '$1=="state" && $2=="=" {print $3;exit}')
pid=$(print -r -- "$info" | /usr/bin/awk '$1=="pid" && $2=="=" {print $3;exit}')
if [[ "$state" != running || "$pid" != <-> ]]; then
    print "НЕ ЗАПУЩЕН. Автоматическое выключение экранов через эту службу не работает."
    print -r -- "$info" | /usr/bin/awk '$1=="last" && $2=="exit" {print;exit}'
    if [[ -r "$base/last-start.log" ]]; then
        /usr/bin/tail -n 4 "$base/last-start.log" | /usr/bin/sed -E 's@/Users/[^/]+/@~/@g'
    fi
    exit 0
fi
print "Служба запущена (PID $pid)."
if [[ "$ver" == '1.3' ]]; then
    current_marker() {
        [[ -f "$base/$1" && "$(<"$base/$1")" == "$pid" ]]
    }
    if current_marker menu.error; then
        print "При запуске интерфейса произошла ошибка. Проверь журнал запуска."
    elif ! current_marker menu.ready; then
        print "Готовность не подтверждена. Повтори проверку через 5 секунд."
        exit 0
    elif current_marker menu.screen; then
        print "Кнопка LS создана. Координаты находятся в пределах экрана."
    else
        print "Кнопка LS создана. Видимость не подтверждена."
    fi
elif [[ "$ver" == 1.0 ]]; then
    print "В этой версии нет значка. Статус обработчика не проверяется."
    exit 0
fi
if [[ -f "$base/paused.flag" ]]; then
    print "ПАУЗА. Гашение при блокировке отключено в настройках."
else
    print "Гашение при блокировке включено в настройках."
fi
