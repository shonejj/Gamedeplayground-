"""World props and the elder. Each entry becomes art/models/<name>.glb.

    python tools/sprites/models/props.py art/models [name ...]
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import hero  # noqa: E402
from rig import build, wave  # noqa: E402

STILL = {"idle": (1, True, lambda t: {})}


def one_bone(name="body", height=1.0):
    return {name: ((0, 0, 0), (0, 0, height), None)}


def flames():
    out = [("cube", "body", "bark", (x, y, 0.08), s) for x, y, s in (
        (0, 0, (0.75, 0.16, 0.14)), (0, 0, (0.16, 0.75, 0.14)))]
    for a, (x, y) in enumerate(((0.42, 0.2), (-0.42, 0.2), (0.4, -0.25), (-0.4, -0.25), (0, 0.47), (0, -0.47))):
        out.append(("ball", "body", "stone" if a % 2 else "slate", (x, y, 0.07), (0.2, 0.2, 0.16)))
    return out + [
        ("spike", "fire", "red", (0, 0, 0.42), (0.52, 0.52, 0.66)),
        ("spike", "fire", "coral", (0.05, -0.16, 0.38), (0.36, 0.30, 0.54)),
        ("spike", "fire", "gold", (-0.02, -0.26, 0.30), (0.22, 0.18, 0.36)),
    ]


def elder():
    swap = {"teal": "moss", "plum": "fog", "red": "gold", "gold": "bark", "slate": "bark"}
    parts = [(s, b, swap.get(c, c), at, size) for s, b, c, at, size in hero.PARTS]
    return parts + [
        ("ball", "head", "cream", (0, -0.2, 0.99), (0.34, 0.2, 0.30)),
        ("cube", "arm_r", "bark", (-0.34, -0.08, 0.72), (0.06, 0.06, 1.35)),
        ("ball", "arm_r", "sky", (-0.34, -0.08, 1.42), (0.17, 0.17, 0.17)),
    ]


MODELS = {
    "tree": (one_bone(), [
        ("cube", "body", "bark", (0, 0, 0.35), (0.26, 0.26, 0.7)),
        ("spike", "body", "moss", (0, 0, 1.05), (1.7, 1.7, 1.1)),
        ("spike", "body", "leaf", (0, 0, 1.6), (1.35, 1.35, 1.0)),
        ("spike", "body", "lime", (0, 0, 2.1), (0.95, 0.95, 0.9)),
    ], STILL),
    "bush": (one_bone(), [
        ("ball", "body", "moss", (0, 0, 0.26), (0.9, 0.8, 0.58)),
        ("ball", "body", "leaf", (0.12, -0.08, 0.38), (0.6, 0.55, 0.42)),
        *[("ball", "body", "red", at, (0.13, 0.13, 0.13)) for at in (
            (0.2, -0.36, 0.38), (-0.2, -0.38, 0.28), (0.02, -0.38, 0.5), (0.38, -0.1, 0.42),
            (-0.4, 0.05, 0.36), (0.1, 0.36, 0.4), (-0.2, 0.32, 0.42))],
    ], STILL),
    "campfire": ({**one_bone(), "fire": ((0, 0, 0.1), (0, 0, 0.8), "body")}, flames(), {
        "idle": (6, True, lambda t: {"fire": (0.12 * wave(t), 0.1 * wave(2 * t), 0, (1 - 0.1 * wave(t), 1 + 0.2 * wave(t)))}),
    }),
    "beacon": ({**one_bone(), "gem": ((0, 0, 0.9), (0, 0, 1.6), "body")}, [
        ("cube", "body", "slate", (0, 0, 0.14), (1.1, 1.1, 0.28)),
        ("cube", "body", "stone", (0, 0, 0.42), (0.75, 0.75, 0.3)),
        ("cube", "body", "gold", (0, 0, 0.58), (0.85, 0.85, 0.08)),
        ("spike", "gem", "sky", (0, 0, 1.45), (0.56, 0.56, 0.7)),
        ("ball", "gem", "teal", (0, 0, 1.1), (0.54, 0.54, 0.5)),
        ("spike", "gem", "ice", (0.05, -0.12, 1.42), (0.3, 0.3, 0.6)),
    ], {"idle": (6, True, lambda t: {"gem": (0, 0, 0.07 * wave(t))})}),
    "tower": ({**one_bone(), "gem": ((0, 0, 1.4), (0, 0, 1.8), "body")}, [
        ("cube", "body", "slate", (0, 0, 0.15), (0.95, 0.95, 0.3)),
        ("cube", "body", "stone", (0, 0, 0.75), (0.6, 0.6, 1.0)),
        ("cube", "body", "slate", (0, 0, 1.3), (0.8, 0.8, 0.2)),
        *[("cube", "body", "stone", (x, y, 1.48), (0.18, 0.18, 0.2)) for x in (-0.3, 0.3) for y in (-0.3, 0.3)],
        ("ball", "gem", "coral", (0, 0, 1.68), (0.36, 0.36, 0.4)),
    ], {
        "idle": (4, True, lambda t: {"gem": (0, 0, 0.04 * wave(t))}),
        "attack": (3, False, lambda t: {"gem": (0, 0, 0.15 * (1 - t), (1.4 - 0.4 * t, 1.4 - 0.4 * t))}),
    }),
    "elder": (hero.BONES, elder(), {"idle": hero.ANIMS["idle"]}),
}

if __name__ == "__main__":
    folder, *names = sys.argv[1:]
    for name in names or MODELS:
        build(f"{folder}/{name}.glb", *MODELS[name])
