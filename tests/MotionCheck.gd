extends SceneTree

# Fixed observation windows for comparing changes to gait and tracking.
const PROFILES := [0, 2, 4, 6, 1, 5, 3]
const ASYMMETRIC := [1, 4, 0, 5, 4, 1, 0, 5, 5, 0]
var ring
var failed := false
var samples := {}
var slides := {}
var planted := {}
var last_action := {}
var last_touch := {}
var last_burst := {}
var feet := {}
var hz := Engine.physics_ticks_per_second


class Stage extends "res://scripts/Sparring.gd":
	var impacts := {}

	func show_hit(hit: Hit) -> void:
		var attacker := bots.find(hit.source.get_parent())
		if attacker >= 0:
			impacts[bots[1 - attacker]] = [Engine.get_physics_frames(), hit.contact_impulse]
		super(hit)


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func configure(profile: int) -> void:
	for i in 2:
		var kit = ring.rig.Kit.new()
		if profile == 6:
			kit.models = ASYMMETRIC.duplicate()
		else:
			kit.models.fill(profile)
		ring.loadouts[i].kit = kit
	ring.prepare()
	feet.clear()


func note(key: String, value: float) -> void:
	if not samples.has(key):
		samples[key] = []
	samples[key].append(value)


func report(group: String) -> Dictionary:
	var means := {}
	var line := group + " (mean / p95)"
	for key in samples:
		var values: Array = samples[key]
		var total := 0.
		for value in values:
			total += value
		values.sort()
		means[key] = total / values.size()
		line += " %s %.2f/%.2f" % [key, means[key], values[int(.95 * values.size())]]
		if key == "step_cm":
			line += " (%d)" % values.size()
	print(line)
	samples.clear()
	return means


func report_slides(profile: int) -> void:
	for phase in slides:
		var speeds: Array = slides[phase]
		speeds.sort()
		print("Slide %d %s %d mean %.2f p95 %.2f peak %.2f" % [
			profile, phase, speeds.size(), speeds.reduce(sum_speed, 0.) / speeds.size(),
			speeds[int(.95 * speeds.size())], speeds.back()])
	slides.clear()


func sum_speed(total: float, speed: float) -> float:
	return total + speed


# Measure the same material point on consecutive floor contacts.
# Ignore the first interval after flight or an excluded action.
func sole(bot, foot: RigidBody3D, phase: String) -> void:
	var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
	var count := 0
	var distance := 0.
	for i in state.get_contact_count():
		var surface := state.get_contact_collider_object(i)
		if not (surface is StaticBody3D and surface.collision_layer & bot.FLOOR_LAYER):
			continue
		if state.get_contact_local_normal(i).y <= .65:
			continue
		count += 1
		if planted.has(foot):
			var point := state.get_contact_local_position(i)
			var old: Transform3D = planted[foot]
			var delta := point - old * foot.to_local(point)
			distance += delta.slide(Vector3.UP).length()
	if count == 0:
		planted.erase(foot)
		return
	if planted.has(foot):
		var speed := distance * hz * 100. / count
		note("sole_cm_s", speed)
		if ring.judge.phase == ring.Phase.FIGHT:
			var event: Array = ring.impacts.get(bot, [-100, 0.])
			var age: int = Engine.get_physics_frames() - event[0]
			var bucket := "after_hit" if age <= 24 else "outside_hit"
			if not slides.has(bucket):
				slides[bucket] = []
			slides[bucket].append(speed)
			if speed > 300.:
				var last: Array = last_action.get(bot, ["none", -1])
				var tick := Engine.get_physics_frames()
				var burst: Array = last_burst.get(bot, [-1, 0, 0.])
				print("Peak motion ", burst[1], " age ", snappedf(burst[2], .001),
					" since ", tick - burst[0] if burst[0] >= 0 else -1,
					" contact ", tick - last_touch[bot] if last_touch.has(bot) else -1,
					" pelvis ", snappedf(bot.pelvis.linear_velocity.length(), .01),
					" request ", Vector2(bot.stride, bot.sidestep), " intent ", bot.feet.intent)
				print("Fast sole ", foot.name, " ", phase, " cm/s ", snappedf(speed, .1),
					" ticks since hit ", age if event[0] >= 0 else -1, " impulse ", event[1],
					" last ", last[0], " age ", Engine.get_physics_frames() - last[1] if last[1] >= 0 else -1,
					" upright ", bot.upright(), " running ", bot.running, " swing ", bot.feet.swing)
		var key := "sole_" + phase
		if not slides.has(key):
			slides[key] = []
		slides[key].append(speed)
	planted[foot] = foot.global_transform


