extends SceneTree

const Actor = preload("res://scripts/ArenaRig.gd")
const Walk = preload("res://scripts/CornerWalk.gd")
const Tape = preload("res://scripts/MatchTape.gd")
var ring
var failed := false
var file: FileAccess
var baseline := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


class SoleProbe:
	var last := {}
	var down := {}
	var ticks := 0
	var distance := 0.
	var steps := 0
	var flight := {}

	func sample(bot: Actor) -> void:
		for foot: RigidBody3D in [bot.forward_foot, bot.rear_foot]:
			var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
			var contacts := 0
			var slip := 0.
			for i in state.get_contact_count():
				var floor_body := state.get_contact_collider_object(i)
				if not (floor_body is StaticBody3D and floor_body.collision_layer & bot.FLOOR_LAYER):
					continue
				if state.get_contact_local_normal(i).y <= .65:
					continue
				var point := state.get_contact_local_position(i)
				if down.get(foot, false):
					var previous: Transform3D = last[foot]
					slip += (point - previous * foot.to_local(point)).slide(Vector3.UP).length()
				contacts += 1
			if contacts and down.get(foot, false):
				distance += slip / contacts
				ticks += 1
			if contacts and flight.get(foot, 0) >= 4:
				steps += 1
			flight[foot] = 0 if contacts else flight.get(foot, 0) + 1
			down[foot] = contacts > 0
			last[foot] = foot.global_transform

	func speed() -> float:
		return 12000. * distance / maxi(1, ticks)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	baseline = args.has("--baseline")
	args.erase("--baseline")
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/LivingStand.tscn").instantiate()
	ring.save_path = "user://walk-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	for profile in [2, 0, 4]:
		await trial(profile)
	quit(int(failed))


func trial(profile: int) -> void:
	var kit := Actor.Kit.new()
	kit.models.fill(profile)
	ring.loadouts[0].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var bot: Actor = ring.rig
	var rival: Actor = ring.rival
	bot.walk_enabled = not baseline
	rival.walk_enabled = not baseline
	bot.position.x = -1.28
	rival.position.x = .86
	for i in 80:
		await physics_frame
	var walk := Walk.new()
	var combat := SoleProbe.new()
	var corner := SoleProbe.new()
	var frames := []
	var rails := []
	var stop := Vector3.ZERO
	var drift := 0.
	var start_x := bot.pelvis.global_position.x
	var sweep := 0.
	var twist := 0.
	var speed := 0.
	var advance := 0.
	ring.judge.phase = Actor.RoundPhase.FIGHT
	for t in 1400:
		if t < 300:
			bot.live = true
			bot.guarding = t >= 204
			rival.live = true
			rival.guarding = true
			bot.stride = .93 if t < 138 else (-.85 if t < 204 else 0.)
			if t == 138:
				advance = bot.pelvis.global_position.x - start_x
			if t == 204:
				stop = bot.pelvis.global_position
			bot.dynamics.observe(bot, rival, false, 1. / 120.)
		else:
			if t == 300:
				speed = bot.pelvis.linear_velocity.length()
				ring.judge.phase = Actor.RoundPhase.RETURNING
				rival.guarding = false
				bot.guarding = false
				for actor in ring.bots:
					actor.live = false
					actor.dynamics.observe(actor, rival if actor == bot else bot, false, 1. / 120.)
			if walk.tick(ring.bots, 1. / 120.):
				break
		await physics_frame
		if t < 300:
			combat.sample(bot)
			if t >= 204:
				drift = maxf(drift, (bot.pelvis.global_position - stop).slide(Vector3.UP).length())
		else:
			corner.sample(bot)
			if bot.relaxed > .95:
				var local := bot.pelvis.global_basis.inverse()
				var upper: Basis = local * bot.get_node("ArmR").global_basis
				var rear: Basis = local * bot.get_node("ArmL").global_basis
				sweep = maxf(sweep, absf(angle_difference(upper.get_euler().z, rear.get_euler().z)))
				twist = maxf(twist, absf((local * bot.torso.global_basis).get_euler().y))
		if file and profile == 2 and t % 5 == 0:
			var frame := []
			for actor in ring.bots:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
		if not bot.upright() or not rival.upright():
			check(false, "Fall at %d" % t)
			break
	if file and profile == 2:
		file.store_var([kit.data(), frames, rails, null])
		file.flush()
	print("%d forward %.2f drift %.2f speed %.2f steps %d/%d slip %.2f/%.2f yaw %.1f arms %.1f time %.2f" % [
		profile, advance, drift, speed, combat.steps, corner.steps, combat.speed(), corner.speed(),
		rad_to_deg(twist), rad_to_deg(sweep), walk.elapsed])
	check(walk.parked[0] and walk.parked[1] and walk.elapsed < 6., "Late corner")
	check(advance > .3 and combat.steps >= 4 and corner.steps >= 7, "Insufficient travel")
	check(drift < (.25 if baseline else .17) and speed < .21, "Braking distance")
	check(combat.ticks > 120 and corner.ticks > 120, "Missing sole samples")
	check(combat.speed() < (9. if baseline else 7.) and corner.speed() < 24., "Foot slide")
	check(rad_to_deg(twist) > (5. if baseline else 8.), "Stiff shoulders")
	for i in 2:
		var actor: Actor = ring.bots[i]
		var at := actor.pelvis.global_position.slide(Vector3.UP)
		check(at.distance_to(Walk.destination(i)) < .42, "Missed corner %d" % i)
		check(actor.stance_loaded() and actor.feet.swing == 0, "Unfinished step %d" % i)
