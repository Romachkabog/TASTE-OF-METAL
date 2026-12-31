extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const Rack = Rig.Rack
const B = preload("res://scripts/BalanceConfig.gd")

var zone := &""
var impulse := 0.0
var contact_impulse := 0.0
var contact_slip := 0.
var contact_direction := Vector3.ZERO
var drive := Vector3.ZERO
# Actual load on the receiver in world axes, separate from the scoring zone.
var push_vector := Vector3.ZERO
var turn_vector := Vector3.ZERO
var receiver: RigidBody3D
var receiver_shape := -1
var source: RigidBody3D
var head_attack := false
var ram := false
var kick := false
var resolved := false
var damage := 0
var recoil_damage := 0
var blocked := false
var impact := Vector3.ZERO
var striking_zone: StringName
var loads: Array[LoadPoint] = []


class LoadPoint:
	var body: RigidBody3D
	var point: Vector3
	var push: Vector3


func record_load(origin: Vector3, point: Vector3, push: Vector3) -> void:
	push_vector += push
	turn_vector += (point - origin).cross(push)


# Select the strongest zone, and the strongest contact within it for the actuator.
func sample(attacker: Rig, defender: Rig) -> bool:
	if zone != &"" or not attacker.can_hit():
		return false
	head_attack = Rig.Punch.uses_head(attacker.technique)
	kick = attacker.kicking
	ram = attacker.technique == Rig.Punch.RAM
	var forward := attacker.pelvis.global_basis.x
	var closing := 0.
	if ram:
		forward = forward.slide(Vector3.UP).normalized()
		if not attacker.committed or attacker.yielding or attacker.shoulder_entry < .5:
			return false
		var approach := attacker.chassis_velocity().dot(forward)
		closing = minf(approach, approach - defender.chassis_velocity().dot(forward))
		if approach < B.RAM_MIN_SPEED or closing < B.RAM_MIN_CLOSING:
			return false
	var straight := (
		attacker.power_stroke() and attacker.technique in [Rig.Punch.STRAIGHT, Rig.Punch.STEP_JAB]
	)
	var knee := attacker.technique == Rig.Punch.KNEE
	var lariat := attacker.technique == Rig.Punch.LARIAT
	var link := "Arm" if ram else ("Foot" if kick else "Fore")
	if knee:
		link = "Thigh"
	var striker: RigidBody3D = attacker.get_node("Head" if head_attack else link + attacker.hand)
	var state := PhysicsServer3D.body_get_direct_state(striker.get_rid())
	push_vector = Vector3.ZERO
	turn_vector = Vector3.ZERO
	var totals := {}
	var contacts := {}
	var strengths := {}
	for i in state.get_contact_count():
		var body := state.get_contact_collider_object(i) as RigidBody3D
		if not body or body.get_parent() != defender:
			continue
		var part := defender.hit_zone(body)
		if part == &"":
			continue
		if ram:
			if (
				state.get_contact_local_normal(i).dot(forward) > -B.RAM_ALIGNMENT
				or striker.to_local(state.get_contact_local_position(i)).y < .035
			):
				continue
		elif knee:
			if striker.to_local(state.get_contact_local_position(i)).y > -attacker.leg_segment * .26:
				continue
		elif not lariat and not head_attack and not kick:
			var owner_id := striker.shape_find_owner(state.get_contact_local_shape(i))
			if striker.shape_owner_get_owner(owner_id).name != &"Glove":
				continue
		var normal := state.get_contact_local_normal(i)
		# A straight has to drive into the surface. A sliding wrist or
		# the descending edge of a missed jab keeps its Jolt contact only.
		if straight and normal.dot(forward) > -B.STRAIGHT_ALIGNMENT:
			continue
		if head_attack:
			# Reject a blow to the back of the helmet or a passive brush.
			if (
				normal.dot(forward) > -.22
				or (
					(state.get_contact_local_position(i) - striker.global_position).dot(forward)
					< .035
				)
			):
				continue
		var strength := absf(state.get_contact_impulse(i).dot(normal))
		record_load(defender.pelvis.global_position, state.get_contact_local_position(i), -normal * strength)
		totals[part] = totals.get(part, 0.0) + strength
		if strength > strengths.get(part, 0.):
			contacts[part] = i
			strengths[part] = strength
	select_contact(attacker, totals)
	if zone == &"":
		return false
	var index: int = contacts[zone]
	impact = state.get_contact_local_position(index)
	receiver = state.get_contact_collider_object(index)
	receiver_shape = state.get_contact_collider_shape(index)
	# Sample the same contact that won the hit, before either rig applies
	# follow-through. Point velocities include rotation of both parts.
	if attacker.technique in [Rig.Punch.STRAIGHT, Rig.Punch.STEP_JAB] and (receiver == defender.torso or zone == &"Head"):
		var relative := state.get_contact_local_velocity_at_position(index)
		relative -= state.get_contact_collider_velocity_at_position(index)
		contact_slip = relative.slide(state.get_contact_local_normal(index)).length()
	source = striker
	contact_impulse = impulse
	contact_direction = -state.get_contact_local_normal(index)
	striking_zone = (
		&"Head" if head_attack else StringName(("Leg" if kick else "Arm") + attacker.hand)
	)
	blocked = (
		(defender.guarding or defender.running or defender.kicking)
		and zone in [&"ArmL", &"ArmR"]
		and defender.working(zone)
	)
	# Releasing trapped arms switches off their drives, not the neck servo.
	if attacker.dueling and attacker.kit and (head_attack or not attacker.yielding):
		var direction := contact_direction
		if ram:
			# The legs drive horizontally. Don't launch a rival off a sloped guard.
			var mass := (
				attacker.total_mass
				* defender.total_mass
				/ (attacker.total_mass + defender.total_mass)
			)
			var budget := minf(B.RAM_LIMIT, mass * closing * B.RAM_TRANSFER)
			var thrust := minf(budget, contact_impulse * B.RAM_DRIVE) * direction.dot(forward)
			drive = (
				forward
				* thrust
				* attacker.drive_rate(striking_zone)
				* (B.RAM_GUARD if blocked else 1.)
			)
		else:
			drive = direction * limb_drive(attacker)
		impulse += drive.length()
		if totals.size() > 1 and not (ram or head_attack) and attacker.spread_drive():
			distribute(state, totals, contacts, minimum_contact(attacker))
	return true


