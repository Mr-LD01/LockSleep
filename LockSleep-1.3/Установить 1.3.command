#!/bin/zsh -f
# LockSleep 1.3. User-level installation, no sudo.
set -eu
umask 077
label='local.locksleep.displays'
folder="$HOME/Library/Application Support/LockSleep"
agents="$HOME/Library/LaunchAgents"
plist="$agents/$label.plist"
domain="gui/$UID"
job="$domain/$label"
log="$folder/last-start.log"
if [[ "$(/usr/bin/uname -s)" != Darwin || $UID == 0 ]]; then
    print -u2 "Запусти файл на Mac из своей учётной записи без sudo."
    exit 1
fi
if [[ -L "$folder" || -L "$plist" || -L "$log" || -L "$folder/paused.flag" || -L "$folder/watcher.js" || -L "$folder/.locksleep-installed" ]]; then
    print -u2 "Обнаружена символическая ссылка в пути установки. Установка отменена."
    exit 1
fi
/bin/mkdir -p "$folder" "$agents"
if [[ ( -e "$plist" || -e "$folder/watcher.js" ) && ! -f "$folder/.locksleep-installed" ]]; then
    print -u2 "Путь установки уже занят. Другие файлы не изменены."
    exit 1
fi
print "LockSleep 1.3  ·  Установка для текущего пользователя"
if [[ -f "$folder/watcher.js" ]]; then
    print -n "Было установлено   "
    /usr/bin/head -n 1 "$folder/watcher.js"
fi
print "Обновляю LockSleep. Удалять предыдущую версию не нужно."
print "Автозапуск при входе. Параметры сна Mac останутся прежними."
[[ -x /usr/bin/pmset ]] || { print -u2 "Не найдена системная команда pmset."; exit 1; }
stage=$(/usr/bin/mktemp -d "$folder/.setup.XXXXXXXX")
rollback_needed=0
app_swapped=0
was_loaded=0
had_marker=0
[[ ! -f "$folder/.locksleep-installed" ]] || had_marker=1
finish_setup() {
    local exit_status=$?
    if (( exit_status != 0 )); then
        print -u2 "Обновление LockSleep до 1.3 не завершено. Сохрани последние строки этого окна."
    fi
    if (( rollback_needed )); then
        print -u2 "Не удалось запустить обновление. Возвращаю прежние файлы…"
        /bin/launchctl bootout "$job" >/dev/null 2>&1 || true
        local failed=0
        if (( app_swapped )); then
            if [[ -d "$app" ]]; then /bin/mv "$app" "$stage/failed.app" || failed=1; fi
            if [[ -d "$stage/old.app" ]]; then /bin/mv "$stage/old.app" "$app" || failed=1; fi
        fi
        if [[ -f "$stage/old.js" ]]; then
            /bin/mv -f "$stage/old.js" "$folder/watcher.js" || failed=1
        else
            /bin/rm -f "$folder/watcher.js" || failed=1
        fi
        if [[ -f "$stage/old.plist" ]]; then
            /bin/mv -f "$stage/old.plist" "$plist" || failed=1
        else
            /bin/rm -f "$plist" || failed=1
        fi
        if (( failed )); then
            print -u2 "Сбой восстановления. Проверь копии в $stage"
            return 1
        fi
        if (( ! had_marker )); then
            /bin/rm -f "$folder/.locksleep-installed" "$log"
        fi
        if (( was_loaded )); then
            /bin/launchctl bootstrap "$domain" "$plist" || print -u2 "Старые файлы возвращены. Потребуется повторный вход в macOS."
        fi
    fi
    /bin/rm -f "$stage/watcher.js" "$stage/agent.plist" "$stage/paused.test" "$stage/old.js" "$stage/old.plist"
    /bin/rm -rf "$stage/LockSleep.app" "$stage/old.app" "$stage/failed.app"
    /bin/rmdir "$stage" 2>/dev/null || true
}
trap finish_setup EXIT
/bin/cat > "$stage/watcher.js" <<'WATCHER'
// LockSleep Menu 1.3 • JavaScript for Automation (JXA) • macOS
ObjC.import("Cocoa");
var watcher, timer = null, locked = false, dryRun = false, fired = 0;
var lockName = "com.apple.screenIsLocked";
var unlockName = "com.apple.screenIsUnlocked";
var waitTime = 0.85;

