extends "res://scripts/GarageStyle.gd"

const Move = preload("res://scripts/ShowMove.gd")
const Preview = preload("res://scripts/ComboPreview.gd")
var host := SubViewportContainer.new()
var sim: Preview
var kit: Loadout.Kit
var buttons: Array[Button] = []
var picked := [0, 0]
var current := 0
var clock := 0.
var bearing := .46
var title: Label
var notes: Label
var owner_name: Label


func _ready() -> void:
	prepare_style()
	heading("АНИМАЦИИ", Rect2(62, 11, 330, 56), 29)
	owner_name = heading("", Rect2(553, 11, 520, 56), 22, ORANGE)
	owner_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	host.stretch = true
	host.mouse_filter = MOUSE_FILTER_IGNORE
	place(host, Rect2(24, 99, 491, 470))
	for group in 2:
		var x := 540 + group * 274
		heading(["ПРИВЕТСТВИЕ", "ПОБЕДА"][group], Rect2(x, 100, 261, 33), 19)
		for row in Move.COUNT:
			var id := group * Move.COUNT + row
			var item := action(Move.NAMES[id], Rect2(x, 149 + row * 57, 259, 49), choose.bind(id))
			item.add_theme_font_size_override("font_size", 17)
			item.tooltip_text = Move.NOTES[id]
			buttons.append(item)
	title = heading("", Rect2(541, 452, 524, 36), 21, ORANGE)
	notes = label("", Rect2(541, 492, 513, 72), 17, PAPER)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	action("Повторить", Rect2(24, 604, 168, 48), restart)
	label("Выбери по одному жесту в каждой колонке.", Rect2(211, 604, 448, 48), 15, ASH)
	action("Отмена   Esc", Rect2(724, 604, 151, 48), hide)
	action("ПРИМЕНИТЬ", Rect2(889, 604, 187, 48), accept, true)
	hidden.connect(stop)
	hide()


func open(profile: Loadout, side: int, caption: String, location_id: int) -> void:
	kit = profile.kit
	owner_name.text = caption
	picked = [kit.greeting, Move.COUNT + kit.celebration]
	bearing = .46 if side == 0 else -.46
	show()
	sim = Preview.new()
	sim.own_world_3d = true
	host.add_child(sim)
	sim.build_stage()
	sim.gui_disable_input = true
	# Keep the preview's physical floor, and render the selected workshop around it.
	var room := preload("res://scripts/Workshop.gd").new()
	sim.add_child(room)
	room.build(location_id)
	room.rotation.y = PI * .5 - bearing
	if room.sparks:
		room.sparks.emitting = false
	sim.camera.environment.ambient_light_energy = .42
	sim.camera.environment.ambient_light_color = Color("#f1e7de")
	for light in sim.get_children():
		if light is StaticBody3D:
			light.hide()
		if light is DirectionalLight3D:
			light.light_cull_mask = 1
		if light is DirectionalLight3D and light.rotation_degrees.y > 0.:
			light.light_color = room.accent
			light.light_energy = 2.4
	sim.boxer = Preview.Rig.new()
	sim.boxer.opponent = side == 1
	sim.boxer.dueling = true
	sim.boxer.sparring = true
	sim.add_child(sim.boxer)
	sim.boxer.reset(false, {}, kit, profile.make_chip().stance)
	# The preview faces local +X on both sides.
	choose(picked[0])


func choose(id: int) -> void:
	current = id
	picked[int(id >= Move.COUNT)] = id
	for i in buttons.size():
		var on := i in picked
		style_action(buttons[i], on)
	title.text = Move.NAMES[id].to_upper()
	notes.text = Move.NOTES[id]
	restart()


func restart() -> void:
	clock = -.30


func _physics_process(dt: float) -> void:
	if not sim:
		return
	var duration := Move.INTRO if current < Move.COUNT else Move.WIN
	clock += dt
	if clock > duration + .65:
		restart()
	sim.boxer.gesture.sample(sim.boxer, current, clock / duration)
	sim.camera.position = Vector3(4.63 * cos(bearing), 1.35, 4.63 * sin(bearing))
	sim.camera.look_at(Vector3(0, 1.19, 0))


func accept() -> void:
	kit.greeting = picked[0]
	kit.celebration = picked[1] - Move.COUNT
	hide()


func stop() -> void:
	if sim:
		host.remove_child(sim)
		sim.queue_free()
		sim = null
	kit = null
