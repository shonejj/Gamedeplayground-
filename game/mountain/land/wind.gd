class_name Wind
## The wind, the same for everything it moves: wind.gdshaderinc holds the same lines for trees, flags
## and snow. Change both.

const WAY := Vector2(0.8645, 0.5026)  # downwind, east and south
const CALM := 0.35  # how many waves of wind pass in a second, over 2 PI, when it is calm
const STRONG := 0.9

static var strength := 0.4
static var phase := 0.0


## Once per picture.
static func blow(delta: float) -> void:
	phase += delta * lerpf(CALM, STRONG, strength)
	RenderingServer.global_shader_parameter_set("wind", Vector4(WAY.x, WAY.y, phase, strength))


## How hard it blows at a place, 0 to about 1. Gusts are waves that run downwind.
static func gust(at: Vector3) -> float:
	var along := at.x * WAY.x + at.z * WAY.y
	var across := at.z * WAY.x - at.x * WAY.y
	var p := along * 0.012 - phase + 1.3 * sin(across * 0.006 + phase * 0.13)
	var wave := 0.5 + 0.5 * sin(p + 0.7 * sin(p))
	var lull := 0.5 + 0.5 * sin(p * 0.37 + 1.0)
	return strength * (0.25 + 0.75 * wave * wave * (0.4 + 0.6 * lull))
