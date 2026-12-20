extends "res://scripts/TacticsPanel.gd"

signal closed
var fighters := []
var side := 0
var cursor := 0
var tabs := []
var heading: Label
var clock: Label
var resources: Label
var load_info: Label
var decision: Label
var condition: Label
var detail: Label
var reason: Label
var sample: Label
var counter: Label
var prev: Button
var next: Button
var cards: VBoxContainer
var scroll: ScrollContainer
var buttons := []
var selected := -1

# Small pixel portrait, drawn at integer scale to keep the workshop palette.
const PORTRAIT := [
	"       kkkkkkkk         ",
	"     kkggggggggkk       ",
	"    kggggooooooggk      ",
	"   kgggoooyyyyoogk      ",
	"   kggggooykkyookk      ",
	"  kkkgggooyyyyoogkkk    ",
	"  ktbkkkkkkkkkkkkgggkk  ",
	"  kbttbkkbbbbkkkggggggk ",
	"  kbbbttkkttttkbkkkkkkk ",
	"  kdkbbbkbbttbkkfdk     ",
	"  kddkkfkkkkkkffffk     ",
	" kgggkwfffddddffwwk     ",
	" kgygkfwkkkffffkkfk     ",
	" kgogkffwfkffdfkffk     ",
	" kgggkddfffdfffdffk     ",
	"  kkkkdfddddffffdk      ",
	"   kbkwdwwwwddddwk      ",
	"   kbkswwsswwwwsswk     ",
	"   kkksskddkkkkssk      ",
	"  kgkkksswwsswwsk       ",
	" kgggkkkssssssskgkk     ",
	"kggogggkkkkkkkkggogkk   ",
	"ggoooggkbtttbkgggoooggk ",
	"gooooggkbbbbbkgggooooggk"
]


func _draw() -> void:
	frame()
	draw_line(Vector2(442, 110), Vector2(442, 562), Color("#344955"))
	draw_style_box(box(Color("#162e3c"), Color("#335264"), 9), Rect2(464, 106, 584, 143))
	draw_style_box(box(Color("#0c202a"), Color("#284e56"), 9), Rect2(464, 438, 584, 124))
	var palette := {
		"k": INK,
		"g": Color("#435f72"),
		"o": Color("#d47239"),
		"y": GOLD,
		"f": Color("#efad76"),
		"d": Color("#ae6248"),
		"s": Color("#93a8ab"),
		"w": Color("#f0e2bf"),
		"t": MINT,
		"b": Color("#187c87")
	}
	for y in PORTRAIT.size():
		for x in PORTRAIT[y].length():
			var c: String = PORTRAIT[y][x]
			if c in palette:
				draw_rect(Rect2(478 + x * 4, 452 + y * 4, 4, 4), palette[c])


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	label("ГЛАВНЫЙ МЕХАНИК", Rect2(52, 33, 330, 39), 22)
	for i in 2:
		var tab := button("", Rect2(463 + i * 297, 32, 287, 40), switch.bind(i))
		tab.clip_text = true
		tabs.append(tab)
	label("КАРТОЧКИ ЧИПА", Rect2(53, 102, 220, 32), 14, MUTED)
	label("ПРИЧИНА", Rect2(295, 102, 124, 32), 14, MUTED)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, Rect2(52, 144, 373, 418))
	cards = VBoxContainer.new()
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 6)
	scroll.add_child(cards)
	clock = label("", Rect2(481, 113, 550, 27), 14, MINT)
	decision = label("", Rect2(481, 141, 548, 40), 20)
	resources = label("", Rect2(481, 184, 548, 26), 15)
	load_info = label("", Rect2(481, 211, 548, 26), 14, MUTED)
	heading = label("", Rect2(466, 261, 578, 35), 18, GOLD)
	condition = label("", Rect2(466, 299, 578, 96), 15)
	condition.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	condition.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	sample = label("", Rect2(466, 395, 580, 30), 14, MUTED)
	detail = label("", Rect2(591, 447, 442, 25), 14, MINT)
	reason = label("", Rect2(591, 473, 442, 81), 16)
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for item in [decision, clock, heading, condition, reason]:
		item.clip_text = true
		item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		item.mouse_filter = MOUSE_FILTER_PASS
	prev = button("← Раньше", Rect2(52, 600, 124, 42), shift.bind(-1))
	counter = label("", Rect2(179, 601, 113, 41), 16)
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next = button("Позже →", Rect2(295, 600, 124, 42), shift.bind(1))
	label("1 / 2   Сменить бойца", Rect2(467, 602, 265, 40), 15, MUTED)
	paint(button("[M]  Закрыть разбор", Rect2(815, 600, 232, 42), closed.emit), MINT, INK)


