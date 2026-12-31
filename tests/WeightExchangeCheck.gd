extends "res://tests/WalkCheck.gd"

const DT := 1. / 120.


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://exchange-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	for model in [0, 4]:
		for mode in ["stand", "run", "step", "kick"]:
			await exchange(model, mode)
	quit(int(failed))


func check_response(a: Actor, b: Actor) -> void:
	# Test upright fighters before the kick. Either may be down afterwards.
	check(a.upright() and b.upright(), "Unstable starting stance")
	var heavy := pose_probe(a, 80., Vector3.LEFT)
	var light := pose_probe(b, 80., Vector3.LEFT)
	print("80 Ns heavy %.2f light %.2f deg" % [heavy, light])
	check(light > heavy and heavy > 0., "Missing mass response")
	check(pose_probe(b, 40., Vector3.LEFT) < light, "Missing impulse response")
	check(is_zero_approx(pose_probe(b, 80., Vector3.BACK)), "Side hit pitched torso")
	check(pose_probe(b, 80., Vector3.RIGHT) < 0., "Reversed hit")


func pose_probe(bot: Actor, impulse: float, axis: Vector3) -> float:
	var hit := preload("res://scripts/GloveHit.gd").new()
	hit.zone = &"Torso"
	hit.impulse = impulse
	var frame := bot.pelvis.global_basis
	hit.impact = bot.pelvis.global_position + frame.y * .45
	hit.drive = frame * axis * impulse
	hit.record_load(bot.pelvis.global_position, hit.impact, hit.drive)
	var saved := bot.shock
	var response := Actor.Dynamics.new()
	response.reaction = Actor.Dynamics.ImpactResponse.new()
	response.absorb(bot, hit)
	for tick in 5:
		response.reaction.advance(bot, DT)
	bot.shock = saved
	return rad_to_deg(response.reaction.angle.z)


func exchange(model: int, mode: String) -> void:
	for i in 2:
		var kit := Actor.Kit.new()
		kit.models.fill(model if i == 0 else 4 - model)
		ring.loadouts[i].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	var gap := 1.08 if mode == "kick" else .94
	a.position.x = -gap * .5 - (.95 if mode == "run" else 0.)
	b.position.x = gap * .5
	for i in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	a.live = true
	b.live = true
	if model == 4 and mode == "kick":
		check_response(a, b)
	var launch := 0.
	var contact := -1
	var soles := -1
	var origin := 0.
	var travel := 0.
	var fall := -1
	var kind := Actor.Punch.KICK if mode == "kick" else Actor.Punch.STRAIGHT
	var started := false
	var attack_tick := -1
	var bend := 0.
	var zone := &""
	var impulse := 0.
	var frames := []
	var rails := []
	for t in range(-150, 180):
		var distance := b.pelvis.global_position.x - a.pelvis.global_position.x
		a.running = mode == "run" and not started and distance > 1.18
		a.stride = 1.48 if a.running else 0.
		b.stride = .64 if mode == "step" and t >= -6 and contact < 0 else 0.
		if not started and not a.running and (mode == "run" or t == 0):
			started = true
			attack_tick = t
			launch = a.chassis_velocity().x
			a.begin_attack(false, false, "R", b.torso, kind)
			check(a.attacking, "Attack refused")
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		ring.resolve_impacts()
		if contact < 0 and ring.landed[0]:
			contact = t + 150
			soles = int(b.floor_contact(b.forward_foot)) + int(b.floor_contact(b.rear_foot))
			origin = b.pelvis.global_position.x
			zone = ring.zone
			impulse = ring.impulse
		if contact >= 0 and t + 150 - contact <= 12:
			bend = maxf(bend, absf(rad_to_deg(b.dynamics.reaction.angle.z)))
		if contact >= 0:
			if file and model == 4 and mode == "stand" and t + 150 - contact in [0, 8, 24]:
				var frame := []
				for actor in [a, b]:
					for id in Tape.PARTS:
						frame.append(actor.get_node(id).global_transform)
				frames.append(frame)
				rails.append(ring.ring_physics.snapshot())
			travel = maxf(travel, b.pelvis.global_position.x - origin)
			if not b.upright() and fall < 0:
				fall = t + 150 - contact
			if t + 150 - contact >= 120:
				break
	if frames:
		file.store_var([a.kit.data(), frames, rails, null, b.kit.data()])
		file.flush()
	check(contact >= 0 and ring.landed == [1, 0] and impulse > 0., "Missing or duplicate hit")
	if mode == "run":
		check(launch > .8, "Missing run-up")
	if mode == "step":
		check(soles == 1, "Expected single support")
	if mode in ["stand", "run"]:
		check(zone == &"Torso" and soles == 2 and travel > .02, "Missing body response")
	print("%d %s launch %.2f hit %d zone %s J %.2f soles %d travel %.3f fall %d bend %.2f" % [
		model, mode, launch, contact - 150 - attack_tick, zone, impulse, soles, travel, fall, bend])
