"""Stage the public downloads page in .build/site for GitHub Pages or a local preview."""

from pathlib import Path
from shutil import copyfile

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
    for asset in assets:
        source_path = "../" + asset.relative_to(project).as_posix()
        text = text.replace(source_path, "media/" + asset.name)
    (output / name).write_text(text, encoding="utf-8")

copyfile(site / "download.js", output / "download.js")
(output / ".nojekyll").touch()
print(output)
