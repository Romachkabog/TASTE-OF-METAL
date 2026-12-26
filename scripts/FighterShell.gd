extends "res://scripts/BoxerShell.gd"

const Baron = preload("res://scripts/BaronBody.gd")
const Phantom = preload("res://scripts/PhantomBody.gd")
const Body = preload("res://scripts/RiveterBody.gd")
const B = preload("res://scripts/BalanceConfig.gd")
const COPPER := Color("#b6653d")
const INOX := Color("#cbd5da")
const RUBBER := Color("#13181d")
var die: CylinderMesh


func _init(red: bool) -> void:
	super(red)


func mount(parent: Node3D, at := Vector3.ZERO, stretch := Vector3.ONE) -> Node3D:
	var frame := Node3D.new()
	parent.add_child(frame)
	frame.position = at
	frame.scale = stretch
	return frame


func dome(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16 if polished() else 10
	mesh.rings = 7 if polished() else 4
	attach(parent, mesh, at, color).scale = size


func spar(parent: Node3D, a: Vector3, b: Vector3, w: float, d: float, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(d, a.distance_to(b), w)
	attach(parent, mesh, (a + b) * .5, color).quaternion = Quaternion(
		Vector3.UP, (b - a).normalized()
	)


func dial(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var pivot := mount(parent, at)
	pivot.rotation.y = PI / 2
	drum(pivot, Vector3.ZERO, radius, .038, FRAME)
	drum(pivot, Vector3(0, 0, .022), radius * .83, .021, color)
	drum(pivot, Vector3(0, 0, .035), radius * .65, .014, DARK)
	drum(pivot, Vector3(0, 0, .043), radius * .36, .012, light)


func chassis(pelvis: Node3D, torso: Node3D, head: Node3D) -> void:
	if kit.uses_baron(Kit.CORE):
		Baron.fit(torso, "Torso", Kit.CORE, 1., kit.core_scale())
		Baron.fit(pelvis, "Pelvis", Kit.CORE)
	elif kit.uses_phantom(Kit.CORE):
		Phantom.fit(torso, "Torso", Kit.CORE)
		Phantom.fit(pelvis, "Pelvis", Kit.CORE)
		var skirt := pelvis.get_node("Skirt") as Phantom.Skirt
		for side in 2:
			skirt.slim[side] = kit.uses_phantom(Kit.LEG_L + side)
	elif kit.uses_riveter(Kit.CORE):
		Body.fit(torso, "Torso", Kit.CORE)
		Body.fit(pelvis, "Pelvis", Kit.CORE)
	else:
		procedural_core(pelvis, mount(torso, Vector3.ZERO, kit.core_scale()))
	if kit.uses_baron(Kit.HEAD):
		Baron.fit(head, "Head", Kit.HEAD, 1., Vector3.ONE * kit.head_scale())
	elif kit.uses_phantom(Kit.HEAD):
		Phantom.fit(head, "Head", Kit.HEAD)
	elif kit.uses_riveter(Kit.HEAD):
		welder(head)
	else:
		face(mount(head, Vector3.ZERO, Vector3(.765, .844, .75) * kit.head_scale()))


func procedural_core(pelvis: Node3D, torso: Node3D) -> void:
	slot = Kit.CORE
	plate(pelvis, Vector3.ZERO, Vector3(.279, .188, .397), FRAME, .74)
	plate(pelvis, Vector3(.108, .025, 0), Vector3(.108, .146, .204), accent, .54, -.15)
	drum(torso, Vector3(0, -.17, 0), .108, .298, RUBBER, true)
	for j in 3:
		drum(torso, Vector3(0, -.254 + j * .051, 0), .125, .025, STEEL, true)
	drum(torso, Vector3(0, .294, 0), .083, .165, STEEL, true)
	drum(torso, Vector3(0, .325, 0), .093, .027, FRAME, true)
	plate(torso, Vector3(-.011, .254, 0), Vector3(.228, .091, .272), FRAME, 1.22)
	for side in [-1., 1.]:
		spar(
			torso,
			Vector3(-.026, .298, side * .084),
			Vector3(-.04, .179, side * .251),
			.059,
			.117,
			STEEL
		)
	var trunk := mount(torso, Vector3.ZERO, kit.chest() / kit.core_scale() / Vector3(.38, .54, .50))
	drum(trunk, Vector3(0, .174, 0), .086, .623, STEEL)
	plate(trunk, Vector3(-.052, .041, 0), Vector3(.234, .401, .312), FRAME, .71)
	for side in [-1., 1.]:
		spar(
			trunk,
			Vector3(-.04, -.218, .078 * side),
			Vector3(-.084, .119, .201 * side),
			.038,
			.052,
			STEEL
		)
		drum(trunk, Vector3(-.133, .075, .117 * side), .043, .283, DARK, true)
	match kit.models[slot]:
		0:  # Exposed load-bearing truss and a suspended instrument pod.
			for side in [-1., 1.]:
				spar(
					trunk,
					Vector3(.05, -.161, side * .082),
					Vector3(.053, .21, side * .219),
					.056,
					.094,
					enamel
				)
				spar(
					trunk,
					Vector3(.13, -.054, side * .052),
					Vector3(.13, .206, side * .173),
					.022,
					.032,
					BRASS
				)
				bar(
					trunk, Vector3(.013, .199, side * .163), Vector3(.256, .077, .175), enamel, -.14
				)
				for j in 3:
					bar(
						trunk,
						Vector3(.052, .126 - j * .072, side * (.161 - .025 * j)),
						Vector3(.134, .024, .094),
						STEEL
					)
			dial(trunk, Vector3(.136, .072, 0), .103, BRASS)
		1:  # Delta fairing, folded clavicles and illuminated V.
			plate(trunk, Vector3(0, .054, 0), Vector3(.364, .424, .524), enamel, .37, -.08)
			for side in [-1., 1.]:
				spar(
					trunk,
					Vector3(.15, .168, side * .213),
					Vector3(.144, -.055, 0),
					.066,
					.062,
					accent
				)
				spar(
					trunk,
					Vector3(.183, .168, side * .178),
					Vector3(.182, .005, 0),
					.018,
					.013,
					light
				)
				plate(
					trunk,
					Vector3(-.043, .235, .14 * side),
					Vector3(.28, .071, .202),
					INOX,
					.77,
					-.18
				)
		5:  # High collar and shield over a vertical light well.
			plate(trunk, Vector3(-.044, .076, 0), Vector3(.316, .423, .509), INOX, .76)
			plate(trunk, Vector3(.072, .058, 0), Vector3(.262, .419, .492), enamel, .47, -.09)
			drum(trunk, Vector3(-.026, .266, 0), .146, .045, accent, true)
			for side in [-1., 1.]:
				spar(
					trunk, Vector3(.177, .19, .143 * side), Vector3(.185, .126, 0), .04, .04, accent
				)
			plate(trunk, Vector3(.189, .066, 0), Vector3(.051, .278, .102), FRAME, .3)
			bar(trunk, Vector3(.213, .087, 0), Vector3(.02, .165, .029), light)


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
	if kit.uses_riveter(slot):
		Body.fit(upper, "Arm", slot, right == 0)
		Body.fit(fore, "Fore", slot, right == 0)
		build_fist(fore, side, right)
		return
	var ratio := width / .137
	var armature := mount(upper, Vector3.ZERO, Vector3(ratio, 1., ratio))
	var gauntlet := mount(fore, Vector3.ZERO, Vector3(ratio, 1., ratio))
	drum(armature, Vector3(0, .172, 0), .089, .16, FRAME)
	drum(armature, Vector3(0, -.175, 0), .074, .136, FRAME)
	drum(armature, Vector3(0, -.175, side * .074), .041, .019, STEEL)
	drum(armature, Vector3.ZERO, .041, .32, RUBBER, true)
	drum(gauntlet, Vector3(0, .041, 0), .046, .29, STEEL, true)
	drum(fore, Vector3(0, -.094, 0), .056, .058, FRAME, true)
	match kit.models[slot]:
		0:  # Tension cables looped over an exposed pulley.
			drum(armature, Vector3(0, .168, side * .086), .078, .035, BRASS)
			drum(armature, Vector3(0, .168, side * .107), .031, .02, FRAME)
			for i in [-1., 1.]:
				spar(
					armature,
					Vector3(.062 * i, .17, .054 * side),
					Vector3(.044 * i, -.126, .04 * side),
					.027,
					.023,
					enamel
				)
				drum(gauntlet, Vector3(.051 * i, .044, 0), .017, .214, COPPER, true)
			drum(gauntlet, Vector3(0, -.026, 0), .076, .046, enamel, true)
		1:  # Swept shoulder and slim splints.
			plate(armature, Vector3(-.018, .183, 0), Vector3(.239, .134, .193), enamel, .52, .33)
			spar(
				armature,
				Vector3(-.056, .205, side * .067),
				Vector3(.024, -.079, side * .052),
				.041,
				.055,
				INOX
			)
			plate(gauntlet, Vector3(0, .058, 0), Vector3(.174, .236, .135), accent, .5, -.13)
			bar(gauntlet, Vector3(.004, .06, .065 * side), Vector3(.024, .158, .014), light, -.14)
		5:  # Rounded shell, articulated biceps and porcelain vambrace.
			dome(armature, Vector3(-.014, .166, 0), Vector3(.226, .246, .197), enamel)
			plate(armature, Vector3(0, .092, 0), Vector3(.218, .091, .207), accent, .87)
			dome(armature, Vector3(.027, -.03, 0), Vector3(.134, .202, .139), INOX)
			plate(gauntlet, Vector3(0, .059, 0), Vector3(.16, .233, .158), enamel, .69)
			plate(
				gauntlet,
				Vector3(.027, .051, side * .043),
				Vector3(.111, .207, .089),
				INOX,
				.31,
				.095
			)
			drum(gauntlet, Vector3(0, -.047, 0), .064, .023, accent, true)
	build_fist(fore, side, right)


# An octagonal cross-section with flats exactly on the supplied bounds.
# Reuse one die for the forged segments on both hands.
func segment(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if not die:
		die = CylinderMesh.new()
		die.radial_segments = 8
		die.rings = 0
		die.height = 1.
		die.top_radius = .5 / cos(PI / 8)
		die.bottom_radius = die.top_radius
	var part := attach(parent, die, at, color)
	part.basis = Basis.from_scale(size) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI / 8)
	return part


func build_fist(fore: Node3D, side: float, right: int) -> void:
	slot = Kit.FIST_L + right
	var model: int = kit.models[slot]
	if kit.uses_riveter(slot):
		var hand := mount(fore, Vector3.DOWN * B.LOWER_ARM * .5)
		hand.name = "Fist"
		Body.fit(hand, "Fist", slot, right == 0)
		return
	var palm := mount(fore, Vector3(0, -B.LOWER_ARM * .5, 0), Vector3.ONE * kit.fist_width(right))
	palm.name = "Fist"
	if kit.uses_baron(slot):
		Baron.fit(palm, "FistR" if right else "FistL", slot)
		return
	if kit.uses_phantom(slot):
		Phantom.fit(palm, "FistR" if right else "FistL", slot)
		return
	# Glove space is a unit cube. -Y strikes, +X is the curled side.
	# A narrow palm ends at y=-.17, leaving a separate bay for each digit.
	drum(palm, Vector3(0, .43, 0), .336, .14, STEEL, true)
	drum(palm, Vector3(0, .337, 0), .376, .046, FRAME, true)
	segment(palm, Vector3(-.082, .072, 0), Vector3(.456, .484, .88), RUBBER)
	var metal := STEEL if model == 0 else INOX
	var trim := COPPER if model == 0 else light
	for i in 4:
		var lane := mount(palm, Vector3(0, 0, side * (i - 1.5) * .239))
		lane.name = "Finger%d" % i
		var width := .223
		var drop := .031 if i == 3 else 0.
		# The first two pads reach the contact plane. Recess the little finger.
		var face := -.5 + drop
		var top := face + .045
		segment(lane, Vector3(-.158, (top - .17) * .5, 0), Vector3(.584, -.17 - top, width), metal)
		var tip := mount(lane, Vector3(-.158, face, 0))
		tip.name = "Knuckle"
		match model:
			0:
				drum(tip, Vector3(0, .031, 0), .108, .028, FRAME, true)
				drum(tip, Vector3(0, .0085, 0), .078, .017, COPPER, true)
			1:
				for x in [-.063, .063]:
					bar(tip, Vector3(x, .0225, 0), Vector3(.088, .045, .173), accent)
				bar(tip, Vector3(0, .03, 0), Vector3(.03, .03, .144), light)
			5:
				drum(tip, Vector3(0, .028, 0), .103, .034, FRAME, true)
				drum(tip, Vector3(0, .0055, 0), .062, .011, light, true)
		segment(
			lane,
			Vector3(.311, -.346 + drop * .5, 0),
			Vector3(.354, .28 - drop, width),
			enamel
		)
		segment(
			lane,
			Vector3(.321, -.109, 0),
			Vector3(.323, .194, width * .9),
			FRAME if model == 0 else STEEL
		)
		if model == 0:
			bar(lane, Vector3(.494, -.345, 0), Vector3(.012, .08, width * .68), trim)
		else:
			bar(lane, Vector3(.494, -.336, 0), Vector3(.012, .038, width * .74), light)
	# The thumb folds across the fingers on the index side. Mirror the
	# entire joint, including its exposed bearing, for the other wrist.
	var thumb := mount(palm, Vector3(.32, .153, -side * .173))
	thumb.name = "Thumb"
	segment(thumb, Vector3(0, 0, -side * .139), Vector3(.342, .302, .305), enamel)
	segment(thumb, Vector3(.011, -.021, side * .16), Vector3(.322, .25, .287), metal)
	drum(thumb, Vector3(0, 0, -side * .308), .091, .031, FRAME)
	drum(thumb, Vector3(0, 0, -side * .325), .046, .003, trim)
	# Dorsal armour has its own volume behind the palm, clear of the knuckles.
	match model:
		0:  # Puck — cylindrical bearing with a copper axle.
			segment(palm, Vector3(-.401, .069, 0), Vector3(.182, .475, .886), enamel)
			for sign_z in [-1., 1.]:
				drum(palm, Vector3(-.123, .063, .461 * sign_z), .181, .035, FRAME)
				drum(palm, Vector3(-.123, .063, .489 * sign_z), .105, .021, COPPER)
		1:  # Stinger — separated, illuminated vanes.
			for i in 3:
				var z := (i - 1) * .304
				segment(
					palm,
					Vector3(-.404, .063, z),
					Vector3(.188, .458, .271),
					enamel if i != 1 else INOX
				)
				bar(palm, Vector3(-.499, .052, z), Vector3(.002, .187, .103), light)
		5:  # Meteor — twin shells and a lit side hub.
			for sign_z in [-1., 1.]:
				segment(palm, Vector3(-.404, .07, sign_z * .233), Vector3(.188, .475, .45), enamel)
				drum(palm, Vector3(-.082, .069, sign_z * .462), .222, .044, INOX)
				drum(palm, Vector3(-.082, .069, sign_z * .49), .161, .012, FRAME)
				drum(palm, Vector3(-.082, .069, sign_z * .498), .091, .004, light)


func leg(thigh: Node3D, shin: Node3D, foot: Node3D, side: float, width: float) -> void:
	var right := int(side > 0)
	slot = Kit.LEG_L + right
	if kit.uses_baron(slot):
		var suffix := "R" if right else "L"
		Baron.fit(thigh, "Thigh" + suffix, slot, width / .188)
		Baron.fit(shin, "Shin" + suffix, slot, width / .188)
		build_boot(foot, side, right)
		return
	if kit.uses_phantom(slot):
		var suffix := "R" if right else "L"
		Phantom.fit(thigh, "Thigh" + suffix, slot)
		Phantom.fit(shin, "Shin" + suffix, slot)
		build_boot(foot, side, right)
		return
	if kit.uses_riveter(slot):
		Body.fit(thigh, "Thigh", slot, right == 0)
		Body.fit(shin, "Shin", slot, right == 0)
		build_boot(foot, side, right)
		return
	var scale_xz := Vector3(width / .158, 1., width / .158)
	var upper := mount(thigh, Vector3.ZERO, scale_xz)
	var lower := mount(shin, Vector3.ZERO, scale_xz)
	drum(upper, Vector3(0, .229, 0), .085, .156, FRAME)
	drum(upper, Vector3(0, .229, side * .08), .049, .016, STEEL)
	drum(upper, Vector3(0, -.243, 0), .085, .186, FRAME)
	drum(upper, Vector3(0, -.243, .094 * side), .053, .019, STEEL)
	drum(upper, Vector3.ZERO, .05, .444, RUBBER, true)
	drum(lower, Vector3(0, -.238, 0), .061, .152, FRAME)
	drum(lower, Vector3.ZERO, .045, .434, STEEL, true)
	drum(lower, Vector3(0, -.176, 0), .061, .042, FRAME, true)
	match kit.models[slot]:
		0:  # Parallel leaf springs.
			for x in [-1., 1.]:
				spar(
					upper,
					Vector3(.069 * x, .196, 0),
					Vector3(.037 * x, -.198, 0),
					.107,
					.026,
					enamel
				)
				for k in 2:
					spar(
						lower,
						Vector3(.074 * x, .158, side * (.04 - .08 * k)),
						Vector3(.024 * x, -.194, side * (.04 - .08 * k)),
						.022,
						.028,
						BRASS
					)
			for j in 3:
				drum(upper, Vector3(0, .072 - j * .052, 0), .074, .023, STEEL, true)
			bar(lower, Vector3(.059, .182, 0), Vector3(.071, .077, .148), enamel, -.18)
		1:  # Swept shank and a narrow, tapered thigh.
			plate(upper, Vector3(.02, .022, 0), Vector3(.159, .345, .174), enamel, .507, -.061)
			plate(lower, Vector3(-.031, .057, 0), Vector3(.171, .28, .134), accent, .44, .142)
			spar(lower, Vector3(.095, .228, 0), Vector3(.033, -.156, 0), .072, .048, enamel)
			spar(
				lower,
				Vector3(.093, .191, .039 * side),
				Vector3(.054, -.039, .039 * side),
				.01,
				.018,
				light
			)
		5:
			plate(upper, Vector3(.015, .021, 0), Vector3(.214, .334, .189), INOX, .77)
			dome(upper, Vector3(.033, .06, side * .053), Vector3(.182, .282, .122), enamel)
			plate(lower, Vector3(.009, .001, 0), Vector3(.214, .367, .186), enamel, .52, -.082)
			dome(lower, Vector3(.063, .185, 0), Vector3(.135, .192, .189), accent)
			spar(lower, Vector3(.115, .131, 0), Vector3(.061, -.113, 0), .037, .028, INOX)
	build_boot(foot, side, right)


func build_boot(foot: Node3D, side: float, right: int) -> void:
	slot = Kit.FOOT_L + right
	if kit.uses_baron(slot):
		var suffix := "R" if right else "L"
		Baron.fit(foot, "Foot" + suffix, slot)
		return
	if kit.uses_phantom(slot):
		var suffix := "R" if right else "L"
		Phantom.fit(foot, "Foot" + suffix, slot)
		return
	if kit.uses_riveter(slot):
		Body.fit(foot, "Foot", slot, right == 0)
		return
	var factor := kit.boot(right)
	var shoe := mount(foot, Vector3.ZERO, Vector3(factor, 1., factor))
	bar(shoe, Vector3(-.05, -.012, 0), Vector3(.213, .065, .141), RUBBER)
	match kit.models[slot]:
		0:
			for z in [-1., 1.]:
				bar(shoe, Vector3(0, -.041, .083 * z), Vector3(.373, .038, .058), FRAME)
				bar(shoe, Vector3(.106, -.004, .081 * z), Vector3(.157, .071, .07), enamel, -.26)
			bar(shoe, Vector3(-.144, .008, 0), Vector3(.064, .074, .174), STEEL)
		1:
			plate(shoe, Vector3(0, -.04, 0), Vector3(.368, .039, .239), FRAME, 1.05)
			dome(shoe, Vector3(.04, .003, 0), Vector3(.291, .102, .204), accent)
			bar(shoe, Vector3(.089, .035, 0), Vector3(.172, .036, .088), enamel, -.27)
		5:
			bar(shoe, Vector3(0, -.038, 0), Vector3(.368, .044, .229), FRAME)
			plate(shoe, Vector3(.023, .011, 0), Vector3(.297, .104, .198), accent, 1.12)
			for j in 3:
				plate(
					shoe,
					Vector3(.139 - .055 * j, .004 + .025 * j, 0),
					Vector3(.074, .073, .224 - .012 * j),
					enamel,
					1.01,
					-.16
				)
