#!/usr/bin/env python3
"""Generate the BadAssKali 4K wallpaper (Catppuccin Mocha blue).

Usage: python3 -I gen-wallpaper.py OUT.png DRAGON.png

DRAGON.png is a white, transparent Kali dragon. install-desktop.sh builds it
from /usr/share/kali-defaults/web/images/kali-dragon-icon.svg (circle removed).
Needs python3-pil and python3-numpy.
"""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 3840, 2160
out, dragon_png = sys.argv[1], sys.argv[2]
random.seed(7)
np.random.seed(7)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

# base: crust -> mantle vertical gradient plus soft colored glows
crust = np.array([17, 17, 27], np.float32)
base = np.array([30, 30, 46], np.float32)
t = (yy / H)[..., None]
img = crust * t + base * (1 - t) * 0.9 + crust * (1 - t) * 0.1


def glow(cx, cy, r, color, k):
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / r
    return np.exp(-(d**2))[..., None] * np.array(color, np.float32) * k


img += glow(W * 0.62, H * 0.50, W * 0.26, (137, 180, 250), 0.22)  # blue
img += glow(W * 0.18, H * 0.85, W * 0.22, (116, 199, 236), 0.10)  # sapphire
img += glow(W * 0.95, H * 0.05, W * 0.20, (148, 226, 213), 0.06)  # teal
# vignette
d = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
img *= (1 - 0.35 * np.clip(d - 0.4, 0, 1))[..., None]
# film grain to avoid banding
img += np.random.normal(0, 1.6, img.shape)
im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).convert("RGBA")

# faint hex grid, faded toward the left
grid = Image.new("RGBA", (W, H))
g = ImageDraw.Draw(grid)
r = 46
hw = math.sqrt(3) * r
for row in range(-1, int(H / (1.5 * r)) + 2):
    for col in range(-1, int(W / hw) + 2):
        cx = col * hw + (hw / 2 if row % 2 else 0)
        cy = row * 1.5 * r
        a = int(22 * max(0, min(1, (cx / W - 0.25) * 1.6)))
        if a <= 0:
            continue
        pts = [(cx + r * math.cos(math.radians(60 * i + 30)), cy + r * math.sin(math.radians(60 * i + 30))) for i in range(6)]
        g.polygon(pts, outline=(137, 180, 250, a))
im = Image.alpha_composite(im, grid)

# network graph (nodes + short edges) in the middle-right, with glow
net = Image.new("RGBA", (W, H))
n = ImageDraw.Draw(net)
nodes = []
while len(nodes) < 120:
    x = random.gauss(W * 0.62, W * 0.11)
    y = random.gauss(H * 0.50, H * 0.17)
    if W * 0.36 < x < W * 0.86 and H * 0.10 < y < H * 0.90 and all((x - a) ** 2 + (y - b) ** 2 > 70**2 for a, b in nodes):
        nodes.append((x, y))
for x1, y1 in nodes:
    near = sorted(nodes, key=lambda p: (p[0] - x1) ** 2 + (p[1] - y1) ** 2)[1:4]
    for x2, y2 in near:
        dist = math.hypot(x2 - x1, y2 - y1)
        if dist > 300:
            continue
        n.line([(x1, y1), (x2, y2)], fill=(137, 180, 250, int(80 * (1 - dist / 320))), width=2)
hot = random.sample(range(len(nodes)), 6)
for i, (x, y) in enumerate(nodes):
    s = 9 if i in hot else 4
    col = (166, 227, 161, 255) if i == hot[0] else (243, 139, 168, 255) if i == hot[1] else (137, 180, 250, 220)
    n.ellipse([x - s, y - s, x + s, y + s], fill=col)
im = Image.alpha_composite(im, net.filter(ImageFilter.GaussianBlur(10)))
im = Image.alpha_composite(im, net)

# dragon with glow, left-center
dr = Image.open(dragon_png).convert("RGBA")
dr = dr.resize((int(dr.width * 1.25), int(dr.height * 1.25)), Image.LANCZOS)
alpha = dr.split()[3]
solid = Image.new("RGBA", dr.size, (137, 180, 250, 0))
solid.putalpha(alpha.point(lambda a: int(a * 0.62)))
halo = Image.new("RGBA", dr.size, (137, 180, 250, 0))
halo.putalpha(alpha.point(lambda a: int(a * 0.9)))
halo = halo.filter(ImageFilter.GaussianBlur(28))
pos = (int(W * 0.08), int(H * 0.5 - dr.height / 2))
for part in (halo, solid):
    layer = Image.new("RGBA", (W, H))
    layer.paste(part, pos, part)
    im = Image.alpha_composite(im, layer)

# text
FONT_DIRS = ["/usr/local/share/fonts/JetBrainsMonoNerd", "/usr/share/fonts/truetype/jetbrains-mono"]
fb = fr = None
for fd in FONT_DIRS:
    try:
        fb = ImageFont.truetype(f"{fd}/JetBrainsMonoNerdFont-Bold.ttf", 64)
        fr = ImageFont.truetype(f"{fd}/JetBrainsMonoNerdFont-Regular.ttf", 30)
        break
    except OSError:
        continue
if fb is None:
    fb = fr = ImageFont.load_default()
tx = ImageDraw.Draw(im)
tx.text((int(W * 0.085), int(H * 0.86)), "kali", font=fb, fill=(137, 180, 250, 235))
tx.text((int(W * 0.085) + fb.getlength("kali") + 18, int(H * 0.86)), "// badass", font=fb, fill=(205, 214, 244, 140))
tx.text((int(W * 0.087), int(H * 0.86) + 92), "authorized testing only  ·  stay in scope  ·  document everything", font=fr, fill=(108, 112, 134, 200))
im.convert("RGB").save(out, quality=95)
