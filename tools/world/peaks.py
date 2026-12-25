"""The bones of the mountains: where the ridges run, how high and how steep they are, and what every great peak looks
like. rivers.py then cuts valleys into this, and land.py adds everything small.

A ridge is a line of points (x, z, height). To both sides the ground falls away, steeply at first and more and more
gently below, as mountains do that were shaped by ice. steep: how many metres it falls for each metre beside the crest,
to the left and to the right of the way the line runs.
"""
import numpy as np

from noise import fbm, ridged, smoothstep

VALLEY = 105.0

CURVE = 1.6  # 1 would be a straight slope; more makes it steeper above and gentler below

# The mountain you play on: the line, how steep to the left and right, and how high the ground at its foot lies.
RIDGES = [
    # The Crown: a horn with sharp ridges. Walls of 1300 m look at Highdeck and at the gorge, a bright bowl of snow
    # opens to the evening sun in the west.
    ([(-340, -1280, 2240), (-262, -1185, 1790), (-165, -1055, 1360), (-75, -880, 960), (-20, -760, 790)], (3.4, 3.2), 560),
    ([(-340, -1280, 2240), (-450, -1195, 1880), (-590, -1060, 1560), (-690, -930, 1370), (-770, -800, 1290)], (3.2, 1.2), 640),
    ([(-340, -1280, 2240), (-470, -1400, 1830), (-700, -1520, 1560), (-1000, -1500, 1400), (-1300, -1360, 1450)], (0.85, 2.2), 700),
    ([(-340, -1280, 2240), (-230, -1430, 1740), (-60, -1640, 1480), (60, -1900, 1560), (-40, -2250, 1700)], (2.4, 3.2), 640),
    # The broad hill below Highdeck, and the shoulder that comes down from Windy Saddle.
    ([(-20, -760, 790), (0, -640, 775), (-40, -350, 610), (-170, 220, 375), (-270, 700, 225), (-340, 1250, 125)], (0.38, 0.36), 105),
    ([(-770, -800, 1290), (-880, -480, 1070), (-830, -120, 830), (-690, 200, 600), (-560, 560, 380), (-480, 900, 190)], (1.0, 0.6), 105),
    # The western wall, high in the north and low where the evening sun comes in.
    ([(-1500, -1300, 1500), (-1850, -1450, 1420), (-2150, -1250, 1500), (-2080, -700, 1250), (-2080, -250, 1040),
      (-2120, 250, 760), (-2200, 800, 430)], (2.6, 2.2), 250),
    ([(-2080, -300, 1040), (-1800, -80, 760), (-1640, 180, 420)], (1.0, 0.9), 200),
    # Little Sister, the ridge with the pines, and the way up to the towers behind.
    ([(1620, -1420, 1260), (1400, -1300, 1200), (1180, -1120, 1140), (1230, -820, 900), (1260, -450, 720), (1190, -60, 580),
      (1180, 330, 430), (1010, 800, 260), (850, 1230, 130)], (0.75, 0.80), 105),
    ([(1620, -1420, 1260), (1950, -1150, 1200), (2130, -500, 1080), (2080, 200, 860), (2120, 900, 640), (2300, 1500, 500)], (1.8, 2.2), 200),
    # The comb: a long saw of rock that closes the north.
    ([(-2300, -2300, 1700), (-1500, -2150, 1840), (-800, -2260, 1620), (-40, -2250, 1700), (700, -2120, 1900),
      (1300, -2280, 1700), (2300, -2200, 2000)], (2.0, 2.6), 500),
]
# Broad ways of calm snow through all this rock: points of the line, and how far the snow reaches to each side there.
SNOWFIELDS = [
    # From the Crown between the dome and the great wall down to the valley: the longest way there is.
    [(-350, -1290, 2190, 26), (-480, -1360, 2060, 60), (-690, -1405, 1880, 100), (-930, -1340, 1690, 130), (-1010, -1130, 1530, 140),
     (-960, -900, 1370, 140), (-1040, -680, 1210, 140), (-1090, -440, 1040, 140), (-1020, -200, 880, 140), (-900, 30, 730, 140),
     (-790, 260, 590, 140), (-690, 500, 450, 130), (-600, 740, 330, 120), (-470, 980, 225, 110), (-340, 1190, 150, 100)],
    [(-1280, -880, 1350, 60), (-1330, -640, 1190, 110), (-1340, -380, 1020, 120), (-1400, -120, 840, 120), (-1480, 120, 650, 120),
     (-1420, 380, 470, 120), (-1250, 600, 320, 110), (-1080, 720, 190, 100)],
    [(0, -650, 768, 70), (-260, -470, 690, 90), (-440, -300, 610, 100), (-300, -80, 530, 100), (-60, 60, 460, 100)],
    [(1180, -1120, 1140, 30), (1020, -960, 1040, 90), (880, -740, 930, 110), (960, -480, 800, 110), (1120, -260, 680, 100), (1180, -60, 580, 80),
     (960, 140, 480, 100), (860, 380, 400, 110), (960, 640, 310, 110), (960, 900, 220, 100), (850, 1200, 145, 90)],
]
# Towers of bare rock: x, z, height, radius of the top, how much of it stands out.
TOWERS = [
    (1560, -1500, 2010, 46, 900), (1390, -1630, 1800, 36, 740), (1715, -1350, 1690, 40, 640), (1480, -1730, 1610, 26, 560),
    (1880, -1180, 1500, 30, 420), (1235, -1780, 1520, 30, 460), (1650, -1590, 1700, 24, 560),
]
# The Crown has its name from the broken teeth around its top: x, z, height, radius, how tall.
TEETH = [
    (-296, -1291, 2236, 20, 260), (-318, -1326, 2196, 16, 170), (-356, -1334, 2166, 13, 120), (-303, -1243, 2178, 15, 190),
    (-270, -1212, 2075, 20, 170), (-240, -1312, 2060, 26, 260), (-222, -1160, 1850, 24, 170), (-190, -1110, 1700, 22, 150),
    (-440, -1206, 1960, 20, 150), (-505, -1140, 1800, 18, 130), (-420, -1378, 2050, 16, 140),
]
DOMES = [(-1420, -1230, 1580, 640, 480)]  # x, z, height, radius, how far its edge lies below the top

