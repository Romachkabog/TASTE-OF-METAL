extends SceneTree

const ClipPose = preload("res://scripts/motion/ClipPose.gd")
const Posture = preload("res://scripts/motion/Posture.gd")
const Mixer = preload("res://scripts/motion/PoseMixer.gd")
const Jab = preload("res://scripts/motion/JabMotion.gd")
const ArmIK = preload("res://scripts/motion/ArmIK.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var mixer := Mixer.new()
	var base := Basis.IDENTITY
	var first := {&"Head": Basis(Vector3.BACK, 1.), &"ArmR": Basis(Vector3.UP, .7)}
	mixer.push(first, {&"Head": .5}, .8)
	mixer.push({&"Head": base}, {&"Head": 1., &"FootR": 1.}, .5)
	check(mixer.rotation(&"Head", base).is_equal_approx(Basis(Vector3.BACK, .2)), "Layer order")
	check(mixer.rotation(&"ArmR", base) == base, "Unmasked arm")
	check(mixer.rotation(&"FootR", base) == base, "Missing bone")
	check(is_equal_approx(mixer.hinge(&"Head", 0., 0., 0., .5), .1), "Hinge limits")
	mixer.clear()
	check(mixer.rotation(&"Head", base) == base, "Interrupted pose")
	mixer.push({&"Head": Basis(Vector3.UP, .4)}, {&"Head": 1.}, .5, true)
	var turned := Basis(Vector3.BACK, .7)
	check(mixer.rotation(&"Head", turned).is_equal_approx(turned * Basis(Vector3.UP, .2)), "Local offset")
	mixer.clear()
	mixer.push(first, {&"Head": 1.}, 1., true)
	check(is_equal_approx(mixer.hinge(&"Head", .6, .2, 0., .7), .9), "Offset hinge limit")
	mixer.clear()
	var posture := Posture.new()
	posture.request = Vector2(1., 1.)
	posture.apply(mixer, true, 1., 1. / 120.)
	check(is_equal_approx(posture.current.length(), Posture.RATE / 120.), "Offset rate")
	check(mixer.rotation(&"ArmR", turned) == turned, "Posture changed the striking arm")
	mixer.clear()
	posture.apply(mixer, true, 0., 1. / 120.)
	check(is_equal_approx(posture.influence, .25 + 5. / 120.), "Abrupt release")
	mixer.clear()
	posture.apply(mixer, false, 0., 1. / 120.)
	check(mixer.count == 0 and posture.request == Vector2.ZERO, "Posture after interruption")
	var pose := ClipPose.new()
	pose.bind(root, Jab.SCENE, Jab.SKELETON, &"")
	pose.sample(0.)
	check(pose.root_delta == Vector3.ZERO, "Initial sample")
	pose.sample(.3)
	check(pose.root_delta.x > 0., "Forward step")
	pose.sample(.2)
	check(pose.root_delta == Vector3.ZERO, "Rewind")
	pose.sample(.3, true)
	check(pose.root_delta == Vector3.ZERO, "Restart")
	pose.sample(10.)
	check(pose.time == pose.length, "Clip end")
	var arm := ArmIK.new()
	arm.solve(Vector3(10., 0., 0.), .4, .3)
	check(is_equal_approx(arm.bend, .025), "Beyond reach")
	arm.solve(Vector3.ZERO, .4, .3)
	check(is_equal_approx(arm.bend, 2.52) and is_finite(arm.pitch), "Folded arm")
	print("PoseCheck failures ", failures)
	quit(int(failures > 0))
