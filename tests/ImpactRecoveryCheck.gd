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
	await exchange("catch", 4, 0, Punch.UPPERCUT, .92)
	await exchange("ko", 4, 0, Punch.STRAIGHT, 1.02)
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
	var knockout := label == "ko"
	if knockout:
		b.hp.Head = 1  # Same punch against a previously damaged helmet.
	var hand := "L" if shock or knockout or kind == Punch.UPPERCUT else "R"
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
	var sweep := 0.
	var passive := 0
	var airborne := 0
	var rotation_path := 0.
	var catching := false
	var lean := 0.
	for t in range(-12 if pace else 0, 960):
		if fall < 0:
			b.stride = pace if contact < 0 else 0.
		if t == 0:
			if label == "push":
				check(is_equal_approx(a.leg_support(&"Torso", true), 1.10), "Unloaded anchor before kick")
				check(a.leg_support(&"Head", true) == 1., "Anchor protects the head")
			var high := shock or knockout
			a.begin_attack(high, false, hand, b.get_node("Head") if high else b.torso, kind)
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
				if not shock and not knockout:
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
		if b.upright():
			lean = maxf(lean, acos(clampf(b.pelvis.basis.y.y, -1., 1.)))
			sweep = maxf(sweep, b.dynamics.reaction.stagger.length())
			catching = catching or b.feet.swing != 0
			airborne += int(not b.foot_down(b.forward_foot) and not b.foot_down(b.rear_foot))
		if fall < 0 and not b.upright():
			fall = t
			check(b.head_shock == shock, label + " wrong cause")
			check(shock or knockout or b.pelvis.basis.y.y < Rig.B.FALL_COS, label + " premature fall")
		if fall >= 0:
			if b.phase in [Rig.Phase.FALLING, Rig.Phase.DOWN]:
				var powered := not (shock or knockout or label == "push")
				check(drives(b, powered), label + " wrong drive state")
				if not powered:
					if passive < 120:
						rotation_path += limb_rate(b) * DT
					passive += 1
			if landed < 0 and b.landed_on_mat():
				landed = t
			down = down or b.phase == Rig.Phase.DOWN
			if rise < 0 and b.phase == Rig.Phase.RISING:
				rise = t
				check(drives(b, true), label + " rise without drives")
			if b.upright() and ring.judge.phase == ring.Phase.FIGHT:
				up = t
				break
			if knockout and t - contact >= 360:
				break
		elif t - contact >= (250 if kind == Punch.UPPERCUT else 132):
			break
	check(contact >= 0 and ring.landed == [1, 0] and ring.judge.hits == [1, 0], label + " hit count")
	check(touching > 0, label + " missing solver contact")
	check(damage > 0 and ring.judge.damage[0] == damage, label + " pressure scored twice")
	check(ring.judge.knockdowns == [0, int(shock)] and down == (shock or knockout), label + " wrong count")
	if shock or knockout:
		check(rotation_path > .1 and rotation_path < 1.7, label + " locked or flailing limbs")
		print(label, " passive ", passive, " mean joint travel in 1 s %.2f rad" % rotation_path)
	if knockout:
		check(b.disabled and b.hp.Head == 0 and landed > fall and rise < 0 and passive >= 360, "KO woke up")
		check(ring.judge.phase == ring.Phase.FINISHED and ring.judge.winner == 0, "No KO verdict")
		return travel
	if shock:
		check(rise - contact >= 240 and passive >= 240, "Head shock woke up before two seconds")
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
	if label in ["catch", "upper"]:
		# A brief counterweight and a catch step can arrest a small
		# displacement. Require a larger correction before a true fall.
		var resisted := sweep > .055 and lean > .125 if label == "catch" else sweep > .25 and lean > .16
		check(catching and resisted, label + " missing stumble")
		check(airborne == 0, label + " launched off the catch step")
		print(label, " catch peak %.1f deg, airborne %d" % [rad_to_deg(lean), airborne])
	if label == "catch":
		check(slip < .12 and touching > 0, "Rear glove dragged up the ribs")
		check(b.pelvis.basis.y.y > .97 and b.stance_loaded(), "Unfinished catch")
	if label == "push":
		check(passive > 0 and passive == rise - fall, "Hard landing forced a pose")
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


func drives(bot: Rig, enabled: bool) -> bool:
	for hinge in bot.motors:
		if hinge.get_flag(HingeJoint3D.FLAG_ENABLE_MOTOR) != enabled:
			return false
	var joints := [bot.waist] + bot.shoulders.values()
	if is_instance_valid(bot.neck):
		joints.append(bot.neck)
	for pair in bot.leg_drives.values():
		joints.append_array(pair)
	for joint in joints:
		for axis in ["x", "y", "z"]:
			if joint.get("angular_motor_%s/enabled" % axis) != enabled:
				return false
	return true


# Relative angular speed excludes the whole chassis tumbling as one.
func limb_rate(bot: Rig) -> float:
	var total := 0.
	for side: String in ["L", "R"]:
		var arm: RigidBody3D = bot.get_node("Arm" + side)
		var leg: RigidBody3D = bot.get_node("Thigh" + side)
		total += (arm.angular_velocity - bot.torso.angular_velocity).length()
		total += (leg.angular_velocity - bot.pelvis.angular_velocity).length()
		total += (arm.angular_velocity - bot.get_node("Fore" + side).angular_velocity).length()
		total += (leg.angular_velocity - bot.get_node("Shin" + side).angular_velocity).length()
	return total / 8.


func boot_load(boot: RigidBody3D, b: Rig) -> float:
	var state := PhysicsServer3D.body_get_direct_state(boot.get_rid())
	var load := 0.
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i) in [b.torso, b.pelvis]:
			load += absf(state.get_contact_local_normal(i).dot(state.get_contact_impulse(i)))
	return load
