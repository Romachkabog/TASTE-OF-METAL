extends "res://scripts/ChipScreen.gd"

signal applied(chip: Program)
const Library = preload("res://scripts/ChipLibrary.gd")
const Style = Program.Style

var library: Library
var draft: Program
var profile: Loadout
var picks: Array[OptionButton] = []
var robot_heading: Label
var cost: Label
var count: Label
var info: Label
var notice: Label
var list: ItemList
var title: LineEdit
var save_button: Button
var delete_button: Button
var load_button: Button
var selected := -1
var pending := ""


func _draw() -> void:
	super()
	draw_line(Vector2(555, 108), Vector2(555, 560), BORDER)
	for i in picks.size():
		draw_style_box(box(TILE), Rect2(52, 144 + i * 75, 478, 68))


func _ready() -> void:
	prepare_style()
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	robot_heading = heading("", Rect2(62, 15, 500, 48), 24, ORANGE)
	label("ПАССИВНЫЕ НАСТРОЙКИ", Rect2(54, 100, 435, 30), 15, MINT)
	for i in Style.LABELS.size():
		var y := 144 + i * 75
		label(Style.LABELS[i], Rect2(66, y + 5, 180, 34), 16)
		label(Style.HELP[i], Rect2(66, y + 37, 456, 26), 14, ASH)
		var choice := OptionButton.new()
		choice.fit_to_longest_item = false
		choice.add_theme_font_size_override("font_size", 15)
		for j in Style.CHOICES[i].size():
			choice.add_item(
				"%s   ·   %d МГц" % [Style.CHOICES[i][j], 0 if j == 0 else Style.COST[i]]
			)
		choice.item_selected.connect(change.bind(i))
		place(choice, Rect2(263, y + 5, 255, 34))
		paint(choice, DARK, MINT)
		picks.append(choice)
	cost = label("", Rect2(55, 522, 479, 53), 15, MINT)
	heading("БИБЛИОТЕКА ЧИПОВ", Rect2(581, 15, 340, 48), 22)
	count = label("", Rect2(930, 15, 114, 48), 18, MINT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("Имя копии", Rect2(582, 100, 120, 32), 14, ASH)
	title = LineEdit.new()
	title.max_length = Library.NAME_LENGTH
	title.placeholder_text = "Например, «Ближний бой»"
	title.text_changed.connect(rename_copy)
	place(title, Rect2(581, 138, 325, 40))
	save_button = button("Записать", Rect2(915, 138, 130, 40), write)
	paint(save_button, Color("#254947"), MINT)
	list = ItemList.new()
	list.add_theme_stylebox_override("panel", box(DARK, BORDER))
	list.add_theme_constant_override("v_separation", 6)
	list.add_theme_font_size_override("font_size", 16)
	list.item_selected.connect(choose)
	list.add_theme_stylebox_override("selected", box(Color("#254947")))
	list.add_theme_stylebox_override("selected_focus", box(Color("#254947")))
	list.add_theme_color_override("font_selected_color", MINT)
	place(list, Rect2(581, 193, 464, 194))
	info = label("", Rect2(582, 395, 460, 33), 14, ASH)
	load_button = button("Загрузить", Rect2(581, 437, 289, 40), take)
	delete_button = button("Удалить", Rect2(881, 437, 164, 40), remove)
	paint(delete_button, Color("#432833"), RED)
	notice = label("", Rect2(582, 486, 462, 82), 15)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label("Проверьте комплект перед выходом на ринг.", Rect2(54, 600, 570, 44), 15, ASH)
	button("Отмена  [Esc]", Rect2(640, 600, 155, 44), hide)
	paint(button("Применить к чипу", Rect2(805, 600, 240, 44), confirm), ORANGE, DARK)
	hide()


func open(source: Loadout, design: int, file: String, locked: bool) -> void:
	profile = source
	draft = source.designs[design].copy()
	robot_heading.text = "СТИЛЬ   /   ЧИП %02d" % (design + 1)
	library = Library.new(file, locked)
	save_button.disabled = locked or library.damaged
	title.editable = not save_button.disabled
	rebuild()
	refresh()
	show()
	picks[0].grab_focus()


func rebuild(index := -1) -> void:
	list.clear()
	count.text = "%02d   /   %d" % [library.entries.size(), Library.LIMIT]
	for item in library.entries:
		list.add_item("%02d     %s" % [list.item_count + 1, item.title])
	if index >= 0:
		list.select(index)
		list.ensure_current_is_visible()
	choose(index)


func choose(index: int) -> void:
	selected = index
	reset_message()
	load_button.disabled = index < 0
	delete_button.disabled = index < 0 or save_button.disabled
	if index < 0:
		title.text = ""
		info.text = (
			"Выберите схему из списка." if list.item_count else "В библиотеке пока нет схем."
		)
		return
	title.text = library.entries[index].title
	var chip := library.fetch(index)
	var total := chip.load_mhz(profile.modules)
	info.text = (
		"%d правил   ·   %d МГц   ·   %s"
		% [chip.active_count(), total, balance_text(profile.cpu() - total)]
	)


func reset_message() -> void:
	pending = ""
	notice.text = "Запись и удаление сразу меняют библиотеку. Чтобы сохранить ещё одну копию, введите новое имя."
	if library.damaged:
		notice.text = "Файл библиотеки не читается. Запись отключена, исходный файл сохранён."
	elif library.read_only:
		notice.text = "В локальном PvP можно брать копии из общей библиотеки. Ваша тактика останется в этом матче."


func rename_copy(_value: String) -> void:
	reset_message()


func change(value: int, index: int) -> void:
	draft.style.values[index] = value
	reset_message()
	refresh()


func refresh() -> void:
	for i in picks.size():
		picks[i].select(draft.style.values[i])
	var clock := profile.cpu()
	var total := draft.load_mhz(profile.modules)
	cost.text = (
		"Настройки   %d МГц     ·     С модулями   %d / %d МГц" % [draft.style.cost(), total, clock]
	)
	cost.text += "\n" + balance_text(clock - total)
	cost.add_theme_color_override("font_color", RED if total > clock else MINT)
	if total > clock:
		cost.text += (
			"   ·   На старте   +%d мс" % roundi(draft.delay(clock, profile.modules) * 1000)
		)


func ask(key: String, text: String) -> bool:
	if pending == key:
		pending = ""
		return true
	pending = key
	notice.text = text
	return false


func write() -> void:
	var key := title.text.strip_edges()
	if key.is_empty():
		notice.text = "Введите имя для этой схемы."
		return
	var index := library.find(key)
	if index < 0 and library.entries.size() >= Library.LIMIT:
		notice.text = "Все места заняты. Выберите запись для замены или удалите одну из схем."
		return
	if (
		index >= 0
		and not ask("save" + key, "Нажмите «Записать» ещё раз, чтобы заменить «%s»." % key)
	):
		return
	if library.store(key, draft, index >= 0) != OK:
		notice.text = "Не удалось записать схему. Библиотека сохранена без изменений."
		return
	rebuild(library.find(key))
	notice.text = "Копия сохранена. Изменения робота применяются отдельно."


func take() -> void:
	if (
		selected < 0
		or not ask("take", "Нажмите «Загрузить» ещё раз для замены правил и настроек в черновике.")
	):
		return
	draft = library.fetch(selected)
	refresh()
	notice.text = "Схема загружена в черновик. Нажмите «Применить к чипу», чтобы вернуться к правилам."


func remove() -> void:
	if (
		selected < 0
		or not ask(
			"remove",
			"Нажмите «Удалить» ещё раз, чтобы стереть «%s»." % library.entries[selected].title
		)
	):
		return
	if library.erase(selected) != OK:
		notice.text = "Не удалось удалить запись."
		return
	rebuild()
	notice.text = "Запись удалена. Чипы на роботах сохранены."


func confirm() -> void:
	hide()
	applied.emit(draft)
