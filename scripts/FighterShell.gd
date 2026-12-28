extends "res://scripts/BoxerShell.gd"

const Baron = preload("res://scripts/BaronBody.gd")
const Phantom = preload("res://scripts/PhantomBody.gd")
const Body = preload("res://scripts/RiveterBody.gd")
const B = preload("res://scripts/BalanceConfig.gd")
const Igla = preload("res://scripts/IglaBody.gd")
const Klepka = preload("res://scripts/KlepkaBody.gd")
const Grom = preload("res://scripts/GromBody.gd")


func mount(parent: Node3D, at := Vector3.ZERO, stretch := Vector3.ONE) -> Node3D:
	var frame := Node3D.new()
	parent.add_child(frame)
	frame.position = at
	frame.scale = stretch
	return frame


func chassis(pelvis: Node3D, torso: Node3D, head: Node3D) -> void:
	if kit.models[Kit.CORE] == 0:
		Klepka.fit(torso, "Torso", Kit.CORE, kit.core_scale().y)
		Klepka.fit(pelvis, "Pelvis", Kit.CORE)
	elif kit.models[Kit.CORE] == 1:
		Igla.fit(torso, "Torso", Kit.CORE, kit.core_scale().y)
		Igla.fit(pelvis, "Pelvis", Kit.CORE)
	elif kit.uses_baron(Kit.CORE):
		Baron.fit(torso, "Torso", Kit.CORE, 1., kit.core_scale())
		Baron.fit(pelvis, "Pelvis", Kit.CORE)
	elif kit.uses_phantom(Kit.CORE):
		Phantom.fit(torso, "Torso", Kit.CORE)
		Phantom.fit(pelvis, "Pelvis", Kit.CORE)
		var skirt := pelvis.get_node("Skirt") as Phantom.Skirt
		skirt.segment = kit.leg_segment()
		for side in 2:
			skirt.slim[side] = kit.uses_phantom(Kit.LEG_L + side)
	elif kit.uses_riveter(Kit.CORE):
		Body.fit(torso, "Torso", Kit.CORE)
		Body.fit(pelvis, "Pelvis", Kit.CORE)
	else:
		Grom.fit(torso, "Torso", Kit.CORE, kit.core_scale())
		Grom.fit(pelvis, "Pelvis", Kit.CORE)
		var apron := pelvis.get_node("Skirt") as Grom.Apron
		apron.segment = kit.leg_segment()
		for side in 2:
			apron.baron_leg[side] = kit.uses_baron(Kit.LEG_L + side)
	# Medium armour uses unscaled link-local meshes. Other chassis already
	# pass the chest height to their mesh fitter.
	if kit.weight_class(Kit.CORE) == 1 and kit.frame_rise.y != 0.:
		for piece in torso.get_children():
			if piece is MeshInstance3D:
				piece.scale.y *= kit.core_scale().y
	if kit.models[Kit.HEAD] == 0:
		Klepka.fit(head, "Head", Kit.HEAD)
	elif kit.models[Kit.HEAD] == 1:
		Igla.fit(head, "Head", Kit.HEAD)
	elif kit.uses_baron(Kit.HEAD):
		Baron.fit(head, "Head", Kit.HEAD, 1., Vector3.ONE * kit.head_scale())
	elif kit.uses_phantom(Kit.HEAD):
		Phantom.fit(head, "Head", Kit.HEAD)
	elif kit.uses_riveter(Kit.HEAD):
		welder(head)
	else:
		Grom.fit(head, "Head", Kit.HEAD, Vector3.ONE * kit.head_scale())


func welder(head: Node3D) -> void:
	var helmet := preload("res://art/riveter/riveter.glb").instantiate()
	head.add_child(helmet)
	for piece: MeshInstance3D in helmet.find_children("*", "MeshInstance3D", true, false):
		piece.set_meta("slot", Kit.HEAD)
		var paint := piece.get_active_material(0) as StandardMaterial3D
		if piece.name == &"Mask":
			paint = paint.duplicate()
			paint.albedo_color = Kit.COAT[kit.finish]
		elif piece.name == &"Optics":
			paint = paint.duplicate()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.albedo_color = Color("#ffb54d")
		piece.material_override = paint


