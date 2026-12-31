# Clip timing and joint ownership for the step jab in either stance.
extends RefCounted

const SCENE = preload("res://art/motion/jab.glb")
const SKELETON := ^"Riveter/Skeleton3D"
const DRAW := .125
const REACH := .30
const RETURN := .40
# The striking arm belongs to IK. The support leg stays under gait control.
const UPPER := {&"ArmR": 0., &"Torso": .39, &"Head": .15, &"ArmL": .34, &"ForeL": .34}
const LEFT_UPPER := {&"ArmL": 0., &"Torso": .39, &"Head": .15, &"ArmR": .34, &"ForeR": .34}
const OTHER := {
	&"ArmR": &"ArmL", &"ArmL": &"ArmR", &"ForeL": &"ForeR",
	&"ThighL": &"ThighR", &"ThighR": &"ThighL", &"FootL": &"FootR", &"FootR": &"FootL",
	&"Torso": &"Torso", &"Head": &"Head",
}
const PLANTED := {&"ThighL": 0., &"ThighR": 0., &"FootL": 0., &"FootR": 0.}
const LEGS := {&"ThighL": .12, &"ThighR": .12, &"FootL": .12, &"FootR": .12}


static func clip_time(elapsed: float, draw: float, duration: float, release: float, recovery: float) -> float:
	if release >= 0.:
		return REACH + RETURN * (elapsed - release) / recovery
	if elapsed > draw:
		return DRAW + (REACH - DRAW) * (elapsed - draw) / duration
	return DRAW * elapsed / draw


static func weight(seconds: float, supported: bool) -> float:
	var support := 1. if supported else .25
	return support * smoothstep(0., .065, seconds) * (1. - smoothstep(.44, .64, seconds))


static func extension(seconds: float) -> float:
	return smoothstep(.105, .27, seconds) * (1. - smoothstep(.32, .59, seconds))


# ClipPose expresses every rest-relative rotation in rig coordinates.
# Reflect in the sagittal plane on both sides to keep a proper rotation.
static func left_pose(source: Dictionary, result: Dictionary) -> void:
	var reflect := Basis.from_scale(Vector3(1., 1., -1.))
	for key in OTHER:
		if source.has(key):
			result[OTHER[key]] = reflect * source[key] * reflect
