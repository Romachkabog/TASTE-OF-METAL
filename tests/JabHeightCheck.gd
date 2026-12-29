extends "res://tests/ImpactCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")
const Tall = preload("res://scripts/HeightRig.gd")
const Tape = preload("res://scripts/MatchTape.gd")
var output: FileAccess
var baseline := false
var heads := 0
var tangent := 0.
var normal_speed := 0.
var head_slide := 0.


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://jab-height-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	baseline = args.has("--baseline")
	args.erase("--baseline")
	if args.size():
		output = FileAccess.open(args[0], FileAccess.WRITE)
		if not output:
			quit(2)
			return
	for pair in [[2, 2], [0, 5], [5, 0], [2, 5], [2, 0], [0, 2], [5, 2], [3, 4], [4, 3]]:
		await jab(pair[0], pair[1], "head")
	for mode in ["block", "miss"]:
		await jab(0, 5, mode)
		await jab(5, 0, mode)
	print("Heads %d, mean normal %.2f tangent %.2f slide %.2f cm" % [
		heads, normal_speed / maxi(heads, 1), tangent / maxi(heads, 1), head_slide * 100. / maxi(heads, 1)])
	if not baseline:
		check(heads == 9 and tangent < normal_speed and head_slide < 1., "Jab alignment")
	quit(int(failed))


func jab(profile: int, opponent: int, mode: String) -> void:
	ring.loadouts[0].kit = Roster.preset(profile).kit
	ring.loadouts[1].kit = Roster.preset(opponent).kit
	ring.judge.phase = ring.Phase.READY
	ring.prepare()
	var a: Tall = ring.rig
	var b: Tall = ring.rival
	a.height_jab = not baseline
	var gap := 1.65 if mode == "miss" else 1.08
	a.position.x = -gap * .5
	b.position.x = gap * .5
	for i in 80:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var head: RigidBody3D = b.get_node("Head")
	var glove: Node3D = a.get_node("ForeR/Glove")
	var limb: RigidBody3D = a.get_node("ForeR")
	var hit := Hit.new()
	var last := {}
	var earlier := {}
	var label := "%d>%d %s" % [profile, opponent, mode]
	var frames := []
	var rails := []
	var record := output != null and profile == 0 and opponent == 5 and mode == "head"
	for t in range(-25, 148):
		b.guarding = mode == "block"
		b.high_guard = true
		if t == 0:
			a.begin_attack(true, false, "R", head, Rig.Punch.STEP_JAB)
		a.stride = .85 if t >= 0 and t < 34 else 0.
		for body in b.bodies:
			earlier[body] = last.get(body, Transform3D.IDENTITY)
			last[body] = body.global_transform.affine_inverse() * limb.global_transform
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if record and t >= -12 and t % 3 == 0:
			capture_pose(frames, rails)
		if not hit.sample(a, b):
			continue
		var target := hit.receiver
		var point := limb.to_local(hit.impact)
		var velocity: Vector3 = (last[target] * point - earlier[target] * point) / DT
		var normal := target.global_basis.inverse() * hit.contact_direction.normalized()
		if record:
			finish_capture(a, b, frames, rails, t)
		check(hit.source == limb and t > 0 and mode != "miss", "Unexpected contact " + label)
		if mode == "block":
			check(hit.blocked, "Guard bypassed " + label)
			if not baseline:
				check(hit.impulse < 80., "Excessive guard impulse " + label)
		elif not baseline:
			check(target == head and not hit.blocked, "Wrong zone " + label)
		var offset := glove.global_position - head.global_position
		var path := await measure(hit, a, b)
		if mode == "head" and target == head:
			heads += 1
			tangent += velocity.slide(normal).length()
			normal_speed += velocity.dot(normal)
			head_slide += path
			if not baseline:
				check(velocity.dot(normal) > velocity.slide(normal).length(), "Glancing jab " + label)
				check(path < .14, "Glove slide " + label)
		print("%s %s t%d y%.2f z%.2f normal %.2f tang %.2f slide %.2f J %.2f" % [
			label, target.name, t, offset.y, offset.z, velocity.dot(normal),
			velocity.slide(normal).length(), path * 100., hit.impulse])
		if not baseline or record:
			for i in 100:
				await physics_frame
			check(not a.attacking and a.upright(), "Recovery " + label)
		return
	print(label, " miss")
	check(mode == "miss" and not a.attacking and a.upright(), "Missing strike " + label)


func capture_pose(frames: Array, rails: Array) -> void:
	var frame := []
	for actor in ring.bots:
		for id in Tape.PARTS:
			frame.append(actor.get_node(id).global_transform)
	frames.append(frame)
	rails.append(ring.ring_physics.snapshot())


func finish_capture(a: Rig, b: Rig, frames: Array, rails: Array, tick: int) -> void:
	for t in range(tick + 1, 108):
		await physics_frame
		if t % 3 == 0:
			capture_pose(frames, rails)
	output.store_var([a.kit.data(), frames, rails, null, b.kit.data()])
	output.flush()