func open(brains: Array, names: Array) -> void:
	fighters = brains
	for i in 2:
		tabs[i].text = "%d   /   %s" % [i + 1, names[i]]
	show()
	switch(0)


func dismiss() -> void:
	hide()
	fighters = []


func switch(i: int) -> void:
	side = i
	cursor = fighters[i].cpu.trace.events.size() - 1
	for n in 2:
		paint(tabs[n], MINT if n == i else Color("#253b4b"), INK if n == i else TEXT)
	render()


func shift(step: int) -> void:
	var target := cursor + step
	if target >= 0 and target < fighters[side].cpu.trace.events.size():
		cursor = target
		render()


func render() -> void:
	for btn in buttons:
		cards.remove_child(btn)
		btn.queue_free()
	buttons.clear()
	var ai = fighters[side]
	var logbook: Array = ai.cpu.trace.events
	prev.disabled = cursor <= 0
	next.disabled = cursor >= logbook.size() - 1
	counter.text = "%02d / %02d" % [cursor + 1, logbook.size()]
	selected = -1
	for item in [clock, resources, load_info, heading, condition, sample, reason, decision, detail]:
		item.text = ""
		item.tooltip_text = ""
	if cursor < 0:
		decision.text = "Жду первого решения"
		reason.text = "Продолжи тренировку. После первого выбора чипа здесь появится разбор."
		return
	var e: Dictionary = logbook[cursor]
	clock.text = "До гонга %.2f с     /     %s" % [e.time, e.state]
	decision.text = e.action
	resources.text = e.resources
	load_info.text = e.cpu
	var focus := 0
	for row in e.rows:
		if row.id == e.pick:
			focus = buttons.size()
		var slot: Dictionary = ai.program.slots[row.id]
		var btn := button("", Rect2(), select.bind(buttons.size()))
		remove_child(btn)
		cards.add_child(btn)
		btn.custom_minimum_size = Vector2(0, 47)
		var title := label(
			"%02d   %s" % [row.id + 1, Program.ACTIONS[slot.action]], Rect2(12, 0, 222, 47), 15
		)
		title.reparent(btn, false)
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var status := label(
			row.tag, Rect2(243, 0, 114, 47), 14, MINT if row.id == e.pick else MUTED
		)
		status.reparent(btn, false)
		btn.tooltip_text = title.text
		buttons.append(btn)
	if buttons.is_empty():
		reason.text = "Нет включённых карточек. Добавь условие и действие в Тактике."
		return
	select(focus)
	scroll.set_deferred("scroll_vertical", maxi(0, focus - 3) * 53)


func select(index: int) -> void:
	if selected >= 0:
		paint(buttons[selected], Color("#192f3e"), TEXT)
	selected = index
	paint(buttons[index], Color("#315365"), TEXT)
	var ai = fighters[side]
	var e: Dictionary = ai.cpu.trace.events[cursor]
	var row: Dictionary = e.rows[index]
	var slot: Dictionary = ai.program.slots[row.id]
	heading.text = (
		"%02d   %s    /    приоритет %d" % [row.id + 1, Program.ACTIONS[slot.action], slot.priority]
	)
	condition.text = row.details
	sample.text = row.age
	detail.text = "РАЗБОР    /    " + row.tag.to_upper()
	reason.text = row.reason
	for item in [decision, clock, heading, condition, reason]:
		item.tooltip_text = item.text


func handle(key: Key) -> void:
	match key:
		KEY_M, KEY_ESCAPE, KEY_SPACE, KEY_P:
			closed.emit()
		KEY_LEFT:
			shift(-1)
		KEY_RIGHT:
			shift(1)
		KEY_1:
			switch(0)
		KEY_2:
			switch(1)
