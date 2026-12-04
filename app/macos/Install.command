#!/bin/bash
set -eu
umask 077

here=$(cd -P -- "$(dirname -- "$0")" && pwd)
base="$HOME/Library/Application Support/Sorvelune/macOS"
apps="$HOME/Applications"
launcher="$apps/Codex - Krul Tepes.app"
previous="$apps/.Sorvelune-previous.app"
app_id=org.sorvelune.codex-launcher

fail() { printf '%s\n' "$*" >&2; exit 1; }

menu() {
    /usr/bin/osascript -l JavaScript <<'JS'
const app = Application.currentApplication();
app.includeStandardAdditions = true;
ObjC.import('Foundation');
const ru = ObjC.unwrap($.NSLocale.preferredLanguages.firstObject).startsWith('ru');
const choices = ru ? [
    'Установить ярлык Codex', 'Применить обои рабочего стола', 'Установить ярлык и обои',
    'Скопировать палитру «Бархат»', 'Скопировать палитру «Бумага»',
    'Вернуть прежнее оформление Codex', 'Вернуть прежние обои', 'Вернуть всё прежнее оформление',
    'Фон в Codex Web (Chrome или Edge)', 'Фон в Codex CLI (kitty)',
    'Убрать фон Codex Web', 'Убрать ярлык Codex CLI',
    'Добавить портрет в окно Codex для Mac', 'Убрать портрет из окна Codex для Mac'
] : [
    'Install the Codex launcher', 'Apply the desktop wallpaper', 'Install both',
    'Copy the Velvet palette', 'Copy the Paper palette',
    'Restore Codex', 'Restore desktop wallpaper', 'Restore everything',
    'Backdrop for Codex Web (Chrome or Edge)', 'Backdrop for Codex CLI (kitty)',
    'Remove Codex Web backdrop', 'Remove Codex CLI launcher',
    'Show the portrait in the Mac Codex window', 'Remove the portrait from the Mac Codex window'
];
const selected = app.chooseFromList(choices, {withTitle:'Sorvelune · Krul Tepes',
    withPrompt:ru ? 'Что настроить на этом Mac?' : 'What would you like to change on this Mac?'});
selected ? ['install codex','install desktop','install both','palette dark','palette light',
    'restore codex','restore desktop','restore all','install web','install terminal',
    'restore web','restore terminal','install portrait','restore portrait'][choices.indexOf(selected[0])] : 'cancel';
JS
}

[ "$(uname -s)" = Darwin ] || fail 'Open this installer on macOS.'
interactive=false
if [ "$#" -eq 0 ]; then
    interactive=true
    choice=$(menu) || exit 1
    [ "$choice" != cancel ] || exit 0
    set -- ${choice% *} ${choice##* }
fi
if [ "$1" = check ] && [ "$#" -eq 1 ]; then
    scratch=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/sorvelune-check.XXXXXXXX")
    trap 'rm -rf -- "$scratch"' EXIT
    /usr/bin/osacompile -l JavaScript -o "$scratch/check.scpt" "$here/launcher.js"
    /usr/bin/osacompile -l JavaScript -o "$scratch/desktop.scpt" "$here/desktop.js"
    for asset in intro/index.html intro/media/images.js intro/webkit.js crest.icns desktop-wallpaper.png palettes/velvet-dark.txt palettes/paper-light.txt browser-backdrop/{manifest.json,route.js,toggle.js,backdrop.css,chat-backdrop.jpg} terminal/{terminal.command,chat-backdrop.jpg} native-backdrop/{native-backdrop,chat-backdrop.jpg}; do
        [ -s "$here/$asset" ] || fail "Missing packaged file: $asset"
    done
    printf 'Sorvelune macOS package OK.\n'
    exit 0
fi
if [ "$1" = verify-intro ] && [ "$#" -eq 1 ]; then
    [ -s "$launcher/Contents/Resources/intro/index.html" ] || fail 'Install the launcher first.'
    exec /usr/bin/osascript -l JavaScript "$here/launcher.js" verify-intro "$launcher/Contents/Resources/intro"
fi
if [ "$1" = verify-portrait ] && [ "$#" -eq 1 ]; then
    exec /usr/bin/osascript -l JavaScript "$here/launcher.js" verify-portrait
fi
mode=dark
if [ "$#" -eq 3 ]; then
    case "$1:$2:$3" in
        install:codex:light|install:both:light|install:codex:dark|install:both:dark) mode=$3; set -- "$1" "$2" ;;
        *) fail 'A palette can be selected when installing Codex: dark or light.' ;;
    esac
