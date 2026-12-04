"""Entry point for the themed terminal shortcut."""
import os
import sys
import time

if __name__ == "__main__":
    executable, = sys.argv[1:]
    if sys.stdout.isatty() and "NO_COLOR" not in os.environ and os.getenv("TERM") != "dumb":
        # The short title occupies a single terminal line before Codex takes over.
        for color in ("143;106;125", "186;133;156", "229;166;180"):
            print(f"\r\033[38;2;{color}mKrul Tepes   ·   Sanguinem\033[0m", end="", flush=True)
            time.sleep(0.13)
        print("\r\033[2K", end="", flush=True)
    os.execv(executable, [executable, "-c", 'tui.theme="krul-tepes"'])
