extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
enum { CLASSIC, PEEK, SHELL, SLUGGER }
const NAMES := ["Классика", "Пик-а-бу", "Филадельфийская раковина", "Слаггер"]
const NOTES := [
	"Передняя рука встречает соперника. Задняя готова к кроссу.",
	"Оба кулака у визора, локти ближе к центру. Под руками остаётся место для удара в корпус.",
	"Переднее плечо развёрнуто к цели. Одна рука прикрывает рёбра, другая остаётся у головы.",
	"Широкая низкая стойка. Руки готовы к замаху, но визор открыт."
]
# Shoulder pitch, absolute forearm pitch and inward bearing, in radians.
const FRONT := [
	Vector3(.245, 2.46, -.09),
	Vector3(1.11, 3.21, .55),
	Vector3(.20, 1.93, .74),
	Vector3(.12, 2.03, -.21)
]
const BACK := [
	Vector3(.06, 2.56, -.07),
	Vector3(1.02, 3.18, .52),
	Vector3(1.03, 3.20, .33),
	Vector3(-.25, 1.76, -.28)
]
const TURN := [0., .04, .34, .15]
const DIP := [0., .031, .006, .02]
const LABELS := ["Высота передней руки", "Высота задней руки", "Сведение рук", "Разворот плеч"]
const HANDS := ["Авто", "Ведущая", "Задняя", "Левая", "Правая"]
enum { NORMAL, PRESS, CIRCLE, OUT }
enum { NONE, HIGH, BODY, BAIT, MIX }
const GAITS := ["Баланс", "Прессинг", "Обход", "На отходе"]
const TRICKS := ["Без обмана", "Финт в голову", "Финт в корпус", "Провокация", "Чередовать"]
var gait := NORMAL
var trick := NONE
var kind := CLASSIC
var left := false
var switch_at := 30
var trim := [0, 0, 0, 0]
var hands := {}


func data() -> Dictionary:
	return {
		"gait": gait,
		"trick": trick,
		"kind": kind,
		"left": left,
		"switch_at": switch_at,
		"trim": trim.duplicate(),
		"hands": hands.duplicate()
	}


func copy():
	var result = get_script().new()
	result.gait = gait
	result.trick = trick
	result.kind = kind
	result.left = left
	result.switch_at = switch_at
	result.trim = trim.duplicate()
	result.hands = hands.duplicate()
	return result


static func valid(value: Variant, low: int, high: int) -> bool:
	return (
		(value is int or value is float)
		and value >= low
		and value <= high
		and value == floor(value)
	)


func restore(raw: Variant, moves: Array) -> bool:
	if (
		not raw is Dictionary
		or not valid(raw.get("gait", 0), 0, OUT)
		or not valid(raw.get("trick", 0), 0, MIX)
		or not valid(raw.get("kind"), 0, NAMES.size() - 1)
		or not raw.get("left") is bool
		or not valid(raw.get("switch_at"), 0, 60)
	):
		return false
	if not raw.get("trim") is Array or raw.trim.size() != 4 or not raw.get("hands") is Dictionary:
		return false
	for v in raw.trim:
		if not valid(v, -5, 5):
			return false
	for key in raw.hands:
		if (
			not key is String
			or str(int(key)) != key
			or int(key) not in moves
			or not valid(raw.hands[key], 1, 4)
		):
			return false
	gait = int(raw.get("gait", 0))
	trick = int(raw.get("trick", 0))
	kind = int(raw.kind)
	left = raw.left
	switch_at = int(raw.switch_at)
	for i in 4:
		trim[i] = int(raw.trim[i])
	hands.clear()
	for key in raw.hands:
		hands[key] = int(raw.hands[key])
	return true


func arm(front: bool, span: float, fist: float) -> Vector3:
	var pose: Vector3 = FRONT[kind] if front else BACK[kind]
	var amount: float = trim[0 if front else 1]
	if kind == CLASSIC and not front:
		pose.z -= clampf((fist - .149) * 4.65, 0., .094)
		var bulk := smoothstep(.167, .194, fist)
		pose.z += .07 * bulk
		pose.x += .16 * bulk
		pose.y -= .148 * bulk
	pose.x = clampf(pose.x + .066 * amount, -.38, 1.34)
	pose.y = clampf(pose.y + .048 * amount, 1.55, minf(3.28, pose.x + 2.51))
	# Keep a low elbow outside the chest and leave room for both gloves.
	pose.z = clampf(pose.z + .052 * trim[2], -.43 if pose.x >= 0 else -.34, .74 if front else .59)
	# Keep the wrist beyond the chest and visor. Compensate for the
	# trailing shoulder going back when the torso turns, then limit inward
	# travel using the resulting (not nominal) elbow extension.
	var turn := twist() * (1. if front else -1.)
	var high := smoothstep(.34, .85, pose.x)
	var radius := fist * .72
	var clearance := .218 + radius + high * .022
	if kind == CLASSIC and front and fist <= .1941:
		clearance -= .034 * smoothstep(.0, .08, -pose.z)
	var across := span * sin(turn)
	var needed := maxf(clearance, clearance - across)
	if kind == SLUGGER and pose.z < -.12:
		needed -= .038
	var margin := .025 if kind == SHELL and front else radius + .012
	var room := span * cos(turn) - margin
	pose.z = minf(pose.z, atan2(room, needed))
	var reach := sin(pose.x) * B.UPPER_ARM + sin(pose.y) * B.LOWER_ARM
	if kind == CLASSIC:
		# Outside the ribs the glove can tuck beside the chest instead of reaching forward.
		var outside := reach * sin(minf(0., turn) - pose.z) + .066
		var tucked := smoothstep(.069, .08, outside)
		if fist > .1941:
			tucked = 0.
		needed *= 1. - tucked
	if reach * cos(pose.z) < needed:
		# Two-link IK preserves glove height when the elbow has to open.
		reach = needed / cos(pose.z)
		var down := cos(pose.x) * B.UPPER_ARM + cos(pose.y) * B.LOWER_ARM
		var distance := Vector2(reach, down).length()
		var angle := atan2(reach, down)
		var elbow := acos(
			clampf(
				(
					(distance * distance - B.UPPER_ARM * B.UPPER_ARM - B.LOWER_ARM * B.LOWER_ARM)
					/ (2. * B.UPPER_ARM * B.LOWER_ARM)
				),
				-1.,
				1.
			)
		)
		pose.x = angle - atan2(B.LOWER_ARM * sin(elbow), B.UPPER_ARM + B.LOWER_ARM * cos(elbow))
		pose.y = pose.x + elbow
	pose.z = minf(pose.z, asin(clampf(room / reach, 0., 1.)))
	return pose


func twist() -> float:
	return clampf(TURN[kind] + trim[3] * .043, -.08, .45)


func describe(side := "") -> String:
	var primary := preferred() if side.is_empty() else side
	return (
		NAMES[kind]
		+ (" · левая ведущая" if primary == "L" else " · правая ведущая")
		+ "\n"
		+ GAITS[gait]
		+ " · "
		+ TRICKS[trick]
	)


func preferred() -> String:
	return "L" if left else "R"


static func other(side: String) -> String:
	return "L" if side == "R" else "R"


func hand_for(action: int, lead: String, fallback: String) -> String:
	return [fallback, lead, other(lead), "L", "R"][hands.get(str(action), 0)]
