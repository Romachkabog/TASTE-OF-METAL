class_name ChipProgram
extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
const Rack = preload("res://scripts/ModuleRack.gd")
const Rig = preload("res://scripts/ActiveRig.gd")

# IDs already in garage saves stay in their original order.
enum Sensor {
	ALWAYS,
	NEAR,
	FAR,
	ATTACK,
	GUARD,
	RETURNING,
	TIRED,
	HEAD,
	TORSO,
	FOE_TIRED,
	ARM,
	HIGH,
	LOW,
	HIGH_GUARD,
	LOW_GUARD,
	ROPES,
	CORNERED,
	LANDED,
	BLOCKED,
	MISSED,
	MY_HEAD,
	MY_TORSO,
	INSIDE,
	CHARGING,
	DISTANCE,
	HEAT,
	FOE_HEAT,
	LEG,
	FOE_ARM,
	FOE_LEG,
	FAULT,
	FOE_FAULT,
	HIST_HIGH,
	HIST_LOW,
	HIST_GUARD,
	HIST_BACK,
	HIST_SIDE,
	HIST_RUN,
	SHOULDER_L,
	SHOULDER_R,
	ELBOW_L,
	ELBOW_R,
	LEG_HEAT_L,
	LEG_HEAT_R,
	ARM_LOAD_L,
	ARM_LOAD_R,
	LEG_LOAD_L,
	LEG_LOAD_R,
	SAFETY_CHARGE,
	TRIPLE_READY,
	RECHARGED
}
enum Action {
	ADAPT,
	HEAD,
	BODY,
	LEGS,
	BLOCK,
	BACK,
	CLOSE,
	REST,
	HOOK,
	UPPERCUT,
	OVERHAND,
	JAB,
	CROSS,
	RIBS,
	COVER_HIGH,
	COVER_LOW,
	LEFT,
	RIGHT,
	SLIP,
	RUSH,
	RETREAT,
	HEADBUTT,
	RAM,
	COUNTER,
	KICK,
	DASH,
	BOUNCE,
	CUT,
	LARIAT,
	SUPERMAN,
	KNEE,
	LOW_KICK,
	FLYING_KICK,
	CHECK_HOOK
}
enum Link { SINGLE, ALL, ANY, UNLESS }
const ATTACKS := [
	Action.ADAPT,
	Action.HEAD,
	Action.BODY,
	Action.LEGS,
	Action.HOOK,
	Action.UPPERCUT,
	Action.OVERHAND,
	Action.JAB,
	Action.CROSS,
	Action.RIBS,
	Action.RUSH,
	Action.RETREAT,
	Action.HEADBUTT,
	Action.RAM,
	Action.COUNTER,
	Action.KICK,
	Action.LARIAT,
	Action.SUPERMAN,
	Action.KNEE,
	Action.LOW_KICK,
	Action.FLYING_KICK,
	Action.CHECK_HOOK
]
const Stance = preload("res://scripts/BoxingStance.gd")
const HAND_MOVES := [
	Action.ADAPT,
	Action.HEAD,
	Action.BODY,
	Action.LEGS,
	Action.HOOK,
	Action.CHECK_HOOK,
	Action.UPPERCUT,
	Action.OVERHAND,
	Action.RIBS,
	Action.COUNTER,
	Action.RETREAT,
	Action.RUSH,
	Action.LARIAT,
	Action.SUPERMAN
]
var stance := Stance.new()
const JUMPS := [Action.SUPERMAN, Action.KNEE, Action.FLYING_KICK]
const LEGS := [Action.KICK, Action.LOW_KICK, Action.KNEE, Action.FLYING_KICK]
const BURSTS := [Action.DASH, Action.BOUNCE, Action.CUT]
const REACH := {
	Action.CHECK_HOOK: Vector2(.80, 1.02),
	Action.LARIAT: Vector2(.82, 1.09),
	Action.SUPERMAN: Vector2(1.24, 1.61),
	Action.KNEE: Vector2(1.04, 1.25),
	Action.LOW_KICK: Vector2(.95, 1.22),
	Action.FLYING_KICK: Vector2(1.35, 1.72)
}
const DEFENSE := [
	Action.BLOCK,
	Action.COVER_HIGH,
	Action.COVER_LOW,
	Action.BACK,
	Action.SLIP,
	Action.BOUNCE,
	Action.CUT
]
const RUNS := [Action.RUSH, Action.RAM]
const PERCENT := [
	Sensor.TIRED,
	Sensor.HEAD,
	Sensor.TORSO,
	Sensor.FOE_TIRED,
	Sensor.MY_HEAD,
	Sensor.MY_TORSO,
	Sensor.HEAT,
	Sensor.FOE_HEAT,
	Sensor.ARM,
	Sensor.LEG,
	Sensor.FOE_ARM,
	Sensor.FOE_LEG
]
const LINKS := ["Одно условие", "И", "ИЛИ", "И НЕ"]
const Memory = preload("res://scripts/FightMemory.gd")
const HISTORY := {
	Sensor.HIST_HIGH: Memory.HIGH,
	Sensor.HIST_LOW: Memory.LOW,
	Sensor.HIST_GUARD: Memory.GUARD,
	Sensor.HIST_BACK: Memory.BACK,
	Sensor.HIST_SIDE: Memory.SIDE,
	Sensor.HIST_RUN: Memory.RUN
}
var memory := Memory.new()
var readout := preload("res://scripts/OpponentRead.gd").new()
const ESTIMATES := [
	Sensor.HEAD,
	Sensor.TORSO,
	Sensor.FOE_ARM,
	Sensor.FOE_LEG,
	Sensor.FOE_TIRED,
	Sensor.FOE_HEAT,
	Sensor.FOE_FAULT
]

