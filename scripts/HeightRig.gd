extends "res://scripts/MassRig.gd"

# Additional hip and upper frame rise. The same chassis drives both legs,
# including the original transfer of 10 cm below Grom's waist.
const RISE := [
	Vector2(.08, .05), Vector2(.05, .03),
	Vector2(.15, .09), Vector2(.15, .10),
	Vector2(.14, .05), Vector2(.14, .07)
]


const IMPACT_FRICTION := 1.6
var firm_contact := true
var limited_balance := true


func reset(
	use_heavy: bool, carried_hp: Dictionary = {}, design: Kit = null, plan: Stance = null
) -> void:
	super(use_heavy, carried_hp, design, plan)
	dynamics.mass_recoil = kit != null


func frame_rise() -> Vector2:
	return RISE[kit.models[Kit.CORE]]


# Reserve the full reaction wheel for recoverable motion. A step can
# restore leverage as soon as the new sole takes load.
func balance_limit() -> float:
	if not limited_balance or not live or not kit:
		return super()
	var lean := Vector2(pelvis.basis.y.x, pelvis.basis.y.z)
	var tipping := smoothstep(.18, .38, lean.length())
	if tipping <= 0.:
		return super()
	var reserve := 0.
	if support.size():
		var direction := lean.normalized()
		var margin := -INF
		for point in support:
			margin = maxf(margin, (point - capture).dot(direction))
		reserve = smoothstep(-.30, .0, margin)
	return super() * lerpf(1., reserve, tipping)


func brace_contact(part: RigidBody3D) -> void:
	super(part)
	# Only the temporary rough material created by brace_contact. Keep
	# the usual brake duration, release and landing material.
	if not firm_contact or braced_part != part or grip_left <= 0.:
		return
	if part.name.begins_with("Fore") or (technique == Punch.KICK and part.name.begins_with("Foot")):
		part.physics_material_override.friction = IMPACT_FRICTION


# Ropes and the opponent can touch a boot during recovery. Keep the
# collision response, but only a working leg on the mat grants support.
func foot_down(foot: RigidBody3D) -> bool:
	return super(foot) and floor_contact(foot)


func step_contact(foot: RigidBody3D) -> bool:
	return foot_down(foot)


func can_kick() -> bool:
	return super() and foot_down(rear_foot)
