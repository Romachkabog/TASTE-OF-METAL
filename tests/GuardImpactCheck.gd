extends "res://tests/WalkCheck.gd"

const Hit = preload("res://scripts/GloveHit.gd")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var tall := args.has("--height")
	args.erase("--height")
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/HeightStand.tscn" if tall else "res://scenes/MassStand.tscn").instantiate()
	ring.save_path = "user://guard-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	for profile in [2, 0, 4, 3]:
		for side in ["R", "L"]:
			await impact_trial(profile, side)
	check_series(ring.rival)
	await impact_trial(2, "R", true)
	quit(int(failed))


func impact_trial(profile: int, side: String, counter := false) -> void:
	var kit := Actor.Kit.new()
	kit.models.fill(profile)
	if profile == 3:
		kit.models = Actor.Kit.PHANTOM_PRESET.duplicate()
	var striker := Actor.Kit.new()
	striker.models.fill(2)
	ring.loadouts[0].kit = striker
	ring.loadouts[1].kit = kit
	ring.judge.phase = Actor.RoundPhase.READY
	ring.prepare()
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	a.position.x = -.50
	b.position.x = .50
	for i in 80:
		await physics_frame
	ring.judge.phase = Actor.RoundPhase.FIGHT
	a.live = true
	b.live = true
	var frames := []
	var rails := []
	var tick := -1
	var glove: Node3D
	var hand_id := ""
	var rest := {}
	var peak := 0.
	var final := 0.
	var hit := Hit.new()
	var answered := false
	var window := false
	var reply := Hit.new()
	for t in range(-90, 150):
		b.guarding = not answered
		b.high_guard = true
		if t == 0:
			for hand in ["R", "L"]:
				rest[hand] = b.torso.to_local(b.get_node("Fore" + hand + "/Glove").global_position)
			a.begin_attack(true, false, side, b.get_node("Head"))
		if counter and tick >= 0 and t == tick + 8:
			check(b.dynamics.cover.bend.x > 0., "Missing load before counter")
			b.guarding = false
			b.begin_attack(true, false, "R", a.get_node("Head"), b.Punch.STEP_JAB)
			answered = b.attacking
		b.dynamics.observe(b, a, false, 1. / 120.)
		a.dynamics.observe(a, b, false, 1. / 120.)
		await physics_frame
		if answered:
			check(b.dynamics.cover.bend.is_zero_approx(), "Block retained during counter")
			if b.can_hit():
				window = true
				if reply.sample(b, a):
					reply.resolve(b, a)
					a.dynamics.absorb(a, reply)
		if tick < 0 and a.can_hit() and hit.sample(a, b):
			tick = t
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
			if hit.blocked:
				hand_id = String(hit.zone).right(1)
				glove = b.get_node("Fore" + hand_id + "/Glove")
		if glove:
			var offset := b.torso.to_local(glove.global_position).distance_to(rest[hand_id])
			peak = maxf(peak, offset)
			if t >= 125:
				final = maxf(final, offset)
		if file and not counter and profile == 2 and side == "R" and t >= -12 and t % 3 == 0:
			var frame := []
			for actor in ring.bots:
				for id in Tape.PARTS:
					frame.append(actor.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
	if not frames.is_empty():
		file.store_var([kit.data(), frames, rails, null])
		file.flush()
	print("%d %s tick %d %s impulse %.2f peak %.4f final %.4f" % [
		profile, side, tick, hit.zone, hit.impulse, peak, final])

	var label := "kit %d attack %s" % [profile, side]
	check(tick >= 0 and hit.blocked and hit.contact_impulse > 0., "Missing block " + label)
	check(b.upright() and b.planted(), "Lost support " + label)
	if counter:
		print("Counter window ", window, " contact ", reply.zone)
		check(answered and window and not b.attacking, "Interrupted counter")
		return
	check(peak > .005 and peak < .14 and final < .008, "Guard recovery " + label)


# Isolate two overlapping commands on the asymmetric Phantom. No extra
# impulses or damage are submitted to the physics bodies in this check.
func check_series(bot: Actor) -> void:
	var cover := bot.dynamics.cover
	cover.reset()
	var hit := Hit.new()
	hit.blocked = true
	hit.impulse = bot.total_mass * .20
	hit.zone = &"ArmL"
	bot.dynamics.absorb(bot, hit)
	var left_speed := cover.speed.x
	for i in 6:
		cover.advance(bot, 1. / 120.)
	check(cover.bend.x > 0. and cover.bend.y == 0., "Load leaked to other arm")
	var before := cover.bend.x
	hit.zone = &"ArmR"
	bot.dynamics.absorb(bot, hit)
	check(cover.bend.x == before and cover.speed.y < left_speed, "Mixed arm load")
	cover.advance(bot, 1. / 120.)
	check(cover.bend.x > 0. and cover.bend.y > 0., "Second hit erased first")
	for i in 120:
		cover.advance(bot, 1. / 120.)
	check(cover.bend.is_zero_approx() and cover.speed.is_zero_approx(), "Did not settle")
	bot.dynamics.absorb(bot, hit)
	bot.guarding = false
	cover.advance(bot, 1. / 120.)
	check(cover.speed.is_zero_approx(), "Stale block after release")
