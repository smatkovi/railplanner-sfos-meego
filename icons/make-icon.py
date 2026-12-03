#!/usr/bin/env python3
"""Launcher icon: the original RailPlanner icon cut to the Harmattan icon shape.

The shape is the one measured on the blanco theme icons (icon-l-browser,
-camera, -gallery ...): superellipse |x/R|^n + |y/R|^n = 1, n = 2.75,
R = 39/80 of the size, centred. It is rendered 8x supersampled so every size
(80 for MeeGo, 86/108/128/172 for Sailfish) has the same soft edge as the
stock icons. Pass a Harmattan icon-l-*.png as 2nd argument to compare the
80 px mask against the original pixel by pixel.

    make-icon.py [icon.png | .xapk] [icon-l-browser.png]

Default source: icons/railplanner-512.png (own artwork, icons/artwork.py).
For a private build with the original Rail Planner icon pass the user's own
.xapk (its icon.png is Eurail's artwork -- never publish such packages).
Output goes to sailfish/icons/NxN/railplanner.png and meego/icons/.
"""
import sys
from PIL import Image, ImageChops

def mask(size, ss=8):
    n, big = 2.75, size * ss
    R, c = 39 / 80 * big, big / 2
    m = Image.new("L", (big, big))
    px = m.load()
    for y in range(big):
        dy = abs((y + 0.5 - c) / R) ** n
        if dy >= 1: continue
        half = R * (1 - dy) ** (1 / n)
        for x in range(int(c - half), int(c + half) + 1):
            if 0 <= x < big and abs((x + 0.5 - c) / R) ** n + dy <= 1:
                px[x, y] = 255
    return m.resize((size, size), Image.BOX)

def main():
    import io, os, zipfile
    arg = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] else os.path.join(os.path.dirname(os.path.abspath(__file__)), "railplanner-512.png")
    if arg.endswith((".xapk", ".apk")):
        src = Image.open(io.BytesIO(zipfile.ZipFile(arg).read("icon.png"))).convert("RGBA")
    else:
        src = Image.open(arg).convert("RGBA")
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    for s in (80, 64, 86, 108, 128, 172):
        if s in (80, 64):
            dest = os.path.join(root, "meego", "icons", f"railplanner-{s}.png")
        else:
            dest = os.path.join(root, "sailfish", "icons", f"{s}x{s}", "railplanner.png")
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        m = mask(s)
        img = src.resize((s, s), Image.LANCZOS)
        img.putalpha(ImageChops.multiply(img.split()[3], m))
        img.save(dest)
        if s == 80 and len(sys.argv) > 2:
            ref = Image.open(sys.argv[2]).convert("RGBA").split()[3]
            d = list(ImageChops.difference(ref, m).getdata())
            print(f"80px mask vs {sys.argv[2].rsplit('/',1)[-1]}: mean {sum(d)/len(d):.2f}/255, max {max(d)}")
    print("icons written")

main()
