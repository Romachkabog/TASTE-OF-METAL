extends "res://scripts/GarageStyle.gd"

signal done(install: bool)

const Studio = preload("res://scripts/RiveterStudio.gd")
var stand: Studio
var stance: Button
var apply: Button
var details: Label
var trial: Loadout
var phantom := false
var title: Label
var series: Label


func _ready() -> void:
	prepare_style()
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	title = heading("", Rect2(61, 10, 326, 56), 30)
	series = heading("", Rect2(390, 11, 235, 56), 18, ORANGE)
	stance = action("", Rect2(674, 16, 212, 46), flip)
	action("Общий вид", Rect2(897, 16, 179, 46), reset_view)
	details = label("", Rect2(216, 593, 640, 82), 14, PAPER)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action("Назад    Esc", Rect2(24, 605, 170, 47), close.bind(false))
	apply = action("В ЧЕРНОВИК", Rect2(873, 605, 203, 47), close.bind(true), true)
	hide()


func open(profile: Loadout, red: bool, league := false) -> void:
	if stand:
		return
	phantom = league
	title.text = "ФАНТОМ" if league else "КЛЕПАЛЬЩИК"
	series.text = "СРЕДНИЙ    /    ЛИГА" if league else "001    /    ЦЕХ"
	trial = profile.copy()
	trial.kit.models.fill(3 if league else 2)
	trial.kit.riveter = not league
	trial.kit.welding_mask = not league
	trial.kit.finish = 0
	var removed := trial.modules.fit(trial.kit)
	var note := "В черновике заменятся все 10 деталей. Имя, чипы и жесты сохранятся."
	if removed:
		var names := PackedStringArray()
		for id in removed:
			names.append(Loadout.Rack.NAMES[id])
		note = "Замена 10 деталей. Будут сняты модули — " + ", ".join(names)
	details.text = "Мышь — поворот и высота     /     Колесо — масштаб\n" + note
	details.tooltip_text = note
	stand = Studio.new()
	place(stand, Rect2(0, 79, 1100, 510))
	show()
	stand.display(trial.kit, red)
	stance.text = "Опустить руки"
	stance.grab_focus()


func flip() -> void:
	stand.guard = not stand.guard
	stance.text = "Опустить руки" if stand.guard else "Боевая стойка"
	stand.pose()


func reset_view() -> void:
	stand.yaw = .39
	stand.zoom = 1.
	stand.height = 1.02
	stand.view()


func close(install: bool) -> void:
	if not stand:
		return
	stand.queue_free()
	stand = null
	hide()
	done.emit(install)
	trial = null
