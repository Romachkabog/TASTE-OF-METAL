class_name ChipLoadout
extends RefCounted

const Coach = preload("res://scripts/CoachPlan.gd")
const Kit = preload("res://scripts/RobotKit.gd")
const Program = preload("res://scripts/ChipProgram.gd")
const Rack = preload("res://scripts/ModuleRack.gd")
const FILE := "user://taste_of_metal_v5.json"
const V4 := "user://deadweight_chips_v4.json"
const V3 := "user://deadweight_chips_v3.json"
const PREVIOUS := "user://deadweight_chips_v2.json"
const CUSTOM := 6

const TOTAL := CUSTOM + 3
var preset_stances := []
var modules := Rack.new()
var reserves := [2, 4]
var designs: Array[Program] = []
# Keep the first personal design addressable by legacy saves and tools.
var custom: Program:
	get:
		return designs[0]
	set(value):
		designs[0] = value
var kit: Kit:
	set(value):
		kit = value
		modules.fit(value)
var choice: int


func _init(index := 0, design: Program = null) -> void:
	choice = index
	for i in CUSTOM:
		preset_stances.append(Program.Stance.new())
	designs = [design.copy() if design else Program.new(index), Program.new(1), Program.new(2)]
	normalize()


func normalize() -> void:
	var used := [choice]
	for i in reserves.size():
		if reserves[i] in used:
			for pick in TOTAL:
				if pick not in used:
					reserves[i] = pick
					break
		used.append(reserves[i])


func pack() -> Array:
	normalize()
	return ([choice] + reserves).slice(0, modules.capacity())


func equip(slot: int, id: int) -> void:
	if slot < 0 or slot >= modules.capacity() or id < 0 or id >= TOTAL:
		return
	normalize()
	var picks := [choice] + reserves
	var other := picks.find(id)
	if other >= 0:
		picks[other] = picks[slot]
	picks[slot] = id
	choice = picks[0]
	reserves = picks.slice(1)


func copy() -> ChipLoadout:
	var profile := new(choice, custom)
	profile.kit = kit.copy() if kit else null
	profile.reserves = reserves.duplicate()
	for i in CUSTOM:
		profile.preset_stances[i] = preset_stances[i].copy()
	profile.modules = Rack.decode(modules.slots, profile.kit)
	for i in [1, 2]:
		profile.designs[i] = designs[i].copy()
	return profile


func data() -> Dictionary:
	return {
		"choice": choice,
		"stances": preset_stances.map(func(item): return item.data()),
		"custom": custom.data(),
		"kit": kit.data() if kit else null,
		"reserves": reserves,
		"modules": modules.slots,
		"second": designs[1].data(),
		"third": designs[2].data()
	}


func cpu() -> int:
	return kit.clock() if kit else Program.B.CPU_CLOCK_MHZ


static func read_design(raw: Variant) -> Program:
	if raw is Array and raw.size() == Program.SIZE:
		return Program.decode(raw)
	return Program.from_data(raw)


static func decode(entry: Variant) -> ChipLoadout:
	if not entry is Dictionary or not Program.valid_index(entry.get("choice"), TOTAL):
		return null
	# Retire old 6/18-row user code as a unit, preserving the chassis and rack.
	var raw: Variant = entry.get("custom")
	var legacy: bool = raw is Array and raw.size() in [6, 18]
	var design := Program.new() if legacy else read_design(raw)
	if design == null:
		return null
	var profile := new(int(entry.choice), design)
	profile.kit = Kit.decode(entry.get("kit"))
	if entry.get("stances") is Array and entry.stances.size() == CUSTOM:
		for i in CUSTOM:
			profile.preset_stances[i].restore(entry.stances[i], Program.HAND_MOVES)
	profile.modules = Rack.decode(entry.get("modules"), profile.kit)
	if not legacy:
		for i in 2:
			var extra := read_design(entry.get(["second", "third"][i]))
			if extra:
				profile.designs[i + 1] = extra
	var picks: Variant = entry.get("reserves")
	if picks is Array and picks.size() == 2:
		for i in 2:
			if Program.valid_index(picks[i], TOTAL):
				profile.reserves[i] = int(picks[i])
	profile.normalize()
	return profile


static func chip_name(index: int) -> String:
	return "Чип %d" % (index - CUSTOM + 1) if index >= CUSTOM else Program.PRESETS[index]


func display_chip(index: int) -> String:
	if index >= CUSTOM:
		var plan := designs[index - CUSTOM].coach
		if not plan.is_empty():
			return "%d · %s" % [index - CUSTOM + 1, Coach.NAMES[plan.kind]]
	return chip_name(index)


func make_chip(index := -1) -> Program:
	var pick := choice if index < 0 else index
	if pick >= CUSTOM:
		return designs[pick - CUSTOM].copy()
	var chip := Program.new(pick)
	chip.stance = preset_stances[pick].copy()
	return chip


# Read legacy profiles in place. Writes always go to the current user directory.
static func save_source(path: String, suffix := "") -> String:
	if path == FILE:
		var versions := [FILE, V4, V3, PREVIOUS]
		if suffix.is_empty():
			versions.append(Program.FILE)
		var old_dir := OS.get_user_data_dir().get_base_dir().path_join("DEADWEIGHT")
		for folder in ["user://", old_dir]:
			for version in versions:
				var candidate: String = folder.path_join(version.get_file() + suffix)
				if FileAccess.file_exists(candidate):
					return candidate
	return path + suffix


static func load_pair(path := FILE) -> Array:
	var pair := [new(), new(2)]
	var source := save_source(path)
	if not FileAccess.file_exists(source):
		return pair
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
	if not data is Array or data.size() != 2:
		return pair
	for i in 2:
		var entry: Variant = data[i]
		if entry is Array:
			var design := read_design(entry)
			if design:
				var index := Program.PRESETS.find(design.title())
				pair[i] = new(CUSTOM if index < 0 else index, design)
		else:
			var profile := decode(entry)
			if profile:
				pair[i] = profile
	return pair


static func save_pair(pair: Array, path := FILE) -> Error:
	return write_data([pair[0].data(), pair[1].data()], path)


static func write_data(payload: Array, path: String) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(payload))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)
	)
