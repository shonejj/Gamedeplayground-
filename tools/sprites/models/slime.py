"""The slime (first enemy, also attacks the beacon) and its king, which wears a crown.

    python tools/sprites/models/slime.py art/models
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from rig import build, wave  # noqa: E402

BONES = {"body": ((0, 0, 0), (0, 0, 0.6), None)}

PARTS = [
    ("ball", "body", "leaf", (0, 0, 0.27), (0.86, 0.80, 0.56)),
    ("ball", "body", "lime", (0, -0.02, 0.36), (0.62, 0.58, 0.44)),
    ("ball", "body", "cream", (0.17, -0.33, 0.36), (0.17, 0.12, 0.19)),
    ("ball", "body", "cream", (-0.17, -0.33, 0.36), (0.17, 0.12, 0.19)),
    ("cube", "body", "ink", (0.17, -0.40, 0.35), (0.07, 0.05, 0.10)),
    ("cube", "body", "ink", (-0.17, -0.40, 0.35), (0.07, 0.05, 0.10)),
]

CROWN = [("cube", "body", "amber", (0, 0.02, 0.58), (0.34, 0.34, 0.07))] + [
    ("spike", "body", "gold", (x, 0.02 + y, 0.67), (0.13, 0.13, 0.17))
    for x in (-0.12, 0, 0.12) for y in (-0.12, 0, 0.12) if x or y
]


def squash(amount):  # keeps roughly the same volume while stretching
    return (1 - amount * 0.45, 1 + amount)


ANIMS = {
    "idle": (4, True, lambda t: {"body": (0, 0, 0, squash(0.10 * wave(t)))}),
    "walk": (6, True, lambda t: {"body": (0, 0, 0.16 * max(wave(t), 0), squash(0.30 * wave(t)))}),
    "windup": (2, False, lambda t: {"body": (-0.1, 0, 0, squash(-0.25 - 0.2 * t))}),
    "attack": (3, False, lambda t: {"body": (0.35, 0, 0.12, squash(0.4 - 0.4 * t))}),
}

if __name__ == "__main__":
    build(f"{sys.argv[1]}/slime.glb", BONES, PARTS, ANIMS)
    build(f"{sys.argv[1]}/slime_king.glb", BONES, PARTS + CROWN, ANIMS)
