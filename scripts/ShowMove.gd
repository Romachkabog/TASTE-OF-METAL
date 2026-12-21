extends RefCounted

# Target angles for the same servos that box. The glove never teleports.
enum { RESPECT, THREAT, BOW, SALUTE, WARMUP, TRIUMPH, CHAMPION, ENGINE, CROWD, ENCORE }
const NAMES := [
	"Уважение",
	"Угроза",
	"Поклон",
	"Салют",
	"Разминка",
	"Триумф",
	"Чемпион",
	"Пульс реактора",
	"К трибунам",
	"На бис"
]
const NOTES := [
	"Сводит кулаки перед грудью и кивает сопернику.",
	"Проводит кулаком поперёк шеи, не отводя взгляда.",
	"Опускает руки и кланяется всем корпусом.",
	"Подносит кулак к виску и приветствует трибуны.",
	"По очереди выводит плечи вперёд, разминая приводы.",
	"Раскрывает руки и поднимает оба кулака над головой.",
	"С силой выбрасывает ведущий кулак вверх и замирает.",
	"Дважды подносит кулак к грудной броне.",
	"Широко разводит руки и поворачивается к зрителям.",
	"По очереди вскидывает кулаки и завершает двойным салютом."
]
const COUNT := 5
const INTRO := 2.6
const WIN := 3.2
const REST := Vector3(-.09, 1.11, -.54)
const HIGH := Vector3(2.25, 3.14, -.44)
const OPEN := Vector3(1.36, 1.91, -1.06)
const RACK := Vector3(.55, 2.47, -.19)

var weight := 0.
var chest := 0.
var nod := 0.
var twist := 0.
var sink := 0.
var shift := 0.
var front := REST
var rear := REST
var primary := "R"


static func pulse(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1. - smoothstep(c, d, t))


func stop() -> void:
	weight = 0.
	sink = 0.
	shift = 0.


func sample(bot, id: int, t: float) -> void:
	stop()
	if not bot.upright() or bot.attacking or bot.live or bot.motion.active or bot.yielding:
		return
	var hand: String = bot.lead_hand
	if not bot.working("Arm" + hand):
		hand = "R" if hand == "L" else "L"
	pose(bot.kit, hand, id, t, bot.mobile())


# Both servo targets and the nonphysical menu portrait sample the same curves.
func pose(kit, hand: String, id: int, t: float, mobile: bool) -> void:
	stop()
	primary = hand
	var right := hand == "R"
	weight = pulse(t, .015, .24, .76, .99)
	if weight <= 0.:
		return
	var side := 1. if right else -1.
	var span: float = kit.shoulder_span()
	var load := pulse(t, .06, .22, .29, .48)
	var lift := smoothstep(.27, .58, t)
	front = REST
	rear = REST
	chest = -.055
	nod = 0.
	twist = 0.
	sink = .028 * load
	shift = 0.
	match id:
		RESPECT:
			var meet := smoothstep(.22, .43, t) * (1. - smoothstep(.67, .83, t))
			# Aim both wrists at the centre, accounting for the two glove widths.
			var gap: float = (kit.fist_width(0) + kit.fist_width(1)) * .382
			var angle := asin(clampf((span - gap) / .49, 0., .75))
			front = RACK.lerp(Vector3(.68, 2.39, angle), meet)
			rear = front
			nod = -.32 * pulse(t, .39, .52, .58, .76)
			chest -= meet * .064
		THREAT:
			var cut := smoothstep(.32, .69, t)
			front = Vector3(.79, 2.52, lerpf(.88, -.32, cut))
			twist = .29 - .49 * cut
			nod = -.12
			shift = .022 * (1. - 2. * cut)
		BOW:
			var dip := pulse(t, .20, .47, .59, .84)
			chest = -.04 - .36 * dip
			nod = -.43 * dip
			sink += .046 * dip
			front = Vector3(-.14, .82, -.65)
			rear = front
		SALUTE:
			var wave := smoothstep(.42, .71, t)
			front = Vector3(1.23, 3.19, .13).lerp(Vector3(2.14, 2.95, -.52), wave)
			twist = -.24 * wave
			nod = .13 * wave
		WARMUP:
			var rock := sin((t - .18) * TAU * 1.68)
			twist = .15 * rock
			front = RACK.lerp(Vector3(1.19, 2.04, .18), .5 + .5 * rock)
			rear = RACK.lerp(Vector3(1.19, 2.04, .18), .5 - .5 * rock)
			shift = .045 * rock
			sink = .04 * absf(rock)
		TRIUMPH:
			front = OPEN.lerp(HIGH, lift)
			rear = front
			chest = -.13 * load + .045 * lift
			nod = .24 * lift
		CHAMPION:
			var punch := smoothstep(.32, .48, t)
			front = RACK.lerp(Vector3(2.32, 3.22, -.23), punch)
			rear = Vector3(-.2, 1.41, -.6)
			twist = -.17 + .29 * punch
			chest = -.17 * load + .06 * punch
			shift = .037 * punch
			nod = .18 * punch
		ENGINE:
			var beat := pulse(t, .22, .33, .37, .47) + pulse(t, .49, .60, .64, .75)
			front = Vector3(.98, 2.07, .38).lerp(Vector3(.43, 2.42, .54), beat)
			twist = .18 * beat
			chest = -.12 + .18 * beat
			nod = -.19 * beat
			sink = .027 * (1. - beat)
		CROWD:
			var pan := -1. + 2. * smoothstep(.25, .76, t)
			front = REST.lerp(OPEN, smoothstep(.10, .36, t))
			rear = front
			twist = .32 * pan
			shift = -.04 * pan
			chest = .06
			nod = .11
		ENCORE:
			var first := pulse(t, .15, .3, .36, .5)
			var second := pulse(t, .34, .49, .55, .65)
			var both := smoothstep(.57, .73, t)
			front = RACK.lerp(HIGH, maxf(first, both))
			rear = RACK.lerp(HIGH, maxf(second, both))
			twist = .12 * (first - second)
			sink = .037 * (1. - maxf(first, maxf(second, both)))
			nod = .15 * both
	if not mobile:
		sink = 0.
		shift = 0.
		chest *= .42
		twist *= .48
	twist *= side
	shift *= side * weight
	sink *= weight


func arm(bot, side: String) -> void:
	if not bot.working("Arm" + side):
		return
	var target := front if side == primary else rear
	var sign_z := 1. if side == "R" else -1.
	bot.targets["Arm" + side] = lerpf(bot.targets["Arm" + side], target.x, weight)
	bot.targets["Fore" + side] = lerpf(bot.targets["Fore" + side], target.y, weight)
	bot.line[side] = lerpf(bot.line[side], sign_z * target.z, weight)
