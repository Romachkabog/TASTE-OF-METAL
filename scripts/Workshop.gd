extends Node3D

# The room shares the portrait camera. Layer 2 keeps its lighting independent
# of the strong close-up lights used to inspect the fighter's paint.
enum Site { MILL, GYM, LAB }
const NAMES := ["ЦЕХ", "ПОДПОЛЬЕ", "ЛИГА"]
const ACCENTS := [Color("#ffac54"), Color("#ff3833"), Color("#5bdcff")]
const IRON := Color("#343d44")
const RUBBER := Color("#141a20")
const WHITE := Color("#e0e5e8")
const LAYER := 2
var assets := {}
var batches := {}
var surfaces := {}
var accent: Color
const SOURCE := "res://workshop/"
var sparks: CPUParticles3D


static func saved_site(settings: ConfigFile) -> int:
	var saved = settings.get_value("menu", "location", 0)
	return clampi(saved, 0, NAMES.size() - 1) if saved is int else 0


func build(site: int) -> void:
	accent = ACCENTS[site]
	# Decorative geometry has no physics bodies. Only build the visible location.
	if DisplayServer.get_name() == "headless":
		return
	var lab := site == Site.LAB
	var wall: Variant = ["concrete_panels", "dark_brick_wall", Color("#93a1ae")][site]
	box(
		Vector3(0, -.17, -1),
		Vector3(14, .22, 11),
		Color("#465369") if lab else "hangar_concrete_floor"
	)
	box(Vector3(0, 2.4, -3.9), Vector3(13, 5, .25), wall)
	for side in [-1, 1]:
		box(Vector3(side * 5.2, 2.4, 0), Vector3(.28, 5, 8), wall)
	box(Vector3(0, 4.7, -1), Vector3(12, .25, 9), RUBBER)
	# Service turntable with an illuminated rim.
	for ring in [
		[1.50, -.055, .052, RUBBER],
		[1.45, -.023, .014, accent],
		[1.44, -.01, .018, IRON],
		[1.29, .0, .009, RUBBER]
	]:
		disc(Vector3(0, ring[1], 0), ring[0], ring[2], ring[3], ring[3] == accent)
	var trim := TorusMesh.new()
	trim.outer_radius = 1.303
	trim.inner_radius = 1.283
	batch(trim, Vector3.ZERO, Basis.IDENTITY, accent, true)
	for i in 36:
		var angle := i * TAU / 36.
		box(
			Vector3(sin(angle) * 1.36, .002, cos(angle) * 1.36),
			Vector3(.075, .006, .10),
			accent if i % 3 == 0 else RUBBER,
			angle
		)
	if site == Site.MILL:
		mill()
	elif site == Site.GYM:
		gym()
	else:
		laboratory()
	for material in batches:
		var mesh := MeshInstance3D.new()
		mesh.mesh = batches[material].commit()
		mesh.material_override = material
		mesh.layers = LAYER
		add_child(mesh)
	batches.clear()
	surfaces.clear()


# Keep imported resources alive across rebuilds without retaining scene nodes.
func asset_file(file: String) -> Resource:
	if not assets.has(file):
		assets[file] = load(SOURCE + file)
	return assets[file]


func surface(paint: Variant, lit := false) -> StandardMaterial3D:
	var key := str(paint) + str(lit)
	if surfaces.has(key):
		return surfaces[key]
	var mat := StandardMaterial3D.new()
	if paint is String:
		mat.albedo_texture = asset_file(paint + "_Diffuse.jpg")
		mat.normal_enabled = true
		mat.normal_texture = asset_file(paint + "_nor_gl.jpg")
		mat.uv1_triplanar = true
		mat.uv1_scale = (
			Vector3.ONE * (.74 if paint in ["rusty_painted_metal", "dark_brick_wall"] else .32)
		)
	else:
		mat.albedo_color = paint
		mat.roughness = .52
		mat.metallic = .24
	if lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surfaces[key] = mat
	return mat


func batch(mesh: PrimitiveMesh, pos: Vector3, basis: Basis, paint: Variant, lit := false) -> void:
	var mat := surface(paint, lit)
	if not batches.has(mat):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[mat] = tool
	batches[mat].append_from(mesh, 0, Transform3D(basis, pos))


