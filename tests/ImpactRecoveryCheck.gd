# Main, one commanded strike. Keep the two brains out of the aiming test,
# then let the match handle the actual landing, count and return to play.
extends "res://tests/ImpactCheck.gd"

const Height = preload("res://scripts/HeightRig.gd")
const Rails = preload("res://scripts/RingPhysics.gd")
const Punch = Rig.Punch


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://recovery-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_physics_process(false)
	ring.set_process(false)
	paused = false
	var heavy := await exchange("push", 4, 0, Punch.KICK, 1.08)
	var equal := await exchange("even", 2, 2, Punch.KICK, 1.08)
	var light := await exchange("hold", 0, 4, Punch.KICK, 1.08)
	check(heavy > equal and equal > light and light > .05, "Incorrect order of displacement")
	await exchange("body", 4, 0, Punch.STRAIGHT, .94)
	await exchange("step", 4, 0, Punch.STRAIGHT, .94, -.85)
	await exchange("rope", 4, 0, Punch.STRAIGHT, .94)
	await exchange("upper", 4, 0, Punch.UPPERCUT, .90)
	await exchange("upper_rope", 4, 0, Punch.UPPERCUT, .90)
	await exchange("brush", 0, 4, Punch.HOOK, .86)
	await exchange("glance", 0, 4, Punch.KICK, 1.32)
	await exchange("shock", 4, 0, Punch.STRAIGHT, 1.02)
	ring.free()
	quit(int(failed))


