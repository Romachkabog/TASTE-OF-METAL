extends "res://scripts/TacticsPanel.gd"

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


func _draw() -> void:
	frame()
	draw_style_box(box(INK, Color("#365266"), 9), Rect2(50, 104, 482, 461))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	label("ВЫХОД И ПОБЕДА", Rect2(53, 30, 400, 45), 23)
	owner_name = label("", Rect2(564, 30, 480, 45), 19, MINT)
	owner_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	host.stretch = true
	host.mouse_default_cursor_shape = CURSOR_DRAG
	host.gui_input.connect(rotate_model)
	place(host, Rect2(55, 109, 472, 451))
	for group in 2:
		var x := 556 + group * 251
		label(["ПРИВЕТСТВИЕ", "ПОБЕДА"][group], Rect2(x, 104, 237, 33), 15, [GOLD, MINT][group])
		for row in Move.COUNT:
			var id := group * Move.COUNT + row
			var item := button(Move.NAMES[id], Rect2(x, 146 + row * 55, 237, 46), choose.bind(id))
			item.tooltip_text = Move.NOTES[id]
			buttons.append(item)
	title = label("", Rect2(556, 437, 480, 35), 21)
	notes = label("", Rect2(556, 475, 479, 76), 16, MUTED)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label("Тяните мышью, чтобы повернуть робота", Rect2(51, 602, 360, 40), 14, MUTED)
	button("Повторить", Rect2(403, 600, 134, 43), restart)
	button("Отмена  [Esc]", Rect2(666, 600, 169, 43), hide)
	paint(button("Применить", Rect2(847, 600, 197, 43), accept), MINT, INK)
	hidden.connect(stop)
	hide()


func open(profile: Loadout, side: int, caption: String) -> void:
	kit = profile.kit
	owner_name.text = caption
	picked = [kit.greeting, Move.COUNT + kit.celebration]
	bearing = .46 if side == 0 else -.46
	show()
	sim = Preview.new()
	sim.own_world_3d = true
	host.add_child(sim)
	sim.build_stage()
	sim.boxer = Preview.Rig.new()
	sim.boxer.opponent = side == 1
	sim.boxer.dueling = true
	sim.boxer.sparring = true
	sim.add_child(sim.boxer)
	sim.boxer.reset(false, {}, kit, profile.make_chip().stance)
	# The preview faces local +X on both sides.
	choose(picked[0])


func rotate_model(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		bearing += event.relative.x * .012


func choose(id: int) -> void:
	current = id
	picked[int(id >= Move.COUNT)] = id
	for i in buttons.size():
		var on := i in picked
		var tint := GOLD if i < Move.COUNT else MINT
		paint(buttons[i], tint if on else Color("#23384a"), INK if on else TEXT)
	title.text = "•   " + Move.NAMES[id]
	title.add_theme_color_override("font_color", GOLD if id < Move.COUNT else MINT)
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
	sim.camera.position = Vector3(4.88 * cos(bearing), 1.46, 4.88 * sin(bearing))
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
