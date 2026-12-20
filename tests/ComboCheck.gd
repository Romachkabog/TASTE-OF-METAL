extends SceneTree

const Profile = preload("res://scripts/ChipLoadout.gd")
const P = Profile.Program
const A = P.Action
const Run = preload("res://scripts/ComboRun.gd")
const Library = preload("res://scripts/ChipLibrary.gd")
const AI = preload("res://scripts/BoxerAI.gd")
var path := "user://combo_check_%d.json" % Time.get_ticks_usec()
var failed := false
var stage


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func storage() -> void:
	var chip := P.new()
	var old := chip.data()
	for row in old.rules:
		row.erase("combo")
	check(P.from_data(old).data() == chip.data(), "Legacy single action changed")
	var moves := [A.BLOCK, A.JAB, A.CROSS, A.RIBS, A.BACK, A.CUT, A.HOOK, A.DASH, A.REST, A.BOUNCE]
	for i in 12:
		chip.put_combo(i + 1, P.sequence("Серия %d" % i, moves))
		chip.assign_combo(i, i + 1)
	var before := chip.data()
	var loaded := P.from_data(JSON.parse_string(JSON.stringify(before)))
	check(loaded != null and loaded.data() == before, "12 x 10 roundtrip")
	var library := Library.new(path + ".library")
	check(library.store("Комбо", chip) == OK, "Save library")
	check(Library.new(path + ".library").fetch(0).data() == before, "Read library")
	var bad := chip.data()
	bad.combos[0].moves.append(A.BACK)
	check(P.from_data(bad) == null, "11th action accepted")
	bad = chip.data()
	bad.combos[0].moves[1] = 999
	check(P.from_data(bad) == null, "Bad action accepted")
	bad = chip.data()
	bad.combos[0] = {}
	check(P.from_data(bad) == null, "Dangling combo accepted")
	chip.assign_combo(41, 1)
	chip.put_combo(1, P.sequence("Двойка", [A.JAB, A.CROSS]))
	check(chip.slots[41].action == A.JAB and chip.slots[0].action == A.JAB, "Shared reference")
	chip.put_combo(1, {})
	check(
		chip.slots[41].combo == 0 and chip.slots[0].combo == 0 and chip.slots[0].action == A.JAB,
		"Detach removed combo"
	)
	check(loaded.data() == before, "Copies alias each other")
	print("Checked 12 x 10, library, malformed data, sharing and legacy chips")


func interrupts() -> void:
	var bot: P.Rig = stage.rig
	var foe: P.Rig = stage.rival
	var r := Run.new()
	var plan := P.sequence("Двойка", [A.JAB, A.CROSS])
	for event in [P.Rig.Outcome.BLOCKED, P.Rig.Outcome.MISSED]:
		bot.outcome = event
		r.start(0, plan, bot)
		r.update(bot, foe, .1, false)
		check(not r.active, "Impact should break combo")
		plan.block = false
		plan.miss = false
		r.start(0, plan, bot)
		r.update(bot, foe, .1, false)
		check(r.active, "Ignored impact options")
		plan.block = true
		plan.miss = true
	bot.outcome = P.Rig.Outcome.NONE
	r.start(0, plan, bot)
	bot.faults[&"ArmL"] = true
	r.update(bot, foe, .1, false)
	check(not r.active, "Drive failure")
	bot.faults.clear()
	r.start(0, plan, bot)
	bot.stamina = 19.
	r.update(bot, foe, .1, false)
	check(not r.active, "Low stamina")
	bot.stamina = 100.
	var chip := P.new()
	for row in chip.slots:
		row.enabled = false
	chip.slots[0] = P.rule(P.Sensor.ALWAYS, A.LEFT, 61)
	chip.slots[0].cooldown = 10
	chip.slots[0].next_state = 2
	chip.slots[0].state = 1
	chip.put_combo(1, P.sequence("Фланг", [A.LEFT, A.RIGHT]))
	chip.assign_combo(0, 1)
	var brain := AI.new(33, chip)
	brain.reaction = 0.
	brain.decide(bot, foe, .01)
	brain.reaction = 0.
	brain.decide(bot, foe, .26)
	check(
		(
			brain.flanks == 2
			and brain.activations[0] == 1
			and brain.program.current_state == 2
			and brain.timers[0] > .6
		),
		"Charged card more than once or lost continuation"
	)
	chip.slots[1] = P.rule(P.Sensor.ALWAYS, A.BLOCK, 92)
	chip.slots[1].state = 2
	brain = AI.new(33, chip)
	brain.reaction = 0.
	brain.decide(bot, foe, .01)
	brain.reaction = 0.
	brain.decide(bot, foe, .26)
	check(
		brain.blocks == 1 and not brain.combo.active and brain.flanks == 1,
		"Higher priority ignored"
	)
	print("Checked interruptions, priority, cooldown and state transitions")


