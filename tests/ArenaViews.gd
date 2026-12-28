# Render the test tape at one frame per five physics ticks.
extends "res://tests/BoutViews.gd"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var dir := args[0]
	var file := FileAccess.open(dir.path_join("demo.bin"), FileAccess.READ)
	if not file:
		quit(2)
		return
	var entry: Array = file.get_var()
	root.add_child(world)
	var parts := []
	for i in 2:
		var robot := Rig.new()
		robot.opponent = i == 1
		robot.dueling = true
		robot.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(robot)
		robot.reset(false, {}, Rig.Kit.decode(entry[0]) if i == 0 else Rig.Kit.new())
		for id in Tape.PARTS:
			var body = robot.get_node(id)
			body.freeze = true
			parts.append(body)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101c2c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccdeff")
	env.ambient_light_energy = .64
	root.world_3d.environment = env
	for angle in [Vector3(-50, -30, 0), Vector3(-35, 155, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.5
		world.add_child(light)
	box(Vector3(4.7, .1, 3.96), Vector3(0, -.05, 0), Color("354251"))
	for i in range(-4, 5):
		box(Vector3(.008, .002, 3.96), Vector3(.5 * i, 0, 0), Color("495869"))
	for i in range(-3, 4):
		box(Vector3(4.7, .002, .008), Vector3(0, 0, .5 * i), Color("495869"))
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.24
	cam.position = Vector3(2.8, 4.65, 10)
	cam.look_at(Vector3(0, .92, .16))
	var n := 0
	for frame in entry[1]:
		for i in parts.size():
			parts[i].global_transform = frame[i]
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg" % n), .97) != OK:
			quit(1)
			return
		n += 1
	print("Arena frames ", n)
	quit(0 if n else 1)
