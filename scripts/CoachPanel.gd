extends "res://scripts/TacticsPanel.gd"

const Plan = preload("res://scripts/CoachPlan.gd")
const Badge = preload("res://scripts/CoachBadge.gd")
const TILE := Color("#192f3e")
const LINE := Color("#365262")
signal applied(chip: Program, design: int, start: bool)

var profile: Loadout
var plans: Array[Plan] = []
var design := 0
var preview: Program
var heading: Label
var tabs: Array[Button] = []
var cards: Array[Button] = []
var badges: Array[Badge] = []
var names: Array[Label] = []
var tags: Array[Label] = []
var levels: Array[Label] = []
var sliders: Array[HSlider] = []
var summary: Label
var status: Label
var note: Label
var meter: ProgressBar
var usage: Label
var restore: Button
var start: Button
var inspect: Button
var plan: Plan:
	get:
		return plans[design]


func _draw() -> void:
	frame()
	for i in 3:
		var x := 52 + i * 10
		draw_colored_polygon(
			PackedVector2Array(
				[Vector2(x, 68), Vector2(x + 10, 40), Vector2(x + 16, 40), Vector2(x + 6, 68)]
			),
			GOLD
		)
	draw_line(Vector2(531, 104), Vector2(531, 498), LINE)
	draw_line(Vector2(52, 512), Vector2(1045, 512), LINE)
	draw_style_box(box(Color("#19343d"), Color("#33585e"), 8), Rect2(554, 144, 491, 82))
	for i in 4:
		for j in 5:
			var x := 563 + j * 118
			draw_line(Vector2(x, 279 + i * 69), Vector2(x, 297 + i * 69), LINE, 2)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	label("ТРЕНЕР", Rect2(104, 32, 168, 45), 26, GOLD)
	heading = label("", Rect2(276, 34, 391, 42), 18)
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for i in 3:
		tabs.append(
			button("Чип %d" % (i + 1), Rect2(684 + i * 123, 34, 115, 41), pick_design.bind(i))
		)
	label("01", Rect2(53, 98, 36, 36), 17, GOLD)
	label("Выберите стиль", Rect2(93, 98, 350, 36), 19)
	label("02", Rect2(555, 98, 36, 36), 17, GOLD)
	label("Настройте поведение", Rect2(596, 98, 286, 36), 19)
	restore = button("Сбросить", Rect2(924, 101, 121, 31), reset_style)
	restore.tooltip_text = "Вернуть исходные значения ползунков выбранного стиля."
	for i in Plan.NAMES.size():
		add_card(i)
	summary = label("", Rect2(571, 150, 457, 70), 17, TEXT)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in Plan.LABELS.size():
		add_slider(i)
	usage = label("", Rect2(54, 515, 312, 35), 15, MINT)
	meter = ProgressBar.new()
	meter.show_percentage = false
	meter.add_theme_stylebox_override("background", box(LINE))
	place(meter, Rect2(54, 553, 282, 9))
	status = label("", Rect2(367, 519, 676, 58), 15)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note = label("", Rect2(53, 590, 472, 62), 14, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button("Отмена  [Esc]", Rect2(540, 600, 148, 44), hide)
	inspect = button("К правилам", Rect2(698, 600, 148, 44), accept.bind(false))
	inspect.tooltip_text = "Перенести выбранный чип в «Свой чип» и открыть его правила."
	start = button("На старт  →", Rect2(856, 600, 188, 44), accept.bind(true))
	paint(start, GOLD, INK)
	hide()


func add_card(i: int) -> void:
	var x := 53 + (i % 2) * 232
	var y := 144 + (i / 2) * 91
	var card := button("", Rect2(x, y, 222, 81), choose.bind(i))
	card.tooltip_text = Plan.PLANS[i]
	cards.append(card)
	var badge := Badge.new()
	badge.kind = i
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.ink = MINT
	place(badge, Rect2(x + 10, y + 18, 44, 44))
	badges.append(badge)
	names.append(label(Plan.NAMES[i], Rect2(x + 63, y + 12, 155, 32), 17))
	tags.append(label(Plan.TAGS[i], Rect2(x + 63, y + 42, 155, 24), 13, MUTED))


func add_slider(i: int) -> void:
	var y := 235 + 69 * i
	label(Plan.LABELS[i], Rect2(555, y, 253, 32), 16)
	var value := label("", Rect2(804, y, 240, 32), 16, MINT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	levels.append(value)
	var slider := HSlider.new()
	slider.max_value = 4
	slider.step = 1
	slider.scrollable = false
	slider.tooltip_text = Plan.HELP[i]
	slider.value_changed.connect(adjust.bind(i))
	var knob := GradientTexture2D.new()
	knob.width = 14
	knob.height = 20
	knob.gradient = Gradient.new()
	knob.gradient.colors = PackedColorArray([TEXT, MINT])
	for state in ["grabber", "grabber_highlight"]:
		slider.add_theme_icon_override(state, knob)
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := box(LINE if state == "slider" else MINT)
		track.set_content_margin_all(3)
		slider.add_theme_stylebox_override(state, track)
	place(slider, Rect2(556, y + 34, 486, 36))
	sliders.append(slider)


func open(source: Loadout, slot: int, robot: String) -> void:
	profile = source
	heading.text = robot
	plans.clear()
	for chip in profile.designs:
		plans.append(Plan.new(chip))
	pick_design(slot)
	show()
	cards[plan.kind].grab_focus()


func pick_design(slot: int) -> void:
	design = slot
	refresh()


func reset_style() -> void:
	plan.select(plan.kind)
	refresh()


func choose(index: int) -> void:
	if index != plan.kind:
		plan.select(index)
		cards[index].grab_focus()
		refresh()


func adjust(value: float, index: int) -> void:
	plan.tuning[index] = int(value)
	refresh()


func refresh() -> void:
	for i in tabs.size():
		paint(tabs[i], MINT if i == design else TILE, INK if i == design else MUTED)
	for i in cards.size():
		var selected := i == plan.kind
		var bg := GOLD if selected else TILE
		paint(cards[i], bg, INK if selected else MINT)
		cards[i].add_theme_stylebox_override("normal", box(bg, GOLD if selected else LINE, 8))
		names[i].add_theme_color_override("font_color", INK if selected else TEXT)
		tags[i].add_theme_color_override("font_color", INK if selected else MUTED)
		badges[i].ink = INK if selected else MINT
		badges[i].queue_redraw()
	summary.text = Plan.PLANS[plan.kind]
	preview = plan.build()
	for i in sliders.size():
		sliders[i].set_value_no_signal(plan.tuning[i])
		var free := plan.can_adjust(i)
		sliders[i].editable = free and plan.rows.size() == Program.COACH_ROWS
		sliders[i].modulate.a = 1. if sliders[i].editable else .4
		levels[i].text = Plan.LEVELS[i][plan.tuning[i]] if free else "Вручную"
		levels[i].add_theme_color_override("font_color", MINT if free else GOLD)
	start.disabled = not preview
	inspect.disabled = not preview
	restore.disabled = plan.tuning == Plan.DEFAULTS[plan.kind]
	note.text = (
		"Применится только чип %d. Затем сохраните изменения на плате тактики." % (design + 1)
	)
	var chip := preview if preview else plan.base
	var cost := chip.load_mhz(profile.modules)
	var clock := profile.cpu()
	var color := RED if cost > clock else MINT
	meter.max_value = clock
	meter.value = cost
	meter.add_theme_stylebox_override("fill", box(color))
	usage.text = "ЦПУ   до %d / %d МГц" % [cost, clock]
	usage.add_theme_color_override("font_color", color)
	status.add_theme_color_override("font_color", color)
	status.text = "Чип укладывается в бюджет. Попробуйте его в тренировке."
	if cost > clock:
		status.text = (
			"Перегрузка. На старте реакция медленнее на %d мс. Уменьшите защиту или частоту манёвров."
			% roundi(chip.delay(clock, profile.modules) * 1000)
		)
	if not preview:
		status.add_theme_color_override("font_color", RED)
		if plan.rows.size() < Program.COACH_ROWS:
			status.text = "Нет шести свободных строк. Выберите другой чип."
		elif plan.locked.size() == Program.COACH_ROWS:
			status.text = "Все правила настроены вручную. Выберите другой чип."
		else:
			status.text = "Включите работу ног или другое правило в «Своём чипе»."
	elif plan.locked.size() or plan.extra:
		note.text = "Ручные правила сохранятся. Проверьте сочетание через «К правилам» перед стартом."
		if cost <= clock:
			if not plan.locked.is_empty():
				status.text = (
					"Правил стиля под ручным управлением — %d из %d. Тренер оставит их без изменений."
					% [plan.locked.size(), Program.COACH_ROWS]
				)
			else:
				status.text = "Стиль дополняет вашу схему. Уже включённых правил — %d." % plan.extra


func accept(equip: bool) -> void:
	if not preview:
		return
	hide()
	applied.emit(preview, design, equip)
