extends "res://tests/ImpactCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://ribs-%d.json" % Time.get_ticks_usec()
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


func strike(profile: int, arm: String, left: bool) -> void:
	ring.judge.phase = ring.Phase.READY
	for loadout in ring.loadouts:
		loadout.kit = Roster.preset(profile).kit
	var plan = ring.loadouts[0]
	plan.preset_stances[plan.choice].left = left
	ring.prepare()
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.position.x = -.46
	b.position.x = -a.position.x
	for i in 75:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var glove := a.get_node("Fore" + arm + "/Glove") as Node3D
	var hit := Hit.new()
	var air := 0
	var path: Array[Vector3] = []
	a.begin_attack(false, false, arm, b.torso, Rig.Punch.UPPERCUT)
	a.link_intent = true
	var second := false
	var report := "%d %s %s" % [profile, arm, "lead" if arm == a.lead_hand else "rear"]
	for t in 260:
		if not second:
			path.append(glove.global_position)
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if not a.foot_down(a.forward_foot) and not a.foot_down(a.rear_foot):
			air += 1
		if not hit.resolved and hit.sample(a, b):
			report += " %d %s" % [t, hit.zone]
			if not second:
				# Average the last 50 ms before Jolt applies the contact impulse.
				var speed := (path[t] - path[maxi(0, t - 6)]) / (DT * 6.)
				report += " approach %s" % speed
				check(hit.receiver == b.torso and not hit.blocked, "Missed ribs")
				check(speed.x > 1.65 * absf(speed.z) and speed.y > .35, "Glancing or flat approach")
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
		if not a.attacking:
			if second:
				break
			check(air == 0 and a.upright(), "Lost support during body uppercut")
			check(hit.resolved and a.dynamics.link > .9, "No preparation for hook")
			report += " link %.2f t%d" % [a.dynamics.link, t]
			second = true
			arm = "R" if arm == "L" else "L"
			hit = Hit.new()
			a.begin_attack(true, false, arm, b.get_node("Head"), Rig.Punch.HOOK)
			check(a.attacking and a.hand == arm, "Hook did not start")
	print(report, " air ", air)
	check(air == 0, "Lost support during hook recovery")
	# The defender may recoil out of lead hook range after a rear uppercut.
	if arm != a.lead_hand:
		check(hit.resolved and hit.zone == &"Head", "Lost rear hook")
	elif not hit.resolved:
		check(a.outcome == Rig.Outcome.MISSED, "Unregistered lead hook miss")
	check(second and not a.attacking and a.upright(), "Unfinished exchange")
