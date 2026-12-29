extends "res://tests/ImpactCheck.gd"


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://dodge-step-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	for profile in [0, 2, 4]:
		for side in [-1, 1]:
			await escape(profile, side)
	await escape(2, 1, true)
	quit(int(failed))


func escape(profile: int, side: int, edge := false) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(profile, 1.8)
	var bot: Rig = ring.rig
	if edge:
		bot.position.z = Rig.B.RING_HALF_SIZE.y - .48
		for i in 45:
			await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	bot.live = true
	var origin := bot.pelvis.global_position
	var cost := bot.dodge_cost()
	var energy := bot.stamina
	bot.evade(side)
	bot.evade(-side)
	check(bot.evading and is_equal_approx(energy - bot.stamina, cost), "Dodge cost")
	var lifted := false
	var launched := false
	var shift := 0.
	for t in 180:
		# Hold guard after recovery so free circling cannot start a new step.
		bot.guarding = not bot.evading
		await physics_frame
		var foot := bot.forward_foot if side > 0 else bot.rear_foot
		if bot.evading and bot.feet.swing == side and not bot.floor_contact(foot):
			lifted = true
		launched = launched or bot.feet.dodge_launched
		shift = maxf(shift, (bot.pelvis.global_position.z - origin.z) * side)
		check(bot.upright(), "Lost balance")
	print("%d side %d edge %s lifted %s launch %s shift %.2f swing %d" % [
		profile, side, edge, lifted, launched, shift, bot.feet.swing])
	if edge:
		check(not launched and not bot.feet.dodge_step, "Launched into ropes")
	else:
		check(lifted and launched and shift > .2, "No lateral push")
	check(not bot.evading and bot.feet.swing == 0 and bot.planted(), "Incomplete recovery")
