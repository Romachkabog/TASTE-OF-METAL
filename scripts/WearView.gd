extends Node3D

# Live, slow motion, seeking and MP4 all draw the same recorded sample.
# No random stream, real-time clock, simulated particles or extra colliders.
const Tape = preload("res://scripts/MatchTape.gd")
const Metal = preload("res://scripts/ScuffedMetal.gdshader")
const Steam = preload("res://scripts/Vent.gdshader")
# Index into Tape.ZONES for each link in Tape.PARTS.
const ZONE := [1, 1, 0, 2, 2, 3, 3, 4, 4, 4, 5, 5, 5]
const SOURCES := [2, 1, 4, 6, 8, 11]
const PLUME := Color("#52565e")
const VAPOUR := Color("#cef4ff")
const ARC := Color("#45cfff")
const EMBER := Color("#ffb63e")


class Finish:
	var link: Node3D
	var inverse: Transform3D
	var mesh: MeshInstance3D
	var clean: StandardMaterial3D
	var damaged: ShaderMaterial
	var lamp: StandardMaterial3D


var tape: Tape
var panels: Array = []
var lamps: Array = []
var limits: Array = []
var peaks := PackedInt32Array()
var puffs: Array[MeshInstance3D] = []
var streaks: Array[MeshInstance3D] = []
var used_puffs := 0
var used_streaks := 0
var sample_id := -1
var round_start := 0


func clear() -> void:
	tape = null
	panels.clear()
	lamps.clear()
	limits.clear()
	sample_id = -1
	used_puffs = 0
	used_streaks = 0
	hide_unused()


func bind_links(record: Tape, links: Array) -> void:
	clear()
	tape = record
	for kit in tape.kits:
		var hp: Dictionary = kit.capacity()
		for zone in Tape.ZONES:
			limits.append(hp[zone])
	peaks.resize(Tape.WIDTH)
	peaks.fill(-1)
	for link in links:
		var group: Array[Finish] = []
		panels.append(group)
		lamps.append([])
		if not link:
			continue
		for mesh: MeshInstance3D in link.find_children("*", "MeshInstance3D", true, false):
			var paint := mesh.material_override as StandardMaterial3D
			if not paint or not mesh.has_meta("slot"):
				continue
			var entry := Finish.new()
			entry.link = link
			entry.mesh = mesh
			entry.clean = paint
			if paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				entry.lamp = paint.duplicate()
				mesh.material_override = entry.lamp
				lamps[-1].append(entry)
			else:
				group.append(entry)


func finish_metal(entry: Finish, index: int, peak: int, mark: Dictionary) -> void:
	if peak == 0:
		entry.mesh.material_override = entry.clean
		return
	if not entry.damaged:
		var mat := ShaderMaterial.new()
		mat.shader = Metal
		mat.set_shader_parameter("paint", entry.clean.albedo_color)
		if entry.clean.albedo_texture:
			mat.set_shader_parameter("finish_texture", entry.clean.albedo_texture)
		mat.set_shader_parameter("metal", entry.clean.metallic)
		mat.set_shader_parameter("base_roughness", entry.clean.roughness)
		mat.set_shader_parameter("pattern", float(index) * 1.71)
		# Stop at the moving link, excluding the robot and world transforms.
		var part: Node3D = entry.mesh
		var local := Transform3D.IDENTITY
		while part != entry.link:
			local = part.transform * local
			part = part.get_parent()
		mat.set_shader_parameter("link_from_mesh", local)
		entry.damaged = mat
		entry.inverse = local.affine_inverse()
	var origin := Vector3(100, 100, 100)
	if not mark.is_empty():
		origin = entry.inverse * mark.local
	entry.damaged.set_shader_parameter("hit_local", origin)
	entry.damaged.set_shader_parameter("wear", peak / 255.)
	entry.mesh.material_override = entry.damaged


func display(frame: int) -> void:
	if not tape or frame == sample_id or frame < 0 or frame >= tape.board.size():
		return
	sample_id = frame
	round_start = tape.rounds[int(tape.board[frame].x)]
	used_puffs = 0
	used_streaks = 0
	for side in 2:
		var offset := (frame * 2 + side) * Tape.SURFACE_STRIDE
		var data := (frame * 2 + side) * Tape.STRIDE
		var flags := tape.surfaces[offset + 6]
		var heat := tape.telemetry[data + 7]
		for z in Tape.ZONES.size():
			var hp := tape.telemetry[data + z]
			var ratio: float = hp / limits[side * 6 + z]
			var fault := bool(flags & (1 << z))
			var index: int = side * ZONE.size() + SOURCES[z]
			if not (tape.masks[int(tape.board[frame].x)] & (1 << index)):
				continue
			if ratio <= .30:
				plume(index, PLUME, 1. - ratio * 1.5, z)
			if fault or ratio <= .50:
				burst(index, fault, ratio, z)
			if hp > 0 and ((z == 0 and heat >= 75.) or (z == 1 and flags & Tape.HOT)):
				plume(index, VAPOUR, .82, z)
		for j in ZONE.size():
			var index := side * ZONE.size() + j
			var z: int = ZONE[j]
			var peak := tape.surfaces[offset + z]
			var mark: Dictionary = tape.dents.get(index, {})
			if not mark.is_empty() and mark.at > frame:
				mark = {}
			var key := peak + (256 if not mark.is_empty() else 0)
			var ratio: float = tape.telemetry[data + z] / limits[side * 6 + z]
			var fault := bool(flags & (1 << z))
			for entry: Finish in lamps[index]:
				if not is_instance_valid(entry.mesh):
					continue
				var color := entry.clean.albedo_color
				if z == 0:
					color = color.lerp(Color("#ff2916"), smoothstep(25., 85., heat))
				var flicker := (frame + index * 11) % 42
				if (
					ratio <= 0
					or fault
					or (ratio <= .15 and (flicker < 5 or flicker in [9, 10, 14]))
				):
					color = Color("#171419")
				entry.lamp.albedo_color = color
			if key != peaks[index]:
				for entry: Finish in panels[index]:
					if is_instance_valid(entry.mesh):
						finish_metal(entry, index, peak, mark)
				peaks[index] = key
	hide_unused()


