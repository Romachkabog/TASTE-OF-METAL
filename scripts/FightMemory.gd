extends RefCounted

# A bounded record of visible behaviour. No reference to the rival's chip.
const Rig = preload("res://scripts/ActiveRig.gd")
const HIGH := 1
const LOW := 2
const GUARD := 4
const BACK := 8
const SIDE := 16
const RUN := 32
var attacks: Array[int] = []
var movement: Array[int] = []
var elapsed := 0.
var released := false


func new_round() -> void:
	released = false
	elapsed = 0.


func observe(foe: Rig, dt: float) -> void:
	var extended := foe.attacking and foe.release_time >= 0.
	if extended and not released:
		attacks.append(HIGH if foe.high_target else LOW)
		if attacks.size() > 8:
			attacks.pop_front()
	released = extended
	if not foe.upright():
		return
	elapsed += dt
	if elapsed + .000001 < .25:
		return
	elapsed -= .25
	var flags := GUARD if foe.guarding else 0
	if foe.running:
		flags |= RUN
	if foe.stride < -.35:
		flags |= BACK
	if absf(foe.sidestep) > .35:
		flags |= SIDE
	movement.append(flags)
	if movement.size() > 24:
		movement.pop_front()


# Negative means insufficient evidence, including for inverted comparisons.
func frequency(mask: int) -> float:
	var samples := attacks if mask in [HIGH, LOW] else movement
	if samples.size() < (3 if mask in [HIGH, LOW] else 8):
		return -1.
	var hits := 0
	for sample in samples:
		if sample & mask:
			hits += 1
	return 100. * hits / samples.size()
