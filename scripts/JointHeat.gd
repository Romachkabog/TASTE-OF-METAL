extends RefCounted

# Keys identify the body downstream of each motor. Heat is a normalized
# thermal load, not a temperature in degrees or an additional damage roll.
const LABELS := {
	&"ArmL": "Л. плечо", &"ArmR": "П. плечо", &"ForeL": "Л. локоть", &"ForeR": "П. локоть",
	&"ThighL": "Л. бедро", &"ThighR": "П. бедро", &"ShinL": "Л. колено", &"ShinR": "П. колено",
	&"FootL": "Л. стопа", &"FootR": "П. стопа", &"Torso": "Пояс", &"Head": "Шея"
}
var heat := {}
var load_factor := {&"Head": .55, &"Torso": .85}
var tick := 0.


func _init(kit) -> void:
	for joint in LABELS:
		heat[joint] = 0.
	if not kit:
		return
	for side in ["L", "R"]:
		var right := int(side == "R")
		var arm: float = kit.shoulder_load(right)
		var leg: float = kit.leg_load(right)
		load_factor["Arm" + side] = arm
		load_factor["Fore" + side] = .72 * arm
		load_factor["Thigh" + side] = leg
		load_factor["Shin" + side] = .86 * leg
		load_factor["Foot" + side] = .65 * leg


func cool(dt: float, active: bool) -> void:
	tick = dt if active else 0.
	for joint in heat:
		heat[joint] = maxf(0., heat[joint] - dt * (5. + .045 * heat[joint]))


func sample(joint: StringName, work: float) -> float:
	var level: float = heat[joint]
	heat[joint] = minf(100., level + tick * minf(work, 12.) * load_factor[joint] * 4.)
	return work * (1. + .42 * smoothstep(40., 85., level))


func rate(joint: StringName) -> float:
	return 1. - .32 * smoothstep(65., 100., heat[joint])


func hottest() -> StringName:
	var peak := &"ArmL"
	for joint in heat:
		if heat[joint] > heat[peak]:
			peak = joint
	return peak
