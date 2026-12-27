extends RefCounted

# Training only. Freeze the readings at poll time, before the next observation,
# and the available actions before activation consumes a sample or changes state.
const P = preload("res://scripts/ChipProgram.gd")
const S = P.Sensor
const LIMIT := 32
var latest := {}
var events: Array[Dictionary] = []
var remaining := 0.
var at := 0.


func reading(p: P, bot: P.Rig, d: float, sensor: int) -> String:
	if P.local_meter(sensor):
		return "%.1f%%" % P.local_value(sensor, bot)
	if sensor == S.RECHARGED:
		return "%.1f%% / %d%%" % [bot.stamina, p.style.resume_at(P.B.RESUME_STAMINA)]
	if P.HISTORY.has(sensor):
		var value := p.memory.frequency(P.HISTORY[sensor])
		return "%.1f%%" % value if value >= 0 else ""
	match sensor:
		S.DISTANCE:
			return "%.1f см" % (d * 100)
		S.TIRED:
			return "%.1f%%" % bot.stamina
		S.HEAT:
			return "%.1f%%" % bot.cpu_heat
		S.FOE_TIRED:
			return "≈ %d%%" % p.readout.energy
		S.FOE_HEAT:
			return "≈ %d%%" % p.readout.heat
		S.HEAD:
			return "≈ %d%%" % p.readout.integrity.Head
		S.TORSO:
			return "≈ %d%%" % p.readout.integrity.Torso
		S.FOE_ARM:
			return "≈ %d%%" % mini(p.readout.integrity.ArmL, p.readout.integrity.ArmR)
		S.FOE_LEG:
			return "≈ %d%%" % mini(p.readout.integrity.LegL, p.readout.integrity.LegR)
		S.MY_HEAD, S.MY_TORSO, S.ARM, S.LEG:
			var zones: Array = {
				S.MY_HEAD: [&"Head"],
				S.MY_TORSO: [&"Torso"],
				S.ARM: [&"ArmL", &"ArmR"],
				S.LEG: [&"LegL", &"LegR"]
			}[sensor]
			var percent := 100.
			for zone in zones:
				percent = minf(percent, 100. * bot.hp[zone] / bot.capacity[zone])
			return "%.1f%%" % percent
	return ""


func sample(
	i: int, p: P, bot: P.Rig, d: float, receipt: Dictionary, now: float, wait: float
) -> void:
	var row: Dictionary = p.slots[i]
	var lines := PackedStringArray()
	for key in receipt:
		var first: bool = key == "first"
		var sensor: int = row.sensor if first else row.secondary
		var text := P.condition_name(
			sensor, row.threshold if first else row.threshold2, row.above if first else row.above2
		)
		var value := reading(p, bot, d, sensor)
		var result: String = (
			"мало данных" if receipt[key] < 0 else ("да" if receipt[key] else "нет")
		)
		lines.append(
			(
				("" if first else P.LINKS[row.link] + "  ")
				+ text
				+ "   →   "
				+ (value + "  ·  " if value else "")
				+ result
			)
		)
	if row.energy:
		lines.append("Запас ≥ %d%%   →   %.1f%%" % [row.energy, bot.stamina])
	latest[i] = {"lines": "\n".join(lines), "time": now, "wait": wait, "low": receipt.is_empty()}


func readiness(ai, bot: P.Rig) -> String:
	if ai.resting:
		return (
			"Робот восстанавливает стамину до %.0f%%."
			% ai.program.style.resume_at(P.B.RESUME_STAMINA)
		)
	if ai.wait_time > 0.:
		return "Пауза перед ударом ещё %.0f мс." % (ai.wait_time * 1000)
	if bot.stagger > 0.:
		return "После попадания нужно ещё %.0f мс на восстановление." % (bot.stagger * 1000)
	if bot.tracking_error > .36:
		return "Нужно довернуться к цели. Отклонение %.0f°." % rad_to_deg(bot.tracking_error)
	if not bot.planted():
		return "Стопа ещё не опирается на настил."
	return "Корпус слишком наклонён для атаки."


