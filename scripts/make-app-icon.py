#!/usr/bin/env python3
"""Draws job-watcher's app icon (a briefcase with a notification dot) and writes every macOS size
to App/JobWatcher/Assets.xcassets/AppIcon.appiconset. Needs Pillow:
    python3 scripts/make-app-icon.py
"""
import os, json
from PIL import Image, ImageDraw, ImageFilter
S = 4096  # draw at 4x 1024, then downscale
k = S / 1024
def r(v): return int(v * k)

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# Shadow under the tile
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle([r(100), r(112), r(924), r(936)], r(185), fill=(0, 0, 0, 110))
shadow = shadow.filter(ImageFilter.GaussianBlur(r(18)))
img.alpha_composite(shadow)

# Tile: vertical gradient, deep blue to teal
tile = Image.new("RGBA", (S, S))
top, bottom = (37, 99, 235), (13, 148, 136)
td = ImageDraw.Draw(tile)
for y in range(S):
    t = y / (S - 1)
    td.line([(0, y), (S, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle([r(100), r(100), r(924), r(924)], r(185), fill=255)
img.paste(tile, (0, 0), mask)

# Soft top highlight, fading out by the middle of the tile
hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
hd = ImageDraw.Draw(hl)
for y in range(r(100), r(560)):
    a = int(34 * (1 - (y - r(100)) / (r(560) - r(100))) ** 2)
    hd.line([(0, y), (S, y)], fill=(255, 255, 255, a))
img.alpha_composite(Image.composite(hl, Image.new("RGBA", (S, S)), mask))

d = ImageDraw.Draw(img)
white = (255, 255, 255, 255)
# Briefcase handle
d.rounded_rectangle([r(400), r(282), r(624), r(392)], r(44), outline=white, width=r(40))
# Briefcase body
d.rounded_rectangle([r(232), r(360), r(792), r(752)], r(64), fill=white)
# Lid seam, cut in tile colour
seam = tuple(int(top[i] + (bottom[i] - top[i]) * 0.55) for i in range(3)) + (255,)
d.rectangle([r(232), r(500), r(792), r(528)], fill=seam)
# Clasp
d.rounded_rectangle([r(468), r(474), r(556), r(556)], r(18), fill=white, outline=seam, width=r(14))

# Notification dot, with a ring in the tile colour so it reads on the briefcase
ring = tuple(int(top[i] + (bottom[i] - top[i]) * 0.3) for i in range(3)) + (255,)
d.ellipse([r(688), r(256), r(840), r(408)], fill=ring)
d.ellipse([r(704), r(272), r(824), r(392)], fill=(249, 115, 22, 255))

big = img.resize((1024, 1024), Image.LANCZOS)
repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(repo, "App/JobWatcher/Assets.xcassets/AppIcon.appiconset")
os.makedirs(out, exist_ok=True)
images = []
for pt in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        px = pt * scale
        name = f"icon_{pt}x{pt}{'@2x' if scale == 2 else ''}.png"
        big.resize((px, px), Image.LANCZOS).save(os.path.join(out, name))
        images.append({"filename": name, "idiom": "mac", "scale": f"{scale}x", "size": f"{pt}x{pt}"})
json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, open(os.path.join(out, "Contents.json"), "w"), indent=2)
json.dump({"info": {"author": "xcode", "version": 1}},
          open(os.path.join(os.path.dirname(out), "Contents.json"), "w"), indent=2)
print("ok")
