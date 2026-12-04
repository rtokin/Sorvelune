"""Stage the unpacked Chromium extension used in the macOS and Linux packages."""

import argparse
from pathlib import Path
from shutil import copyfile


def build(destination):
    root = Path(__file__).resolve().parents[1]
    files = [root / "app" / "web-backdrop" / name
             for name in ("manifest.json", "backdrop.css", "route.js", "toggle.js")]
    files.append(root / "design" / "art" / "chat-backdrop.jpg")
    destination.mkdir(parents=True, exist_ok=True)
    for source in files:
        copyfile(source, destination / source.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, required=True)
    build(parser.parse_args().output_dir)
