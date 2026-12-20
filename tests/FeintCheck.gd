extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const P = AI.Program
const S = P.Stance
const DT := 1. / 120.
var failed := false
var ring


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed = true


func single(sensor: P.Sensor, action: P.Action) -> P:
	var result := P.new()
	for row in result.slots:
		row.enabled = false
	result.slots[0] = P.rule(sensor, action, 100)
	return result


func exchange(mode: int) -> void:
	ring.prepare()
	var bot: AI.Rig = ring.rig
	var foe: AI.Rig = ring.rival
	bot.position.x = -.52
	foe.position.x = .52
	for i in 80:
		await physics_frame
	var attack := single(P.Sensor.NEAR, P.Action.JAB)
	attack.stance.trick = mode
	attack.stance.gait = S.CIRCLE
	var copy := P.from_data(JSON.parse_string(JSON.stringify(attack.data())))
	check(copy.stance.trick == mode and copy.stance.gait == S.CIRCLE, "Profile save")
	bot.boxing = copy.stance.copy()
	bot.live = true
	var a := AI.new(32, copy)
	var b := AI.new(42, single(P.Sensor.ATTACK, P.Action.COVER_HIGH))
	a.wait_time = 0.
	a.reaction = 0.
	var returned := false
	var retreat := false
	var peak := 0.
	var start := bot.stamina
	var origin := bot.pelvis.global_position.x
	var glove: Node3D = bot.get_node("ForeR/Glove")
	var before := glove.global_position
	for i in 135:
		a.decide(bot, foe, DT)
		b.decide(foe, bot, DT)
		b.program.memory.observe(bot, DT)
		await physics_frame
		peak = maxf(peak, glove.global_position.distance_to(before))
		retreat = retreat or bot.stride < -.5
		check(not bot.can_hit(), "Feint hit window")
		ring.resolve_impacts()
		if a.tricks and not bot.attacking:
			returned = true
			break
	check(returned and a.tricks == 1 and a.strikes == 0, "No complete feint")
	check(
		b.blocks > 0 and b.program.memory.attacks == [2 if mode == S.BODY else 1],
		"Defence or observation"
	)
	check(retreat == (mode == S.BAIT), "Wrong retreat")
	check(
		ring.judge.score == [0, 0] and bot.stamina < start and peak > .04,
		"Score, effort or animation"
	)
	check(not a.try_trick(bot, foe, 1., copy.slots[0]), "No cooldown")
	if mode == S.BAIT:
		for i in 45:
			a.decide(bot, foe, DT)
			await physics_frame
		check(origin - bot.pelvis.global_position.x > .06, "Bait did not move back")
	print(
		"Mode ",
		mode,
		" blocks ",
		b.blocks,
		" glove ",
		peak,
		" retreat ",
		origin - bot.pelvis.global_position.x
	)
	bot.stride = 1.
	bot.sidestep = 0.
	bot.boxing.gait = S.PRESS
	var fast := bot.walking_rate()
	bot.boxing.gait = S.OUT
	check(bot.walking_rate() < fast, "Profile ignored")
	bot.stride = -1.
	check(bot.walking_rate() > fast, "Exit pace")


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://feint_%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.set_process(false)
	for mode in [S.HIGH, S.BODY, S.BAIT, S.MIX]:
		await exchange(mode)
	quit(int(failed))
