extends RefCounted

# A planted leg loads, pushes off once and bends again to catch the chassis.
# No position corrections or mid-air steering.
const B = preload("res://scripts/BalanceConfig.gd")
const Movement = preload("res://scripts/RingMovement.gd")
var age := -1.
var launched := false
var axis := Vector2.ZERO
var bend := 0.
var blend := 0.


func tick(bot, dt: float, sign_z: int, turn: float) -> void:
	blend = move_toward(blend, 1., dt * 4.)
	var desired := Vector2(bot.stride, bot.sidestep).limit_length()
	var planted: bool = Movement.supported(bot)
	var can_step: bool = (
		not bot.attacking
		and bot.stagger <= 0
		and bot.pelvis.basis.y.y > .94
		and turn < .55
		and desired.length() > .28
	)
	if age < 0. and can_step and planted and blend >= 1.:
		age = 0.
		axis = desired.normalized()
		launched = false
	if age < 0.:
		return
	age += dt
	if not launched and age >= B.HOP_LOAD:
		if not can_step or not planted or not bot.use_drive(&"LegR" if sign_z > 0 else &"LegL"):
			age = -1.
			bend = 0.
			return
		launched = true
		var pace: float = lerpf(.72, B.HOP_SPEED, desired.length()) * bot.step_rate
		Movement.push(bot, axis, pace, B.HOP_RISE)
	var t := age - B.HOP_LOAD
	bend = .058 * smoothstep(0., B.HOP_LOAD, age) * (1. - smoothstep(0., .062, t))
	bend += .078 * smoothstep(.04, .115, t) * (1. - smoothstep(.115, .20, t))
	bend += .038 * smoothstep(.18, .24, t) * (1. - smoothstep(.24, .34, t))
	if age >= B.HOP_PERIOD:
		age = -1.
		launched = false
		bend = 0.
