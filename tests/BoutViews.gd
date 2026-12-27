extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Tape = preload("res://scripts/MatchTape.gd")
var world := Node3D.new()


func _initialize() -> void:
	call_deferred("run")


func box(size: Vector3, pos: Vector3, tint: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	node.material_override = mat
	world.add_child(node)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var dir := args[0]
	var poses := FileAccess.open(dir.path_join("poses.bin"), FileAccess.READ)
	var log := FileAccess.open(dir.path_join("bout.jsonl"), FileAccess.READ)
	if not poses or not log:
		quit(2)
		return
	var setup = JSON.parse_string(log.get_line()).setup
	root.add_child(world)
	var parts := []
	for i in 2:
		var robot := Rig.new()
		robot.opponent = i == 1
		robot.dueling = true
		robot.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(robot)
		robot.reset(false, {}, Rig.Kit.decode(setup[i][0].kit))
		for id in Tape.PARTS:
			var body = robot.get_node(id)
			body.freeze = true
			parts.append(body)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("172231")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccdfff")
	env.ambient_light_energy = .65
	root.world_3d.environment = env
	for angle in [Vector3(-50, -30, 0), Vector3(-35, 155, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.4
		world.add_child(light)
	box(Vector3(6, .1, 6), Vector3(0, -.05, 0), Color("354251"))
	for i in range(-6, 7):
		var tint := Color("637583") if i == 0 else Color("495869")
		box(Vector3(.008, .002, 6), Vector3(.5 * i, 0, 0), tint)
		box(Vector3(6, .002, .008), Vector3(0, 0, .5 * i), tint)
	var views := []
	for i in 2:
		var view := SubViewport.new()
		view.size = Vector2i(640, 480)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var cam := Camera3D.new()
		view.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 3.95 if i == 0 else 5.2
		cam.position = Vector3(0, 2.25, 10) if i == 0 else Vector3(0, 10, 0)
		cam.rotation_degrees.x = -7 if i == 0 else -90
		views.append(view)
	var tick := 0
	while poses.get_position() < poses.get_length():
		var frame = poses.get_var()
		if tick % 4 == 0:
			for i in parts.size():
				parts[i].visible = frame[i] != null
				if frame[i] != null:
					parts[i].global_transform = frame[i]
			await RenderingServer.frame_post_draw
			var pair := Image.create_empty(1280, 480, false, Image.FORMAT_RGB8)
			for i in 2:
				var img: Image = views[i].get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				pair.blit_rect(img, Rect2i(0, 0, 640, 480), Vector2i(i * 640, 0))
			if pair.save_jpg(dir.path_join("%04d.jpg" % (tick >> 2)), .95) != OK:
				quit(1)
				return
		tick += 1
	print("Rendered through tick ", tick - 1)
	quit()
