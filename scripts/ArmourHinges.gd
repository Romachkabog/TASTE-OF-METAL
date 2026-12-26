extends Node3D

# Common hinge lifecycle for live fighters, studio poses and tape playback.
const B = preload("res://scripts/BalanceConfig.gd")
var angles := PackedFloat32Array()
var rates := PackedFloat32Array()
var hinges: Array[Node3D] = []
var last_velocity := Vector3.ZERO


func setup(panels: Array) -> void:
	name = "Skirt"
	for id in panels:
		var hinge := Node3D.new()
		hinge.name = id
		hinges.append(hinge)
		add_child(hinge)
	angles.resize(hinges.size())
	rates.resize(hinges.size())
	process_physics_priority = -10


func _ready() -> void:
	# Godot enables callbacks when a script enters the tree. Replay links
	# use plain Node3D parents and must only move on a tape sample.
	set_physics_process(get_parent() is RigidBody3D)


func start() -> void:
	var pelvis := get_parent() as RigidBody3D
	last_velocity = pelvis.linear_velocity
	var rig := pelvis.get_parent()
	align(rig.get_node_or_null("ThighL"), rig.get_node_or_null("ThighR"))
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	var pelvis := get_parent() as RigidBody3D
	var rig := pelvis.get_parent()
	var accel := (pelvis.linear_velocity - last_velocity) / dt
	last_velocity = pelvis.linear_velocity
	var gravity := pelvis.global_basis.inverse() * (Vector3.DOWN * B.GRAVITY - accel.limit_length(22.))
	step(rig.get_node_or_null("ThighL"), rig.get_node_or_null("ThighR"), dt, gravity)


# Preview rigs are discarded once their geometry has been reparented.
func align(left: Node3D, right: Node3D) -> void:
	set_physics_process(false)
	angles.fill(0.)
	rates.fill(0.)
	step(left, right, 0., Vector3.DOWN * B.GRAVITY)


static func preview(model: Node3D) -> void:
	var skirt := model.get_node_or_null("Pelvis/Skirt")
	if skirt:
		skirt.align(model.get_node_or_null("ThighL"), model.get_node_or_null("ThighR"))


func step(_left: Node3D, _right: Node3D, _dt: float, _gravity: Vector3) -> void:
	pass


func playback(left: Node3D, right: Node3D, data: PackedFloat32Array, a: int, b: int, t: float) -> void:
	for i in angles.size():
		angles[i] = lerpf(data[a * angles.size() + i], data[b * angles.size() + i], t)
	step(left, right, 0., Vector3.ZERO)
