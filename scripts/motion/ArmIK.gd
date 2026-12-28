# Two rigid links. Goal is relative to the shoulder in pelvis space.
extends RefCounted

var yaw := 0.
var bend := 0.
var pitch := 0.


func solve(goal: Vector3, a: float, b: float) -> void:
	yaw = clampf(atan2(-goal.z, goal.x), -.98, .98)
	var cosine := (goal.length_squared() - a * a - b * b) / (2. * a * b)
	bend = clampf(acos(clampf(cosine, -1., 1.)), .025, 2.52)
	var elevation := atan2(goal.y, Vector2(goal.x, goal.z).length())
	pitch = elevation + PI / 2. - atan2(b * sin(bend), a + b * cos(bend))
