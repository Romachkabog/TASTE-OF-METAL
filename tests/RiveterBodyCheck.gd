extends "res://tests/GarageCheck.gd"

const Replay = preload("res://scripts/ReplayView.gd")


func run() -> void:
	var ring = stage()
	await process_frame
	ring.open_garage()
	var g = ring.garage
	g.rename_robot("Старое имя")
	g.kit.models[4] = 4
	g.kit.greeting = 3
	var opponent: Dictionary = g.pair[1].data()
	var initial: Dictionary = g.pair[0].data()
	click(g.exhibit_button)
	check(g.exhibit.visible and g.exhibit.stand.guard, "No model viewer")
	click(g.exhibit.stance)
	check(not g.exhibit.stand.guard, "Pose button")
	press(KEY_ESCAPE)
	check(not g.exhibit.visible and g.pair[0].data() == initial, "Inspection changed profile")
	click(g.exhibit_button)
	click(g.exhibit.apply)
	check(g.kit.uses_riveter(Kit.HEAD) and g.pair[1].data() == opponent, "Wrong fighter")
	check(g.kit.title == "Старое имя" and g.kit.greeting == 3, "Lost identity")
	check(g.kit.models == Kit.new().models, "Unexpected loadout")
	check(not FileAccess.file_exists(path), "Saved before confirmation")
	g.pick_slot(Kit.CORE)
	g.pick_model(4)
	check(g.preview.model.has_node("Torso/Torso_Iron"), "Baron chest missing")
	check(not g.preview.model.has_node("Torso/Torso_Patch"), "Old chest still present")
	check(g.preview.model.has_node("ArmL/ArmL_Plate"), "Changing chest replaced the arm")
	press(KEY_ESCAPE)
	check(g.preview.model.has_node("Torso/Torso_Patch"), "Body cancellation")
	var riveter_plate = g.preview.model.get_node("ArmL/ArmL_Plate").mesh
	var riveter_fist = g.preview.model.get_node("ForeL/Fist/FistL_Plate").mesh
	g.pick_slot(Kit.ARM_L)
	g.pick_model(1)
	var model = g.preview.model
	check(model.has_node("ArmL/ArmL_Crimson"), "Missing Igla arm")
	check(model.get_node("ArmL/ArmL_Plate").mesh != riveter_plate, "Mixed arm")
	check(model.get_node("ForeL/Fist/FistL_Plate").mesh == riveter_fist, "Changing arm also replaced fist")
	g.finish(false)
	click(g.apply_button)
	var saved := Profile.load_pair(path)
	check(saved[0].kit.models == Kit.new().models and saved[0].kit.uses_riveter(Kit.CORE), "Riveter not saved")
	ring.start_bout(44)
	var rig = ring.rig
	check(is_equal_approx(rig.total_mass, Kit.new().total()), "Mass changed")
	var links := ["Torso", "Pelvis", "Arm", "Fore", "Thigh", "Shin", "Foot"]
	for side in ["L", "R"]:
		for part in links:
			var id: String = part if part in ["Torso", "Pelvis"] else part + side
			var key: String = part + "L" if side == "L" and id != part else part
			check(rig.get_node(id).has_node(key + "_Plate"), "Missing " + id)
		var glove: CollisionShape3D = rig.get_node("Fore" + side + "/Glove")
		var half: Vector3 = glove.shape.size * .5
		var envelope := AABB(-half, half*2.).grow(.0001)
		var palm: Node3D = rig.get_node("Fore" + side + "/Fist")
		for piece in palm.get_children():
			var local: Transform3D = glove.global_transform.affine_inverse() * piece.global_transform
			check(envelope.encloses(local * piece.get_aabb()), "Fist too large " + piece.name)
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
	rig.detach(&"ArmL")
	check(rig.has_node("ForeL/Fist/FistL_Plate"), "Lost detached hand")
	ring.tape.capture(ring.judge)
	var replay := Replay.new()
	root.add_child(replay)
	replay.build(ring, ring.tape)
	ring.tape.pose(replay.parts, 0.)
	check(replay.parts[1].has_node("Torso_Plate"), "No chest in replay")
	check(replay.parts[4].has_node("Fist/FistL_Plate"), "No hand in replay")
	replay.free()
	ring.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Riveter 001 viewer, loadout, colliders, combat and replay checked")
	quit(1 if failed else 0)
