extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
var stage
var failed := false
var living := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func approach(side: String, severed: bool) -> void:
	stage.prepare()
	var bot: Rig = stage.rig
	var zone := StringName("Leg" + side)
	if severed:
		bot.reset(false, {zone: 0}, bot.kit)
	else:
		bot.faults[zone] = true
	bot.position = Vector3(-1.38, 0, 0)
	stage.rival.position.x = 1.10
	for i in 95:
		await physics_frame
	var origin := bot.pelvis.position
	var sole := bot.forward_foot if side == "L" else bot.rear_foot
	var airborne := 0
	var dead_contact := 0
	check(
		(
			bot.balanced
			and not bot.can_kick()
			and not bot.can_evade()
			and not bot.motion.available(bot)
		),
		"Invalid single stance"
	)
	bot.stride = 1.
	for i in 280:
		await physics_frame
		if sole.position.y > .105:
			airborne += 1
		if not severed and bot.get_node("Foot" + side).get_contact_count() > 0:
			dead_contact += 1
	bot.stride = 0.
	for i in 92:
		await physics_frame
	var distance := bot.pelvis.position.x - origin.x
	check(
		distance > 1. and airborne > 10 and bot.balanced and dead_contact == 0,
		"Hop, landing or dead foot"
	)
	bot.begin_attack(true, false, "R", stage.rival.get_node("Head"))
	for i in 84:
		await physics_frame
		stage.resolve_impacts()
	check(bot.upright() and stage.landed == [1, 0], "No clean strike on one support")
	print("Lost ", side, " severed ", severed, " travel %.2f m, hit " % distance, stage.zone)


func recover(profile: int, side: String) -> void:
	var spec := Rig.Kit.new()
	spec.models.fill(profile)
	stage.loadouts[0].kit = spec
	stage.prepare()
	var bot: Rig = stage.rig
	bot.position = Vector3.ZERO
	stage.rival.position.x = 2.
	for i in 66:
		await physics_frame
	bot.apply_damage("Arm" + side, 900)
	bot.apply_damage("Leg" + side, 900)
	check(not bot.upright() and not bot.disabled and not bot.head_shock, "Limb loss ended match")
	var dir := Vector3(-1., 0, .66 if side == "R" else -.66)
	bot.torso.apply_central_impulse(dir * bot.total_mass * 1.35)
	var hand_ticks := 0
	var supported_lift := 0.
	var sole := bot.forward_foot if side == "L" else bot.rear_foot
	for i in 1200:
		var before := bot.pelvis.position.y
		var planted := bot.phase == Rig.Phase.RISING and bot.foot_down(sole)
		await physics_frame
		if bot.phase == Rig.Phase.RISING and bot.hand_planted(bot.brace_side):
			hand_ticks += 1
		if planted and bot.foot_down(sole) and before > .38:
			supported_lift += maxf(0., bot.pelvis.position.y - before)
		if bot.upright():
			break
	check(
		bot.upright() and bot.balanced and bot.brace_side != side,
		"No working brace %d %s" % [profile, side]
	)
	if living:
		# The working leg can pick up the chassis during the roll even
		# when the remaining palm is still on the high side.
		check(supported_lift > .45 and bot.foot_down(sole), "Missing loaded extension")
	else:
		check(hand_ticks > 0, "Missing palm support")
	print(
		"Model ",
		profile,
		" missing arm and leg ",
		side,
		" hand support ",
		hand_ticks,
		" ticks, supported lift %.2f m, recovery %.2f s" % [supported_lift, bot.recovery_time]
	)


func run() -> void:
	living = OS.get_cmdline_user_args().has("--height")
	stage = load("res://scenes/HeightStand.tscn" if living else "res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://single_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	for side in ["R", "L"]:
		await approach(side, true)
		await approach(side, false)
	for profile in (range(6) if living else [0, 2, 4, 5]):
		for side in ["R", "L"]:
			await recover(profile, side)
	quit(1 if failed else 0)
