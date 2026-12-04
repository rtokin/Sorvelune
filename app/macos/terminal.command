#!/bin/bash
set -eu

fail() { printf '%s\n' "$*" >&2; exit 1; }
case "${1:-launch}" in check|launch) action=${1:-launch} ;; *) fail 'Usage: terminal.command [check|launch]' ;; esac
[ "$#" -le 1 ] || fail 'Usage: terminal.command [check|launch]'

script=$0
while [ -L "$script" ]; do
    target=$(/usr/bin/readlink "$script")
    case "$target" in /*) script=$target ;; *) script="$(dirname -- "$script")/$target" ;; esac
done
here=$(cd -P -- "$(dirname -- "$script")" && pwd)
[ -s "$here/chat-backdrop.jpg" ] || fail 'The Krul Tepes portrait is missing from this installation.'

# Finder's PATH may omit Homebrew and the application bundles.
find_binary() {
    local name=$1 candidate
    shift
    candidate=$(type -P "$name" || true)
    for candidate in "$candidate" "$@"; do
        if [[ "$candidate" = /* && -f "$candidate" && -x "$candidate" ]]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}
kitty=$(find_binary kitty "$HOME/Applications/kitty.app/Contents/MacOS/kitty" \
    /Applications/kitty.app/Contents/MacOS/kitty /opt/homebrew/bin/kitty /usr/local/bin/kitty) ||
    fail 'Install kitty 0.36 or later to open the terminal portrait.'
codex=$(find_binary codex /opt/homebrew/bin/codex /usr/local/bin/codex \
    "$HOME/Applications/Codex.app/Contents/Resources/codex" /Applications/Codex.app/Contents/Resources/codex) ||
    fail 'Install Codex CLI, then check that codex --version works in Terminal.'
version=$("$kitty" --version)
if [[ ! "$version" =~ ^kitty[[:space:]]+([0-9]+)\.([0-9]+) ]] ||
    (( 10#${BASH_REMATCH[1]} == 0 && 10#${BASH_REMATCH[2]} < 36 )); then
    fail 'The terminal portrait needs kitty 0.36 or later for JPEG support.'
fi
if [ "$action" = check ]; then
    "$codex" --version
    printf '%s\n' "$version"
    exit 0
fi

start=$PWD
if [ "$start" = "$here" ]; then start=$HOME; fi
# kitty 0.47 accepts a glob; keep paths containing brackets, * or ? literal.
portrait="$here/chat-backdrop.jpg"
if (( 10#${BASH_REMATCH[1]} > 0 || 10#${BASH_REMATCH[2]} >= 47 )); then
    portrait=${portrait//\[/[[]}
    portrait=${portrait//\*/[*]}
    portrait=${portrait//\?/[?]}
fi
export SORVELUNE_KITTY_PORTRAIT="$portrait"
# Keep automatic kitty colour schemes scoped to their usual windows.
child=(/usr/bin/env -u KITTY_CONFIG_DIRECTORY)
if [ "${KITTY_CONFIG_DIRECTORY+x}" = x ]; then
    child=(/usr/bin/env "KITTY_CONFIG_DIRECTORY=$KITTY_CONFIG_DIRECTORY")
fi
export KITTY_CONFIG_DIRECTORY="$here"
exec "$kitty" --config NONE --directory "$start" --title 'Codex · Krul Tepes' \
    -o 'background_image=${SORVELUNE_KITTY_PORTRAIT}' -o 'background_image_layout=cscaled' \
    -o 'background_image_linear=yes' -o 'background_tint=0.58' \
    -o 'background=#17121a' -o 'foreground=#f6e8ed' -o 'cursor=#e7a5b7' \
    -o 'selection_background=#654051' -o 'selection_foreground=#fff4f5' "${child[@]}" "$codex"
