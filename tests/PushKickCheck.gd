extends "res://tests/BodyBalanceCheck.gd"

const Tall = preload("res://scripts/HeightRig.gd")


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://push-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	baseline = args.has("--baseline")
	args.erase("--baseline")
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	for pair in [[2, 2], [0, 0], [4, 4], [0, 4], [4, 0]]:
		await kick_trial(pair[0], pair[1], 1.08)
	await kick_trial(2, 2, 1.75)
	if not baseline:
		await kick_trial(2, 2, 1.08, true)
	quit(int(failed))


func kick_trial(model: int, opponent: int, gap: float, interrupt := false) -> void:
	for i in 2:
		var kit := Actor.Kit.new()
		kit.models.fill(model if i == 0 else opponent)
		ring.loadouts[i].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var a: Tall = ring.rig
	var b: Tall = ring.rival
	a.push_kick = not baseline
	a.position.x = -gap * .5
	b.position.x = gap * .5
	for i in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	a.live = true
	b.live = true
	a.begin_attack(false, false, "R", b.torso, Actor.Punch.KICK)
	var boot: RigidBody3D = a.get_node("FootR")
	var start := -1
	var run_length := 0
	var longest := 0
	var load := 0.
	var origin := 0.
	var travel := 0.
	var height := 0.
	var abdomen := false
	var active := 0
	var frames := []
	var rails := []
	for t in 180:
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		ring.resolve_impacts()
		active += int(a.pressing)
		if start < 0 and ring.landed[0]:
			start = t
			origin = b.pelvis.global_position.x
		if interrupt and start >= 0:
			if t == start + 5:
				a.faults[&"LegL"] = true
			if t == start + 8:
				a.faults.erase(&"LegL")
			if t > start + 5:
				check(not a.pressing, "Push resumed after support fault")
		var state := PhysicsServer3D.body_get_direct_state(boot.get_rid())
		var touching := false
		for j in state.get_contact_count():
			if state.get_contact_collider_object(j) in [b.torso, b.pelvis]:
				touching = true
				if t == start:
					height = state.get_contact_local_position(j).y - b.pelvis.global_position.y
					abdomen = abdomen or state.get_contact_collider_object(j) == b.torso
				if start >= 0 and t > start and t <= start + 24:
					load += absf(state.get_contact_impulse(j).x)
		if start >= 0 and t <= start + 24:
			run_length = run_length + 1 if touching and a.foot_down(a.rear_foot) else 0
			longest = maxi(longest, run_length)
		if start >= 0:
			travel = maxf(travel, b.pelvis.global_position.x - origin)
		if file and not interrupt and model == 2 and gap < 1.5 and t % 3 == 0:
			var frame := []
			for actor in ring.bots:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
	if frames:
		file.store_var([a.kit.data(), frames, rails, null, b.kit.data()])
		file.flush()
	if start < 0:
		check(active == 0, "Push on miss")
	elif interrupt:
		check(active > 0 and active <= 6, "Support fault")
	elif not baseline:
		check(ring.zone == &"Torso" and active >= 15, "Missing push")
		check(abdomen and height > .1, "Boot hit below abdomen")
		check(longest >= 15 and load > 5. and travel > .05, "Insufficient transfer")
	print("%d>%d t%d %s y%.3f J%.2f run%d active%d load%.2f travel%.3f up %s %s" % [
		model, opponent, start, ring.zone if start >= 0 else &"Miss", height,
		ring.impulse if start >= 0 else 0., longest, active, load, travel, a.upright(), b.upright()])
	check(ring.landed == ([1, 0] if gap < 1.5 else [0, 0]), "Hit count")
	check(a.upright() and not a.attacking, "Kick recovery")
