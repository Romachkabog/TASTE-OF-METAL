extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const P = AI.Program
const A = P.Action
const S = P.Sensor
const Log = AI.Scheduler.Log
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	for down in [true, false]:
		event.pressed = down
		root.push_input(event)


func inspect_rules(bot, foe) -> void:
	var p := P.new()
	for row in p.slots:
		row.enabled = false
	p.slots[0] = P.rule(S.ALWAYS, A.CLOSE, 80)
	p.slots[0].next_state = 2
	p.slots[1] = P.rule(S.ALWAYS, A.CLOSE, 80)
	p.slots[2] = P.rule(S.ALWAYS, A.CLOSE, 70)
	p.slots[3] = P.rule(S.DISTANCE, A.CLOSE, 95, true, P.Link.ALL, S.TIRED, 175)
	p.slots[4] = P.rule(S.ALWAYS, A.JAB, 99)
	p.slots[5] = P.rule(S.ALWAYS, A.CLOSE, 92)
	p.slots[5].energy = 90
	p.slots[6] = P.rule(S.ALWAYS, A.CLOSE, 97)
	p.slots[6].state = 2
	p.slots[7] = P.rule(S.ALWAYS, A.CLOSE, 96)
	var ai := AI.new(123, p, 1000)
	var logbook := Log.new()
	ai.cpu.trace = logbook
	ai.timers[7] = .25
	bot.stamina = 66.
	ai.cpu.tick(bot, foe, 2., .01, ai.timers)
	bot.stamina = 98.
	var pick := ai.program.choose(bot, foe, 2.2, true, ai.timers, ai.cpu.samples)
	check(pick == 0, "Training altered priority")
	logbook.record(ai, bot, foe, 2.2, true, pick)
	ai.cpu.activate(pick)
	var event: Dictionary = logbook.events.back()
	var rows: Array = event.rows
	check(event.state == p.state_label(1) and ai.program.current_state == 2, "State was not frozen")
	check(rows[1].tag == "Порядок" and rows[2].tag == "Приоритет", "Priority and tie")
	check(
		rows[3].details.contains("200.0 см") and rows[3].details.contains("66.0%"),
		"Stale sample replaced"
	)
	check(rows[4].tag == "Ограничение" and rows[5].tag == "Стамина", "Range and reserve")
	check(rows[6].tag == "Состояние" and rows[7].reason.contains("250"), "State and cooldown")
	ai.cpu.credits = 0.
	ai.cpu.tick(bot, foe, 2., .00001, ai.timers)
	logbook.record(ai, bot, foe, 2., false, -1)
	check(logbook.events.back().rows[6].tag == "Очередь", "CPU queue")
	for n in Log.LIMIT:
		logbook.record(ai, bot, foe, 2., false, -1)
	check(logbook.events.size() == Log.LIMIT, "Unbounded log")


func run() -> void:
	var s = load("res://scenes/Main.tscn").instantiate()
	s.save_path = "user://mechanic_%d.json" % OS.get_process_id()
	root.add_child(s)
	current_scene = s
	await process_frame
	s.menu.open_setup(false)
	s.start_bout(33)
	s.judge.phase = s.Phase.FIGHT
	press(KEY_M)
	check(
		not s.mechanic.visible and not paused and s.brains[0].cpu.trace == null, "Free fight leak"
	)
	s.leave_bout()
	s.menu.open_setup(true)
	s.start_bout(33)
	s.judge.phase = s.Phase.FIGHT
	press(KEY_M)
	check(s.mechanic.visible and paused and s.mechanic.cursor == -1, "Before first choice")
	press(KEY_M)
	for i in 200:
		await physics_frame
	press(KEY_M)
	var ui = s.mechanic
	var time: float = s.judge.remaining
	var pos: int = ui.cursor
	check(paused and pos > 0 and not ui.buttons.is_empty(), "Missing history")
	press(KEY_LEFT)
	check(ui.cursor == pos - 1, "Back")
	press(KEY_RIGHT)
	press(KEY_2)
	check(ui.side == 1 and not ui.buttons.is_empty(), "Other robot")
	press(KEY_R)
	await process_frame
	check(s.judge.remaining == time and ui.visible, "Modal did not pause")
	press(KEY_ESCAPE)
	check(not paused and not ui.visible, "Resume")
	press(KEY_P)
	press(KEY_H)
	press(KEY_M)
	check(s.hud.visible and ui.visible, "Hidden HUD")
	press(KEY_M)
	check(paused and not s.hud.visible, "Original pause not restored")
	inspect_rules(s.rig, s.rival)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.save_path + ".match"))
	print("Checked mechanic, snapshots, state, delay, priority, queue and training isolation")
	quit(int(failed))