func exchange(label: String, p: int, q: int, kind: int, gap: float, pace := 0.) -> float:
	ring.judge.phase = ring.Phase.READY
	for i in 2:
		var kit := Rig.Kit.new()
		kit.models.fill(p if i == 0 else q)
		ring.loadouts[i].kit = kit
	ring.prepare()
	var a: Height = ring.rig
	var b: Height = ring.rival
	if label == "push":
		a.modules = Rig.Rack.new(a.kit)
		check(a.modules.put(8, Rig.Rack.ANCHOR), "Missing anchor socket on kicking foot")
	b.position.x = Rails.distance(1) - .39 if label.ends_with("rope") else gap * .5
	a.position.x = b.position.x - gap
	for i in 80:
		await physics_frame
	ring.match_seed = 22
	ring.tape.begin(ring)
	ring.start_brains()
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var shock := label == "shock"
	var hand := "L" if shock or kind == Punch.UPPERCUT else "R"
	var hit := Hit.new()
	var contact := -1
	var fall := -1
	var landed := -1
	var rise := -1
	var up := -1
	var down := false
	var boots := 0
	var touching := 0
	var glove := Vector3.ZERO
	var previous := Vector3.ZERO
	var plane := Vector3.ZERO
	var slip := 0.
	var ticks := 0
	var pressure := 0.
	var normal := 0.
	var tangent := 0.
	var peak := 0.
	var origin := 0.
	var travel := 0.
	var damage := 0
	var joint := b.motors[0] as HingeJoint3D
	for t in range(-12 if pace else 0, 960):
		if fall < 0:
			b.stride = pace if contact < 0 else 0.
		if t == 0:
			if label == "push":
				check(is_equal_approx(a.leg_support(&"Torso", true), 1.10), "Unloaded anchor before kick")
				check(a.leg_support(&"Head", true) == 1., "Anchor protects the head")
			a.begin_attack(shock, false, hand, b.get_node("Head") if shock else b.torso, kind)
			check(a.attacking, label + " refused")
		if contact < 0 and a.can_hit() and hit.sample(a, b):
			contact = t
			origin = b.pelvis.global_position.x
			boots = int(b.foot_down(b.forward_foot)) + int(b.foot_down(b.rear_foot))
			glove = hit.source.to_local(hit.impact)
			previous = hit.receiver.to_local(hit.impact)
			plane = hit.receiver.global_basis.inverse() * hit.contact_direction
			if label == "push":
				check(a.leg_support(&"Torso", true) == 1., "Anchor braced on the opponent")
			# Use the velocities saved before the solver delivered this contact.
			var relative: Vector3 = ring.collisions.velocity(hit.source, hit.impact)
			relative -= ring.collisions.velocity(hit.receiver, hit.impact)
			normal = relative.dot(hit.contact_direction)
			tangent = relative.slide(hit.contact_direction).length()
		if contact >= 0 and t == contact + touching:
			# Count the first continuous contact of the original bodies.
			# The duration of powered pressure is a different measurement.
			var state := PhysicsServer3D.body_get_direct_state(hit.source.get_rid())
			for j in state.get_contact_count():
				if state.get_contact_collider_object(j) == hit.receiver:
					touching += 1
					var here := hit.receiver.to_local(hit.source.to_global(glove))
					slip += (here - previous).slide(plane).length()
					previous = here
					break
		if fall < 0:
			ring.resolve_impacts()
			a.dynamics.observe(a, b, false, DT)
			b.dynamics.observe(b, a, false, DT)
			if contact == t and contact >= 0:
				damage = ring.judge.damage[0]
				if not shock:
					check(b.upright(), label + " scripted fall")
					check(not b.dynamics.reaction.speed.is_zero_approx(), label + " late response")
			if is_instance_valid(b.dynamics.reaction.boot):
				ticks += 1
				if t > contact:
					pressure += boot_load(hit.source, b)
		else:
			ring._physics_process(DT)
		await physics_frame
		if contact < 0:
			if t >= 100:
				break
			continue
		if t - contact <= 20:
			peak = maxf(peak, b.torso.linear_velocity.length())
		if landed < 0:
			travel = maxf(travel, b.pelvis.global_position.x - origin)
		if fall < 0 and not b.upright():
			fall = t
			check(b.head_shock == shock, label + " wrong cause")
			check(shock or b.pelvis.basis.y.y < Rig.B.FALL_COS, label + " premature fall")
			check(joint.get_flag(HingeJoint3D.FLAG_ENABLE_MOTOR) != shock, label + " wrong drive state")
		if fall >= 0:
			if landed < 0 and b.landed_on_mat():
				landed = t
			down = down or b.phase == Rig.Phase.DOWN
			if rise < 0 and b.phase == Rig.Phase.RISING:
				rise = t
			if b.upright() and ring.judge.phase == ring.Phase.FIGHT:
				up = t
				break
		elif t - contact >= 132:
			break
	check(contact >= 0 and ring.landed == [1, 0] and ring.judge.hits == [1, 0], label + " hit count")
	check(touching > 0, label + " missing solver contact")
	check(damage > 0 and ring.judge.damage[0] == damage, label + " pressure scored twice")
	check(ring.judge.knockdowns == [0, int(shock)] and down == shock, label + " wrong count")
	check(a.upright() and b.upright() and not b.head_shock, label + " no recovery")
	check(not a.pressing and not b.dynamics.reaction.boot and b.released == 0., label + " remained loaded")
	if label in ["push", "even", "hold"]:
		check(ticks >= 12 and pressure > 4. and hit.zone == &"Torso", label + " lost sustained pressure")
	if label == "step":
		check(boots == 1, "Missing single support")
	if label == "brush":
		check(hit.zone in [&"ArmL", &"ArmR"] and hit.contact_impulse < 15., "Expected a light arm contact")
	if label == "glance":
		check(tangent > normal and normal > 0., "Missing glancing contact")
	if kind in [Punch.STRAIGHT, Punch.UPPERCUT] and not shock:
		check(hit.zone == &"Torso" and normal > tangent, label + " glancing body shot")
		check(slip < .10, label + " dragged the glove along the chest")
	if label in ["push", "upper", "shock"]:
		check(fall >= contact and landed > fall and up > rise and rise >= landed, label + " recovery order")
		if not shock:
			check(fall > contact and rise <= landed + 1, label + " waited after landing")
		check(b.foot_down(b.forward_foot) or b.foot_down(b.rear_foot), label + " unsupported rise")
	else:
		check(fall < 0, label + " unnecessary fall")
	print("%s %d>%d %s t%d J%.2f raw%.2f normal%.2f tangent%.2f feet%d touch%d slip%.2fcm loaded%d extra%.2f peak%.2f dx%.3f fall%d mat%d rise%d up%d" % [
		label, p, q, hit.zone, contact, hit.impulse, hit.contact_impulse, normal, tangent,
		boots, touching, slip * 100., ticks, pressure, peak, travel, fall, landed, rise, up])
	return travel


func boot_load(boot: RigidBody3D, b: Rig) -> float:
	var state := PhysicsServer3D.body_get_direct_state(boot.get_rid())
	var load := 0.
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i) in [b.torso, b.pelvis]:
			load += absf(state.get_contact_local_normal(i).dot(state.get_contact_impulse(i)))
	return load