func contact(foot: RigidBody3D, measuring := true, phase := "") -> void:
	if not measuring:
		planted.erase(foot)
	track(foot, foot.global_position, foot.get_contact_count() > 0, measuring, phase)


func track(foot: RigidBody3D, at: Vector3, touching: bool, measuring: bool, phase := "") -> void:
	var point := at.slide(Vector3.UP)
	var down := at.y < .075 and touching
	if not feet.has(foot):
		if not down:
			return
		feet[foot] = {"down": false, "last": point, "off": point, "ticks": 0}
	var state: Dictionary = feet[foot]
	if not measuring:
		# Preserve the last actual support, even during an attack or a slip.
		# Resuming in mid-air must not move the start of the step to that point.
		if down:
			state.off = point
		state.down = false
		state.ticks = 0
		return
	if down:
		if state.down:
			var speed := point.distance_to(state.last) * hz * 100.
			note("slide_cm_s", speed)
			if phase != "":
				if not slides.has(phase):
					slides[phase] = []
				slides[phase].append(speed)
		if state.ticks >= 5:
			var distance := point.distance_to(state.off)
			note("step_cm", distance * 100.)
			note("short_pct", 100. if distance < .105 else 0.)
		state.off = point
		state.ticks = 0
	elif at.y > .08:
		state.ticks += 1
	state.last = point
	state.down = down


func check_landing() -> void:
	var foot := RigidBody3D.new()
	track(foot, Vector3.ZERO, true, true)
	# A 30 cm stride interrupted by a punch, then a genuine 5 cm shuffle.
	track(foot, Vector3(.2, .14, 0), false, false)
	for x in [.30, .35]:
		for tick in 6:
			track(foot, Vector3(x - .04, .11, 0), false, true)
		track(foot, Vector3(x, 0, 0), true, true)
	check(samples.get("short_pct", []) == [0., 100.], "Incorrect stride after mid-air cut")
	samples.clear()
	feet.clear()
	foot.free()


func sample(bot, other = null) -> void:
	var chest: Basis = bot.torso.global_basis
	var hip: Basis = bot.pelvis.global_basis
	var lateral := hip.z.slide(Vector3.UP).normalized()
	var roll := absf(rad_to_deg(asin(clampf(lateral.dot(chest.y), -1., 1.))))
	note("roll", roll)
	note("tilt", rad_to_deg(chest.y.angle_to(Vector3.UP)))
	if other:
		var line: Vector3 = (other.pelvis.global_position - bot.pelvis.global_position).slide(
			Vector3.UP
		)
		var hip_error := rad_to_deg(hip.x.slide(Vector3.UP).angle_to(line))
		var yaw := rad_to_deg(chest.x.slide(Vector3.UP).angle_to(line))
		var speed: float = bot.pelvis.linear_velocity.slide(Vector3.UP).length()
		note("yaw", yaw)
		note("hip", hip_error)
		note("roll_over_20" if hip_error > 20 else "aligned_roll", roll)
		if speed > .35:
			note("moving_yaw", yaw)
		elif speed < .12:
			note("slow_yaw", yaw)
	var phase := ""
	if other:
		var gait = bot.feet
		if gait.swing == 0:
			phase = "stance"
		elif gait.pivot:
			phase = "pivot"
		elif gait.phase >= 1.:
			phase = "landing"
		else:
			phase = "rise" if gait.phase < .5 else "lower"
		sole(bot, bot.forward_foot, phase)
		sole(bot, bot.rear_foot, phase)
	contact(bot.forward_foot, true, phase)
	contact(bot.rear_foot, true, phase)


