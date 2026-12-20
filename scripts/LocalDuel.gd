extends RefCounted

# Seats follow players. The ring, tape and referee always use physical corners.
const Roster = preload("res://scripts/FreeFight.gd")
const Loadout = Roster.Loadout
var roster := Roster.new()
var home := []
var order := [0, 1]
var ready := [false, false]
var editing := -1
var pending := -1
var previous_id := 0
var previous: Loadout


func _init(pair: Array, archive: Array) -> void:
	roster.archive = archive
	for i in 2:
		var profile: Loadout = pair[i].copy()
		if profile.kit.title.is_empty():
			profile.kit.title = Roster.DEFAULTS[i]
		home.append(profile)
		roster.guests[i] = profile.copy()


func swap() -> void:
	if editing >= 0 or pending >= 0:
		return
	order.reverse()
	ready.reverse()
	roster.guests.reverse()
	roster.selection.reverse()


# Player 1 always goes first, including after switching corners.
func next_side() -> int:
	for player in 2:
		var side := order.find(player)
		if not ready[side]:
			return side
	return -1


func request(side: int) -> bool:
	if side < 0 or side != next_side() or pending >= 0 or editing >= 0:
		return false
	pending = side
	return true


func begin() -> bool:
	if pending < 0 or pending != next_side() or editing >= 0:
		return false
	editing = pending
	pending = -1
	previous_id = roster.selection[editing]
	previous = roster.guests[editing].copy()
	return true


func choose(side: int, id: int) -> void:
	if editing < 0 or side != editing or id not in roster.ids():
		return
	roster.choose(side, id)
	if id == 0:
		roster.guests[side] = home[order[side]].copy()


func apply(pair: Array) -> Error:
	if editing < 0:
		return ERR_UNAUTHORIZED
	roster.guests[editing] = pair[editing].copy()
	return OK


func finish(confirm: bool) -> void:
	if editing < 0:
		return
	if confirm:
		ready[editing] = true
	else:
		roster.selection[editing] = previous_id
		roster.guests[editing] = previous
	previous = null
	editing = -1


func can_start() -> bool:
	return pending < 0 and editing < 0 and not ready.has(false)


func title(side: int) -> String:
	return "И%d · %s" % [order[side] + 1, Roster.title(roster.guests[side], order[side])]
