extends RefCounted

const P = preload("res://scripts/ChipProgram.gd")
const S = P.Sensor
const A = P.Action

const NAMES := [
	"Универсал", "Прессинг", "Контратакер", "Панчер", "Аутбоксёр", "Инфайтер", "Кикбоксёр", "Борец"
]
const TAGS := [
	"Смена целей",
	"Серии вперёд",
	"Удар в ответ",
	"Тяжёлые удары",
	"На дистанции",
	"Вплотную",
	"Удары ногами",
	"Таран и лариат"
]
const PLANS := [
	"Меняет цель по ходу боя. Против высокого блока бьёт в корпус.",
	"Врывается с разбега. В тесном бою или после попадания бьёт кроссом.",
	"Встречает атаку блоком и бьёт, пока соперник возвращает руку.",
	"Готовит оверхенд, а при сближении бьёт хуком в голову.",
	"Держит соперника джебом и встречает его прямым на отходе.",
	"Сокращает дистанцию и чередует апперкоты в голову и корпус.",
	"Бьёт ногой по опоре. При сближении встречает ударом в корпус.",
	"Заходит плечом с разбега. Вблизи проводит лариат предплечьем."
]
const LABELS := ["Напор", "Защита", "Работа ног", "Запас сил"]
const LEVELS := [
	["Выжидает", "Осторожно", "Умеренно", "Атакует", "Давит"],
	["Редкий блок", "Реже", "Обычно", "Чаще", "Сразу в блок"],
	["Без манёвра", "Редко", "Умеренно", "Часто", "Постоянно"],
	["При 20 %", "При 25 %", "При 30 %", "При 40 %", "При 45 %"]
]
const HELP := [
	"Чем выше напор, тем раньше робот выбирает атаку и тем короче пауза между приёмами.",
	"Чаще проверяет замах противника и отдаёт приоритет блоку. Требуется больше МГц.",
	"Как часто робот пробует специальный манёвр. Обычные шаги доступны всегда.",
	"При каком остатке выносливости пора передохнуть. Большой запас сокращает время в атаке."
]
const DEFAULTS := [
	[2, 2, 2, 2],
	[4, 1, 2, 1],
	[1, 4, 2, 3],
	[3, 2, 1, 3],
	[1, 3, 4, 2],
	[3, 2, 3, 1],
	[2, 2, 3, 3],
	[4, 1, 1, 3]
]
# Basic punch, two signature moves, then a footwork trigger.
const MOVES := [
	[A.ADAPT, S.HIGH_GUARD, A.RIBS, S.RETURNING, A.CROSS, S.MISSED, A.LEFT],
	[A.BODY, S.FAR, A.RUSH, S.LANDED, A.CROSS, S.FAR, A.DASH],
	[A.JAB, S.RETURNING, A.COUNTER, S.INSIDE, A.RIBS, S.CHARGING, A.CUT],
	[A.BODY, S.NEAR, A.OVERHAND, S.INSIDE, A.HOOK, S.BLOCKED, A.RIGHT],
	[A.JAB, S.INSIDE, A.RETREAT, S.RETURNING, A.CHECK_HOOK, S.ATTACK, A.BOUNCE],
	[A.ADAPT, S.INSIDE, A.UPPERCUT, S.NEAR, A.RIBS, S.FAR, A.DASH],
	[A.BODY, S.ALWAYS, A.LOW_KICK, S.ALWAYS, A.KICK, S.MISSED, A.CUT],
	[A.BODY, S.FAR, A.RAM, S.NEAR, A.LARIAT, S.BLOCKED, A.LEFT]
]

# Sliders affect these positions in rules(), independent of their order on the board.
const CONTROLS := [[1, 2, 3], [0], [4], [2, 3, 5]]

var base: P
var kind := 0
var tuning: Array
var rows: Array = []
var locked: Array[int] = []
var extra := 0


