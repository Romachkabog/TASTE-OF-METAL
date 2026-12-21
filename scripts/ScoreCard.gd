extends "res://scripts/TacticsPanel.gd"

var lines: Array = []
var bands: Array[ColorRect] = []
var panel := Panel.new()
var legend: Label
var outcome: Label
var comparison: Label
var advice: Label
var practice: Panel
var teams: Array[Label] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(260, 147)
	size = Vector2(580, 250)
	panel.add_theme_stylebox_override("panel", box(Color("#111214f9"), Color("#4b4c4e"), 9))
	place(panel, Rect2(0, 0, 580, 250))
	label("СУДЕЙСКАЯ КАРТОЧКА", Rect2(20, 8, 228, 30), 15, GOLD)
	for i in 2:
		var team := label("", Rect2(255 + i * 155, 8, 145, 30), 14, AMBER if i == 0 else RED)
		team.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		teams.append(team)
	var columns := ["Раунд", "Попадания", "Чистый урон", "Нокдауны", "Очки"]
	for i in B.MAX_ROUNDS + 2:
		var stripe := ColorRect.new()
		stripe.mouse_filter = MOUSE_FILTER_IGNORE
		place(stripe, Rect2(8, 41 + i * 26, 564, 26))
		bands.append(stripe)
		var cells := []
		for j in columns.size():
			var cell := label(columns[j], Rect2(10 + j * 112, 41 + i * 26, 111, 26), 14, MUTED)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cells.append(cell)
		lines.append(cells)
	legend = label(
		"Левый / правый   ·   В графе нокдаунов указано, сколько раз сбит соперник.",
		Rect2(18, 213, 544, 25),
		12,
		MUTED
	)
	practice = Panel.new()
	practice.add_theme_stylebox_override("panel", box(Color("#111214f9"), Color("#4b4c4e"), 9))
	place(practice, Rect2(0, 231, 580, 147))
	mount = practice
	outcome = label("", Rect2(17, 9, 546, 28), 16, MINT)
	advice = label("", Rect2(17, 38, 546, 68), 15, TEXT)
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	comparison = label("", Rect2(17, 103, 546, 28), 14, MUTED)
	mount = null
	hide()


func show_exercise(drill, ai, last: String) -> void:
	practice.position.y = size.y + 6
	comparison.text = (
		last if last else "Первая попытка    ·    Пробел — повторить, C — изменить чип"
	)
	outcome.text = (
		("ВЫПОЛНЕНО" if drill.achieved() else "ЕЩЁ ПОПЫТКА") + "    /    " + drill.progress()
	)
	outcome.add_theme_color_override("font_color", MINT if drill.achieved() else GOLD)
	advice.text = drill.advice(ai)
	practice.show()


func display(records: Array, names: Array) -> void:
	practice.hide()
	for i in 2:
		teams[i].text = names[i].to_upper()
	var totals := [[0, 0], [0, 0], [0, 0], [0, 0]]
	var played := records.size()
	var height := 131 + played * 26
	position.y = minf(147., 515. - height)
	size.y = height
	panel.size = size
	legend.position.y = height - 37
	for i in lines.size():
		bands[i].visible = i <= played + 1
		bands[i].color = (
			Color("#443022")
			if i == played + 1
			else (Color("#252629") if i % 2 == 0 else Color("#1a1b1d"))
		)
		for cell in lines[i]:
			cell.visible = i <= played + 1
	for i in played + 1:
		var line: Array = lines[i + 1]
		var total := i == played
		var color := GOLD if total else TEXT
		line[0].text = "Итого" if total else str(i + 1)
		for cell in line:
			cell.add_theme_color_override("font_color", color)
		for metric in 4:
			var cell: Label = line[metric + 1]
			if total:
				cell.text = "%d / %d" % totals[metric]
			else:
				var entry: Dictionary = records[i]
				var values: Array = [
					entry.hits, entry.damage, [entry.downs[1], entry.downs[0]], entry.points
				][metric]
				cell.text = "%d / %d" % values
				for k in 2:
					totals[metric][k] += values[k]
	show()