var lsApp, lsItem, lsButton, lsMenu, lsSwitch, lsTitle, flagPath;
var paused = false;
var fs = $.NSFileManager.defaultManager;

// A named status item with a nonzero width and a text label from the first frame.
var refreshTimer = null, tries = 0, liveCenter = null, workingDir;
function marker(name) {
    var pid = String($.NSProcessInfo.processInfo.processIdentifier);
    var data = $(pid).dataUsingEncoding($.NSUTF8StringEncoding);
    if (!fs.createFileAtPathContentsAttributes(workingDir + name, data, $()))
        throw new Error("Cannot write " + name);
}
function scheduleCheck(delay) {
    if (refreshTimer !== null) refreshTimer.invalidate;
    refreshTimer = $.NSTimer.scheduledTimerWithTimeIntervalTargetSelectorUserInfoRepeats(
        delay, watcher, "inspectLockSleep:", $(), false);
}
function onCurrentScreen() {
    var frame = lsButton.window.frame;
    var x = frame.origin.x + frame.size.width / 2, y = frame.origin.y + frame.size.height / 2;
    if (frame.size.width < 2 || frame.size.height < 2) return false;
    var displays = $.NSScreen.screens;
    for (var i = 0; i < displays.count; i++) {
        var f = displays.objectAtIndex(i).frame;
        if (x >= f.origin.x && x < f.origin.x + f.size.width &&
            y >= f.origin.y && y < f.origin.y + f.size.height) return true;
    }
    return false;
}
function inspectStatus() {
    refreshTimer = null;
    try {
        if (!lsItem) {
            makeStatusItem();
            marker("menu.ready");
            scheduleCheck(1.5);
            return;
        }
        var visible = false;
        try { visible = onCurrentScreen(); } catch (e) { console.log("Frame unavailable: " + e); }
        if (visible) {
            marker("menu.screen");
            return;
        }
        if (tries < 2) {
            tries++;
            $.NSStatusBar.systemStatusBar.removeStatusItem(lsItem);
            lsItem = null;
            makeStatusItem();
            scheduleCheck(2.0);
        } else {
            console.log("LS: menu position not confirmed");
        }
    } catch (e) {
        console.log("LockSleep menu error: " + e);
        marker("menu.error");
    }
}
function screensChanged() {
    tries = 0;
    scheduleCheck(1.8);
}