const SENSORS := [
	"Всегда",
	"В зоне удара",
	"Враг далеко",
	"Враг атакует",
	"Враг в блоке",
	"Враг убирает руку",
	"Мой заряд",
	"≈ Голова врага",
	"≈ Корпус врага",
	"≈ Стамина врага",
	"Моя рука",
	"Атака в голову",
	"Атака ниже головы",
	"Блок сверху",
	"Блок снизу",
	"Я у канатов",
	"Враг у канатов",
	"Я попал",
	"Я попал в блок",
	"Я промахнулся",
	"Моя голова",
	"Мой корпус",
	"Вплотную",
	"Враг разгоняется",
	"Дистанция",
	"Нагрев ЦПУ",
	"≈ Нагрев врага",
	"Моя нога",
	"≈ Рука врага",
	"≈ Нога врага",
	"Мой привод отказал",
	"Отказ у врага",
	"Память · верх",
	"Память · низ",
	"Память · блок",
	"Память · отход",
	"Память · обход",
	"Память · сближение",
	"Нагрев левого плеча",
	"Нагрев правого плеча",
	"Нагрев левого локтя",
	"Нагрев правого локтя",
	"Нагрев левой ноги",
	"Нагрев правой ноги",
	"Нагрузка левой руки",
	"Нагрузка правой руки",
	"Нагрузка левой ноги",
	"Нагрузка правой ноги",
	"Аварийный запас",
	"Готов к тройке",
	"Заряд восстановлен"
]
const ACTIONS := [
	"Выбрать цель",
	"В голову",
	"В корпус",
	"По ногам",
	"Блок",
	"Шаг назад",
	"Сблизиться",
	"Восстановиться",
	"Хук в голову",
	"Апперкот в голову",
	"Оверхенд",
	"Джеб ведущей",
	"Кросс задней",
	"Апперкот в корпус",
	"Высокий блок",
	"Низкий блок",
	"Обход слева",
	"Обход справа",
	"Уклон",
	"Удар с подшагом",
	"Прямой на отходе",
	"Удар головой",
	"Таран плечом",
	"Ответный удар",
	"Ногой в корпус",
	"Рывок вперёд",
	"Отскок назад",
	"Уход вбок",
	"Лариат",
	"Супермен",
	"Колено в прыжке",
	"Лоу-кик",
	"Ногой в прыжке",
	"Чек-хук с уходом"
]
const SENSOR_MHZ := [
	2,
	4,
	4,
	12,
	10,
	11,
	5,
	8,
	8,
	9,
	7,
	14,
	14,
	11,
	11,
	4,
	6,
	4,
	5,
	4,
	5,
	5,
	6,
	8,
	5,
	4,
	8,
	7,
	9,
	9,
	5,
	10,
	12,
	12,
	10,
	10,
	10,
	10,
	6, 6, 6, 6, 8, 8, 4, 4, 4, 4, 5, 12, 5
]
const ACTION_MHZ := [
	18,
	10,
	8,
	14,
	9,
	7,
	6,
	5,
	14,
	15,
	13,
	8,
	11,
	14,
	7,
	7,
	8,
	8,
	13,
	16,
	11,
	13,
	18,
	14,
	17,
	10,
	11,
	13,
	14,
	18,
	19,
	14,
	21,
	16
]
const PRESETS := ["Баланс", "Натиск", "Контратака", "Тяжёлый пресс", "На дистанции", "По опорам"]
const DESCRIPTIONS := [
	"Ставит блок, бережёт энергию и бьёт по ногам под защитой.",
	"С подшагом бьёт в корпус. На средней дистанции бьёт кулаком в прыжке.",
	"Уходит с линии атаки. Отвечает прямым, вблизи бьёт снизу в корпус.",
	"Таран плечом, лариат предплечьем и удар головой вблизи.",
	"Отскакивает от атак, меняет угол у канатов и врывается с прямым.",
	"Удар ногой в прыжке, лоу-кик и прямой удар ногой в корпус."
]
const PERIODS := [1000, 500, 200, 100, 50]
const DEFAULT_MS := 100
const PAGE_SIZE := 6
const SIZE := 48
const Style = preload("res://scripts/ChipStyle.gd")
const MIN_ACTIVE := 1
const COACH_ROWS := 6
var coach := {}
const STATES := ["Стойка", "Ответ", "Натиск", "Отход", "Оборона", "Риск"]
const GROUPS := ["Без группы", "Атака", "Защита", "Манёвр", "Резерв"]
var names := STATES.duplicate()
var start_state := 1
var current_state := 1
var muted := 0

const MAX_COMBOS := 12
const MAX_STEPS := 10
# References on cards are one-based. Zero keeps a normal single action.
var combos: Array[Dictionary] = []


static func sequence(title: String, moves: Array) -> Dictionary:
	return {"title": title, "moves": moves.duplicate(), "block": true, "miss": true, "reserve": 20}


func put_combo(id: int, plan: Dictionary) -> void:
	combos[id - 1] = plan.duplicate(true)
	for row in slots:
		if row.combo == id:
			if plan.is_empty():
				row.combo = 0
			else:
				row.action = plan.moves[0]


func assign_combo(index: int, id: int) -> void:
	slots[index].combo = id
	if id:
		slots[index].action = combos[id - 1].moves[0]


