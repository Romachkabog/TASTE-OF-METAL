# Optional studio captures, without changing a player's robot.
# godot --script tests/KlepkaRender.gd -- /absolute/output/directory [igla|grom]
# Use --headless for just the Blender pose, with art/source as the output directory.
extends SceneTree

var stand := preload("res://scripts/RiveterStudio.gd").new()
var output: String


func _initialize() -> void:
	call_deferred("run")


func shot(id: String, angle: float, center: float, scale: float) -> void:
	stand.yaw = angle
	stand.height = center
	stand.zoom = scale
	stand.view()
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := stand.viewport.get_texture().get_image()
	if image.save_png(output.path_join(id + ".png")) != OK:
		push_error("Cannot save " + id)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		quit(2)
		return
	output = args[0]
	root.add_child(stand)
	stand.size = Vector2(1110, 1500)
	var kit := RobotKit.new()
	var igla := "igla" in args
	var grom := "grom" in args
	var id := "Grom" if grom else ("Igla" if igla else "Klepka")
	kit.models.fill(5 if grom else (1 if igla else 0))
	stand.display(kit, false)
	var transforms := {}
	for link: Node3D in stand.model.get_children():
		var matrix := link.transform
		for row in ["FistR", "FistL"]:
			if link.name == "Fore" + row.right(1):
				transforms[row] = rows(matrix * link.get_node("Fist").transform)
		transforms[link.name] = rows(matrix)
	var file := FileAccess.open(output.path_join(id.to_lower() + "-rest.json"), FileAccess.WRITE)
	if not file:
		quit(3)
		return
	file.store_string(JSON.stringify(transforms, "  ") + "\n")
	file.close()
	if DisplayServer.get_name() != "headless":
		if grom:
			await shot("Grom", -.42, 1.07, .96)
			await shot("Front", 0., 1.07, .96)
			await shot("Profile", PI * .5, 1.07, .96)
		elif igla:
			await shot("Igla", -.47, 1.105, .95)
		else:
			await shot("Klepka", -.58, 1.04, .99)
		await shot("Side", 1.05, 1.02, 1.)
		stand.size = Vector2(1440, 1050)
		if grom:
			await shot("Visor", -.51, 1.81, 2.38)
		else:
			await shot("Visor", -.44 if igla else -.35, 1.76, 2.46 if igla else 3.25)
		stand.size = Vector2(1110, 1500)
		await shot("Back", 3.76 if grom else 3.47, 1.02, 1.)
		stand.guard = true
		stand.pose()
		await shot("Guard", -.32, 1.06 if igla else 1.02, .97 if igla else 1.)
	quit()


func rows(t: Transform3D) -> Array:
	var result := []
	for i in 3:
		result.append([t.basis.x[i], t.basis.y[i], t.basis.z[i], t.origin[i]])
	return result
