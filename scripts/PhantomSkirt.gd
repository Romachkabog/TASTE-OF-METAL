extends Node3D

# Ten damped pendulums in pelvis space. The thighs can lift the plates,
# but accessory contacts never apply impulses to the fighting bodies.
const B = preload("res://scripts/BalanceConfig.gd")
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
var slim := [false, false]
var angles := PackedFloat32Array()
var rates := PackedFloat32Array()
var hinges: Array[Node3D] = []
var last_velocity := Vector3.ZERO


func _init() -> void:
	name = "Skirt"
	for side in ["L", "R"]:
		for panel in PANELS:
			var hinge := Node3D.new()
			hinge.name = panel + side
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
			var hip := leg.origin + leg.basis.y * (B.SEGMENT * .5)
			# Ignore a separated chain, including debris still visible on the tape.
			attached = hip.distance_to(socket) < .105
		if attached:
			if slim_leg:
				# Interpolate the centres of the two ends of the armoured thigh.
				var lateral := leg.basis.z * signf(socket.z)
				leg.origin -= lateral * (INSET + .021) * .5
				leg.basis.y -= lateral * (INSET - .021) / B.SEGMENT
			# The straps can slide up the waistband as the knee rises.
			var pitch := atan2(-leg.basis.y.dot(outward), leg.basis.y.y)
			slide = smoothstep(.63, 1.26, pitch) * .055
			pivot.y += slide
			# Tangent of each circular section as seen from the hinge. Take the
			# outermost tangent so even a fast kick cannot tunnel through the plate.
			for section: Vector2 in profile:
				var p := leg.origin + leg.basis.y * (B.SEGMENT * .5 - section.x) - pivot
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
				var p := leg.origin + leg.basis.y * (B.SEGMENT * .5 - section.x) - pivot
				shift = maxf(shift, p.dot(normal) + section.y)
		var translation := pivot - rotation_basis * (pivot - Vector3.UP * slide) + shift * normal
		hinges[i].transform = Transform3D(rotation_basis, translation)


func playback(left: Node3D, right: Node3D, data: PackedFloat32Array, a: int, b: int, t: float) -> void:
	for i in angles.size():
		angles[i] = lerpf(data[a * angles.size() + i], data[b * angles.size() + i], t)
	step(left, right, 0., Vector3.ZERO)
