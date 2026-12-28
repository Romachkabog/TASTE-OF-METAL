# Replay the two SupportCheck recordings without advancing either controller.
extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const PHASES := {
	"dash": "Рывок", "back": "Отскок", "cut": "Уход вбок",
	"corner": "Возвращение в угол",
	"advance": "Шаг вперёд", "reverse": "Смена направления", "stop": "Остановка",
	"side": "Боковой шаг", "brake": "Торможение", "pivot": "Разворот"
}
const SUPPORT := ["Нет опоры", "Левая стопа", "Правая стопа", "Обе стопы"]
const COLORS := [Color("ffbb65"), Color("65dfc5")]
var tracks := []
var profile := -1
var corner := false
var bursts := false
var parts := []
var cameras: Array[Camera3D] = []
var status: Array[Label] = []
var title: Label
var clock := 0.
var frame := -1
var slow := false
var playing := true
var overhead := false


func _initialize() -> void:
	call_deferred("run")


func recording(path: String, baseline: bool) -> Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return []
	var data = file.get_var(false)
	if not data is Dictionary or data.get("version") != 2 or data.get("baseline") != baseline:
		return []
	var model = data.get("profile", 2)
	if model not in [0, 2] or (profile != -1 and model != profile):
		return []
	profile = model
	var frames = data.get("frames")
	if not frames is Array or frames.size() != 192:
		return []
	for row in frames:
		if not row is Array or row.size() != 3 or not PHASES.has(row[0]):
			return []
		if not row[1] is Array or row[1].size() != Tape.PARTS.size() or row[2] not in range(4):
			return []
		for pose in row[1]:
			if not pose is Transform3D or not pose.is_finite():
				return []
	return frames


