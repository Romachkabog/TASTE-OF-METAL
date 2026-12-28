# Pose response only. The collision and follow-through already went through Jolt.
extends RefCounted

const LIMIT := .17
var response := Vector2.ONE
var bend := Vector2.ZERO
var speed := Vector2.ZERO


func reset() -> void:
	bend = Vector2.ZERO
	speed = Vector2.ZERO


func receive(bot, hit, load: float) -> void:
	if not bot.guarding or not bot.working(hit.zone):
		return
	var i := int(hit.zone == &"ArmR")
	# The same delivered impulse folds a lighter assembly more readily.
	speed[i] = minf(7., speed[i] + 21. * load * response[i])


func advance(bot, dt: float) -> void:
	if not bot.guarding or not bot.upright() or bot.attacking or bot.yielding:
		reset()
		return
	for i in 2:
		if bend[i] == 0. and speed[i] == 0.:
			continue
		if not bot.working(&"ArmR" if i else &"ArmL"):
			bend[i] = 0.
			speed[i] = 0.
			continue
		# Exact critically damped return. Each arm keeps its own velocity
		# through a second hit, even when the other glove takes it.
		var omega: float = 20. * response[i] * bot.drive_rate(&"ArmR" if i else &"ArmL")
		var decay := exp(-omega * dt)
		var slope := speed[i] + omega * bend[i]
		bend[i] = (bend[i] + slope * dt) * decay
		speed[i] = (speed[i] - omega * slope * dt) * decay
		if bend[i] > LIMIT:
			bend[i] = LIMIT
			speed[i] = minf(0., speed[i])
		if bend[i] < .0001 and absf(speed[i]) < .002:
			bend[i] = 0.
			speed[i] = 0.


func apply(bot) -> void:
	for i in 2:
		if bend[i] <= 0.:
			continue
		var side := "R" if i else "L"
		bot.targets["Arm" + side] -= bend[i]
		bot.targets["Fore" + side] += .55 * bend[i]
