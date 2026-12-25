"""Does anything in the world stand inside something else, hang in the air, or block a way?

Run it after make_world.py, make_kit.py, or any change to where things are placed:

    .venv/bin/python tools/world/check_world.py            # everything, one line for each problem
    .venv/bin/python tools/world/check_world.py arch HIT   # only lines with one of these words

It starts the game without a picture, looks at everything that is really drawn, and follows the cars of all lifts and
the ways of all people. The work is done by game/tests/placed.gd. The exit code is the number of problems, at most 99.
What the words at the start of a line mean:

    OVERLAP    two things are inside each other, and how deep
    HANGS      there is air under it
    BURIED     too much of it is below the ground
    ON A RUN   it stands on a groomed run, and how far from the edge
    IN A TREE  branches reach into it
    BLOCKED    it stands on stairs, on the way to the cars or in front of a door
    HIT        a swinging car of a lift touches it
    INSIDE     somebody stands in it
    SKI INTO, WALK INTO   people run into it on their way
"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).parents[2]


def play(godot, scene, *tests):
    line = [godot, "--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--path", ROOT / "game"]
    with tempfile.TemporaryDirectory() as home:  # not the saved game of whoever runs this
        done = subprocess.run(
            [*line, f"res://tests/{scene}.tscn", "--", *tests], capture_output=True, text=True, timeout=900,
            env={**os.environ, "XDG_DATA_HOME": home},
        )
    return (done.stdout + done.stderr).splitlines()


def main():
    godot = os.environ.get("GODOT", str(ROOT / ".tools/godot"))
    words = sys.argv[1:]
    out = play(godot, "overlap_test", "overlaps") + play(godot, "lift_test", "clear", "pylons")
    broken = [q for q in out if "SCRIPT ERROR" in q or "Parse Error" in q]
    if broken or not any("PLAY_TEST" in q for q in out):
        print("\n".join(broken) or "The game did not start.")
        return 99
    # The test's own sentence about how many there are is left out: they are counted here.
    found = [q.strip() for q in out if q.startswith("  ") and " at (" in q]
    found += [q for q in out if q.startswith("FAILED") and "each other's way" not in q]
    found = [q for q in found if not words or any(word in q for word in words)]
    print("\n".join(found))
    print(f"{len(found)} problems")
    return min(len(found), 99)


if __name__ == "__main__":
    sys.exit(main())
