extends SceneTree

const Profile = preload("res://scripts/ChipLoadout.gd")
const Program = Profile.Program
const AI = preload("res://scripts/BoxerAI.gd")
const Library = preload("res://scripts/ChipLibrary.gd")
const Garage = preload("res://scripts/Garage.gd")
const Action = Program.Action
const Sensor = Program.Sensor
var path := "user://chip_core_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func rules() -> void:
	var bot = stage.rig
	var foe = stage.rival
	var chip := Program.new()
	check(chip.slots.size() == 48 and chip.load_mhz() == 59, "Unexpected base chip")
	chip.style.values = [2, 1, 1, 2, 1]
	check(chip.load_mhz() == 66 and chip.title() == "Своя схема", "Passive cost")
	chip.slots[47] = Program.rule(Sensor.ALWAYS, Action.ADAPT, 100)
	chip.slots[47].cooldown = 20
	var brain := AI.new(11, chip)
	brain.wait_time = 0.
	brain.reaction = 0.
	brain.orbit_delay = 0.
	brain.circle(bot, foe, .98, .01)
	check(bot.sidestep < 0., "Preferred flank")
	brain.decide(bot, foe, 1. / 120.)
	check(brain.activations[47] == 1 and brain.timers[47] == 2., "Last slot not used")
	check(
		bot.attacking and bot.hand == "L" and not bot.high_target and not bot.low_target,
		"Style not applied to attack"
	)
	check(brain.exiting and brain.next_hand == "L", "One strike limit")
	check(chip.choose(bot, foe, .98, true, brain.timers) == 4, "Cooldown fallback")
	bot.reset(false)
	brain.launch(bot, foe, Action.HEAD)
	check(bot.high_target, "Automatic aim overrode explicit target")
	bot.stamina = 70.
	var rest := Program.new()
	rest.slots[47] = Program.rule(Sensor.ALWAYS, Action.REST, 100)
	check(rest.choose(bot, foe, .98, false) != 47, "Unnecessary rest")
	rest.style.values[Program.Style.REST] = 2
	check(rest.choose(bot, foe, .98, false) == 47, "Recovery threshold")
	for slot in chip.slots:
		slot.enabled = true
	check(chip.active_count() == 48 and chip.delay() > 0., "Full board or throttle")
	var decoded := Program.from_data(JSON.parse_string(JSON.stringify(chip.data())))
	check(decoded and decoded.data() == chip.data(), "48 rules round trip")
	for bad in [[1], [1, 1, 1, 1, 3], [0, 0, 1.5, 0, 0], [false, 0, 0, 0, 0]]:
		var data := chip.data()
		data.style = bad
		check(not Program.from_data(data), "Invalid style accepted")
	print("Checked all eight pages, CPU, timers, five preferences and explicit orders")


func migration() -> void:
	var old := Profile.new(6)
	old.kit = Profile.Kit.new(true)
	old.kit.title = "Юпитер"
	old.modules.put(0, Profile.Rack.MEMORY)
	old.equip(1, 7)
	old.equip(2, 8)
	var data := old.data()
	for key in ["custom", "second", "third"]:
		data[key] = data[key].rules.slice(0, 18)
		data[key][0].priority = 1
	var archive := []
	archive.resize(10)
	archive[9] = data
	Profile.write_data(archive, path + ".v4.garage")
	Profile.write_data([data, data], path + ".v4")
	var source := FileAccess.get_file_as_string(path + ".v4")
	var pair := Profile.load_pair(path + ".v4")
	var from_garage = Garage.read_archive(path + ".v4")[9]
	for robot in [pair[0], pair[1], from_garage]:
		check(
			robot.kit.data() == old.kit.data() and robot.pack() == [6, 7, 8], "Lost chassis or pack"
		)
		for i in 3:
			check(robot.designs[i].data() == Program.new(i).data(), "Legacy program carried over")
	pair[0].designs[2].style.values[0] = 3
	check(Profile.save_pair(pair, path) == OK, "Save v5")
	check(FileAccess.get_file_as_string(path + ".v4") == source, "Modified old file")
	var saved := Profile.load_pair(path)
	check(
		saved[0].designs[2].style.values[0] == 3 and saved[1].designs[2].style.cost() == 0,
		"Design isolation"
	)
	print("Checked legacy garage, chassis, memory module and v5 designs")


func archive() -> void:
	var file := path + ".archive"
	var db := Library.new(file)
	var chip := Program.new()
	check(db.store("  ", chip) == ERR_INVALID_PARAMETER, "Empty name")
	for i in Library.LIMIT:
		chip.slots[47].priority = i + 1
		check(db.store("Схема %d" % i, chip) == OK, "Library write")
	check(db.store("Лишняя", chip) != OK, "Over capacity")
	db = Library.new(file)
	var copy := db.fetch(0)
	copy.slots[47].priority = 99
	check(
		db.fetch(0).slots[47].priority == 1 and db.fetch(49).slots[47].priority == 50,
		"Library aliases"
	)
	check(db.store(" схема 0 ", copy) == ERR_ALREADY_EXISTS, "Overwrite without confirmation")
	check(
		db.store("схема 0", copy, true) == OK and db.fetch(0).slots[47].priority == 99, "Overwrite"
	)
	check(db.erase(0) == OK and Library.new(file).entries.size() == 49, "Delete")
	var damaged := chip.data()
	damaged.style[0] = 100
	Profile.write_data([{"title": "Брак", "chip": damaged}], file)
	var original := FileAccess.get_file_as_string(file)
	db = Library.new(file)
	check(
		(
			db.damaged
			and db.store("Схема", chip) != OK
			and FileAccess.get_file_as_string(file) == original
		),
		"Damaged file replaced"
	)
	print("Checked 50 library entries, deep copies, overwrite, deletion and bad files")


func board() -> void:
	stage.open_editor()
	var editor = stage.editor
	editor.show_page(true)
	editor.pages[7].pressed.emit()
	check(editor.rows[47].grip.visible and not editor.rows[0].grip.visible, "Eighth page")
	editor.bench_button.pressed.emit()
	var w = editor.workbench
	w.change(2, 0)
	w.title.text = "Корпус"
	w.save_button.pressed.emit()
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	check(
		editor.visible and not w.visible and editor.program.style.cost() == 0,
		"Escape leaked changes"
	)
	editor.open_workbench()
	w.choose(0)
	w.load_button.pressed.emit()
	check(w.draft.style.cost() == 0, "Unchecked load")
	w.load_button.pressed.emit()
	w.confirm()
	check(
		editor.program.style.cost() == 2 and stage.loadouts[0].custom.style.cost() == 0,
		"Draft leaked"
	)
	editor.install()
	editor.confirm()
	var pair := Profile.load_pair(path)
	check(
		pair[0].make_chip().style.cost() == 2 and pair[0].pack().size() == 2,
		"Equipped chip not saved"
	)
	editor.open(pair, [], [true, true], 1)
	editor.show_page(true)
	editor.open_workbench()
	check(
		(
			w.save_button.disabled
			and w.library.erase(0) != OK
			and w.library.fetch(0).style.cost() == 2
		),
		"PvP modified library"
	)
	w.hide()
	stage.close_editor()
	print("Checked editor isolation, Escape, loading a copy and read-only PvP")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = path
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.rig.position.x = -.49
	stage.rival.position.x = .49
	for i in 65:
		await physics_frame
	rules()
	migration()
	archive()
	board()
	for suffix in ["", ".archive", ".v4", ".v4.garage", ".library"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	quit(1 if failed else 0)
