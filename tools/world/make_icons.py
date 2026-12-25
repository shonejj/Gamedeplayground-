"""Draw all small signs of menus and buttons into one picture, so that drawing them takes one step.

    python tools/world/make_icons.py game/mountain/ui

ui/icons.gd knows them by the same names, in the same order.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

CELL, BIG, COLUMNS = 128, 768, 5  # drawn large, then shrunk for smooth edges
WHITE, CLEAR = (255, 255, 255, 255), (255, 255, 255, 0)
U = BIG / 24.0  # signs are thought of as 24 units wide


def line(d, points, width=2.4, color=WHITE):
    points = [(x * U, y * U) for x, y in points]
    d.line(points, fill=color, width=round(width * U), joint="curve")
    r = width * U / 2
    for x, y in points:
        d.ellipse((x - r, y - r, x + r, y + r), fill=color)


def shape(d, points, color=WHITE):
    d.polygon([(x * U, y * U) for x, y in points], fill=color)


def dot(d, x, y, r, color=WHITE):
    d.ellipse(((x - r) * U, (y - r) * U, (x + r) * U, (y + r) * U), fill=color)


def box(d, x0, y0, x1, y1, r, color=WHITE):
    d.rounded_rectangle((x0 * U, y0 * U, x1 * U, y1 * U), r * U, fill=color)


def arc(x, y, r, start, end, steps=40):
    """Points on a circle; angles in degrees, 0 is to the right and it goes round like a clock."""
    return [
        (x + r * math.cos(math.radians(start + (end - start) * i / steps)), y + r * math.sin(math.radians(start + (end - start) * i / steps)))
        for i in range(steps + 1)
    ]


def turning(d, start, end, r=7.2, width=2.5):
    """Most of a circle that ends in an arrow."""
    line(d, arc(12, 12.4, r, start, end), width)
    way = 1 if end > start else -1
    a = math.radians(end)
    x, y = 12 + r * math.cos(a), 12.4 + r * math.sin(a)
    tx, ty = -math.sin(a) * way, math.cos(a) * way
    shape(d, [(x + tx * 5.4, y + ty * 5.4), (x + math.cos(a) * 4.3, y + math.sin(a) * 4.3), (x - math.cos(a) * 4.3, y - math.sin(a) * 4.3)])


def disc(d):
    dot(d, 12, 12, 11.8)


def ring(d):
    dot(d, 12, 12, 11.8)
    dot(d, 12, 12, 11.3, CLEAR)


def jump(d):  # an open wing with somebody under it
    top = arc(12, 13.2, 9.2, 205, 335)
    low = [(x, 13.2 + (y - 13.2) * 0.52 + 0.4) for x, y in top]
    shape(d, top + low[::-1])
    line(d, [low[2], (12, 18.4)], 1.1)
    line(d, [low[-3], (12, 18.4)], 1.1)
    line(d, [low[20], (12, 18.4)], 1.1)
    dot(d, 12, 19.3, 2.0)


def trick(d):  # a turn that has not ended yet
    turning(d, 160, 415)


def tuck(d):
    for x in (0, 7):
        line(d, [(5.5 + x, 5.5), (11.8 + x, 12), (5.5 + x, 18.5)], 2.5)


def chart(d):  # a folded map
    for i, x in enumerate((3, 9.3, 15.6)):
        a, b = (0, 1.8) if i % 2 == 0 else (1.8, 0)
        shape(d, [(x, 4.4 + a), (x + 5.5, 4.4 + b), (x + 5.5, 17.8 + b), (x, 17.8 + a)])


def pause(d):
    line(d, [(8.4, 6), (8.4, 18)], 3.0)
    line(d, [(15.6, 6), (15.6, 18)], 3.0)


def play(d):
    line(d, [(8.6, 5.6), (18.4, 12), (8.6, 18.4), (8.6, 5.6)], 2.6)
    shape(d, [(8.6, 5.6), (18.4, 12), (8.6, 18.4)])


def gear(d):  # crossed skis
    for s in (-1, 1):
        line(d, [(12 - 7.0 * s, 20.6), (12 + 5.6 * s, 5.6), (12 + 6.7 * s, 3.4)], 2.3)
    for s in (-1, 1):
        line(d, [(12 - 5.0 * s, 16.4), (12 - 3.2 * s, 18.0)], 1.2)


def pad(d):  # a controller
    body = arc(7.4, 12.2, 5.2, 180, 270) + arc(16.6, 12.2, 5.2, 270, 360) + [(22.4, 17.4)] + arc(20.2, 17.6, 2.2, 0, 140) + [(15.2, 15.6), (8.8, 15.6)] + arc(3.8, 17.6, 2.2, 40, 180) + [(2.2, 13)]
    shape(d, body)
    line(d, [(6.0, 11.4), (9.4, 11.4)], 1.3, CLEAR)
    line(d, [(7.7, 9.7), (7.7, 13.1)], 1.3, CLEAR)
    dot(d, 16.0, 12.6, 1.15, CLEAR)
    dot(d, 18.0, 10.2, 1.15, CLEAR)


def sliders(d):
    for y, x in ((6, 15.4), (12, 8.6), (18, 13.6)):
        line(d, [(3.8, y), (20.2, y)], 1.9)
        dot(d, x, y, 3.5, CLEAR)
        dot(d, x, y, 2.5)


def flag(d):
    line(d, [(6.4, 3.8), (6.4, 20.6)], 2.2)
    shape(d, [(7.4, 4.0), (19.8, 7.9), (7.4, 12.6)])


def full(d):  # to the corners
    for sx in (-1, 1):
        for sy in (-1, 1):
            line(d, [(12 + 3.4 * sx, 12 + 8 * sy), (12 + 8 * sx, 12 + 8 * sy), (12 + 8 * sx, 12 + 3.4 * sy)], 2.3)


def door(d):  # out
    line(d, [(12.4, 4.2), (4.8, 4.2), (4.8, 19.8), (12.4, 19.8)], 2.3)
    line(d, [(10.4, 12), (18.6, 12)], 2.3)
    line(d, [(15.8, 8.2), (19.6, 12), (15.8, 15.8)], 2.3)


def back(d):
    line(d, [(20, 12), (5, 12)], 2.6)
    line(d, [(11, 5.8), (4.8, 12), (11, 18.2)], 2.6)


def again(d):  # from the start
    turning(d, 20, -205)


def sound(d):
    shape(d, [(3.4, 9.2), (7.2, 9.2), (12, 4.8), (12, 19.2), (7.2, 14.8), (3.4, 14.8)])
    line(d, arc(12.4, 12, 3.4, -50, 50), 1.9)
    line(d, arc(12.4, 12, 7.4, -48, 48), 1.9)


def music(d):
    line(d, [(8.6, 17.6), (8.6, 5.6), (18.8, 3.8), (18.8, 15.6)], 2.0)
    shape(d, [(8.0, 5.4), (19.6, 3.2), (19.6, 6.8), (8.0, 9.0)])
    dot(d, 6.2, 17.8, 2.9)
    dot(d, 16.4, 15.9, 2.9)


def picture(d):  # mountains in a frame, for how fine the picture is
    box(d, 2.6, 4.4, 21.4, 19.6, 2.6)
    box(d, 4.4, 6.2, 19.6, 17.8, 1.2, CLEAR)
    shape(d, [(5.2, 17.8), (10.6, 9.4), (13.4, 13.8), (15.0, 11.8), (19.0, 17.8)])
    dot(d, 15.6, 8.8, 1.2)


def soft(d):  # soft edges: a drop
    shape(d, [(12, 2.6)] + arc(12, 14.4, 6.6, -28, 208))


def buzz(d):  # a pad that shakes
    box(d, 8.2, 4.4, 15.8, 19.6, 2.0)
    for s in (-1, 1):
        line(d, [(12 + 6.6 * s, 8.2), (12 + 6.6 * s, 15.8)], 1.7)
        line(d, [(12 + 9.6 * s, 10.2), (12 + 9.6 * s, 13.8)], 1.7)


def hand(d):  # do something
    line(d, [(10.2, 13.5), (10.2, 5.0)], 2.7)
    for x, y in ((13.1, 10.6), (15.8, 11.2), (18.3, 12.2)):
        line(d, [(x, 15.5), (x, y)], 2.4)
    shape(d, [(9.0, 12.4), (19.5, 12.4), (19.5, 16.6), (16.8, 21.2), (10.6, 21.2), (4.6, 14.4), (6.0, 12.8), (9.0, 14.6)])
    dot(d, 5.4, 13.7, 1.15)


def tick(d):
    line(d, [(4.6, 12.6), (9.8, 17.8), (19.6, 6.8)], 2.8)


def lock(d):
    line(d, arc(12, 9.2, 4.2, 180, 360) + [(16.2, 11.6)], 2.0)
    line(d, [(7.8, 9.2), (7.8, 11.6)], 2.0)
    box(d, 5.4, 10.8, 18.6, 20.4, 2.2)


SIGNS = [
    disc, ring, jump, trick, tuck, chart, pause, play, gear, pad, sliders, flag, full, door, back, again, sound, music,
    picture, soft, buzz, hand, tick, lock,
]
sheet = Image.new("RGBA", (CELL * COLUMNS, CELL * math.ceil(len(SIGNS) / COLUMNS)), CLEAR)
for i, draw in enumerate(SIGNS):
    # Only how clear each dot is gets drawn; the colour is white all over, so edges never turn grey.
    cell = Image.new("RGBA", (BIG, BIG), CLEAR)
    draw(ImageDraw.Draw(cell))
    clear = cell.getchannel("A").resize((CELL, CELL), Image.LANCZOS)
    white = Image.new("RGBA", (CELL, CELL), CLEAR)
    white.putalpha(clear)
    sheet.paste(white, (i % COLUMNS * CELL, i // COLUMNS * CELL))
sheet.save(Path(sys.argv[1]) / "icons.png", optimize=True)
print(f"wrote {len(SIGNS)} signs")
