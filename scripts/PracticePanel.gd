extends "res://scripts/TacticsPanel.gd"

const Practice = preload("res://scripts/Practice.gd")
const Portrait = preload("res://scripts/FighterPortrait.gd")
const BRIEFS := [
	"Клепальщик держит кулаки у маски и встречает замах высоким блоком. Найдите просвет под локтями.",
	"Гром начинает с натиска. Дайте ему вложиться в удар и поймайте момент, когда рука идёт назад.",
	"Барон идёт в таран. Освободите линию атаки, затем вернитесь на ударную дистанцию.",
	"Фантом любит отвечать на замах. Меняйте высоту удара в серии, чтобы обойти защиту."
]
const TASKS := [
	"Дважды попасть в корпус мимо блока.",
	"Попасть приёмом «Ответный удар».",
	"Попасть за 2,5 с после отскока или ухода вбок.",
	"Попасть вторым или следующим ударом комбо."
]
const TIPS := [
	"Вблизи поднимите приоритет апперкота в корпус. На подходе пробуйте прямой в корпус.",
	"Проверяйте возврат руки каждые 50 мс. Поставьте ответ выше обычного джеба.",
	"На сближение или замах назначьте уход вбок. Оставьте запас сил для удара в корпус.",
	"Начните с корпуса, дайте джеб и вернитесь к рёбрам. Оставьте продолжение при блоке и промахе."
]
signal chosen(id: int, demo: bool)
var picks: Array[Button] = []
var rival := Portrait.new()
var pick := 0
var goal: Label
var plan: Label
var hint: Label
var caption: Label
var last: Label
var previous := ["", "", "", ""]


func _draw() -> void:
	frame()
	draw_style_box(box(Color("#26282b")), Rect2(376, 109, 669, 213))
	draw_style_box(box(Color("#26282b"), Color("#35525b")), Rect2(376, 343, 669, 158))
	draw_rect(Rect2(376, 351, 4, 142), MINT)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	label("ПРАКТИКА", Rect2(54, 27, 370, 50), 25)
	var info := label(
		"ЛЕВЫЙ УГОЛ     /     1 РАУНД     /     15 С", Rect2(490, 31, 555, 44), 15, GOLD
	)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in Practice.TITLES.size():
		var tab := button(
			"  0%d     %s" % [i + 1, Practice.TITLES[i]],
			Rect2(54, 109 + 70 * i, 297, 58),
			select.bind(i)
		)
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_font_size_override("font_size", 17)
		picks.append(tab)
	label("КАК ПРОБОВАТЬ", Rect2(55, 409, 290, 26), 13, GOLD)
	paragraph(
		"Пример займёт «Чип 1» на копии робота. В задании 04 есть и второй чип. X меняет их местами, C открывает редактор.",
		Rect2(55, 443, 286, 121),
		15,
		MUTED
	)
	place(rival, Rect2(805, 108, 233, 214))
	caption = label("", Rect2(401, 123, 417, 33), 16, RED)
	plan = paragraph("", Rect2(401, 163, 398, 140), 17, TEXT)
	label("ЗАДАЧА", Rect2(401, 353, 600, 26), 13, MINT)
	goal = label("", Rect2(401, 378, 630, 38), 20)
	hint = paragraph("", Rect2(401, 427, 617, 70), 16, MUTED)
	last = label("", Rect2(377, 520, 672, 43), 15, GOLD)
	button("Закрыть   Esc", Rect2(54, 600, 209, 46), hide)
	button("Своя программа   A", Rect2(377, 600, 302, 46), apply.bind(false))
	paint(button("Загрузить пример   Enter", Rect2(692, 600, 353, 46), apply.bind(true)), GOLD, INK)
	hide()


func paragraph(value: String, rect: Rect2, px: int, tint: Color) -> Label:
	var item := label("", rect, px, tint)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.text = value
	item.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return item


func select(id: int) -> void:
	pick = id
	for i in picks.size():
		paint(picks[i], GOLD if i == id else Color("#26282b"), INK if i == id else TEXT)
	var bot := Practice.opponent(id)
	rival.pose(bot.kit, true)
	caption.text = "СОПЕРНИК    /    " + bot.kit.title.to_upper()
	plan.text = BRIEFS[id]
	goal.text = TASKS[id]
	hint.text = TIPS[id]
	last.text = previous[id] if previous[id] else "В зачёт идут только чистые попадания с уроном."


func apply(demo: bool) -> void:
	hide()
	chosen.emit(pick, demo)


func handle(key: Key) -> void:
	match key:
		KEY_ESCAPE, KEY_U:
			hide()
		KEY_A:
			apply(false)
		KEY_ENTER, KEY_KP_ENTER:
			apply(true)
		KEY_1, KEY_2, KEY_3, KEY_4:
			select(key - KEY_1)
		KEY_UP, KEY_DOWN:
			select(wrapi(pick + (1 if key == KEY_DOWN else -1), 0, picks.size()))
