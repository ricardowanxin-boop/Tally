#!/usr/bin/env python3
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ICON_SPECS = {
    "icon-20@2x.png": 40,
    "icon-20@3x.png": 60,
    "icon-29@2x.png": 58,
    "icon-29@3x.png": 87,
    "icon-40@2x.png": 80,
    "icon-40@3x.png": 120,
    "icon-60@2x.png": 120,
    "icon-60@3x.png": 180,
    "icon-1024.png": 1024,
}

ROOT = Path.cwd()
CANDIDATES = [
    ROOT / "Tally" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset",
    ROOT / "Tally" / "Tally" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset",
]
OUTPUT_DIR = next((path for path in CANDIDATES if path.exists()), None)
if OUTPUT_DIR is None:
    raise SystemExit("Could not find AppIcon.appiconset")


def hex_rgb(value: str) -> tuple[int, int, int]:
    value = value.strip().lstrip("#")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))


def mix(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return tuple(round(a[index] + (b[index] - a[index]) * t) for index in range(3))


def load_font(size: int) -> ImageFont.FreeTypeFont:
    for path in (
        "/System/Library/Fonts/SFNSRounded.ttf",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    ):
        try:
            return ImageFont.truetype(path, size=size)
        except OSError:
            continue
    return ImageFont.load_default(size=size)


def create_master(size: int = 1024) -> Image.Image:
    bg = Image.new("RGB", (size, size), hex_rgb("#F7F3EF"))
    pixels = bg.load()

    cream = hex_rgb("#F9F6F0")
    base = hex_rgb("#F7F3EF")
    mint = hex_rgb("#CFECE1")
    deep_mint = hex_rgb("#9EDCC8")

    for y in range(size):
        for x in range(size):
            diag = (x + (size - y)) / (size * 2)
            vertical = y / size
            if diag < 0.42:
                color = mix(cream, base, diag / 0.42)
            elif diag < 0.76:
                color = mix(base, mint, (diag - 0.42) / 0.34)
            else:
                color = mix(mint, deep_mint, (diag - 0.76) / 0.24)

            glow = max(0, 1 - (((x - size * 0.34) / (size * 0.56)) ** 2 + ((y - size * 0.78) / (size * 0.48)) ** 2))
            pixels[x, y] = mix(color, (255, 255, 255), min(0.42, glow * 0.38))

    overlay = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    draw_overlay = ImageDraw.Draw(overlay)
    draw_overlay.rounded_rectangle(
        [size * 0.035, size * 0.035, size * 0.965, size * 0.965],
        radius=size * 0.235,
        outline=(255, 255, 255, 88),
        width=max(3, round(size * 0.006)),
    )
    bg = Image.alpha_composite(bg.convert("RGBA"), overlay).convert("RGB")

    draw = ImageDraw.Draw(bg)
    draw.rounded_rectangle(
        [size * 0.245, size * 0.265, size * 0.415, size * 0.315],
        radius=size * 0.025,
        fill=hex_rgb("#D2D2D2"),
    )
    draw.rounded_rectangle(
        [size * 0.245, size * 0.405, size * 0.575, size * 0.492],
        radius=size * 0.044,
        fill=hex_rgb("#111820"),
    )
    draw.ellipse(
        [size * 0.60, size * 0.365, size * 0.77, size * 0.535],
        fill=hex_rgb("#73CBB0"),
    )

    font = load_font(round(size * 0.205))
    text = "Tally"
    bbox = draw.textbbox((0, 0), text, font=font)
    text_width = bbox[2] - bbox[0]
    text_height = bbox[3] - bbox[1]
    draw.text(
        ((size - text_width) / 2 - size * 0.012, size * 0.622 - text_height / 2),
        text,
        fill=hex_rgb("#111820"),
        font=font,
    )
    draw.ellipse(
        [size * 0.697, size * 0.632, size * 0.744, size * 0.679],
        fill=hex_rgb("#73CBB0"),
    )

    return bg


master = create_master()
for filename, size in ICON_SPECS.items():
    image = master.resize((size, size), Image.Resampling.LANCZOS)
    image.save(OUTPUT_DIR / filename)

print(f"Generated {len(ICON_SPECS)} app icon files in {OUTPUT_DIR}")
