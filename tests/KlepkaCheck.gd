extends "res://tests/GarageCheck.gd"

const Replay = preload("res://scripts/ReplayView.gd")
const Roster = preload("res://scripts/FreeFight.gd")


func run() -> void:
	var ring = stage()
	await process_frame
	ring.open_garage()
	var g = ring.garage
	var original: Dictionary = g.pair[0].data()
	click(g.klepka_button)
	check(g.exhibit.visible and g.exhibit.model_id == 0, "Missing lightweight stand")
	var stand = g.exhibit.stand
	check(stand.model.has_node("Head/Head_Olive"), "Missing helmet")
	for pose in [false, true]:
		check(stand.guard == pose, "Wrong stance")
		for link in stand.model.get_children():
			check(link.transform.is_finite(), "Invalid pose on " + link.name)
		click(g.exhibit.stance)
	press(KEY_ESCAPE)
	check(g.pair[0].data() == original and g.klepka_button.has_focus(), "Inspection changed profile")
	click(g.klepka_button)
	click(g.exhibit.apply)
	var stock = Roster.preset(0)
	check(g.kit.models == stock.kit.models and is_equal_approx(g.kit.total(), 81.), "Wrong kit")
	g.pick_slot(Kit.ARM_L)
	g.pick_model(1)
	check(not g.preview.model.has_node("ArmL/ArmL_Ochre"), "Replaced arm still present")
	check(g.preview.model.has_node("ForeL/Fist/FistL_Ochre"), "Lost separate fist")
	g.finish(false)
	click(g.apply_button)
	check(Profile.load_pair(path)[0].kit.models == stock.kit.models, "Save and reload")
	ring.loadouts[0] = stock
	ring.start_bout(44)
	var rig = ring.rig
	check(rig.has_node("Head/Head_Lens") and rig.has_node("Head/Head_Iris"), "Missing optics")
	for side in ["L", "R"]:
		for part in ["Arm", "Fore", "Thigh", "Shin", "Foot"]:
			var key: String = part + side
			check(rig.has_node(key + "/" + key + "_Ochre"), "Missing " + key)
		for piece in rig.get_node("Foot" + side).get_children():
			if piece is MeshInstance3D:
				check(piece.get_aabb().position.y >= -.0601, "Boot below sole")
	rig.live = true
	rig.guarding = true
	for i in 52:
		await physics_frame
	rig.guarding = false
	rig.begin_attack(true, false)
	for i in 22:
		await physics_frame
	rig.detach(&"Head")
	check(rig.has_node("Head/Head_Olive") and rig.neck == null, "Helmet separated")
	ring.tape.capture(ring.judge)
	var replay := Replay.new()
	root.add_child(replay)
	replay.build(ring, ring.tape)
	ring.tape.pose(replay.parts, 0.)
	check(replay.parts[1].has_node("Torso_Ochre"), "No chest in replay")
	check(replay.parts[2].has_node("Head_Olive"), "No helmet in replay")
	replay.free()
	ring.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Klepka stand, mixed slots, save, fight, helmet and replay checked")
	quit(1 if failed else 0)
