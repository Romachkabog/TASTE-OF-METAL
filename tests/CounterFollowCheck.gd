extends "res://tests/ImpactCheck.gd"

const Program = AI.Program
const Sensor = Program.Sensor


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://counter-follow-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for corner in 2:
		for mode in ["open", "block", "retry", "miss", "recover", "unstable"]:
			await exchange(corner, mode)
	ring.free()
	quit(int(failed))


func exchange(corner: int, mode: String) -> void:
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
	plan.slots[0] = Program.rule(Sensor.ATTACK, Action.SLIP, 95)
	plan.slots[0].cooldown = 50
	var sequence := Program.sequence("Ответ и корпус", [Action.SLIP, Action.COUNTER, Action.BODY, Action.COVER_HIGH])
	sequence.block = mode != "retry"
	sequence.miss = mode != "recover"
	plan.put_combo(1, sequence)
	plan.assign_combo(0, 1)
	var brain := AI.new(32, plan)
	brain.reaction = 0.
	brain.wait_time = 0.
	var hit := Hit.new()
	var reply := Hit.new()
	var second := Hit.new()
	var first := -1
	var follow := -1
	var covered := false
	var recovery := 0.
	a.begin_attack(true, false, "R", b.get_node("Head"))
	for t in 420:
		if mode in ["block", "retry"] and not a.attacking and t < 115:
			a.guarding = true
			a.high_guard = true
		else:
			a.guarding = false
		if mode == "unstable" and first >= 0 and not b.attacking and brain.combo.supported_time == 0. and brain.combo.unstable_time == 0.:
			b.stagger = .45
		brain.decide(b, a, DT)
		if brain.strikes == 1 and first < 0:
			first = t
			if mode in ["miss", "recover"]:
				# Separate the target after launch without changing the strike result.
				Rig.Motion.push(a, Vector2.LEFT, 2.8, 0.)
		if brain.strikes == 1 and not b.attacking:
			recovery = maxf(recovery, brain.combo.supported_time)
		if brain.strikes == 2 and follow < 0:
			follow = t
			check(b.dynamics.counter_follow and not b.high_target and not b.low_target, "Wrong continuation")
			check(not b.yielding and (b.foot_down(b.forward_foot) or b.foot_down(b.rear_foot)), "No support")
		covered = covered or (brain.strikes == 2 and b.guarding)
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if hit.sample(a, b):
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
		var outgoing := reply if brain.strikes == 1 else second
		if outgoing.sample(b, a):
			outgoing.resolve(b, a)
			a.dynamics.absorb(a, outgoing)
		if not brain.combo.active:
			break
	print([corner, mode, first, reply.zone, reply.blocked, recovery, follow, second.zone, covered, brain.combo.finished])
	check(first >= 0 and brain.activations[0] == 1, "Missing or repeated source")
	match mode:
		"open":
			check(reply.resolved and follow > first and second.resolved and covered, "Incomplete series")
		"block":
			check(reply.blocked and follow < 0 and brain.combo.finished == "Удар в блок", "Block ignored")
		"retry":
			check(reply.blocked and recovery >= .05 and follow > first, "Retry after block")
		"miss":
			check(not reply.resolved and follow < 0 and brain.combo.finished == "Промах", "Miss ignored")
		"unstable":
			check(follow < 0 and brain.combo.finished == "Потеря опоры после ответа", "Ignored stagger")
		"recover":
			check(not reply.resolved and recovery >= .11, "Missing recovery")
			check(follow > first or brain.combo.finished == "Цель ушла после промаха", "Invalid pursuit")
