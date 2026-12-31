# In Main, compare the same step from both stances and both shoulders.
# Keep the point on the glove fixed in its own frame during the first
# uninterrupted contact. A second touch is not part of this measurement.
extends "res://tests/ImpactCheck.gd"

const Roster = preload("res://scripts/FreeFight.gd")
const Height = preload("res://scripts/HeightRig.gd")

var strike_contacts := 0
var normal_first := 0
var total_slide := 0.
var total_air := 0


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://jab-stance-%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_process(false)
	ring.set_physics_process(false)
	paused = false
	for rear in [false, true]:
		for high in [true, false]:
			for pair in ["22", "00", "55"] if rear else ["22", "00", "55", "11", "33", "44", "04", "40"]:
				for left in [false, true]:
					await strike(pair, left, rear, high)
	print("Step jabs %d, normal > tangent %d, mean slide %.2f cm, airborne %d" % [
		strike_contacts, normal_first, total_slide * 100. / maxi(1, strike_contacts), total_air])
	check(strike_contacts >= 42 and normal_first >= 36 and total_air == 0, "Lost contact, alignment or support")
	ring.free()
	quit(int(failed))


func strike(pair: String, left: bool, rear: bool, high: bool) -> void:
	ring.judge.phase = ring.Phase.READY
	for i in 2:
		var plan = ring.loadouts[i]
		plan.kit = Roster.preset(int(pair[i])).kit
		if i == 0:
			plan.preset_stances[plan.choice].left = left
	ring.prepare()
	var a: Height = ring.rig
	var b: Height = ring.rival
	a.position.x = -.5375
	b.position.x = .5375
	for i in 2:
		ring.bots[i].wear_rng.seed = 1911 + i
	for i in 75:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var hand := "R" if left == rear else "L"
	var label := "%s %s rear=%s high=%s" % [pair, hand, rear, high]
	check((a.lead_hand == hand) != rear, label + " stance")
	var arm: RigidBody3D = a.get_node("Fore" + hand)
	var mark: RigidBody3D = b.get_node("Head") if high else b.torso
	var hit := Hit.new()
	var last := {}
	var local := Vector3.ZERO
	var plane := Vector3.ZERO
	var previous := Vector3.ZERO
	var slide := 0.
	var tracking := false
	var clip := false
	var air := 0
	a.begin_attack(high, false, hand, mark, Rig.Punch.STEP_JAB)
	for t in 150:
		a.stride = .85 if a.release_time < 0. else 0.
		var earlier := last
		last = {}
		if not hit.resolved:
			for part in b.bodies:
				last[part] = part.global_transform.affine_inverse() * arm.global_transform
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		clip = clip or a.blend > 0.
		air += int(not a.foot_down(a.forward_foot) and not a.foot_down(a.rear_foot))
		if not hit.resolved and hit.sample(a, b):
			local = arm.to_local(hit.impact)
			plane = hit.receiver.global_basis.inverse() * hit.contact_direction
			previous = hit.receiver.to_local(hit.impact)
			var v: Vector3 = (last[hit.receiver] * local - earlier[hit.receiver] * local) / DT
			normal_first += int(v.dot(plane) > v.slide(plane).length())
			strike_contacts += 1
			tracking = true
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
			check(a.return_path.active and not a.can_hit(), label + " duplicate window")
		elif tracking:
			tracking = a.strike_support.touches(arm, hit.receiver)
			if tracking:
				var point := hit.receiver.to_local(arm.to_global(local))
				slide += (point - previous).slide(plane).length()
				previous = point
		if not a.attacking and t > 3:
			break
	check(clip == (high and not rear), label + " clip selection")
	check(not a.attacking and a.upright() and not a.return_path.active, label + " recovery")
	check(high or hit.receiver == b.torso, label + " body alignment")
	check(slide < .12 and air == 0, label + " slip or lift")
	total_slide += slide
	total_air += air
	print("%s %s %.2f cm, air %d" % [label, hit.zone, slide * 100., air])
