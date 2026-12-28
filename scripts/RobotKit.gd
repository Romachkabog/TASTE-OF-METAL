class_name RobotKit
extends RefCounted

# Adjacent even/odd model IDs are industrial and league variants of the same weight.
const B = preload("res://scripts/BalanceConfig.gd")
const PHANTOM_PRESET := [3, 3, 1, 3, 1, 3, 3, 3, 3, 3]
const BARON_PRESET := [4, 4, 2, 4, 2, 4, 4, 4, 4, 4]
const SERIES := ["Цех", "Лига"]
const DRIVES := [&"ArmL", &"ArmR", &"LegL", &"LegR"]
enum { HEAD, CORE, ARM_L, ARM_R, FIST_L, FIST_R, LEG_L, LEG_R, FOOT_L, FOOT_R }
const LABELS := [
	"Голова",
	"Корпус",
	"Левая рука",
	"Правая рука",
	"Левый кулак",
	"Правый кулак",
	"Левая нога",
	"Правая нога",
	"Левая ступня",
	"Правая ступня"
]
const TYPE := [0, 1, 2, 2, 3, 3, 4, 4, 5, 5]
const CLASSES := ["Лёгкий", "Средний", "Тяжёлый"]
const MODELS := [
	["Клёпка", "Игла", "Клепальщик", "Фантом", "Барон", "Гром"],
	["Ферма", "Дельта", "Котёл", "Вектор", "Литейщик", "Титан"],
	["Трос", "Стрела", "Привод", "Ротор", "Пресс", "Атлант"],
	["Шайба", "Стингер", "Кастет", "Комета", "Кувалда", "Метеор"],
	["Рессора", "Спринт", "Шатун", "Марш", "Опора", "Колосс"],
	["Шип", "Скат", "Трак", "Контур", "Якорь", "Бастион"]
]
# Per installed part. Hands share arm integrity, soles share leg integrity.
const KG := [
	[6, 5, 8, 7, 12, 11],
	[35, 32, 44, 41, 57, 54],
	[5, 4, 8, 7, 13, 12],
	[2, 2.5, 4, 4.5, 7, 8],
	[9, 8, 13, 12, 18, 17],
	[4, 3.5, 6, 5.5, 9, 8]
]
const HP := [
	[70, 65, 90, 85, 130, 120],
	[118, 108, 150, 141, 205, 192],
	[34, 31, 49, 46, 80, 74],
	[15, 13, 23, 21, 40, 36],
	[19, 17, 30, 28, 44, 41],
	[9, 8, 14, 13, 23, 21]
]
const CLOCK := [116, 144, B.CPU_CLOCK_MHZ, 128, 88, 116]
const RATE := [1.12, 1.18, 1.0, 1.06, 0.87, 0.92]
const BOOT := [0.90, 0.87, 1.0, 0.98, 1.17, 1.13]
var models: Array
var title := ""
const FINISHES := ["Сталь", "Охра", "Бордовый", "Кобальт"]
const COAT := [Color("#aca29b"), Color("#f39c40"), Color("#ad4340"), Color("#487ca8")]
var finish := 0
var greeting := 0
var celebration := 0


func _init(top_heavy := false) -> void:
	models = [2, 2, 4, 4, 4, 4, 0, 0, 0, 0] if top_heavy else [2, 2, 2, 2, 2, 2, 2, 2, 2, 2]


func copy() -> RobotKit:
	var result := new()
	result.models = models.duplicate()
	result.title = title
	result.finish = finish
	result.greeting = greeting
	result.celebration = celebration
	return result


static func decode(data: Variant) -> RobotKit:
	if not data is Dictionary or not data.get("title") is String:
		return null
	var parts: Variant = data.get("models")
	if not parts is Array or parts.size() != LABELS.size():
		return null
	var kit := new()
	for key in ["greeting", "celebration"]:
		var move: Variant = data.get(key, 0)
		if (
			(move is float or move is int)
			and move >= 0
			and move < preload("res://scripts/ShowMove.gd").COUNT
			and move == floor(move)
		):
			kit.set(key, int(move))
	var paint: Variant = data.get("finish")
	if (paint is int or paint is float) and paint >= 0 and paint < COAT.size() and paint == floor(paint):
		kit.finish = int(paint)
	kit.title = data.title.strip_edges().left(16)
	for i in parts.size():
		var id: Variant = parts[i]
		if (
			not (id is int or id is float)
			or id != floor(id)
			or id < 0
			or id >= MODELS[TYPE[i]].size()
		):
			return null
		kit.models[i] = int(id)
	return kit


