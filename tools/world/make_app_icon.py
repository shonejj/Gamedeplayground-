"""Draw the app icon: a striped wing over a snowy peak. 1024x1024 with no see-through parts, as stores want.

    python tools/world/make_app_icon.py game/mountain/ui/app_icon.png
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 2048  # drawn at twice the size, then shrunk for smooth edges
STRIPES = ["#d9382e", "#f08a24", "#2f5fc4", "#f7f4ec", "#f7f4ec", "#f7f4ec", "#2f5fc4", "#f08a24", "#d9382e"]


def sky():
    t = np.linspace(0, 1, SIZE)[:, None, None]
    top, low = np.array([74, 134, 204]), np.array([206, 228, 246])
    return Image.fromarray(np.broadcast_to(top + (low - top) * t**0.8, (SIZE, SIZE, 3)).astype("uint8"))


def ridge(points, seed, rough):
    """A line of peaks with small random steps between the given points."""
    rng, out = np.random.default_rng(seed), []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for t in np.linspace(0, 1, 9)[:-1]:
            out.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + (rng.normal(0, rough) if t else 0)))
    return [*out, points[-1]]


def mountain(d):
    d.polygon([*ridge([(0, 1420), (330, 1230), (620, 1400), (1500, 1330), (1800, 1190), (SIZE, 1300)], 3, 12), (SIZE, SIZE), (0, SIZE)], fill="#a9c6e6")
    left = ridge([(120, SIZE), (560, 1610), (1000, 1080)], 5, 16)
    right = ridge([(1000, 1080), (1420, 1560), (1990, SIZE)], 8, 16)
    fold = ridge([(1000, 1080), (1070, 1330), (960, 1600), (1090, SIZE)], 2, 14)
    d.polygon([*left, *right, (SIZE, SIZE), (0, SIZE)], fill="#f6faff")
    d.polygon([*fold, (1990, SIZE), *right[::-1]], fill="#9db9dd")
    for crag in ([(620, 1720), (700, 1560), (745, 1640), (800, 1500), (850, 1700), (740, 1790)], [(1190, 1520), (1250, 1420), (1330, 1560), (1420, 1640), (1300, 1690)]):
        d.polygon(crag, fill="#5a6079")


def wing(d, cx, cy):
    """Two arcs, an outer and an inner one, cut into stripes."""
    def rim(t, wide, high, drop):
        a = (t - 0.5) * 2.5
        return cx + wide * math.sin(a), cy - high * math.cos(a) + drop

    for i, color in enumerate(STRIPES):
        steps = [i / 9 + k / 9 / 12 for k in range(13)]
        d.polygon([rim(t, 800, 620, 0) for t in steps] + [rim(t, 745, 430, 60) for t in steps[::-1]], fill=color)
    rider = (cx, cy + 420)
    for t in (0.04, 0.27, 0.5, 0.73, 0.96):
        d.line([rim(t, 745, 430, 60), rider], fill="#25365c", width=9)
    x, y = rider
    for side in (-1, 1):  # skis
        d.line([(x + side * 34 - 120, y + 236), (x + side * 34 + 150, y + 176)], fill="#e2542c", width=26)
        d.line([(x + side * 20, y + 110), (x + side * 34, y + 200)], fill="#25365c", width=46)
    d.rounded_rectangle((x - 66, y - 34, x + 66, y + 130), 50, fill="#d9382e")
    d.ellipse((x - 56, y - 130, x + 56, y - 18), fill="#1f8f7d")


image = sky()
mountain(ImageDraw.Draw(image))
shade = Image.new("L", (SIZE, SIZE))
wing(ImageDraw.Draw(shade), 1024 + 30, 900 + 46)
shade = shade.point(lambda v: 90 if v else 0).filter(ImageFilter.GaussianBlur(26))
image.paste(Image.new("RGB", image.size, "#1d3a68"), mask=shade)
wing(ImageDraw.Draw(image), 1024, 900)
image.resize((1024, 1024), Image.LANCZOS).save(sys.argv[1], optimize=True)
print("wrote", sys.argv[1])
