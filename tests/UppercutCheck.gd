extends "res://tests/ImpactCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://uppercut-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for profile in [2, 0, 5]:
		for arm in ["L", "R"]:
			for left in [false, true]:
				await strike(profile, arm, left)
	for arm in ["L", "R"]:
		await strike(0, arm, false, 5)
		await strike(5, arm, false, 0)
		await strike(2, arm, false, 2, "block")
		await strike(0, arm, false, 5, "block")
		await strike(2, arm, false, 2, "miss")
	for arm in ["L", "R"]:
		await strike(0, arm, true, 5)
		await strike(0, arm, true, 5, "block")
	ring.free()
	quit(int(failed))


func strike(profile: int, arm: String, left := false, opponent := -1, mode := "open") -> void:
	ring.judge.phase = ring.Phase.READY
	for loadout in ring.loadouts:
		loadout.kit = Roster.preset(profile).kit
	if opponent >= 0:
		ring.loadouts[1].kit = Roster.preset(opponent).kit
	var plan = ring.loadouts[0]
	plan.preset_stances[plan.choice].left = left
	ring.prepare()
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.position.x = -.82 if mode == "miss" else -.46
	b.position.x = -a.position.x
	for i in 75:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	if mode == "block":
		b.guarding = true
		b.high_guard = true
		for i in 30:
			await physics_frame
	var head := b.get_node("Head") as RigidBody3D
	var glove := a.get_node("Fore" + arm + "/Glove") as Node3D
	var hit := Hit.new()
	var y := a.pelvis.position.y
	var low := y
	var peak := y
	var bottom := glove.global_position.y
	# Track one material point of the glove in the struck body frame.
	var rear_high := profile == 0 and opponent == 5 and mode == "open" and arm != a.lead_hand
	var local := Vector3.ZERO
	var axis := Vector3.ZERO
	var prev := Vector3.ZERO
	var cm := 0.
	var touches := 0
	var air := 0
	var tick := -1
	var path: Array[Vector3] = []
	var window_closed := false
	var window_seen := false
	check(a.lead_hand == ("L" if left else "R"), "Wrong stance")
	a.begin_attack(true, false, arm, head, Rig.Punch.UPPERCUT)
	for t in 140:
		var last := glove.global_position
		path.append(last)
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if not a.foot_down(a.forward_foot) and not a.foot_down(a.rear_foot):
			air += 1
		peak = maxf(peak, a.pelvis.position.y)
		if a.can_hit():
			check(not window_closed, "Reopened uppercut window")
			window_seen = true
		elif window_seen:
			window_closed = true
		if hit.resolved:
			if rear_high and t - tick <= 24:
				var point := hit.receiver.to_local(hit.source.to_global(local))
				var state := PhysicsServer3D.body_get_direct_state(hit.source.get_rid())
				for i in state.get_contact_count():
					var owner_id := hit.source.shape_find_owner(state.get_contact_local_shape(i))
					if state.get_contact_collider_object(i) != hit.receiver:
						continue
					if hit.source.shape_owner_get_owner(owner_id) == glove:
						cm += (point - prev).slide(axis).length() * 100.
						touches += 1
						break
				prev = point
			check(not a.can_hit(), "Duplicate uppercut window")
			continue
		low = minf(low, a.pelvis.position.y)
		bottom = minf(bottom, glove.global_position.y)
		if hit.sample(a, b):
			tick = t
			local = hit.source.to_local(hit.impact)
			axis = hit.receiver.global_basis.inverse() * hit.contact_direction
			prev = hit.receiver.to_local(hit.impact)
			# Keep the original contact-tick check for equal heights.
			# Measure the approach separately before the collision impulse.
			var speed := (glove.global_position - last) / DT
			var steps := mini(8, t)
			var approach := (last - path[t - steps]) / (maxi(1, steps) * DT)
			print("Approach ", approach, " opponent ", opponent, " ", mode)
			var turn := a.torso.rotation.y * (1. if arm == "R" else -1.)
			var lift := glove.global_position.y - bottom
			print("%d %s %s t%d speed %s turn %.3f lift %.3f hip %.3f" % [
				profile, arm, hit.zone, tick, speed, turn, lift, a.pelvis.position.y - low])
			check(hit.source == a.get_node("Fore" + arm), "Wrong arm")
			if mode == "block":
				check(hit.blocked and hit.zone in [&"ArmL", &"ArmR"], "Bypassed high guard")
				hit.resolve(a, b)
				continue
			if rear_high:
				check(absf(speed.z) < 3., "Rear uppercut swept across the visor")
			check(hit.receiver == head and not hit.blocked, "Wrong contact")
			if opponent < 0:
				check(speed.y > absf(speed.z) and speed.y > 2.5 and lift > .30, "Missing rising arc")
			else:
				check(approach.y > absf(approach.z) and approach.y > 2.5 and lift > .30, "Flat approach")
			check(turn > .18 and y - low > .025 and a.pelvis.position.y - low > .015, "Missing leg or torso drive")
			hit.resolve(a, b)
	if rear_high:
		check(cm < 5., "Glove dragged across the taller visor")
		print("Visor slide %.2f cm, %d ticks" % [cm, touches])
	print("%d %s air %d drop %.3f peak %.3f" % [profile, arm, air, y - low, peak - y])
	check(a.upright() and not a.attacking, "Incomplete recovery")
	if mode == "miss":
		check(window_closed and tick < 0 and not a.connected, "Out of range contact")
	else:
		check(tick >= 0, "Missing hit")
	check(air == 0 and peak - y < .04, "Uppercut lifted the chassis")