func paths(diagonal := false) -> void:
	var directions := [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
	if diagonal:
		for i in directions.size():
			directions[i] = directions[i].rotated(PI / 4.)
	for profile in [0, 2, 4, 6]:
		configure(profile)
		var bot = ring.rig
		bot.position.x = 0
		ring.rival.position.x = 4
		for tick in 90:
			await physics_frame
		for direction: Vector2 in directions:
			var start: Vector3 = bot.pelvis.global_position
			bot.stride = direction.x
			bot.sidestep = direction.y
			for tick in 264:
				await physics_frame
				sample(bot)
			bot.stride = 0.
			bot.sidestep = 0.
			for tick in 96:
				await physics_frame
			var delta: Vector3 = bot.pelvis.global_position - start
			var travel := Vector2(delta.x, delta.z).dot(direction)
			if diagonal:
				print("Diagonal ", profile, " ", direction, " displacement ", delta)
				check(delta.x * direction.x > 0. and delta.z * direction.y > 0.,
					"Lost diagonal component for %d %s" % [profile, direction])
			note("travel_m", travel)
			note("speed_after_800ms_cm_s", bot.pelvis.linear_velocity.length() * 100.)
			check(travel > .18, "No travel for %d %s" % [profile, direction])
	var means := report("Diagonal walking" if diagonal else "Walking")
	check(means.get("step_cm", 0.) > 22 and means.get("short_pct", 100.) < 6., "Incomplete steps")
	check(means.slide_cm_s < 13. and means.tilt < 6., "Unstable stance during walking")


func bursts() -> void:
	var args := OS.get_cmdline_user_args()
	var record := args.find("--record")
	var frames := []
	for profile in [0, 1, 2, 4, 6]:
		for kind in [Stage.Rig.Motion.DASH, Stage.Rig.Motion.BACK, Stage.Rig.Motion.CUT]:
			configure(profile)
			var bot = ring.rig
			bot.position.x = 0.
			ring.rival.position.x = 4.
			for tick in 80:
				await physics_frame
			planted.clear()
			var origin: Vector3 = bot.pelvis.global_position
			check(bot.motion.start(bot, kind), "Burst denied")
			var axis := Stage.Rig.Motion.world_axis(bot, bot.motion.axis)
			var travel := 0.
			for tick in 106:
				await physics_frame
				if record >= 0 and profile == 0 and tick < 64:
					var pose := []
					for id in Stage.Tape.PARTS:
						pose.append(bot.get_node(id).global_transform)
					var mask := int(bot.foot_down(bot.rear_foot)) + 2 * int(bot.foot_down(bot.forward_foot))
					frames.append([["", "dash", "back", "cut"][kind], pose, mask])
				travel = maxf(travel, (bot.pelvis.global_position - origin).dot(axis))
				for foot in [bot.forward_foot, bot.rear_foot]:
					sole(bot, foot, "launch" if tick < 15 else "brake")
			check(bot.upright() and bot.planted() and not bot.motion.active, "Failed landing")
			check(travel > .20 and travel < 1., "Burst travel")
			check(slides.has("sole_launch") and slides.has("sole_brake"), "Missing contacts")
			for phase in slides:
				var speeds: Array = slides[phase]
				print("Burst %d %d %.3f %s peak %.1f path %.2f" % [
					profile, kind, travel, phase, speeds.max(), speeds.reduce(sum_speed, 0.) / hz])
			slides.clear()
			samples.clear()

	if record >= 0:
		check(record + 1 < args.size() and frames.size() == 192, "Missing recording path or poses")
		if failed:
			return
		var file := FileAccess.open(args[record + 1], FileAccess.WRITE)
		if not file:
			check(false, "Cannot write burst recording")
			return
		file.store_var({"version": 2, "profile": 0, "baseline": not args.has("--support"), "frames": frames})
		file.flush()
		check(file.get_error() == OK, "Burst recording failed")


func stops() -> void:
	for profile in [0, 1]:
		for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			for duration in [108, 132, 156]:
				configure(profile)
				var bot = ring.rig
				bot.position.x = 0.
				ring.rival.position.x = 4.
				for tick in 90:
					await physics_frame
				var start: Vector3 = bot.pelvis.global_position
				bot.stride = direction.x
				bot.sidestep = direction.y
				for tick in duration:
					await physics_frame
				var origin: Vector3 = bot.pelvis.global_position
				var travel := Vector2(origin.x - start.x, origin.z - start.z).dot(direction)
				check(travel > .1, "No approach before braking")
				bot.stride = 0.
				bot.sidestep = 0.
				planted.clear()
				for tick in 96:
					await physics_frame
					for foot in [bot.forward_foot, bot.rear_foot]:
						sole(bot, foot, "stop")
				var speed: float = bot.pelvis.linear_velocity.length()
				check(bot.upright() and slides.has("sole_stop"), "Lost support while braking")
				note("residual", speed)
				note("travel", travel)
				note("drift", bot.pelvis.global_position.distance_to(origin))
				slides.clear()
			report("Stop %d %s" % [profile, direction])


func observe_contacts(bot, rival) -> void:
	var tick := Engine.get_physics_frames()
	if bot.motion.active:
		last_burst[bot] = [tick, bot.motion.kind, bot.motion.age]
	for part in bot.bodies:
		if part.get_contact_count() == 0:
			continue
		var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
		for i in state.get_contact_count():
			var body := state.get_contact_collider_object(i)
			if body is RigidBody3D and body in rival.bodies:
				last_touch[bot] = tick
				return


func bouts() -> void:
	var dodges := 0
	for index in PROFILES.size():
		last_action.clear()
		last_touch.clear()
		last_burst.clear()
		ring.impacts.clear()
		planted.clear()
		configure(PROFILES[index])
		ring.start_bout(index + 8)
		var ticks := 0
		for i in 4200:
			await physics_frame
			if ring.judge.phase == ring.Phase.FINISHED:
				break
			if ring.judge.phase != ring.Phase.FIGHT:
				planted.clear()
				feet.clear()
				continue
			for side in 2:
				var bot = ring.bots[side]
				observe_contacts(bot, ring.bots[1 - side])
				var dodging: bool = "evading" in bot and bot.evading
				if dodging:
					dodges += 1
				if bot.attacking or bot.stagger > 0 or dodging:
					var action := "dodge" if dodging else ("attack" if bot.attacking else "stagger")
					last_action[bot] = [action, Engine.get_physics_frames()]
					contact(bot.forward_foot, false)
					contact(bot.rear_foot, false)
					continue
				sample(bot, ring.bots[1 - side])
			ticks += 1
			if ticks >= 12 * hz:
				break
		check(slides.has("sole_rise"), "Missing floor samples in profile %d" % PROFILES[index])
		report_slides(PROFILES[index])
		check(ring.landed[0] + ring.landed[1] > 0, "No exchanges in profile %d" % PROFILES[index])
	var means := report("Sparring")
	check(dodges > 0, "No defensive movement in live bouts")
	check(means.yaw < 8 and means.roll < 1.1 and means.slide_cm_s < 10., "Lost tracking or support")
	check(
		means.get("step_cm", 0.) > 22 and means.get("short_pct", 100.) < 15.,
		"Shuffling in live bouts"
	)


func run() -> void:
	ring = Stage.new()
	var support := OS.get_cmdline_user_args().has("--support")
	for i in 2:
		var actor = preload("res://scripts/SupportRig.gd").new() if support else Stage.Rig.new()
		actor.name = "RobotRig" if i == 0 else "Opponent"
		actor.opponent = i == 1
		actor.rotation.y = 0. if i == 0 else PI
		if support:
			actor.clip_enabled = false
		ring.add_child(actor)
	if support:
		print("SupportRig on both sides, stock hand strikes")
	ring.save_path = "user://motion_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	check(hz == 120, "Motion checks require the project tick rate")
	check_landing()
	if OS.get_cmdline_user_args().has("--bursts"):
		await bursts()
	elif OS.get_cmdline_user_args().has("--stops"):
		await stops()
	elif OS.get_cmdline_user_args().has("--diagonal"):
		await paths(true)
	else:
		await paths()
		await bouts()
	quit(1 if failed else 0)
