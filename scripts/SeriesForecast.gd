extends RefCounted

const Kit = preload("res://scripts/RobotKit.gd")
const Rack = preload("res://scripts/ModuleRack.gd")
const B = Kit.B

# Standard stance, right lead, no contact, no recovery between straights.
# The garage needs a cheap estimate while browsing parts, not a second rig.
var count := 0
var charge := 100.
var seconds := 0.
var heat := 0.
var support := 1.
var borderline := false
var limiting := ""


func _init(kit: Kit, modules: Rack) -> void:
	var rack := modules.copy()
	rack.fit(kit)
	support = minf(kit.leg_reserve(0), kit.leg_reserve(1))
	for right in [1, 0, 1]:
		var limit := rack.hand_cost(right)
		if count == 2:
			borderline = absf(charge - limit) < 4.
		if charge < limit:
			break
		# Measured share of the quoted maximum for lead and rear straights.
		var cost := limit * (.89 if right else .96)
		var draw := B.JAB_DRAW if right else B.CROSS_DRAW
		var back := B.JAB_RETURN if right else B.CROSS_RETURN
		var travel := draw + kit.duration(right) + back + .10 - B.CONTACT_HOLD
		var power := lerpf(B.HOT_RATE, 1., smoothstep(0., 40., charge - cost * .77))
		seconds += (travel / kit.shoulder_rate(right) + B.CONTACT_HOLD) / power + .008
		charge -= cost
		count += 1
		var scale := (10. if count == 1 else 17.) if right else 11.
		heat = maxf(heat, scale * kit.shoulder_load(right) * (1. - .10 * kit.weight_class(Kit.CORE)))
	var side := int(kit.shoulder_load(1) >= kit.shoulder_load(0))
	if kit.shoulder_load(side) > 1.05:
		# Compare the reduction from reverting just the fist or just the arm.
		var arm := kit.kg(Kit.ARM_L + side)
		var fist := kit.kg(Kit.FIST_L + side)
		var stock: int = kit.models[Kit.CORE]
		var bare := kit.arm_inertia(arm, Kit.KG[3][stock])
		var standard := kit.arm_inertia(Kit.KG[2][stock], fist)
		limiting = Kit.LABELS[(Kit.FIST_L if bare < standard else Kit.ARM_L) + side]
	elif support < .99:
		limiting = Kit.LABELS[Kit.LEG_L + int(kit.leg_load(1) > kit.leg_load(0))]


func values() -> Array:
	return ["%d из 3" % count, "%.2f с" % seconds, "%d%%" % roundi(charge),
		"%d%%" % roundi(heat), "%d%%" % roundi(100. * support)]
