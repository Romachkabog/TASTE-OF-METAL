extends SceneTree

const Profile = preload("res://scripts/ChipLoadout.gd")
const Plan = Profile.Coach
const P = Profile.Program
const Library = preload("res://scripts/ChipLibrary.gd")
const Garage = preload("res://scripts/Garage.gd")
var path := "user://coach_check_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var failed := false
var stage


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func click(item: Control) -> void:
	var point := item.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	for down in [true, false]:
		event.pressed = down
		root.push_input(event)


func plans() -> void:
	var patterns := []
	for i in 8:
		var plan := Plan.new(P.new())
		plan.select(i)
		var chip := plan.build()
		check(chip.active_count() == 6 and chip.load_mhz() <= 88, "Unusable starter chip")
		check(chip.choose(stage.rig, stage.rival, .98, true) >= 0, "Missing close attack")
		check(chip.slots not in patterns, "Duplicate plans")
		patterns.append(chip.slots)
		var saved := P.from_data(JSON.parse_string(JSON.stringify(chip.data())))
		check(saved and Plan.new(saved).build().data() == chip.data(), "Coach round trip")
		for knob in 4:
			plan.select(i)
			plan.tuning[knob] = 0
			var low := plan.build()
			plan.tuning[knob] = 4
			var high := plan.build()
			check(low.slots != high.slots and P.from_data(high.data()) != null, "Inactive slider")
			if knob == 1:
				check(high.load_mhz() > low.load_mhz(), "Frequent guard was free")
		print(Plan.NAMES[i], " ", chip.load_mhz(), " MHz")
	var outboxer := Plan.new(P.new(4)).build()
	check(outboxer.slots[4].priority > outboxer.slots[0].priority, "Guard always overrides bounce")
	var old := P.new(2)
	check(
		Plan.new(old).build().active_count() == 6 and old.active_count() == 7,
		"Extra stock rule or source mutated"
	)


func overrides() -> void:
	var original := P.new()
	original.style.values = [3, 1, 1, 2, 2]
	original.slots[47].priority = 99
	original.slots[47].enabled = true
	original.slots[18].threshold = 17
	var plan := Plan.new(original)
	plan.select(7)
	var chip := plan.build()
	check(plan.rows == [19, 20, 21, 22, 23, 24], "Used a nonblank legacy row")
	for i in P.SIZE:
		if i not in plan.rows:
			check(original.slots[i] == chip.slots[i], "Changed manual rule")
	chip.slots[19].poll_ms = 1000
	chip.slots[20].enabled = false
	chip.move_rule(19, 43)
	chip.move_rule(47, 1)
	var before := chip.copy()
	plan = Plan.new(chip)
	check(plan.locked == [0, 1] and not plan.can_adjust(1), "Manual guard not protected")
	plan.select(0)
	var changed := plan.build()
	check(
		changed.style.values == original.style.values and chip.data() == before.data(),
		"Changed source or passive style"
	)
	check(
		(
			changed.slots[44] == before.slots[44]
			and not changed.slots[20].enabled
			and changed.slots[1] == original.slots[47]
		),
		"Lost moved or disabled row"
	)
	check(changed.coach.rows[0] == -1 and changed.coach.rows[1] == -1, "Lost protection")
	var library := Library.new(path + ".library")
	check(library.store("Фланг", changed) == OK, "Save library")
	var restored := Library.new(path + ".library").fetch(0)
	var reloaded := Plan.new(restored)
	check(
		reloaded.locked == [0, 1] and reloaded.build().data() == changed.data(),
		"Library lost protected roles"
	)
	var raw := changed.data()
	raw.coach.rows = [0, 0, 0, 0, 0, 0]
	var safe := P.from_data(raw)
	check(
		safe and safe.coach.is_empty() and safe.slots == changed.slots,
		"Invalid metadata affected program"
	)
	for slot in original.slots:
		slot.enabled = true
	check(Plan.new(original).build() == null, "Overwrote full custom chip")
	print("Checked legacy rules, moves, disabled rows, metadata, style, library and full chip")


func controls() -> void:
	var e = stage.editor
	var c = e.coach
	press(KEY_C)
	await process_frame
	click(e.coach_tab)
	await process_frame
	check(c.visible and c.cards.size() == 8 and c.sliders.size() == 4, "Coach unreachable")
	click(c.cards[4])
	c.sliders[1].grab_focus()
	press(KEY_LEFT)
	check(c.plan.tuning[1] == 2 and c.preview.slots[0].priority == 79, "Keyboard adjustment")
	click(c.restore)
	check(c.plan.tuning == Plan.DEFAULTS[4], "Reset")
	press(KEY_ESCAPE)
	check(e.visible and not c.visible and e.program.coach.is_empty(), "Esc applied a preview")
	click(e.coach_tab)
	click(c.tabs[1])
	click(c.cards[3])
	click(c.inspect)
	check(e.builder.visible and e.design == 1 and e.program.coach.kind == 3, "Switch to rules")
	e.edit(47, 5, "threshold")
	e.move_slot(5, 12)
	click(e.coach_tab)
	click(c.cards[6])
	click(c.start)
	check(
		(
			e.gallery.visible
			and e.selected_profile.choice == 7
			and e.selected_profile.pack().size() == 2
		),
		"Invalid pack"
	)
	check(stage.loadouts[0].choice == 0, "Unconfirmed coach leaked")
	click(e.apply_button)
	var pair := Profile.load_pair(path)
	var p: Profile = pair[0]
	check(
		p.display_chip(7).contains(Plan.NAMES[6]) and p.designs[1].slots[12].threshold == 47,
		"Lost edit or name"
	)
	check(p.designs[0].coach.is_empty() and pair[1].custom.coach.is_empty(), "Sibling leaked")
	p.kit = Profile.Kit.new()
	var records: Array = []
	records.resize(10)
	records[0] = p.data()
	Profile.write_data(records, path + ".garage")
	check(
		Garage.read_archive(path)[0].make_chip().data() == p.make_chip().data(),
		"Lost coach in garage"
	)
	e.open(pair, [], [true, true], 1)
	click(e.coach_tab)
	check(not e.tabs[0].visible and c.profile == e.drafts[1], "Leaked private profile")
	click(c.cards[1])
	click(c.start)
	check(e.drafts[0].data() == pair[0].data(), "PvP changed another corner")
	press(KEY_ESCAPE)
	stage.start_bout(44)
	check(stage.brains[0].program.data() == p.make_chip().data(), "AI uses a different program")
	print("Coach buttons, keyboard, cancel, storage, PvP and live AI checked")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = path
	root.add_child(stage)
	current_scene = stage
	await process_frame
	plans()
	overrides()
	await controls()
	for suffix in ["", ".garage", ".library"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	quit(int(failed))
