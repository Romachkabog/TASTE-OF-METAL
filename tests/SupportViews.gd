extends "res://tests/BoutViews.gd"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var dir := args[0]
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("172231")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccdfff")
	env.ambient_light_energy = .66
	root.world_3d.environment = env
	for angle in [Vector3(-50,-32,0), Vector3(-35,155,0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.5
		world.add_child(light)
	box(Vector3(7,.1,7), Vector3(0,-.05,0), Color("354251"))
	for i in range(-7,8):
		box(Vector3(.008,.002,7), Vector3(.5*i,0,0), Color("495869"))
		box(Vector3(7,.002,.008), Vector3(0,0,.5*i), Color("495869"))
	var view := SubViewport.new()
	view.size = Vector2i(640, 464)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.64
	var bot := Rig.new()
	bot.dueling = true
	bot.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(bot)
	bot.reset(false, {}, Rig.Kit.new())
	var parts := []
	for id in Tape.PARTS:
		var body := bot.get_node(id) as RigidBody3D
		body.freeze = true
		parts.append(body)
	for version in ["old", "new"]:
		var file := FileAccess.open(dir.path_join(version + ".bin"), FileAccess.READ)
		if not file:
			quit(2)
			return
		var frames: Array = file.get_var()
		for tick in frames.size():
			var focus := Vector3(-.2, 1., .3)
			cam.position = focus + Vector3(3., 4., 10.)
			cam.look_at(focus)
			for i in parts.size():
				parts[i].global_transform = frames[tick][1][i]
			await RenderingServer.frame_post_draw
			var img := view.get_texture().get_image()
			if img.save_jpg(dir.path_join("%s-%03d.jpg" % [version, tick]), .96) != OK:
				quit(1)
				return
		print(version, " ", frames.size())
	quit()
