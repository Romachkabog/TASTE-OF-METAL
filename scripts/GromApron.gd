extends "res://scripts/ArmourHinges.gd"

# A centre guard is shared by both legs. Each of the two eight-lame stacks
# swings as a unit, driven by whichever attached thigh reaches it first.
const FLARE := .05993
const MAX_OPEN := 1.48
const PROFILE := [Vector2(0., .126), Vector2(.125, .14), Vector2(.24, .151),
		Vector2(.37, .14), Vector2(.49, .143)]
const BARON_PROFILE := PROFILE + [Vector2(.49, .18)]
var segment := B.SEGMENT
var baron_leg := [false, false]


func _init() -> void:
	setup(["Front", "Back"])


func step(left: Node3D, right: Node3D, dt: float, gravity: Vector3) -> void:
	var inverse := get_parent_node_3d().transform.affine_inverse()
	var legs: Array[Transform3D] = []
	var profiles := []
	for thigh: Node3D in [left, right]:
		if not thigh or not thigh.visible:
			continue
		var leg := inverse * thigh.transform
		# Profile coordinates are in the original 49 cm mesh space.
		leg.basis.y *= segment / B.SEGMENT
		var hip := leg.origin + leg.basis.y * (B.SEGMENT * .5)
		var socket := Vector3(0., 0., -B.HIP_SPAN if thigh == left else B.HIP_SPAN)
		if hip.distance_to(socket) < .105:
			legs.append(leg)
			profiles.append(BARON_PROFILE if baron_leg[0 if thigh == left else 1] else PROFILE)
	for i in 2:
		var outward := Vector3.RIGHT if i == 0 else Vector3.LEFT
		var pivot := outward * .154 + Vector3.UP * .04
		var angle := angles[i]
		if dt > 0.:
			var tangent := outward * cos(angle + FLARE) + Vector3.UP * sin(angle + FLARE)
			rates[i] += (3.4 * gravity.dot(tangent) - 36. * angle - 9. * rates[i]) * dt
			angle += rates[i] * dt
		# Find the tangent to the thigh profile in the plane of rotation.
		var limit := 0.
		for j in legs.size():
			var leg := legs[j]
			for section: Vector2 in profiles[j]:
				var p := leg.origin + leg.basis.y * (B.SEGMENT * .5 - section.x) - pivot
				var v := Vector2(-p.y, p.dot(outward))
				if v.y + section.y > 0.:
					var reach := asin(minf(section.y / maxf(v.length(), .001), 1.))
					limit = maxf(limit, v.angle() + reach - FLARE)
		limit = minf(limit, MAX_OPEN)
		if angle < limit or angle > MAX_OPEN:
			rates[i] = 0.
		angle = clampf(angle, limit, MAX_OPEN)
		angles[i] = angle
		var rotation_basis := Basis(outward.cross(Vector3.UP), angle)
		var normal := rotation_basis * (outward * cos(FLARE) + Vector3.UP * sin(FLARE))
		# A slotted mount allows short travel at the hinge during deep bends.
		var shift := 0.
		for j in legs.size():
			var leg := legs[j]
			for section: Vector2 in profiles[j]:
				var p := leg.origin + leg.basis.y * (B.SEGMENT * .5 - section.x) - pivot
				shift = maxf(shift, p.dot(normal) + section.y)
		hinges[i].transform = Transform3D(rotation_basis, pivot - rotation_basis * pivot + shift * normal)
