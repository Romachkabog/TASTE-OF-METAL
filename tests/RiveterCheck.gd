extends "res://tests/GarageCheck.gd"

const Replay = preload("res://scripts/ReplayView.gd")


func mask(root_node: Node) -> MeshInstance3D:
	return root_node.find_child("Mask", true, false)


func run() -> void:
	var legacy := Kit.new().data()
	legacy.erase("finish")
	check(Kit.decode(legacy).uses_riveter(Kit.HEAD), "Pre-001 kit lost mask")
	legacy.merge({"riveter": false, "welding_mask": false, "finish": 3, "title": "Свой"}, true)
	var migrated := Kit.decode(legacy)
	check(migrated.title == "Свой" and migrated.finish == 3, "Lost legacy name or colour")
	for i in Kit.LABELS.size():
		check(migrated.uses_riveter(i), "Old switch hid part %d" % i)
	check(not migrated.data().has("riveter") and not migrated.data().has("welding_mask"), "Obsolete options")
	var ring = stage()
	await process_frame
	ring.open_garage()
	var g = ring.garage
	var p = g.preview
	await process_frame
	check(mask(p.model) != null and p.model.has_node("Torso/Torso_Patch"), "Missing default 001")
	g.toggle_mode()
	check(not g.slots[4].button.is_visible_in_tree(), "Collapsed glove still visible")
	click(g.slots[Kit.ARM_L].button)
	click(g.related)
	click(g.options[4].button)
	click(g.accept_part)
	check(g.kit.models[4] == 4 and g.kit.models[5] == 2, "Left glove")
	g.toggle_mode()
	click(g.slots[Kit.ARM_R].button)
	click(g.angles[1])
	check(p.arm_link == "Arm", "Upper arm view")
	click(g.angles[2])
	check(p.arm_link == "Fore", "Forearm view")
	press(KEY_ESCAPE)
	p.yaw = -.12
	p.zoom = 1.08
	p.view()
	await process_frame
	var saved: Transform3D = p.camera.transform
	var at: Vector2 = p.position + p.anchor(0)
	for pressed in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = at
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = pressed
		root.push_input(mouse, true)
	check(g.fitting.visible and p.inspect == 0, "Picking the 3D head")
	g.pick_slot(6)
	check(p.inspect == 0, "Opened two pages")
	click(g.options[3].button)
	check(not g.paint_button.visible and mask(p.model) == null, "Mask leaked to Phantom")
	press(KEY_ESCAPE)
	check(g.kit.models[0] == 2 and g.kit.models[4] == 4, "Cancel overwrote draft")
	check(g.slots[0].button.has_focus(), "Lost keyboard focus")
	await create_timer(.4).timeout
	check(p.camera.transform.is_equal_approx(saved), "View not restored")
	p.smooth_view = false
	g.pair[0].modules.slots[0] = Profile.Rack.RESERVE
	click(g.slots[0].button)
	click(g.options[1].button)
	click(g.options[2].button)
	check(g.pair[0].modules.slots[0] == Profile.Rack.RESERVE, "Trial lost original module")
	check(g.paint_button.is_visible_in_tree() and mask(p.model) != null, "Mask not installed")
	var old_color: Color = mask(p.model).material_override.albedo_color
	var zones := {}
	for item in p.model.get_node("Head").find_children("*", "MeshInstance3D", true, false):
		if item.name != &"Mask":
			zones[item.name] = item.material_override.albedo_color
	click(g.paint_button)
	check(mask(p.model).material_override.albedo_color != old_color, "Paint unchanged")
	for id in zones:
		var mesh = p.model.get_node("Head").find_child(id, true, false)
		check(zones[id] == mesh.material_override.albedo_color, "Paint leaked into " + id)
	click(g.accept_part)
	check(not p.travel and p.camera.transform.is_equal_approx(saved), "Reduced motion")
	click(g.apply_button)
	var loaded := Profile.load_pair(path)
	check(loaded[0].kit.uses_riveter(Kit.HEAD) and loaded[0].kit.finish == 1, "Save/reload")
	check(loaded[0].kit.models[4] == 4 and loaded[1].kit.finish == 0, "Wrong corner")
	ring.start_bout(44)
	var rig = ring.rig
	var head: RigidBody3D = rig.get_node("Head")
	var shape: CollisionShape3D = head.get_child(0)
	var size: Vector3 = shape.shape.size
	var bounds := AABB(-size * .5, size).grow(.001)
	for mesh in head.find_children("*", "MeshInstance3D", true, false):
		var local: Transform3D = shape.global_transform.affine_inverse() * mesh.global_transform
		check(bounds.encloses(local * mesh.get_aabb()), "Head collider " + mesh.name)
	check(mask(head) != null and head.mass == 8., "Mass or mask")
	rig.live = true
	rig.guarding = true
	for tick in 54:
		await physics_frame
	for side in ["L", "R"]:
		var glove: CollisionShape3D = rig.get_node("Fore" + side + "/Glove")
		var half: Vector3 = glove.shape.size * .5
		var to_glove := glove.global_transform.affine_inverse() * mask(head).global_transform
		var pad := AABB(-half, half * 2.)
		for vertex in mask(head).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if pad.has_point(to_glove * vertex):
				check(false, "Mask inside raised glove " + side)
				break
	rig.guarding = false
	rig.begin_attack(true, false)
	check(rig.attacking, "Attack not started")
	for tick in 12:
		await physics_frame
	rig.detach(&"Head")
	check(mask(head) != null and rig.neck == null, "Mask detached from head")
	ring.tape.capture(ring.judge)
	var replay := Replay.new()
	root.add_child(replay)
	replay.build(ring, ring.tape)
	ring.tape.pose(replay.parts, 0.)
	check(mask(replay.parts[2]) != null, "Replay lost mask")
	replay.free()
	ring.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Riveter fitting, paint, geometry, detachment and replay checked")
	quit(1 if failed else 0)