fi
[ "$#" -eq 2 ] || fail 'Usage: Install.command {install|restore} {codex|desktop|both|portrait|web|terminal}, restore all, palette {dark|light}, or check'
action=$1
part=$2
case "$action:$part" in
    palette:dark|palette:light)
        case "$part" in dark) preset=velvet-dark.txt ;; light) preset=paper-light.txt ;; esac
        /usr/bin/pbcopy < "$here/palettes/$preset"
        printf 'Palette copied. Import it in Codex > Settings > Appearance.\n'
        exit 0 ;;
    install:codex|install:desktop|install:both|install:web|install:terminal|install:portrait|restore:codex|restore:desktop|restore:both|restore:web|restore:terminal|restore:portrait|restore:all) ;;
    *) fail 'Unknown action or component.' ;;
esac
[ "$EUID" -ne 0 ] || fail 'Run as the macOS user who will use Sorvelune.'
[ ! -L "$base" ] || fail 'The Sorvelune data folder is a symbolic link.'
mkdir -p "$base"
lock="$base/setup.lock"
/usr/bin/shlock -f "$lock" -p "$$" || fail 'Another Sorvelune operation is running.'
stage=''
cleanup() {
    if [ -n "$stage" ]; then rm -rf -- "$stage"; fi
    rm -f -- "$lock"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

managed() {
    [ ! -L "$1" ] && [ -f "$1/Contents/Resources/sorvelune-owner" ] &&
        [ "$(cat "$1/Contents/Resources/sorvelune-owner")" = "$app_id" ]
}
prepare_app_folder() {
    mkdir -p "$apps"
    if [ -e "$launcher" ] || [ -L "$launcher" ]; then
        managed "$launcher" || fail "Another application already uses $launcher."
    fi
    if [ -e "$previous" ] || [ -L "$previous" ]; then
        managed "$previous" || fail "Another application uses $previous."
        if [ -d "$launcher" ]; then rm -rf -- "$previous"; else mv -- "$previous" "$launcher"; fi
    fi
}
install_app() {
    prepare_app_folder
    stage=$(/usr/bin/mktemp -d "$apps/.sorvelune.XXXXXXXX")
    next="$stage/Codex - Krul Tepes.app"
    /usr/bin/osacompile -l JavaScript -o "$next" "$here/launcher.js"
    res="$next/Contents/Resources"
    /usr/bin/ditto "$here/intro" "$res/intro"
    /usr/bin/ditto "$here/palettes" "$res/palettes"
    cp "$here/LICENSE" "$here/CREDITS.md" "$res/"
    cp "$here/crest.icns" "$res/applet.icns"
    # Newer applet templates also carry an icon catalog, which takes precedence.
    rm -f -- "$res/Assets.car"
    printf '%s\n' "$app_id" > "$res/sorvelune-owner"
    plist="$next/Contents/Info.plist"
    if /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist" >/dev/null 2>&1; then
        /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $app_id" "$plist"
    else
        /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string $app_id" "$plist"
    fi
    /usr/bin/codesign --force --sign - "$next"
    /usr/bin/codesign --verify "$next"
    if [ -d "$launcher" ]; then mv -- "$launcher" "$previous"; fi
    if ! mv -- "$next" "$launcher"; then
        if [ -d "$previous" ]; then mv -- "$previous" "$launcher"; fi
        fail 'Could not move the launcher into Applications.'
    fi
    if [ -d "$previous" ]; then rm -rf -- "$previous"; fi
    rmdir "$stage"
    stage=''
    printf 'Installed %s\n' "$launcher"
}
restore_app() {
    prepare_app_folder
    if [ -d "$launcher" ]; then rm -rf -- "$launcher"; fi
}

change_palette() {
    local operation=$1 interpreter='' status=2
    if [ "$operation" = restore ] && [ ! -f "$base/appearance-before.json" ]; then return 0; fi
    interpreter=$(command -v python3 || true)
    if [ "$interpreter" = /usr/bin/python3 ] && ! /usr/bin/xcode-select -p >/dev/null 2>&1; then
        interpreter=''
    fi
    if [ -n "$interpreter" ] && "$interpreter" -c 'import sys; sys.exit(sys.version_info < (3, 9))'; then
        if "$interpreter" "$base/appearance.py" "$operation" "$base" "$here/palettes" "$mode"; then return 0; else status=$?; fi
    fi
    if [ "$operation" = apply ] && [ "$status" -eq 2 ]; then
        printf 'Use the installer menu to copy a palette and import it in Codex > Settings > Appearance.\n'
    else
        fail "Could not $operation Codex appearance. Your snapshot is kept in $base. Retry when Codex and Python 3.9+ are available."
    fi
}

# Keep the extension at one path. Chrome and Edge remember the directory selected by the user.
component_files() {
    local folder=$1
    shift
    local dest="$base/$folder" receipt="$base/.$folder.sha256" txn="$base/.$folder.transaction" name
    [ ! -L "$receipt" ] && [ ! -L "$dest" ] && [ ! -L "$txn" ] || fail "Unexpected symbolic link for $folder."
    # Finish a pending switch before installing again, including after a power loss.
    if [ -e "$txn" ]; then
        [ -d "$txn" ] && [ -f "$txn/owner" ] && [ "$(cat "$txn/owner")" = "$app_id" ] || fail "Another folder uses $txn."
        if [ -d "$dest" ] && [ -f "$txn/ready" ] && (cd "$dest" && /usr/bin/shasum -a 256 -c "$txn/ready" >/dev/null 2>&1); then
            cp "$txn/ready" "$txn/complete"
            mv -f "$txn/complete" "$receipt"
        elif [ -d "$txn/before" ]; then
            [ ! -e "$dest" ] || fail "The files in $dest changed during setup. The previous copy is in $txn/before."
            mv "$txn/before" "$dest"
        fi
        rm -rf -- "$txn"
    fi
    if [ -e "$dest" ]; then
        [ -d "$dest" ] || fail "Another file already uses $dest."
        if [ ! -f "$receipt" ]; then
            if [ "$action" = restore ]; then return; fi
            # Finder can leave .DS_Store after a previous uninstall.
            for name in "$@"; do
                [ ! -e "$dest/$name" ] && [ ! -L "$dest/$name" ] || fail "Another file already uses $dest/$name."
            done
        fi
    fi
    if [ "$action" = restore ]; then
        if [ -d "$dest" ]; then
            for name in "$@"; do
                if [ -f "$dest/$name" ] && [ ! -L "$dest/$name" ] &&
                    (cd "$dest" && /usr/bin/shasum -a 256 "$name") | /usr/bin/grep -Fqx -f - "$receipt"; then
                    rm -f -- "$dest/$name"
                fi
            done
            rmdir "$dest" 2>/dev/null || printf 'Kept additional files in %s\n' "$dest"
        fi
        rm -f -- "$receipt"
        return
    fi
    if [ -d "$dest" ] && [ -f "$receipt" ]; then
        for name in "$@"; do [ ! -L "$dest/$name" ] || fail "Unexpected symbolic link for $name."; done
        (cd "$dest" && /usr/bin/shasum -a 256 -c "$receipt" >/dev/null) ||
            fail "Files in $dest were changed. Save them before replacing this component."
    fi
    mkdir "$txn"
    printf '%s\n' "$app_id" > "$txn/owner"
    mkdir "$txn/next"
    if [ -d "$dest" ]; then /usr/bin/ditto "$dest" "$txn/next"; fi
    for name in "$@"; do
        [ ! -L "$txn/next/$name" ] || fail "Unexpected symbolic link for $name."
        cp "$here/$folder/$name" "$txn/next/$name"
    done
    (cd "$txn/next" && /usr/bin/shasum -a 256 "$@") > "$txn/ready"
    if [ -d "$dest" ]; then mv "$dest" "$txn/before"; fi
    if ! mv "$txn/next" "$dest"; then
        if [ -d "$txn/before" ]; then mv "$txn/before" "$dest"; fi
        fail "Could not install $dest."
    fi
    cp "$txn/ready" "$txn/complete"
    mv -f "$txn/complete" "$receipt"
    rm -rf -- "$txn"
}

terminal_component() {
    local shortcut="$apps/Codex CLI - Krul Tepes.command" script="$base/terminal/terminal.command"
    if [ -e "$shortcut" ] || [ -L "$shortcut" ]; then
        [ -L "$shortcut" ] && [ "$(readlink "$shortcut")" = "$script" ] || fail "Another shortcut already uses $shortcut."
    fi
    component_files terminal terminal.command chat-backdrop.jpg
    if [ "$action" = install ]; then
        chmod 700 "$script"
        mkdir -p "$apps"
        if [ ! -L "$shortcut" ]; then ln -s "$script" "$shortcut"; fi
        printf 'Open %s to start Codex CLI in kitty.\n' "$shortcut"
    elif [ -L "$shortcut" ]; then
        rm -f -- "$shortcut"
    fi
}

web_component() {
    component_files browser-backdrop manifest.json backdrop.css route.js toggle.js chat-backdrop.jpg
    if [ "$action" = install ]; then
        printf 'In Chrome or Edge, open Extensions, turn on Developer mode, then choose Load unpacked.\nFolder: %s\n' "$base/browser-backdrop"
        if "$interactive"; then
            /usr/bin/open -R "$base/browser-backdrop/manifest.json"
            /usr/bin/osascript -l JavaScript <<'JS'
const app = Application.currentApplication();
app.includeStandardAdditions = true;
ObjC.import('Foundation');
const ru = ObjC.unwrap($.NSLocale.preferredLanguages.firstObject).startsWith('ru');
app.displayAlert('Sorvelune · Codex Web', {message: ru ?
    'В Chrome или Edge откройте «Расширения», включите режим разработчика и нажмите «Загрузить распакованное расширение». Выберите папку browser-backdrop, открытую в Finder. Затем обновите страницу Codex Web.' :
    'In Chrome or Edge, open Extensions, enable Developer mode and choose Load unpacked. Select the browser-backdrop folder shown in Finder, then reload Codex Web.'});
JS
        fi
    else
        printf 'Remove Sorvelune from the Extensions page in any browser where you loaded it. Reload Codex Web.\n'
    fi
}

if [ "$action" = install ]; then
    # Keep restore available after the downloaded folder has been removed.
    for name in Install.command desktop.js appearance.py; do
        cp "$here/$name" "$base/.$name.new"
        mv -f "$base/.$name.new" "$base/$name"
    done
    /bin/chmod 700 "$base/Install.command"
    printf '%s\n' '#!/bin/bash' 'exec "$(dirname "$0")/Install.command" restore all' > "$base/.restore.new"
    chmod 700 "$base/.restore.new"
    mv -f "$base/.restore.new" "$base/Restore.command"
fi
case "$part" in
    codex|both|all)
        if [ "$action" = install ]; then install_app; change_palette apply
        else
            change_palette restore
            if [ "$part" != all ] || managed "$launcher" || managed "$previous"; then restore_app; fi
        fi ;;
esac
if [ "$part" = web ] || { [ "$part" = all ] && [ -f "$base/.browser-backdrop.sha256" ]; }; then web_component; fi
if [ "$part" = terminal ] || { [ "$part" = all ] && [ -f "$base/.terminal.sha256" ]; }; then terminal_component; fi
if [ "$part" = portrait ] || { [ "$action" = restore ] && { [ "$part" = all ] || [ "$part" = codex ] || [ "$part" = both ]; } && [ -f "$base/.native-backdrop.sha256" ]; }; then
    if [ "$action" = install ]; then install_app; fi
    component_files native-backdrop native-backdrop chat-backdrop.jpg
    if [ "$action" = install ]; then
        chmod 700 "$base/native-backdrop/native-backdrop"
        printf 'Open Codex - Krul Tepes from your Applications folder to show the portrait.\n'
    fi
fi
case "$part" in
    desktop|both|all)
        /usr/bin/osascript -l JavaScript "$here/desktop.js" "$action" "$base" "$here/desktop-wallpaper.png" ;;
esac
