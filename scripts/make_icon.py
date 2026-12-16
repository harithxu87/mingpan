#!/usr/bin/env python3
"""Render the MingPan app icon and build the .icns resource.

The artwork is drawn at 2048px and downsampled to 1024px so the rounded ring and
check mark stay crisp at small Dock / Finder sizes.
"""

from __future__ import annotations

import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RESOURCES = ROOT / "Resources"
MASTER = RESOURCES / "AppIcon-1024.png"
ICNS = RESOURCES / "AppIcon.icns"

BASE = 1024
SCALE = 2
SIZE = BASE * SCALE

MARGIN = 80 * SCALE
CORNER = 185 * SCALE
CREAM = (247, 241, 230, 255)
MINT = (151, 232, 198, 255)
SHADOW = (0, 30, 22, 150)


def rounded_mask() -> Image.Image:
    mask = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle(
        (MARGIN, MARGIN, SIZE - MARGIN, SIZE - MARGIN),
        radius=CORNER,
        fill=255,
    )
    return mask


def background() -> Image.Image:
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    t = (xx + yy) / (2 * SIZE)

    top = np.array([13, 64, 51], dtype=np.float32)
    bottom = np.array([25, 136, 103], dtype=np.float32)
    rgb = top[None, None, :] * (1 - t[..., None]) + bottom[None, None, :] * t[..., None]

    # A soft light source in the upper-left keeps the icon from feeling flat.
    glow = np.exp(
        -(((xx - 0.24 * SIZE) ** 2 + (yy - 0.18 * SIZE) ** 2) / (2 * (0.36 * SIZE) ** 2))
    )
    rgb += glow[..., None] * np.array([26, 44, 31], dtype=np.float32)

    # Slight vignette.
    vignette = 1.0 - 0.10 * (((xx / SIZE) - 0.5) ** 2 + ((yy / SIZE) - 0.5) ** 2)
    rgb *= vignette[..., None]
    rgb = np.clip(rgb, 0, 255).astype(np.uint8)

    image = Image.fromarray(rgb, mode="RGB").convert("RGBA")
    image.putalpha(rounded_mask())
    return image


def draw_artwork() -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    cx = cy = SIZE // 2

    radius = 263 * SCALE
    thickness = 88 * SCALE

    # A 300-degree gauge with a gap at the upper-right. The missing wedge is
    # the "space that was freed" and also keeps the mark from reading as a
    # generic record / loading spinner.
    box = (
        cx - radius - thickness / 2,
        cy - radius - thickness / 2,
        cx + radius + thickness / 2,
        cy + radius + thickness / 2,
    )
    draw.arc(box, start=0, end=300, fill=CREAM, width=thickness)

    for angle in (0, 300):
        px = cx + radius * math.cos(math.radians(angle))
        py = cy + radius * math.sin(math.radians(angle))
        draw.ellipse(
            (px - thickness / 2, py - thickness / 2, px + thickness / 2, py + thickness / 2),
            fill=CREAM,
        )

    # Check mark: a clean, verified disk.
    check = [
        (cx - 136 * SCALE, cy + 14 * SCALE),
        (cx - 36 * SCALE, cy + 114 * SCALE),
        (cx + 160 * SCALE, cy - 104 * SCALE),
    ]
    check_width = 62 * SCALE
    draw.line(check, fill=MINT, width=check_width, joint="curve")
    for px, py in (check[0], check[2]):
        draw.ellipse(
            (px - check_width / 2, py - check_width / 2, px + check_width / 2, py + check_width / 2),
            fill=MINT,
        )

    # A small sparkle just outside the open wedge.
    sparkle_center = (cx + 278 * SCALE, cy - 244 * SCALE)
    outer = 48 * SCALE
    inner = 14 * SCALE
    points = []
    for index in range(8):
        angle = math.radians(-90 + index * 45)
        r = outer if index % 2 == 0 else inner
        points.append(
            (
                sparkle_center[0] + r * math.cos(angle),
                sparkle_center[1] + r * math.sin(angle),
            )
        )
    draw.polygon(points, fill=CREAM)

    return layer


def add_shadow(base: Image.Image, artwork: Image.Image) -> None:
    alpha = artwork.getchannel("A")
    blurred = alpha.filter(ImageFilter.GaussianBlur(radius=20 * SCALE))
    shadow = Image.new("RGBA", (SIZE, SIZE), SHADOW)
    shadow.putalpha(blurred.point(lambda value: int(value * 0.62)))
    shifted = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shifted.paste(shadow, (0, 18 * SCALE))
    base.alpha_composite(shifted)


def build_master() -> Image.Image:
    image = background()
    artwork = draw_artwork()
    add_shadow(image, artwork)
    image.alpha_composite(artwork)
    master = image.resize((BASE, BASE), Image.Resampling.LANCZOS)

    # Subtle inner rim for the rounded-square shell.
    rim = Image.new("RGBA", (BASE, BASE), (0, 0, 0, 0))
    rim_draw = ImageDraw.Draw(rim)
    rim_draw.rounded_rectangle(
        (80, 80, BASE - 80, BASE - 80),
        radius=185,
        outline=(255, 255, 255, 26),
        width=2,
    )
    master.alpha_composite(rim)
    return master


def build_iconset(master: Image.Image) -> None:
    specs = {
        "icon_16x16.png": 16,
        "icon_16x16@2x.png": 32,
        "icon_32x32.png": 32,
        "icon_32x32@2x.png": 64,
        "icon_128x128.png": 128,
        "icon_128x128@2x.png": 256,
        "icon_256x256.png": 256,
        "icon_256x256@2x.png": 512,
        "icon_512x512.png": 512,
        "icon_512x512@2x.png": 1024,
    }

    iconset = Path(tempfile.mkdtemp(prefix="mingpan-icon-")) / "AppIcon.iconset"
    iconset.mkdir(parents=True)
    try:
        for name, pixels in specs.items():
            master.resize((pixels, pixels), Image.Resampling.LANCZOS).save(iconset / name)
        subprocess.run(
            ["iconutil", "-c", "icns", str(iconset), "-o", str(ICNS)],
            check=True,
        )
    finally:
        shutil.rmtree(iconset.parent, ignore_errors=True)


def main() -> int:
    RESOURCES.mkdir(parents=True, exist_ok=True)
    master = build_master()
    master.save(MASTER)
    build_iconset(master)
    print(f"wrote {MASTER.relative_to(ROOT)}")
    print(f"wrote {ICNS.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
