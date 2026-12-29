extends "res://tests/ImpactCheck.gd"

const Tape = preload("res://scripts/MatchTape.gd")
var output: FileAccess


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://kick-defense-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	if args.size():
		output = FileAccess.open(args[0], FileAccess.WRITE)
		if not output:
			quit(2)
			return
	for profile in [2, 0, 4]:
		await defend(profile, "low")
	await defend(2, "high")
	for lead in [0, 90, 125]:
		for side in [-1, 1]:
			await defend(2, "step", lead, side)
	for side in [-1, 1]:
		await defend(2, "evade", 15, side)
		await defend(2, "evade", 0, side)
	for mode in ["lower", "raise"]:
		await defend(2, mode, 32)
	quit(int(failed))


func defend(profile: int, mode: String, lead := 0, side := 0) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(profile, 1.08)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var origin := b.pelvis.global_position.z
	var first := -1
	var receiver := &"Miss"
	var blocked := false
	var active := 0
	var left := false
	var lost_contact := -1
	var torso_ticks := 0
	var boot: RigidBody3D = a.get_node("FootR")
	var offset := 0.
	var frames := []
	var rails := []
	for t in range(-lead, 150):
		b.guarding = mode in ["low", "high", "lower", "raise"]
		b.high_guard = mode == "high" or (mode == "lower" and t < 0) or (mode == "raise" and t >= 0)
		b.sidestep = float(side) if mode == "step" and t < 64 else 0.
		if mode == "evade" and t == -lead:
			b.evade(side)
			check(b.evading, "Dodge did not start")
		if t == 0:
			a.begin_attack(false, false, "R", b.torso, Rig.Punch.KICK)
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if mode in ["lower", "raise"] and t in [8, 24]:
			var level: float = ring.rival.cover_level
			if t == 8:
				check(absf(level - .5) < .1, "Guard skipped transition")
			else:
				check(is_equal_approx(level, 1. if mode == "raise" else 0.), "Guard stalled")
		var hit := Hit.new()
		if hit.sample(a, b):
			check(first < 0, "Duplicate kick")
			first = t
			receiver = hit.receiver.name
			blocked = hit.blocked
			hit.resolve(a, b)
		if t == 45:
			offset = b.pelvis.global_position.z - origin
		var state := PhysicsServer3D.body_get_direct_state(boot.get_rid())
		var touching := false
		for i in state.get_contact_count():
			if state.get_contact_collider_object(i) in [b.torso, b.pelvis]:
				touching = true
				break
		torso_ticks += int(touching)
		# The new contact list reaches the controller on its next physics step.
		if lost_contact >= 0:
			check(not ring.rig.pressing, "Pressure after separation")
		if ring.rig.pressing and not touching:
			lost_contact = t
		if ring.rig.pressing:
			check(not left and not blocked and first >= 0, "Invalid pressure")
			active += 1
		elif active:
			left = true
		if output and profile == 2 and t >= 0 and t % 3 == 0:
			var frame := []
			for actor in ring.bots:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
	if frames:
		output.store_var([a.kit.data(), frames, rails, null, b.kit.data()])
		output.flush()
	print("%d %s %d %d z%.3f t%d %s block %s push%d torso%d lost%d" % [
		profile, mode, lead, side, offset, first, receiver, blocked, active, torso_ticks, lost_contact])
	if mode in ["low", "lower"]:
		check(blocked and receiver in [&"ForeL", &"ForeR"] and active == 0, "Low cover")
		check(torso_ticks == 0, "Boot slipped past forearms")
	elif mode in ["high", "raise"]:
		check(receiver == &"Torso" and not blocked and active > 0, "High cover protected belly")
	elif mode == "evade":
		check(not blocked and (active == 0 or receiver == &"Torso"), "Dodge contact")
		check(b.upright() and not b.evading, "Dodge recovery")
		if lead == 15:
			check(torso_ticks == 0 and active == 0 and absf(offset) > .40, "Early escape failed")
	elif mode == "step" and side == 1 and lead == 125:
		check(first < 0 and torso_ticks == 0 and active == 0, "Expected sidestep miss")
	elif mode == "step" and side == 1 and lead == 90:
		check(receiver == &"ForeL" and not blocked and active == 0, "Arm brush")
	else:
		check(receiver == &"Torso" and active > 0, "Expected torso contact")
	if side:
		check(offset * side < -.04, "No lateral movement")
	check(a.upright() and not a.attacking and not ring.rig.pressing, "Recovery")
