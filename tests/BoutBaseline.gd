extends SceneTree

const Log = preload("res://scripts/DecisionLog.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")
const Phase = preload("res://scripts/Referee.gd").Phase
const SEED := 92327
var joints := [{}, {}]


class Stage extends "res://scripts/Sparring.gd":
	var contacts := []

	func show_hit(hit: Hit) -> void:
		contacts.append([bots.find(hit.source.get_parent()), hit.zone, hit.blocked,
			hit.damage, hit.contact_impulse, PackedFloat32Array([hit.impact.x, hit.impact.y, hit.impact.z])])
		super(hit)


func _initialize() -> void:
	call_deferred("run")


func xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func joint(part, goal: Basis, actual: Basis, side: int) -> void:
	joints[side][part] = [xyz(goal.get_euler()), xyz(actual.get_euler())]


func sample(stage, i: int) -> Dictionary:
	var bot = stage.bots[i]
	var ai = stage.brains[i]
	var trace = ai.cpu.trace
	var events = trace.events.duplicate()
	trace.events.clear()
	var feet := []
	for side in ["L", "R"]:
		var foot = bot.get_node("Foot" + side)
		feet.append([xyz(foot.linear_velocity), xyz(foot.global_position), foot.get_contact_count()])
	return {
		"joints": joints[i], "feet": feet, "swing": bot.feet.swing, "charge": bot.stamina,
		"head": xyz(bot.get_node("Head").global_position), "reaction": ai.reaction,
		"checks": ai.cpu.checks, "decisions": events, "guard": bot.guarding,
		"attack": bot.attacking, "evade": bot.evading, "slip": bot.feet.slip,
		"hand": bot.hand, "release": bot.release_time, "stride": bot.stride
	}


func run() -> void:
	if OS.get_cmdline_user_args().size() != 1 or Engine.physics_ticks_per_second != 120:
		push_error("Expected output directory and 120 Hz")
		quit(2)
		return
	var dir := OS.get_cmdline_user_args()[0]
	var log := FileAccess.open(dir.path_join("bout.jsonl"), FileAccess.WRITE)
	var poses := FileAccess.open(dir.path_join("poses.bin"), FileAccess.WRITE)
	if not log or not poses:
		quit(2)
		return
	seed(SEED)
	var stage := Stage.new()
	for i in 2:
		var robot := Stage.Rig.new()
		robot.name = "RobotRig" if i == 0 else "Opponent"
		robot.opponent = i == 1
		robot.rotation.y = 0. if i == 0 else PI
		stage.add_child(robot)
	stage.save_path = "user://baseline-%d.json" % Time.get_ticks_usec()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	stage.loadouts = [Loadout.new(0), Loadout.new(2)]
	stage.rounds = 1
	stage.length_index = 3
	stage.start_bout(SEED)
	var setup := []
	for i in 2:
		stage.brains[i].cpu.trace = Log.new()
		stage.bots[i].joint_probe = joint.bind(i)
		setup.append([stage.profiles[i].data(), xyz(stage.bots[i].global_position)])
	log.store_line(JSON.stringify({"seed": SEED, "hz": 120, "setup": setup,
		"version": Engine.get_version_info().string, "parts": stage.tape.PARTS}))
	var previous := Engine.get_physics_frames()
	for tick in 6000:
		await physics_frame
		var start := Time.get_ticks_usec()
		await process_frame
		var elapsed := Time.get_ticks_usec() - start
		if Engine.get_physics_frames() != previous + 1:
			push_error("Missing physics sample. Run with --fixed-fps 120")
			quit(2)
			return
		previous += 1
		var frame := []
		for part in stage.tape.tracks:
			frame.append(part.global_transform if is_instance_valid(part) else null)
		poses.store_var(frame)
		log.store_line(JSON.stringify({"tick": tick, "us": elapsed, "phase": stage.judge.phase,
			"winner": stage.judge.winner, "verdict": stage.judge.verdict,
			"contacts": stage.contacts, "bots": [sample(stage, 0), sample(stage, 1)]}))
		stage.contacts.clear()
		for row in joints:
			row.clear()
		if stage.judge.phase == Phase.FINISHED:
			print("Finished ", tick, " ", stage.judge.verdict)
			stage.free()
			quit()
			return
	push_error("Bout timed out")
	quit(1)
