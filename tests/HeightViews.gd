extends "res://tests/BoutViews.gd"

const Tall = preload("res://scripts/HeightRig.gd")
const Stock = preload("res://scripts/MassRig.gd")
const Roster = preload("res://scripts/FreeFight.gd")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101c2c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccdeff")
	env.ambient_light_energy = .66
	root.world_3d.environment = env
	for angle in [Vector3(-50, -30, 0), Vector3(-35, 155, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.5
		world.add_child(light)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.92
	cam.position = Vector3(0, 1.29, 10)
	box(Vector3(9, .14, 3), Vector3(0, -.07, 0), Color("334558"))
	for j in range(1, 11):
		var major := j % 2 == 0
		box(Vector3(9, .007 if major else .003, .01), Vector3(0, j * .25, -2),
				Color("42576a") if major else Color("27394b"))
	var pair := [Stock.new(), Tall.new()]
	for bot in pair:
		bot.dueling = true
		bot.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(bot)
	for i in 6:
		for j in 2:
			var bot: Rig = pair[j]
			bot.reset(false, {}, Roster.preset(i).kit)
			for body in bot.bodies:
				body.freeze = true
			bot.position.x = (j - .5) * 1.64
			bot.rotation.y = -1.02
		await RenderingServer.frame_post_draw
		var path := args[0].path_join("%d.png" % i)
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
	quit(0)
