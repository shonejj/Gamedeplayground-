"""Where the colossal landmarks stand. The models are in kit_landmarks.py, the game puts them up in places/landmarks.gd."""
import numpy as np

import land
from land import at

DOOR = (-1452.0, 985.0)  # over the lantern trail on the lake, which runs from south to north here
GATE = land.PADS["gate"][:2]  # on the ridge below Windy Saddle: from the Long Ribbon the evening sun stands right in it
FALLS = (-204.0, -1138.0, 0.0, 1.0)  # the rim, and which way it falls


def place(h):
    """For each one: x, y, z, how far it is turned, its size. The foot of the ring lies under the snow. The waterfall: its rim and its direction."""
    def ground(x, z):
        return float(at(h, x, z))

    return {
        "gate": [GATE[0], ground(*GATE) - 12.0, GATE[1], float(np.arctan2(-0.80, 0.60)), 10.0],
        "door": [DOOR[0], land.LAKE[3], DOOR[1], 0.0, 10.0],
        "falls": [FALLS[0], ground(*FALLS[:2]), FALLS[1], FALLS[2], FALLS[3]],
    }


def keep_free():
    """Circles in which no trees, rocks or pieces of cliff may stand."""
    fall = [(FALLS[0] + FALLS[2] * s, FALLS[1] + FALLS[3] * s, 34) for s in range(0, 190, 24)]
    return fall + [(GATE[0] - 32, GATE[1] - 24, 16), (GATE[0] + 32, GATE[1] + 24, 16)]
