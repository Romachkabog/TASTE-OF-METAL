extends "res://scripts/GarageStyle.gd"


# Estimate the same worst-case poll as the scheduler, including module discounts.
static func balance_text(free: int) -> String:
	return "Свободно %d МГц" % free if free >= 0 else "Перегрузка %d МГц" % -free


static func budget_color(free: int) -> Color:
	return MINT if free >= 0 else RED


func button(title: String, rect: Rect2, callback: Callable) -> Button:
	var btn := super(title, rect, callback)
	style_action(btn)
	return btn


func paint(btn: Button, fill: Color, text_color: Color) -> void:
	super(btn, fill, text_color)
	btn.add_theme_color_override("font_focus_color", text_color)
	btn.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, PAPER, 2))


# Alphabetize the view only. Stored actions and sensors always use Program IDs.
static func sort_key(text: String) -> String:
	return text.trim_prefix("≈ ").to_lower().replace("ё", "е")


static func populate_choices(menu: OptionButton, labels: Array, on_pick: Callable) -> void:
	var ids := range(labels.size())
	ids.sort_custom(func(a, b): return sort_key(labels[a]) < sort_key(labels[b]))
	for id in ids:
		menu.add_item(labels[id], id)
	menu.item_selected.connect(select_choice.bind(menu, on_pick))


static func select_choice(index: int, menu: OptionButton, on_pick: Callable) -> void:
	on_pick.call(menu.get_item_id(index))
