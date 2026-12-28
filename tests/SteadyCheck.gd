extends "res://tests/WalkCheck.gd"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var tall := args.has("--height")
	args.erase("--height")
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/HeightStand.tscn" if tall else "res://scenes/MassStand.tscn").instantiate()
	ring.save_path = "user://steady-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	for profile in [2, 0, 4]:
		await trial(profile)
	quit(int(failed))


func trial(profile: int) -> void:
	var kit := Actor.Kit.new()
	kit.models.fill(profile)
	ring.loadouts[0].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var bot: Actor = ring.rig
	var rival: Actor = ring.rival
	bot.position.x = -1.60
	rival.position.x = 1.81
	for i in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	bot.live = true
	rival.live = true
	rival.guarding = true
	var frames := []
	var rails := []
	var trace := [[], []]
	var start := bot.pelvis.global_position
	var distance := 0.
	for t in 390:
		bot.running = t >= 150 and t < 270
		bot.guarding = not bot.running
		bot.high_guard = t < 150
		bot.stride = 1.48 if bot.running else 0.
		bot.dynamics.observe(bot, rival, false, 1. / 120.)
		await physics_frame
		for i in 2:
			var glove: Node3D = bot.get_node("Fore" + ("R" if i else "L") + "/Glove")
			trace[i].append(bot.torso.to_local(glove.global_position))
		if t == 269:
			distance = bot.pelvis.global_position.x - start.x
			print(profile, " distance ", distance)
			check(distance > .75 and distance < 1.40, "Run distance %d" % profile)
		if file and profile == 2 and t % 3 == 0:
			var frame := []
			for actor in ring.bots:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
		if not bot.upright():
			check(false, "Fall %d at %d" % [profile, t])
			return
	if not frames.is_empty():
		file.store_var([kit.data(), frames, rails, null])
		file.flush()
	for window in [Vector2i(70, 150), Vector2i(165, 270), Vector2i(330, 390)]:
		var noise := 0.
		var peak := 0.
		var speed := 0.
		for hand in trace:
			for t in range(window.x, window.y):
				# Fourth difference suppresses smooth arcs. A tick-to-tick
				# alternating displacement retains its original amplitude.
				var shake: Vector3 = (
					hand[t] - 4. * hand[t - 1] + 6. * hand[t - 2]
					- 4. * hand[t - 3] + hand[t - 4]
				) / 16.
				noise += shake.length_squared()
				peak = maxf(peak, shake.length())
				speed = maxf(speed, hand[t].distance_to(hand[t - 1]) * 120.)
		var rms := 1000. * sqrt(noise / (2. * (window.y - window.x)))
		var label := "kit %d tick %d" % [profile, window.x]
		print("%s rms %.4f mm peak %.4f mm speed %.3f m/s" % [label, rms, 1000. * peak, speed])
		if window.x == 165:
			check(speed > 3. and speed < 10., "Swing speed " + label)
			check(rms < .20, "Run shake " + label)
		else:
			check(speed < (.02 if window.x == 70 else .08), "Guard drift " + label)
	check(bot.planted(), "No landing %d" % profile)
