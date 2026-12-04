"""Open a single Codex terminal with the Sorvelune portrait."""
import glob
import os
from pathlib import Path
import re
import subprocess
import sys


def version(kitty):
    output = subprocess.check_output([kitty, "--version"], text=True, timeout=5)
    match = re.search(r"\bkitty (\d+)\.(\d+)\.(\d+)", output)
    numbers = tuple(map(int, match.groups())) if match else ()
    if numbers < (0, 36, 0):
        raise ValueError("This launcher needs kitty 0.36.0 or later for JPEG backgrounds.")
    return numbers


def main(args):
    if len(args) == 2 and args[0] == "--check":
        version(args[1])
        return
    if len(args) < 3:
        raise ValueError("Usage: kitty-launch.py KITTY BACKGROUND PROGRAM [ARG ...]")
    kitty, backdrop, *command = args
    photo = Path(backdrop).resolve(strict=True)
    if not photo.is_file():
        raise ValueError("The terminal backdrop must be an image file.")
    # Since 0.47 a background path is a glob. An environment reference also
    # keeps literal dollar signs in the user's directory from being expanded.
    path = glob.escape(str(photo)) if version(kitty) >= (0, 47, 0) else str(photo)
    options = [
        "--config", "NONE", "--title", "Codex - Krul Tepes",
        "--override", "background_image=${SORVELUNE_KITTY_PORTRAIT}",
        "--override", "background_image_layout=cscaled",
        "--override", "background_image_linear=yes",
        "--override", "background=#17121a",
        "--override", "background_tint=0.58",
        "--override", "foreground=#f6e8ed",
        "--override", "cursor=#e7a5b7",
        "--override", "selection_background=#654051",
        "--override", "selection_foreground=#fff4f5",
    ]
    os.execve(kitty, [kitty, *options, *command], dict(os.environ, SORVELUNE_KITTY_PORTRAIT=path))


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
