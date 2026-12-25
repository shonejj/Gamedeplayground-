"""What a climber holds and wears: an ice axe, crampons and a bag of chalk. In the size of a person (1.8 m)."""
from parts import Part, model


@model("ice_axe")
def ice_axe(_):
    """Its origin is where the fist holds it, y points to the head, the pick to -z."""
    p = Part(81)
    # A shaft that bends away from the ice, so knuckles do not hit it.
    bend = [(0, -0.075, 0.004), (0, 0.02, 0.0), (0, 0.13, 0.006), (0, 0.24, 0.024), (0, 0.34, 0.026), (0, 0.42, 0.004)]
    p.path(bend, 0.015, "paint#e8553a!", 8)
    p.tube((0, -0.085, 0.004), (0, 0.075, 0.001), 0.020, "cloth#20242c!", 0.018, 8)
    p.tube((0, 0.075, 0.001), (0, 0.095, 0.002), 0.026, "cloth#20242c!", 0.018, 8)
    p.tube((0, -0.085, 0.004), (0, -0.125, 0.004), 0.010, "steel!", 0.002, 6)
    # The head: a curved pick with teeth, and an adze behind.
    pick = [(0, 0.428, 0.03), (0, 0.437, -0.03), (0, 0.432, -0.08), (0, 0.417, -0.125), (0, 0.395, -0.165)]
    p.path(pick[:3], 0.013, "steel!", 6)
    p.path(pick[2:4], 0.010, "steel!", 6)
    p.tube(pick[3], pick[4], 0.009, "steel!", 0.002, 6)
    for z, y in ((-0.075, 0.418), (-0.10, 0.410), (-0.125, 0.402)):
        p.box((0, y, z), (0.007, 0.016, 0.008), "steel!")
    p.box((0, 0.424, 0.066), (0.052, 0.008, 0.07), "steel!", pitch=-14)
    return p


@model("crampon")
def crampon(_):
    """Goes under a boot. Its origin is the middle of the sole, toes at -z."""
    p = Part(82)
    for x in (-0.036, 0.036):
        p.box((x, 0.002, -0.085), (0.012, 0.010, 0.155), "steel!")
        p.box((x * 0.8, 0.002, 0.085), (0.012, 0.010, 0.085), "steel!")
        for z in (-0.15, -0.09, -0.03, 0.06, 0.115):
            p.tube((x, 0.0, z), (x * 1.08, -0.036, z), 0.007, "steel!", 0.001, 4)
        # The front points.
        p.tube((x * 0.62, 0.000, -0.155), (x * 0.62, -0.012, -0.225), 0.008, "steel!", 0.001, 4)
    for z in (-0.15, -0.02, 0.055, 0.12):
        p.box((0, 0.002, z), (0.07, 0.008, 0.012), "steel!")
    p.box((0, 0.045, -0.03), (0.148, 0.012, 0.020), "cloth#e8553a!")
    for x in (-0.072, 0.072):
        p.box((x, 0.022, -0.03), (0.008, 0.05, 0.020), "cloth#e8553a!")
    return p


@model("chalk_bag")
def chalk_bag(_):
    """Hangs behind the hips. Its origin is where it is tied to the belt."""
    p = Part(83)
    p.tube((0, -0.125, 0.045), (0, -0.015, 0.045), 0.040, "cloth#4a90c4!", 0.046, 10)
    p.tube((0, -0.022, 0.045), (0, -0.002, 0.045), 0.049, "cloth#e8dccb!", 0.049, 10)
    p.ball((0, -0.012, 0.045), (0.038, 0.014, 0.038), "snow!", 3, 8)
    return p
