extends "res://tests/GarageCheck.gd"

const Replay = preload("res://scripts/ReplayView.gd")
const Roster = preload("res://scripts/FreeFight.gd")


# Measure the visible cross-section in link space, independent of stance or camera.
# X is depth and Z is width. The fixed physics boxes are deliberately excluded.
func section(link: Node3D, y: float) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for node: MeshInstance3D in link.find_children("*", "MeshInstance3D", true, false):
		var local := link.global_transform.affine_inverse() * node.global_transform
		var verts := local * node.mesh.get_faces()
		for i in range(0, verts.size(), 3):
			for j in 3:
				var a := verts[i + j]
				var b := verts[i + (j + 1) % 3]
				if (a.y < y) == (b.y < y):
					continue
				var v := a.lerp(b, (y - a.y) / (b.y - a.y))
				lo = lo.min(Vector2(v.x, v.z))
				hi = hi.max(Vector2(v.x, v.z))
	check(lo.is_finite(), "Missing section on " + link.name)
	return hi - lo


func check_outline(model: Node3D) -> void:
	var helmet := model.get_node("Head") as Node3D
	check(section(helmet, .044).y > .30, "Missing temple armour")
	check(section(helmet, -.085).y > .33, "Missing cheek plates")
	var chest := section(model.get_node("Torso"), .12)
	var waist := section(model.get_node("Torso"), -.245)
	check(waist.y > .27 and chest.y > 2. * waist.y, "Lost torso taper")
	for side in ["L", "R"]:
		var arm := model.get_node("Arm" + side) as Node3D
		var fore := model.get_node("Fore" + side) as Node3D
		var biceps := section(arm, -.043)
		var bracer := section(fore, .04)
		var wrist := section(fore, -.08)
		check(biceps.x < .20 and biceps.y < .18, "Shoulder plates too low")
		check(bracer.x < .20 and bracer.y < .19, "Oversized forearm")
		check(wrist.x < .9 * bracer.x and wrist.y < .85 * bracer.y, "Lost wrist taper")
		print(side, " chest, waist, upper arm, forearm, wrist (mm): ",
				[chest * 1000., waist * 1000., biceps * 1000., bracer * 1000., wrist * 1000.])


func run() -> void:
	var ring = stage()
	await process_frame
	ring.open_garage()
	var g = ring.garage
	var original: Dictionary = g.pair[0].data()
	click(g.grom_button)
	check(g.exhibit.visible and g.exhibit.model_id == 5, "Missing heavyweight stand")
	var stand = g.exhibit.stand
	check_outline(stand.model)
	check(stand.model.has_node("Head/Head_Argent"), "Missing helmet")
	for pose in [false, true]:
		check(stand.guard == pose, "Wrong stance")
		for link in stand.model.get_children():
			check(link.transform.is_finite(), "Invalid pose on " + link.name)
		click(g.exhibit.stance)
	press(KEY_ESCAPE)
	check(g.pair[0].data() == original and g.grom_button.has_focus(), "Inspection changed profile")
	click(g.grom_button)
	click(g.exhibit.apply)
	var stock = Roster.preset(5)
	check(g.kit.models == stock.kit.models and is_equal_approx(g.kit.total(), 155.), "Wrong kit")
	g.pick_slot(Kit.ARM_L)
	g.pick_model(0)
	check(not g.preview.model.has_node("ArmL/ArmL_Argent"), "Replaced arm still present")
	check(g.preview.model.has_node("ForeL/Fist/FistL_Argent"), "Lost separate fist")
	g.finish(false)
	click(g.apply_button)
	check(Profile.load_pair(path)[0].kit.models == stock.kit.models, "Save and reload")
	ring.loadouts[0] = stock
	ring.start_bout(44)
	var rig = ring.rig
	check(is_equal_approx(rig.pelvis.position.y, 1.13), "Wrong belt height")
	check(rig.has_node("Torso/Torso_Lens") and rig.has_node("Head/Arc1"), "Missing lights")
	check(rig.has_node("Head/Head_Lens") and rig.has_node("Head/Head_Iris"), "Missing optics")
	for side in ["L", "R"]:
		for part in ["Arm", "Fore", "Thigh", "Shin", "Foot"]:
			var key: String = part + side
			check(rig.has_node(key + "/" + key + "_Argent"), "Missing " + key)
		for segment in ["Thigh", "Shin"]:
			var key: String = segment + side
			var link := rig.get_node(key) as RigidBody3D
			var box := link.get_child(0) as CollisionShape3D
			check(is_equal_approx(box.shape.size.y, .54), "Wrong collision length on " + key)
			var mesh := link.get_node(key + "_Argent") as MeshInstance3D
			check(is_equal_approx(mesh.scale.y * .49, .54), "Wrong mesh length on " + key)
		for piece in rig.get_node("Foot" + side).get_children():
			if piece is MeshInstance3D:
				check(piece.get_aabb().position.y >= -.0601, "Boot below sole")
	var guards = rig.get_node("Pelvis/Skirt")
	check(guards.is_physics_processing() and guards.hinges.size() == 2, "Inactive guards")
	rig.live = true
	rig.guarding = true
	for i in 52:
		await physics_frame
	rig.guarding = false
	rig.begin_attack(true, false)
	for i in 22:
		await physics_frame
	rig.detach(&"Head")
	check(rig.has_node("Head/Head_Argent") and rig.neck == null, "Helmet separated")
	ring.tape.capture(ring.judge)
	var replay := Replay.new()
	root.add_child(replay)
	replay.build(ring, ring.tape)
	ring.tape.pose(replay.parts, 0.)
	check(replay.parts[1].has_node("Torso_Argent"), "No chest in replay")
	check(replay.parts[2].has_node("Head_Argent"), "No helmet in replay")
	var plates = replay.parts[0].get_node("Skirt")
	check(not plates.is_physics_processing(), "Replay advances by itself")
	for i in 2:
		check(is_equal_approx(plates.angles[i], ring.tape.skirt_angles[0][i]), "Guard angle lost")
	replay.free()
	ring.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Grom stand, mixed slots, save, fight, helmet and replay checked")
	quit(1 if failed else 0)
