extends "res://tests/ImpactCheck.gd"

const Program = AI.Program
const Sensor = Program.Sensor


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://counter-series-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for corner in 2:
		await exchange(corner, Action.SLIP, true)
		await exchange(corner, Action.COVER_HIGH, true)
		await exchange(corner, Action.SLIP, false)
		await exchange(corner, Action.SLIP, true, true)
	ring.free()
	quit(int(failed))


func exchange(corner: int, move: int, high: bool, retreat := false) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(2, 1.04)
	var a: Rig = ring.bots[corner]
	var b: Rig = ring.bots[1 - corner]
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var plan := Program.new()
	for row in plan.slots:
		row.enabled = false
	plan.slots[0] = Program.rule(Sensor.ATTACK, move, 95)
	plan.slots[0].cooldown = 50
	plan.put_combo(1, Program.sequence("Ответ", [move, Action.COUNTER]))
	plan.assign_combo(0, 1)
	var brain := AI.new(32, plan)
	brain.reaction = 0.
	brain.wait_time = 0.
	var hit := Hit.new()
	var reply := Hit.new()
	var launched := -1
	var step := false
	a.begin_attack(high, false, "R", a.get_node("Head") if high else a.torso)
	for t in 200:
		if retreat and t >= 15:
			a.stride = -.95
		brain.decide(b, a, DT)
		if t == 0:
			check(brain.combo.active and brain.active_action == move, "Defense not selected")
			step = b.feet.dodge_step
		if b.attacking and launched < 0:
			launched = t
			check(brain.counters == 1 and not b.evading and not b.yielding, "Invalid counter")
			check(b.foot_down(b.forward_foot) or b.foot_down(b.rear_foot), "No support")
			check(a.counter_window > 0. and not a.can_hit(), "Unsafe reply")
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if a.can_hit() and not hit.resolved and hit.sample(a, b):
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
		if b.can_hit() and not reply.resolved and reply.sample(b, a):
			reply.resolve(b, a)
			a.dynamics.absorb(a, reply)
	print([corner, move, high, retreat, step, hit.zone, launched, reply.zone, brain.combo.finished])
	if move == Action.SLIP:
		check(step != high, "Wrong evasion depth")
	if retreat or not high:
		check(launched < 0, "Chased a distant target")
	else:
		check(launched >= 0 and brain.strikes == 1, "Missed opening")
		if move == Action.SLIP:
			check(not hit.resolved and reply.zone == &"Head", "Failed to slip and return")
		else:
			check(hit.blocked and reply.zone == &"Torso", "Failed to block and return")