func box(pos: Vector3, size: Vector3, paint: Variant, angle := 0., lit := false) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	batch(shape, pos, Basis(Vector3.UP, angle), paint, lit)


func rod(a: Vector3, b: Vector3, radius: float, paint: Variant, lit := false) -> void:
	var pipe := CylinderMesh.new()
	pipe.top_radius = radius
	pipe.bottom_radius = radius
	pipe.height = a.distance_to(b)
	pipe.radial_segments = 48 if radius > .15 else 12
	pipe.rings = 0
	batch(pipe, (a + b) * .5, Basis(Quaternion(Vector3.UP, a.direction_to(b))), paint, lit)


func disc(center: Vector3, radius: float, height: float, paint: Variant, lit := false) -> void:
	var half := Vector3.UP * height * .5
	rod(center - half, center + half, radius, paint, lit)


func prop(asset: String, pos: Vector3, angle := 0., factor := 1.) -> Node3D:
	var scene := asset_file(asset + ".glb") as PackedScene
	var item := scene.instantiate() as Node3D
	item.position = pos
	item.rotation.y = angle
	item.scale = Vector3.ONE * factor
	for child in item.find_children("*", "MeshInstance3D", true, false):
		child.layers = LAYER
	add_child(item)
	return item


func lamp(pos: Vector3, color: Color, power: float, reach: float, shadows := false) -> void:
	var light := OmniLight3D.new()
	light.light_cull_mask = LAYER
	light.light_color = color
	light.light_energy = power
	light.omni_range = reach
	light.position = pos
	light.shadow_enabled = shadows
	add_child(light)


func sign_text(text: String, pos: Vector3, scale_px: float, color: Color) -> void:
	var label := Label3D.new()
	label.font = load("res://ui/RussoOne-Regular.ttf")
	label.font_size = 100
	label.pixel_size = scale_px
	label.text = text
	label.modulate = color
	label.outline_size = 0
	label.position = pos
	add_child(label)


func cable(a: Vector3, b: Vector3, sag: float, radius := .019) -> void:
	var p := a
	for i in range(1, 17):
		var f := i / 16.
		var q := a.lerp(b, f) + Vector3.DOWN * 4. * sag * f * (1. - f)
		rod(p, q, radius, RUBBER)
		p = q


func chain(top: Vector3, length: int) -> void:
	var link := TorusMesh.new()
	link.inner_radius = .023
	link.outer_radius = .038
	link.rings = 12
	link.ring_segments = 6
	for i in length:
		var axes := Basis(Vector3.UP, .27 + PI * .5 * (i % 2)) * Basis(Vector3.RIGHT, PI * .5)
		batch(link, top - Vector3.UP * i * .079, axes.scaled(Vector3(1, 1.8, 1)), IRON)


