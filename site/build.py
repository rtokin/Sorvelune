"""Stage the public downloads page in .build/site for GitHub Pages or a local preview."""

import argparse
import json
import re
from pathlib import Path
from shutil import copyfile
from urllib.request import Request, urlopen


def release_links(tag):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,99}", tag):
        raise ValueError("Use a release tag containing only letters, digits, dots, underscores or hyphens.")
    api = "https://api.github.com/repos/rtokin/Sorvelune/releases/tags/"
    request = Request(api + tag, headers={"Accept": "application/vnd.github+json", "User-Agent": "Sorvelune-Pages"})
    with urlopen(request, timeout=15) as response:
        release = json.load(response)
    if release["tag_name"] != tag or release["draft"] or release["prerelease"]:
        raise ValueError(f"{tag} is not a published stable release.")
    prefix = f"https://github.com/rtokin/Sorvelune/releases/download/{tag}/"
    links = {
        item["name"]: item["browser_download_url"] for item in release["assets"]
        if item["state"] == "uploaded" and item["size"] > 0
        and item["browser_download_url"] == prefix + item["name"]
    }
    required = {"Sorvelune-Setup.exe", "Sorvelune-macOS.zip", "Sorvelune-Linux.tar.gz", "SHA256SUMS.txt"}
    missing = required.difference(links)
    if missing:
        raise ValueError(f"{tag} is missing: {', '.join(sorted(missing))}")
    return {name: links[name] for name in sorted(required)}


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--release", help="Embed verified links from this published GitHub release for offline API fallback.")
tag = parser.parse_args().release
links = release_links(tag) if tag else {}

site = Path(__file__).resolve().parent
project = site.parent
output = project / ".build" / "site"
media = output / "media"
media.mkdir(parents=True, exist_ok=True)

assets = [
    project / "design/art/chat-backdrop.jpg",
    project / "design/art/desktop-wallpaper.png",
    project / "design/art/sorvelune.ico",
    project / "design/intro/fonts/Cormorant-Roman.ttf",
    project / "design/intro/fonts/Cormorant-Italic.ttf",
    project / "design/intro/fonts/OFL.txt",
    project / "design/art/CREDITS.md",
]
for asset in assets:
    copyfile(asset, media / asset.name)

for name in ("index.html", "style.css"):
    text = (site / name).read_text(encoding="utf-8")
    if name == "index.html" and links:
        text = text.replace('class="no-js"', f'class="no-js" data-release="{tag}"')
        text = text.replace('id="release-state" role="status">Список выпусков можно посмотреть на GitHub.',
                            f'id="release-state" role="status">Релиз {tag}.')
        for filename, url in links.items():
            if filename == "SHA256SUMS.txt":
                text = text.replace('id="checksum" hidden', f'id="checksum" href="{url}"')
            else:
                marker = f'data-file="{filename}"'
                text = text.replace(marker, f'href="{url}" {marker}')
    for asset in assets:
        source_path = "../" + asset.relative_to(project).as_posix()
        text = text.replace(source_path, "media/" + asset.name)
    (output / name).write_text(text, encoding="utf-8")

copyfile(site / "download.js", output / "download.js")
(output / ".nojekyll").touch()
print(output)
