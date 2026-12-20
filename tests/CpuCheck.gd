extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const Program = AI.Program
const Scheduler = AI.Scheduler
const Library = preload("res://scripts/ChipLibrary.gd")
const Loadout = Library.Loadout
const S = Program.Sensor
const A = Program.Action
const DT := 1. / 120.
var path := "user://tom_cpu_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var stage
var bot: AI.Rig
var foe: AI.Rig
var timers := []
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func board(period: int, count := 1) -> Program:
	var chip := Program.new()
	for i in Program.SIZE:
		chip.slots[i] = Program.rule(S.ALWAYS, A.BODY, 40, i < count)
		chip.slots[i].poll_ms = period
	return chip


func simulate(cpu: Scheduler, ticks: int) -> void:
	for tick in ticks:
		cpu.tick(bot, foe, .98, DT, timers)


func periods() -> void:
	for ms in Program.PERIODS:
		var chip := board(ms)
		var cpu := Scheduler.new(chip, 100)
		simulate(cpu, 240)
		check(cpu.checks[0] == 2000 / ms and cpu.checks[1] == 0, "Bad rate %d" % ms)
		check(cpu.delay < .00001 and cpu.pending.is_empty(), "Spurious overload")
		check(is_equal_approx(cpu.spent, 0.), "Unclosed window")
		print(
			"Period ",
			ms,
			" ms, polls in 2 s ",
			cpu.checks[0],
			", estimated ",
			chip.load_mhz(),
			" MHz"
		)
	var chip := board(500)
	chip.slots[0].sensor = S.NEAR
	chip.slots[0].energy = 60
	var queue := Scheduler.new(chip, 100)
	queue.tick(bot, foe, 2., DT, timers)
	simulate(queue, 59)
	check(not queue.samples[0], "Read a sensor early")
	simulate(queue, 1)
	check(
		queue.samples[0] and chip.choose(bot, foe, .98, true, timers, queue.samples) == 0,
		"Missed a change"
	)
	check(
		chip.choose(bot, foe, 2., true, timers, queue.samples) == -1,
		"Cached order lost range check"
	)
	bot.stamina = 59.
	check(
		chip.choose(bot, foe, .98, true, timers, queue.samples) == -1,
		"Cached order lost energy check"
	)
	bot.stamina = 100.
	timers[0] = 2.
	simulate(queue, 120)
	check(queue.checks[0] == 2 and queue.spent == 0., "Cooldown scheduled extra work")
	simulate(queue, 59)
	check(queue.checks[0] == 2 and queue.used_mhz == 0., "Cooldown was charged")
	timers[0] = 0.
	simulate(queue, 1)
	check(queue.checks[0] == 3, "Cooldown did not resume")
	var shared := board(1000, 2)
	shared.slots[1].poll_ms = 50
	check(
		shared.sensor_cost(S.ALWAYS, 1) == Program.SENSOR_MHZ[S.ALWAYS],
		"Slow rule subsidized fast rule"
	)


