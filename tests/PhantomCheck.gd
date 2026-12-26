extends "res://tests/GarageCheck.gd"

const Replay = preload("res://scripts/ReplayView.gd")
const Roster = preload("res://scripts/FreeFight.gd")
const Gloves = preload("res://tests/FistCheck.gd")


func run() -> void:
	var ring = stage()
	await process_frame
	ring.open_garage()
	var g = ring.garage
	var original: Dictionary = g.pair[0].data()
	click(g.phantom_button)
	check(g.exhibit.visible and g.exhibit.model_id == 3, "Missing Phantom stand")
	check(g.exhibit.stand.model.has_node("Head/Head_Lens"), "No optics")
	click(g.exhibit.stance)
	press(KEY_ESCAPE)
	check(g.pair[0].data() == original, "Inspection changed profile")
	click(g.phantom_button)
	click(g.exhibit.apply)
	var full := Kit.new()
	full.models.fill(3)
	check(g.kit.models == full.models and not g.kit.uses_riveter(Kit.CORE), "Wrong kit")
	g.pick_slot(Kit.ARM_L)
	g.pick_model(0)
	check(not g.preview.model.has_node("ArmL/ArmL_Plum"), "Replaced arm still present")
	check(g.preview.model.has_node("ForeL/Fist/FistL_Plum"), "Lost separate fist")
	g.finish(false)
	click(g.apply_button)
	check(Profile.load_pair(path)[0].kit.models == full.models, "Save and reload")
	ring.loadouts[0] = Roster.preset(3)
	ring.start_bout(44)
	var rig = ring.rig
	check(is_equal_approx(rig.total_mass, Roster.preset(3).kit.total()), "Roster mass")
	check(rig.has_node("Head/Head_Iris") and rig.has_node("Pelvis/Pelvis_Plum"), "Helmet or skirt")
	for side in ["L", "R"]:
		for part in ["Arm", "Fore", "Thigh", "Shin", "Foot"]:
			var key: String = part + side
			check(rig.has_node(key + "/" + key + "_Gunmetal"), "Roster missing " + key)
		for piece in rig.get_node("Foot" + side).get_children():
			if piece is MeshInstance3D:
				check(piece.get_aabb().position.y >= -.0601, "Boot below sole")
	var gloves := Gloves.new()
	gloves.inspect(rig.get_node("ForeL"), -1, "Phantom light")
	gloves.inspect(rig.get_node("ForeR"), 1, "Phantom medium")
	check(not gloves.failed, "Roster glove clearance")
	gloves.free()
	var live_skirt = rig.get_node("Pelvis/Skirt")
	check(live_skirt.is_physics_processing(), "Suspension inactive in bout")
	rig.live = true
	rig.guarding = true
	for i in 52:
		await physics_frame
	rig.guarding = false
	rig.begin_attack(true, false)
	for i in 22:
		await physics_frame
	rig.detach(&"ArmL")
	check(rig.has_node("ForeL/Fist/FistL_Plum"), "Detached glove")
	ring.tape.capture(ring.judge)
	var replay := Replay.new()
	root.add_child(replay)
	replay.build(ring, ring.tape)
	ring.tape.pose(replay.parts, 0.)
	check(replay.parts[1].has_node("Torso_Plum"), "No chest in replay")
	check(replay.parts[4].has_node("Fist/FistL_Plum"), "No hand in replay")
	var skirt = replay.parts[0].get_node("Skirt")
	check(not skirt.is_physics_processing(), "Replay running live simulation")
	var last: int = ring.tape.board.size() - 1
	var stream: PackedFloat32Array = ring.tape.skirt_angles[0]
	check(stream.size() == (last + 1) * 10, "Missing suspension samples")
	check(ring.tape.skirt_angles[1].is_empty(), "Recorded plates for a different kit")
	for frame in [last, 0, last / 2, last]:
		ring.tape.pose(replay.parts, frame)
		for i in 10:
			check(absf(skirt.angles[i] - stream[frame * 10 + i]) < .0001, "Seek changed plate pose")
	ring.tape.pose(replay.parts, .5)
	var mid: PackedFloat32Array = skirt.angles.duplicate()
	ring.tape.pose(replay.parts, last)
	ring.tape.pose(replay.parts, .5)
	check(skirt.angles == mid, "Non-deterministic subframe")
	await physics_frame
	check(skirt.angles == mid, "Paused replay drift")
	replay.free()
	ring.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Phantom stand, saved kit, mixed parts, roster, contact surfaces, fight and replay checked")
	quit(1 if failed else 0)
