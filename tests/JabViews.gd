# Render the recorded bodies only. No controller, AI or second simulation.
extends "res://tests/BoutViews.gd"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var layered := args.has("--posture")
	if layered:
		args.remove_at(args.find("--posture"))
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var dir := args[0]
	var poses := FileAccess.open(dir.path_join("poses.bin"), FileAccess.READ)
	var index := FileAccess.open(dir.path_join("events.jsonl"), FileAccess.WRITE)
	if not poses or not index:
		quit(2)
		return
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
	var bots := []
	for i in 2:
		var bot := Rig.new()
		bot.opponent = i == 1
		bot.dueling = true
		bot.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(bot)
		bots.append(bot)
	var parts := []
	var number := 0
	while poses.get_position() < poses.get_length():
		var entry = poses.get_var()
		if not entry is Array or entry.size() != 5:
			quit(2)
			return
		var mode: String = entry[1]
		index.store_line(JSON.stringify(entry.slice(0,4)))
		if number % (4 if layered else 8) == 0:
			parts.clear()
			for i in 2:
				bots[i].reset(false, {}, Rig.Kit.decode(entry[0]) if i == 0 else Rig.Kit.new())
				for id in Tape.PARTS:
					var body = bots[i].get_node(id)
					body.freeze = true
					parts.append(body)
		var focus := Vector3(.43 if mode == "miss" else .13, 1.02, 0)
		var angle := .12
		if mode == "counter":
			focus = Vector3(.1,1.02,.52)
			angle = -.94
		cam.position = focus + Vector3(0,1.7,10).rotated(Vector3.UP, angle)
		cam.look_at(focus)
		for tick in range(2,entry[4].size(),4):
			for i in parts.size():
				parts[i].global_transform = entry[4][tick][i]
			await RenderingServer.frame_post_draw
			var img := view.get_texture().get_image()
			if img.save_jpg(dir.path_join("%02d-%02d.jpg" % [number, tick >> 2]), .96) != OK:
				quit(1)
				return
		if number == 0 and not layered:
			# The retreat gives the camera a clear view of the full extension.
			bots[1].visible = false
			var center := Vector3(-.12, 1.10, 0)
			for angle_id in ["front", "top"]:
				var front: bool = angle_id == "front"
				cam.position = center + (Vector3.RIGHT if front else Vector3.UP) * 10.
				cam.look_at(center, Vector3.UP if front else Vector3.FORWARD)
				for tick in range(2, entry[4].size(), 4):
					for i in Tape.PARTS.size():
						parts[i].global_transform = entry[4][tick][i]
					await RenderingServer.frame_post_draw
					var image := view.get_texture().get_image()
					var path := dir.path_join("%s-%02d.jpg" % [angle_id, tick >> 2])
					if image.save_jpg(path, .96) != OK:
						quit(1)
						return
			bots[1].visible = true
		number += 1
	print("Rendered ", number, " trials")
	quit(0 if number == (12 if layered else 24) else 1)