# The giants around it: x, z, height, kind, a number that makes each one different.
GIANTS = [
    (2300, 6700, 4300, "horn", 3), (-700, 7900, 3500, "wall", 5), (5600, 6200, 3500, "towers", 8), (5900, 2300, 3300, "horn", 12),
    (5700, -1500, 3100, "wall", 15), (4300, -4700, 3700, "horn", 17), (900, -5300, 3300, "towers", 21), (-2300, -5000, 3500, "horn", 23),
    (-5200, -3900, 3300, "dome", 27), (-6000, -400, 2700, "horn", 31), (-6500, 3600, 1900, "wall", 33), (-3500, 7600, 2300, "dome", 37),
    (9000, 9200, 4700, "horn", 41), (1500, 11000, 4200, "horn", 43), (9800, 3800, 4200, "dome", 45), (9700, -2500, 4400, "horn", 47),
    (8300, -8200, 4500, "wall", 51), (2800, -9600, 4600, "horn", 53), (-2800, -9700, 4300, "towers", 57), (-8000, -8300, 4600, "horn", 61),
    (-10300, -3200, 3700, "horn", 63), (-10500, 2600, 2900, "horn", 67), (-9000, 8500, 2300, "wall", 71), (-3600, 11300, 2900, "horn", 73),
]


