extends SceneTree

const Actor = preload("res://scripts/ArenaRig.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const Stage = Actor.RoundPhase
var failed := false
var ring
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
	if args.size():
		tape = FileAccess.open(args[0], FileAccess.WRITE)
		if not tape:
			quit(2)
			return
	ring = load("res://scenes/LivingStand.tscn").instantiate()
	ring.save_path = "user://arena-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	for profile in [2, 0, 4]:
		await trial(profile)
	await quick_rise()
	await live_bout()
	quit(int(failed))


# Reverse the roles. A fresh opponent can begin rising before the gesture ends.
func quick_rise() -> void:
	ring.prepare()
	ring.start_brains()
	var a: Actor = ring.rival
	var b: Actor = ring.rig
	a.position.x = 1.24
	b.position.x = -1.24
	for i in 80:
		await physics_frame
	b.head_shock = true
	b.knock_down()
	b.torso.apply_central_impulse(Vector3.LEFT * 18.)
	ring.judge.phase = Stage.FIGHT
	var peak := 0.
	for i in 480:
		ring.judge.tick(1. / 120., [b.upright(), a.upright()], [true, true], [true, false])
		ring.brains[1].step_aside(a, b)
		await physics_frame
		peak = maxf(peak, a.gesture.weight)
		if b.phase == Actor.Phase.RISING:
			await physics_frame
			print("Short count ", peak, " remaining gesture ", a.gesture.weight)
			check(peak > .9 and a.gesture.weight == 0. and not a.showing and a.swagger == 0.,
					"Interrupted challenge")
			return
	check(false, "Missing quick rise")


func live_bout() -> void:
	ring.prepare()
	ring.set_physics_process(true)
	ring.start_bout(92327)
	var attacked := false
	var seen := false
	for i in 960:
		await physics_frame
		for bot in ring.bots:
			if bot.live:
				seen = true
				attacked = attacked or bot.attacking
				check(bot.swagger == 0. and not bot.showing, "Show during live bout")
				if bot.attacking or bot.evading or bot.guarding:
					check(bot.drift == 0., "Overrode combat command")
	print("Live bout ", seen, " attack ", attacked)
	check(seen and attacked, "Missing live exchange")


func trial(profile: int) -> void:
	var kit := Actor.Kit.new()
	kit.models[kit.CORE] = profile
	kit.models[kit.ARM_R] = 4 - profile
	kit.models[kit.FIST_R] = 4 - profile
	ring.loadouts[0].kit = kit
	ring.prepare()
	ring.start_brains()
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	a.position.x = -1.12
	b.position.x = 1.12
	for i in 80:
		await physics_frame
	var frames := []
	var lo := 0.
	var hi := 0.
	var steps := 0
	var air := [0, 0]
	var gesture := 0.
	var low := 0
	var jab := 0.
	var rose := false
	var reverse := false
	var guard := 0.
	ring.judge.phase = Stage.FIGHT
	if profile == 0:
		ring.judge.knockdowns[1] = 1
	for t in 1260:
		if t == 385:
			a.begin_attack(true, false, "R", b.get_node("Head"), a.Punch.STEP_JAB)
		if t == 555:
			b.head_shock = true
			b.stamina = 5.
			b.hp.Head = .2 * b.capacity.Head
			b.knock_down()
			b.torso.apply_central_impulse(Vector3.RIGHT * 18.)
		ring.judge.tick(1. / 120., [a.upright(), b.upright()], [true, true], [a.head_shock, b.head_shock])
		var active: bool = ring.judge.phase == Stage.FIGHT
		for i in 2:
			var bot: Actor = ring.bots[i]
			var other: Actor = ring.bots[1 - i]
			bot.live = active
			bot.dynamics.observe(bot, other, not active, 1. / 120.)
			if active:
				var aim := bot.global_basis.inverse() * (other.pelvis.global_position - bot.pelvis.global_position)
				bot.heading = rotate_toward(bot.heading, atan2(-aim.z, aim.x), .022)
			else:
				ring.brains[i].step_aside(bot, other)
		await physics_frame
		if t < 385:
			lo = minf(lo, a.pelvis.global_position.z)
			hi = maxf(hi, a.pelvis.global_position.z)
			reverse = reverse or a.drift < -.3
			for i in 2:
				var foot := a.forward_foot if i == 0 else a.rear_foot
				air[i] = air[i] + 1 if foot.position.y > .086 and not foot.get_contact_count() else 0
				if air[i] == 4:
					steps += 1
		jab = maxf(jab, a.blend)
		gesture = maxf(gesture, a.gesture.weight)
		var glove := a.get_node("ForeR/Glove").global_position as Vector3
		var height := glove.y - a.pelvis.global_position.y
		if a.swagger > .8 and height < .16 and a.feet.swing != 0:
			low += 1
		if not active and b.phase == Actor.Phase.RISING and b.phase_time > .02:
			check(a.swagger == 0. and a.gesture.weight == 0., "Show during rise")
			rose = true
			if a.swagger == 0. and a.gesture.weight == 0.:
				guard = maxf(guard, height)
		if tape and profile == 2 and t % 5 == 0:
			var frame := []
			for bot in [a, b]:
				for id in Tape.PARTS:
					frame.append(bot.get_node(id).global_transform)
			frames.append(frame)
		if not a.upright():
			check(false, "Lost stance at %d" % t)
			break
	if tape and profile == 2:
		tape.store_var([kit.data(), frames])
		tape.flush()
	print(profile, " z ", Vector2(lo, hi), " steps ", steps, " reversed ", reverse,
			" jab ", jab, " gesture ", gesture, " low ", low, " rose ", rose, " guard ", guard)
	check(steps >= 3 and hi - lo > .25 and reverse, "Safe footwork")
	check(jab > .7 and not a.attacking, "Jab exit")
	check(gesture == 0. if profile == 0 else gesture > .9, "Challenge selection")
	check(low > 10, "Lowered hands during walk")
	check(rose and guard > .35 and a.swagger == 0., "Return to guard")
