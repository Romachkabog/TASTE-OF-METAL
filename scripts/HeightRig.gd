extends "res://scripts/MassRig.gd"

# Additional hip and upper frame rise. The same chassis drives both legs,
# including the original transfer of 10 cm below Grom's waist.
const RISE := [
	Vector2(.08, .05), Vector2(.05, .03),
	Vector2(.15, .09), Vector2(.15, .10),
	Vector2(.14, .05), Vector2(.14, .07)
]


func frame_rise() -> Vector2:
	return RISE[kit.models[Kit.CORE]]
