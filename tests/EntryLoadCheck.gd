extends "res://tests/WalkCheck.gd"

const DT := 1. / 120.


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://entry-load-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	baseline = args.has("--baseline")
	args.erase("--baseline")
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	for load_case in ["fresh", "tired", "worn", "light", "heavy"]:
		await exercise(load_case, true)
		await exercise(load_case, false)
	await exercise("miss", false)
	quit(int(failed))


func exercise(load_case: String, back: bool) -> void:
	var kit := Actor.Kit.new()
	kit.models.fill(2)
	if load_case in ["light", "heavy"]:
		kit.models[Actor.Kit.FIST_R] = 0 if load_case == "light" else 5
	ring.loadouts[0].kit = kit
	ring.loadouts[1].kit = Actor.Kit.new()
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	ring.rig.hook_entry = not baseline
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	a.position.x = -.20 if back else -1.24
	b.position.x = .76
	for i in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	a.live = true
	b.live = true
	a.wear_rng.seed = 22
	if load_case == "tired":
		a.stamina = 32.
		a.regen_delay = 4.
	if load_case == "worn":
		a.hp.ArmR = roundi(a.capacity.ArmR * .40)
	var start := a.pelvis.global_position.x
	var launch := -1
	var jump := 0.
	var peak := 0.
	var window := false
	var hit := -1
	var old := {}
	var frames := []
	var rails := []
	var speed := 0.
	var glove: Node3D = a.get_node("ForeR/Glove")
	var previous := glove.global_position
	var gap := 1.75 if load_case == "miss" else 1.12
	if back:
		check(a.motion.start(a, Actor.Motion.BACK), "Backstep refused")
		launch = 0
	for t in 290:
		if launch < 0 and b.pelvis.global_position.x - a.pelvis.global_position.x <= gap:
			launch = t
			old = a.targets.duplicate()
			a.running = false
			a.stride = 0.
			a.begin_attack(true, false, "R", b.get_node("Head"), Actor.Punch.HOOK)
			check(a.attacking, "Hook refused")
		if launch < 0:
			a.running = true
			a.stride = 1.48
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if file and load_case == "worn" and not back and t >= 66 and t < 222 and t % 3 == 0:
			var frame := []
			for actor in [a, b]:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
		if back:
			peak = maxf(peak, start - a.pelvis.global_position.x)
		elif launch >= 0:
			if t - launch < 15:
				speed = maxf(speed, previous.distance_to(glove.global_position) / DT)
			for id in ["ArmR", "ForeR", "ArmL", "ForeL", "Torso"]:
				var change: float = absf(a.targets[id] - old[id])
				if launch == t:
					jump = maxf(jump, change)
				if t - launch < 15:
					peak = maxf(peak, change)
				old[id] = a.targets[id]
			window = window or a.can_hit()
			ring.resolve_impacts()
			if hit < 0 and ring.landed[0]:
				hit = t - launch
		previous = glove.global_position
		if launch >= 0 and t - launch >= 145:
			break
	if frames:
		file.store_var([kit.data(), frames, rails, null, b.kit.data()])
		file.flush()
	check(a.upright() and a.planted() and not a.motion.active, "Lost support " + load_case)
	if back:
		print("%s retreat %.3f m" % [load_case, peak])
		check(peak > .40 and peak < .90 and a.motion.released, "Retreat " + load_case)
		return
	print("%s launch %d jump %.3f peak %.3f glove %.2f hit %d %s" % [
		load_case, launch, jump, peak, speed, hit, ring.zone if hit >= 0 else "-"])
	check(launch > 0 and window and not a.attacking and ring.rig.entry_weight == 0., "Hook " + load_case)
	if not baseline:
		check(jump < .06 and peak < .32, "Abrupt transition " + load_case)
	if load_case == "miss":
		check(hit < 0 and ring.landed[0] == 0, "Hit beyond reach")
	else:
		check(hit >= 0 and ring.landed[0] == 1, "Missing or duplicate contact " + load_case)
