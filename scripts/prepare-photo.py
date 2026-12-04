#!/usr/bin/env python3
"""Prepare Sorvelune's four illustrations from a local photograph."""

import argparse
import io
import tempfile
from contextlib import ExitStack
from pathlib import Path

try:
    from PIL import Image, ImageCms, ImageOps
except ImportError:
    raise SystemExit("Install Pillow with: python -m pip install Pillow")


def load_photo(path):
    with Image.open(path, formats=("JPEG", "PNG", "WEBP")) as original:
        if original.width * original.height > 64_000_000:
            raise ValueError("Choose a photo of 64 megapixels or fewer.")
        if getattr(original, "is_animated", False):
            raise ValueError("Export a single still frame first.")
        profile = original.info.get("icc_profile")
        # Palette transparency must be resolved before resampling.
        has_alpha = "A" in original.getbands() or "transparency" in original.info
        image = ImageOps.exif_transpose(original)
        if has_alpha:
            image = image.convert("RGBA")
        image.thumbnail((4096, 4096), Image.Resampling.LANCZOS)
        if profile:
            if original.mode in ("L", "LA", "1"):
                color = image.convert("L")
            elif image.mode in ("P", "RGBA"):
                color = image.convert("RGB")
            else:
                color = image
            rgb = ImageCms.profileToProfile(
                color, io.BytesIO(profile), ImageCms.createProfile("sRGB"), outputMode="RGB"
            )
        else:
            rgb = image.convert("RGB")
        if has_alpha:
            rgb = Image.composite(rgb, Image.new("RGB", image.size, "#211c26"), image.getchannel("A"))
        rgb.info.clear()
        return rgb


def crop(photo, size, focus, anchor):
    """Keep the subject at the requested spot as far as the frame edges allow."""
    width, height = size
    scale = max(width / photo.width, height / photo.height)
    span_x = min(photo.width, width / scale)
    span_y = min(photo.height, height / scale)
    x, y = focus[0] * photo.width, focus[1] * photo.height
    left = min(max(0, x - anchor[0] * span_x), photo.width - span_x)
    top = min(max(0, y - anchor[1] * span_y), photo.height - span_y)
    box = (left, top, min(photo.width, left + span_x), min(photo.height, top + span_y))
    return photo.resize(size, Image.Resampling.LANCZOS, box=box), (x - left) * scale


def smooth(value):
    t = min(1.0, max(0.0, value))
    return t * t * (3 - 2 * t)


def backdrop(photo, size, focus, chat):
    width, height = size
    # A low-frequency colour wash fills the space behind icons or conversation.
    wash = photo.resize((5, 3), Image.Resampling.BOX).resize(size, Image.Resampling.BICUBIC)
    base = Image.blend(Image.new("RGB", size, "#211a25"), wash, 0.07 if chat else 0.14)
    panel_width = max(int(width * 0.46), min(width, round(photo.width / photo.height * height)))
    panel, focal_x = crop(photo, (panel_width, height), focus, (0.68, 0.40))
    left = round(width * (0.76 if chat else 0.70) - focal_x)
    feather = max(1, round(width * 0.12))
    values = []
    for column in range(panel_width):
        x = (column + left) / width
        reveal = smooth((x - 0.27) / 0.42) if chat else smooth((x - 0.06) / 0.48)
        edge = 1.0
        if left > 0:
            edge *= smooth(column / feather)
        if left + panel_width < width:
            edge *= smooth((panel_width - 1 - column) / feather)
        values.append(round(255 * edge * reveal * (0.86 if chat else 0.93)))
    mask = Image.frombytes("L", (panel_width, 1), bytes(values)).resize(panel.size)
    base.paste(panel, (left, 0), mask)
    return base


def export(photo, folder, focus):
    # These two anchors match the camera positions in design/intro/animation.js.
    scene, _ = crop(photo, (1280, 720), focus, (0.429, 0.350))
    scene.save(folder / "main-scene.jpg", quality=92, optimize=True)
    ink, _ = crop(photo, (681, 783), focus, (0.422, 0.177))
    ImageOps.grayscale(ink).save(folder / "opening-ink.jpg", quality=91, optimize=True)
    backdrop(photo, (1672, 941), focus, chat=True).save(
        folder / "chat-backdrop.jpg", quality=91, optimize=True
    )
    backdrop(photo, (1920, 1080), focus, chat=False).save(folder / "desktop-wallpaper.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("photo", type=Path, help="Local JPEG, PNG or WebP")
    parser.add_argument("--output", required=True, type=Path, help="New directory for the four images")
    parser.add_argument("--focus", nargs=2, type=float, metavar=("X", "Y"), default=(0.50, 0.40),
                        help="Subject position after EXIF rotation, from 0 to 1 (default: 0.50 0.40)")
    args = parser.parse_args()
    if not all(0 <= n <= 1 for n in args.focus):
        parser.error("Both focus coordinates must be between 0 and 1.")
    if args.output.exists() or args.output.is_symlink():
        parser.error("Choose a new output directory. The supplied path already exists.")
    try:
        photo = load_photo(args.photo)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=args.output.parent, prefix=".sorvelune-") as work:
            export(photo, Path(work), args.focus)
            # Reserve the name only after all four encoders have finished.
            with ExitStack() as cleanup:
                args.output.mkdir()
                cleanup.callback(args.output.rmdir)
                for path in sorted(Path(work).iterdir()):
                    target = args.output / path.name
                    path.rename(target)
                    cleanup.callback(target.unlink)
                cleanup.pop_all()
    except (OSError, ValueError, ImageCms.PyCMSError, Image.DecompressionBombError) as error:
        parser.exit(1, f"Could not prepare the theme images: {error}\n")
    print(f"Four theme images saved in {args.output}")


if __name__ == "__main__":
    main()
