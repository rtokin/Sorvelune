"""Apply the two desktop palettes through the installed Codex app's configuration API."""

import argparse
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile


KEYS = ("appearanceTheme", "appearanceDarkChromeTheme", "appearanceDarkCodeThemeId",
        "appearanceLightChromeTheme", "appearanceLightCodeThemeId")


class RpcError(Exception):
    def __init__(self, code):
        super().__init__(f"Codex rejected the appearance request ({code}).")
        self.code = code


def request(server, number, method, params):
    def send(message):
        server.stdin.write(json.dumps(message).encode() + b"\n")
        server.stdin.flush()

    signal.alarm(20)
    try:
        send({"id": number, "method": method, "params": params})
        while True:
            raw = server.stdout.readline(8 * 1024 * 1024)
            if not raw.endswith(b"\n"):
                raise ValueError("Incomplete Codex response.")
            reply = json.loads(raw)
            if reply.get("id") != number:
                continue
            if "error" in reply:
                raise RpcError(reply["error"].get("code"))
            if method == "initialize":
                send({"method": "initialized", "params": {}})
            return reply["result"]
    finally:
        signal.alarm(0)


def read_palettes(folder, mode):
    values = {"appearanceTheme": mode}
    for variant, name in (("dark", "velvet-dark"), ("light", "paper-light")):
        text = (folder / (name + ".txt")).read_text(encoding="utf-8").strip()
        prefix, separator, body = text.partition(":")
        if not separator or prefix != "codex-theme-v1":
            raise ValueError("Invalid palette file.")
        palette = json.loads(body)
        if palette["variant"] != variant:
            raise ValueError("Unexpected palette variant.")
        values["appearance" + variant.title() + "ChromeTheme"] = palette["theme"]
        values["appearance" + variant.title() + "CodeThemeId"] = palette["codeThemeId"]
    return values


def snapshot(path, config, values):
    f = tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf-8", delete=False)
    staged = Path(f.name)
    try:
        with f:
            json.dump({"version": 1, "file": str(config), "values": values}, f)
            f.flush()
            os.fsync(f.fileno())
        os.link(staged, path)
    finally:
        staged.unlink(missing_ok=True)


def configure(server, action, backup, palettes, mode):
    try:
        hello = request(server, 1, "initialize", {"clientInfo": {"name": "sorvelune", "version": "1"}})
        layers = request(server, 2, "config/read", {"includeLayers": True})["layers"]
        user, = [layer for layer in layers if layer["name"]["type"] == "user" and not layer["name"].get("profile")]
        config = Path(user["name"]["file"]).resolve()
        if config != (Path(hello["codexHome"]) / "config.toml").resolve() or not user.get("version"):
            raise ValueError("Unexpected Codex profile.")
    except (OSError, ValueError, KeyError, RpcError):
        return 2 if action == "apply" else 1

    fresh = not backup.exists()
    if action == "apply":
        edits = read_palettes(palettes, mode)
    if fresh:
        previous = user["config"].get("desktop") or {}
        snapshot(backup, config, {key: previous.get(key) for key in KEYS})
    else:
        saved = json.loads(backup.read_text(encoding="utf-8"))
        if saved.get("version") != 1 or saved.get("file") != str(config) or set(saved["values"]) != set(KEYS):
            raise ValueError("The saved appearance belongs to another profile or is incomplete.")
        if action == "restore":
            edits = saved["values"]
    try:
        result = request(server, 3, "config/batchWrite", {
            "filePath": str(config), "expectedVersion": user["version"],
            "edits": [{"keyPath": "desktop." + key, "value": v, "mergeStrategy": "replace"}
                      for key, v in edits.items()]})
    except RpcError as exc:
        if fresh:
            backup.unlink()
        if action == "apply" and exc.code == -32601:
            return 2
        raise
    if result.get("status") not in ("ok", "okOverridden"):
        raise ValueError("Codex did not confirm the change.")
    if action == "restore":
        backup.unlink()
    return 2 if action == "apply" and result["status"] == "okOverridden" else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["apply", "restore"])
    parser.add_argument("base", type=Path)
    parser.add_argument("palettes", type=Path)
    parser.add_argument("mode", choices=["dark", "light"], default="dark", nargs="?")
    args = parser.parse_args()
    backup = args.base / "appearance-before.json"
    if args.action == "restore" and not backup.exists():
        return 0
    lookup = ("ObjC.import('AppKit'); const url = $.NSWorkspace.sharedWorkspace."
              "URLForApplicationWithBundleIdentifier('com.openai.codex'); url.isNil() ? '' : ObjC.unwrap(url.path)")
    location = subprocess.run(["/usr/bin/osascript", "-l", "JavaScript", "-e", lookup], capture_output=True,
                              text=True, timeout=12).stdout.strip()
    cli = Path(location) / "Contents" / "Resources" / "codex"
    if not location or not cli.is_file() or not os.access(cli, os.X_OK):
        return 2 if args.action == "apply" else 1

    def expired(signum, frame):
        raise TimeoutError("Codex did not respond in time.")

    signal.signal(signal.SIGALRM, expired)
    with subprocess.Popen([str(cli), "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, cwd=args.base) as server:
        try:
            return configure(server, args.action, backup, args.palettes, args.mode)
        finally:
            server.stdin.close()
            try:
                server.wait(timeout=2)
            except subprocess.TimeoutExpired:
                server.kill()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, RpcError, subprocess.SubprocessError) as error:
        print(f"Sorvelune: {error}", file=sys.stderr)
        sys.exit(1)
