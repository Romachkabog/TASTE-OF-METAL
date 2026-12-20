extends RefCounted

const P = preload("res://scripts/ChipProgram.gd")
# Short phrases for the cards. Stored IDs and combat checks belong to ChipProgram.
const WHEN := [
	"всегда",
	"враг в зоне удара",
	"враг далеко",
	"враг атакует",
	"враг в блоке",
	"враг убирает руку",
	"моя стамина",
	"прочность головы врага",
	"прочность корпуса врага",
	"стамина врага",
	"прочность моей руки",
	"враг бьёт в голову",
	"враг бьёт ниже головы",
	"враг прикрыл голову",
	"враг прикрыл корпус",
	"я у канатов",
	"враг у канатов",
	"я попал",
	"я попал в блок",
	"я промахнулся",
	"прочность моей головы",
	"прочность моего корпуса",
	"враг вплотную",
	"враг разгоняется",
	"дистанция",
	"нагрев ЦПУ",
	"нагрев врага",
	"прочность моей ноги",
	"прочность руки врага",
	"прочность ноги врага",
	"мой привод отказал",
	"замечен отказ у врага",
	"доля атак в голову",
	"доля атак вниз",
	"время в блоке",
	"время в отходе",
	"время в обходе",
	"время в разбеге"
]
const THEN := [
	"Выбрать цель и ударить",
	"Бить в голову",
	"Бить в корпус",
	"Бить по ногам",
	"Поставить блок",
	"Отступить на шаг",
	"Сблизиться",
	"Восстановить силы",
	"Пробить хук в голову",
	"Пробить апперкот в голову",
	"Ударить оверхендом",
	"Пробить джеб ведущей",
	"Пробить кросс задней",
	"Пробить апперкот в корпус",
	"Прикрыть голову",
	"Прикрыть корпус",
	"Обойти слева",
	"Обойти справа",
	"Уклониться",
	"Ударить с разбега",
	"Пробить прямой на отходе",
	"Ударить головой",
	"Таранить плечом",
	"Ответить ударом",
	"Ударить ногой в корпус",
	"Сделать рывок вперёд",
	"Отскочить назад",
	"Уйти вбок",
	"Провести лариат",
	"Пробить «Супермен»",
	"Ударить коленом в прыжке",
	"Пробить лоу-кик",
	"Ударить ногой в прыжке",
	"Пробить чек-хук с уходом"
]


static func clause(sensor: int, value: int, above: bool) -> String:
	if not P.numeric(sensor):
		return WHEN[sensor]
	return (
		"%s %s %d%s"
		% [
			("≈ " if sensor in P.ESTIMATES else "") + WHEN[sensor],
			"≥" if above else "<",
			value,
			" см" if sensor == P.Sensor.DISTANCE else "%"
		]
	)


static func condition(slot: Dictionary) -> String:
	if slot.sensor == P.Sensor.ALWAYS and slot.link == P.Link.SINGLE:
		return "При любой возможности"
	var result := clause(slot.sensor, slot.threshold, slot.above)
	if slot.link != P.Link.SINGLE:
		var other := clause(slot.secondary, slot.threshold2, slot.above2)
		if slot.link == P.Link.UNLESS:
			result += ", кроме случая «%s»" % other
		else:
			result += (" и " if slot.link == P.Link.ALL else " или ") + other
	return "Если " + result


static func response(slot: Dictionary) -> String:
	var energy := "   ·   запас ≥ %d%%" % slot.energy if slot.energy else ""
	return "→  " + THEN[slot.action] + energy
