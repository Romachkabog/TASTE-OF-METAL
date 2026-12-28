# A hidden AnimationTree supplies local joint goals, never rigid body transforms.
extends RefCounted

var skeleton: Skeleton3D
var tree: AnimationTree
var length := 0.
var time := 0.
var root_position := Vector3.ZERO
var root_delta := Vector3.ZERO
var rotations: Dictionary[StringName, Basis] = {}
var axes: Array[Basis] = []
var root_index := -1
var sampled := false


func bind(parent: Node, scene: PackedScene, path: NodePath, clip: StringName) -> void:
	var model := scene.instantiate() as Node3D
	parent.add_child(model)
	model.hide()
	skeleton = model.get_node(path)
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	var track := AnimationNodeAnimation.new()
	track.animation = clip if clip != &"" else player.get_animation_list()[0]
	length = player.get_animation(track.animation).length
	var graph := AnimationNodeBlendTree.new()
	graph.add_node("source", track)
	graph.add_node("phase", AnimationNodeTimeSeek.new())
	graph.connect_node("phase", 0, "source")
	graph.connect_node("output", 0, "phase")
	tree = AnimationTree.new()
	tree.tree_root = graph
	tree.anim_player = ^"../AnimationPlayer"
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(tree)
	tree.active = true
	root_index = skeleton.find_bone("Pelvis")
	for i in skeleton.get_bone_count():
		axes.append(skeleton.get_bone_global_rest(i).basis.orthonormalized())


func sample(seconds: float, restart := false) -> void:
	var previous := time
	time = clampf(seconds, 0., length)
	tree.set("parameters/phase/seek_request", time)
	tree.advance(0.)
	var root := skeleton.get_bone_pose_position(root_index)
	root_delta = root - root_position if sampled and not restart and time > previous else Vector3.ZERO
	root_position = root
	sampled = true
	for i in axes.size():
		var delta := skeleton.get_bone_rest(i).basis.inverse() * Basis(skeleton.get_bone_pose_rotation(i))
		var rest := axes[i]
		rotations[skeleton.get_bone_name(i)] = (rest * delta * rest.inverse()).orthonormalized()