func data() -> Dictionary:
	return {
		"finish": finish,
		"greeting": greeting,
		"celebration": celebration,
		"title": title,
		"models": models.duplicate()
	}


func kg(slot: int) -> float:
	return KG[TYPE[slot]][models[slot]]


func hp(slot: int) -> int:
	return HP[TYPE[slot]][models[slot]]


func label(slot: int) -> String:
	return MODELS[TYPE[slot]][models[slot]]


func clock() -> int:
	return CLOCK[models[HEAD]]


func series(slot: int) -> int:
	return models[slot] % 2


func weight_class(slot: int) -> int:
	return int(models[slot]) / 2


static func drive_slot(zone: StringName) -> int:
	match zone:
		&"ArmL":
			return ARM_L
		&"ArmR":
			return ARM_R
		&"LegL":
			return LEG_L
		&"LegR":
			return LEG_R
	return -1


static func zone_for(slot: int) -> StringName:
	if slot < ARM_L:
		return &"Head" if slot == HEAD else &"Torso"
	return DRIVES[(2 if slot >= LEG_L else 0) + slot % 2]


func heat_gain(worn: float, eco := false) -> float:
	var percent: int = B.HEAT_PERCENT[2 * series(HEAD) + series(CORE)]
	return (B.CPU_PER_DOWN + B.CPU_HEAD_WEAR * worn) * percent * .01 * (.75 if eco else 1.)


func failure_risk(zone: StringName, worn: float, fuse := false) -> float:
	var drive := drive_slot(zone)
	if drive < 0:
		return 0.
	var percent: int = B.FAILURE_PERCENT[2 * series(drive) + series(drive + 2)]
	var risk := (
		B.ARM_FAILURE + B.ARM_WEAR_RISK * worn * worn
		if drive < LEG_L
		else B.LEG_FAILURE + B.LEG_WEAR_RISK * worn * worn
	)
	return risk * percent * .01 * (.5 if fuse else 1.)


func total(health := false) -> float:
	var amount := 0.0
	for slot in models.size():
		amount += hp(slot) if health else kg(slot)
	return amount


func capacity() -> Dictionary:
	return {
		&"Head": hp(HEAD),
		&"Torso": hp(CORE),
		&"ArmL": hp(ARM_L) + hp(FIST_L),
		&"ArmR": hp(ARM_R) + hp(FIST_R),
		&"LegL": hp(LEG_L) + hp(FOOT_L),
		&"LegR": hp(LEG_R) + hp(FOOT_R)
	}


func speed(slot: int) -> float:
	return RATE[models[slot]]


func boot(right: int) -> float:
	return BOOT[models[FOOT_L + right]]


func fist_width(right: int) -> float:
	return 0.131 + 0.009 * kg(FIST_L + right)


# Grom moves 10 cm of its height below the belt. The core sets both leg
# lengths, even with unmatched armour, so the two soles share a floor.
const GROM_LIFT := .10
const HEAD_RISE := .838
const HEAVY_CORE := Vector3(1.23, 1.26, 1.14)


# Runtime-only additions in metres. Not part of garage saves or loadouts.
var frame_rise := Vector2.ZERO


func hip_lift() -> float:
	return frame_rise.x + (GROM_LIFT if models[CORE] == 5 else 0.)


func leg_segment() -> float:
	return B.SEGMENT + hip_lift() * .5


func core_scale() -> Vector3:
	var size := base_core_scale()
	size.y += frame_rise.y / HEAD_RISE
	return size


func base_core_scale() -> Vector3:
	if models[CORE] == 5:
		return Vector3(HEAVY_CORE.x, HEAVY_CORE.y - GROM_LIFT / HEAD_RISE, HEAVY_CORE.z)
	if weight_class(CORE) == 0:
		return Vector3(1., .93, 1.)
	return HEAVY_CORE if weight_class(CORE) == 2 else Vector3.ONE


