extends "res://tests/WalkCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")
const Rails = preload("res://scripts/RingPhysics.gd")
const DT := 1. / 120.


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://ropes-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	for target in [3, 4]:
		for mode in ["center", "edge", "close", "push", "rise"]:
			await probe(target, mode)
	quit(int(failed))


func probe(target: int, mode: String) -> void:
	ring.loadouts[0].kit = Roster.preset(7 - target).kit
	ring.loadouts[1].kit = Roster.preset(target).kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	var plane := Rails.distance(1)
	var clearance := .33 if mode == "close" else .39
	b.position.x = .47 if mode == "center" else plane - clearance
	a.position.x = -1. if mode == "rise" else b.position.x - (1.08 if mode == "push" else .94)
	for t in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	a.live = true
	b.live = true
	if mode == "rise":
		b.head_impact()
		b.torso.apply_central_impulse(Vector3.RIGHT * b.total_mass * .6)
	else:
		a.begin_attack(false, false, "R", b.torso, Actor.Punch.KICK if mode == "push" else Actor.Punch.STRAIGHT)
	var start := b.pelvis.global_position.x
	var peak := 0.
	var before := 0.
	var travel := 0.
	var false_support := 0
	var off_mat := 0
	var boot_on_rope := 0
	var frames := []
	var rails := []
	var end := -1
	var rising := false
	var fell := false
	var tick := -1
	for t in (1200 if mode == "rise" else 210):
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if mode != "rise":
			ring.resolve_impacts()
			if tick < 0 and ring.landed[0]:
				tick = t
		for foot in [b.forward_foot, b.rear_foot]:
			if foot.get_contact_count() and not b.floor_contact(foot):
				off_mat += 1
				var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
				for j in state.get_contact_count():
					var body := state.get_contact_collider_object(j) as RigidBody3D
					if body and body.get_parent() == ring.ring_physics and body not in ring.ring_physics.pads:
						boot_on_rope += 1
						break
				if b.foot_down(foot) or b.step_contact(foot):
					false_support += 1
		if file and target == 4 and mode == "rise" and t % 6 == 0:
			var frame := []
			for actor in [a, b]:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
		travel = maxf(travel, b.pelvis.global_position.x - start)
		for row in Rails.B.ROPE_HEIGHTS.size():
			var line = ring.ring_physics.lines[Rails.B.ROPE_HEIGHTS.size() + row]
			for link in line.links:
				peak = maxf(peak, link.position.x - plane)
		if mode != "rise" and tick < 0:
			before = peak
		rising = rising or b.phase == Actor.Phase.RISING
		fell = fell or not b.upright()
		if rising and b.upright():
			end = t
			break
	if frames:
		file.store_var([a.kit.data(), frames, rails, null, b.kit.data()])
		file.flush()
	var label := "%d %s" % [target, mode]
	var soles := int(b.floor_contact(b.forward_foot)) + int(b.floor_contact(b.rear_foot))
	print("%s travel %.3f rail %.4f off-mat %d false %d feet %d" % [
		label, travel, peak, off_mat, false_support, soles])
	check(false_support == 0 and soles == 2, "Support " + label)
	# A brief straight need not reach the ropes from 39 cm away. Repeat
	# at 33 cm and with a sustained push at the original 39 cm.
	if mode == "center":
		check(peak < .001, "Ropes moved without contact " + label)
	elif mode == "edge":
		check(peak < .01, "Clean return dragged the defender into the ropes " + label)
	else:
		check(peak > before + .01, "Missing deflection after impact " + label)
	if mode == "rise":
		print("Recovery tick ", end)
		check(rising and end >= 0 and not b.head_shock and b.balanced, "Recovery " + label)
		if target == 4:
			print("Boot on rope ", boot_on_rope)
			check(boot_on_rope > 0, "Missing boot contact with rope")
	else:
		print("Hit tick %d %s J %.2f" % [tick, ring.zone, ring.impulse])
		check(tick >= 0 and ring.landed == [1, 0] and ring.zone == &"Torso", "Strike " + label)
		check(not fell and travel > .02, "Response " + label)