func pooled(smoke: bool) -> MeshInstance3D:
	var pool := puffs if smoke else streaks
	var id := used_puffs if smoke else used_streaks
	if id == pool.size():
		var item := MeshInstance3D.new()
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if smoke:
			item.mesh = QuadMesh.new()
			var mat := ShaderMaterial.new()
			mat.shader = Steam
			item.material_override = mat
		else:
			var box := BoxMesh.new()
			box.size = Vector3.ONE
			item.mesh = box
			var glow := StandardMaterial3D.new()
			glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			item.material_override = glow
		pool.append(item)
		add_child(item)
	if smoke:
		used_puffs += 1
	else:
		used_streaks += 1
	pool[id].show()
	return pool[id]


func hide_unused() -> void:
	for i in range(used_puffs, puffs.size()):
		puffs[i].hide()
	for i in range(used_streaks, streaks.size()):
		streaks[i].hide()


func vent(index: int, age: int) -> Vector3:
	var id := maxi(round_start, sample_id - age) * Tape.WIDTH + index
	var q := tape.rotations[id]
	var side := -1. if index >= ZONE.size() else 1.
	var local := Vector3(0, .08, side * .075)
	match index % ZONE.size():
		1:
			local = Vector3(-.18, .13, side * .13)
		2:
			local = Vector3(-.10, .09, side * .09)
		4, 8:
			local.z = -.125
		6, 11:
			local.z = .125
	return tape.positions[id] + Quaternion(q.x, q.y, q.z, q.w) * local


# Reject particles born before the damage, a restart or a round cut.
func emitting(index: int, age: int, zone: int, effect: Color) -> bool:
	var frame := sample_id - age
	if frame < round_start:
		return false
	var side := int(index >= ZONE.size())
	var data := (frame * 2 + side) * Tape.STRIDE
	var flags := tape.surfaces[(frame * 2 + side) * Tape.SURFACE_STRIDE + 6]
	if effect == VAPOUR:
		return tape.telemetry[data + 7] >= 75. if zone == 0 else bool(flags & Tape.HOT)
	var fault := bool(flags & (1 << zone))
	if effect == ARC:
		return fault
	var ratio: float = tape.telemetry[data + zone] / limits[side * 6 + zone]
	return ratio <= .30 if effect == PLUME else (not fault and ratio <= .50)


func plume(index: int, tint: Color, strength: float, zone: int) -> void:
	var steam := tint == VAPOUR
	var cycle := 24 if steam else 48
	for n in 6:
		var age := (sample_id + index * 13 + n * (cycle / 6)) % cycle
		if not emitting(index, age, zone, tint):
			continue
		var t := float(age) / cycle
		var pos := vent(index, age)
		var drift := sin(index * 2.3 + n * 3.8 + sample_id * .054)
		pos.y += t * (.45 if steam else .59)
		pos.x += drift * (.02 + t * .09)
		pos.z += cos(index + n) * t * .12
		if steam:
			pos.x += (-1. if index < ZONE.size() else 1.) * t * .25
		var item := pooled(true)
		var diameter := (.12 + .38 * t) * (1. if zone == 1 else .87)
		item.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * diameter), pos)
		item.material_override.set_shader_parameter("tint", Color(tint, strength * (1. - t)))


func burst(index: int, broken: bool, ratio: float, zone: int) -> void:
	var period := 16 if broken else (28 if ratio <= .15 else 73)
	var tick := sample_id + 17 * index
	for n in 7 if broken else 5:
		var age := (tick + n * 2) % period
		if age >= 12 or not emitting(index, age, zone, ARC if broken else EMBER):
			continue
		var t := age / float(Tape.FPS)
		var angle := index + n * 2.4 + floori((tick + n * 2) / float(period)) * 1.63
		var velocity := Vector3(cos(angle), sin(angle * 2.) + .42, sin(angle)) * (1.4 + n * .12)
		var pos := vent(index, age) + velocity * t + Vector3.DOWN * 4.9 * t * t
		if pos.y <= .01:
			continue
		var item := pooled(false)
		var basis := Basis.looking_at(velocity + Vector3.DOWN * 9.8 * t)
		var size := Vector3(.017, .017, .098) * (1. - t * 3.5) * (1.35 if broken else 1.)
		item.transform = Transform3D(basis.scaled_local(size), pos)
		item.material_override.albedo_color = Color.WHITE if age < 3 else (ARC if broken else EMBER)
