"""The hero: hooded traveller with a red scarf.

    python tools/sprites/models/hero.py art/models/hero.glb
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from rig import build, wave  # noqa: E402

BONES = {
    "hips": ((0, 0, 0.42), (0, 0, 0.60), None),
    "torso": ((0, 0, 0.60), (0, 0, 0.92), "hips"),
    "head": ((0, 0, 0.92), (0, 0, 1.45), "torso"),
    "arm_l": ((0.23, 0, 0.88), (0.29, 0, 0.55), "torso"),
    "arm_r": ((-0.23, 0, 0.88), (-0.29, 0, 0.55), "torso"),
    "leg_l": ((0.11, 0, 0.45), (0.11, 0, 0.05), "hips"),
    "leg_r": ((-0.11, 0, 0.45), (-0.11, 0, 0.05), "hips"),
    "scarf": ((0, 0.14, 0.94), (0, 0.42, 0.80), "torso"),
}

PARTS = [
    ("cube", "hips", "bark", (0, 0, 0.50), (0.34, 0.24, 0.16)),
    ("cube", "torso", "teal", (0, 0, 0.74), (0.40, 0.27, 0.36)),
    ("cube", "torso", "gold", (0, -0.01, 0.575), (0.42, 0.29, 0.06)),
    ("ball", "head", "skin", (0, -0.02, 1.16), (0.50, 0.46, 0.46)),
    ("ball", "head", "plum", (0, 0.05, 1.24), (0.58, 0.52, 0.50)),
    ("cone", "head", "plum", (0, 0.24, 1.44), (0.26, 0.26, 0.34)),
    ("cube", "head", "ink", (0.10, -0.255, 1.13), (0.065, 0.04, 0.11)),
    ("cube", "head", "ink", (-0.10, -0.255, 1.13), (0.065, 0.04, 0.11)),
    ("cube", "torso", "red", (0, 0, 0.93), (0.40, 0.36, 0.11)),
    ("cube", "scarf", "red", (0, 0.27, 0.87), (0.16, 0.32, 0.06)),
    ("cube", "arm_l", "teal", (0.26, 0, 0.77), (0.13, 0.15, 0.22)),
    ("cube", "arm_r", "teal", (-0.26, 0, 0.77), (0.13, 0.15, 0.22)),
    ("ball", "arm_l", "skin", (0.29, 0, 0.61), (0.14, 0.14, 0.14)),
    ("ball", "arm_r", "skin", (-0.29, 0, 0.61), (0.14, 0.14, 0.14)),
    ("cube", "leg_l", "slate", (0.11, 0, 0.30), (0.15, 0.17, 0.30)),
    ("cube", "leg_r", "slate", (-0.11, 0, 0.30), (0.15, 0.17, 0.30)),
    ("cube", "leg_l", "bark", (0.11, -0.03, 0.08), (0.17, 0.25, 0.16)),
    ("cube", "leg_r", "bark", (-0.11, -0.03, 0.08), (0.17, 0.25, 0.16)),
]

ANIMS = {
    "idle": (4, True, lambda t: {
        "torso": (0, 0, 0.012 * wave(t)), "arm_l": (0, 0.05 + 0.03 * wave(t), 0),
        "arm_r": (0, -0.05 - 0.03 * wave(t), 0), "scarf": (0.25 + 0.15 * wave(t), 0, 0)}),
    "walk": (8, True, lambda t: {
        "hips": (0, 0, 0.035 * abs(wave(t))), "torso": (0.08, 0, 0),
        "leg_l": (0.65 * wave(t), 0, 0), "leg_r": (-0.65 * wave(t), 0, 0),
        "arm_l": (-0.6 * wave(t), 0.08, 0), "arm_r": (0.6 * wave(t), -0.08, 0),
        "scarf": (-0.35 + 0.25 * wave(2 * t), 0.2 * wave(t), 0)}),
    "jump": (2, False, lambda t: {
        "hips": (0, 0, 0.05), "leg_l": (0.7, 0, 0), "leg_r": (-0.35, 0, 0),
        "arm_l": (-0.4, 1.9 - 0.5 * t, 0), "arm_r": (-0.4, -1.9 + 0.5 * t, 0),
        "scarf": (0.8 - 1.6 * t, 0, 0)}),
    "attack": (4, False, lambda t: {
        "torso": (0.25 * wave(t / 2), 0, 0), "leg_l": (0.4, 0, 0), "leg_r": (-0.4, 0, 0),
        "arm_r": (2.7 - 4.0 * t, -0.2, 0), "arm_l": (-0.5, 0.3, 0),
        "scarf": (-0.5 + 0.8 * t, 0, 0)}),
}

if __name__ == "__main__":
    build(sys.argv[1], BONES, PARTS, ANIMS)