func editor() -> void:
	stage.menu.open_setup(true)
	stage.open_editor()
	var start: Vector3 = stage.rig.pelvis.global_position
	var space: RID = root.find_world_3d().space
	var e = stage.editor
	e.coach_tab.pressed.emit()
	e.coach.choose(4)
	e.coach.accept(false)
	e.focus_slot(1)
	e.install()
	e.series_button.pressed.emit()
	var menu = e.series
	menu.example(0)
	menu.preview()
	await physics_frame
	menu.hide()
	check(
		paused and PhysicsServer3D.space_is_active(space) and not menu.sim,
		"Interrupted preview left arena disabled"
	)
	check(e.program.slots[1].combo == 0 and e.program.combos[0].is_empty(), "Cancel wrote changes")
	e.open_series()
	menu.example(0)
	menu.append_move()
	menu.shift(3, -1)
	menu.erase_move(2)
	menu.toggle("miss")
	menu.reserve.value = 17
	menu.preview()
	for i in 550:
		await physics_frame
		if menu.sim.done:
			break
	check(menu.sim.done and menu.sim.brain.strikes >= 1, "Preview did not play")
	print("Open target: ", menu.sim.status)
	menu.toggle_guard()
	menu.preview()
	for i in 550:
		await physics_frame
		if menu.sim.done:
			break
	print("Guard target: ", menu.sim.status)
	check(menu.sim.done and menu.sim.brain.combo.finished == "Удар в блок", "Guard preview")
	menu.accept(true)
	check(
		(
			paused
			and PhysicsServer3D.space_is_active(space)
			and stage.rig.pelvis.global_position.is_equal_approx(start)
		),
		"Preview changed main ring or pause"
	)
	check(not menu.sim and e.program.slots[1].combo == 1, "Preview leaked or not applied")
	e.engineer_tab.pressed.emit()
	e.route_changed(2, 1)
	e.move_slot(1, 9)
	e.open_coach()
	e.coach.choose(3)
	e.coach.accept(false)
	check(
		e.program.slots[9].combo == 1 and e.program.slots[9].next_state == 2, "Coach erased series"
	)
	e.confirm()
	var user = Profile.load_pair(path)[0].make_chip()
	check(
		(
			user.slots[9].combo == 1
			and user.combos[0].moves == [A.JAB, A.CROSS, A.BOUNCE]
			and user.combos[0].reserve == 17
		),
		"Save or reorder failed"
	)
	print("Checked editor, cancellation, preview, Coach, Engineer and disk")


func run() -> void:
	storage()
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = path
	root.add_child(stage)
	current_scene = stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.rig.position.x = -.49
	stage.rival.position.x = .49
	for i in 65:
		await physics_frame
	interrupts()
	stage.queue_free()
	await process_frame
	stage = load("res://scenes/Main.tscn").instantiate()
	stage.save_path = path
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await editor()
	for suffix in ["", ".library"]:
		var file := ProjectSettings.globalize_path(path + suffix)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	quit(int(failed))