func explain(
	ai, bot: P.Rig, foe: P.Rig, d: float, ready: bool, pick: int, chain: bool, i: int
) -> Array:
	var p: P = ai.program
	var r: Dictionary = p.slots[i]
	if i == pick:
		if chain:
			return [
				"Серия", "Робот продолжает серию. Условие стартовой карточки повторно не требуется."
			]
		return ["Выбрана", "Только эта карточка прошла все проверки."]
	if not p.available(r):
		return ["Группа", "Группа «%s» отключена в Инженере." % P.GROUPS[r.group]]
	if not p.live(r):
		return [
			"Состояние", "Эта карточка работает только в состоянии «%s»." % p.state_label(r.state)
		]
	if ai.timers[i] > 0:
		return [
			"Пауза",
			(
				"До повторного запуска ещё %.0f мс. Сократи паузу, если нужен более частый ответ."
				% (ai.timers[i] * 1000)
			)
		]
	if ai.cpu.queued[i]:
		return [
			"Очередь",
			(
				"Карточка ждёт ЦПУ %.0f мс. Попробуй реже опрашивать второстепенные условия."
				% ((at - ai.cpu.due[i]) * 1000)
			)
		]
	if not latest.has(i):
		return [
			"Ждёт опроса",
			"Нужен новый опрос. До него примерно %.0f мс." % (maxf(0., ai.cpu.due[i] - at) * 1000)
		]
	if latest[i].low:
		return ["Стамина", "При опросе не хватило запаса стамины. Чип пропустил проверку условий."]
	if not ai.cpu.samples[i]:
		if latest[i].lines.contains("мало данных"):
			return [
				"Наблюдение", "Робот ещё изучает соперника. Добавь запасное правило на начало боя."
			]
		if r.link == P.Link.SINGLE and not P.numeric(r.sensor):
			return [
				"Условие",
				"При последней проверке робот не заметил нужного события. Если оно короткое, попробуй сократить интервал опроса."
			]
		return [
			"Условие",
			"Последний опрос не подтвердил условие. Проверь порог и связь между условиями."
		]
	if bot.stamina < r.energy:
		return ["Стамина", "После опроса запас стамины упал ниже %d%%." % r.energy]
	if not ready and r.action in P.ATTACKS:
		return ["Подготовка", readiness(ai, bot)]
	var reason := p.blocked_by(r.action, bot, foe, d, ready)
	if reason:
		return ["Ограничение", reason]
	if chain:
		return ["Серия", "Чтобы прервать серию, нужен приоритет выше %d." % p.slots[pick].priority]
	if pick < 0:
		return ["Ожидание", "Чип пока не выбрал действие."]
	if p.slots[pick].priority == r.priority:
		return [
			"Порядок",
			(
				"При равном приоритете первой сработала карточка %02d. Перемести эту выше, если она важнее."
				% (pick + 1)
			)
		]
	return [
		"Приоритет",
		(
			"У карточки %02d приоритет %d, у этой — %d. Повысь его, если этот ответ важнее."
			% [pick + 1, p.slots[pick].priority, r.priority]
		)
	]


func record(ai, bot: P.Rig, foe: P.Rig, d: float, ready: bool, pick: int, chain := false) -> void:
	var p: P = ai.program
	var rows := []
	var chosen := {}
	var runner := -1
	var action := "Без карточки  ·  контроль дистанции"
	if pick >= 0:
		action = (
			"%02d   /   %s"
			% [pick + 1, ai.combo.progress() if chain else P.ACTIONS[p.slots[pick].action]]
		)
		if not chain and p.slots[pick].combo:
			action += "   ·   старт серии"
	for i in P.SIZE:
		var row: Dictionary = p.slots[i]
		if not row.enabled:
			continue
		var why := explain(ai, bot, foe, d, ready, pick, chain, i)
		var details := P.describe(row)
		var age := "Опроса нет"
		if latest.has(i) and not ai.cpu.queued[i] and not (chain and pick == i):
			var data: Dictionary = latest[i]
			details = data.lines
			age = (
				"Опрос %.0f мс назад   ·   ожидание ЦПУ %.0f мс"
				% [(at - data.time) * 1000, data.wait * 1000]
			)
		rows.append({"id": i, "tag": why[0], "reason": why[1], "details": details, "age": age})
		if i == pick:
			chosen = rows.back()
		elif (
			why[0] in ["Порядок", "Приоритет"]
			and (runner < 0 or row.priority > p.slots[runner].priority)
		):
			runner = i
	if pick >= 0 and not chain:
		var winner: Dictionary = p.slots[pick]
		if runner >= 0:
			var priority: int = p.slots[runner].priority
			if priority == winner.priority:
				chosen.reason = (
					"У карточек %02d и %02d равный приоритет. Робот выбрал первую по порядку."
					% [pick + 1, runner + 1]
				)
			else:
				chosen.reason = (
					"Подошла и карточка %02d, но у неё приоритет %d против %d."
					% [runner + 1, priority, winner.priority]
				)
		if winner.next_state and winner.next_state != p.current_state:
			chosen.reason += " Переход в «%s»." % p.state_label(winner.next_state)
	if events.size() == LIMIT:
		events.pop_front()
	events.append(
		{
			"time": remaining,
			"state": p.state_label(p.current_state),
			"action": action,
			"pick": pick,
			"rows": rows,
			"resources":
			(
				"%.0f см    /    стамина %.1f%%    /    нагрев %.1f%%"
				% [d * 100, bot.stamina, bot.cpu_heat]
			),
			"cpu":
			(
				"ЦПУ  %.1f / %d МГц    ·    в очереди %d    ·    задержка +%.0f мс"
				% [ai.cpu.used_mhz, ai.cpu.clock, ai.cpu.pending.size(), ai.throttle * 1000]
			)
		}
	)
