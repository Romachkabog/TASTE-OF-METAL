# A local torso offset with independent visor compensation. Applied before punch overrides.
extends RefCounted

const MASK := {&"Torso": 1., &"Head": 1.}
const LIMIT := .18
const RATE := 1.6
var request := Vector2.ZERO
var current := Vector2.ZERO
var influence := 1.
var offsets := {}


func reset() -> void:
	request = Vector2.ZERO
	current = Vector2.ZERO
	influence = 1.


func apply(mixer, available: bool, action_weight: float, dt: float) -> void:
	if not available:
		reset()
		return
	current = current.move_toward(request.limit_length(LIMIT), RATE * dt)
	if current == Vector2.ZERO:
		influence = 1.
		return
	offsets[&"Torso"] = Basis.from_euler(Vector3(current.x, current.y, 0.))
	offsets[&"Head"] = Basis.IDENTITY.slerp(offsets[&"Torso"].inverse(), .75)
	# On contact the jab weight can fall to zero in one tick. Ease the torso back in.
	influence = minf(1. - .75 * action_weight, influence + 5. * dt)
	mixer.push(offsets, MASK, influence, true)
