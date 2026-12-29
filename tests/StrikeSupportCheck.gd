extends "res://tests/ImpactCheck.gd"

const P = Rig.Punch


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://strike-support-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for kind in [P.HOOK, P.OVERHAND]:
		for profile in [2, 0, 5]:
			for arm in ["L", "R"]:
				await strike(kind, profile, arm)
	for kind in [P.STRAIGHT, P.OVERHAND, P.HOOK, P.UPPERCUT]:
		for drift in [-1., 1.]:
			await strike(kind, 2, "L", drift)
	ring.free()
	quit(int(failed))


func strike(kind: int, profile: int, arm: String, drift := 0.) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(profile, 1.03)
	ring.judge.phase = ring.Phase.FIGHT
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.live = true
	b.live = true
	if drift != 0.:
		b.sidestep = drift
		for i in 46:
			await physics_frame
	var high := kind != P.HOOK
	var mark: RigidBody3D = b.get_node("Head") if high else b.torso
	var hit := Hit.new()
	var y := a.pelvis.position.y
	var rise := 0.
	var air := 0
	var longest := 0
	var locked := false
	var aim := Vector3.ZERO
	var error := 0.
	a.begin_attack(high, false, arm, mark, kind)
	for t in 145:
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if a.attacking and not hit.resolved:
			if locked:
				check(aim.is_equal_approx(a.punch_point), "Retargeted after commitment")
			elif (a.strike_time >= .10 if high else a.extension >= .48):
				locked = true
				aim = a.punch_point
			error = absf(a.to_local(mark.global_position).z - aim.z)
		rise = maxf(rise, a.pelvis.position.y - y)
		air = 0 if a.foot_down(a.forward_foot) or a.foot_down(a.rear_foot) else air + 1
		longest = maxi(longest, air)
		if not hit.resolved and hit.sample(a, b):
			hit.resolve(a, b)
	print("%d %s %d drift %.0f %s air %d rise %.3f lateral %.3f" % [
		profile, arm, kind, drift, hit.zone, longest, rise, error])
	check(locked and not a.attacking and a.upright(), "Incomplete stroke")
	if drift == 0.:
		check(hit.resolved and hit.source == a.get_node("Fore" + arm), "Missing glove contact")
		if high:
			check(hit.receiver == mark, "Overhand missed the visor")
		check(longest <= 2 and rise < .05, "Grounded strike lifted the chassis")
	else:
		check(error < .10, "Lateral tracking error")
		if kind == P.UPPERCUT:
			check(longest == 0 and rise < .05, "Uppercut against a moving target lifted the chassis")
