extends RefCounted

# Stable indices in the saved program. Defaults preserve the automatic policy.
enum { AIM, HAND, SERIES, REST, FLANK }
const LABELS := ["Цель удара", "Первая рука", "Длина серии", "Восстановление", "Обход"]
const CHOICES := [
	["По ситуации", "Голова", "Корпус", "Ноги"],
	["По ситуации", "Левая", "Правая"],
	["До 3 ударов", "Один удар", "До 2 ударов", "До 4 ударов", "До 5 ударов"],
	["До 64%", "До 50%", "До 80%"],
	["По ситуации", "Слева", "Справа"]
]
const HELP := [
	"Только для удара с автовыбором цели.",
	"Начинает серию, если приём допускает выбор руки.",
	"Робот может отойти раньше, если потеряет позицию.",
	"Сколько выносливости набрать во время отдыха.",
	"Куда смещаться, если путь свободен."
]
const LIMITS := [3, 1, 2, 4, 5]
const COST := [2, 1, 2, 1, 1]
var values := [0, 0, 0, 0, 0]


func cost() -> int:
	var total := 0
	for i in values.size():
		if values[i] != 0:
			total += COST[i]
	return total


func series_limit() -> int:
	return LIMITS[values[SERIES]]


func resume_at(normal: float) -> float:
	match values[REST]:
		1:
			return 50.
		2:
			return 80.
	return normal


func restore(raw: Variant) -> bool:
	if not raw is Array or raw.size() != CHOICES.size():
		return false
	for i in raw.size():
		var v: Variant = raw[i]
		if not (v is int or v is float) or v != floor(v) or v < 0 or v >= CHOICES[i].size():
			return false
	for i in raw.size():
		values[i] = int(raw[i])
	return true
