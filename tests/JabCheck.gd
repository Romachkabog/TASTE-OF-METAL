extends SceneTree

const Controller = preload("res://scripts/StepJabRig.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const MODES = ["miss", "block", "head", "counter"]
var ring
var failed := false
var file: FileAccess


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
	var guard := probe.rotation_goal("ArmR")
	var bones := probe.skeleton
	check(bones.get_bone_count() == 13, "Missing rigid links")
	for part in Tape.PARTS:
		check(bones.find_bone(part) >= 0, "Missing " + part)
	var length := bones.get_bone_rest(bones.find_bone("ForeR")).origin.length()
	check(absf(length - Controller.B.UPPER_ARM) < .0001, "GLB scale")
	probe.sample_clip(.30)
	var shoulder := probe.rotation_goal("ArmR").get_euler()
	check(shoulder.distance_to(Vector3(-.07, -.09, 2.13)) < .001, "Shoulder axes")
	check(absf(probe.rotation_goal("ForeR").get_euler().z - .075) < .001, "Elbow axis")
	probe.sample_clip(.70)
	check(probe.rotation_goal("ArmR").is_equal_approx(guard), "Clip return")
	check(absf(bones.get_bone_pose_position(bones.find_bone("Pelvis")).x - .35) < .001,
		"Root displacement")
	probe.free()


func run() -> void:
	check(Engine.physics_ticks_per_second == 120, "Requires 120 Hz")
	var args := OS.get_cmdline_user_args()
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.get_node("RobotRig").set_script(Controller)
	ring.save_path = "user://jab-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	for profile in [2, 0, 4]:
		for mode in MODES:
			var cost := await trial(profile, mode, true)
			var original := await trial(profile, mode, false)
			check(is_equal_approx(cost, original), "Unexpected clip energy cost")
	# The separate probe creates physics bodies. Keep it out of the comparison world until capture ends.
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
	a.interrupted = false
	var gap := .88 if mode == "block" and profile == 2 else 1.08
	var flank := 0.
	if mode == "counter":
		gap = .4 if profile == 2 else .29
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
	var guard_distance := head.global_position.distance_to(glove.global_position)
	var deepest := 0.
	var shoulder := false
	for t in range(-22, 152):
		if t == 0:
			a.begin_attack(true, false, "R", b.get_node("Head"), a.Punch.STEP_JAB)
		a.stride = .85 if t >= 0 and t < 34 else 0.
		b.stride = -.99 if mode == "miss" and t < 48 else 0.
		b.guarding = mode == "block"
		if mode == "counter" and t == -6:
			b.begin_attack(true, false, "R", a.get_node("ArmR"))
		await physics_frame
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
				a.receive_contact(hit)
				shoulder = a.interrupted
		if file:
			var frame := []
			for bot in [a, b]:
				for id in Tape.PARTS:
					frame.append(bot.get_node(id).global_transform)
			frames.append(frame)
	var label := "%d %s %s" % [profile, mode, "clip" if enabled else "old"]
	print(label, " ", events, " cost ", deepest, " interrupted ", a.interrupted)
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
		"block":
			check(events.size() == 1 and events[0][3] and str(events[0][2]).begins_with("Fore"), label)
			if profile == 2:
				check(events.size() == 1 and events[0][5] == "body", "Expected forearm contact")
		"head":
			check(events.size() == 1 and events[0][2] == &"Head" and not events[0][3], label)
		"counter":
			check(shoulder and a.interrupted and events.size() == 1, label)
	return deepest