func mill() -> void:
	# High factory windows, overhead crane and service lines.
	for i in 10:
		for j in 3:
			var p := Vector3(-3.17 + i * .62, 1.90 + j * .53, -3.72)
			box(
				p,
				Vector3(.60, .506, .06),
				Color("#ffd699").darkened(.027 * ((7 * i + 3 * j) % 5)),
				0,
				true
			)
	for i in 21:
		box(Vector3(-3.48 + i * .31, 2.43, -3.645), Vector3(.034, 1.64, .075), RUBBER)
	for j in 7:
		box(Vector3(-.38, 1.635 + j * .265, -3.645), Vector3(6.26, .03, .075), RUBBER)
	for j in 2:
		rod(
			Vector3(-5, 1.14 + j * .19, -3.49),
			Vector3(4, 1.14 + j * .19, -3.49),
			.079,
			"rusty_painted_metal"
		)
	for x in [-3.6, -1.7, .76, 2.74]:
		box(Vector3(x, 2.1, -3.42), Vector3(.18, 4.3, .24), IRON)
		box(Vector3(x, 2.1, -3.26), Vector3(.28, 4.3, .07), "rusty_painted_metal")
	for x in [-1.7, .76, 2.74]:
		for i in 6:
			rod(Vector3(x, .3 + i * .46, -3.23), Vector3(x, .3 + i * .46, -3.16), .037, RUBBER)
	box(Vector3(0, 3.21, -2.62), Vector3(10, .39, .39), "rusty_painted_metal")
	box(Vector3(0, 3.02, -2.62), Vector3(10, .072, .59), IRON)
	for i in 3:
		cable(Vector3(-3, 3.3, -1.7), Vector3(1.7, 3.49, -1.7), .68 + i * .14, .018 + i * .006)
	for x in [-1.54, -1.43, 1.65]:
		chain(Vector3(x, 3.26, -1.3), 22 if x < 0 else 17)
	prop("hanging_industrial_lamp", Vector3(-1.47, 3.74, -2.11))
	prop("steel_frame_shelves_01", Vector3(1.60, -.05, -2.62), -.18, .105)
	prop("metal_toolbox", Vector3(1.42, .53, -2.55), -.29)
	prop("industrial_pastic_container", Vector3(1.56, 1.06, -2.6), -.12, .8)
	prop("tool_cart", Vector3(-1.39, -.06, -2.34), .28)
	prop("metal_tool_chest", Vector3(-1.50, .90, -2.32), .28)
	prop("propane_tank", Vector3(-.79, -.06, -1.69), 0, 1.45)
	prop("power_box_01", Vector3(-1.71, 2.01, -3.18))
	for i in 3:
		prop("old_tyre", Vector3(1.34, .04 + i * .204, -1.37), .2 * i, 1.22).rotation.x = PI * .5
	# Grinder over the offcut tray. Keep the particles local to the workshop.
	box(Vector3(1.4, 1.62, -2.58), Vector3(.34, .057, .27), IRON)
	sparks = CPUParticles3D.new()
	sparks.position = Vector3(1.28, 1.67, -2.48)
	sparks.amount = 42
	sparks.lifetime = .68
	sparks.explosiveness = .82
	sparks.randomness = .59
	sparks.direction = Vector3(-1, .37, .31)
	sparks.gravity = Vector3(0, -7, 0)
	sparks.initial_velocity_min = .44
	sparks.initial_velocity_max = 1.66
	sparks.spread = 37
	sparks.scale_amount_min = .56
	sparks.scale_amount_max = 1.36
	sparks.particle_flag_align_y = true
	var streak := BoxMesh.new()
	streak.size = Vector3(.009, .049, .008)
	streak.material = surface(Color("#ffb03f"), true)
	sparks.mesh = streak
	add_child(sparks)
	lamp(Vector3(-1.66, 2.36, -1.5), Color("#ffb569"), 2.3, 4.9, true)
	lamp(Vector3(1.59, 2.69, -1.68), Color("#ffc782"), 1.75, 4.4)
	lamp(Vector3(0, 1.87, .6), Color("#aaceff"), 1.5, 4.6)


func gym() -> void:
	for x in [-3.5, -1.92, .88, 2.83]:
		box(Vector3(x, 2, -3.53), Vector3(.18, 4, .27), IRON)
	for j in 3:
		var y := 2.96 + j * .11
		rod(Vector3(-5, y, -3.37), Vector3(4, y, -3.37), .048, IRON)
	# Rope rail, heavy bags with stitched bands and overhead straps.
	for x in [-3.6, -.11, 2.75]:
		disc(Vector3(x, .79, -2.80), .106, 1.68, RUBBER)
	for i in 4:
		var y := .48 + .302 * i
		rod(Vector3(-4, y, -2.80), Vector3(3, y, -2.80), .026, WHITE if i % 2 else Color("#bc2427"))
	for x in [-1.15, 2.38]:
		var z := -1.32 if x < 0 else -2.04
		chain(Vector3(x, 3.67, z), 18)
		for a in [-1, 1]:
			rod(Vector3(x, 2.34, z), Vector3(x + .18 * a, 1.99, z), .023, RUBBER)
		disc(Vector3(x, 1.25, z), .235, 1.51, Color("#48121b") if x < 0 else RUBBER)
		for y in [.56, .69, 1.74, 1.94]:
			disc(Vector3(x, y, z), .24, .043, WHITE if y > 1.8 else RUBBER)
		sign_text("TOM", Vector3(x, 1.56, z + .242), .0014, WHITE)
	box(Vector3(0, 2.24, -3.28), Vector3(3.25, 1.01, .08), RUBBER)
	for side in [-1, 1]:
		sign_text("RING" if side < 0 else "02", Vector3(side * 1.08, 2.25, -3.22), .0025, accent)
	for x in [-1.8, 1.85]:
		rod(Vector3(x, .3, -3.18), Vector3(x, 2.84, -3.18), .028, accent, true)
	box(Vector3(0, 2.89, -3.13), Vector3(3.69, .048, .048), Color("#ffceab"), 0, true)
	box(Vector3(1.2, .26, -1.13), Vector3(1.18, .063, .43), IRON)
	for x in [.75, 1.65]:
		box(Vector3(x, .09, -1.13), Vector3(.07, .34, .36), RUBBER)
	prop("boombox", Vector3(1.06, .295, -1.1), -.28, .92)
	lamp(Vector3(-1.4, 2.2, -2.07), Color("#ff1c13"), 2.35, 4.4)
	lamp(Vector3(1.86, 2.23, -2.3), Color("#ff2924"), 2.5, 4.)
	lamp(Vector3(0, 2.62, .35), Color("#8cc4ff"), 1.75, 5., true)


