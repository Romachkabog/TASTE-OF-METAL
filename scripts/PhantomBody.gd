extends RefCounted

# Shared resources only. Each fighter gets its own nodes, slot tags and wear.
const GLOVE_WIDTH := .1715
# Blender exports the shared brush texture without the MixRGB multiplier.
const TINT := {"Ink": Color("#2f2836"), "Plum": Color("#644669"), "Plate": Color("#797980")}
const Skirt = preload("res://scripts/PhantomSkirt.gd")
static var links := {}


static func prepare() -> void:
	var model := load("res://art/phantom/phantom.glb") as PackedScene
	var source := model.instantiate()
	for node: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var id := String(node.name).split("_")
		var mat := node.get_active_material(0).duplicate() as StandardMaterial3D
		if TINT.has(id[1]):
			mat.albedo_color = TINT[id[1]]
		if id[1] in ["Lens", "Iris"]:
			mat.emission_enabled = false
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if not links.has(id[0]):
			links[id[0]] = []
		links[id[0]].append({
			"mesh": node.mesh, "material": mat, "name": node.name,
			"group": id[2] if id.size() > 2 else ""
		})
	source.free()


static func fit(parent: Node3D, link: String, slot: int, width := 1.) -> void:
	if links.is_empty():
		prepare()
	var skirt: Skirt
	if link == "Pelvis":
		skirt = Skirt.new()
		parent.add_child(skirt)
	for surface in links[link]:
		var anchor := parent
		if skirt and surface.group != "":
			anchor = skirt.get_node(surface.group)
		elif surface.group != "":
			anchor = Node3D.new()
			anchor.name = surface.group
			parent.add_child(anchor)
			if surface.group != "Thumb":
				var pad := Node3D.new()
				pad.name = "Knuckle"
				anchor.add_child(pad)
				anchor = pad
		var piece := MeshInstance3D.new()
		piece.name = surface.name
		piece.mesh = surface.mesh
		piece.material_override = surface.material
		piece.set_meta("slot", slot)
		anchor.add_child(piece)
		# FighterShell uses a unit cube for a hand. Elbow positions stay fixed.
		piece.scale = Vector3.ONE / GLOVE_WIDTH if link.begins_with("Fist") else Vector3(width, 1., width)
	if link == "Head":
		glow(parent, slot)


# Additive spill stays on the visor and follows the same faults as the lenses.
static var spill: QuadMesh
static var glow_paint: StandardMaterial3D


static func glow(head: Node3D, slot: int) -> void:
	if not spill:
		var texture := GradientTexture2D.new()
		texture.width = 128
		texture.height = 128
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(.5, .5)
		texture.fill_to = Vector2(1., .5)
		texture.gradient = Gradient.new()
		texture.gradient.offsets = PackedFloat32Array([0., .3, .56, 1.])
		texture.gradient.colors = PackedColorArray([
			Color.WHITE, Color(1., 1., 1., .62), Color(1., 1., 1., .16), Color.TRANSPARENT
		])
		spill = QuadMesh.new()
		spill.size = Vector2(.21, .16)
		glow_paint = StandardMaterial3D.new()
		glow_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow_paint.albedo_texture = texture
		glow_paint.albedo_color = Color("#ff38c7")
	for big in [true, false]:
		var halo := MeshInstance3D.new()
		halo.name = "Glow" if big else "GlowCluster"
		halo.mesh = spill
		halo.material_override = glow_paint
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.set_meta("slot", slot)
		head.add_child(halo)
		halo.rotation.y = PI / 2.
		halo.position = Vector3(.162, .003, -.05 if big else .04)
		if not big:
			halo.scale = Vector3(.62, .55, 1.)
