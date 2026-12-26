class_name Mood
## Weather and time of day as lists of colours and strengths. Two of them can be mixed at any point,
## so one melts into the next. Sunlight on the ground is worked out beforehand for one direction:
## moods change its colour and strength, never where it comes from. At dusk it is the moon.

const ORDER: Array[String] = ["morning", "day", "snowfall", "wind", "golden", "dusk"]

## What every mood has, unless it says something else.
## sun, sun_much: light from the sun. high: its colour on high peaks, compared with below.
## air, air_much: light from the whole sky. haze, thick, low: its colour, density, and more of it
## in the valleys. zenith to warm: the sky from top to bottom, and around the sun. heaps: clouds in
## the sky. shade: how dark their shadows are on the snow. sea: clouds that fill the valleys.
## wind, snow, night: 0 to 1. evening: how brightly windows and lamps shine.
const PLAIN := {
	"sun": Color(1.0, 0.915, 0.795),
	"sun_much": 1.08,
	"high": Color(1.0, 1.0, 1.0),
	"air": Color(0.70, 0.815, 1.0),
	"air_much": 0.40,
	"haze": Color(0.72, 0.815, 0.925),
	"thick": 0.00008,
	"low": 0.0004,
	"scatter": 0.10,
	"zenith": Color(0.13, 0.32, 0.66),
	"middle": Color(0.42, 0.64, 0.89),
	"horizon": Color(0.80, 0.88, 0.95),
	"warm": Color(1.0, 0.95, 0.86),
	"cloud": Color(1.0, 0.99, 0.97),
	"cloud_dim": Color(0.66, 0.76, 0.90),
	"heaps": 0.34,
	"shade": 0.55,
	"sea": 0.0,
	"wind": 0.35,
	"snow": 0.0,
	"night": 0.0,
	"evening": 1.0,
}
const ALL := {
	"morning":
	{
		"sun": Color(1.0, 0.86, 0.69),
		"sun_much": 1.12,
		"high": Color(1.10, 0.98, 0.92),
		"air": Color(0.68, 0.80, 1.0),
		"haze": Color(0.80, 0.85, 0.94),
		"scatter": 0.16,
		"zenith": Color(0.14, 0.33, 0.66),
		"middle": Color(0.50, 0.69, 0.90),
		"horizon": Color(0.98, 0.90, 0.84),
		"warm": Color(1.0, 0.86, 0.66),
		"cloud": Color(1.0, 0.95, 0.89),
		"cloud_dim": Color(0.63, 0.73, 0.89),
		"heaps": 0.12,
		"shade": 0.12,
		"sea": 1.0,
		"wind": 0.22,
		"evening": 1.3,
	},
	"day": {},
	"snowfall":
	{
		"sun": Color(0.96, 0.96, 1.0),
		"sun_much": 0.62,
		"air": Color(0.84, 0.90, 1.0),
		"air_much": 0.52,
		"haze": Color(0.84, 0.88, 0.93),
		"thick": 0.00038,
		"low": 0.0006,
		"scatter": 0.03,
		"zenith": Color(0.62, 0.70, 0.80),
		"middle": Color(0.74, 0.80, 0.87),
		"horizon": Color(0.86, 0.90, 0.94),
		"cloud": Color(0.90, 0.93, 0.97),
		"cloud_dim": Color(0.68, 0.74, 0.83),
		"heaps": 0.85,
		"shade": 0.0,
		"sea": 0.30,
		"wind": 0.25,
		"snow": 1.0,
		"evening": 1.7,
	},
	"wind":
	{
		"sun": Color(1.0, 0.93, 0.83),
		"sun_much": 1.10,
		"air": Color(0.66, 0.79, 1.0),
		"zenith": Color(0.10, 0.27, 0.62),
		"middle": Color(0.36, 0.60, 0.88),
		"heaps": 0.26,
		"shade": 0.45,
		"wind": 1.0,
		"snow": 0.12,
	},
	"golden":
	{
		"sun": Color(1.0, 0.72, 0.47),
		"sun_much": 1.06,
		"high": Color(1.22, 0.86, 0.80),
		"air": Color(0.70, 0.73, 1.0),
		"air_much": 0.40,
		"haze": Color(0.90, 0.77, 0.76),
		"scatter": 0.22,
		"zenith": Color(0.20, 0.31, 0.60),
		"middle": Color(0.66, 0.62, 0.78),
		"horizon": Color(1.0, 0.76, 0.56),
		"warm": Color(1.0, 0.72, 0.42),
		"cloud": Color(1.0, 0.84, 0.70),
		"cloud_dim": Color(0.62, 0.56, 0.74),
		"heaps": 0.36,
		"shade": 0.25,
		"sea": 0.55,
		"wind": 0.30,
		"evening": 1.9,
	},
	"dusk":
	{
		"sun": Color(0.66, 0.74, 1.0),
		"sun_much": 0.42,
		"high": Color(1.9, 1.15, 1.12),
		"air": Color(0.54, 0.65, 1.0),
		"air_much": 0.34,
		"haze": Color(0.42, 0.48, 0.70),
		"thick": 0.00007,
		"scatter": 0.05,
		"zenith": Color(0.06, 0.11, 0.30),
		"middle": Color(0.23, 0.31, 0.58),
		"horizon": Color(0.86, 0.58, 0.56),
		"warm": Color(0.95, 0.56, 0.42),
		"cloud": Color(0.66, 0.62, 0.78),
		"cloud_dim": Color(0.28, 0.33, 0.55),
		"heaps": 0.16,
		"shade": 0.0,
		"sea": 0.80,
		"wind": 0.15,
		"night": 1.0,
		"evening": 2.9,
	},
}


static func of(id: String) -> Dictionary:
	return PLAIN.merged(ALL[id], true)


## Somewhere between two moods. much: 0 is all the first one, 1 all the second.
static func mix(a: Dictionary, b: Dictionary, much: float) -> Dictionary:
	var made := {}
	for part: String in PLAIN:
		made[part] = lerp(a[part], b[part], much)
	return made
