extends "res://tests/GarageCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")
const Rig = preload("res://scripts/ActiveRig.gd")


func crown(bot: Node3D) -> float:
	var top := 0.
	for mesh: MeshInstance3D in bot.get_node("Head").find_children("*", "MeshInstance3D", true, false):
		var local := bot.global_transform.affine_inverse() * mesh.global_transform
		for point in mesh.mesh.get_faces():
			top = maxf(top, (local * point).y)
	return top


func run() -> void:
	var bot := Rig.new()
	bot.dueling = true
	root.add_child(bot)
	var tallest := 0.
	var widest := Vector3.ZERO
	for id in 6:
		var kit = Roster.preset(id).kit
		bot.reset(false, {}, kit)
		var height := crown(bot)
		var chest: Vector3 = bot.torso.get_child(0).shape.size
		print("%s %.3f m" % [kit.title, height])
		if id < 4:
			tallest = maxf(height, tallest)
			widest = widest.max(chest)
		else:
			check(height > tallest + .12, "Insufficient height advantage")
			check(chest.x > widest.x * 1.15 and chest.z > widest.z * 1.15, "Narrow heavy chest")
		check(is_equal_approx(bot.total_mass, kit.total()), "Changed mass")
		check(is_equal_approx(bot.forward_foot.position.y, .06), "Sole above floor")
	bot.free()
	quit(1 if failed else 0)