func restore_combos(raw: Variant) -> bool:
	if not raw is Array or raw.size() > MAX_COMBOS:
		return false
	for i in raw.size():
		var item: Variant = raw[i]
		if not item is Dictionary:
			return false
		if item.is_empty():
			continue
		if (
			not item.get("title") is String
			or item.title.strip_edges().is_empty()
			or item.title.length() > 20
			or "\n" in item.title
			or "\r" in item.title
		):
			return false
		if not item.get("moves") is Array or item.moves.size() < 2 or item.moves.size() > MAX_STEPS:
			return false
		if (
			not item.get("miss") is bool
			or not item.get("block") is bool
			or not valid_index(item.get("reserve"), 101)
		):
			return false
		var moves := []
		for action in item.moves:
			if not valid_index(action, ACTIONS.size()):
				return false
			moves.append(int(action))
		combos[i] = sequence(item.title.strip_edges(), moves)
		combos[i].block = item.block
		combos[i].miss = item.miss
		combos[i].reserve = int(item.reserve)
	return true


func available(slot: Dictionary) -> bool:
	return slot.enabled and not (muted & (1 << slot.group))


func live(slot: Dictionary) -> bool:
	return available(slot) and (slot.state == 0 or slot.state == current_state)


func state_label(index: int) -> String:
	return "%d · %s" % [index, names[index - 1]]


func route(slot: Dictionary) -> String:
	var scope := state_label(slot.state) if slot.state else "Любое"
	var target := state_label(slot.next_state) if slot.next_state else "Без смены"
	return "%s → %s   ·   %s" % [scope, target, GROUPS[slot.group]]


func missing_state() -> int:
	var used := [start_state]
	for row in slots:
		if available(row):
			if row.state == 0:
				return 0
			if row.next_state and row.next_state not in used:
				used.append(row.next_state)
	for id in used:
		if not slots.any(func(row): return available(row) and row.state == id):
			return id
	return 0


const FILE := "user://deadweight_chips_v1.json"

var style := Style.new()
var slots: Array = []


static func rule(
	sensor: Sensor,
	action: Action,
	priority: int,
	enabled := true,
	link := Link.SINGLE,
	secondary := Sensor.ALWAYS,
	threshold := 40,
	cooldown := 0
) -> Dictionary:
	return {
		"combo": 0,
		"state": 0,
		"next_state": 0,
		"group": 0,
		"sensor": sensor,
		"action": action,
		"priority": priority,
		"enabled": enabled,
		"link": link,
		"secondary": secondary,
		"threshold": threshold,
		"threshold2": mini(threshold, threshold_max(secondary)),
		"above": false,
		"above2": false,
		"energy": 0,
		"cooldown": cooldown,
		"poll_ms": DEFAULT_MS
	}


const DRIVE_HEAT := [&"ArmL", &"ArmR", &"ForeL", &"ForeR"]
const LOADS := [Sensor.ARM_LOAD_L, Sensor.ARM_LOAD_R, Sensor.LEG_LOAD_L, Sensor.LEG_LOAD_R]


static func threshold_max(sensor: int) -> int:
	if sensor == Sensor.DISTANCE:
		return 500
	return 400 if sensor in LOADS else 100


static func local_meter(sensor: int) -> bool:
	return sensor >= Sensor.SHOULDER_L and sensor <= Sensor.SAFETY_CHARGE


static func leg_heat(bot: Rig, side: String) -> float:
	var heat := bot.thermal.heat
	return maxf(heat["Thigh" + side], maxf(heat["Shin" + side], heat["Foot" + side]))


# Only the fighter running this chip can supply these readings.
static func local_value(sensor: int, bot: Rig) -> float:
	if sensor in LOADS:
		var right := int(sensor in [Sensor.ARM_LOAD_R, Sensor.LEG_LOAD_R])
		if sensor in [Sensor.ARM_LOAD_L, Sensor.ARM_LOAD_R]:
			return bot.kit.shoulder_load(right) * 100.
		return bot.kit.leg_load(right) * 100.
	if sensor == Sensor.SAFETY_CHARGE:
		return 100. * bot.energy.reserve / Rig.DriveEnergy.CAPACITY
	if sensor in [Sensor.LEG_HEAT_L, Sensor.LEG_HEAT_R]:
		return leg_heat(bot, "L" if sensor == Sensor.LEG_HEAT_L else "R")
	return bot.thermal.heat[DRIVE_HEAT[sensor - Sensor.SHOULDER_L]]


static func triple_ready(bot: Rig) -> bool:
	if not bot.upright() or bot.attacking or bot.yielding or bot.motion.active or bot.evading or bot.running:
		return false
	if not bot.working(&"ArmL") or not bot.working(&"ArmR"):
		return false
	for part in DRIVE_HEAT:
		if bot.thermal.heat[part] >= 65.:
			return false
	return bot.stamina >= 2. * bot.attack_cost(bot.lead_hand) + bot.attack_cost(Rig.Stance.other(bot.lead_hand))


static func numeric(sensor: int) -> bool:
	return local_meter(sensor) or HISTORY.has(sensor) or sensor in PERCENT or sensor == Sensor.DISTANCE


static func condition_name(sensor: int, threshold: int, above := false) -> String:
	if not numeric(sensor):
		return SENSORS[sensor]
	return (
		"%s %s %d%s"
		% [
			SENSORS[sensor],
			"≥" if above else "<",
			threshold,
			" см" if sensor == Sensor.DISTANCE else "%"
		]
	)


