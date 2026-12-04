#!/bin/bash
# Exercise the command at its installed path without opening a GUI on the runner.
set -eu
shortcut=${1:?pass the installed Codex CLI shortcut}
scratch=$(mktemp -d "${TMPDIR:-/tmp}/sorvelune-kitty-check.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
export PATH="$scratch:$PATH" SORVELUNE_CHECK_LOG="$scratch/options"
cat > "$scratch/codex" <<'SH'
#!/bin/sh
if [ "${1:-}" = --version ]; then echo 'codex-cli fixture'; exit; fi
printf 'child-config:%s\n' "${KITTY_CONFIG_DIRECTORY-unset}" >> "$SORVELUNE_CHECK_LOG"
SH
cat > "$scratch/kitty" <<'SH'
#!/bin/sh
if [ "$1" = --version ]; then echo "kitty ${SORVELUNE_CHECK_VERSION:-0.47.0}"; exit; fi
printf '%s\n' "$@" > "$SORVELUNE_CHECK_LOG"
test -s "$KITTY_CONFIG_DIRECTORY/chat-backdrop.jpg"
while [ "$1" != /usr/bin/env ]; do shift; done
exec "$@"
SH
chmod 700 "$scratch/kitty" "$scratch/codex"
"$shortcut" check
export KITTY_CONFIG_DIRECTORY="$scratch/existing profile"
"$shortcut" launch
grep -Fx 'background_image=${SORVELUNE_KITTY_PORTRAIT}' "$scratch/options"
grep -Fx 'background_image_layout=cscaled' "$scratch/options"
grep -Fx "child-config:$KITTY_CONFIG_DIRECTORY" "$scratch/options"
if SORVELUNE_CHECK_VERSION=0.35.2 "$shortcut" check; then
    echo 'An incompatible kitty version was accepted.' >&2
    exit 1
fi