func caption(at: Vector2, value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	root.add_child(label)
	return label


func slab(world: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	world.add_child(mesh)


func panel(index: int) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(636, 480)
	view.world_3d = World3D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var image := TextureRect.new()
	image.position = Vector2(index * 644, 104)
	image.texture = view.get_texture()
	root.add_child(image)
	var world := Node3D.new()
	view.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("172231")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccdfff")
	env.ambient_light_energy = .66
	view.world_3d.environment = env
	for angle in [Vector3(-50, -32, 0), Vector3(-35, 155, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.5
		world.add_child(light)
	slab(world, Vector3(0, -.05, 0), Vector3(8, .1, 8), Color("354251"))
	for i in range(-8, 9):
		slab(world, Vector3(.5 * i, 0, 0), Vector3(.008, .002, 8), Color("526378"))
		slab(world, Vector3(0, 0, .5 * i), Vector3(8, .002, .008), Color("526378"))
	var camera := Camera3D.new()
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.85
	world.add_child(camera)
	cameras.append(camera)
	var bot := Rig.new()
	bot.dueling = true
	bot.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(bot)
	if profile == 0:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		bot.reset(false, {}, kit)
	var bodies := []
	for id in Tape.PARTS:
		var body := bot.get_node(id) as RigidBody3D
		body.freeze = true
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		bodies.append(body)
	parts.append(bodies)
	var x := 22 + index * 644
	var label := "ШТАТНЫЙ ШАГ" if index == 0 else "НОВЫЙ ШАГ"
	if bursts:
		label = "ШТАТНЫЙ ТОЛЧОК" if index == 0 else "НОВЫЙ ТОЛЧОК"
	caption(Vector2(x, 65), label, 20, COLORS[index])
	status.append(caption(Vector2(x, 600), "", 19, COLORS[index]))


func set_view() -> void:
	var target := Vector3(-1.35, 1., -.65) if corner else Vector3(-.25, 1., .32)
	if bursts:
		target = Vector3(0., .96, .18)
	for camera in cameras:
		if corner:
			camera.size = 3.15
		camera.position = target + (Vector3.UP * 10. if overhead else Vector3(3., 4., 10.))
		camera.look_at(target, Vector3.FORWARD if overhead else Vector3.UP)


func show_pose(tick: int) -> void:
	frame = tick
	title.text = "%s     /     %.2f с     /     %s" % [
		PHASES[tracks[0][tick][0]], tick / 30., ("×0,5" if slow else "×1") if playing else "Пауза"]
	var start := tick
	while start > 0 and tracks[0][start - 1][0] == tracks[0][tick][0]:
		start -= 1
	if bursts:
		var rate := ("×0,125" if slow else "×0,25") if playing else "Пауза"
		title.text = "%s     /     %.3f с     /     %s" % [
			PHASES[tracks[0][tick][0]], (tick - start + 1) / 120., rate]
	for side in 2:
		var row: Array = tracks[side][tick]
		for i in parts[side].size():
			parts[side][i].global_transform = row[1][i]
		var first: Transform3D = tracks[side][start][1][0]
		var hip: Transform3D = row[1][0]
		var drift := (hip.origin - first.origin).slide(Vector3.UP).length()
		status[side].text = "%s    ·    Смещение таза %.1f см" % [SUPPORT[row[2]], drift * 100.]


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var paths := ["user://old.bin", "user://new.bin"]
	if args.size() not in [0, 2, 3]:
		push_error("Pass both recording paths or neither")
		quit(2)
		return
	if args.size() >= 2:
		paths = [args[0], args[1]]
	for side in 2:
		var track := recording(paths[side], side == 0)
		if track.is_empty():
			push_error("Missing or incompatible SupportCheck recording: " + paths[side])
			quit(2)
			return
		tracks.append(track)
	for i in 192:
		if tracks[0][i][0] != tracks[1][i][0]:
			push_error("Phase mismatch")
			quit(2)
			return
	bursts = tracks[0][0][0] == "dash"
	corner = tracks[0][0][0] == "corner"
	if DisplayServer.get_name() == "headless":
		if args.size() == 3:
			push_error("Capture requires a graphical display")
			quit(2)
			return
		print("Validated 192 paired poses")
		quit()
		return
	root.content_scale_size = Vector2i(1280, 690)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var bg := ColorRect.new()
	bg.size = Vector2(1280, 690)
	bg.color = Color("0d1622")
	root.add_child(bg)
	title = caption(Vector2(22, 14), "", 27, Color.WHITE)
	if (corner or bursts) and args.size() == 3:
		caption(Vector2(22, 648), "Одинаковая сборка и маршрут    ·    Шаг сетки 50 см    ·    Godot 4.8 / Jolt 120 Гц", 17, Color("b4cbe0"))
	else:
		caption(Vector2(22, 648), "Пробел — пауза     ← → — кадр     S — скорость     V — ракурс     Esc — выход", 17, Color("b4cbe0"))
	for side in 2:
		panel(side)
		if parts.size() != side + 1:
			quit(2)
			return
	set_view()
	if args.size() == 3:
		# Render only recorded transforms. The cameras share the same fixed framing.
		for tick in 192:
			show_pose(tick)
			if corner:
				title.text = "Возвращение в угол     /     %.2f с" % (tick / 30.)
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			var filename := args[2].path_join("step-%03d.jpg" % tick)
			if picture.save_jpg(filename, .96) != OK:
				push_error("Cannot save " + filename)
				quit(1)
				return
		quit()
		return
	show_pose(0)
	var previous := Time.get_ticks_usec()
	var pressed := {}
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		if playing:
			clock = fposmod(clock + (now - previous) * .000001 * (15. if slow else 30.), 192.)
		previous = now
		for key in [KEY_ESCAPE, KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_S, KEY_V]:
			var down := Input.is_key_pressed(key)
			if down and not pressed.get(key, false):
				match key:
					KEY_ESCAPE:
						quit()
						return
					KEY_SPACE:
						playing = not playing
					KEY_LEFT, KEY_RIGHT:
						playing = false
						clock = posmod(frame + (1 if key == KEY_RIGHT else -1), 192)
					KEY_S:
						slow = not slow
					KEY_V:
						overhead = not overhead
						set_view()
				show_pose(int(clock))
			pressed[key] = down
		if int(clock) != frame:
			show_pose(int(clock))
