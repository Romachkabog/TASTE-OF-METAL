extends SceneTree

const Controller = preload("res://scripts/StepJabRig.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const MODES = ["miss", "block", "head", "counter"]
var ring
var failed := false
var file: FileAccess
var layered := false
var counter_tick := -6


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func check_clip() -> void:
	var probe := Controller.new()
	root.add_child(probe)
	probe.sample_clip(0.)
	var guard := probe.pose.rotations[&"ArmR"]
	var bones := probe.pose.skeleton
	check(bones.get_bone_count() == 13, "Missing rigid links")
	for part in Tape.PARTS:
		check(bones.find_bone(part) >= 0, "Missing " + part)
	var length := bones.get_bone_rest(bones.find_bone("ForeR")).origin.length()
	check(absf(length - Controller.B.UPPER_ARM) < .0001, "GLB scale")
	probe.sample_clip(.30)
	var shoulder := probe.pose.rotations[&"ArmR"].get_euler()
	check(shoulder.distance_to(Vector3(-.07, -.09, 2.13)) < .001, "Shoulder axes")
	check(absf(probe.pose.rotations[&"ForeR"].get_euler().z - .075) < .001, "Elbow axis")
	probe.sample_clip(.70)
	check(probe.pose.rotations[&"ArmR"].is_equal_approx(guard), "Clip return")
	check(absf(bones.get_bone_pose_position(bones.find_bone("Pelvis")).x - .35) < .001,
		"Root displacement")
	probe.free()


func run() -> void:
	check(Engine.physics_ticks_per_second == 120, "Requires 120 Hz")
	var args := OS.get_cmdline_user_args()
	layered = args.has("--posture")
	if layered:
		args.remove_at(args.find("--posture"))
	var support := args.has("--support")
	if support:
		args.remove_at(args.find("--support"))
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.get_node("RobotRig").set_script(preload("res://scripts/SupportRig.gd") if support else Controller)
	ring.save_path = "user://jab-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	if layered:
		for profile in [2, 0, 4]:
			for mode in MODES:
				await trial(profile, mode, true)
		file = null
		for start in [-16, -2, 2]:
			counter_tick = start
			await trial(2, "counter", true)
		quit(int(failed))
		return
	for profile in [2, 0, 4]:
		for mode in MODES:
			var cost := await trial(profile, mode, true)
			var original := await trial(profile, mode, false)
			check(is_equal_approx(cost, original), "Unexpected clip energy cost")
	# The separate probe creates physics bodies. Keep it out of the comparison world until capture ends.
	file = null
	# Keep the original flank angle as a glove interception regression.
	await trial(4, "intercept", true)
	check_clip()
	quit(int(failed))


func trial(profile: int, mode: String, enabled: bool) -> float:
	var kit := Controller.Kit.new()
	kit.models[kit.CORE] = profile
	kit.models[kit.ARM_R] = 4 - profile
	kit.models[kit.FIST_R] = 4 - profile
	ring.loadouts[0].kit = kit
	ring.prepare()
	var a: Controller = ring.rig
	var b = ring.rival
	a.clip_enabled = enabled
	check(not a.interrupted and a.posture.current == Vector2.ZERO, "Stale action after reset")
	var gap := .88 if mode == "block" and profile == 2 else 1.08
	var flank := 0.
	if mode in ["counter", "intercept"]:
		gap = .4 if profile == 2 else .29
		if profile == 4 and mode == "counter":
			gap = .08
		flank = .95 if profile == 2 else 1.05
	a.position.x = -gap / 2
	b.position = Vector3(gap / 2, 0, flank)
	b.rotation.y = PI - atan2(flank, gap)
	for tick in (130 if mode == "miss" else 70):
		b.stride = -.99 if mode == "miss" and tick > 30 else 0.
		await physics_frame
	var events := []
	var frames := []
	var peak := 0.
	var start_charge := a.stamina
	var glove: CollisionShape3D = a.get_node("ForeR/Glove")
	var head: RigidBody3D = a.get_node("Head")
	var path := PackedVector3Array()
	var guard_distance := head.global_position.distance_to(glove.global_position)
	var deepest := 0.
	var shoulder := false
	var overlap := false
	var phase := -1.
	for t in range(-22, 152):
		if layered and t == -22:
			a.posture.request = Vector2(.06, .035)
		if layered and t == 70:
			a.posture.request = Vector2.ZERO
		if t == 0:
			a.begin_attack(true, false, "R", b.get_node("Head"), a.Punch.STEP_JAB)
		a.stride = .85 if t >= 0 and t < 34 else 0.
		b.stride = -.99 if mode == "miss" and t < 48 else 0.
		b.guarding = mode == "block"
		if mode in ["counter", "intercept"] and t == counter_tick:
			b.begin_attack(true, false, "R", a.get_node("ArmR"))
		await physics_frame
		if layered and a.blend > 0. and a.posture.current.length() > 0. and a.mixer.count == 3:
			overlap = true
		if t >= 0:
			path.append(glove.global_position)
		peak = maxf(peak, a.blend)
		deepest = maxf(deepest, start_charge - a.stamina)
		var contacts := []
		for who in [a, b]:
			var other = b if who == a else a
			var hit := Hit.new()
			if who.can_hit() and hit.sample(who, other):
				var body := hit.receiver
				var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.receiver_shape))
				var surface := "body" if str(shape.name).begins_with("@") else str(shape.name)
				events.append([t, who == a, body.name, hit.blocked,
					snappedf(hit.contact_impulse, .01), surface])
				contacts.append([hit, who, other])
		for contact in contacts:
			var hit: Hit = contact[0]
			hit.resolve(contact[1], contact[2])
			contact[2].dynamics.absorb(contact[2], hit)
			if contact[2] == a:
				phase = a.pose.time
				a.receive_contact(hit)
				shoulder = a.interrupted
		if layered and a.interrupted:
			check(a.mixer.count == 0 and a.ik_weight == 0. and a.travel == 0. and not a.can_hit(), "Stale goals")
		if file:
			var frame := []
			for bot in [a, b]:
				for id in Tape.PARTS:
					frame.append(bot.get_node(id).global_transform)
			frames.append(frame)
	var label := "%d %s %s" % [profile, mode, "clip" if enabled else "old"]
	print(label, " ", events, " cost ", deepest, " interrupted ", a.interrupted)
	if layered:
		check(overlap, label + " missing posture")
		check(a.mixer.count == 0 and a.posture.current == Vector2.ZERO, label + " residual pose")
		if mode == "counter":
			print("counter start ", counter_tick, " phase ", phase)
	if file:
		file.store_var([kit.data(), mode, enabled, events, frames])
	check(a.upright() and not a.attacking and a.blend == 0., label + " recovery")
	check(peak > .7 if enabled else peak == 0., label + " clip influence")
	if not enabled:
		return deepest
	var returned := head.global_position.distance_to(glove.global_position)
	check(absf(returned - guard_distance) < .08, label + " glove return")
	match mode:
		"miss":
			check(events.is_empty(), label + " retreat")
			# Scan the entire miss, including the braking and retraction phases.
			var lateral := 0.
			var vertical := 0.
			for i in range(10, path.size()):
				var delta := path[i] - path[i - 10]
				lateral = maxf(lateral, absf(delta.z))
				vertical = maxf(vertical, absf(delta.y))
			print(label, " max |dz|, |dy| over 10 ticks ", Vector2(lateral, vertical))
			check(lateral < .35 and vertical < .32, label + " uncontrolled swing")
			if profile == 2:
				print("Miss 30–40 ", path[40] - path[30])
				check(absf(path[40].z - path[30].z) < .12, "Drift on extension")
		"block":
			check(events.size() == 1 and events[0][3] and str(events[0][2]).begins_with("Fore"), label)
			if profile == 2:
				check(events.size() == 1 and events[0][5] == "body", "Expected forearm contact")
		"head":
			if profile == 2 and events.size() == 1:
				var tick: int = events[0][0]
				var distance := 0.
				for i in range(1, tick + 1):
					distance += path[i - 1].distance_to(path[i])
				var direct := path[0].distance_to(path[tick])
				print("Head path ", Vector2(distance, direct))
				check(distance < direct * 1.2, "Excess travel before impact")
			check(events.size() == 1 and events[0][2] == &"Head" and not events[0][3], label)
		"intercept":
			check(events.size() == 1 and not events[0][1] and events[0][5] == "Glove"
					and not a.interrupted, label)
		"counter":
			if layered and counter_tick == 2:
				check(not a.interrupted and not events.is_empty() and events[0][5] == "Glove", label)
			else:
				check(shoulder and a.interrupted and events.size() == 1, label)
				if layered and profile == 2:
					if counter_tick == -16:
						check(phase > 0. and phase < .125, "Wind-up interruption")
					elif counter_tick == -2:
						check(phase > .20 and phase < .30, "Extension interruption")
	return deepest
