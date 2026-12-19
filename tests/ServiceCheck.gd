extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Ref = preload("res://scripts/Referee.gd")
const DT := 1. / 120.
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func press(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev)


func begin() -> void:
	stage.prepare()
	stage.start_bout(44)
	for i in 80:
		await physics_frame
	stage.judge.phase = Ref.Phase.FIGHT


func select_drive() -> void:
	await begin()
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	var j: Ref = stage.judge
	var panel = stage.service
	a.hp.ArmL = 19
	a.hp.ArmR = 55
	a.faults = {&"ArmL": true}
	for i in 5:
		await physics_frame
	check(
		not paused and not panel.visible and not a.shoulders.L.get("angular_motor_x/enabled"),
		"One failed arm stopped bout"
	)
	a.faults[&"ArmR"] = true
	b.faults = {&"LegR": true, &"LegL": true}
	j.record_hit(0, 7)
	for i in 3:
		await physics_frame
	check(paused and panel.visible and panel.rows.size() == 2, "Missing simultaneous timeout")
	if not panel.visible:
		return
	check(panel.rows[0].side == 1, "Default is not healthiest arm")
	var hp := a.hp.duplicate()
	var at := a.torso.global_transform
	var time_left := j.remaining
	var frames: int = stage.tape.board.size()
	var energy := a.stamina
	press(KEY_1)
	press(KEY_4)
	press(KEY_P)
	for i in 45:
		await physics_frame
	check(
		(
			j.remaining == time_left
			and a.torso.global_transform == at
			and stage.tape.board.size() == frames
			and energy == a.stamina
		),
		"Timeout advanced simulation"
	)
	press(KEY_SPACE)
	check(
		(
			not paused
			and not panel.visible
			and a.working(&"ArmL")
			and not a.working(&"ArmR")
			and b.working(&"LegR")
			and not b.working(&"LegL")
		),
		"Manual selection ignored"
	)
	check(
		a.hp == hp and j.round_number == 1 and j.score == [7, 0] and j.records.is_empty(),
		"Timeout repaired HP or reset score"
	)
	check(a.shoulders.L.get("angular_motor_x/enabled"), "Shoulder motor not restarted")
	for i in 10:
		await physics_frame
	check(
		(
			not panel.visible
			and j.remaining < time_left
			and not a.shoulders.R.get("angular_motor_x/enabled")
		),
		"Stale drive or timeout loop"
	)


func expiration() -> void:
	await begin()
	var bot: Rig = stage.rig
	bot.apply_damage(&"ArmR", 500)
	bot.faults[&"ArmL"] = true
	await physics_frame
	var panel = stage.service
	check(panel.visible and panel.selection.size() == 1, "Severed drive offered")
	if not panel.visible:
		return
	panel.pick(0, 1)
	for i in 1199:
		await physics_frame
	check(panel.visible and paused, "Timeout ended early")
	await physics_frame
	check(
		not paused and not panel.visible and bot.working(&"ArmL") and bot.hp.ArmR == 0,
		"Auto restart failed"
	)
	bot.apply_damage(&"ArmL", 500)
	await physics_frame
	check(
		(
			stage.judge.phase == Ref.Phase.FINISHED
			and stage.judge.winner == 1
			and stage.judge.verdict.contains("рук")
		),
		"Missing arm TKO"
	)


func round_trip() -> void:
	await begin()
	var bot: Rig = stage.rig
	var j: Ref = stage.judge
	bot.apply_damage(&"LegR", 500)
	bot.faults[&"LegL"] = true
	await physics_frame
	check(stage.service.visible and not bot.disabled, "Remaining leg not repairable")
	press(KEY_SPACE)
	j.remaining = DT
	for i in 1220:
		await physics_frame
		if j.phase == Ref.Phase.CORNER:
			break
	check(
		j.phase == Ref.Phase.CORNER and stage.corner.plans[0].health.LegR == 0,
		"Torn leg restored in corner"
	)
	if j.phase != Ref.Phase.CORNER:
		return
	stage.advance_round()
	for i in 100:
		await physics_frame
	check(
		bot.bodies.size() == 10 and bot.get_node_or_null("FootR") == null and bot.balanced,
		"Leg returned next round or no support"
	)
	check(stage.tape.masks[1] & (1 << 12) == 0, "Torn foot visible after replay cut")
	j.phase = Ref.Phase.FIGHT
	bot.apply_damage(&"LegL", 500)
	await physics_frame
	check(
		(
			j.phase == Ref.Phase.FINISHED
			and j.winner == 1
			and j.verdict.contains("ног")
			and not stage.service.visible
		),
		"Missing leg TKO"
	)


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://service_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	await select_drive()
	await expiration()
	await round_trip()
	var j := Ref.new()
	j.phase = Ref.Phase.FIGHT
	j.tick(DT, [true, false], [false, true], [false, false], [true, false])
	check(j.winner == -1 and j.phase == Ref.Phase.FINISHED, "Same-tick stoppage bias")
	print("Timeout, selection, automatic restart, score, lost limbs, replay and TKO checked")
	quit(1 if failed else 0)
