"""Small noise toolbox: gradient noise, layered noise and droplet erosion, all in numpy."""
import numpy as np


def perlin(x, y, seed):
    rng = np.random.default_rng(seed)
    perm = np.concatenate([p := rng.permutation(256), p])
    angle = rng.random(256) * 2 * np.pi
    gx, gy = np.cos(angle), np.sin(angle)
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    xf, yf = x - xi, y - yi
    u, v = (t * t * t * (t * (t * 6 - 15) + 10) for t in (xf, yf))

    def corner(dx, dy):
        g = perm[perm[(xi + dx) & 255] + ((yi + dy) & 255)]
        return gx[g] * (xf - dx) + gy[g] * (yf - dy)

    top = corner(0, 0) * (1 - u) + corner(1, 0) * u
    bottom = corner(0, 1) * (1 - u) + corner(1, 1) * u
    return (top * (1 - v) + bottom * v) * 1.5


def fbm(x, y, seed, octaves=5, gain=0.5):
    total, amp, norm = 0.0, 1.0, 0.0
    for i in range(octaves):
        total = total + amp * perlin(x * 2**i, y * 2**i, seed + i)
        norm += amp
        amp *= gain
    return total / norm


def ridged(x, y, seed, octaves=5, gain=0.5):
    """Sharp crests and broad valleys, 0..1."""
    total, amp, norm, weight = 0.0, 1.0, 0.0, 1.0
    for i in range(octaves):
        n = (1 - np.abs(perlin(x * 2**i, y * 2**i, seed + i))) ** 2
        total = total + amp * n * weight
        weight = np.clip(n * 1.4, 0, 1)
        norm += amp
        amp *= gain
    return total / norm


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bilinear(h, u, v):
    """Sample h at column u, row v (in cells)."""
    u = np.clip(u, 0, h.shape[1] - 1.001)
    v = np.clip(v, 0, h.shape[0] - 1.001)
    i, j = u.astype(int), v.astype(int)
    a, b = u - i, v - j
    return (h[j, i] * (1 - a) + h[j, i + 1] * a) * (1 - b) + (h[j + 1, i] * (1 - a) + h[j + 1, i + 1] * a) * b


def erode(h, cell, drops, steps, seed, strength=1.0, batches=10):
    """Let rain drops run downhill, picking up and dropping soil. Gives natural gullies and fans."""
    rng = np.random.default_rng(seed)
    h = np.ascontiguousarray(h / cell)  # work in cells so slopes are plain numbers
    flat = h.ravel()  # a view, so changes land in h
    rows, cols = h.shape
    per = drops // batches
    for _ in range(batches):
        x, y = rng.random(per) * (cols - 3) + 1, rng.random(per) * (rows - 3) + 1
        dx = np.zeros(per)
        dy = np.zeros(per)
        speed, water, soil = np.ones(per), np.ones(per), np.zeros(per)
        for _ in range(steps):
            i, j = x.astype(int), y.astype(int)
            a, b = x - i, y - j
            h00, h10, h01, h11 = h[j, i], h[j, i + 1], h[j + 1, i], h[j + 1, i + 1]
            gx = (h10 - h00) * (1 - b) + (h11 - h01) * b
            gy = (h01 - h00) * (1 - a) + (h11 - h10) * a
            here = (h00 * (1 - a) + h10 * a) * (1 - b) + (h01 * (1 - a) + h11 * a) * b
            dx, dy = dx * 0.35 - gx * 0.65, dy * 0.35 - gy * 0.65
            length = np.sqrt(dx * dx + dy * dy) + 1e-9
            dx, dy = dx / length, dy / length
            nx, ny = np.clip(x + dx, 1, cols - 2.01), np.clip(y + dy, 1, rows - 2.01)
            drop = bilinear(h, nx, ny) - here
            room = np.maximum(-drop, 0.01) * speed * water * 3.0
            change = np.where(
                (soil > room) | (drop > 0),
                np.where(drop > 0, np.minimum(drop, soil), (soil - room) * 0.3),
                -np.minimum((room - soil) * 0.25, np.maximum(-drop, 0)),
            ) * strength
            soil = np.maximum(soil - change, 0)
            for w, jj, ii in (
                ((1 - a) * (1 - b), j, i), (a * (1 - b), j, i + 1), ((1 - a) * b, j + 1, i), (a * b, j + 1, i + 1)
            ):
                np.add.at(flat, jj * cols + ii, change * w)
            speed = np.sqrt(np.maximum(speed * speed * 0.9 - drop * 2, 0.01))
            water *= 0.985
            x, y = nx, ny
    return h * cell
