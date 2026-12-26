extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const DT := 1. / 120.
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func setup(profile: int) -> void:
	var spec := Rig.Kit.new()
	spec.models.fill(profile)
	stage.loadouts[0].kit = spec
	stage.prepare()
	stage.rig.position.x = 0.
	stage.rival.position.x = 2.
	for i in 65:
		await physics_frame
	stage.rig.live = true


# Feed identical measured loads to the pose controller, without a second
# physical impulse. Check direction, cover, mass and automatic footwork.
func response(profile: int) -> float:
	await setup(profile)
	var bot: Rig = stage.rig
	var d = bot.dynamics
	var hit := Hit.new()
	hit.zone = &"Head"
	hit.impulse = 30.
	hit.drive = -bot.pelvis.global_basis.x
	hit.impact = bot.torso.global_position + bot.pelvis.global_basis.z * .24
	var hp := bot.hp.duplicate()
	d.absorb(bot, hit)
	var twist: float = d.rate.z
	check(twist < 0., "Wrong turn")
	hit.contact_direction = hit.drive
	hit.drive = Vector3.ZERO
	hit.impact -= bot.pelvis.global_basis.z * .48
	d.absorb(bot, hit)
	check(absf(d.rate.z) < .001, "Mirrored blows should cancel")
	hit.blocked = true
	hit.zone = &"ArmR"
	d.step_time = 0.
	d.absorb(bot, hit)
	check(d.guard_side == 1. and d.guard_load > 0. and d.step_time == 0., "Guard")
	hit.blocked = false
	hit.zone = &"Torso"
	hit.impulse = 56.
	d.absorb(bot, hit)
	var drop: float = d.compression
	var old := bot.position
	bot.position.x = -.99 * Rig.B.RING_HALF_SIZE.x
	check(d.foot_request(bot, Vector2.ZERO, DT).is_zero_approx(), "Step through ropes")
	# Repeated impacts at the ropes must preserve the ongoing turn,
	# stay bounded and settle without queuing a delayed step.
	var series = d.get_script().new()
	for blow in 6:
		var before: Vector3 = series.deflection
		series.absorb(bot, hit)
		check(series.deflection == before and series.step_time > 0., "Interrupted reaction")
		for tick in 18:
			check(series.foot_request(bot, Vector2.ZERO, DT).is_zero_approx(), "Series at ropes")
			series.settle(bot, DT)
			check(series.deflection.length() <= .21001 and series.compression <= .05801, "Unbounded series")
		check(series.deflection.length() > .001, "No follow-through")
	bot.position = old
	check(series.step_time == 0., "Delayed step away from ropes")
	for tick in 150:
		series.settle(bot, DT)
	check(series.deflection.length() < .001 and series.compression == 0., "Series did not settle")
	d.absorb(bot, hit)
	var lifted := false
	for i in 150:
		d.observe(bot, stage.rival, false, DT)
		await physics_frame
		lifted = lifted or (bot.feet.swing != 0 and bot.feet.lift > .025)
	check(lifted and bot.planted() and bot.upright(), "No recovery step or lost support")
	check(d.deflection.length() < .001 and d.guard_load == 0., "Spring did not settle")
	check(bot.hp == hp, "Extra damage")
	print("Mass %.0f kg / neck %.2f rad/s / compression %.1f mm" % [bot.total_mass, twist, drop * 1000.])
	return absf(twist)


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://response_%d.json" % OS.get_process_id()
	root.add_child(stage)
	var light := await response(0)
	var heavy := await response(4)
	check(light > heavy * 1.5, "Mass ignored")
	quit(1 if failed else 0)
