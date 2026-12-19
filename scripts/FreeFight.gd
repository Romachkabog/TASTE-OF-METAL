extends RefCounted

# A roster selection is a copy. Editing an invited fighter never edits the
# permanent corner or the library slot from which it was invited.
const Loadout = preload("res://scripts/ChipLoadout.gd")
const Rack = Loadout.Rack
const PRESETS := [
	[
		"Клёпка",
		[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
		5,
		4,
		{0: Rack.RESERVE, 5: Rack.QUICK, 8: Rack.GLIDE}
	],
	[
		"Игла",
		[1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
		4,
		2,
		{0: Rack.TURBO, 2: Rack.FLOW, 5: Rack.SPRING, 7: Rack.SPRING}
	],
	["Шатун", [2, 2, 2, 2, 2, 2, 2, 2, 2, 2], 0, 5, {0: Rack.READ, 1: Rack.PARRY, 3: Rack.PATCH}],
	[
		"Фантом",
		[3, 3, 1, 3, 1, 3, 3, 3, 3, 3],
		2,
		4,
		{0: Rack.READ, 1: Rack.CABLE, 4: Rack.PULSE, 7: Rack.COIL}
	],
	["Барон", [4, 4, 2, 4, 2, 4, 4, 4, 4, 4], 3, 0, {0: Rack.ECO, 3: Rack.BREAKER, 6: Rack.ANCHOR}],
	[
		"Гром",
		[5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
		1,
		3,
		{0: Rack.LINER, 2: Rack.DRILL, 3: Rack.PUSH, 5: Rack.STANCE}
	],
]
const DEFAULTS := ["Янтарь", "Рубин"]
var archive: Array
var selection := [0, 0]
var guests := [null, null]


static func preset(index: int) -> Loadout:
	var data: Array = PRESETS[index]
	var profile := Loadout.new(data[2])
	var kit := Loadout.Kit.new()
	kit.models = data[1].duplicate()
	kit.title = data[0]
	profile.kit = kit
	profile.equip(1, data[3])
	for socket in data[4]:
		var accepted := profile.modules.put(socket, data[4][socket])
		assert(accepted)
	return profile


static func title(profile: Loadout, side: int) -> String:
	return profile.kit.title if profile.kit and profile.kit.title else DEFAULTS[side]


func ids() -> Array:
	var result := range(PRESETS.size() + 1)
	for i in archive.size():
		if archive[i]:
			result.append(PRESETS.size() + 1 + i)
	return result


func choose(side: int, id: int) -> void:
	if id not in ids():
		return
	selection[side] = id
	if id == 0:
		guests[side] = null
	elif id <= PRESETS.size():
		guests[side] = preset(id - 1)
	else:
		guests[side] = archive[id - 1 - PRESETS.size()].copy()


func pair(home: Array) -> Array:
	return [guests[0] if guests[0] else home[0], guests[1] if guests[1] else home[1]]


func save(home: Array, edits: Array, path: String) -> Error:
	var updated := home.duplicate()
	for i in 2:
		if not guests[i] and home[i].data() != edits[i].data():
			updated[i] = edits[i]
	if updated != home:
		var error := Loadout.save_pair(updated, path)
		if error != OK:
			return error
	for i in 2:
		if guests[i]:
			guests[i] = edits[i].copy()
		else:
			home[i] = edits[i]
	return OK
