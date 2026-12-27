extends SceneTree

const P = preload("res://scripts/ChipProgram.gd")
const S = P.Sensor
const Text = preload("res://scripts/TacticText.gd")
const Log = preload("res://scripts/DecisionLog.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func run() -> void:
	var ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://drive_sensors_%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	var kit := P.Rig.Kit.new()
	kit.models.fill(0)
	kit.models[kit.ARM_R] = 4
	kit.models[kit.FIST_R] = 4
	ring.loadouts[0].kit = kit
	ring.prepare()
	var bot: P.Rig = ring.rig
	var foe: P.Rig = ring.rival
	var p := P.new()
	check(S.TIRED == 6 and S.HIST_RUN == 37, "Legacy IDs")
	check(Text.WHEN.size() == S.size() and P.SENSOR_MHZ.size() == S.size(), "Missing labels")
	var row := P.rule(S.SHOULDER_R, P.Action.REST, 99, true, P.Link.ALL, S.ARM_LOAD_R, 65)
	row.threshold2 = 300
	row.above = true
	row.above2 = true
	bot.thermal.heat.ArmR = 65.
	check(p.triggered(row, bot, foe, .9), "Exact heat threshold or overload")
	check(p.matches(S.SHOULDER_L, bot, foe, .9, 1), "Left shoulder")
	bot.thermal.heat.ArmR = 64.9
	check(not p.triggered(row, bot, foe, .9), "Early threshold")
	bot.thermal.heat.FootL = 72.
	check(P.leg_heat(bot, "L") == 72. and P.leg_heat(bot, "R") == 0., "Leg sensing")
	p.slots[0] = row
	var scheduler := preload("res://scripts/BoxerAI.gd").Scheduler.new(p, 500)
	var timers := []
	timers.resize(P.SIZE)
	timers.fill(0.)
	bot.thermal.heat.ArmR = 75.
	for frame in 30:
		scheduler.tick(bot, foe, .9, 1. / 120., timers)
	check(scheduler.samples[0], "CPU missed combined condition")
	bot.thermal.heat.ArmR = 20.
	for frame in 30:
		scheduler.tick(bot, foe, .9, 1. / 120., timers)
	check(not scheduler.samples[0], "Stale thermal sample")
	var decoded := P.decode(JSON.parse_string(JSON.stringify(p.slots)))
	check(decoded != null and decoded.slots[0] == row, "JSON round trip")
	row.threshold2 = 401
	check(P.decode(p.slots) == null, "Excess load accepted")
	row.threshold2 = 300
	row.secondary = S.TIRED
	check(P.decode(p.slots) == null, "Excess charge accepted")
	bot.energy.cover(100.)
	check(P.local_value(S.SAFETY_CHARGE, bot) == 50., "Protected reserve")
	check(p.matches(S.TRIPLE_READY, bot, foe, 1.), "Cold triple")
	bot.thermal.heat.ForeR = 65.
	check(not p.matches(S.TRIPLE_READY, bot, foe, 1.), "Hot triple")
	bot.thermal.heat.ForeR = 0.
	bot.stamina = 70.
	check(not P.triple_ready(bot), "Charge ignored")
	bot.lead_hand = "L"
	check(P.triple_ready(bot), "Lead swap ignored")
	bot.faults.ArmL = true
	check(not P.triple_ready(bot), "Fault ignored")
	bot.faults.clear()
	p.style.values[p.style.REST] = 2
	check(not p.matches(S.RECHARGED, bot, foe, 1.), "Style ignored")
	bot.stamina = 80.
	check(p.matches(S.RECHARGED, bot, foe, 1.), "Recovery boundary")
	p.readout = preload("res://scripts/OpponentRead.gd").new()
	var logbook := Log.new()
	for id in range(S.SHOULDER_L, S.size()):
		var initial := p.matches(id, bot, foe, .9, 65)
		var reading := logbook.reading(p, bot, .9, id)
		foe.energy.reserve = 12. - foe.energy.reserve
		foe.stamina = 100. - foe.stamina
		for joint in foe.thermal.heat:
			foe.thermal.heat[joint] = 100. - foe.thermal.heat[joint]
		check(initial == p.matches(id, bot, foe, .9, 65) and id not in P.ESTIMATES, "Opponent leak")
		check(not P.numeric(id) or not reading.is_empty(), "Missing log value")
	check(not p.readout.initialized, "Queried opponent")
	var e = ring.editor
	e.open(ring.loadouts)
	e.use_preset(Loadout.CUSTOM)
	e.show_page(true)
	e.focus_slot(0)
	e.sensor_pick.item_selected.emit(e.sensor_pick.get_item_index(S.ARM_LOAD_R))
	check(e.threshold.max_value == 400. and e.threshold.value == 101., "Load range")
	e.threshold.value = 300.
	e.logic.item_selected.emit(P.Link.ALL)
	e.extra_sensor.item_selected.emit(e.extra_sensor.get_item_index(S.ELBOW_R))
	check(e.threshold2.value == 65. and e.program.slots[0].above2, "Heat defaults")
	e.sensor_pick.item_selected.emit(e.sensor_pick.get_item_index(S.TIRED))
	check(e.threshold.max_value == 100. and e.threshold.value == 40., "Threshold reset")
	print("Checked 13 local sensors, limits, privacy, editor and JSON")
	quit(int(failed))
