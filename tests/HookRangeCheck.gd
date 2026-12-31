extends "res://tests/ImpactCheck.gd"

const P = AI.Program
const A = P.Action


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://hook-range-%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_physics_process(false)
	ring.set_process(false)
	paused = false
	var run := preload("res://scripts/ComboRun.gd").new()
	check(not run.may_close(A.HOOK, 1.0, .09), "Stepped inside range")
	check(run.may_close(A.HOOK, 1.07, .09), "No adjustment near edge")
	run.elapsed = .65
	check(not run.may_close(A.HOOK, 1.07, .09), "Restarted pursuit")
	for profile in [2, 0, 5]:
		for rear in [true, false]:
			await exchange(profile, rear, true)
			await exchange(profile, rear, false)
	for profile in [2, 0, 5]:
		await exchange(profile, false, true, true)
		await exchange(profile, false, false, true)
	for left in [false, true]:
		await exchange(2, false, true, left, true)
	# The rear glove can be clear while the back toe is still the
	# only support. Vary the approach on both sides of the stance.
	for left in [false, true]:
		for distance in [.90, .94, .97]:
			await exchange(5, false, true, left, false, distance)
	ring.free()
	quit(int(failed))


func exchange(
	profile: int, rear: bool, retreat: bool, left := false, block := false, distance := .92
) -> void:
	ring.judge.phase = ring.Phase.READY
	for i in 2:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		ring.loadouts[i].kit = kit
	var plan = ring.loadouts[0]
	plan.preset_stances[plan.choice].left = left
	ring.prepare()
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.position.x = -.5 * distance
	b.position.x = .5 * distance
	check(a.lead_hand == ("L" if left else "R"), "Wrong stance")
	var chip := P.new()
	for row in chip.slots:
		row.enabled = false
	chip.slots[0] = P.rule(P.Sensor.ALWAYS, A.RIBS, 70)
	chip.slots[0].cooldown = 50
	chip.put_combo(1, P.sequence("Двойка", [A.RIBS, A.HOOK, A.COVER_HIGH]))
	chip.assign_combo(0, 1)
	chip.stance.hands[str(A.RIBS)] = 2 if rear else 1
	chip.stance.hands[str(A.HOOK)] = 1 if rear else 2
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
	var seen := 0
	var hit := Hit.new()
	var zones := []
	var air := 0
	var tick := -1
	var cm := 0.
	var touches := 0
	var point := Vector3.ZERO
	var prev := Vector3.ZERO
	var normal := Vector3.ZERO
	var head := b.get_node("Head") as RigidBody3D
	var previous := Transform3D.IDENTITY
	var earlier := previous
	var locked := false
	var aim := Vector3.ZERO
	var arc := 0.
	for i in 310:
		if block and i >= 125:
			b.guarding = true
			b.high_guard = true
		b.stride = -.65 if retreat and i >= 70 and i < 114 else 0.
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		brain.decide(a, b, DT)
		if brain.strikes > seen:
			seen = brain.strikes
			hit = Hit.new()
			if seen == 2:
				var gap := (b.pelvis.global_position - a.pelvis.global_position).slide(Vector3.UP)
				print("%d left %s rear %s retreat %s hook t%d gap %.3f" % [profile, left, rear, retreat, i, gap.length()])
				if not rear:
					if profile == 2:
						check(i < 170, "Delayed rear hook after closing")
					check(a.foot_down(a.rear_foot if left else a.forward_foot), "Rear hook started before lead foot landed")
				check(gap.length() <= P.B.ATTACK_DISTANCE, "Hook outside legal range")
				check(a.technique == Rig.Punch.HOOK and (a.hand == a.lead_hand) == rear, "Changed chip order")
		var probe := seen == 2 and profile == 2 and not rear and retreat
		if probe and not hit.resolved and a.strike_time > .11:
			if locked:
				check(aim == a.punch_point and arc == a.hook_retreat, "Late hook tracking")
			else:
				locked = true
				aim = a.punch_point
				arc = a.hook_retreat
		if a.attacking and not hit.resolved and hit.sample(a, b):
			if probe and hit.receiver == head:
				# Use the two transforms before the collision impulse.
				var local := hit.source.to_local(hit.impact)
				var velocity := (previous * local - earlier * local) / DT
				var axis := head.global_basis.inverse() * hit.contact_direction
				print("Rear hook normal %.2f tangent %.2f" % [velocity.dot(axis), velocity.slide(axis).length()])
				check(locked and arc > 0., "Missing retreat correction")
				check(velocity.dot(axis) > velocity.slide(axis).length(), "Glancing rear hook")
			if probe:
				check(hit.blocked == block, "Unexpected hook interception")
				tick = i
				point = hit.source.to_local(hit.impact)
				prev = hit.receiver.to_local(hit.impact)
				normal = hit.receiver.global_basis.inverse() * hit.contact_direction
			zones.append(hit.zone)
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
		if probe and not hit.resolved:
			earlier = previous
			var fore := a.get_node("Fore" + a.hand) as RigidBody3D
			previous = head.global_transform.affine_inverse() * fore.global_transform
		await physics_frame
		# Follow the original glove point for 200 ms, counting only
		# ticks with glove contact on the same rigid body.
		if tick >= 0 and i - tick < 24:
			var current := hit.receiver.to_local(hit.source.to_global(point))
			var state := PhysicsServer3D.body_get_direct_state(hit.source.get_rid())
			for j in state.get_contact_count():
				if state.get_contact_collider_object(j) != hit.receiver:
					continue
				var owner := hit.source.shape_find_owner(state.get_contact_local_shape(j))
				if hit.source.shape_owner_get_owner(owner) == hit.source.get_node("Glove"):
					cm += (current - prev).slide(normal).length() * 100.
					touches += 1
					break
			prev = current
			check(not a.can_hit(), "Duplicate hook window")
		if not a.foot_down(a.forward_foot) and not a.foot_down(a.rear_foot):
			air += 1
		if seen == 2 and not a.attacking:
			break
	if profile == 2 and not rear and retreat:
		print("Block %s slide %.2f cm over %d ticks" % [block, cm, touches])
		check(touches > 0 and cm < (8. if block else 10.5), "Excessive hook slide or missing contact")
	print("Contacts ", zones, " air ", air, " ", brain.combo.progress())
	check(not zones.is_empty() and zones[0] == &"Torso", "Missing body shot")
	check(a.upright() and not a.attacking, "Unfinished recovery")
	check(air == 0, "Lost support in hook sequence")
	if rear:
		if profile == 5:
			check(seen == 1 and not brain.combo.active and brain.combo.follow_until > 0., "Forced long hook")
		else:
			check(zones == [&"Torso", &"Head"], "Lead hook did not reach after closing")
	else:
		check(seen == 2 and zones.size() == 2, "Interrupted rear hook")
		if profile == 2 and not block:
			check(zones == [&"Torso", &"Head"], "Rear hook fell below visor")
