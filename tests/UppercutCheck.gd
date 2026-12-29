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
	ring.free()
	quit(int(failed))


func strike(profile: int, arm: String, left := false) -> void:
	ring.judge.phase = ring.Phase.READY
	for loadout in ring.loadouts:
		loadout.kit = Roster.preset(profile).kit
	var plan = ring.loadouts[0]
	plan.preset_stances[plan.choice].left = left
	ring.prepare()
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.position.x = -.46
	b.position.x = .46
	for i in 75:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var head := b.get_node("Head") as RigidBody3D
	var glove := a.get_node("Fore" + arm + "/Glove") as Node3D
	var hit := Hit.new()
	var y := a.pelvis.position.y
	var low := y
	var peak := y
	var bottom := glove.global_position.y
	var air := 0
	var tick := -1
	check(a.lead_hand == ("L" if left else "R"), "Wrong stance")
	a.begin_attack(true, false, arm, head, Rig.Punch.UPPERCUT)
	for t in 140:
		var last := glove.global_position
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if not a.foot_down(a.forward_foot) and not a.foot_down(a.rear_foot):
			air += 1
		peak = maxf(peak, a.pelvis.position.y)
		if hit.resolved:
			continue
		low = minf(low, a.pelvis.position.y)
		bottom = minf(bottom, glove.global_position.y)
		if hit.sample(a, b):
			tick = t
			var speed := (glove.global_position - last) / DT
			var turn := a.torso.rotation.y * (1. if arm == "R" else -1.)
			var lift := glove.global_position.y - bottom
			print("%d %s %s t%d speed %s turn %.3f lift %.3f hip %.3f" % [
				profile, arm, hit.zone, tick, speed, turn, lift, a.pelvis.position.y - low])
			check(hit.receiver == head and hit.source == a.get_node("Fore" + arm), "Wrong contact")
			check(speed.y > absf(speed.z) and speed.y > 2.5 and lift > .30, "Missing rising arc")
			check(turn > .18 and y - low > .025 and a.pelvis.position.y - low > .015, "Missing leg or torso drive")
			hit.resolve(a, b)
	print("%d %s air %d drop %.3f peak %.3f" % [profile, arm, air, y - low, peak - y])
	check(tick >= 0 and a.upright() and not a.attacking, "Missing hit or recovery")
	check(air == 0 and peak - y < .04, "Uppercut lifted the chassis")
