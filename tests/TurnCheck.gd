extends "res://tests/WalkCheck.gd"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	baseline = args.has("--baseline")
	args.erase("--baseline")
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/LivingStand.tscn").instantiate()
	ring.save_path = "user://turn-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	for profile in [2, 0, 4]:
		for side in [1, -1]:
			await turn_trial(profile, side)
	quit(int(failed))


func turn_trial(profile: int, side: int) -> void:
	var kit := Actor.Kit.new()
	kit.models.fill(profile)
	ring.loadouts[0].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var bot: Actor = ring.rig
	var rival: Actor = ring.rival
	bot.turn_enabled = not baseline
	rival.turn_enabled = not baseline
	bot.position = Vector3(-1.91, 0., -.32 * side)
	rival.position.x = .55
	for i in 80:
		await physics_frame
	var frames := []
	var rails := []
	var slide := SoleProbe.new()
	var turn := SoleProbe.new()
	var start := bot.pelvis.global_position
	var brake := start
	var pivot := start
	var travel := 0.
	var back := 0.
	var drift := 0.
	var shift := 0.
	var air := 0
	var peak := 0
	var ready := -1
	ring.judge.phase = Actor.RoundPhase.FIGHT
	bot.live = true
	rival.live = true
	rival.guarding = true
	for t in 468:
		bot.sidestep = side * (1. if t < 120 else (-1. if t < 222 else 0.))
		bot.guarding = t >= 222
		if t == 120:
			travel = side * (bot.pelvis.global_position.z - start.z)
		if t == 222:
			brake = bot.pelvis.global_position
			back = travel - side * (brake.z - start.z)
		if t == 312:
			pivot = bot.pelvis.global_position
			bot.heading = .85 * side
		bot.dynamics.observe(bot, rival, false, 1. / 120.)
		await physics_frame
		var pos := bot.pelvis.global_position
		var probe := slide if t < 312 else turn
		probe.sample(bot)
		air = 0 if probe.down[bot.forward_foot] or probe.down[bot.rear_foot] else air + 1
		peak = maxi(peak, air)
		if t >= 312:
			shift = maxf(shift, (pos - pivot).slide(Vector3.UP).length())
			if ready < 0 and absf(angle_difference(bot.heading, bot.pelvis.rotation.y)) < deg_to_rad(10.):
				ready = t - 312
		elif t >= 222:
			drift = maxf(drift, (pos - brake).slide(Vector3.UP).length())
		if file and profile == 2 and side == 1 and t % 5 == 0:
			var frame := []
			for actor in ring.bots:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
		if not bot.upright():
			check(false, "Fall at %d" % t)
			break
	if not frames.is_empty():
		file.store_var([kit.data(), frames, rails, null])
		file.flush()
	print("%d %d travel %.3f back %.3f stop %.3f slide %.2f pivot %.2f shift %.3f yaw %.2f ready %d air %d steps %d/%d" % [
		profile, side, travel, back, drift, slide.speed(), turn.speed(), shift,
		bot.pelvis.rotation.y, ready, peak, slide.steps, turn.steps])
	var label := "kit %d side %d" % [profile, side]
	check(travel > .20 and slide.steps >= 4, "Lateral travel " + label)
	check(turn.steps >= 2 and turn.ticks > 0 and slide.ticks > 0, "Support " + label)
	check(ready >= 0 and absf(angle_difference(bot.heading, bot.pelvis.rotation.y)) < deg_to_rad(10.),
			"Turn unfinished " + label)
	if not baseline:
		check(back > .07 and drift < .17, "Reverse and brake " + label)
		check(shift < .26 and peak <= 3, "Pivot drift or lost support " + label)
		check(slide.speed() < 10. and turn.speed() < 16., "Sole slip " + label)