function menuRow(title, selector) {
    var row = $.NSMenuItem.alloc.init;
    row.title = title;
    if (selector) {
        row.target = watcher;
        row.action = selector;
    } else {
        row.enabled = false;
    }
    lsMenu.addItem(row);
    return row;
}
function updateIcon() {
    var caption = paused ? "LockSleep · на паузе" : "LockSleep · включён";
    var label = caption + (paused ? "\nНажми, чтобы включить" : "\nНажми, чтобы приостановить") +
        "\nПравый клик открывает меню";
    var icon;
    try {
        icon = $.NSImage.imageWithSystemSymbolNameAccessibilityDescription(
            paused ? "pause.circle" : "display", caption);
        if (!icon || !icon.size.width) throw new Error("Symbol unavailable");
        try { icon.template = true; } catch (ignored) {}
        lsButton.title = "LS";
        lsButton.imagePosition = 2;
        lsButton.image = icon;
    } catch (error) {
        lsButton.image = $();
        lsButton.title = paused ? "LS Ⅱ" : "LS";
    }
    lsButton.toolTip = label;
    lsTitle.title = caption;
    lsSwitch.state = paused ? 0 : 1;
}
function toggleEnabled() {
    var nextPaused = !paused;
    if (nextPaused) {
        fs.createFileAtPathContentsAttributes(flagPath, $.NSData.data, $());
    } else {
        fs.removeItemAtPathError(flagPath, Ref());
    }
    if (!!fs.fileExistsAtPath(flagPath) !== nextPaused) {
        lsButton.toolTip = "Не удалось сохранить настройку LockSleep";
        lsTitle.title = "Не удалось сохранить настройку";
        console.log("Unable to persist status");
        if (!dryRun) $.NSBeep();
        return;
    }
    paused = nextPaused;
    if (paused) cancelPending();
    updateIcon();
}
function itemPressed() {
    if (!dryRun) {
        var ev = lsApp.currentEvent;
        if (ev && (ev.type === 4 || (ev.modifierFlags & (1 << 18)))) {
            lsItem.popUpStatusItemMenu(lsMenu);
            return;
        }
    }
    toggleEnabled();
}
function makeStatusItem() {
    lsApp = $.NSApplication.sharedApplication;
    if (dryRun) lsApp.setActivationPolicy(1); // NSApplicationActivationPolicyAccessory
    lsItem = $.NSStatusBar.systemStatusBar.statusItemWithLength(49);
    lsButton = lsItem.button;
    lsButton.title = "LS";
    lsButton.target = watcher;
    lsButton.action = "pressedLockSleep:";
    lsButton.sendActionOn((1 << 2) | (1 << 4)); // left and right mouse up
    lsMenu = $.NSMenu.alloc.init;
    lsMenu.autoenablesItems = false;
    lsTitle = menuRow("LockSleep", null);
    lsSwitch = menuRow("Гасить экраны при блокировке", "toggleLockSleep:");
    lsMenu.addItem($.NSMenuItem.separatorItem);
    menuRow("Выйти до следующего входа", "quitLockSleep:");
    paused = !!fs.fileExistsAtPath(flagPath);
    updateIcon();
}

