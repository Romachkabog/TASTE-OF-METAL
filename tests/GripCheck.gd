extends "res://tests/ImpactCheck.gd"


const Tape = preload("res://scripts/MatchTape.gd")
var output: FileAccess
var paths := [0., 0.]


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://grip-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	if args.size():
		output = FileAccess.open(args[0], FileAccess.WRITE)
		if not output:
			quit(2)
			return
	for profile in [2, 0, 4]:
		for action in [Action.KICK, Action.BODY, Action.JAB]:
			for firm in [false, true]:
				await strike_trial(profile, action, firm)
	print("Total slide cm ", paths[0] * 100., " -> ", paths[1] * 100.)
	check(contacts == 18 and paths[1] < paths[0] * .95, "Grip comparison")
	quit(int(failed))


func strike_trial(profile: int, action: int, firm: bool) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(profile, 1.08 if action == Action.KICK else .94)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	ring.rig.firm_contact = firm
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var ai := AI.new(22)
	ai.next_hand = "R"
	if action == Action.BODY:
		a.begin_attack(false, false, "R", b.torso, Rig.Punch.STRAIGHT)
	else:
		ai.strike(a, b, action)
	var hit := Hit.new()
	var limb: RigidBody3D = a.get_node(("Foot" if a.kicking else "Fore") + a.hand)
	var last := {}
	var earlier := {}
	for tick in 115:
		for body in [b.torso, b.pelvis, b.get_node("Head"), b.get_node("ForeL"), b.get_node("ForeR")]:
			earlier[body] = last.get(body, Transform3D.IDENTITY)
			last[body] = body.global_transform.affine_inverse() * limb.global_transform
		if a.attacking:
			ai.decide(a, b, DT)
		await physics_frame
		if not hit.sample(a, b):
			continue
		var target := hit.receiver
		if not last.has(target):
			check(false, "Unexpected receiver " + str(target))
			return
		var point := limb.to_local(hit.impact)
		var velocity: Vector3 = (last[target] * point - earlier[target] * point) / DT
		var normal := target.global_basis.inverse() * hit.contact_direction.normalized()
		check(limb == hit.source and tick > 0, "Invalid approach")
		if output and action == Action.BODY and profile == 2:
			record_pose(a, b)
		var path := await measure(hit, a, b)
		paths[int(firm)] += path
		print("%d %s %s %s normal %.2f tangent %.2f slide %.3f J %.2f" % [
			profile, AI.Program.ACTIONS[action], firm, target.name, velocity.dot(normal),
			velocity.slide(normal).length(), path * 100., hit.impulse])
		return
	check(false, "Miss %d %d" % [profile, action])


func record_pose(a: Rig, b: Rig) -> void:
	for i in 8:
		await physics_frame
	var frame := []
	for actor in [a, b]:
		for id in Tape.PARTS:
			frame.append(actor.get_node(id).global_transform)
	output.store_var([a.kit.data(), [frame], [ring.ring_physics.snapshot()], null])
	output.flush()
