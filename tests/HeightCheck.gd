extends "res://tests/SizeCheck.gd"

const Tall = preload("res://scripts/HeightRig.gd")
const Stock = preload("res://scripts/MassRig.gd")


func run() -> void:
	var bot := Tall.new()
	var old := Stock.new()
	for rig in [bot, old]:
		rig.dueling = true
		rig.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(rig)
	var limits := [Vector2(2.05, 2.20), Vector2(2.20, 2.40), Vector2(2.35, 2.60)]
	for i in 6:
		var kit := Roster.preset(i).kit
		old.reset(false, {}, kit)
		bot.reset(false, {}, kit)
		var height := crown(bot)
		var band: Vector2 = limits[kit.weight_class(Kit.CORE)]
		print("%s %.3f -> %.3f m, %.2f kg" % [kit.title, crown(old), height, bot.total_mass])
		check(height >= band.x and height <= band.y, "Crown " + kit.title)
		check(is_equal_approx(bot.total_mass, old.total_mass), "Mass " + kit.title)
		check(kit.frame_rise.is_zero_approx(), "Changed garage kit")
		var length := bot.leg_segment
		check_links(bot)
		kit.models[Kit.LEG_L] = 0
		kit.models[Kit.LEG_R] = 5
		bot.reset(false, {}, kit)
		check(is_equal_approx(bot.leg_segment, length), "Unequal leg lengths")
		check_links(bot)
	bot.free()
	old.free()
	quit(int(failed))


func check_links(bot: Tall) -> void:
	for side in ["L", "R"]:
		var foot := bot.get_node("Foot" + side)
		check(is_equal_approx(foot.position.y, .06), "Sole above floor")
		for link in ["Thigh", "Shin"]:
			var box: BoxShape3D = bot.get_node(link + side).get_child(0).shape
			check(is_equal_approx(box.size.y, bot.leg_segment), "Leg collision shape")
		var shoulder: RigidBody3D = bot.get_node("Arm" + side)
		var anchor := shoulder.position + shoulder.basis.y * bot.B.UPPER_ARM * .5
		check(is_equal_approx(anchor.y, bot.torso.position.y + .18 * bot.kit.core_scale().y), "Shoulder")
