extends "res://scripts/ArmourHinges.gd"

# Ten damped pendulums in pelvis space. The thighs can lift the plates,
# but accessory contacts never apply impulses to the fighting bodies.
const PANELS := ["Front", "Side", "Back", "Apron", "Rear"]
const RADII := [.133, .089, .133, .098, .098]
const DIRECTIONS := [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT,
		Vector3(1., 0., -1.), Vector3(-1., 0., -1.)]
const FLARE := .05993 # atan(0.06), minimum slope of the inner liner
const MAX_OPEN := 1.48
# Axial distance from hip and conservative radius including thigh armour.
const MIXED_PROFILE := [Vector2(.025, .09), Vector2(.137, .102), Vector2(.21, .134),
		Vector2(.42, .146), Vector2(.50, .127)]
const PHANTOM_PROFILE := [Vector2(.025, .076), Vector2(.137, .085), Vector2(.21, .111),
		Vector2(.42, .116), Vector2(.50, .106)]
# Armour sits 28 mm inside the hip joint, 21 mm inside the knee.
const INSET := .028
var segment := B.SEGMENT
var slim := [false, false]


func _init() -> void:
	var names := []
	for side in ["L", "R"]:
		for panel in PANELS:
			names.append(panel + side)
	setup(names)


func step(left: Node3D, right: Node3D, dt: float, gravity: Vector3) -> void:
	var inverse := get_parent_node_3d().transform.affine_inverse()
	for i in hinges.size():
		var panel := i % PANELS.size()
		var is_left := i < PANELS.size()
		var thigh := left if is_left else right
		var slim_leg: bool = slim[0 if is_left else 1]
		var profile := PHANTOM_PROFILE if slim_leg else MIXED_PROFILE
		var outward: Vector3 = DIRECTIONS[panel].normalized()
		if not is_left:
			outward.z *= -1.
		var socket := Vector3(0., 0., (-1. if is_left else 1.) * B.HIP_SPAN)
		var pivot: Vector3 = socket + Vector3.UP * .042 + outward * RADII[panel]
		pivot.z -= signf(socket.z) * INSET
		var axis := outward.cross(Vector3.UP)
		var angle := angles[i]
		if dt > 0.:
			# Uniform 28 cm plate, a torsion spring and viscous hinge friction.
			var tangent := outward * cos(angle + FLARE) + Vector3.UP * sin(angle + FLARE)
			rates[i] += (5.36 * gravity.dot(tangent) - 48. * angle - 10. * rates[i]) * dt
			angle += rates[i] * dt
		var limit := 0.
		var shift := 0.
		var slide := 0.
		var leg := Transform3D.IDENTITY
		var attached := thigh != null and thigh.visible
		if attached:
			leg = inverse * thigh.transform
			var hip := leg.origin + leg.basis.y * (segment * .5)
			# Ignore a separated chain, including debris still visible on the tape.
			attached = hip.distance_to(socket) < .105
		if attached:
			if slim_leg:
				# Interpolate the centres of the two ends of the armoured thigh.
				var lateral := leg.basis.z * signf(socket.z)
				leg.origin -= lateral * (INSET + .021) * .5
				leg.basis.y -= lateral * (INSET - .021) / segment
			# The straps can slide up the waistband as the knee rises.
			var pitch := atan2(-leg.basis.y.dot(outward), leg.basis.y.y)
			slide = smoothstep(.63, 1.26, pitch) * .055
			pivot.y += slide
			# Tangent of each circular section as seen from the hinge. Take the
			# outermost tangent so even a fast kick cannot tunnel through the plate.
			for section: Vector2 in profile:
				var p := leg.origin + leg.basis.y * (segment * .5 - section.x * (segment / B.SEGMENT)) - pivot
				var v := Vector2(-p.y, p.dot(outward))
				if v.y + section.y <= 0.:
					continue
				var reach := asin(minf(section.y / maxf(v.length(), .001), 1.))
				limit = maxf(limit, v.angle() + reach - FLARE)
			# Beyond the tangent point a strap slides instead of flipping the guard.
			limit = minf(limit, maxf(.0, pitch + .025))
		limit = minf(limit, MAX_OPEN)
		if angle < limit or angle > MAX_OPEN:
			rates[i] = 0.
		angle = clampf(angle, limit, MAX_OPEN)
		angles[i] = angle
		var rotation_basis := Basis(axis, angle)
		var normal := rotation_basis * (outward * cos(FLARE) + Vector3.UP * sin(FLARE))
		if attached:
			# Short travel in the suspension slots when a raised thigh reaches
			# the hinge itself and rotation alone no longer provides clearance.
			for section: Vector2 in profile:
				var p := leg.origin + leg.basis.y * (segment * .5 - section.x * (segment / B.SEGMENT)) - pivot
				shift = maxf(shift, p.dot(normal) + section.y)
		var translation := pivot - rotation_basis * (pivot - Vector3.UP * slide) + shift * normal
		hinges[i].transform = Transform3D(rotation_basis, translation)