# Keep the original scoring zone and actuator budget. Jolt already applied
# the collision at each surface, so only apportion the additional drive.
func distribute(
	state: PhysicsDirectBodyState3D, totals: Dictionary, contacts: Dictionary, minimum: float
) -> void:
	var sum := 0.
	for part in totals:
		if totals[part] >= minimum:
			sum += totals[part]
	if sum <= contact_impulse:
		return
	var budget := drive.length()
	drive = Vector3.ZERO
	for part in totals:
		if totals[part] < minimum:
			continue
		var index: int = contacts[part]
		var load := LoadPoint.new()
		load.body = state.get_contact_collider_object(index)
		load.point = state.get_contact_local_position(index)
		load.push = -state.get_contact_local_normal(index) * (budget * totals[part] / sum)
		loads.append(load)
		drive += load.push


func limb_drive(attacker: Rig) -> float:
	var factor := B.JAB_DRIVE if attacker.hand == attacker.lead_hand else B.CROSS_DRIVE
	if (
		attacker.technique
		in [
			Rig.Punch.HOOK,
			Rig.Punch.CHECK_HOOK,
			Rig.Punch.OVERHAND,
			Rig.Punch.UPPERCUT,
			Rig.Punch.LARIAT
		]
	):
		factor = B.ARC_DRIVE
	if kick:
		factor = B.KICK_DRIVE
	elif head_attack:
		factor = B.HEAD_DRIVE
	elif attacker.technique == Rig.Punch.RETREAT:
		factor = .86
	elif attacker.technique in [Rig.Punch.RUSH, Rig.Punch.SUPERMAN]:
		factor = B.CROSS_DRIVE
	if not head_attack and not kick and not blocked and zone != &"Head":
		factor += B.BODY_DRIVE
	var limit := B.MAX_DRIVE_IMPULSE * attacker.drive_rate(striking_zone)
	return minf(limit, contact_impulse * factor)