function cancelPending() {
    if (timer !== null) {
        timer.invalidate;
        timer = null;
    }
}
function onLock() {
    if (locked) return;
    locked = true;
    if (paused) return;
    timer = $.NSTimer.scheduledTimerWithTimeIntervalTargetSelectorUserInfoRepeats(
        waitTime, watcher, "sleepDisplays:", $(), false);
}
function onUnlock() {
    locked = false;
    cancelPending();
}
function sendDisplaySleep() {
    timer = null;
    if (!locked || paused) return;
    var task = $.NSTask.alloc.init;
    task.launchPath = dryRun ? "/usr/bin/true" : "/usr/bin/pmset";
    task.arguments = dryRun ? $([]) : $(["displaysleepnow"]);
    task.launch;
    task.waitUntilExit;
    if (task.terminationStatus !== 0) {
        console.log("LockSleep: command exited with status " + task.terminationStatus);
        return;
    }
    fired += 1;
}
function observe(center) {
    center.addObserverSelectorNameObject(watcher, "locked:", lockName, $());
    center.addObserverSelectorNameObject(watcher, "unlocked:", unlockName, $());
}
var phase = "init";
function run(argv) {
    try { return startLockSleep(argv); } catch (err) {
        console.log("LockSleep 1.3 / " + phase + " / " + err);
        if (!dryRun && workingDir) { try { marker("menu.error"); } catch (_) {} }
        throw err;
    }
}
function startLockSleep(argv) {
    if (watcher) { screensChanged(); return; }
    dryRun = !!(argv && argv[0] === "selftest");
    if (dryRun) waitTime = 0.05;
    ObjC.registerSubclass({
        name: "LSDisplayLockObserver",
        superclass: "NSObject",
        methods: {
            "inspectLockSleep:": {types: ["void", ["id"]], implementation: function(t) { inspectStatus(); }},
            "screensChangedLockSleep:": {types: ["void", ["id"]], implementation: function(note) { screensChanged(); }},
            "pressedLockSleep:": {types: ["void", ["id"]], implementation: function(sender) { itemPressed(); }},
            "toggleLockSleep:": {types: ["void", ["id"]], implementation: function(sender) { toggleEnabled(); }},
            "quitLockSleep:": {types: ["void", ["id"]], implementation: function(sender) {
                cancelPending();
                lsApp.terminate(sender);
            }},
            "locked:": {types: ["void", ["id"]], implementation: function(note) { onLock(); }},
            "unlocked:": {types: ["void", ["id"]], implementation: function(note) { onUnlock(); }},
            "sleepDisplays:": {types: ["void", ["id"]], implementation: function(t) { sendDisplaySleep(); }}
        }
    });
    watcher = $.LSDisplayLockObserver.alloc.init;
    flagPath = dryRun ? argv[1] : ObjC.unwrap($.NSHomeDirectory()) + "/Library/Application Support/LockSleep/paused.flag";
    if (!flagPath) throw new Error("No settings path");
    workingDir = ObjC.unwrap($.NSHomeDirectory()) + "/Library/Application Support/LockSleep/";
    phase = "macOS lock observer";
    liveCenter = $.NSDistributedNotificationCenter.defaultCenter;
    observe(liveCenter);
    if (dryRun) {
        liveCenter.removeObserver(watcher);
        phase = "status button";
        makeStatusItem();
        phase = "toggle and lock test";
    }
    var loop = $.NSRunLoop.currentRunLoop;
    if (dryRun) {
        // In-process notifications only. No real locking or power changes.
        var local = $.NSNotificationCenter.defaultCenter;
        observe(local);
        lsApp.sendActionToFrom("pressedLockSleep:", watcher, lsButton);
        if (!paused || !fs.fileExistsAtPath(flagPath)) throw new Error("Pause test failed");
        local.postNotificationNameObject(lockName, $());
        if (timer !== null) throw new Error("A timer was started while paused");
        local.postNotificationNameObject(unlockName, $());
        lsApp.sendActionToFrom("toggleLockSleep:", watcher, lsSwitch);
        if (paused || fs.fileExistsAtPath(flagPath)) throw new Error("Resume test failed");
        local.postNotificationNameObject(lockName, $());
        local.postNotificationNameObject(unlockName, $());
        loop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.15));
        if (fired !== 0 || locked) throw new Error("Cancellation test failed");
        local.postNotificationNameObject(lockName, $());
        loop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.25));
        if (fired !== 1) throw new Error("Observer test failed");
        local.removeObserver(watcher);
        $.NSStatusBar.systemStatusBar.removeStatusItem(lsItem);
        return "OK";
    }
    phase = "menu setup";
    try {
        $.NSNotificationCenter.defaultCenter.addObserverSelectorNameObject(
            watcher, "screensChangedLockSleep:", $.NSApplicationDidChangeScreenParametersNotification, $());
    } catch (err) { console.log("Displays: " + err); }
    scheduleCheck(0.9);
}
WATCHER
print "Проверяю системную подписку на блокировку, значок и переключатель…"
if ! result=$(/usr/bin/osascript -l JavaScript "$stage/watcher.js" selftest "$stage/paused.test") || [[ "$result" != OK ]]; then
    print -u2 "Встроенная проверка не пройдена. Автозапуск не изменён."
    exit 1
fi
app="$folder/LockSleep.app"
if [[ -L "$app" || ( -e "$app" && ! -f "$app/Contents/Resources/LockSleepMenu.version" ) ]]; then
    print -u2 "На месте приложения уже находится другой файл. Обновление отменено."
    exit 1