func load_test() -> void:
	var chip := board(50, 48)
	chip.slots[0].priority = 1
	chip.slots[47].priority = 100
	chip.slots[46].priority = 100
	var cpu := Scheduler.new(chip, 10)
	simulate(cpu, 1)
	check(cpu.checks[46] == 1 and cpu.checks[47] == 0 and cpu.checks[0] == 0, "Priority/tie lost")
	simulate(cpu, 1199)
	check(
		cpu.pending.size() <= 48 and Array(cpu.checks).min() > 0, "Queue duplicates or starvation"
	)
	check(cpu.delay > 0. and cpu.delay <= AI.B.CPU_MAX_DELAY, "No bounded overload penalty")
	print("Contention ", cpu.report(), ", least serviced ", Array(cpu.checks).min())
	bot.cpu_heat = 0.
	cpu = Scheduler.new(chip, 100)
	simulate(cpu, 360)
	check(bot.cpu_heat > 0. and cpu.delay > 0. and cpu.used_mhz <= 100.001, "Sustained overload")
	var hot := cpu.heat_rate
	print("Overloaded ", cpu.report())
	bot.cpu_heat = 98.99
	simulate(cpu, 120)
	check(bot.cpu_heat == 99. and not bot.disabled, "CPU alone caused KO")
	bot.cpu_heat = 99.9
	simulate(cpu, 1)
	check(bot.cpu_heat == 99.9, "CPU cap cooled existing damage")
	bot.cpu_heat = 0.
	var cool := board(1000, 48)
	check(cool.load_mhz() == 29, "Fractional load rounded per row")
	var slow := Scheduler.new(cool, 100)
	simulate(slow, 360)
	check(
		(
			slow.rate > 0.
			and slow.used_mhz > 0.
			and slow.delay < cpu.delay
			and slow.heat_rate < hot
			and slow.pending.is_empty()
		),
		"Slow checks gave no relief"
	)
	print("Spaced out ", slow.report())
	var guard := board(100)
	guard.slots[0].sensor = S.GUARD
	var adaptive := Scheduler.new(guard, 100)
	foe.guarding = false
	simulate(adaptive, 120)
	var miss := adaptive.used_mhz
	foe.guarding = true
	simulate(adaptive, 120)
	check(miss < adaptive.used_mhz, "False condition cost the same as true")
	print("Guard load ", miss, " -> ", adaptive.used_mhz, " MHz")
	foe.guarding = false
	var eco := Loadout.Rack.new()
	eco.put(0, Loadout.Rack.ECO)
	var efficient := Scheduler.new(guard, 100, eco)
	simulate(efficient, 120)
	check(efficient.used_mhz < miss, "Eco did not reduce work")


func saves() -> void:
	var chip := Program.new()
	var old := chip.data()
	for slot in old.rules:
		slot.erase("poll_ms")
	var decoded := Program.from_data(JSON.parse_string(JSON.stringify(old)))
	check(
		decoded and decoded.slots == chip.slots and decoded.load_mhz() == 59, "9.20.1 compatibility"
	)
	for invalid in [null, 0, false, 50.5, 75, "50", 1001]:
		old.rules[0].poll_ms = invalid
		check(not Program.from_data(old), "Invalid poll accepted")
	stage.open_editor()
	var editor = stage.editor
	editor.show_page(true)
	editor.install()
	editor.pages[7].pressed.emit()
	editor.focus_slot(47)
	editor.poll.item_selected.emit(4)
	editor.focus_slot(0)
	check(editor.poll.get_selected_id() == 100, "Interval leaked between rows")
	editor.focus_slot(47)
	check(editor.poll.get_selected_id() == 50, "Editor lost selection")
	editor.confirm()
	var p = Loadout.load_pair(path)[0].make_chip()
	check(p.slots[47].poll_ms == 50, "Lost poll on disk")
	var library := Library.new(path + ".library")
	check(
		(
			library.store("Темп", p) == OK
			and Library.new(path + ".library").fetch(0).slots[47].poll_ms == 50
		),
		"Library roundtrip"
	)
	stage.start_bout(54)
	stage.judge.phase = stage.Phase.FIGHT
	stage.training = true
	for i in 63:
		stage._physics_process(DT)
	stage.update_panel(0)
	check(
		(
			stage.panels[0].telemetry.is_visible_in_tree()
			and stage.panels[0].telemetry.text.contains("МГц")
		),
		"No training load"
	)
	stage.training = false
	stage.update_panel(0)
	check(not stage.panels[0].telemetry.is_visible_in_tree(), "Leaked telemetry")
	stage.start_brains()
	check(
		stage.brains[0].cpu.now == 0. and stage.brains[0].cpu.pending.is_empty(),
		"Stale jobs in new round"
	)
	print("Saved intervals, validation, editor, HUD and new round OK")


func run() -> void:
	timers.resize(Program.SIZE)
	timers.fill(0.)
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = path
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	bot = stage.rig
	foe = stage.rival
	periods()
	load_test()
	saves()
	for suffix in ["", ".library"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	quit(int(failed))
