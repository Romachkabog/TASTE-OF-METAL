extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const P = AI.Program
const A = P.Action
const DT := 1. / 120.


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://link_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process(false)
	for i in 2:
		stage.loadouts[i].kit = RobotKit.new()
		stage.loadouts[i].kit.models.fill([2, 3][i])
	stage.prepare()
	var a: P.Rig = stage.rig
	var b: P.Rig = stage.rival
	a.position.x = -.46
	b.position.x = .46
	var chip := P.new()
	for row in chip.slots:
		row.enabled = false
	chip.slots[0] = P.rule(P.Sensor.ALWAYS, A.JAB, 70)
	chip.slots[0].cooldown = 50
	chip.put_combo(1, P.sequence("Двойка", [A.JAB, A.BODY, A.COVER_HIGH]))
	chip.assign_combo(0, 1)
	var brain := AI.new(33, chip)
	brain.wait_time = 0.
	brain.reaction = 0.
	var hit := Hit.new()
	for i in 65:
		await physics_frame
	a.wear_rng.seed = 33
	a.live = true
	b.live = true
	var count := 0
	var seen := 0
	var cover := false
	var linked := false
	var overlap := false
	for i in 230:
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		brain.decide(a, b, DT)
		if brain.strikes > seen:
			seen = brain.strikes
			hit = Hit.new()
			if seen == 2:
				linked = a.dynamics.link > 0. and a.hand != a.dynamics.last_hand
			print("Strike ", seen, " tick ", i, " hand ", a.hand, " carry ", a.dynamics.link)
		if a.guarding and not cover:
			cover = a.high_guard and a.dynamics.link > 0.
			print("Guard ", i, " carry ", a.dynamics.link)
		overlap = overlap or (a.can_hit() and hit.resolved)
		if a.can_hit() and hit.sample(a, b):
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
			count += 1
			print("Contact ", i, " ", hit.zone, " ", hit.blocked)
		await physics_frame
	print(brain.combo.progress(), " hits ", count)
	if not (linked and cover and count == 2 and seen == 2 and not overlap
			and brain.activations[0] == 1 and a.dynamics.link == 0.):
		push_error("Expected two independent contacts and a continuous transition to guard")
		quit(1)
		return
	quit()
