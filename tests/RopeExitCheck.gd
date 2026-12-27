extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const P = AI.Program
const DT := 1. / 120.
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func trial(side: int, guard: bool) -> void:
	stage.prepare()
	var bot: P.Rig = stage.rig
	var foe: P.Rig = stage.rival
	bot.position = Vector3(-1.96, 0., 1.52 * side)
	foe.position = bot.position + Vector3.RIGHT * .65
	var chip := P.new()
	for row in chip.slots:
		row.enabled = false
	if guard:
		chip.slots[0] = P.rule(P.Sensor.INSIDE, P.Action.COVER_HIGH, 80)
	var brain := AI.new(33, chip)
	brain.direction = 1. if side >= 0 else -1.
	brain.orbit_delay = 3.
	for i in 65:
		await physics_frame
	bot.live = true
	foe.live = true
	var start := bot.pelvis.global_position
	var outward := 0
	var crowded := 0
	var guarded := 0
	var lateral := 0.
	for i in 180:
		bot.dynamics.observe(bot, foe, false, DT)
		foe.dynamics.observe(foe, bot, false, DT)
		brain.decide(bot, foe, DT)
		var pos := bot.pelvis.global_position
		var axis := P.Rig.Motion.world_axis(bot, Vector2(bot.stride, bot.sidestep))
		var margin := P.B.RING_HALF_SIZE - Vector2(absf(pos.x), absf(pos.z))
		if (margin.x < .45 and axis.x * signf(pos.x) > .1) or (margin.y < .45 and axis.z * signf(pos.z) > .1):
			outward += 1
		if pos.distance_to(foe.pelvis.global_position) < .79:
			crowded += 1
		if bot.guarding and i < 36:
			guarded += 1
		lateral = maxf(lateral, absf(pos.z - start.z))
		await physics_frame
	print(side, " guard ", guard, " start ", start, " end ", bot.pelvis.global_position, " outward ", outward, " crowded ", crowded, " guarded ", guarded, " lateral ", lateral)
	check(bot.upright(), "Lost balance")
	check(outward == 0, "Asked to step into ropes")
	check(lateral > .32, "No lateral exit")
	if side:
		check((bot.pelvis.global_position.z - start.z) * side < -.32, "Wrong corner exit")
	if guard:
		check(guarded >= 24 and bot.high_guard, "Inside rule lost its cover")
	else:
		check(guarded == 0 and brain.strikes == 0, "Invented a chip action")
	check(crowded < 90, "Prolonged clinch")


# Check the second pair of ropes and both facing directions without
# waiting for a turn. Only the test fixture moves between these samples.
func directions() -> void:
	var bot: P.Rig = stage.rig
	var foe: P.Rig = stage.rival
	var brain := AI.new(33)
	for wall in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		for side in [-1., 1.]:
			var along: Vector3 = wall.cross(Vector3.UP) * side
			var corner: Vector3 = wall + along
			var at := Vector3(corner.x * 2.03, 1., corner.z * 1.66)
			bot.global_position += at - bot.pelvis.global_position
			foe.global_position += at - wall * .82 - foe.pelvis.global_position
			var front := P.Rig.Motion.world_axis(bot, Vector2.RIGHT)
			var request: Vector3 = wall + along * .35
			bot.stride = front.dot(request)
			bot.sidestep = front.cross(Vector3.UP).dot(request)
			brain.escape_time = 0.
			brain.steer_retreat(bot, foe)
			var path := P.Rig.Motion.world_axis(bot, Vector2(bot.stride, bot.sidestep))
			check(path.dot(along) < -.8 and path.dot(wall) < .01, "Blocked corner axis")
	brain.perform(bot, foe, .92, 0, P.Action.LEFT)
	check(brain.escape_time == 0., "Explicit flank lost to automatic retreat")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	if OS.get_cmdline_user_args().has("--support"):
		stage.get_node("RobotRig").set_script(preload("res://scripts/SupportRig.gd"))
		print("Rope exit with SupportRig")
	stage.save_path = "user://rope_exit_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	for i in 2:
		stage.loadouts[i].kit = RobotKit.new()
		stage.loadouts[i].kit.models.fill([2, 3][i])
	for side in [1, -1, 0]:
		await trial(side, false)
	await trial(1, true)
	directions()
	quit(int(failed))