fi
print "Собираю приложение LockSleep для строки меню…"
build="$stage/LockSleep.app"
/usr/bin/osacompile -l JavaScript -s -o "$build" "$stage/watcher.js"
info="$build/Contents/Info.plist"
set_field() {
    /usr/bin/plutil -replace "$1" "$2" "$3" "$info" 2>/dev/null || /usr/bin/plutil -insert "$1" "$2" "$3" "$info"
}
set_field CFBundleIdentifier -string local.locksleep.menubar
set_field CFBundleName -string LockSleep
set_field CFBundleDisplayName -string LockSleep
set_field CFBundleShortVersionString -string 1.3
set_field CFBundleVersion -string 13
set_field LSUIElement -bool YES
print '1.3' > "$build/Contents/Resources/LockSleepMenu.version"
/usr/bin/codesign --force --sign - "$build"
/usr/bin/codesign --verify "$build"
[[ -x "$build/Contents/MacOS/applet" ]] || { print -u2 'macOS не создала исполняемый файл приложения.'; exit 1; }
tempplist="$stage/agent.plist"
/bin/cat > "$tempplist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>local.locksleep.displays</string>
<key>ProgramArguments</key><array>
<string>executable</string>
</array>
<key>LimitLoadToSessionType</key><string>Aqua</string>
<key>RunAtLoad</key><true/>
<key>StandardErrorPath</key><string>log</string>
</dict></plist>
PLIST
/usr/bin/plutil -replace ProgramArguments.0 -string "$app/Contents/MacOS/applet" "$tempplist"
/usr/bin/plutil -replace StandardErrorPath -string "$log" "$tempplist"
/usr/bin/plutil -lint -s "$tempplist"
if [[ -f "$folder/watcher.js" ]]; then /bin/cp -p "$folder/watcher.js" "$stage/old.js"; fi
if [[ -f "$plist" ]]; then /bin/cp -p "$plist" "$stage/old.plist"; fi
if /bin/launchctl print "$job" >/dev/null 2>&1; then
    [[ -f "$stage/old.plist" ]] || { print -u2 "Имя службы занято. Установка отменена."; exit 1; }
    /bin/launchctl bootout "$job"
    was_loaded=1
fi
rollback_needed=1
if [[ -d "$app" ]]; then /bin/mv "$app" "$stage/old.app"; fi
app_swapped=1
/bin/mv "$build" "$app"
/bin/rm -f "$folder/menu.ready" "$folder/menu.screen" "$folder/menu.error"
/usr/bin/touch "$folder/.locksleep-installed"
/bin/mv -f "$stage/watcher.js" "$folder/watcher.js"
/bin/mv -f "$tempplist" "$plist"
: > "$log"
for try_no in {1..5}; do
    if /bin/launchctl bootstrap "$domain" "$plist"; then break; fi
    /bin/sleep 0.4
done
print "Жду, пока macOS разместит значок LS…"
for attempt in {1..60}; do
    [[ ! -e "$folder/menu.error" ]] || break
    if [[ -f "$folder/menu.ready" && ( -f "$folder/menu.screen" || "$attempt" -ge 42 ) ]]; then
        service_pid=$(/bin/launchctl print "$job" 2>/dev/null | /usr/bin/awk '$1=="pid" && $2=="=" {print $3;exit}')
        if [[ "$service_pid" == <-> && "$service_pid" == "$(<"$folder/menu.ready")" ]]; then
            rollback_needed=0
            print "LockSleep 1.3 запущен (PID $service_pid). Подписка на блокировку подключена."
            if [[ -f "$folder/paused.flag" ]]; then
                print "ПАУЗА. Нажми LS или открой Переключить.command для включения."
            else
                print "ВКЛЮЧЕНО. Проверь блокировку Control + Command + Q."
            fi
            if [[ -f "$folder/menu.screen" ]]; then
                print "Окно кнопки LS находится в пределах одного из экранов."
            else
                print "macOS создала кнопку LS, но её положение на экране не подтверждено."
            fi
            print "Если LS не виден, в Системных настройках → Строка меню проверь разрешение для LockSleep."
            print "Левый клик — пауза или возобновление. Правый клик — меню."
            exit 0
        fi
        break
    fi
    /bin/sleep 0.25
done
print -u2 "Не удалось подтвердить создание кнопки LS."
/usr/bin/tail -n 8 "$log"
exit 1
