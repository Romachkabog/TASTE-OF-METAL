extends "res://tests/ImpactCheck.gd"


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://pairs-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	await trial(0., 0)
	await trial(.22, 8)
	ring.free()
	quit(int(failed))


func trial(offset: float, delay: int) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(2, 1.08)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	if offset:
		b.position.z = offset
		for j in 35:
			await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	for t in range(-30, 75):
		b.guarding = true
		b.high_guard = t < delay
		if t == 0:
			a.begin_attack(false, false, "R", b.torso, Rig.Punch.KICK)
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		var hit := Hit.new()
		if not hit.sample(a, b):
			continue
		var state := PhysicsServer3D.body_get_direct_state(hit.source.get_rid())
		var totals := {}
		for i in state.get_contact_count():
			var body := state.get_contact_collider_object(i) as RigidBody3D
			if not body or body.get_parent() != b:
				continue
			var zone := b.hit_zone(body)
			var strength := absf(state.get_contact_impulse(i).dot(state.get_contact_local_normal(i)))
			totals[zone] = totals.get(zone, 0.) + strength
		print("Contacts ", totals, " drive ", hit.drive, " shares ", hit.loads.size())
		check(hit.blocked and hit.zone == &"ArmL", "Lost guard")
		if offset:
			check(totals.has(&"Torso") and totals.Torso < Rig.B.MIN_KICK_CONTACT, "No body brush")
			check(hit.loads.is_empty(), "Weak contact received drive")
		else:
			check(hit.loads.size() == 2, "Unilateral block")
			var sum := Vector3.ZERO
			var budget := hit.limb_drive(a)
			for share in hit.loads:
				var zone := b.hit_zone(share.body)
				var fraction: float = totals[zone] / (totals.ArmL + totals.ArmR)
				check(is_equal_approx(share.push.length(), budget * fraction), "Drive allocation")
				sum += share.push
			check(sum.is_equal_approx(hit.drive) and sum.length() <= budget, "Excess drive")
		hit.resolve(a, b)
		var hp := b.hp.duplicate()
		var energy := b.stamina
		hit.resolve(a, b)
		check(hp == b.hp and energy == b.stamina and not a.can_hit(), "Duplicate resolution")
		check(not ring.rig.pressing, "Pushed through guard")
		return
	check(false, "Missing contact")
