"""Draw the icons of CNV: the cream cinema ticket on the red "Sipario" velvet (tavola T18).

Writes into android/app/src/main/res/ the classic icon (old Android versions), the two
layers of the adaptive icon (Android shapes it as a circle, squircle…), the single-colour
version for themed icons (Android 13+) and the small white icon of the notifications; into
web/ the icons of the browser version (tab, home screen, maskable); into ios/ the icons of
the iPhone app. The PNG files are committed, so this runs only when the icon changes.
Needs Pillow (pip install pillow).

Usage, from the mobile/ folder:
    python tools/crea_icone.py
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

MOBILE = Path(__file__).resolve().parent.parent
RES = MOBILE / "android" / "app" / "src" / "main" / "res"
WEB = MOBILE / "web"
IOS = MOBILE / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
FONT = MOBILE / "assets" / "fonts" / "BigShouldersDisplay-800.ttf"
SUPERSAMPLE = 4  # drawn bigger, then reduced: smooth edges

SIPARIO = (0x8E, 0x1B, 0x1B, 255)  # background, writing, tear line and hole
CREMA = (0xF4, 0xEF, 0xE6, 255)  # the ticket
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)

# Density folder -> scale (classic icon 48 px, adaptive layers 108 px at mdpi)
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

# The ticket is designed on a 100 grid (as the SVG of T18): x 14-86, y 28-72, centre (50, 50)


def ticket(size: int, scale: float, mono: bool = False) -> Image.Image:
    """The ticket alone, centred on a transparent square of ``size`` px.

    ``scale`` is the share of the square taken by the 100 grid. ``mono`` draws the plain white
    silhouette (themed icons and notifications), without writing, line and hole.
    """
    big = size * SUPERSAMPLE
    unit = big * scale / 100
    o = big / 2 - 50 * unit  # the grid's 0, the same on both axes

    def p(v: float) -> float:
        return o + v * unit

    img = Image.new("RGBA", (big, big), CLEAR)
    draw = ImageDraw.Draw(img)
    paper = WHITE if mono else CREMA

    # The ticket, with a half-round notch on each side (radius 9, centred on the edges at y 50)
    draw.rectangle([p(14), p(28), p(86), p(72)], fill=paper)
    r = 9
    for x in (14, 86):
        draw.ellipse([p(x - r), p(50 - r), p(x + r), p(50 + r)], fill=CLEAR)

    if not mono:
        # Tear line: dashes 3.5 long every 7, from y 31 to 69
        half = 1.2
        y = 31.0
        while y < 69:
            draw.rectangle([p(66 - half), p(y), p(66 + half), p(min(y + 3.5, 69))], fill=SIPARIO)
            y += 7
        # Hole on the stub
        draw.ellipse([p(76 - 3.2), p(50 - 3.2), p(76 + 3.2), p(50 + 3.2)], fill=SIPARIO)
        # "CNV": centred on x 40, baseline at y 58.5, 21 high, letters 0.5 apart
        font = ImageFont.truetype(str(FONT), round(21 * unit))
        spacing = 0.5 * unit
        widths = [draw.textlength(c, font=font) for c in "CNV"]
        x = p(40) - (sum(widths) + spacing * 2) / 2
        for c, w in zip("CNV", widths):
            draw.text((x, p(58.5)), c, font=font, fill=SIPARIO, anchor="ls")
            x += w + spacing

    return img.resize((size, size), Image.LANCZOS)


def velvet(size: int) -> Image.Image:
    return Image.new("RGBA", (size, size), SIPARIO)


def full(size: int, rounded: bool = True) -> Image.Image:
    """The whole icon: the ticket on the red square (corners 22 of 100, or square for iOS)."""
    icon = velvet(size)
    icon.alpha_composite(ticket(size, 1.0))
    if not rounded:
        return icon
    mask = Image.new("L", (size * SUPERSAMPLE,) * 2, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size * SUPERSAMPLE - 1, size * SUPERSAMPLE - 1],
                                           radius=size * SUPERSAMPLE * 0.22, fill=255)
    out = Image.new("RGBA", (size, size), CLEAR)
    out.paste(icon, (0, 0), mask.resize((size, size), Image.LANCZOS))
    return out


def main() -> None:
    for name, density in DENSITIES.items():
        folder = RES / f"mipmap-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        full(round(48 * density)).save(folder / "ic_launcher.png", optimize=True)
        layer = round(108 * density)
        velvet(layer).save(folder / "ic_launcher_background.png", optimize=True)
        # Only the middle circle of 66 of 108 is always visible: the ticket's corners stay inside it
        ticket(layer, 0.72).save(folder / "ic_launcher_foreground.png", optimize=True)
        ticket(layer, 0.72, mono=True).save(folder / "ic_launcher_monochrome.png", optimize=True)
        # Notifications: 24 dp, white on transparent (Android colours it), almost edge to edge
        small = RES / f"drawable-{name}"
        small.mkdir(parents=True, exist_ok=True)
        ticket(round(24 * density), 1.3, mono=True).save(small / "ic_notifica.png", optimize=True)

    adaptive = RES / "mipmap-anydpi-v26"
    adaptive.mkdir(parents=True, exist_ok=True)
    (adaptive / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
        "</adaptive-icon>\n",
        encoding="utf-8",
    )

    # Browser: the full icon, and the "maskable" one the system cuts to its own shape
    (WEB / "icons").mkdir(parents=True, exist_ok=True)
    for size in (192, 512):
        full(size).save(WEB / "icons" / f"Icon-{size}.png", optimize=True)
        maskable = velvet(size)
        maskable.alpha_composite(ticket(size, 0.80))  # inside the safe circle
        maskable.save(WEB / "icons" / f"Icon-maskable-{size}.png", optimize=True)
    full(32).save(WEB / "favicon.png", optimize=True)

    # iPhone and iPad: square and without transparency, iOS rounds the corners itself
    for image in json.loads((IOS / "Contents.json").read_text(encoding="utf-8"))["images"]:
        points = float(image["size"].split("x")[0])
        px = round(points * int(image["scale"].rstrip("x")))
        full(px, rounded=False).convert("RGB").save(IOS / image["filename"], optimize=True)

    print(f"Icone salvate in {RES}, {WEB} e {IOS}")


if __name__ == "__main__":
    main()
