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
	click(g.baron_button)
	check(g.exhibit.visible and g.exhibit.model_id == 4, "Missing Baron stand")
	check(g.exhibit.stand.model.has_node("Head/Head_Lens"), "No optics")
	check(not g.exhibit.stand.guard, "Expected lowered arms")
	click(g.exhibit.stance)
	check(g.exhibit.stand.guard, "Missing guard")
	press(KEY_ESCAPE)
	check(g.pair[0].data() == original, "Inspection changed profile")
	click(g.baron_button)
	click(g.exhibit.apply)
	var full := Kit.new()
	full.models.fill(4)
	check(g.kit.models == full.models and not g.kit.uses_riveter(Kit.CORE), "Wrong kit")
	check(is_equal_approx(g.kit.total(), 163.0), "Full set mass")
	g.pick_slot(Kit.ARM_L)
	g.pick_model(0)
	check(not g.preview.model.has_node("ArmL/ArmL_Iron"), "Replaced arm still present")
	check(g.preview.model.has_node("ForeL/Fist/FistL_Iron"), "Lost separate fist")
	g.finish(false)
	click(g.apply_button)
	check(Profile.load_pair(path)[0].kit.models == full.models, "Save and reload")
	ring.loadouts[0] = Roster.preset(4)
	var profile = ring.loadouts[0]
	check(profile.kit.models == [4, 4, 2, 4, 2, 4, 4, 4, 4, 4], "Changed roster parts")
	const Rack = Roster.Rack
	check(profile.modules.slots == [Rack.ECO, 0, 0, Rack.BREAKER, 0, 0, Rack.ANCHOR, 0, 0], "Modules")
	ring.start_bout(44)
	var rig = ring.rig
	check(is_equal_approx(rig.total_mass, 155.0), "Roster mass")
	check(rig.has_node("Head/Head_Iris") and rig.has_node("Pelvis/Pelvis_Iron"), "Helmet or waist")
	for side in ["L", "R"]:
		for part in ["Arm", "Fore", "Thigh", "Shin", "Foot"]:
			var key: String = part + side
			check(rig.has_node(key + "/" + key + "_Iron"), "Roster missing " + key)
		for piece in rig.get_node("Foot" + side).get_children():
			if piece is MeshInstance3D:
				check(piece.get_aabb().position.y >= -.0601, "Boot below sole")
	var gloves := Gloves.new()
	gloves.inspect(rig.get_node("ForeL"), -1, "Baron medium")
	gloves.inspect(rig.get_node("ForeR"), 1, "Baron heavy")
	check(not gloves.failed, "Roster glove clearance")
	gloves.free()
	var plate: MeshInstance3D = rig.get_node("ArmR/ArmR_Iron")
	var patina: Texture2D = plate.material_override.albedo_texture
	rig.apply_damage(&"ArmR", rig.capacity.ArmR * .2)
	for i in 2:
		ring.tape.capture(ring.judge)
	ring.wear_view.display(ring.tape.board.size() - 1)
	var worn := plate.material_override as ShaderMaterial
	check(patina and worn and worn.get_shader_parameter("finish_texture") == patina, "Patina lost on hit")
	rig.live = true
	rig.guarding = true
	for i in 52:
		await physics_frame
	rig.guarding = false
	rig.begin_attack(true, false)
	for i in 22:
		await physics_frame
	rig.detach(&"ArmL")
	check(rig.has_node("ForeL/Fist/FistL_Iron"), "Detached glove")
	ring.tape.capture(ring.judge)
	var replay := Replay.new()
	root.add_child(replay)
	replay.build(ring, ring.tape)
	ring.tape.pose(replay.parts, 0.)
	check(replay.parts[1].has_node("Torso_Iron"), "No chest in replay")
	check(replay.parts[4].has_node("Fist/FistL_Iron"), "No hand in replay")
	replay.free()
	ring.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Baron stand, saved kit, mixed parts, roster, contact surfaces, fight and replay checked")
	quit(1 if failed else 0)
