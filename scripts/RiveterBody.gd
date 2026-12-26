extends RefCounted

# Imported meshes are link-local. Blender's scene positions are for inspection only.
# Keep shared resources, never a second rig or an unattached node.
static var links := {}
const TINT := {
	"Gunmetal": Color("#716965"), "Plate": Color("#afa39a"),
	"Patch": Color("#ecdbc2"), "Stencil": Color("#fff1d2")
}


static func prepare() -> void:
	var model := load("res://art/riveter/body.glb") as PackedScene
	var source := model.instantiate()
	for node: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var id := String(node.name).split("_")
		var mat := node.get_active_material(0).duplicate() as StandardMaterial3D
		if TINT.has(id[1]):
			mat.albedo_color = TINT[id[1]]
		if not links.has(id[0]):
			links[id[0]] = []
		links[id[0]].append({"mesh": node.mesh, "material": mat, "zone": id[1]})
	source.free()


static func fit(parent: Node3D, link: String, slot: int, mirror := false) -> void:
	if links.is_empty():
		prepare()
	if mirror:
		link += "L"
	for surface in links[link]:
		var piece := MeshInstance3D.new()
		piece.name = link + "_" + surface.zone
		piece.mesh = surface.mesh
		piece.material_override = surface.material
		piece.set_meta("slot", slot)
		parent.add_child(piece)
