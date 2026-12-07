#!/usr/bin/env python3
"""Generate HayChat raster brand assets from the approved flat SVG masters."""
from io import BytesIO
from pathlib import Path
import cairosvg
from PIL import Image, ImageOps, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
VECTORS = ROOT / "assets/logo/vector"
NAVY = (11, 21, 48, 255)

def svg_image(name: str) -> Image.Image:
    raw = cairosvg.svg2png(url=str(VECTORS / name))
    return Image.open(BytesIO(raw)).convert("RGBA")

def fit(image: Image.Image, size: tuple[int, int], *, contain=False) -> Image.Image:
    if contain:
        result = Image.new("RGBA", size, (0, 0, 0, 0))
        layer = ImageOps.contain(image, size, method=Image.Resampling.LANCZOS)
        result.alpha_composite(layer, ((size[0]-layer.width)//2, (size[1]-layer.height)//2))
        return result
    return ImageOps.fit(image, size, method=Image.Resampling.LANCZOS)

def save_like(path: Path, source: Image.Image, default=(512, 512), contain=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    size = default
    if path.exists():
        try:
            with Image.open(path) as old:
                size = old.size
        except Exception:
            pass
    fit(source, size, contain=contain).save(path, format="PNG", optimize=True)

logo = svg_image("logo_app_icon.svg")
foreground = svg_image("logo_foreground.svg")
background = svg_image("logo_background.svg")
monochrome = svg_image("logo_mono.svg")
notification = svg_image("logo_notification.svg")
wordmark = svg_image("logo_standalone.svg")
horizontal_logo = svg_image("logo.svg")

# Canonical app and brand assets.
for name, source in [
    ("logo.png", logo),
    ("logo_background.png", background),
    ("logo_foreground.png", foreground),
    ("logo_mono.png", monochrome),
    ("logo_standalone.png", wordmark),
]:
    save_like(ROOT / "assets/logo/img" / name, source, (1024, 1024), contain=name in ("logo_foreground.png", "logo_mono.png", "logo_standalone.png"))

save_like(ROOT / "assets/logo/mini/logo_mini.png", logo, (256, 256))
save_like(ROOT / "assets/logo/mini/logo_font_mini.png", wordmark, (560, 256), contain=True)
save_like(ROOT / "assets/logo/mini/logo_mono_mini.png", monochrome, (256, 256), contain=True)

# Android launcher density PNGs and splash images.
for path in (ROOT / "android/app/src/main/res").glob("mipmap-*/ic_launcher.png"):
    save_like(path, logo, (192, 192))
for density in (ROOT / "android/app/src/main/res").glob("drawable-*"):
    for filename, source, default in [
        ("ic_launcher_background.png", background, (432, 432)),
        ("ic_launcher_foreground.png", foreground, (432, 432)),
        ("ic_launcher_monochrome.png", monochrome, (432, 432)),
        ("notifications_icon.png", notification, (96, 96)),
    ]:
        save_like(density / filename, source, default, contain=filename != "ic_launcher_background.png")
    splash = Image.new("RGBA", (512, 512), NAVY)
    splash.alpha_composite(fit(foreground, (280, 280), contain=True), (116, 116))
    save_like(density / "splash.png", splash, (512, 512))

# Store, desktop and web icons reuse the exact same symbol.
for path in (ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
    save_like(path, logo, (1024, 1024))
for path in (ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
    save_like(path, logo, (1024, 1024))
for path in [ROOT / "web/favicon.png", *(ROOT / "web/icons").glob("*.png")]:
    save_like(path, logo, (512, 512))
fastlane_logo = ROOT / "android/fastlane/metadata/android/en-US/images/logo.png"
if fastlane_logo.exists():
    save_like(fastlane_logo, logo, (512, 512))

# Windows icon contains common shell sizes.
ico = fit(logo, (256, 256))
ico.save(ROOT / "windows/runner/resources/app_icon.ico", format="ICO",
         sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])

print("HayChat flat 2D brand assets generated.")
