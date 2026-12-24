"""Draw the round touch buttons.

    python tools/world/make_icons.py game/mountain/ui
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

SIZE, BIG = 128, 512  # drawn large, then shrunk for smooth edges
WHITE, NAVY = (255, 255, 255, 240), (23, 41, 74, 120)


def line(d, points, width=34):
    d.line(points, fill=WHITE, width=width, joint="curve")
    for x, y in (points[0], points[-1]):
        d.ellipse((x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=WHITE)


def jump(d):  # an open wing over a rider
    arc = [(256 + 150 * math.sin(a), 270 - 130 * math.cos(a)) for a in (i / 20 * 2.4 - 1.2 for i in range(21))]
    line(d, arc, 44)
    line(d, [arc[1], (256, 372)], 12)
    line(d, [arc[-2], (256, 372)], 12)
    d.ellipse((226, 340, 286, 400), fill=WHITE)


def trick(d):  # a turning arrow
    arc = [(256 + 112 * math.cos(a), 256 + 112 * math.sin(a)) for a in (i / 30 * 4.7 - 0.6 for i in range(31))]
    line(d, arc)
    x, y = arc[0]
    d.polygon([(x - 78, y + 8), (x + 46, y + 40), (x + 26, y - 88)], fill=WHITE)


def tuck(d):  # faster
    for x in (0, 110):
        line(d, [(170 + x - 35, 160), (170 + x + 60, 256), (170 + x - 35, 352)], 40)


def folded(d):
    for x, y in ((130, 0), (214, 26), (298, 0)):
        up = 26 - y
        d.polygon([(x, 160 + y), (x + 76, 160 + up), (x + 76, 340 + up), (x, 340 + y)], fill=WHITE)


def pause(d):
    line(d, [(200, 170), (200, 342)], 50)
    line(d, [(312, 170), (312, 342)], 50)


for name, draw in {"jump": jump, "trick": trick, "tuck": tuck, "map": folded, "pause": pause}.items():
    image = Image.new("RGBA", (BIG, BIG))
    d = ImageDraw.Draw(image)
    d.ellipse((10, 10, BIG - 10, BIG - 10), fill=NAVY, outline=(255, 255, 255, 150), width=12)
    layer = Image.new("RGBA", (BIG, BIG))
    draw(ImageDraw.Draw(layer))
    Image.alpha_composite(image, layer).resize((SIZE, SIZE), Image.LANCZOS).save(Path(sys.argv[1]) / f"icon_{name}.png")
print("wrote 5 icons")
