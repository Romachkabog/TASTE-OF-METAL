extends SceneTree

const Walk = preload("res://scripts/CornerWalk.gd")
const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")
const Tape = preload("res://scripts/MatchTape.gd")
var ring
var frames := []
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func route(profile: int, crossed := false) -> void:
	var hz := Engine.physics_ticks_per_second
	var label := "Profile %d / crossed %s" % [profile, crossed]
	for i in 2:
		var kit := Rig.Kit.new(profile == 7)
		if profile < 6:
			kit.models.fill(profile)
		elif profile == 6:
			kit.models = [1, 4, 0, 5, 4, 1, 0, 5, 5, 0]
		ring.loadouts[i].kit = kit
	ring.prepare()
	for i in 2:
		var side := -1 if i == 0 else 1
		ring.bots[i].position = (
			Vector3(-.84 * side, 0, .4) if crossed else Vector3(.58 * side, 0, 0)
		)
	for i in 80:
		await physics_frame
	var walk := Walk.new()
	var counts := [0, 0, 0, 0]
	var airborne := [0, 0, 0, 0]
	var grounded := [0, 0, 0, 0]
	var longest := 0
	var twist := 0.
	var sweep := 0.
	# Observe the bodies, not the gait commands. A sliding foot never counts as a step.
	for tick in ceili(B.RETURN_LIMIT * hz) + 2:
		if walk.tick(ring.bots, 1. / hz):
			break
		await physics_frame
		for i in 2:
			if walk.parked[i]:
				continue
			var bot: Rig = ring.bots[i]
			if bot.relaxed > .95 and bot.feet.swing != 0:
				var local := bot.pelvis.global_basis.inverse()
				twist = maxf(twist, absf((local * bot.torso.global_basis).get_euler().y))
				var right: float = (local * bot.get_node("ArmR").global_basis).get_euler().z
				var left: float = (local * bot.get_node("ArmL").global_basis).get_euler().z
				sweep = maxf(sweep, absf(angle_difference(left, right)))
			for j in 2:
				var foot := bot.forward_foot if j == 0 else bot.rear_foot
				var index := 2 * i + j
				if foot.position.y > .086 and foot.get_contact_count() == 0:
					airborne[index] += 1
					if airborne[index] == 4:
						counts[index] += 1
					grounded[index] = 0
				else:
					airborne[index] = 0
					grounded[index] += 1
					longest = maxi(longest, grounded[index])
		if profile == 2 and not crossed and tick % 4 == 0 and frames.size() < 192:
			var actor: Rig = ring.bots[0]
			var pose := []
			for id in Tape.PARTS:
				pose.append(actor.get_node(id).global_transform)
			var mask := int(actor.foot_down(actor.rear_foot)) + 2 * int(actor.foot_down(actor.forward_foot))
			frames.append(["corner", pose, mask])
	print("Peak chest yaw %.1f / arm separation %.1f deg" % [rad_to_deg(twist), rad_to_deg(sweep)])
	print(
		(
			"%s / %.2fs / steps %s / longest stance %.2fs"
			% [label, walk.elapsed, counts, longest / float(hz)]
		)
	)
	if OS.get_cmdline_user_args().is_empty():
		check(rad_to_deg(twist) > 4., label + " stiff chest")
		check(rad_to_deg(sweep) > 28., label + " stiff arms")
	check(walk.elapsed < (B.RETURN_LIMIT if crossed else 6.), label + " stalled")
	check(counts.min() >= 3, label + " foot never cleared the canvas")
	if not crossed:
		check(longest < hz, label + " foot stuck for a second")
	for i in 2:
		var bot: Rig = ring.bots[i]
		var at := bot.pelvis.global_position.slide(Vector3.UP)
		check(
			walk.parked[i] and at.distance_to(Walk.destination(i)) < .42, label + " missed corner"
		)
		check(abs(counts[i * 2] - counts[i * 2 + 1]) <= 2, label + " repeated the same leg")
		check(
			(
				bot.feet.swing == 0
				and bot.forward_foot.get_contact_count() > 0
				and bot.rear_foot.get_contact_count() > 0
			),
			label + " froze mid-step"
		)


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://corner_walk_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	var args := OS.get_cmdline_user_args()
	if args.size():
		await route(2)
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if not file or frames.is_empty():
			quit(2)
			return
		while frames.size() < 192:
			frames.append(frames.back())
		file.store_var({"version": 2, "profile": 2, "baseline": args.has("--baseline"), "frames": frames})
		file.flush()
		quit(int(failed or file.get_error() != OK))
		return
	for profile in [0, 1, 2, 3, 4, 5, 6, 7]:
		await route(profile)
	await route(2, true)
	quit(1 if failed else 0)
