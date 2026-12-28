# Stage 2 comparison rig. Keep the approved jab and the production rig selectable.
extends "res://scripts/StepJabRig.gd"

var support_enabled := true


func foot_down(foot: RigidBody3D) -> bool:
	if not support_enabled or not upright():
		return super(foot)
	if not super(foot):
		return false
	return floor_contact(foot)


func travel_request() -> Vector2:
	feet.load_step = support_enabled and not attacking and not running and relaxed <= 0.
	return super()


func transfer_burst() -> bool:
	return support_enabled


func step_contact(foot: RigidBody3D) -> bool:
	return foot_down(foot) if support_enabled else super(foot)
