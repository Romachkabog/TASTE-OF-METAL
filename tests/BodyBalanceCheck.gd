extends "res://tests/WalkCheck.gd"

const DT := 1. / 120.


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	check(ring.physical_body_balance, "HeightStand missing physical balance")
	ring.save_path = "user://body-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	for model in [2, 0, 4]:
		for physical in [false, true]:
			await body_trial(model, physical, 1.08)
	await impulse_trial(.20, false)
	await impulse_trial(4.5, false, false)
	await impulse_trial(4.5, true)
	await impulse_trial(8., true)
	quit(int(failed))


func body_trial(model: int, physical: bool, distance: float) -> void:
	ring.physical_body_balance = physical
	for loadout in ring.loadouts:
		var kit := Actor.Kit.new()
		kit.models.fill(model)
		loadout.kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	a.position.x = -distance * .5
	b.position.x = distance * .5
	for i in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	a.live = true
	b.live = true
	var ai = ring.Brain.new(22)
	ai.strike(a, b, ring.Program.Action.KICK)
	var tick := -1
	var fall := -1
	var contacts := 0
	var peak := 0.
	var soles := 0
	var boot: RigidBody3D = a.get_node("Foot" + a.hand)
	var frames := []
	var rails := []
	for t in 220:
		if a.attacking:
			ai.decide(a, b, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		var state := PhysicsServer3D.body_get_direct_state(boot.get_rid())
		for j in state.get_contact_count():
			if state.get_contact_collider_object(j) in [b.torso, b.pelvis]:
				contacts += 1
				break
		ring.resolve_impacts()
		if tick < 0 and ring.landed[0]:
			tick = t
			soles = int(b.floor_contact(b.forward_foot)) + int(b.floor_contact(b.rear_foot))
		if tick >= 0 and t <= tick + 12:
			peak = maxf(peak, b.torso.linear_velocity.length())
		if fall < 0 and not b.upright():
			fall = t
		if file and model == 2 and t % 3 == 0 and t < 180:
			var frame := []
			for actor in ring.bots:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
	if frames:
		file.store_var([a.kit.data(), frames, rails, null])
		file.flush()
	check(tick >= 0 and ring.landed == [1, 0] and ring.zone == &"Torso", "Expected one body hit")
	check(contacts > 0 and soles == 2 and peak > .1, "Missing contact, support or response")
	check(fall == (-1 if physical else tick), "Unexpected fall timing")
	print("model %d physical %s zone %s J %.2f contact %d tick %d soles %d peak %.3f fall %d" % [
		model, physical, ring.zone, ring.impulse, contacts, tick, soles, peak, fall])


# Separate from the kick. No hit event, damage, or scripted phase transition.
func impulse_trial(speed: float, expect_fall: bool, limited := true) -> void:
	var kit := Actor.Kit.new()
	kit.models.fill(4)
	ring.loadouts[1].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	ring.rig.position.x = -2.
	ring.rival.limited_balance = limited
	var bot: Actor = ring.rival
	for t in 80:
		await physics_frame
	bot.live = true
	ring.judge.phase = Actor.RoundPhase.FIGHT
	bot.torso.apply_central_impulse(Vector3.RIGHT * bot.total_mass * speed)
	var fall := -1
	for t in 180:
		await physics_frame
		if not bot.upright():
			fall = t
			break
	print("External J/m %.2f limited %s fall %d" % [speed, limited, fall])
	check((fall >= 0) == expect_fall and not bot.head_shock, "Physical loss of balance")
