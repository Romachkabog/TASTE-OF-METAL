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
	ring.save_path = "user://run-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	for profile in [2, 0, 4]:
		for kind in [0, Actor.Motion.DASH, Actor.Motion.BACK, Actor.Motion.CUT]:
			await run_trial(profile, kind)
	await interrupt_burst()
	quit(int(failed))


func run_trial(
	profile: int, kind: int, design: Actor.Kit = null, run_ticks := 100
) -> float:
	var kit := design if design else Actor.Kit.new()
	if not design:
		kit.models.fill(profile)
	ring.loadouts[0].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var bot: Actor = ring.rig
	var rival: Actor = ring.rival
	bot.run_enabled = not baseline
	bot.position.x = -1.60 if kind == 0 else -.20
	rival.position.x = 1.81
	for i in 80:
		await physics_frame
	var frames := []
	var rails := []
	var drive := SoleProbe.new()
	var launch := SoleProbe.new()
	var peak_speed := 0.
	var launch_speed := 0.
	var brake := SoleProbe.new()
	var start := bot.pelvis.global_position
	var stop := start
	var axis := Vector3.RIGHT
	var travel := 0.
	var drift := 0.
	var load := 0.
	var swing := 0.
	var min_turn := 0.
	var max_turn := 0.
	var backswing := Vector2.ZERO
	var cutoff := run_ticks if kind == 0 else 47
	ring.judge.phase = Actor.RoundPhase.FIGHT
	bot.live = true
	rival.live = true
	rival.guarding = true
	if kind:
		check(bot.motion.start(bot, kind), "Burst denied")
		axis = Actor.Motion.world_axis(bot, bot.motion.axis)
	for t in cutoff + 108:
		bot.running = kind == 0 and t < cutoff
		bot.stride = 1.48 if bot.running else 0.
		bot.guarding = t >= cutoff
		if t == cutoff:
			stop = bot.pelvis.global_position
			if kind == 0:
				print("Stop tick %d swing %d phase %.3f speed %.3f" % [
					t, bot.feet.swing, bot.feet.phase, bot.chassis_velocity().dot(axis)])
		bot.dynamics.observe(bot, rival, false, 1. / 120.)
		await physics_frame
		var pos := bot.pelvis.global_position
		if t == 29:
			launch_speed = bot.chassis_velocity().dot(axis)
		if t < 15:
			launch.sample(bot)
		peak_speed = maxf(peak_speed, bot.pelvis.linear_velocity.dot(axis))
		if t < cutoff:
			drive.sample(bot)
			if kind == 0 and not baseline:
				for i in 2:
					var side := "R" if i else "L"
					var glove: Node3D = bot.get_node("Fore" + side + "/Glove")
					backswing[i] = maxf(backswing[i], -bot.torso.to_local(glove.global_position).x)
				min_turn = minf(min_turn, bot.feet.twist)
				max_turn = maxf(max_turn, bot.feet.twist)
			travel = maxf(travel, (pos - start).dot(axis))
			load = maxf(load, absf(bot.torso.global_basis.y.x))
			swing = maxf(swing, absf(bot.sprinting.shoulder - bot.sprinting.elbow))
		else:
			brake.sample(bot)
			drift = maxf(drift, (pos - stop).slide(Vector3.UP).length())
		if file and profile == 2 and t % 5 == 0:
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
	print("%d %d travel %.3f stop %.3f slide %.2f/%.2f lean %.2f speed %.2f steps %d start %.2f peak %.2f" % [
		profile, kind, travel, drift, drive.speed(), brake.speed(), load,
		bot.pelvis.linear_velocity.length(), drive.steps + brake.steps, launch.distance * 100., peak_speed])
	if kind == 0:
		print("Mass %.2f kg, filtered COM speed at 250 ms %.3f m/s" % [bot.total_mass, launch_speed])
	var label := "kit %d action %d" % [profile, kind]
	check(drive.ticks > 0 and brake.ticks > 0 and bot.planted(), "No landing " + label)
	check(not bot.motion.active and bot.pelvis.linear_velocity.length() < .32, "Recovery " + label)
	if kind == 0:
		check(travel > .75 and drift < .8 and drive.steps >= 4, "Run " + label)
		check(baseline or (min_turn < -.15 and max_turn > .15), "Missing shoulder reversal " + label)
		if not baseline:
			print("Gloves behind chest (m) L/R ", backswing)
			check(minf(backswing.x, backswing.y) > .06, "Short backswing " + label)
		check(baseline or swing > .1, "No arm follow-through " + label)
	else:
		check(bot.motion.released and travel > .44 and travel < .95, "Burst " + label)
		check(drift < .11 and brake.speed() < 10., "Landing slip " + label)
		if not baseline:
			check(launch.distance < .11 and drive.speed() < 67., "Burst slip " + label)
	return drift


func interrupt_burst() -> void:
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var bot: Actor = ring.rig
	bot.run_enabled = not baseline
	for i in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	bot.live = true
	check(bot.motion.start(bot, Actor.Motion.DASH), "Preload denied")
	for i in 3:
		await physics_frame
	bot.stagger = .25
	for i in 10:
		await physics_frame
	check(not bot.motion.active and not bot.motion.released, "Launched through stagger")
	check(not bot.sprinting.enabled, "Stagger retained arm swing")