class Field:
    """Heights on a square grid that things can be raised in."""

    def __init__(self, half, count):
        axis = np.linspace(-half, half, count)
        self.half, self.cell = half, axis[1] - axis[0]
        self.x, self.z = np.meshgrid(axis, axis)
        # Nothing in nature runs dead straight.
        self.bend = 1 + 1.6 * smoothstep(2300, 5000, self.away())
        self.wx = self.x + self.bend * 70 * fbm(self.x / 700, self.z / 700, 11, 4) + 450 * smoothstep(2300, 5000, self.away()) * fbm(self.x / 2600, self.z / 2600, 13, 3)
        self.wz = self.z + self.bend * 70 * fbm(self.x / 700, self.z / 700, 21, 4) + 450 * smoothstep(2300, 5000, self.away()) * fbm(self.x / 2600, self.z / 2600, 23, 3)
        self.h = self.floor()
        self.sheer = np.zeros_like(self.h)  # 1 where rock may stand upright

    def away(self):
        return np.maximum(np.abs(self.x), np.abs(self.z))

    def floor(self):
        """The bottom of the valleys: it rises to the north, and lies in long waves."""
        x, z = self.x, self.z
        h = VALLEY + 30 * fbm(x / 800, z / 800, 41, 4) + 330 * smoothstep(1000, -1500, z) * (1 - smoothstep(3000, 5000, self.away()))
        return h + 420 * ridged(x / 3300, z / 3300, 43, 4) * smoothstep(2600, 6000, np.hypot(x, z))

    def box(self, x0, x1, z0, z1):
        n = self.x.shape[0]
        i, j = (np.clip(int((v + self.half) / self.cell), 0, n) for v in (x0, z0))
        k, m = (np.clip(int((v + self.half) / self.cell) + 2, 0, n) for v in (x1, z1))
        return np.s_[j:m, i:k]

    def ridge(self, points, steep, low):
        apron = 0.24 * min(1.0, (low - VALLEY) / 300)  # at the foot of a wall lies what fell from it
        for k, ((ax, az, ah), (bx, bz, bh)) in enumerate(zip(points[:-1], points[1:])):
            reach = (max(ah, bh) - low) / min(steep) * CURVE + 300 + (low - VALLEY) / max(apron, 0.1)
            here = self.box(min(ax, bx) - reach, max(ax, bx) + reach, min(az, bz) - reach, max(az, bz) + reach)
            x, z = self.wx[here], self.wz[here]
            if x.size == 0:
                continue
            ux, uz = bx - ax, bz - az
            t = np.clip(((x - ax) * ux + (z - az) * uz) / (ux * ux + uz * uz), 0, 1)
            dx, dz = x - ax - t * ux, z - az - t * uz
            d = np.hypot(dx, dz)
            # From one flank to the other without an edge where the line ends.
            side = np.clip((dx * -uz + dz * ux) / np.hypot(ux, uz) / np.maximum(d, 1.0), -1, 1) * 0.5 + 0.5
            fall = steep[0] * (1 - side) + steep[1] * side
            tall = np.maximum(ah + (bh - ah) * t - low, 1.0)
            if k == 0:  # behind a summit its other ridges take over
                behind = -((x - ax) * ux + (z - az) * uz) / np.hypot(ux, uz) / np.maximum(d, 1.0)
                fall = fall + np.maximum(3.4 - fall, 0) * smoothstep(0, 0.5, behind) * (steep[0] > 0.7)
            h = low + tall * np.maximum(1 - d * fall / (tall * CURVE), 0) ** CURVE - apron * d
            self.h[here] = np.maximum(self.h[here], h)

    def block(self, px, pz, top, radius, tall, rng, lean=0.35):
        """A block of granite: every face cracked off at its own angle, some upright and some leaning, and a top that
        is broken too."""
        reach = radius * 1.6 + tall / 2.2
        here = self.box(px - reach, px + reach, pz - reach, pz + reach)
        x, z = self.x[here], self.z[here]
        if x.size == 0:
            return
        size = max(radius / 3, self.cell * 1.5)
        crack = radius * 0.22 * (fbm(x / size / 2, z / size / 2, 25, 3) + 0.8 * ridged(x / size / 3, z / size / 3, 29, 2))
        x, z = x - px, z - pz
        faces = rng.integers(5, 8)
        turn = rng.uniform(0, 6.28)
        up = np.full_like(x, 1e9)
        for k in range(faces):
            a = turn + (k + rng.uniform(-0.3, 0.3)) * 2 * np.pi / faces
            steep = rng.uniform(2.4, 4.0) if rng.random() < lean else rng.uniform(6, 14)
            up = np.minimum(up, (radius * rng.uniform(0.75, 1.2) - x * np.cos(a) - z * np.sin(a) + crack) * steep)
        # The top slopes to one side and has notches.
        a = rng.uniform(0, 6.28)
        along, across = x * np.cos(a) + z * np.sin(a), z * np.cos(a) - x * np.sin(a)
        roof = -rng.uniform(0.3, 0.9) * (along + radius)
        for _ in range(2):
            at, wide = rng.uniform(-0.6, 0.7) * radius, rng.uniform(0.12, 0.25) * radius
            roof = roof - tall * rng.uniform(0.05, 0.12) * (np.abs(across - at) < wide)
        h = top + np.minimum(roof, up)
        stands = (h > self.h[here]) & (h > top - tall)
        self.sheer[here] = np.maximum(self.sheer[here], stands)
        self.h[here] = np.where(stands, h, self.h[here])

    def tower(self, px, pz, top, radius, tall, seed=1):
        """A tower as granite makes them: a main block, lower shoulders leaning against it, and rubble at the foot."""
        rng = np.random.default_rng(seed + int(abs(px) + abs(pz)))
        wide = tall / 750
        reach = radius + 420 * wide + 60
        here = self.box(px - reach, px + reach, pz - reach, pz + reach)
        d = np.hypot(self.wx[here] - px, self.wz[here] - pz)
        drop = np.interp((d - radius) / wide, [0, 90, 180, 280, 420], [0.58, 0.74, 0.90, 1.0, 1.25]) * tall
        self.h[here] = np.maximum(self.h[here], top - drop)
        a = rng.uniform(0, 6.28)
        for low, out, size in ((0.62, 2.6, 1.5), (0.47, 2.0, 1.3), (0.33, 1.5, 1.15), (0.16, 0.95, 0.9), (0.0, 0.0, 1.0)):
            a += np.pi + rng.uniform(-0.7, 0.7)
            r = radius * out * rng.uniform(0.8, 1.15)
            h = top - tall * low * rng.uniform(0.85, 1.15)
            self.block(px + np.cos(a) * r, pz + np.sin(a) * r, h, radius * size, h - top + tall * 0.95, rng)

    def dome(self, px, pz, top, radius, drop):
        here = self.box(px - radius * 1.8, px + radius * 1.8, pz - radius * 1.8, pz + radius * 1.8)
        d = np.hypot(self.wx[here] - px, self.wz[here] - pz) / radius
        self.h[here] = np.maximum(self.h[here], top - drop * d**2.3)

    def snowfields(self):
        """Even slopes for skiing. calm is 1 on them and 0 where the rock may be as wild as it likes."""
        self.calm = np.zeros_like(self.h)
        goal, share = np.zeros_like(self.h), np.full_like(self.h, 1e-9)
        for points in SNOWFIELDS:
            for (ax, az, ah, aw), (bx, bz, bh, bw) in zip(points[:-1], points[1:]):
                reach = max(aw, bw) * 2.6
                here = self.box(min(ax, bx) - reach, max(ax, bx) + reach, min(az, bz) - reach, max(az, bz) + reach)
                x, z = self.x[here], self.z[here]
                ux, uz = bx - ax, bz - az
                t = np.clip(((x - ax) * ux + (z - az) * uz) / (ux * ux + uz * uz), 0, 1)
                d = np.hypot(x - ax - t * ux, z - az - t * uz) / (aw + (bw - aw) * t)
                near = np.exp(-(d**2) * 2.2)
                goal[here] += near * (ah + (bh - ah) * t)
                share[here] += near
                self.calm[here] = np.maximum(self.calm[here], 1 - smoothstep(1.0, 2.4, d))
        self.h += (goal / share - self.h) * self.calm

    def giant(self, px, pz, top, kind, seed):
        """A mountain of the scenery: ridges that branch like a feather."""
        rng = np.random.default_rng(seed)
        foot = 250.0
        tall = top - foot
        if kind == "wall":
            way = np.array([-pz, px]) / np.hypot(px, pz)  # it turns its broad side to you
            line = []
            for k in np.linspace(-1, 1, 9):
                p = np.array([px, pz]) + way * k * tall * 1.15 + rng.normal(0, 130, 2)
                line.append((*p, top - tall * (0.42 * abs(k) ** 1.7 + 0.13 * rng.random())))
            self.ridge(line, (1.7, 1.7), foot)
            arms = [(q, np.arctan2(*(way[::-1])) + np.pi / 2 * s) for q in line[1:-1] for s in (-1, 1)]
            for (x, z, h), a in arms:
                self.arm(rng, x, z, h - 60, a + rng.normal(0, 0.3), foot, 0.8, 1.6, 0)
            return
        if kind == "towers":
            for _ in range(7):
                a, r = rng.uniform(0, 2 * np.pi), tall * 0.26 * np.sqrt(rng.random())
                self.tower(px + np.cos(a) * r, pz + np.sin(a) * r, top - tall * 0.45 * r / (tall * 0.26) * rng.uniform(0.6, 1.1),
                           rng.uniform(70, 120), tall * rng.uniform(0.35, 0.55))
            top -= tall * 0.36
        if kind == "dome":
            self.dome(px, pz, top, tall * 0.42, tall * 0.26)
            top -= tall * 0.12
        count = 4 if kind == "horn" else 5
        turn = rng.uniform(0, 2 * np.pi)
        for k in range(count):
            self.arm(rng, px, pz, top, turn + (k + rng.uniform(-0.18, 0.18)) * 2 * np.pi / count, foot, 1.35, 1.75 if kind == "horn" else 1.35, 1)

    def arm(self, rng, x, z, h, way, foot, long, steep, more):
        """One ridge down from a summit, with side ridges."""
        steps = 7
        size = (h - foot) * long / steps
        line, top = [(x, z, h)], h
        for k in range(1, steps + 1):
            way += rng.normal(0, 0.16)
            x, z = x + np.sin(way) * size, z + np.cos(way) * size
            h = foot + (top - foot) * (1 - k / steps) ** 1.25 * rng.uniform(0.90, 1.06)
            line.append((x, z, min(h, line[-1][2] - 15)))
            if more and k < steps - 1:
                for side in (-1, 1):
                    if rng.random() < 0.8:
                        self.arm(rng, x, z, line[-1][2] - 20, way + side * rng.uniform(0.8, 1.25), foot, 0.75, steep, 0)
        self.ridge(line, (steep * rng.uniform(0.85, 1.15), steep * rng.uniform(0.85, 1.15)), foot)


def bones(half, count):
    field = Field(half, count)
    ground = field.h.copy()
    for giant in GIANTS:
        field.giant(*giant)
    field.h = ground + (field.h - ground) * smoothstep(2050, 3500, field.away())
    for ridge in RIDGES:
        field.ridge(*ridge)
    for dome in DOMES:
        field.dome(*dome)
    for tower in TOWERS:
        field.tower(*tower)
    field.snowfields()
    return field


def teeth(x, z, h):
    """The land with the broken rocks around its summits, which are too small for the coarse grid."""
    field = Field.__new__(Field)
    field.x, field.z, field.h, field.sheer = x, z, h.copy(), np.zeros_like(h)
    field.half, field.cell = x[0, -1], x[0, 1] - x[0, 0]
    for px, pz, top, radius, tall in TEETH:
        field.block(px, pz, top, radius, tall, np.random.default_rng(int(abs(px))), 0.2)
    return field.h
