extends SceneTree

const Rig = preload("res://scripts/SupportRig.gd")
const Tape = preload("res://scripts/MatchTape.gd")
var failed := false
var ring
var frames := []
var capture_profile := 2
var baseline := false
var mirror := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func trial(profile: int) -> void:
	var kit := Rig.Kit.new()
	kit.models.fill(profile)
	ring.loadouts[0].kit = kit
	ring.prepare()
	var bot: Rig = ring.rig
	bot.support_enabled = not baseline
	bot.position = Vector3(-.6, 0, 0)
	ring.rival.position.x = 4.
	for tick in 90:
		await physics_frame
	var last := {}
	var grounded := {}
	for phase in ["advance", "reverse", "stop", "side", "brake", "pivot"]:
		var origin := bot.pelvis.global_position
		bot.stride = 1. if phase == "advance" else (-1. if phase == "reverse" else 0.)
		bot.sidestep = 1. if phase == "side" else 0.
		if phase == "pivot":
			bot.heading = -.85 if mirror else .85
		var distance := 0.
		var landing := 0.
		var landings := 0
		var samples := 0
		var air := 0
		var peak := 0
		var drift := 0.
		var overrun := 0.
		for tick in (96 if phase in ["stop", "brake"] else 144):
			await physics_frame
			if phase == "stop" and tick % 12 == 0:
				print("  braking ", profile, " tick ", tick, " swing ", bot.feet.swing,
					" phase %.2f vx %.2f speed %.2f" % [bot.feet.phase,
					bot.pelvis.linear_velocity.x, bot.pelvis.linear_velocity.length()])
			var loaded := false
			var support_mask := 0
			for foot: RigidBody3D in [bot.forward_foot, bot.rear_foot]:
				var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
				var count := 0
				var down := false
				var slip := 0.
				for i in state.get_contact_count():
					var surface := state.get_contact_collider_object(i)
					if not (surface is StaticBody3D and surface.collision_layer & bot.FLOOR_LAYER):
						continue
					if state.get_contact_local_normal(i).y <= .65:
						continue
					loaded = true
					down = true
					support_mask |= (1 if foot == bot.rear_foot else 2)
					if not last.has(foot):
						continue
					var point := state.get_contact_local_position(i)
					var previous: Transform3D = last[foot]
					var movement := point - previous * foot.to_local(point)
					slip += movement.slide(Vector3.UP).length()
					count += 1
				if count:
					# The first contact interval also includes flight. Keep it separate.
					if grounded.get(foot, false):
						distance += slip / count
						samples += 1
					else:
						landing += slip / count
						landings += 1
				grounded[foot] = down
				last[foot] = foot.global_transform
			air = 0 if loaded else air + 1
			peak = maxi(peak, air)
			var travel := bot.pelvis.global_position - origin
			drift = maxf(drift, travel.slide(Vector3.UP).length())
			overrun = maxf(overrun, travel.x)
			if profile == capture_profile and tick % 4 == 0:
				var pose := []
				for id in Tape.PARTS:
					pose.append(bot.get_node(id).global_transform)
				frames.append([phase, pose, support_mask])
		var delta := bot.pelvis.global_position - origin
		var slip_rate := 12000. * distance / maxi(samples, 1)
		print(profile, " ", phase, " delta ", delta.snapped(Vector3.ONE * .01),
			" slip %.2f air %d drift %.2f yaw %.2f speed %.2f" % [
				slip_rate, peak, drift, bot.pelvis.rotation.y, bot.pelvis.linear_velocity.length()])
		print("  first contact intervals ", landings, " mean cm ", 100. * landing / maxi(landings, 1))
		check(bot.upright() and samples > 0 and peak < 6, phase)
		if baseline:
			continue
		match phase:
			"advance":
				check(delta.x > .30, "Forward progress")
			"reverse":
				check(overrun < .31 and delta.x < .05, "Failed reversal")
			"stop", "brake":
				check(bot.pelvis.linear_velocity.length() < .30, "Still moving after braking")
			"side":
				check(delta.z > .23, "Lateral progress")
			"pivot":
				check(drift < .23 and absf(bot.pelvis.rotation.y - bot.heading) < .18, "Lost pivot")
				check(slip_rate < 19., "Pivot slide")


func check_pivot() -> void:
	for direction in [-1, 1]:
		for lead in [-1, 1]:
			var opening := Rig.Footwork.new()
			opening.load_step = true
			opening.tick(1. / 120., Vector2.ZERO, 0., 0., 1., 0.,
				true, true, false, direction, lead)
			check(opening.swing == direction, "Wrong opening foot")
			var advance := opening.finish.x * opening.swing
			check(advance > 0. if lead == direction else is_zero_approx(advance),
				"Pivot shortened the split stance")
		var step := Rig.Footwork.new()
		step.load_step = true
		step.tick(1. / 120., Vector2.ZERO, 0., 0., 1., 0., false, false, false, direction)
		check(step.swing == 0, "Pivot in air")
		step.tick(1. / 120., Vector2.ZERO, 0., 0., 1., 0.,
			direction > 0, direction < 0, false, direction)
		check(step.swing == -direction, "Lifted the only loaded boot")


func run() -> void:
	check(Engine.physics_ticks_per_second == 120, "Requires 120 Hz")
	check_pivot()
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.get_node("RobotRig").set_script(Rig)
	ring.save_path = "user://support_%d.json" % OS.get_process_id()
	root.add_child(ring)
	var args := OS.get_cmdline_user_args()
	capture_profile = 0 if args.has("--light") else 2
	baseline = args.has("--baseline")
	mirror = args.has("--mirror")
	for profile in [2, 0, 4]:
		await trial(profile)
	if args.size() and not args[0].begins_with("--"):
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
		file.store_var({"version": 2, "profile": capture_profile, "baseline": baseline, "frames": frames})
		file.flush()
		check(file.get_error() == OK, "Could not save poses")
		file.close()
	quit(int(failed))
