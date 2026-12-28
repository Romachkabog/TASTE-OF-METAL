# Experimental Jolt calibration only. Kit.kg also determines mesh dimensions.
extends "res://scripts/ArenaRig.gd"

const SCALE := [3.2, 2.85, 2.75]
const THRUST_N := [1510., 1810., 2400.]
const DRIVE_SCALE := 2.65

var brake_enabled := true


func reset(
	use_heavy: bool, carried_hp: Dictionary = {}, design: Kit = null, plan: Stance = null
) -> void:
	super(use_heavy, carried_hp, design, plan)
	if kit:
		dynamics.cover = Dynamics.GuardReturn.new()
		# Compare the installed lever to the arms rated for this chassis.
		var stock: int = kit.models[Kit.CORE]
		var scale: float = SCALE[kit.weight_class(Kit.CORE)]
		var rated := kit.arm_inertia(Kit.KG[2][stock] * scale, Kit.KG[3][stock] * scale)
		for i in 2:
			var lever := kit.arm_inertia(installed(Kit.ARM_L + i), installed(Kit.FIST_L + i))
			dynamics.cover.response[i] = clampf(sqrt(rated / lever), .55, 1.16)


func installed(slot: int) -> float:
	return kit.kg(slot) * SCALE[kit.weight_class(slot)]


func body(id: String, kg: float, pos: Vector3, size: Vector3) -> RigidBody3D:
	if kit:
		var r := int(id.ends_with("R"))
		if id == "Head":
			kg = installed(Kit.HEAD)
		elif id in ["Pelvis", "Torso"]:
			kg *= SCALE[kit.weight_class(Kit.CORE)]
		elif id.begins_with("Arm"):
			kg = .56 * installed(Kit.ARM_L + r)
		elif id.begins_with("Fore"):
			kg = .44 * installed(Kit.ARM_L + r) + installed(Kit.FIST_L + r)
		elif id.begins_with("Foot"):
			kg = installed(Kit.FOOT_L + r)
		else:
			kg *= SCALE[kit.weight_class(Kit.LEG_L + r)]
	return super(id, kg, pos, size)


func motion_weight() -> float:
	return smoothstep(240., 450., total_mass)


func run_acceleration() -> float:
	# The loaded leg supplies traction. In double support share one budget.
	var left: float = THRUST_N[kit.weight_class(Kit.LEG_L)] * motor_rate(&"ThighL")
	var right: float = THRUST_N[kit.weight_class(Kit.LEG_R)] * motor_rate(&"ThighR")
	var force := lerpf(left, right, .5 - .5 * feet.swing)
	return minf(super(), force / total_mass) * lerpf(.55, 1., smoothstep(0., 1., feet.sprint))


func drive_scale() -> float:
	return DRIVE_SCALE if kit else 1.


func toe_off_speed() -> float:
	# Limit lift energy per kg. Slow heavy legs should not jump higher.
	return minf(super(), .39)


func travel_request() -> Vector2:
	var move := super()
	var stopping := brake_enabled and live and upright() and mobile() and not running and not attacking \
			and not motion.active and not evading and not yielding and stagger <= 0. \
			and brace_time_left <= 0. and relaxed <= 0. and dynamics.step_time <= 0. \
			and move.is_zero_approx() and feet.sprint > 0.
	# Carry the hips behind the ankles as the boxing stance returns.
	# Leave knockback and contact recovery to their own controllers.
	feet.brake = 0.
	if stopping:
		feet.brake = smoothstep(.3, 1.8, speed_xz.x) * sin(PI * feet.sprint)
	return move


func run_tempo() -> float:
	return .79


func steady_arms() -> bool:
	return live and upright() and not attacking and not yielding and gesture.weight <= 0. \
			and brace_time_left <= 0. and stagger <= 0. and not motion.active \
			and (guarding or running) and not evading and not bracing_entry and not short_entry


func servo(joint: Generic6DOFJoint3D, relative: Basis, target: Basis, gain: float) -> void:
	if joint.has_meta("arm_bind") and steady_arms():
		if guarding:
			# Remove the live pelvis rotation from the cover, retaining the planned lean.
			var swing := torso.basis.inverse() * pelvis.basis
			target = Basis(Vector3.BACK, -targets.Torso) * swing.inverse() * target
		elif running:
			gain *= lerpf(.90, .78, smoothstep(0., .3, motion_weight()))
	super(joint, relative, target, gain)
