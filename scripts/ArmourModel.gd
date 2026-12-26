extends RefCounted

# Blender rigid links use local coordinates. Cache resources per model, while
# keeping individual meshes, slot tags and wear overrides on each fighter.
var path: String
var glove_width: float
var tints: Dictionary
var links := {}
var spill: QuadMesh
var glow_paint: StandardMaterial3D


func _init(asset: String, glove: float, colours := {}) -> void:
	path = asset
	glove_width = glove
	tints = colours


func prepare() -> void:
	var model := load(path) as PackedScene
	var source := model.instantiate()
	for node: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var id := String(node.name).split("_")
		var mat := node.get_active_material(0).duplicate() as StandardMaterial3D
		if tints.has(id[1]):
			mat.albedo_color = tints[id[1]]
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


func fit(parent: Node3D, link: String, slot: int, width := 1., groups: Node3D = null, size := Vector3.ONE) -> void:
	if links.is_empty():
		prepare()
	for surface in links[link]:
		var anchor := parent
		if groups and surface.group != "":
			anchor = groups.get_node(surface.group)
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
		piece.scale = Vector3.ONE / glove_width if link.begins_with("Fist") else Vector3(width, 1., width) * size

# Additive spill follows the same wear and faults as the unshaded lenses.
func glow(head: Node3D, slot: int, colour: Color, at: Vector3, size: Vector2, id: String) -> void:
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
		spill.size = Vector2.ONE
		glow_paint = StandardMaterial3D.new()
		glow_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow_paint.albedo_texture = texture
		glow_paint.albedo_color = colour
	var halo := MeshInstance3D.new()
	halo.name = id
	halo.mesh = spill
	halo.material_override = glow_paint
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.set_meta("slot", slot)
	head.add_child(halo)
	halo.rotation.y = PI / 2.
	halo.position = at
	halo.scale = Vector3(size.x, size.y, 1.)