func arm(side: int) -> void:
	var a := Vector3(side * 1.86, .42, -2.)
	var b := Vector3(side * 2.08, 1.54, -2.26)
	var c := Vector3(side * 1.16, 2.13, -1.98)
	var d := Vector3(side * .96, 1.81, -1.87)
	disc(a - Vector3.UP * .27, .32, .5, IRON)
	for pair in [[a, b], [b, c], [c, d]]:
		var radius := .086 if pair[1] == d else .149
		rod(pair[0], pair[1], radius, WHITE)
		var center: Vector3 = pair[0]
		rod(center - Vector3.BACK * .20, center + Vector3.BACK * .20, radius * 1.34, RUBBER)
		rod(center + Vector3.BACK * .20, center + Vector3.BACK * .216, radius * .79, accent, true)
	rod(d, d + Vector3(-side * .15, -.16, .07), .05, IRON)
	for i in [-1, 1]:
		var pin := d + Vector3(-side * .14, -.16, .07 + i * .047)
		rod(pin, pin + Vector3(-side * .07, -.075, 0), .018, WHITE)
	cable(b, c, .47, .035)


func laboratory() -> void:
	for i in 9:
		var x := (i - 4) * 1.19
		box(Vector3(x, 1.97, -3.58), Vector3(1.17, 4.04, .29), Color("#556881"))
		for j in 3:
			box(Vector3(x, .49 + 1.12 * j, -3.4), Vector3(1.125, 1.085, .14), Color("#677991"))
		if i % 2:
			box(Vector3(x, 1.6, -3.2), Vector3(.097, 3.31, .1), accent, 0, true)
	box(Vector3(0, 1.66, -3.23), Vector3(3.1, 1.56, .18), RUBBER)
	for side in [-1, 1]:
		sign_text("LAB" if side < 0 else "07", Vector3(side * .93, 2.12, -3.12), .0024, WHITE)
		for j in 17:
			box(
				Vector3(side * (.49 + j * .052), 1.79, -3.12),
				Vector3(.028, .04 + .15 * abs(sin(j * .7)), .02),
				accent,
				0,
				true
			)
	for i in 6:
		box(
			Vector3(-.3, 1.1 + i * .086, -3.12),
			Vector3(1.6 + .5 * sin(i * 7.), .021, .02),
			accent,
			0,
			true
		)
	for side in [-1, 1]:
		arm(side)
		for i in 3:
			var pos := Vector3(side * 1.73, .14 + i * .34, -1.22)
			box(pos, Vector3(.82, .32, .57), WHITE)
			box(pos + Vector3.BACK * .29, Vector3(.55, .027, .02), IRON)
		lamp(Vector3(side * 1.6, 1.56, -2.68), accent, .78, 3.6)
	for i in 2:
		var hoop := TorusMesh.new()
		hoop.outer_radius = 1.94 - i * .13
		hoop.inner_radius = hoop.outer_radius - .068
		batch(hoop, Vector3(0, 2.75, 0), Basis.IDENTITY, WHITE if i == 0 else accent, true)
	lamp(Vector3(0, 2.56, .1), Color("#d3ebff"), 1.68, 4.8, true)
