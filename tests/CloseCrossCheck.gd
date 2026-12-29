extends "res://tests/ImpactCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://close-cross-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for gap in [.94, .88]:
		for profile in [2, 0, 5]:
			for side in ["L", "R"]:
				await strike(profile, side, gap)
	ring.free()
	quit(int(failed))


func strike(profile: int, side: String, gap: float) -> void:
	ring.judge.phase = ring.Phase.READY
	for loadout in ring.loadouts:
		loadout.kit = Roster.preset(profile).kit
	var plan = ring.loadouts[0]
	plan.preset_stances[plan.choice].left = side == "R"
	ring.prepare()
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.position.x = -gap * .5
	b.position.x = gap * .5
	for i in 75:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var head := b.get_node("Head") as RigidBody3D
	var hit := Hit.new()
	var air := 0
	var early := 0.
	var late := 0.
	var touches := 0
	var again := false
	var touching := true
	var local := Vector3.ZERO
	var last := Vector3.ZERO
	var axis := Vector3.ZERO
	var tick := -100
	check(a.lead_hand != side, "Expected rear hand")
	for t in range(-25, 115):
		if t == 0:
			a.begin_attack(true, false, side, head, Rig.Punch.STRAIGHT)
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if t < 0:
			continue
		if not hit.resolved and hit.sample(a, b):
			local = hit.source.to_local(hit.impact)
			last = hit.receiver.to_local(hit.impact)
			axis = hit.receiver.global_basis.inverse() * hit.contact_direction
			tick = t
			hit.resolve(a, b)
		elif t - tick <= 24:
			check(not a.can_hit(), "Duplicate hit window")
			var now := hit.receiver.to_local(hit.source.to_global(local))
			var state := PhysicsServer3D.body_get_direct_state(hit.source.get_rid())
			var contact := false
			for i in state.get_contact_count():
				if state.get_contact_collider_object(i) == hit.receiver:
					contact = true
					break
			if contact:
				again = again or not touching
				touches += 1
				var distance := (now - last).slide(axis).length() * 100.
				if t - tick <= 12:
					early += distance
				else:
					late += distance
			last = now
			touching = contact
			if not a.foot_down(a.forward_foot) and not a.foot_down(a.rear_foot):
				air += 1
	print("%d %s %.2f %s t%d slide %.2f late %.2f touches %d again %s air %d brake %.2f" % [
		profile, side, gap, hit.zone, tick, early, late, touches, again, air, a.cross_brake])

	check(tick >= 0 and hit.receiver == head and not hit.blocked, "Expected head contact")
	check(air == 0 and a.upright() and not a.attacking, "Lost support or incomplete recovery")
	check(not again and early < 13. and late < 2., "Glove dragged across head or made contact again")
	if profile == 2:
		check(early < 10., "Excessive close cross slip")
