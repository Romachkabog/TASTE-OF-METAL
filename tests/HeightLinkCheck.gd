extends "res://tests/ImpactCheck.gd"

const P = AI.Program
const A = P.Action


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://height-link-%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_physics_process(false)
	ring.set_process(false)
	paused = false
	for pair in [[2, 2], [5, 0], [0, 5], [2, 0], [0, 2]]:
		for drift in [0., -1., 1.]:
			await exchange(pair, drift)
	ring.free()
	quit(int(failed))


func exchange(pair: Array, drift: float) -> void:
	ring.judge.phase = ring.Phase.READY
	for i in 2:
		var kit := Rig.Kit.new()
		kit.models.fill(pair[i])
		ring.loadouts[i].kit = kit
	ring.prepare()
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.position.x = -.505
	b.position.x = .505
	var chip := P.new()
	for row in chip.slots:
		row.enabled = false
	chip.slots[0] = P.rule(P.Sensor.ALWAYS, A.HOOK, 70)
	chip.slots[0].cooldown = 50
	chip.put_combo(1, P.sequence("Двойка", [A.HOOK, A.BODY, A.COVER_HIGH]))
	chip.assign_combo(0, 1)
	var brain := AI.new(1, chip)
	brain.next_hand = a.lead_hand
	brain.wait_time = 0.
	brain.reaction = 0.
	for i in 65:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.wear_rng.seed = 33
	a.live = true
	b.live = true
	var start := a.pelvis.position.y
	var rise := a.torso.global_position.y - b.torso.global_position.y
	var zones := []
	var seen := 0
	var hit := Hit.new()
	var air := 0
	var drop := 0.
	var slide_cm := 0.
	var late_slide := 0.
	var post_air := 0
	var point := Vector3.ZERO
	var last := Vector3.ZERO
	var tick := -100
	var move := 0.
	var locked := false
	var aim := Vector3.ZERO
	var start_z := b.pelvis.global_position.z
	for i in 200:
		if i >= 56:
			b.sidestep = drift
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		brain.decide(a, b, DT)
		if a.dynamics.level_change > 0. and not (a.foot_down(a.forward_foot) or a.foot_down(a.rear_foot)):
			air += 1
		if brain.strikes > seen:
			seen = brain.strikes
			hit = Hit.new()
			if seen == 2:
				drop = start - a.pelvis.position.y
		if seen == 2 and a.attacking and not hit.resolved:
			if locked:
				check(aim.is_equal_approx(a.punch_point), "Follow-up tracked after commitment")
			elif a.extension >= .48:
				locked = true
				aim = a.punch_point
		# Follow the same point while the AI continues to command both rigs.
		if i - tick <= 24:
			if not (a.foot_down(a.forward_foot) or a.foot_down(a.rear_foot)):
				post_air += 1
			var here := hit.receiver.to_local(hit.source.to_global(point))
			var state := PhysicsServer3D.body_get_direct_state(hit.source.get_rid())
			for j in state.get_contact_count():
				if state.get_contact_collider_object(j) == hit.receiver:
					var normal := hit.receiver.global_basis.inverse() * hit.drive.normalized()
					var distance := (here - last).slide(normal).length() * 100.
					if i - tick <= 12:
						slide_cm += distance
					else:
						late_slide += distance
					break
			last = here
		if a.can_hit() and hit.sample(a, b):
			if seen == 2:
				tick = i
				point = hit.source.to_local(hit.impact)
				last = hit.receiver.to_local(hit.impact)
				move = b.pelvis.global_position.z - start_z
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
			zones.append(hit.zone)
		await physics_frame
	print("%d%d %d height %.3f drop %.3f air %d kind %d tick %d move %.3f slide %.2f %s" % [
		pair[0], pair[1], drift, rise, drop, air, a.technique, tick, move, slide_cm, zones])
	check(air == 0 and a.upright(), "Lost support during level change")
	check(seen == 2 and locked and tick > 0 and tick < 176, "Missing committed second contact")
	check(zones.size() == 2 and zones[1] == &"Torso", "Body shot missed the chest")
	print("Chest slip %.2f m/s, next 12 ticks %.2f cm, airborne %d" % [hit.contact_slip, late_slide, post_air])
	if pair == [0, 2]:
		check(late_slide < 2. and post_air == 0, "Chest recontact or loss of support during withdrawal")
		check(hit.contact_slip > 0. and slide_cm < 10., "Excessive sliding on the rear straight")
	if rise < -.20:
		check(slide_cm < 14., "Glove dragged up the taller chest")
	if rise > .20:
		check(drop > .035, "Tall attacker did not load the knees")