func _init(source: P) -> void:
	base = source.copy()
	if not base.coach.is_empty():
		kind = base.coach.kind
		tuning = base.coach.tuning.duplicate()
		rows = base.coach.rows.duplicate()
		var original := rules()
		for role in rows.size():
			# A manual edit, even disabling a rule, takes precedence permanently.
			if rows[role] < 0 or base.slots[rows[role]] != original[role]:
				locked.append(role)
	else:
		var stock := -1
		for i in P.PRESETS.size():
			if base.slots == P.new(i).slots:
				stock = i
				break
		if stock >= 0:
			kind = [0, 1, 2, 7, 4, 6][stock]
			rows = range(P.COACH_ROWS)
			# The stock counter preset has a seventh active rule.
			if stock == 2:
				base.slots[6] = P.new().slots[6]
		else:
			# Older custom programs have no ownership data. Only use blank cells.
			var blank := P.rule(S.NEAR, A.ADAPT, 50, false)
			for i in base.slots.size():
				if base.slots[i] == blank:
					rows.append(i)
					if rows.size() == P.COACH_ROWS:
						break
		tuning = DEFAULTS[kind].duplicate()
	for i in base.slots.size():
		if base.slots[i].enabled and i not in rows:
			extra += 1


func select(index: int) -> void:
	kind = index
	tuning = DEFAULTS[index].duplicate()


func rules() -> Array:
	var attack: int = tuning[0]
	var guard: int = tuning[1]
	var steps: int = tuning[2]
	var reserve: int = [20, 25, 30, 40, 45][tuning[3]]
	var moves: Array = MOVES[kind]
	var block := P.rule(S.ATTACK, A.BLOCK, 61 + 9 * guard)
	block.poll_ms = [500, 200, 100, 100, 50][guard]
	block.cooldown = [21, 15, 10, 5, 0][guard]
	var basic := P.rule(S.NEAR, moves[0], 32 + 6 * attack)
	basic.cooldown = [10, 8, 6, 3, 0][attack]
	var first := P.rule(moves[1], moves[2], 65 + 6 * attack)
	var second := P.rule(moves[3], moves[4], 61 + 6 * attack)
	if kind == 1:
		second.link = P.Link.ANY
		second.secondary = S.INSIDE
	if kind == 3:
		second.priority = first.priority + 1
	for slot in [first, second]:
		slot.energy = reserve
		var heavy: bool = slot.action in P.RUNS or slot.action in P.LEGS or slot.action == A.LARIAT
		slot.cooldown = (50 if heavy else 30) - attack * 4
		if slot.sensor == S.FAR:
			slot.poll_ms = 200
	var feet := P.rule(moves[5], moves[6], 56 + steps * 9, steps > 0)
	if kind == 4:
		feet.link = P.Link.ANY
		feet.secondary = S.INSIDE
	elif moves[6] in [A.LEFT, A.RIGHT, A.CUT]:
		feet.link = P.Link.ANY
		feet.secondary = S.ROPES
	feet.cooldown = 50 - steps * 9
	feet.poll_ms = [500, 500, 200, 100, 100][steps]
	var rest := P.rule(S.TIRED, A.REST, 90)
	rest.threshold = reserve
	rest.poll_ms = 500
	return [block, basic, first, second, feet, rest]


func can_adjust(index: int) -> bool:
	for role in CONTROLS[index]:
		if role not in locked:
			return true
	return false


func build() -> P:
	if rows.size() < P.COACH_ROWS or locked.size() == P.COACH_ROWS:
		return null
	var chip := base.copy()
	var next := rules()
	var owned := rows.duplicate()
	for role in rows.size():
		if role in locked:
			owned[role] = -1
		else:
			chip.slots[rows[role]] = next[role]
	if chip.active_count() == 0:
		return null
	chip.coach = {"kind": kind, "tuning": tuning.duplicate(), "rows": owned}
	return chip
