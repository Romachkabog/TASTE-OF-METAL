extends RefCounted

const Roster = preload("res://scripts/FreeFight.gd")
const Loadout = Roster.Loadout
const P = Loadout.Program
const A = P.Action
const S = P.Sensor
const Motion = P.Rig.Motion
enum { BODY, COUNTER, ESCAPE, CHAIN }
const TITLES := ["Ниже блока", "На возврате", "С линии атаки", "Второй удар"]
const GOALS := [
	"Чисто в корпус", "Точная контратака", "Попадание после ухода", "Попадание в связке"
]
const TARGETS := [2, 1, 1, 1]
const RIVALS := [2, 5, 4, 3]
const SECONDS := 15.
const WINDOW := 2.5
var lesson := -1
var side := 0
var count := 0
var escape_time := 0.
var escapes := 0
var falls_in_combo := 0
var leaving := false
var active: bool:
	get:
		return lesson >= 0


static func opponent(id: int) -> Loadout:
	var rival := Roster.preset(RIVALS[id])
	if id == BODY:
		var plan := P.new()
		plan.stance.kind = P.Stance.PEEK
		plan.slots[0] = P.rule(S.ATTACK, A.COVER_HIGH, 98)
		plan.slots[0].poll_ms = 50
		plan.slots[4] = P.rule(S.NEAR, A.JAB, 45)
		plan.slots[4].cooldown = 18
		rival.custom = plan
		rival.equip(0, Loadout.CUSTOM)
	return rival


# The examples use exactly the same editable rules and hardware budget as a player chip.
static func example(id: int) -> P:
	var plan := P.new()
	match id:
		BODY:
			plan.slots[2] = P.rule(S.HIGH_GUARD, A.RIBS, 95)
			plan.slots[3] = P.rule(S.INSIDE, A.RIBS, 70)
			plan.slots[4] = P.rule(S.NEAR, A.BODY, 55)
			plan.stance.gait = P.Stance.PRESS
		COUNTER:
			plan = P.new(2)
			plan.slots[0].poll_ms = 50
			plan.slots[1] = P.rule(S.RETURNING, A.COUNTER, 99)
			plan.slots[1].poll_ms = 50
			plan.slots[4].cooldown = 26
			plan.stance.kind = P.Stance.SHELL
		ESCAPE:
			plan = P.new(4)
			plan.slots[2] = P.rule(S.NEAR, A.BODY, 66)
			plan.slots[5] = P.rule(S.CHARGING, A.CUT, 99, true, P.Link.ANY, S.ATTACK)
			plan.slots[5].poll_ms = 50
			plan.stance.gait = P.Stance.CIRCLE
		CHAIN:
			var pair := P.sequence("Смена уровня", [A.BODY, A.JAB, A.RIBS])
			pair.block = false
			pair.miss = false
			plan.put_combo(1, pair)
			plan.slots[4] = P.rule(S.NEAR, A.BODY, 92)
			plan.assign_combo(4, 1)
			plan.stance.gait = P.Stance.PRESS
	return plan


func seed_value() -> int:
	return 420 + lesson


func reset() -> void:
	count = 0
	escapes = 0
	falls_in_combo = 0
	reset_window()


func reset_window() -> void:
	leaving = false
	escape_time = 0.


func interrupted(bot, ai) -> void:
	reset_window()
	if lesson == CHAIN and ai.combo.active and not bot.upright():
		falls_in_combo += 1


func observe(bot, dt: float) -> void:
	if lesson != ESCAPE:
		return
	var launched: bool = bot.motion.kind in [Motion.BACK, Motion.CUT] and bot.motion.released
	if launched and not leaving:
		escapes += 1
		escape_time = WINDOW
	else:
		escape_time = maxf(0., escape_time - dt)
	leaving = launched


func impact(hit, ai) -> void:
	if hit.blocked or hit.damage <= 0:
		return
	match lesson:
		BODY:
			count += int(hit.zone == &"Torso")
		COUNTER:
			count += int(ai.active_action == A.COUNTER)
		ESCAPE:
			if escape_time > 0.:
				count += 1
				escape_time = 0.
		CHAIN:
			if ai.combo.active:
				for i in ai.combo.step:
					if ai.combo.plan.moves[i] in P.ATTACKS:
						count += 1
						break


func progress() -> String:
	return "%s   %d / %d" % [GOALS[lesson], count, TARGETS[lesson]]


func achieved() -> bool:
	return count >= TARGETS[lesson]


func advice(ai) -> String:
	if achieved():
		return "Попробуйте тот же план с другим весом рук. Сравните число попаданий и полученный урон."
	match lesson:
		BODY:
			return "Если кулак попадает в защиту, поднимите приоритет прямого в корпус выше удара в голову."
		COUNTER:
			if ai.counters == 0:
				return "Нет ответных ударов. Проверьте условие возврата руки и паузу после джеба."
			return (
				"Ответов начато — %d. Проверьте дистанцию в повторе и попробуйте ведущую руку."
				% ai.counters
			)
		ESCAPE:
			if escapes == 0:
				return "Ни одного ухода. Проверьте запас стамины, приводы ног и приоритет защиты."
			return (
				"Уходов — %d. Сократите паузу до следующей атаки или замените отскок уходом вбок."
				% escapes
			)
		CHAIN:
			if falls_in_combo:
				return (
					"Падений во время серии — %d. Поставьте блок выше комбо или начинайте серию на возврате руки соперника."
					% falls_in_combo
				)
			if ai.combo.plan.is_empty():
				return "Комбо не началось. Привяжите серию к активному правилу и проверьте его приоритет."
			return "Проверьте дистанцию второго удара и условия остановки серии при блоке или промахе."
	return ""


# An alternative for the same opponent. Wait for recovery before committing
# to a series, leaving single jabs available between openings.
static func reply_series() -> P:
	var plan := example(CHAIN)
	plan.stance.kind = P.Stance.PEEK
	plan.stance.gait = P.Stance.NORMAL
	plan.slots[0].priority = 98
	plan.slots[0].poll_ms = 50
	plan.slots[4] = P.rule(S.RETURNING, A.BODY, 96)
	plan.slots[4].poll_ms = 50
	plan.assign_combo(4, 1)
	plan.slots[5] = P.rule(S.NEAR, A.JAB, 35)
	plan.slots[5].cooldown = 24
	return plan
