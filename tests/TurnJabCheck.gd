extends "res://tests/ImpactCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://turn-jab-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for pair in [[2, 2], [0, 5], [5, 0]]:
		for i in 2:
			ring.loadouts[i].kit = Roster.preset(pair[i]).kit
		print("Pair ", pair)
		var reference := await turned(0.)
		for angle in [PI / 2., -PI / 2., PI]:
			var sample := await turned(angle)
			var error := 0.
			check(absi(reference.size() - sample.size()) <= 1, "Contact timing drift")
			for i in mini(reference.size(), sample.size()):
				error = maxf(error, reference[i].distance_to(sample[i]))
			print("Peak difference %.2f mm" % (error * 1000.))
			check(error < .015, "Direction changed the jab path")
	ring.free()
	quit(int(failed))


func turned(angle: float) -> Array[Vector3]:
	ring.judge.phase = ring.Phase.READY
	ring.prepare()
	var axis := Basis(Vector3.UP, angle)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	a.position = axis.x * -.54
	b.position = axis.x * .54
	for bot in ring.bots:
		bot.heading = angle
		for part in bot.bodies:
			part.transform = Transform3D(axis, Vector3.ZERO) * part.transform
	for i in 80:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var head: RigidBody3D = b.get_node("Head")
	var glove: Node3D = a.get_node("ForeR/Glove")
	var hit := Hit.new()
	var path: Array[Vector3] = []
	var planted_ticks := 0
	var hip_start := Vector3.ZERO
	for t in range(-25, 82):
		if t == 0:
			hip_start = a.pelvis.global_position
			a.begin_attack(true, false, "R", head, Rig.Punch.STEP_JAB)
		a.stride = .85 if t >= 0 and t < 34 else 0.
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if t < 0:
			continue
		if hit.sample(a, b):
			hit.resolve(a, b)
			break
		path.append(axis.inverse() * (glove.global_position - head.global_position))
		planted_ticks += int(Rig.Motion.supported(a))
	var advance := axis.x.dot(a.pelvis.global_position - hip_start)
	print("%.0f deg %s %.2f Ns support %d/%d hips %.3f m" % [
		rad_to_deg(angle), hit.zone, hit.contact_impulse, planted_ticks, path.size(), advance
	])
	check(hit.receiver == head and not hit.blocked, "Jab missed visor")
	check(path.size() > 15 and planted_ticks == path.size() and advance > .04, "Missing weight transfer")
	return path