func head_scale() -> float:
	return 1.17 if weight_class(HEAD) == 2 else 1.


func leg_width(right: int) -> float:
	var slot := LEG_L + right
	return (.107 + kg(slot) * .0045) * (1.13 if weight_class(slot) == 2 else 1.)


func shoulder_span() -> float:
	return (0.295 + (kg(CORE) - 32.0) * 0.002) * core_scale().z


func arm_width(right: int) -> float:
	var slot := ARM_L + right
	return (.098 + .0045 * kg(slot)) * (1.15 if weight_class(slot) == 2 or uses_baron(slot) else 1.)


func chest() -> Vector3:
	var size := core_scale()
	return Vector3((.302 + kg(CORE) * .0016) * size.x, .54 * size.y, 2. * shoulder_span() - .133 * size.z)


# Keep saved chip thresholds and the HUD in percent of the installed pack.
const BATTERY := [70., 100., 160.]
const RECOVERY := [21., 26., 32.]
const CORE_ENERGY := [0., 5.95, 12.]


func battery_capacity() -> float:
	return BATTERY[weight_class(CORE)]


func recovery_percent() -> float:
	return 100. * RECOVERY[weight_class(CORE)] / battery_capacity()


func strike_energy(right: int) -> float:
	# Distal mass costs more to accelerate. The torso also turns with a punch.
	var load := kg(ARM_L + right) + 2. * kg(FIST_L + right)
	return CORE_ENERGY[weight_class(CORE)] + 8.4 + (load - 9.) * 1.15


func strike_cost(right: int) -> float:
	return 100. * strike_energy(right) / battery_capacity()


# Straight-arm reference for the garage and punch controller. Jolt still
# integrates the actual articulated bodies, including changes in elbow angle.
func arm_inertia(arm: float, fist: float) -> float:
	var a := B.UPPER_ARM
	var b := B.LOWER_ARM
	return arm * (.56 * a * a / 3. + .44 * (a * a + a * b + b * b / 3.)) + fist * (a + b) * (a + b)


func shoulder_torque() -> float:
	return [460., B.WAIST_TORQUE, 720.][weight_class(CORE)]


func shoulder_load(right: int) -> float:
	var stock := models[CORE] as int
	var reference := arm_inertia(KG[2][stock], KG[3][stock])
	return arm_inertia(kg(ARM_L + right), kg(FIST_L + right)) / reference


func shoulder_rate(right: int) -> float:
	var load := shoulder_load(right)
	# Spare torque helps, but even an unloaded arm has a speed limit.
	return clampf(1. / sqrt(load), .55, 1.16)


func duration(right: int, lead := 1) -> float:
	var extension: float = (0.157 + kg(FIST_L + right) * 0.009) / speed(ARM_L + right)
	return extension * (0.84 if right == lead else 1.03)


# A stance leg carries the whole machine during single support. Use the
# mass of its original complete build as the reference for that drive.
func leg_load(right: int) -> float:
	var model: int = models[LEG_L + right]
	var rated := 0.
	for kind in TYPE:
		rated += KG[kind][model]
	return total() / rated


func leg_reserve(right: int) -> float:
	return clampf(pow(leg_load(right), -.72), .68, 1.)


func pace() -> float:
	var base := clampf(0.5 * (speed(LEG_L) + speed(LEG_R)) * sqrt(114.0 / total()), .76, 1.18)
	# The stronger leg can share the load between steps. Single support
	# still uses the individual reserve of the planted leg.
	var capacity_ratio := .5 * (1. / leg_load(0) + 1. / leg_load(1))
	return maxf(.69, base * clampf(pow(capacity_ratio, .72), .68, 1.))


func uses_riveter(index: int) -> bool:
	# The two medium parts on the stock Baron wear its matching armour.
	return models[index] == 2 and not uses_baron(index)


func uses_phantom(index: int) -> bool:
	# The roster's Phantom wears a lighter left arm and glove under matching armour.
	return models[index] == 3 or (index in [ARM_L, FIST_L] and models == PHANTOM_PRESET)


func uses_baron(index: int) -> bool:
	return models[index] == 4 or (index in [ARM_L, FIST_L] and models == BARON_PRESET)
