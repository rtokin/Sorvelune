#!/usr/bin/env python3
"""Install or restore Sorvelune for the current Linux desktop user."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def xdg(variable, default):
    path = Path(os.environ.get(variable) or Path.home() / default)
    if not path.is_absolute():
        raise ValueError(f"{variable} must be an absolute path")
    return path


def atomic_write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as handle:
        temp = Path(handle.name)
        try:
            handle.write(data)
            handle.close()
            temp.replace(path)
        finally:
            temp.unlink(missing_ok=True)


def save(state):
    atomic_write(RECORD, json.dumps(state, ensure_ascii=False, indent=2).encode())


def install_assets():
    source = Path(__file__).resolve().parent
    if not (source / "assets" / "intro" / "index.html").is_file():
        raise ValueError("Extract the entire Sorvelune-Linux release before running install.py.")
    files = [source / name for name in ("install.py", "README.md", "LICENSE")]
    files += sorted(p for p in (source / "assets").rglob("*") if p.is_file())
    digest = hashlib.sha256()
    for path in files:
        digest.update(path.relative_to(source).as_posix().encode() + b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    releases = DATA / "sorvelune" / "releases"
    release = releases / digest.hexdigest()
    if not release.is_dir():
        releases.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=releases) as work:
            pending = Path(work) / "bundle"
            for path in files:
                dest = pending / path.relative_to(source)
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(path, dest)
            pending.rename(release)
    return release


def gsettings(*args):
    return subprocess.check_output(["gsettings", *args], text=True, timeout=10).strip()


def desktop_values(wallpaper):
    names = os.environ.get("XDG_CURRENT_DESKTOP", "").upper().split(":")
    if "GNOME" not in names or not shutil.which("gsettings"):
        raise ValueError("Desktop styling needs a GNOME session with gsettings. Use 'install codex' on other desktops.")
    background = "org.gnome.desktop.background"
    interface = "org.gnome.desktop.interface"
    uri = "'" + wallpaper.as_uri() + "'"
    keys = gsettings("list-keys", background).splitlines()
    if "picture-uri" not in keys:
        raise ValueError("The GNOME wallpaper schema is unavailable.")
    values = {background + "/picture-uri": uri}
    if "picture-uri-dark" in keys:
        values[background + "/picture-uri-dark"] = uri
    if "accent-color" in gsettings("list-keys", interface).splitlines():
        if "'pink'" in gsettings("range", interface, "accent-color"):
            values[interface + "/accent-color"] = "'pink'"
    for setting in values:
        if gsettings("writable", *setting.split("/")) != "true":
            raise ValueError(f"GNOME has locked {setting}")
    return values


def apply_desktop(state, desired):
    snapshot = state.setdefault("desktop", {})
    for name, value in desired.items():
        key = name.split("/")
        if name not in snapshot:
            snapshot[name] = {"before": gsettings("get", *key)}
        # Keep the original value across reinstalls. The record also survives interruption.
        snapshot[name]["applied"] = value
        save(state)
        gsettings("set", *key, value)
        if gsettings("get", *key) != value:
            raise OSError("GNOME did not apply " + name)


def restore_desktop(state):
    settings = state.get("desktop", {})
    for name, entry in list(settings.items()):
        key = name.split("/")
        if gsettings("get", *key) == entry["applied"]:
            gsettings("set", *key, entry["before"])
            if gsettings("get", *key) != entry["before"]:
                raise OSError("GNOME did not restore " + name)
        del settings[name]
        save(state)
    state.pop("desktop", None)
    save(state)


def desktop_argument(value):
    # Desktop files decode string escapes once, then parse the quoted Exec arguments.
    value = str(value)
    if any(ord(char) < 32 for char in value):
        raise ValueError("Unsupported control character in a launcher path")
    for char in ('\\', '"', '$', '`'):
        value = value.replace(char, '\\' + char)
    return '"' + value.replace('\\', '\\\\').replace('%', '%%') + '"'


def launcher_files(assets, target, browser):
    entries = {}
    if target == "x11":
        helper = assets / "native_x11.py"
        subprocess.run([sys.executable, helper, "--check"], check=True)
        args = [sys.executable, helper, assets / "browser-backdrop/chat-backdrop.jpg"]
    elif target in ("cli", "kitty"):
        codex = shutil.which("codex")
        if not codex:
            raise ValueError("Install Codex CLI and check that 'codex' is on PATH before selecting a terminal launcher.")
        profile = xdg("CODEX_HOME", ".codex")
        theme = profile / "themes" / "krul-tepes.tmTheme"
        entries[theme] = (assets / "krul-tepes.tmTheme").read_bytes()
        args = [sys.executable, assets / "cli.py", Path(codex).absolute()]
        if target == "kitty":
            kitty = shutil.which("kitty")
            if not kitty:
                raise ValueError("Install kitty 0.36 or later for a terminal portrait, or choose --target cli.")
            script = assets / "kitty-launch.py"
            subprocess.run([sys.executable, script, "--check", kitty], check=True)
            args = [sys.executable, script, Path(kitty).absolute(),
                    assets / "browser-backdrop/chat-backdrop.jpg", *args]
    else:
        browsers = {
            "default": ("xdg-open",),
            "chrome": ("google-chrome", "google-chrome-stable"),
            "chromium": ("chromium", "chromium-browser"),
            "edge": ("microsoft-edge", "microsoft-edge-stable"),
        }
        for candidate in browsers[browser]:
            opener = shutil.which(candidate)
            if opener:
                break
        if not opener:
            if browser == "default":
                raise ValueError("Install xdg-utils or select the browser for the launcher with --browser.")
            raise ValueError(f"No {browser} executable on PATH. Select an installed browser.")
        args = [Path(opener).absolute(), (assets / "intro/index.html").as_uri()]
        for name in ("manifest.json", "backdrop.css", "chat-backdrop.jpg", "route.js", "toggle.js"):
            entries[BACKDROP / name] = (assets / "browser-backdrop" / name).read_bytes()
    command = " ".join(desktop_argument(arg) for arg in args)
    terminal = "true" if target == "cli" else "false"
    icon = str(assets / "icon.png").replace("\\", "\\\\")
    entries[DATA / "applications" / "sorvelune-codex.desktop"] = (
        "[Desktop Entry]\nType=Application\nName=Codex - Krul Tepes\n"
        f"Exec={command}\nIcon={icon}\nTerminal={terminal}\nCategories=Development;\n"
    ).encode()
    return entries


def apply_codex(state, files):
    snapshot = state.setdefault("codex", {})
    pending = []
    for path, data in files.items():
        if path.parent == BACKDROP and BACKDROP.is_symlink():
            raise ValueError(f"Move the symbolic link at {BACKDROP} before installing the browser backdrop.")
        if path.is_symlink() or (path.exists() and not path.is_file()):
            raise ValueError(f"Restore or move the existing {path} before installing.")
        key = str(path)
        current = hashlib.sha256(path.read_bytes()).hexdigest() if path.exists() else None
        old = snapshot.get(key)
        if current and (not old or current not in old["owned"]):
            raise ValueError(f"Preserving your existing file at {path}. Move or rename it before installing.")
        pending.append((key, path, data, current))
    for key, path, data, current in pending:
        digest = hashlib.sha256(data).hexdigest()
        # Recording both hashes makes recovery safe if an upgrade stops before the write.
        snapshot[key] = {"owned": list(dict.fromkeys([digest] + ([current] if current else [])))}
        save(state)
        atomic_write(path, data)


def restore_codex(state):
    browser = False
    for name, row in state.get("codex", {}).items():
        path = Path(name)
        if path.parent == BACKDROP:
            browser = True
            if BACKDROP.is_symlink():
                print("Kept symbolic link:", BACKDROP)
                continue
        if path.is_file() and not path.is_symlink() and hashlib.sha256(path.read_bytes()).hexdigest() in row["owned"]:
            path.unlink()
        elif path.exists() or path.is_symlink():
            print("Kept edited file:", path)
    if browser:
        if BACKDROP.is_dir() and not BACKDROP.is_symlink() and not any(BACKDROP.iterdir()):
            BACKDROP.rmdir()
        print("Remove Sorvelune from your browser's extensions page, then reload any open Codex Web tabs.")
    state.pop("codex", None)
    save(state)


def stop_x11(state):
    if not state.get("native_x11"):
        return
    helper = Path(__file__).resolve().parent / "assets/native_x11.py"
    if os.environ.get("DISPLAY"):
        result = subprocess.run([sys.executable, helper, "--stop"], check=False)
        if result.returncode:
            print("Close the themed ChatGPT window to end the X11 portrait.")
    else:
        print("If the themed window is still open in another X11 session, close it to end the portrait.")
    state.pop("native_x11")
    save(state)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("install", "restore"))
    parser.add_argument("component", choices=("desktop", "codex", "both"))
    parser.add_argument("--target", choices=("web", "cli", "kitty", "x11"), help="Codex destination (default: web)")
    parser.add_argument("--browser", choices=("default", "chrome", "chromium", "edge"),
                        help="Browser for the web launcher (default: system browser)")
    args = parser.parse_args()
    if args.target and (args.action != "install" or args.component == "desktop"):
        parser.error("--target applies only when installing the Codex component")
    if args.browser and (args.action != "install" or args.component == "desktop" or args.target not in (None, "web")):
        parser.error("--browser applies only to the Codex Web launcher")
    if sys.platform != "linux":
        parser.error("Use this installer on Linux.")
    import fcntl
    RECORD.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (RECORD.parent / "install.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state = json.loads(RECORD.read_text(encoding="utf-8")) if RECORD.exists() else {}
        desktop = args.component in ("desktop", "both")
        codex = args.component in ("codex", "both")
        if args.action == "restore":
            if codex:
                stop_x11(state)
            if desktop and "desktop" in state:
                restore_desktop(state)
            if codex and "codex" in state:
                restore_codex(state)
            print("Restored:", args.component)
            return
        release = install_assets()
        assets = release / "assets"
        desired = desktop_values(assets / "desktop-wallpaper.png") if desktop else {}
        files = launcher_files(assets, args.target or "web", args.browser or "default") if codex else {}
        fresh = {"desktop", "codex"} - state.keys()
        try:
            if codex:
                apply_codex(state, files)
                if args.target == "x11":
                    state["native_x11"] = True
                    save(state)
                else:
                    stop_x11(state)
            if desktop:
                apply_desktop(state, desired)
        except (OSError, ValueError, subprocess.SubprocessError):
            if "desktop" in fresh and "desktop" in state:
                restore_desktop(state)
            if "codex" in fresh and "codex" in state:
                stop_x11(state)
                restore_codex(state)
            raise
        print("Installed:", args.component)
        if codex and args.target in (None, "web"):
            print("For the Codex Web portrait, choose Load unpacked on the extensions page of your usual Chrome or Edge profile.")
            print("Extension folder:", BACKDROP)
            print("If already added, reload the extension and the Codex tab.")
        print("Restore with Python 3:", release / "install.py", "restore", args.component)


if __name__ == "__main__":
    try:
        DATA = xdg("XDG_DATA_HOME", ".local/share")
        BACKDROP = DATA / "sorvelune" / "browser-backdrop"
        RECORD = xdg("XDG_STATE_HOME", ".local/state") / "sorvelune" / "appearance.json"
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
