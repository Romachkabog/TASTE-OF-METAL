extends "res://tests/ImpactCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")

var rear_hook := OS.get_cmdline_user_args().has("--rear-hook")
var hook := rear_hook or OS.get_cmdline_user_args().has("--hook")
var front_body := not hook and OS.get_cmdline_user_args().has("--lead-body")
var leading := front_body or (hook and not rear_hook)


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://cross-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	var high := hook or not (front_body or OS.get_cmdline_user_args().has("--body"))
	for pair in [[2, 2], [0, 0], [5, 5], [0, 5], [5, 0]]:
		for side in ["L", "R"]:
			await strike(pair, side, high)
	for mode in ["block", "miss", "step"]:
		for side in ["L", "R"]:
			await strike([2, 2], side, high, mode)
	if high and not hook:
		for pair in [[0, 5], [5, 0]]:
			for side in ["L", "R"]:
				for drift in [-1., 1.]:
					await strike(pair, side, true, "flank", drift)
	ring.free()
	quit(int(failed))


func strike(pair: Array, side: String, high: bool, mode := "open", drift := 0.) -> void:
	ring.judge.phase = ring.Phase.READY
	for i in 2:
		var profile = ring.loadouts[i]
		profile.kit = Roster.preset(pair[i]).kit
		if i == 0:
			profile.preset_stances[profile.choice].left = side == ("L" if leading else "R")
	ring.prepare()
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	var gap := 1.65 if mode == "miss" else (.92 if hook else 1.02)
	a.position.x = -gap * .5
	b.position.x = gap * .5
	for i in 75:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	check((a.lead_hand == side) == leading, "Wrong stance")
	var mark: RigidBody3D = b.get_node("Head") if high else b.torso
	var limb: RigidBody3D = a.get_node("Fore" + side)
	var upper: RigidBody3D = a.get_node("Arm" + side)
	var shoulder := Vector3.UP * Rig.B.UPPER_ARM * .5
	var origin := 0.
	var hit := Hit.new()
	var last := {}
	var earlier := {}
	var start := Vector3.ZERO
	var elbow := 0.
	var turn := 0.
	var supported := false
	var locked := false
	var aim := Vector3.ZERO
	for t in range(-25, 115):
		a.stride = .80 if mode == "step" and t < 0 else 0.
		if drift != 0.:
			b.sidestep = drift
		b.guarding = mode == "block"
		b.high_guard = high
		if t == 0:
			start = a.pelvis.position
			origin = upper.to_global(shoulder).x
			a.begin_attack(high, false, side, mark, Rig.Punch.HOOK if hook else Rig.Punch.STRAIGHT)
		for body in b.bodies:
			earlier[body] = last.get(body, Transform3D.IDENTITY)
			last[body] = body.global_transform.affine_inverse() * limb.global_transform
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if t < 0:
			continue
		if (drift != 0. and a.strike_time > .10) or (front_body and a.extension >= .48):
			if locked:
				check(aim == a.punch_point, "Cross tracked a late sidestep")
			else:
				aim = a.punch_point
				locked = true
		supported = supported or Rig.Motion.supported(a)
		var joint := limb.to_global(Vector3.UP * Rig.B.LOWER_ARM * .5)
		elbow = maxf(elbow, absf(a.pelvis.to_local(joint).z))
		turn = maxf(turn, a.torso.rotation.y * (1. if side == "R" else -1.))
		if not hit.sample(a, b):
			continue
		var point := limb.to_local(hit.impact)
		var velocity: Vector3 = (last[hit.receiver] * point - earlier[hit.receiver] * point) / DT
		var axis := hit.receiver.global_basis.inverse() * hit.contact_direction
		var advance := a.pelvis.position.x - start.x
		var shoulder_drive := upper.to_global(shoulder).x - origin
		var planted := a.foot_down(a.forward_foot) or a.foot_down(a.rear_foot)
		if drift != 0.:
			var offset := absf((mark.global_position - a.to_global(aim)).dot(a.global_basis.z))
			print("Step %d, lateral aim error %.2f cm" % [drift, offset * 100.])
			check(locked and absf(b.chassis_velocity().z) > .20, "Missing sidestep or aim lock")
			# The defender faces -X. Only a step away from the striking
			# shoulder needs extra lead. Check sliding on both paths.
			var away := drift < 0. if side == "L" else drift > 0.
			check(offset < (.11 if away else .14), "Cross trails moving head")
			if pair == [5, 0] and not away:
				check(velocity.slide(axis).length() < .80 * velocity.dot(axis),
						"Descending cross swept sideways into the visor")
		var path := await measure(hit, a, b)
		print("%d%d %s %s t%d %s normal %.2f tang %.2f slide %.2f elbow %.2f hip %.3f turn %.2f" % [
			pair[0], pair[1], side, mode, t, hit.receiver.name, velocity.dot(axis),
			velocity.slide(axis).length(), path * 100., elbow, advance, turn])
		check(mode != "miss" and hit.source == limb, "Out of range or wrong hand")
		if mode == "block":
			check(hit.blocked and hit.zone in [&"ArmL", &"ArmR"], "Bypassed guard")
		elif hook:
			check(supported and elbow > a.kit.shoulder_span() + .15, "Missing hook arc")
			if pair == [0, 5]:
				check(hit.zone in [&"ArmL", &"ArmR"], "Unexpected interception")
			elif rear_hook and mode == "step":
				# At this gap the step puts the opposing arm inside the rear arc.
				check(hit.receiver.name == ("ArmR" if side == "L" else "ForeL"), "Missed close interception")
				check(velocity.dot(axis) > velocity.slide(axis).length(), "Glancing arm contact")
				check(path < .10, "Sliding along the arm")
			else:
				check(hit.receiver == mark and not hit.blocked, "Wrong hook target")
				check(velocity.dot(axis) > velocity.slide(axis).length(), "Glancing hook")
				check(path < .15, "Excessive hook sliding")
		else:
			check(hit.receiver == mark and not hit.blocked, "Wrong target")
			check(velocity.dot(axis) > velocity.slide(axis).length(), "Glancing cross")
			var limit := .07 if drift != 0. else .20
			if high and pair == [5, 5]:
				limit = .085
			elif front_body and mode == "open":
				limit = .10
			elif not high and mode == "step":
				limit = .065
			check(path < limit, "Excessive sliding %s %s %s" % [pair, side, mode])
			if front_body:
				# A short lead punch can turn in place. Measure the shoulder
				# at the actual contact, before the rear hip follows it.
				check(locked and planted and shoulder_drive > .06 and turn > .20,
						"Missing lead shoulder drive or support")
			else:
				check(supported and advance > .03 and turn > .20, "Missing weight transfer")
			check(elbow < a.kit.shoulder_span() + .12, "Wide elbow")
		# measure() already followed the first 12 ticks of contact.
		for i in 115:
			await physics_frame
			if hook and pair == [2, 2] and mode == "open" and i <= 25:
				check(a.foot_down(a.forward_foot) or a.foot_down(a.rear_foot), "Hook lifted both feet on return")
				if i == 19:
					var visor := a.get_node("Head") as Node3D
					for arm in ["L", "R"]:
						var fist := a.get_node("Fore" + arm + "/Glove") as Node3D
						var gap_y := visor.global_position.y - fist.global_position.y
						check(absf(gap_y) < .14, "Hook left glove away from visor " + arm)
			if i == 7 and high and not hook and pair == [2, 2] and mode == "open":
				var glove := limb.get_node("Glove") as Node3D
				var head := a.get_node("Head") as Node3D
				var offset := a.pelvis.global_basis.inverse() * (glove.global_position - head.global_position)
				check(offset.y > -.14 and offset.x < .48, "Cross did not fold into high guard")
		check(a.upright() and not a.attacking and a.ik_weight == 0., "Incomplete recovery")
		return
	print(pair, side, " miss")
	check(mode == "miss" and not a.connected, "Missing contact")
	for i in 55:
		await physics_frame
	check(a.upright() and not a.attacking, "Failed to recover after miss")