func arm(upper: Node3D, fore: Node3D, side: float, width: float) -> void:
	var right := int(side > 0)
	slot = Kit.ARM_L + right
	if kit.models[slot] == 0:
		var suffix := "R" if right else "L"
		Klepka.fit(upper, "Arm" + suffix, slot)
		Klepka.fit(fore, "Fore" + suffix, slot)
		build_fist(fore, side, right)
		return
	if kit.uses_baron(slot):
		var suffix := "R" if right else "L"
		var scale_x := width / .1565
		Baron.fit(upper, "Arm" + suffix, slot, scale_x)
		Baron.fit(fore, "Fore" + suffix, slot, scale_x)
		build_fist(fore, side, right)
		return
	if kit.uses_phantom(slot):
		var suffix := "R" if right else "L"
		var scale_x := width / .1295
		Phantom.fit(upper, "Arm" + suffix, slot, scale_x)
		Phantom.fit(fore, "Fore" + suffix, slot, scale_x)
		build_fist(fore, side, right)
		return
	if kit.models[slot] == 1:
		var suffix := "R" if right else "L"
		Igla.fit(upper, "Arm" + suffix, slot)
		Igla.fit(fore, "Fore" + suffix, slot)
		build_fist(fore, side, right)
		return
	if kit.uses_riveter(slot):
		Body.fit(upper, "Arm", slot, right == 0)
		Body.fit(fore, "Fore", slot, right == 0)
		build_fist(fore, side, right)
		return
	var suffix := "R" if right else "L"
	Grom.fit(upper, "Arm" + suffix, slot)
	Grom.fit(fore, "Fore" + suffix, slot)
	build_fist(fore, side, right)


func build_fist(fore: Node3D, side: float, right: int) -> void:
	slot = Kit.FIST_L + right
	if kit.uses_riveter(slot):
		var hand := mount(fore, Vector3.DOWN * B.LOWER_ARM * .5)
		hand.name = "Fist"
		Body.fit(hand, "Fist", slot, right == 0)
		return
	var palm := mount(fore, Vector3(0, -B.LOWER_ARM * .5, 0), Vector3.ONE * kit.fist_width(right))
	palm.name = "Fist"
	if kit.models[slot] == 0:
		var suffix := "R" if right else "L"
		Klepka.fit(palm, "Fist" + suffix, slot)
		return
	if kit.uses_baron(slot):
		Baron.fit(palm, "FistR" if right else "FistL", slot)
		return
	if kit.uses_phantom(slot):
		Phantom.fit(palm, "FistR" if right else "FistL", slot)
		return
	if kit.models[slot] == 1:
		var suffix := "R" if right else "L"
		Igla.fit(palm, "Fist" + suffix, slot)
		return
	Grom.fit(palm, "FistR" if right else "FistL", slot)


func leg(thigh: Node3D, shin: Node3D, foot: Node3D, side: float, width: float) -> void:
	var right := int(side > 0)
	slot = Kit.LEG_L + right
	var suffix := "R" if right else "L"
	if kit.models[slot] == 0:
		Klepka.fit(thigh, "Thigh" + suffix, slot)
		Klepka.fit(shin, "Shin" + suffix, slot)
	elif kit.uses_baron(slot):
		Baron.fit(thigh, "Thigh" + suffix, slot, width / .188)
		Baron.fit(shin, "Shin" + suffix, slot, width / .188)
	elif kit.uses_phantom(slot):
		Phantom.fit(thigh, "Thigh" + suffix, slot)
		Phantom.fit(shin, "Shin" + suffix, slot)
	elif kit.models[slot] == 1:
		Igla.fit(thigh, "Thigh" + suffix, slot)
		Igla.fit(shin, "Shin" + suffix, slot)
	elif kit.uses_riveter(slot):
		Body.fit(thigh, "Thigh", slot, right == 0)
		Body.fit(shin, "Shin", slot, right == 0)
	else:
		Grom.fit(thigh, "Thigh" + suffix, slot)
		Grom.fit(shin, "Shin" + suffix, slot)
	# Scale only the visible links. The rig builds matching collision boxes.
	var stretch := kit.leg_segment() / B.SEGMENT
	if stretch != 1.:
		for link: Node3D in [thigh, shin]:
			for mesh in link.get_children():
				if mesh is MeshInstance3D:
					mesh.scale.y *= stretch
	build_boot(foot, side, right)


func build_boot(foot: Node3D, side: float, right: int) -> void:
	slot = Kit.FOOT_L + right
	if kit.models[slot] == 0:
		var suffix := "R" if right else "L"
		Klepka.fit(foot, "Foot" + suffix, slot)
		return
	if kit.uses_baron(slot):
		var suffix := "R" if right else "L"
		Baron.fit(foot, "Foot" + suffix, slot)
		return
	if kit.uses_phantom(slot):
		var suffix := "R" if right else "L"
		Phantom.fit(foot, "Foot" + suffix, slot)
		return
	if kit.models[slot] == 1:
		var suffix := "R" if right else "L"
		Igla.fit(foot, "Foot" + suffix, slot)
		return
	if kit.uses_riveter(slot):
		Body.fit(foot, "Foot", slot, right == 0)
		return
	Grom.fit(foot, "FootR" if right else "FootL", slot)
