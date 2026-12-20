extends SceneTree

const Program = preload("res://scripts/ChipProgram.gd")
const S = Program.Sensor
const A = Program.Action
const M = Program.Memory
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func run() -> void:
	var stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://adapt_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	stage.training = true
	stage.open_editor()
	var editor = stage.editor
	editor.show_page(true)
	editor.edit(S.HIST_HIGH, 0, "sensor")
	check(editor.threshold.value == 60 and editor.program.slots[0].above, "Editor attack threshold")
	editor.edit(Program.Link.ALL, 0, "link")
	editor.edit(S.HIST_BACK, 0, "secondary")
	check(
		editor.threshold2.value == 30 and editor.program.slots[0].above2,
		"Editor secondary threshold"
	)
	stage.close_editor()
	stage.rounds = 2
	stage.start_bout(44)
	var bot = stage.bots[0]
	var foe = stage.bots[1]
	var chip: Program = stage.brains[0].program
	var memory := chip.memory
	var rule := Program.rule(S.HIST_HIGH, A.BODY, 100)
	rule.threshold = 60
	rule.above = true
	chip.slots[0] = rule
	check(Program.decode(chip.slots).slots[0] == rule, "Save round trip")
	var basic := chip.copy()
	basic.slots[0].sensor = S.ALWAYS
	check(chip.cost(0) > basic.cost(0), "Missing analysis cost")
	check(not chip.triggered(rule, bot, foe, 1.), "Unknown inverted frequency")
	var unless := Program.rule(S.ALWAYS, A.JAB, 80, true, Program.Link.UNLESS, S.HIST_BACK)
	check(not chip.triggered(unless, bot, foe, 1.), "Unknown negative condition")
	for i in 3:
		foe.attacking = true
		foe.high_target = i != 1
		foe.release_time = -1.
		memory.observe(foe, .01)
		foe.release_time = .1
		for j in 5:
			memory.observe(foe, .01)
	check(
		memory.attacks.size() == 3 and chip.choose(bot, foe, 1., true) == 0, "High pattern failed"
	)
	foe.attacking = false
	foe.guarding = true
	foe.stride = -.8
	for i in 8:
		memory.observe(foe, .25)
	check(memory.frequency(M.GUARD) == 100 and memory.frequency(M.BACK) == 100, "Guard or retreat")
	check(stage.brains[1].program.memory.attacks.is_empty(), "Shared memory")
	stage.judge.phase = stage.Phase.FIGHT
	stage.judge.bell()
	stage.start_walk()
	stage.finish_walk()
	stage.corner.select_chip(stage.corner.plans[0].choices()[1], 0)
	stage.advance_round()
	var next: Program = stage.brains[0].program
	check(next.memory == memory and next.triggered(rule, bot, foe, 1.), "Corner lost opponent")
	for i in 8:
		foe.attacking = false
		memory.observe(foe, .01)
		foe.attacking = true
		foe.release_time = .2
		foe.high_target = false
		memory.observe(foe, .01)
	check(
		not next.triggered(rule, bot, foe, 1.) and memory.frequency(M.LOW) == 100, "Stale attacks"
	)
	foe.attacking = false
	foe.guarding = false
	foe.stride = 0.
	foe.sidestep = .75
	for i in 24:
		memory.observe(foe, .25)
	check(memory.frequency(M.SIDE) == 100 and memory.frequency(M.GUARD) == 0, "Stale movement")
	stage.judge.finish(0, "Test")
	stage.show_decision()
	stage.start_bout(44)
	check(stage.brains[0].program.memory.frequency(M.LOW) < 0, "Rematch memory leak")
	stage.judge.phase = stage.Phase.FIGHT
	for i in 320:
		await physics_frame
	check(stage.brains[0].program.memory.movement.size() >= 8, "Live sampling")
	print("Memory windows, unknown conditions, CPU, chip swap, reset and live sampling checked")
	quit(1 if failed else 0)
