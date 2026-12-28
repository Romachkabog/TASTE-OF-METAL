extends SceneTree

const Actor = preload("res://scripts/ArenaRig.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const Hit = preload("res://scripts/GloveHit.gd")
var ring
var failed := false
var baseline := false
var tape: FileAccess


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func run() -> void:
	check(Engine.physics_ticks_per_second == 120, "Requires 120 Hz")
	var args := OS.get_cmdline_user_args()
	baseline = args.has("--baseline")
	args.erase("--baseline")
	if args.size():
		tape = FileAccess.open(args[0], FileAccess.WRITE)
		if not tape:
			quit(2)
			return
	ring = load("res://scenes/LivingStand.tscn").instantiate()
	ring.save_path = "user://close-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	for actor in ring.bots:
		actor.close_enabled = not baseline
	for profile in [2, 0, 4]:
		for ropes in [false, true]:
			await trial(profile, ropes)
	check_priority(ring.rig)
	quit(int(failed))


func check_priority(bot: Actor) -> void:
	# A broken arm stays under the fault controller, and an explicit block owns both arms.
	bot.faults[&"ArmR"] = true
	var before := bot.targets.duplicate()
	bot.close_guard.weight = 1.
	bot.close_guard.phase = 2.
	bot.close_guard.apply(bot)
	check(bot.targets.ArmR == before.ArmR and bot.targets.ForeR == before.ForeR, "Fault override")
	check(bot.targets.ArmL != before.ArmL, "Healthy arm inactive")
	bot.guarding = true
	before = bot.targets.duplicate()
	bot.close_guard.apply(bot)
	check(bot.targets == before, "Block override")


func trial(profile: int, ropes: bool) -> void:
	var kit := Actor.Kit.new()
	kit.models[kit.CORE] = profile
	kit.models[kit.ARM_R] = 4 - profile
	kit.models[kit.FIST_R] = 4 - profile
	ring.loadouts[0].kit = kit
	ring.prepare()
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	b.position.x = 1.94 if ropes else .54
	a.position.x = b.position.x - 1.08
	for i in 72:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	var start := 162 if ropes else 228
	var frames := []
	var rails := []
	var glove: Node3D = a.get_node("ForeR/Glove")
	var head: RigidBody3D = b.get_node("Head")
	var low := INF
	var high := -INF
	var fore: RigidBody3D = a.get_node("ForeR")
	var previous := head.global_transform.affine_inverse() * fore.global_transform
	var earlier := previous
	var point := Vector3.ZERO
	var last := Vector3.ZERO
	var normal := Vector3.ZERO
	var slide := 0.
	var tangent := 0.
	var speed := 0.
	var hit := Hit.new()
	var alignment := 0.
	var tick := -1
	for t in start + 156:
		if t == start:
			a.begin_attack(true, false, "R", head, a.Punch.STEP_JAB)
		a.stride = .85 if t >= start and t < start + 34 else 0.
		for bot in [a, b]:
			bot.live = true
			bot.dynamics.observe(bot, b if bot == a else a, false, 1. / 120.)
		await physics_frame
		if a.attacking and a.close_guard.weight > 0.:
			check(false, "Guard competing with jab")
			break
		if t >= 30 and t < start:
			var height := glove.global_position.y - a.pelvis.global_position.y
			low = minf(low, height)
			high = maxf(high, height)
		if not hit.resolved and a.can_hit() and hit.sample(a, b):
			tick = t - start
			# As in ImpactCheck, use the same material point before and after the collision.
			if hit.receiver != head or hit.source != fore:
				check(false, "Unexpected contact pair")
				break
			point = fore.to_local(hit.impact)
			last = head.to_local(hit.impact)
			normal = head.global_basis.inverse() * hit.contact_direction.normalized()
			var velocity := (previous * point - earlier * point) * 120.
			speed = velocity.dot(normal)
			tangent = velocity.slide(normal).length()
			alignment = velocity.normalized().dot(normal)
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
			b.receive_contact(hit)
		elif hit.resolved and t - start <= tick + 12:
			var current := head.to_local(fore.to_global(point))
			var state := PhysicsServer3D.body_get_direct_state(fore.get_rid())
			for i in state.get_contact_count():
				if state.get_contact_collider_object(i) == head:
					slide += (current - last).slide(normal).length()
					break
			last = current
		earlier = previous
		previous = head.global_transform.affine_inverse() * fore.global_transform
		if tape and profile == 2 and t % 5 == 0:
			var frame := []
			for bot in [a, b]:
				for id in Tape.PARTS:
					frame.append(bot.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
	if tape and profile == 2:
		tape.store_var([kit.data(), frames, rails, b.position.x - .54])
		tape.flush()
	var label := "%d %s" % [profile, "ropes" if ropes else "centre"]
	print("%s height %.2f cm hit %s tick %d normal %.2f tangent %.2f alignment %.3f slide %.3f cm" % [
			label, 100. * (high - low), hit.zone, tick, speed, tangent, alignment, 100. * slide])
	check(baseline or high - low > .08 and high - low < .18, label + " guard travel")
	check(hit.resolved and hit.zone == &"Head" and not hit.blocked, label + " head contact")
	check(alignment >= .70, label + " glancing approach")
	check(a.upright() and not a.attacking and b.upright(), label + " recovery")
