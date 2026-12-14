#!/usr/bin/env python3
"""Generate app icons and splash images from app/assets/brand/logo x2.png (VISUAL_SPEC section 1).

Outputs (committed; rerun only when the logo changes):
  app/android/app/src/main/res/mipmap-*/ic_launcher_foreground.png   adaptive foreground (glyph only)
  app/android/app/src/main/res/mipmap-*/ic_launcher.png              legacy icon (whole tile)
  app/android/app/src/main/res/drawable-*/launch_logo.png            splash: whole tile, 120 dp tall
  app/windows/runner/resources/app_icon.ico                          whole tile on a transparent square
Usage: python tool/make_brand_assets.py   (needs Pillow)
"""
import math
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOGO = os.path.join(ROOT, "app", "assets", "brand", "logo x2.png")
RES = os.path.join(ROOT, "app", "android", "app", "src", "main", "res")
ICO = os.path.join(ROOT, "app", "windows", "runner", "resources", "app_icon.ico")

GLYPH = (5, 8, 8)       # logo glyph colour (asset-only)
TEAL = (15, 111, 106)   # logo tile colour (asset-only)
DENSITIES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}

logo = Image.open(LOGO).convert("RGBA")


def rounded_tile(height, radius_frac):
    """The whole logo tile scaled to `height` px, corners rounded to radius_frac of its width."""
    w = round(height * logo.width / logo.height)
    tile = logo.resize((w, height), Image.LANCZOS)
    scale = 4  # supersample the mask for smooth corners
    mask = Image.new("L", (w * scale, height * scale), 0)
    r = radius_frac * w * scale
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * scale - 1, height * scale - 1), r, fill=255)
    mask = mask.resize((w, height), Image.LANCZOS)
    tile.putalpha(mask)
    return tile


def glyph_only():
    """The logo with the teal keyed out: glyph colour, alpha = how far a pixel is from the teal."""
    rgb = logo.convert("RGB")
    out = Image.new("RGBA", logo.size, GLYPH + (0,))
    px_in, px_out = rgb.load(), out.load()
    span = TEAL[1] - GLYPH[1]
    for y in range(logo.height):
        for x in range(logo.width):
            g = px_in[x, y][1]
            a = round(255 * min(1.0, max(0.0, (TEAL[1] - g) / span)))
            px_out[x, y] = GLYPH + (a,)
    return out


def adaptive_foreground(size_px, glyph):
    """108 dp canvas; the glyph's diagonal fits the 66 dp circular safe zone."""
    canvas = Image.new("RGBA", (size_px, size_px), (0, 0, 0, 0))
    diag = 66 / 108 * size_px
    h = round(diag / math.sqrt(1 + (logo.width / logo.height) ** 2))
    w = round(h * logo.width / logo.height)
    g = glyph.resize((w, h), Image.LANCZOS)
    canvas.paste(g, ((size_px - w) // 2, (size_px - h) // 2), g)
    return canvas


def save(img, *parts):
    path = os.path.join(RES, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


def main():
    glyph = glyph_only()
    for name, d in DENSITIES.items():
        save(adaptive_foreground(round(108 * d), glyph), f"mipmap-{name}", "ic_launcher_foreground.png")
        # Legacy launcher icon (API < 26 is not supported, kept for tools that read it): tile on transparent.
        size = round(48 * d)
        icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        tile = rounded_tile(round(size * 0.92), 0.12)
        icon.paste(tile, ((size - tile.width) // 2, (size - tile.height) // 2), tile)
        save(icon, f"mipmap-{name}", "ic_launcher.png")
        save(rounded_tile(round(120 * d), 0.12), f"drawable-{name}", "launch_logo.png")

    sizes = (256, 64, 48, 32, 16)
    base = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    tile = rounded_tile(round(1024 * 0.92), 0.22)
    base.paste(tile, ((1024 - tile.width) // 2, (1024 - tile.height) // 2), tile)
    os.makedirs(os.path.dirname(ICO), exist_ok=True)
    base.save(ICO, format="ICO", sizes=[(s, s) for s in sizes])
    print("done")


if __name__ == "__main__":
    sys.exit(main())