static func describe(slot: Dictionary) -> String:
	var title := condition_name(slot.sensor, slot.threshold, slot.above)
	if slot.link != Link.SINGLE:
		title += (
			" %s %s"
			% [
				LINKS[slot.link],
				condition_name(slot.secondary, slot.threshold2, slot.above2).to_lower()
			]
		)
	if slot.energy > 0:
		title = "(%s) И запас ≥ %d%%" % [title, slot.energy]
	return title


func _init(preset := 0) -> void:
	for i in MAX_COMBOS:
		combos.append({})
	match preset:
		1:
			slots = [
				rule(Sensor.RETURNING, Action.HEAD, 95),
				rule(Sensor.FAR, Action.SUPERMAN, 68, true, Link.SINGLE, Sensor.ALWAYS, 40, 47),
				rule(Sensor.ATTACK, Action.BLOCK, 72, true, Link.SINGLE, Sensor.ALWAYS, 40, 22),
				rule(Sensor.NEAR, Action.BODY, 55),
				rule(Sensor.FAR, Action.RUSH, 65, true, Link.SINGLE, Sensor.ALWAYS, 40, 42),
				rule(Sensor.ALWAYS, Action.KICK, 87, true, Link.SINGLE, Sensor.ALWAYS, 40, 40)
			]
		2:
			slots = [
				rule(Sensor.ATTACK, Action.BLOCK, 98),
				rule(Sensor.ALWAYS, Action.COUNTER, 96, true, Link.SINGLE, Sensor.ALWAYS, 40, 25),
				rule(Sensor.CHARGING, Action.KNEE, 100, true, Link.SINGLE, Sensor.ALWAYS, 40, 43),
				rule(Sensor.CHARGING, Action.CUT, 99, true, Link.SINGLE, Sensor.ALWAYS, 40, 32),
				rule(Sensor.NEAR, Action.JAB, 25, true, Link.SINGLE, Sensor.ALWAYS, 40, 10),
				rule(Sensor.LOW, Action.COVER_LOW, 100, true, Link.SINGLE, Sensor.ALWAYS, 40, 31)
			]
		3:
			slots = [
				rule(Sensor.INSIDE, Action.HEADBUTT, 86, true, Link.SINGLE, Sensor.ALWAYS, 40, 42),
				rule(Sensor.NEAR, Action.LARIAT, 78, true, Link.SINGLE, Sensor.ALWAYS, 40, 36),
				rule(Sensor.HIGH, Action.COVER_HIGH, 89),
				rule(Sensor.NEAR, Action.BODY, 70),
				rule(Sensor.FAR, Action.RAM, 60, true, Link.SINGLE, Sensor.ALWAYS, 40, 50),
				rule(Sensor.LOW, Action.COVER_LOW, 89, true, Link.SINGLE, Sensor.ALWAYS, 40, 18)
			]
		4:
			slots = [
				rule(Sensor.INSIDE, Action.RETREAT, 68, true, Link.SINGLE, Sensor.ALWAYS, 40, 23),
				rule(Sensor.ALWAYS, Action.COUNTER, 90, true, Link.SINGLE, Sensor.ALWAYS, 40, 22),
				rule(Sensor.FAR, Action.DASH, 54, true, Link.SINGLE, Sensor.ALWAYS, 40, 44),
				rule(Sensor.ATTACK, Action.BOUNCE, 95, true, Link.SINGLE, Sensor.ALWAYS, 40, 30),
				rule(Sensor.NEAR, Action.ADAPT, 40),
				rule(Sensor.CHARGING, Action.CUT, 96, true, Link.ANY, Sensor.ROPES, 40, 26)
			]
		5:
			slots = [
				rule(Sensor.ATTACK, Action.BLOCK, 90),
				rule(Sensor.FAR, Action.FLYING_KICK, 78, true, Link.SINGLE, Sensor.ALWAYS, 40, 49),
				rule(Sensor.ALWAYS, Action.LOW_KICK, 72, true, Link.SINGLE, Sensor.ALWAYS, 40, 31),
				rule(Sensor.NEAR, Action.LEGS, 70, true, Link.SINGLE, Sensor.ALWAYS, 40, 24),
				rule(Sensor.ALWAYS, Action.KICK, 74, true, Link.SINGLE, Sensor.ALWAYS, 40, 45),
				rule(Sensor.LOW, Action.COVER_LOW, 95, true, Link.SINGLE, Sensor.ALWAYS, 40, 18)
			]
		_:
			slots = [
				rule(Sensor.ATTACK, Action.BLOCK, 90),
				rule(Sensor.TIRED, Action.REST, 80),
				rule(Sensor.GUARD, Action.LEGS, 70),
				rule(Sensor.HEAD, Action.HEAD, 60),
				rule(Sensor.NEAR, Action.ADAPT, 35),
				rule(Sensor.FAR, Action.CLOSE, 20, false)
			]
	# Optional examples for reactions and chains. They have no effect until enabled.
	slots.append_array(
		[
			rule(Sensor.HIGH, Action.SLIP, 98, false, Link.UNLESS, Sensor.TIRED, 30, 16),
			rule(Sensor.LOW, Action.COVER_LOW, 92, false),
			rule(Sensor.ROPES, Action.LEFT, 85, false, Link.UNLESS, Sensor.ATTACK, 40, 20),
			rule(Sensor.HIGH_GUARD, Action.RIBS, 81, false),
			rule(Sensor.LOW_GUARD, Action.OVERHAND, 82, false),
			rule(Sensor.MY_HEAD, Action.COVER_HIGH, 88, false, Link.ALL, Sensor.ATTACK, 30),
			rule(Sensor.LANDED, Action.CROSS, 73, false, Link.UNLESS, Sensor.TIRED, 35, 18),
			rule(Sensor.BLOCKED, Action.CHECK_HOOK, 81, false, Link.ALL, Sensor.NEAR, 40, 23),
			rule(Sensor.MISSED, Action.RIGHT, 72, false, Link.SINGLE, Sensor.ALWAYS, 40, 25),
			rule(Sensor.INSIDE, Action.HOOK, 62, false, Link.UNLESS, Sensor.GUARD),
			rule(Sensor.RETURNING, Action.UPPERCUT, 79, false, Link.ALL, Sensor.NEAR),
			rule(Sensor.FOE_TIRED, Action.JAB, 52, false, Link.ANY, Sensor.CORNERED, 25)
		]
	)
	# A counter fighter needs a short option when the jab runs out of room.
	if preset == 2:
		slots[6] = rule(Sensor.DISTANCE, Action.RIBS, 52, true, Link.SINGLE, Sensor.ALWAYS, 100, 20)
		slots[6].energy = 35
	while slots.size() < SIZE:
		slots.append(rule(Sensor.NEAR, Action.ADAPT, 50, false))


