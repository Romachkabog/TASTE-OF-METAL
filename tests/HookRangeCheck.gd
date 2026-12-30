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
	ring.free()
	quit(int(failed))


func exchange(profile: int, rear: bool, retreat: bool, left := false) -> void:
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
	a.position.x = -.46
	b.position.x = .46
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
	for i in 310:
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
		if a.attacking and not hit.resolved and hit.sample(a, b):
			zones.append(hit.zone)
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
		await physics_frame
		if not a.foot_down(a.forward_foot) and not a.foot_down(a.rear_foot):
			air += 1
		if seen == 2 and not a.attacking:
			break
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
