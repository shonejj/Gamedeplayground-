class_name Gear
extends RefCounted
## The things you can ride down on, and in numbers how each of them runs over snow.
##
## Skis are the quickest on a groomed run, a snowboard turns on one long edge, a powder surfer
## floats where the others sink, and a wooden sledge goes wherever it likes.

enum Kind { SKIS, BOARD, SURFER, SLEDGE }

## Every model of every kind, for pictures of all of them.
const MODELS: Array[String] = [
	"snowboard",
	"snowboard_b",
	"snowboard_c",
	"surfer",
	"surfer_b",
	"surfer_c",
	"sledge",
	"sledge_b"
]

static var _all: Array[Gear] = []

var kind := Kind.SKIS
var id := ""
var title := ""
## Models to choose from. Skis belong to the clothes and have none.
var looks: Array[String] = []

# How much the snow holds it back, as a share of its weight: deep snow, a groomed run, ice.
var rub_deep := 0.085
var rub_firm := 0.040
var rub_ice := 0.015
# How soon its edges turn sliding into going forward, per second: snow, ice, and in a slide.
var grip := 6.5
var grip_ice := 1.8
var grip_slide := 1.5
var drag := 0.0092  # of the air
var drag_tucked := 0.0042
var carve := 29.0  # metres per second squared: how hard it can turn you
var carve_slide := 46.0
var quickest := 3.8  # radians per second, when slow
var answer := 8.5  # how soon a turn begins, per second
## Seconds from one edge over the flat base to the other one, or 0 when each foot has its own edge.
var flow := 0.0
var lean := 0.72  # radians in the hardest turn
var brake := 15.0
var push := 7.5  # on the flat, metres per second squared
var push_speed := 8.5
var jump := 7.2
var spin := 7.6  # radians per second in the air
var spray := 1.0  # how much snow it throws up
## What the trick button does in the air: a new one with every press.
var grabs: Array[String] = []


static func all() -> Array[Gear]:
	if _all.is_empty():
		_all = [_skis(), _board(), _surfer(), _sledge()]
	return _all


static func of(wanted: String) -> Gear:
	for one in all():
		if one.id == wanted:
			return one
	return all()[0]


## Whoever rides it stands sideways, one foot in front.
func is_sideways() -> bool:
	return kind == Kind.BOARD or kind == Kind.SURFER


static func _skis() -> Gear:
	var made := Gear.new()
	made.id = "skis"
	made.title = "Skis"
	made.grabs = ["Safety Grab", "Spread Eagle", "Daffy", "Mute Grab"]
	return made


static func _board() -> Gear:
	var made := Gear.new()
	made.kind = Kind.BOARD
	made.id = "snowboard"
	made.title = "Snowboard"
	made.looks = ["snowboard", "snowboard_b", "snowboard_c"]
	made.rub_deep = 0.068
	made.rub_firm = 0.045
	made.grip = 7.5
	made.grip_ice = 1.3
	made.grip_slide = 1.15
	made.drag = 0.0096
	made.drag_tucked = 0.0050
	made.carve = 28.0
	made.quickest = 3.5
	made.flow = 0.24
	made.lean = 0.92
	made.push = 6.0
	made.push_speed = 6.5
	made.jump = 7.7
	made.spin = 8.4
	made.spray = 1.15
	made.grabs = ["Indy", "Melon", "Method", "Stalefish"]
	return made


static func _surfer() -> Gear:
	var made := Gear.new()
	made.kind = Kind.SURFER
	made.id = "surfer"
	made.title = "Powder surfer"
	made.looks = ["surfer", "surfer_b", "surfer_c"]
	made.rub_deep = 0.030
	made.rub_firm = 0.066
	made.rub_ice = 0.030
	made.grip = 3.4
	made.grip_ice = 0.6
	made.grip_slide = 1.0
	made.drag = 0.0100
	made.drag_tucked = 0.0062
	made.carve = 21.0
	made.carve_slide = 34.0
	made.quickest = 2.7
	made.flow = 0.46
	made.lean = 0.84
	made.brake = 11.0
	made.push = 5.5
	made.push_speed = 6.0
	made.jump = 6.0
	made.spray = 1.9
	made.grabs = ["Rail Grab", "Shuv-it", "Soul Arch"]
	return made


static func _sledge() -> Gear:
	var made := Gear.new()
	made.kind = Kind.SLEDGE
	made.id = "sledge"
	made.title = "Sledge"
	made.looks = ["sledge", "sledge_b"]
	made.rub_deep = 0.150
	made.rub_firm = 0.040
	made.rub_ice = 0.008
	made.grip = 3.1
	made.grip_ice = 0.9
	made.grip_slide = 0.9
	made.drag = 0.0108
	made.drag_tucked = 0.0064
	made.carve = 20.0
	made.carve_slide = 32.0
	made.quickest = 2.6
	made.answer = 5.5
	made.lean = 0.42
	made.brake = 9.0
	made.push = 5.0
	made.push_speed = 4.6
	made.jump = 5.0
	made.spin = 6.0
	made.spray = 0.8
	made.grabs = ["Hands Up", "Starfish", "Superman"]
	return made
