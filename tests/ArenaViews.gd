# Render the test tape at one frame per five physics ticks.
extends "res://tests/BoutViews.gd"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var ropes := args.has("--ropes")
	args.erase("--ropes")
	var height := args.has("--height")
	args.erase("--height")
	var walk := args.has("--walk")
	args.erase("--walk")
	var turn := args.has("--turn")
	args.erase("--turn")
	var sprint := args.has("--run")
	args.erase("--run")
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
		var robot: Rig = preload("res://scripts/HeightRig.gd").new() if height else Rig.new()
		robot.opponent = i == 1
		robot.visible = not (turn or sprint) or i == 0
		robot.dueling = true
		robot.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(robot)
		var design = entry[4] if i == 1 and entry.size() == 5 else entry[0]
		robot.reset(false, {}, Rig.Kit.decode(design) if i == 0 or height else Rig.Kit.new())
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
	box(Vector3(6.4 if ropes else 4.7, .1, 3.96), Vector3(0, -.05, 0), Color("354251"))
	for i in range(-4, 5):
		box(Vector3(.008, .002, 3.96), Vector3(.5 * i, 0, 0), Color("495869"))
	for i in range(-3, 4):
		box(Vector3(4.7, .002, .008), Vector3(0, 0, .5 * i), Color("495869"))
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var rails := preload("res://scripts/RingView.gd").new()
	world.add_child(rails)
	var n := 0
	while true:
		var exchange := entry.size() >= 4 and entry[3] == null
		var close := entry.size() == 4 and not exchange
		rails.visible = close or exchange
		if close:
			var focus := Vector3(entry[3], 1.01, 0)
			cam.size = 2.67
			cam.position = focus + Vector3(-1.28, 1.54, 10)
			cam.look_at(focus)
			rails.sightline(cam.position)
		else:
			cam.size = 3.24
			cam.position = Vector3(2.8, 4.65, 10)
			cam.look_at(Vector3(0, .92, .16))
		var center := Vector3(0, .98, 0)
		var size := 3.28
		for tick in entry[1].size():
			for i in parts.size():
				parts[i].global_transform = entry[1][tick][i]
			if ropes:
				center = Vector3(2.14, 1.08, 0.)
				cam.size = 3.15
				cam.position = center + Vector3(-3.2, 2.7, 10)
				cam.look_at(center)
				rails.sightline(cam.position)
			elif sprint:
				center = Vector3(-.44, .99, 0.)
				cam.size = 2.83
				cam.position = center + Vector3(3.2, 2.15, 10)
				cam.look_at(center)
				rails.sightline(cam.position)
			elif turn:
				center = Vector3(-1.90, .94, .10)
				cam.size = 3.04
				cam.position = center + Vector3(9, 5, 3)
				cam.look_at(center)
				rails.sightline(cam.position)
			elif walk:
				var hip: Vector3 = parts[0].global_position
				hip.y = .96
				center = hip if tick == 0 else center.lerp(hip, .18)
				cam.size = 2.67
				cam.position = center + Vector3(3.2, 1.94, 10)
				cam.look_at(center)
				rails.sightline(cam.position)
			elif exchange:
				var first: Vector3 = parts[0].global_position
				var second: Vector3 = parts[Tape.PARTS.size()].global_position
				var midpoint := (first + second) * .5
				midpoint.y = .98
				center = center.lerp(midpoint, .17)
				size = lerpf(size, maxf(2.78, (first - second).length() * .69 + 1.53), .13)
				cam.size = size
				cam.position = center + Vector3(.84, 2.98, 10)
				cam.look_at(center)
				rails.sightline(cam.position)
			if rails.visible:
				rails.display(entry[2][tick])
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg" % n), .97) != OK:
				quit(1)
				return
			n += 1
		if file.get_position() >= file.get_length():
			break
		entry = file.get_var()
	print("Arena frames ", n)
	quit(0 if n else 1)
