class_name Skyline
extends RefCounted
## Knows from every place on the mountain how high the peaks around it stand, in all directions.
## Worked out beforehand by tools/world/pack.py, so it costs next to nothing to ask.

const SIDE := 64  # squares along one side of the world
const WAYS := 16  # directions

var _rows := Land.read_bytes("skyline.bin")


## How high the mountains rise above you when you look this way from the ground, in radians.
func height(x: float, z: float, yaw: float) -> float:
	var u := clampf((x / Land.HALF + 1.0) * 0.5 * SIDE, 0.0, SIDE - 0.001)
	var v := clampf((z / Land.HALF + 1.0) * 0.5 * SIDE, 0.0, SIDE - 0.001)
	var way := fposmod(yaw / TAU, 1.0) * WAYS
	var a := u - int(u)
	var b := v - int(v)
	var c := way - int(way)
	var total := 0.0
	for k in 2:
		var turn := (int(way) + k) % WAYS
		var here := 0.0
		for corner in 4:
			var i := int(u) + corner % 2
			var j := int(v) + corner / 2
			var share := (a if corner % 2 else 1.0 - a) * (b if corner > 1 else 1.0 - b)
			here += _rows[(j * (SIDE + 1) + i) * WAYS + turn] * share
		total += here * (c if k else 1.0 - c)
	return deg_to_rad(total / 4.0)
