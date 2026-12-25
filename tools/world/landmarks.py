"""Where the colossal landmarks stand. The models are in kit_landmarks.py, the game puts them up in places/landmarks.gd."""
import numpy as np

import land
from land import at

RIBS = ("Great White", 0.41, 9, 27.0)  # over which run, from where on, how many pairs, how far apart
NEEDLE_TOP = 696.0
DOOR = (-1452.0, 985.0)  # over the lantern trail on the lake, which runs from south to north here
GATE = land.PADS["gate"][:2]  # on the ridge below Windy Saddle: from the Long Ribbon the evening sun stands right in it
FALLS = (-204.0, -1138.0, 0.0, 1.0)  # the rim, and which way it falls
SLEEPERS = [(-872, -690, 1.05), (-884, -640, 0.8), (-880, -588, 1.2), (-892, -540, 0.9), (-884, -492, 1.35), (-872, -440, 0.85), (-866, -392, 1.1)]
SERACS = (-1420, -1230, 340, 700)  # around the ice dome: middle, from how far to how far


def place(w):
    h, water = w["h"], land.LAKE[3]
    ground = lambda x, z: float(at(h, x, z))
    name, begin, count, gap = RIBS
    run = w["runs"][name]
    long = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(run[:, [0, 2]], axis=0).T))])
    ribs = []
    for k in range(count):
        s = begin * long[-1] + k * gap
        x, z = np.interp(s, long, run[:, 0]), np.interp(s, long, run[:, 2])
        bx, bz = np.interp(s + 9, long, run[:, 0]) - x, np.interp(s + 9, long, run[:, 2]) - z
        yaw = np.arctan2(bx, bz)
        size = 7.6 + 4.2 * np.sin(np.pi * (k + 0.7) / (count + 0.4))
        for side in (0, np.pi):
            out = 3.1 * size
            foot = ground(x - np.cos(yaw + side) * out, z + np.sin(yaw + side) * out)
            ribs.append([x, foot, z, yaw + side, size])
    towers = []
    rng = np.random.default_rng(91)
    mx, mz, r0, r1 = SERACS
    away = np.maximum(w["field"]["kind"], 0) > 0
    while len(towers) < 150:
        a, r = rng.uniform(-1.1, 1.5), rng.uniform(r0, r1)
        x, z = mx + np.sin(a) * r, mz + np.cos(a) * r
        rise = np.hypot(ground(x + 6, z) - ground(x - 6, z), ground(x, z + 6) - ground(x, z - 6)) / 12
        near = np.min([np.hypot(x - q[:, 0], z - q[:, 2]).min() for q in w["runs"].values()])
        if 0.55 < rise < 2.2 and near > 60 and at(away.astype(float), x, z) < 0.1 and ground(x, z) > 1250:
            towers.append([x, ground(x, z) - 2.0, z, rng.uniform(0, 6.28), rng.uniform(4.5, 10.5)])
        elif rng.random() < 0.0005:
            break
    x, z = GATE
    gate = [x, ground(x, z) + 2.0, z, np.arctan2(-0.80, 0.60), 10.0]
    return {
        "ribs": ribs, "seracs": towers, "gate": gate,
        "door": [DOOR[0], water, DOOR[1], 0.0, 10.0],
        "needle": [land.NEEDLE[0], NEEDLE_TOP - 240.0, land.NEEDLE[1], 0.4, 10.0],
        "sleepers": [[x, ground(x, z), z, x * 1.7 % 6.28, 10.0 * s] for x, z, s in SLEEPERS],
        "falls": [FALLS[0], ground(*FALLS[:2]), FALLS[1], FALLS[2], FALLS[3]],
    }


def keep_free():
    """Circles in which no trees, rocks or pieces of cliff may stand."""
    fall = [(FALLS[0] + FALLS[2] * s, FALLS[1] + FALLS[3] * s, 34) for s in range(0, 190, 24)]
    return fall + [(*land.NEEDLE, 34), (GATE[0] - 32, GATE[1] - 24, 16), (GATE[0] + 32, GATE[1] + 24, 16)] + [(x, z, 14 * s) for x, z, s in SLEEPERS]
