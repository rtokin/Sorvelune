"""Build the portable Linux archive using the Python standard library."""
import argparse
import base64
import gzip
import hashlib
import io
import json
import struct
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NAME = "Sorvelune-Linux"


def icon_png():
    ico = (ROOT / "design/art/sorvelune.ico").read_bytes()
    count = int.from_bytes(ico[4:6], "little")
    candidates = []
    for width, _, _, _, _, _, size, offset in struct.iter_unpack("<BBBBHHII", ico[6:6 + 16 * count]):
        image = ico[offset:offset + size]
        if image.startswith(b"\x89PNG\r\n\x1a\n"):
            candidates.append((width or 256, image))
    if not candidates:
        raise ValueError("The launcher icon needs a PNG frame.")
    return max(candidates)[1]


def files(backdrop):
    linux = ROOT / "app/linux"
    art = ROOT / "design/art"
    intro = ROOT / "design/intro"
    for filename in ("install.py", "README.md"):
        yield filename, (linux / filename).read_bytes()
    yield "LICENSE", (ROOT / "LICENSE").read_bytes()
    yield "assets/CREDITS.md", (art / "CREDITS.md").read_bytes()
    yield "assets/desktop-wallpaper.png", (art / "desktop-wallpaper.png").read_bytes()
    yield "assets/icon.png", icon_png()
    for path in sorted(backdrop.rglob("*")):
        if path.is_file():
            yield "assets/browser-backdrop/" + path.relative_to(backdrop).as_posix(), path.read_bytes()
    for filename in ("krul-tepes.tmTheme", "cli.py", "kitty-launch.py", "native_x11.py"):
        yield "assets/" + filename, (linux / filename).read_bytes()
    for name in ("style.css", "animation.js", "grade.js", "fonts/Cormorant-Roman.ttf",
                 "fonts/Cormorant-Italic.ttf", "fonts/OFL.txt"):
        yield "assets/intro/" + name, (intro / name).read_bytes()
    html = (intro / "index.html").read_text(encoding="utf-8")
    if "</head>" not in html:
        raise ValueError("The intro has no document head.")
    html = html.replace("</head>", '  <script src="web.js" defer></script>\n</head>', 1)
    yield "assets/intro/index.html", html.encode()
    yield "assets/intro/web.js", (linux / "web.js").read_bytes()
    pictures = {}
    for key, name in (("ink", "opening-ink.jpg"), ("throne", "main-scene.jpg")):
        pictures[key] = "data:image/jpeg;base64," + base64.b64encode((art / name).read_bytes()).decode()
    yield "assets/intro/media/images.js", ("window.sorveluneImages = " + json.dumps(pictures) + ";\n").encode()


def build(destination):
    destination.mkdir(parents=True, exist_ok=True)
    target = destination / (NAME + ".tar.gz")
    with tempfile.TemporaryDirectory(dir=destination) as tmp:
        pending = Path(tmp) / target.name
        backdrop = Path(tmp) / "browser-backdrop"
        subprocess.run([sys.executable, str(ROOT / "scripts/build-web-backdrop.py"),
                        "--output-dir", str(backdrop)], check=True)
        with pending.open("wb") as stream, gzip.GzipFile(filename="", fileobj=stream, mode="wb", mtime=0) as compressed:
            with tarfile.open(fileobj=compressed, mode="w") as archive:
                for name, data in files(backdrop):
                    item = tarfile.TarInfo(NAME + "/" + name)
                    item.size = len(data)
                    item.mode = 0o644
                    archive.addfile(item, io.BytesIO(data))
        digest = hashlib.sha256(pending.read_bytes()).hexdigest()
        checksum = Path(tmp) / (NAME + ".sha256")
        checksum.write_bytes(f"{digest}  {target.name}\n".encode())
        pending.replace(target)
        checksum.replace(destination / checksum.name)
    print(target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=ROOT / "dist")
    build(parser.parse_args().output_dir)
