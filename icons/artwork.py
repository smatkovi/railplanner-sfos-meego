#!/usr/bin/env python3
"""Own launcher artwork (no Eurail material): a rail pass ticket with a
train front and a QR corner on a dark violet gradient. Writes
icons/railplanner-512.png, the default source for make-icon.py."""
import os
from PIL import Image, ImageDraw

S = 2048  # draw large, scale down once
img = Image.new("RGBA", (S, S))
d = ImageDraw.Draw(img)
top, bot = (58, 44, 120), (24, 18, 58)
for y in range(S):
    t = y / (S - 1)
    d.line([(0, y), (S, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,))

GELB, WEISS, DUNKEL = (253, 185, 36, 255), (250, 250, 250, 255), (33, 27, 70, 255)
# ticket with two notches, slightly rotated
tk = Image.new("RGBA", (S, S), (0, 0, 0, 0))
t = ImageDraw.Draw(tk)
x0, y0, x1, y1 = 330, 560, 1718, 1490
t.rounded_rectangle([x0, y0, x1, y1], radius=110, fill=WEISS)
for cy in ((y0 + y1) // 2,):
    t.ellipse([x0 - 90, cy - 90, x0 + 90, cy + 90], fill=(0, 0, 0, 0))
    t.ellipse([x1 - 90, cy - 90, x1 + 90, cy + 90], fill=(0, 0, 0, 0))
# perforation
for yy in range(y0 + 70, y1 - 40, 70):
    t.ellipse([1270 - 14, yy - 14, 1270 + 14, yy + 14], fill=(200, 200, 210, 255))
# train front (left part of the ticket)
t.rounded_rectangle([520, 700, 1110, 1330], radius=150, fill=GELB)
t.rounded_rectangle([600, 790, 1030, 1010], radius=50, fill=DUNKEL)       # windscreen
t.ellipse([610, 1120, 730, 1240], fill=WEISS)                              # lights
t.ellipse([900, 1120, 1020, 1240], fill=WEISS)
t.rectangle([600, 1330, 690, 1400], fill=GELB)                             # wheels/feet
t.rectangle([940, 1330, 1030, 1400], fill=GELB)
# QR-like corner (right part)
q0x, q0y, c = 1345, 860, 46
muster = ["1110111", "1010101", "1110111", "0001000", "1101011", "0110110", "1011101"]
for r, zeile in enumerate(muster):
    for k, v in enumerate(zeile):
        if v == "1":
            t.rectangle([q0x + k * c, q0y + r * c, q0x + k * c + c - 8, q0y + r * c + c - 8], fill=DUNKEL)
tk = tk.rotate(-8, resample=Image.BICUBIC, center=(S // 2, S // 2))
img.alpha_composite(tk)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "railplanner-512.png")
img.resize((512, 512), Image.LANCZOS).save(out)
print(out)
