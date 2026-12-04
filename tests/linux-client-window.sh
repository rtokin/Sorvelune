#!/bin/bash
set -euo pipefail
openbox >/tmp/sorvelune-wm.log 2>&1 &
for _ in {1..40}; do
  if xprop -root _NET_SUPPORTING_WM_CHECK | grep -q '0x'; then break; fi
  sleep .25
done
picom --backend xrender >/tmp/sorvelune-compositor.log 2>&1 &
sleep 1
helper=app/linux/native_x11.py
/usr/bin/python3 "$helper" --check
/usr/bin/python3 "$helper" design/art/chat-backdrop.jpg >/tmp/sorvelune-official.log 2>&1 &
for _ in {1..100}; do
  for win in $(xprop -root _NET_CLIENT_LIST | grep -oE '0x[0-9a-f]+' || true); do
    pid=$(xprop -id "$win" _NET_WM_PID | awk '/CARDINAL/ {print $NF}')
    if [[ -z "$pid" ]]; then continue; fi
    exe=$(readlink -f "/proc/$pid/exe" || true)
    if [[ "$exe" == /usr/lib/chatgpt/ChatGPT ]]; then
      echo "Identified official desktop process at $exe."
      xprop -id "$win" WM_CLASS
      xdotool windowactivate "$win"
      for _ in {1..30}; do
        if xprop -id "$win" _NET_WM_WINDOW_OPACITY | grep -q CARDINAL; then
          xprop -id "$win" _NET_WM_WINDOW_OPACITY
          /usr/bin/python3 "$helper" --stop
          for _ in {1..20}; do
            if ! xprop -id "$win" _NET_WM_WINDOW_OPACITY | grep -q CARDINAL; then
              echo "Verified native portrait and restoration in the signed-out official app."
              exit 0
            fi
            sleep .2
          done
          exit 1
        fi
        sleep .25
      done
      tail -c 9000 /tmp/sorvelune-official.log
      exit 1
    fi
  done
  sleep 1
done
tail -c 9000 /tmp/sorvelune-official.log
exit 1