# Sample both attackers before resolving either side of a simultaneous exchange.
func resolve(attacker: Rig, defender: Rig) -> void:
	if resolved or zone == &"" or attacker.connected:
		return
	resolved = true
	# Jolt already delivered the collision. Only add the paired follow-through.
	if not loads.is_empty() or not drive.is_zero_approx():
		# A braced shoulder transmits load through the chassis. Split the
		# same pair of impulses at the contact point, conserving recoil.
		var frame := drive * B.RAM_FRAME_SHARE if ram and not blocked else Vector3.ZERO
		if not frame.is_zero_approx():
			defender.torso.apply_impulse(frame, impact - defender.torso.global_position)
			attacker.torso.apply_impulse(-frame, impact - attacker.torso.global_position)
		# The piston adds paired knockback only. HP and judges use the
		# original impact, so a push cannot buy extra score or a knockdown.
		var gain := 1.
		if (
			not (blocked or kick or ram or head_attack)
			and attacker.working(striking_zone)
			and attacker.modules.has(striking_zone, Rig.Rack.PUSH)
		):
			gain = 1.25
		if loads.is_empty():
			record_load(defender.pelvis.global_position, impact, frame + (drive - frame) * gain)
			transfer(receiver, impact, (drive - frame) * gain)
		else:
			for load in loads:
				record_load(defender.pelvis.global_position, load.point, load.push * gain)
				transfer(load.body, load.point, load.push * gain)
	attacker.connected = true
	attacker.remember(Rig.Outcome.BLOCKED if blocked else Rig.Outcome.LANDED)
	var visor_side := 0.
	if zone == &"Head" and attacker.technique == Rig.Punch.UPPERCUT:
		visor_side = absf(receiver.global_basis.z.dot(contact_direction))
	attacker.contact_response(blocked, source, contact_slip, visor_side, contact_direction)
	var wear_impulse := impulse
	if attacker.dueling and attacker.power_stroke():
		wear_impulse -= maxf(0., impulse - B.ARMOR_YIELD) * (1. - B.ARMOR_WEAR)
	var raw := wear_impulse * (B.MATCH_DAMAGE_FACTOR if attacker.dueling else B.DAMAGE_FACTOR)
	var hand := not (ram or kick or head_attack) and attacker.working(striking_zone)
	var received := raw
	if blocked:
		var cost := B.MATCH_BLOCK_COST if defender.dueling else B.BLOCK_COST
		if defender.modules.slots[0] == Rack.READ:
			cost = maxf(0., cost - 4.)
		if hand and attacker.modules.has(striking_zone, Rack.BREAKER):
			cost += 7.
		if defender.modules.has(zone, Rack.PARRY):
			received *= .50
		if defender.kit and defender.guarding and defender.stamina < cost:
			defender.energy.cover(cost - defender.stamina)
		defender.spend(cost)
		if defender.dueling:
			defender.regen_delay = B.DEFENSE_REGEN_DELAY
	elif not defender.dueling or zone in [&"Head", &"Torso"] or impulse >= 24.:
		defender.stagger = B.STAGGER_TIME
		if defender.dueling:
			defender.recoil_side = drive.normalized().dot(defender.pelvis.global_basis.z)
			var response := 1. if zone in [&"Head", &"Torso"] else .53
			defender.shock = response * minf(impulse * B.MATCH_SHOCK_PER_IMPULSE, B.MAX_MATCH_SHOCK)
		else:
			defender.shock = minf(impulse * B.SHOCK_PER_IMPULSE, B.MAX_SHOCK)
	# Specialty effects follow the actual contact. They do not create a
	# hit, amplify recoil damage, or award the attacker points on a block.
	if not blocked:
		if kick:
			received *= 1. + .10 * attacker.powered_legs(Rack.PISTON)
		elif hand:
			if attacker.modules.has(striking_zone, Rack.FLOW):
				attacker.stamina = minf(100., attacker.stamina + 5.)
			elif attacker.modules.has(striking_zone, Rack.PULSE):
				defender.spend(5.)
			elif zone == &"Torso" and attacker.modules.has(striking_zone, Rack.DRILL):
				received *= 1.15
	damage = defender.apply_damage(zone, received * (B.BLOCK_DAMAGE if blocked else 1.0))
	var wear := B.BLOCK_RECOIL if blocked else B.ARMOR_RECOIL
	if attacker.modules.has(striking_zone, Rig.Rack.DAMPER) and attacker.working(striking_zone):
		wear *= .60
	recoil_damage = attacker.apply_damage(
		striking_zone, raw * (B.HEAD_RECOIL if head_attack else wear)
	)


func transfer(body: RigidBody3D, point: Vector3, push: Vector3) -> void:
	body.apply_impulse(push, point - body.global_position)
	source.apply_impulse(-push, point - source.global_position)


func minimum_contact(attacker: Rig) -> float:
	# A brush against a passing forearm should neither end the stroke
	# nor earn a point. Later contact must still pass the same physical test.
	var threshold := (
		B.MIN_KICK_CONTACT
		if attacker.dueling and kick
		else (B.MIN_HAND_CONTACT if attacker.dueling and not head_attack else B.MIN_IMPULSE)
	)
	if ram:
		# The shoulder has to drive through the surface, never score a sliding brush.
		threshold = B.MIN_HAND_CONTACT * clampf(sqrt(attacker.total_mass / 114.), .85, 1.2)
	return threshold


func select_contact(attacker: Rig, totals: Dictionary) -> void:
	var threshold := minimum_contact(attacker)
	for part in totals:
		if totals[part] > impulse and totals[part] >= threshold:
			zone = part
			impulse = totals[part]
