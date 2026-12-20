extends RefCounted

const Program = preload("res://scripts/ChipProgram.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")
const LIMIT := 50
const NAME_LENGTH := 26

var path: String
var entries: Array = []
var damaged := false
var read_only := false


func _init(file: String, locked := false) -> void:
	path = file
	read_only = locked
	if not FileAccess.file_exists(file):
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	# Never overwrite an unreadable or newer library with a partial list.
	damaged = true
	if not raw is Array or raw.size() > LIMIT:
		return
	var names := []
	for item in raw:
		if not item is Dictionary or not valid_name(item.get("title")):
			return
		if item.title.to_lower() in names or not Program.from_data(item.get("chip")):
			return
		names.append(item.title.to_lower())
	entries = raw
	damaged = false


func valid_name(title: Variant) -> bool:
	return (
		title is String
		and title == title.strip_edges()
		and not title.is_empty()
		and title.length() <= NAME_LENGTH
		and not title.contains("\n")
		and not title.contains("\r")
	)


func find(title: String) -> int:
	for i in entries.size():
		if entries[i].title.to_lower() == title.strip_edges().to_lower():
			return i
	return -1


func fetch(index: int) -> Program:
	return Program.from_data(entries[index].chip) if index >= 0 and index < entries.size() else null


func store(title: String, program: Program, replace := false) -> Error:
	title = title.strip_edges()
	if not valid_name(title) or not Program.from_data(program.data()):
		return ERR_INVALID_PARAMETER
	var next := entries.duplicate()
	var index := find(title)
	var item := {"title": title, "chip": program.data()}
	if index >= 0:
		if not replace:
			return ERR_ALREADY_EXISTS
		next[index] = item
	elif next.size() >= LIMIT:
		return ERR_OUT_OF_MEMORY
	else:
		next.append(item)
	return commit(next)


func erase(index: int) -> Error:
	if index < 0 or index >= entries.size():
		return ERR_INVALID_PARAMETER
	var next := entries.duplicate()
	next.remove_at(index)
	return commit(next)


func commit(next: Array) -> Error:
	if damaged or read_only:
		return ERR_UNAUTHORIZED
	var error := Loadout.write_data(next, path)
	if error == OK:
		entries = next
	return error