func data() -> Dictionary:
	var result := {"rules": slots.duplicate(true), "style": style.values.duplicate()}
	if not coach.is_empty():
		result.coach = coach.duplicate(true)
	if combos.any(func(plan): return not plan.is_empty()):
		result.combos = combos.duplicate(true)
	result.stance = stance.data()
	result.states = names.duplicate()
	result.start_state = start_state
	result.muted = muted
	return result


# This optional editor metadata never supplies executable rules.
static func read_coach(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not valid_index(raw.get("kind"), 8):
		return {}
	if (
		not raw.get("tuning") is Array
		or raw.tuning.size() != 4
		or not raw.get("rows") is Array
		or raw.rows.size() != COACH_ROWS
	):
		return {}
	var tuning := []
	for value in raw.tuning:
		if not valid_index(value, 5):
			return {}
		tuning.append(int(value))
	var indices := []
	for value in raw.rows:
		if value != -1 and (not valid_index(value, SIZE) or int(value) in indices):
			return {}
		indices.append(int(value))
	return {"kind": int(raw.kind), "tuning": tuning, "rows": indices}


func move_rule(from: int, to: int) -> void:
	var moving: Dictionary = slots.pop_at(from)
	slots.insert(to, moving)
	if coach.is_empty():
		return
	for role in COACH_ROWS:
		var index: int = coach.rows[role]
		if index == from:
			coach.rows[role] = to
		elif index > from and index <= to:
			coach.rows[role] -= 1
		elif index < from and index >= to:
			coach.rows[role] += 1


static func from_data(raw: Variant) -> ChipProgram:
	if not raw is Dictionary or not raw.get("rules") is Array or raw.rules.size() != SIZE:
		return null
	var chip := decode(raw.rules, raw.get("combos", []))
	if not chip or not chip.style.restore(raw.get("style")):
		return null
	if raw.has("stance") and not chip.stance.restore(raw.stance, HAND_MOVES):
		return null
	var labels: Variant = raw.get("states", STATES)
	if (
		not labels is Array
		or labels.size() != STATES.size()
		or not valid_index(raw.get("muted", 0), 1 << GROUPS.size())
		or not valid_index(raw.get("start_state", 1), STATES.size() + 1)
	):
		return null
	for i in labels.size():
		if (
			not labels[i] is String
			or labels[i].strip_edges().is_empty()
			or labels[i].length() > 14
			or "\n" in labels[i]
		):
			return null
		chip.names[i] = labels[i].strip_edges()
	chip.start_state = maxi(1, int(raw.get("start_state", 1)))
	chip.current_state = chip.start_state
	chip.muted = int(raw.get("muted", 0)) & ~1
	chip.coach = read_coach(raw.get("coach"))
	return chip


func copy() -> ChipProgram:
	var other := new()
	other.slots = slots.duplicate(true)
	other.style.values = style.values.duplicate()
	other.stance = stance.copy()
	other.coach = coach.duplicate(true)
	other.names = names.duplicate()
	other.start_state = start_state
	other.current_state = start_state
	other.muted = muted
	other.combos = combos.duplicate(true)
	return other


func title() -> String:
	if style.cost() > 0:
		return "Своя схема"
	for i in PRESETS.size():
		if slots == new(i).slots:
			return PRESETS[i]
	return "Своя схема"


func active_count() -> int:
	var total := 0
	for slot in slots:
		total += int(slot.enabled)
	return total


# The fastest subscriber pays for the shared sensor. Break ties by row.
func sensor_cost(sensor: int, index: int) -> int:
	var period: int = slots[index].poll_ms
	for i in slots.size():
		var other: Dictionary = slots[i]
		if (
			not available(other)
			or (other.state and other.state != slots[index].state)
			or other.poll_ms > period
			or (other.poll_ms == period and i >= index)
		):
			continue
		if other.sensor == sensor or (other.link != Link.SINGLE and other.secondary == sensor):
			return 1
	return SENSOR_MHZ[sensor]


# Work per sample, expressed at the reference rate of ten checks a second.
func sample_cost(index: int, matched := true) -> int:
	var slot: Dictionary = slots[index]
	var sensors := sensor_cost(slot.sensor, index)
	if slot.link != Link.SINGLE:
		sensors += (sensor_cost(slot.secondary, index) if slot.sensor != slot.secondary else 1) + 1
	var duty := 1. - .4 * minf(slot.cooldown / 30., 1.)
	var action := float(ACTION_MHZ[slot.action]) * duty if matched else 0.
	if matched and slot.combo:
		# Cost of dispatching and monitoring subsequent moves.
		var moves: Array = combos[slot.combo - 1].moves
		for i in range(1, moves.size()):
			action += 1. + ACTION_MHZ[moves[i]] * .15
	return ceili((sensors + action) * B.RULE_COST_SCALE)


func cost(index: int) -> float:
	return float(sample_cost(index) * DEFAULT_MS) / slots[index].poll_ms


func load_mhz(rack: Rack = null) -> int:
	var totals := PackedFloat64Array()
	totals.resize(STATES.size() + 1)
	for i in slots.size():
		if available(slots[i]):
			totals[slots[i].state] += cost(i)
	var total := float(style.cost()) + totals[0]
	totals[0] = 0.
	total += Array(totals).max()
	return rack.chip_cost(total) + rack.cost() if rack else ceili(total - .000001)


func delay(clock := B.CPU_CLOCK_MHZ, rack: Rack = null) -> float:
	return minf(B.CPU_MAX_DELAY, maxi(0, load_mhz(rack) - clock) * B.THROTTLE_PER_MHZ)


static func at_ropes(bot: Rig) -> bool:
	var pos := bot.pelvis.global_position
	return absf(pos.x) > B.RING_HALF_SIZE.x - .38 or absf(pos.z) > B.RING_HALF_SIZE.y - .38


func matches(sensor: Sensor, bot: Rig, foe: Rig, distance: float, threshold := 40) -> bool:
	if local_meter(sensor):
		return local_value(sensor, bot) < threshold
	if sensor == Sensor.TRIPLE_READY:
		return triple_ready(bot)
	if sensor == Sensor.RECHARGED:
		return bot.stamina >= style.resume_at(B.RESUME_STAMINA)
	if sensor in ESTIMATES and not readout.initialized:
		readout.observe(bot, foe, distance, 0.)
	if HISTORY.has(sensor):
		var value := memory.frequency(HISTORY[sensor])
		return value >= 0 and value < threshold
	match sensor:
		Sensor.ALWAYS:
			return true
		Sensor.NEAR:
			return distance <= B.ATTACK_DISTANCE
		Sensor.CHARGING:
			return foe.running
		Sensor.INSIDE:
			return distance < .99
		Sensor.FAR:
			return distance > B.ATTACK_DISTANCE
		Sensor.ATTACK, Sensor.HIGH, Sensor.LOW:
			if not foe.attacking or foe.release_time >= 0 or distance >= B.CHIP_THREAT_RANGE:
				return false
			return sensor == Sensor.ATTACK or foe.high_target == (sensor == Sensor.HIGH)
		Sensor.GUARD, Sensor.HIGH_GUARD, Sensor.LOW_GUARD:
			return (
				foe.guarding
				and (sensor == Sensor.GUARD or foe.high_guard == (sensor == Sensor.HIGH_GUARD))
			)
		Sensor.RETURNING:
			return foe.counter_window > 0. or (foe.attacking and foe.release_time >= 0)
		Sensor.TIRED:
			return bot.stamina < threshold
		Sensor.FOE_TIRED:
			return readout.energy < threshold
		Sensor.HEAD:
			return readout.integrity.Head < threshold
		Sensor.TORSO:
			return readout.integrity.Torso < threshold
		Sensor.FOE_ARM:
			return mini(readout.integrity.ArmL, readout.integrity.ArmR) < threshold
		Sensor.FOE_LEG:
			return mini(readout.integrity.LegL, readout.integrity.LegR) < threshold
		Sensor.MY_HEAD, Sensor.MY_TORSO:
			var zone := &"Head" if sensor == Sensor.MY_HEAD else &"Torso"
			return bot.hp[zone] * 100 < bot.capacity[zone] * threshold
		Sensor.ARM, Sensor.LEG:
			var limb := "Arm" if sensor == Sensor.ARM else "Leg"
			for side in ["L", "R"]:
				var key := StringName(limb + side)
				if bot.hp[key] * 100 < bot.capacity[key] * threshold:
					return true
			return false
		Sensor.DISTANCE:
			return distance < threshold / 100.
		Sensor.HEAT:
			return bot.cpu_heat < threshold
		Sensor.FOE_HEAT:
			return readout.heat < threshold
		Sensor.FAULT:
			return not bot.faults.is_empty()
		Sensor.FOE_FAULT:
			return readout.fault
		Sensor.ROPES:
			return at_ropes(bot)
		Sensor.CORNERED:
			return at_ropes(foe)
		Sensor.LANDED:
			return bot.outcome == Rig.Outcome.LANDED
		Sensor.BLOCKED:
			return bot.outcome == Rig.Outcome.BLOCKED
		Sensor.MISSED:
			return bot.outcome == Rig.Outcome.MISSED
	return false


func memory_report() -> String:
	var info := PackedStringArray()
	for sensor in HISTORY:
		var value := memory.frequency(HISTORY[sensor])
		info.append(SENSORS[sensor] + "   " + ("… " if value < 0 else "%d%%" % roundi(value)))
	return "\n".join(info)


func evaluate(sensor: Sensor, bot: Rig, foe: Rig, distance: float, limit: int, above: bool) -> int:
	if HISTORY.has(sensor):
		var value := memory.frequency(HISTORY[sensor])
		if value < 0:
			return -1
		return int(value >= limit if above else value < limit)
	return int(matches(sensor, bot, foe, distance, limit) != (above and numeric(sensor)))


func triggered(
	slot: Dictionary, bot: Rig, foe: Rig, distance: float, receipt: Variant = null
) -> bool:
	if bot.stamina < slot.energy:
		return false
	var first := evaluate(slot.sensor, bot, foe, distance, slot.threshold, slot.above)
	if receipt != null:
		receipt.first = first
	if slot.link == Link.SINGLE:
		return first == 1
	var second := evaluate(slot.secondary, bot, foe, distance, slot.threshold2, slot.above2)
	if receipt != null:
		receipt.second = second
	if slot.link == Link.ANY:
		return first == 1 or second == 1
	return first == 1 and second == int(slot.link == Link.ALL)


func choose(
	bot: Rig, foe: Rig, distance: float, can_strike: bool, timers: Array = [], samples: Array = []
) -> int:
	var picked := -1
	var best := -1
	for i in slots.size():
		var slot: Dictionary = slots[i]
		if not live(slot) or slot.priority <= best or (not timers.is_empty() and timers[i] > 0.):
			continue
		# Timed sensor readings do not bypass the live safety checks below.
		if samples.is_empty():
			if not triggered(slot, bot, foe, distance):
				continue
		elif not samples[i] or bot.stamina < slot.energy:
			continue
		if not can_execute(slot.action, bot, foe, distance, can_strike):
			continue
		best = slot.priority
		picked = i
	return picked


# Shared eligibility gate for a single rule and every continuation of a series.
func can_execute(action: int, bot: Rig, foe: Rig, distance: float, can_strike: bool) -> bool:
	return blocked_by(action, bot, foe, distance, can_strike).is_empty()


func blocked_by(action: int, bot: Rig, foe: Rig, distance: float, can_strike: bool) -> String:
	if action in BURSTS:
		if not bot.motion.available(bot):
			return "Рывок пока недоступен. Проверьте опору, стамину и паузу привода."
		match action:
			Action.DASH:
				if (
					not can_strike
					or distance < 1.38
					or distance > 2.08
					or not Rig.Motion.space(bot, Vector2.RIGHT)
				):
					return "Для рывка нужны готовность к атаке, 138–208 см до цели и место впереди."
			Action.BOUNCE:
				if distance > 1.32 or not Rig.Motion.space(bot, Vector2.LEFT):
					return "Для отскока нужно место за спиной и не более 132 см до цели."
			Action.CUT:
				if (
					distance > 1.66
					or not (
						Rig.Motion.space(bot, Vector2(-.2, 1.).normalized())
						or Rig.Motion.space(bot, Vector2(-.2, -1.).normalized())
					)
				):
					return "Для ухода нужно место сбоку и не более 166 см до цели."
	if action in ATTACKS:
		if not can_strike:
			return "Атака ещё не готова."
		if (
			action not in LEGS
			and action != Action.HEADBUTT
			and not (bot.working(&"ArmL") or bot.working(&"ArmR"))
		):
			return "Обе руки недоступны."
		if REACH.has(action):
			var gap: Vector2 = REACH[action]
			if distance < gap.x or distance > gap.y:
				return "Дистанция вне диапазона %.0f–%.0f см." % [gap.x * 100, gap.y * 100]
			if action == Action.CHECK_HOOK and not bot.mobile():
				return "Для чек-хука нужны две рабочие ноги."
			if action in LEGS and not bot.can_kick():
				return "Нет устойчивой опоры для удара ногой."
			if (
				action in JUMPS
				and (
					not bot.motion.available(bot, true) or not Rig.Motion.space(bot, Vector2.RIGHT)
				)
			):
				return "Для прыжка нужны свободное место и готовность привода."
			if action == Action.LOW_KICK and bot.stamina < bot.kick_cost() + B.OVERHEAT:
				return "Не хватает стамины на лоу-кик с запасом от перегрева."
		elif action == Action.KICK:
			if distance < B.KICK_MIN or distance > B.KICK_RANGE:
				return (
					"Для удара ногой нужно %.0f–%.0f см." % [B.KICK_MIN * 100, B.KICK_RANGE * 100]
				)
			if bot.stamina < bot.kick_cost() + B.OVERHEAT:
				return (
					"На удар ногой с запасом нужно %.1f%% стамины." % (bot.kick_cost() + B.OVERHEAT)
				)
			if not bot.can_kick():
				return "Для удара ногой нужны две рабочие ноги и опора на заднюю стопу."
		elif action in RUNS:
			if not bot.mobile() or distance < B.RUN_START or distance > B.RUN_RANGE:
				return (
					"Для сближения нужны рабочие ноги и дистанция %.0f–%.0f см."
					% [B.RUN_START * 100, B.RUN_RANGE * 100]
				)
			if action == Action.RAM and not bot.working(&"ArmR"):
				return "Для тарана нужно рабочее правое плечо."
			var cost := B.HEAD_COST
			if action == Action.RUSH:
				cost = minf(
					bot.attack_cost("R") if bot.working(&"ArmR") else INF,
					bot.attack_cost("L") if bot.working(&"ArmL") else INF
				)
			if bot.stamina < cost + B.RUN_COST + B.OVERHEAT:
				return "Не хватает стамины на сближение и удар с запасом от перегрева."
		elif action == Action.HEADBUTT:
			if (
				not bot.mobile()
				or distance > B.HEAD_RANGE
				or distance < .55
				or bot.stamina < B.HEAD_COST + B.OVERHEAT
			):
				return "Для удара головой нужны рабочие ноги, близкая цель и запас стамины."
		elif distance > B.ATTACK_DISTANCE or distance < B.RETREAT_DISTANCE:
			return (
				"Нужна дистанция %.0f–%.0f см."
				% [B.RETREAT_DISTANCE * 100, B.ATTACK_DISTANCE * 100]
			)
		if action == Action.HEADBUTT and bot.hp.Head < bot.capacity.Head * B.MIN_HEAD_RATIO:
			return "Повреждена голова. Удар головой заблокирован."
		if action == Action.RETREAT and (distance > B.WITHDRAW_RANGE or at_ropes(bot)):
			return "Недостаточно места для прямого на отходе или цель далеко."
		if action == Action.COUNTER:
			if not matches(Sensor.RETURNING, bot, foe, distance):
				return "Окно контратаки закрыто. Дождитесь возврата руки врага."
			return bot.counter_obstacle(foe, distance)
		if action in [Action.JAB, Action.CROSS]:
			var side := bot.lead_hand if action == Action.JAB else Stance.other(bot.lead_hand)
			if not bot.working("Arm" + side):
				return "Правая рука недоступна." if side == "R" else "Левая рука недоступна."
			if bot.stamina < bot.attack_cost(side):
				return "На удар нужно %.1f%% стамины." % bot.attack_cost(side)
	match action:
		Action.BLOCK, Action.COVER_HIGH, Action.COVER_LOW:
			if not bot.can_guard():
				return "Робот не может закрыться. Проверь перегрев, равновесие и приводы рук."
			if distance > B.CHIP_THREAT_RANGE:
				return "Блок доступен с дистанции до %.0f см." % (B.CHIP_THREAT_RANGE * 100)
		Action.SLIP:
			if (
				not bot.can_evade()
				or not matches(Sensor.ATTACK, bot, foe, distance)
				or foe.extension > .64
				or is_zero_approx(bot.slip_side(foe))
			):
				return "Уклоняйтесь в начале замаха. Для ухода от прямого в корпус или толчка стопой нужно место для шага и опора."
		Action.LEFT, Action.RIGHT:
			if distance > B.CHIP_BACKSTEP_RANGE:
				return "Слишком далеко для обхода."
		Action.BACK:
			if distance >= B.CHIP_BACKSTEP_RANGE:
				return "Слишком далеко для шага назад."
		Action.CLOSE:
			if distance <= B.ATTACK_DISTANCE:
				return "Цель уже в зоне удара."
		Action.REST:
			if bot.stamina >= style.resume_at(B.RESUME_STAMINA):
				return "Стамина уже восстановилась до порога стиля."
	return ""


static func valid_index(value: Variant, size: int) -> bool:
	return (
		(value is float or value is int) and value >= 0 and value < size and value == floor(value)
	)


static func decode(rows: Variant, book: Variant = []) -> ChipProgram:
	if not rows is Array or rows.size() not in [PAGE_SIZE, SIZE]:
		return null
	var program := new()
	if not program.restore_combos(book):
		return null
	for i in rows.size():
		var row: Variant = rows[i]
		if not row is Dictionary or not row.get("enabled") is bool:
			return null
		if (
			not valid_index(row.get("sensor"), SENSORS.size())
			or not valid_index(row.get("action"), ACTIONS.size())
		):
			return null
		if not valid_index(row.get("priority"), 101) or row.priority < 1:
			return null
		if (
			not valid_index(row.get("link", 0), LINKS.size())
			or not valid_index(row.get("secondary", 0), SENSORS.size())
			or not valid_index(
				row.get("threshold", 40), threshold_max(int(row.sensor)) + 1
			)
			or row.get("threshold", 40) < 1
			or not valid_index(
				row.get("threshold2", 40), threshold_max(int(row.get("secondary", 0))) + 1
			)
			or row.get("threshold2", 40) < 1
			or not row.get("above", false) is bool
			or not row.get("above2", false) is bool
			or not valid_index(row.get("energy", 0), 101)
			or not valid_index(row.get("cooldown", 0), 101)
			or not valid_index(row.get("poll_ms", DEFAULT_MS), 1001)
			or int(row.get("poll_ms", DEFAULT_MS)) not in PERIODS
		):
			return null
		program.slots[i] = rule(
			int(row.sensor),
			int(row.action),
			int(row.priority),
			row.enabled,
			int(row.get("link", 0)),
			int(row.get("secondary", 0)),
			int(row.get("threshold", 40)),
			int(row.get("cooldown", 0))
		)
		var slot: Dictionary = program.slots[i]
		if not valid_index(row.get("combo", 0), MAX_COMBOS + 1):
			return null
		slot.combo = int(row.get("combo", 0))
		if slot.combo:
			var plan := program.combos[slot.combo - 1]
			if plan.is_empty() or plan.moves[0] != slot.action:
				return null
		for key in ["state", "next_state", "group"]:
			if not valid_index(
				row.get(key, 0), GROUPS.size() if key == "group" else STATES.size() + 1
			):
				return null
			slot[key] = int(row.get(key, 0))
		slot.poll_ms = int(row.get("poll_ms", DEFAULT_MS))
		slot.energy = int(row.get("energy", 0))
		slot.above = row.get("above", false)
		slot.above2 = row.get("above2", false)
		slot.threshold2 = int(row.get("threshold2", slot.threshold2))
		# The old arm warning had a fixed 50% threshold.
		if not row.has("threshold2"):
			if slot.sensor == Sensor.ARM:
				slot.threshold = 50
			if slot.secondary == Sensor.ARM:
				slot.threshold2 = 50
	return program if program.active_count() >= MIN_ACTIVE else null
