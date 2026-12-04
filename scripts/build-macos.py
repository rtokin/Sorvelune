"""Package the macOS installer from the checked-in theme sources."""

import argparse
import base64
import json
import os
from pathlib import Path
import platform
import struct
import subprocess
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "design" / "art"
INTRO = ROOT / "design" / "intro"
MAC = ROOT / "app" / "macos"


def crest_icon():
    """Package the high-resolution PNG renditions of the project crest as ICNS."""
    data = (ART / "sorvelune.ico").read_bytes()
    chunks = []
    kinds = {32: b"ic11", 64: b"ic12", 128: b"ic07", 256: b"ic08"}
    for index in range(struct.unpack_from("<H", data, 4)[0]):
        width, _, _, _, _, _, length, start = struct.unpack_from("<BBBBHHII", data, 6 + index * 16)
        kind = kinds.get(width or 256)
        if kind:
            png = data[start:start + length]
            if not png.startswith(b"\x89PNG\r\n\x1a\n"):
                raise ValueError("The crest should contain PNG icon renditions.")
            chunks.append(kind + struct.pack(">I", 8 + len(png)) + png)
    if not chunks:
        raise ValueError("No matching icon size.")
    content = b"".join(chunks)
    return b"icns" + struct.pack(">I", 8 + len(content)) + content


def native_backdrop(binary):
    if binary:
        contents = binary.read_bytes()
    else:
        if platform.system() != "Darwin":
            raise SystemExit("Build on macOS with Xcode Command Line Tools, or pass --native-backdrop with the universal helper built on a Mac.")
        with tempfile.TemporaryDirectory() as work:
            parts = []
            for arch in ("arm64", "x86_64"):
                part = Path(work) / arch
                subprocess.run(["xcrun", "--sdk", "macosx", "swiftc", "-O", "-target", arch + "-apple-macos14.0",
                                str(MAC / "NativeBackdrop.swift"), "-o", str(part)], check=True)
                parts.append(str(part))
            executable = Path(work) / "native-backdrop"
            subprocess.run(["xcrun", "lipo", "-create", *parts, "-output", str(executable)], check=True)
            subprocess.run(["/usr/bin/codesign", "--force", "--sign", "-", str(executable)], check=True)
            subprocess.run(["/usr/bin/codesign", "--verify", "--strict", str(executable)], check=True)
            contents = executable.read_bytes()
    if len(contents) < 48 or struct.unpack_from(">II", contents) != (0xcafebabe, 2):
        raise ValueError("Expected a universal Mach-O helper with two architectures.")
    arches = set()
    for pos in (8, 28):
        arch, _, offset, size, _ = struct.unpack_from(">IIIII", contents, pos)
        if size < 32 or offset < 48 or offset + size > len(contents) or contents[offset:offset+4] != b"\xcf\xfa\xed\xfe":
            raise ValueError("Invalid 64-bit Mach-O slice.")
        arches.add(arch)
    if arches != {0x01000007, 0x0100000c}:
        raise ValueError("Expected an x86_64 and an arm64 helper.")
    return contents


def theme_files(binary):
    for name in ("Install.command", "desktop.js", "launcher.js", "appearance.py", "README.md"):
        yield name, (MAC / name).read_bytes()
    yield "LICENSE", (ROOT / "LICENSE").read_bytes()
    yield "CREDITS.md", (ART / "CREDITS.md").read_bytes()
    backdrop = (ART / "chat-backdrop.jpg").read_bytes()
    yield "native-backdrop/native-backdrop", native_backdrop(binary)
    yield "native-backdrop/chat-backdrop.jpg", backdrop
    yield "terminal/terminal.command", (MAC / "terminal.command").read_bytes()
    yield "terminal/chat-backdrop.jpg", backdrop
    for name in ("manifest.json", "backdrop.css", "route.js", "toggle.js"):
        yield "browser-backdrop/" + name, (ROOT / "app" / "web-backdrop" / name).read_bytes()
    yield "browser-backdrop/chat-backdrop.jpg", backdrop
    yield "crest.icns", crest_icon()
    yield "desktop-wallpaper.png", (ART / "desktop-wallpaper.png").read_bytes()
    yield "intro/webkit.js", (MAC / "webkit.js").read_bytes()
    for name in ("index.html", "animation.js", "grade.js", "style.css", "fonts/Cormorant-Roman.ttf",
                 "fonts/Cormorant-Italic.ttf", "fonts/OFL.txt"):
        data = (INTRO / name).read_bytes()
        if name == "index.html":
            marker = b'<script src="media/images.js" defer></script>'
            if data.count(marker) != 1:
                raise ValueError("The intro script order has changed.")
            data = data.replace(marker, b'<script src="webkit.js" defer></script>\n  ' + marker)
        yield "intro/" + name, data
    plates = {key: "data:image/jpeg;base64," + base64.b64encode((ART / name).read_bytes()).decode("ascii")
              for key, name in (("ink", "opening-ink.jpg"), ("throne", "main-scene.jpg"))}
    yield "intro/media/images.js", ("window.sorveluneImages = " + json.dumps(plates) + ";\n").encode()
    for name in ("velvet-dark.txt", "paper-light.txt"):
        prefix, payload = (ROOT / "design" / "codex" / name).read_text(encoding="utf-8").strip().split(":", 1)
        if prefix != "codex-theme-v1":
            raise ValueError("Unrecognized Codex palette format.")
        palette = json.loads(payload)
        fonts = palette["theme"]["fonts"]
        for key in ("ui", "content", "code"):
            fonts[key] = {"Segoe UI": "Helvetica Neue", "Cascadia Mono": "Menlo"}.get(fonts[key], fonts[key])
        yield "palettes/" + name, (prefix + ":" + json.dumps(palette, separators=(",", ":")) + "\n").encode()


def build(path, binary=None):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as file:
        temporary = Path(file.name)
    try:
        with ZipFile(temporary, "w") as archive:
            for name, data in theme_files(binary):
                entry = ZipInfo("Sorvelune/" + name)
                entry.create_system = 3
                executable = name.endswith(".command") or name == "native-backdrop/native-backdrop"
                entry.external_attr = (0o100755 if executable else 0o100644) << 16
                archive.writestr(entry, data, compress_type=ZIP_DEFLATED)
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)
    print(path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "dist" / "Sorvelune-macOS.zip")
    parser.add_argument("--native-backdrop", type=Path, help="Reuse a universal helper already compiled on macOS.")
    options = parser.parse_args()
    build(options.output, options.native_backdrop)
