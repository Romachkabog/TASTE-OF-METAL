extends "res://tests/ImpactCheck.gd"

const Program = AI.Program
const Sensor = Program.Sensor


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://body-slip-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for corner in 2:
		for side in ["L", "R"]:
			await exchange(corner, side, Rig.Punch.STRAIGHT)
		await exchange(corner, "R", Rig.Punch.KICK)
		for gap in [.98, 1.04, 1.08]:
			await exchange(corner, "R", Rig.Punch.STEP_JAB, gap)
		for model in [0, 4]:
			await exchange(corner, "R", Rig.Punch.STEP_JAB, 1.04, model)
		await exchange(corner, "R", Rig.Punch.STRAIGHT, .91)
	await ropes()
	ring.free()
	quit(int(failed))


func exchange(corner: int, side: String, kind: int, gap := 1.08, model := 2) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(model, gap)
	var a: Rig = ring.bots[corner]
	var b: Rig = ring.bots[1 - corner]
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var plan := Program.new()
	for i in plan.slots.size():
		plan.slots[i].enabled = false
	plan.slots[0] = Program.rule(Sensor.LOW, Action.SLIP, 100)
	plan.slots[1] = Program.rule(Sensor.RETURNING, Action.COUNTER, 98)
	var brain := AI.new(32, plan)
	brain.reaction = 0.
	brain.wait_time = 0.
	var start := b.pelvis.global_position
	if kind == Rig.Punch.STEP_JAB:
		a.stride = .85
	a.begin_attack(false, false, side, b.torso, kind)
	check(a.attacking and not plan.matches(Sensor.HIGH, b, a, gap), "Wrong attack")
	check(plan.can_execute(Action.SLIP, b, a, gap, true), "No body slip")
	b.feet.swing = 1
	check(not plan.can_execute(Action.SLIP, b, a, gap, true), "No planted step")
	b.feet.swing = 0
	var receiver := &"Miss"
	var shift := 0.
	var reply := -1
	var counter := Hit.new()
	for t in (220 if kind == Rig.Punch.STEP_JAB else 150):
		brain.decide(b, a, DT)
		if t == 0:
			check(b.evading and brain.active_slot == 0, "Slip rule ignored")
		if b.attacking and reply < 0:
			reply = t
			check(brain.counters == 1 and not b.evading and b.planted(), "Counter before recovery")
			var distance := (b.pelvis.global_position - a.pelvis.global_position).slide(Vector3.UP).length()
			check(distance <= Rig.B.ATTACK_DISTANCE and b.counter_obstacle(a, distance).is_empty(),
					"Counter outside the legal window or lane")
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		var hit := Hit.new()
		var incoming := hit.sample(a, b)
		var returning := counter.sample(b, a)
		if incoming:
			receiver = hit.receiver.name
			hit.resolve(a, b)
		if returning:
			check(reply >= 0 and counter.contact_impulse >= Rig.B.MIN_HAND_CONTACT, "False counter")
			counter.resolve(b, a)
		if t == 45:
			shift = (b.pelvis.global_position - start).dot(b.global_basis.z)
	print("corner %d model %d gap %.2f %s kind %d shift %.3f hit %s reply %d %s %.2f" % [
		corner, model, gap, side, kind, shift, receiver, reply, counter.zone, counter.contact_impulse
	])
	if model != 2:
		# The lighter kit gets clear. With the new step jab, the heavy
		# kit stays in range and can answer after replanting the foot.
		if model == 0:
			check(reply < 0 and not counter.resolved, "Forced counter")
		else:
			check(reply >= 0 and counter.resolved, "Missing close-range counter")
		check(receiver == (&"Miss" if model == 0 else &"Torso"), "Chassis response")
		return
	check(shift * (1. if side == "R" else -1.) > .2, "Wrong lane")
	if gap < .95:
		check(receiver == &"Torso", "Close punch must still be able to connect")
	elif kind == Rig.Punch.STEP_JAB:
		check(reply >= 0, "Missed counter opportunity")
		check(receiver == (&"Torso" if gap < 1. else &"Miss"), "Unexpected incoming jab")
		# The replant now releases the clinch retreat in time to turn back
		# toward the visor. Require a real collision in both corners.
		check(counter.resolved and counter.zone == &"Head" and counter.receiver == a.get_node("Head"),
				"Counter failed to reach the visor after replanting")
	else:
		check(receiver not in [&"Pelvis", &"Torso"] and reply < 0, "Out-of-range counter or body hit")
	check(b.upright() and not b.evading, "Failed to recover")


func ropes() -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(2, 1.08)
	var b: Rig = ring.rig
	var a: Rig = ring.rival
	for bot in ring.bots:
		bot.position.z = Rig.B.RING_HALF_SIZE.y - .48
	for i in 45:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	a.begin_attack(false, false, "R", b.torso, Rig.Punch.STRAIGHT)
	var plan := Program.new()
	check(plan.can_execute(Action.SLIP, b, a, 1.08, true), "Inner lane unavailable")
	check(b.slip_side(a) == -1., "Stepped into ropes")
	a.extension = .80
	check(not plan.can_execute(Action.SLIP, b, a, 1.08, true), "Late slip")
