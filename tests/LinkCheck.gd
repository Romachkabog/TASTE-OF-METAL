extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const P = AI.Program
const A = P.Action
const DT := 1. / 120.


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var body := OS.get_cmdline_user_args().has("--body")
	var ribs := OS.get_cmdline_user_args().has("--ribs")
	var hook := body or ribs
	var scene := "res://scenes/Sparring.tscn"
	if hook:
		scene = ProjectSettings.get_setting("application/run/main_scene")
	var stage = load(scene).instantiate()
	stage.save_path = "user://link_%d.json" % OS.get_process_id()
	root.add_child(stage)
	if hook:
		stage.menu.hide()
		paused = false
	stage.set_physics_process(false)
	stage.set_process(false)
	for i in 2:
		stage.loadouts[i].kit = RobotKit.new()
		stage.loadouts[i].kit.models.fill(2 if hook else [2, 3][i])
	stage.prepare()
	var a: P.Rig = stage.rig
	var b: P.Rig = stage.rival
	var half_gap := .505 if body else .46
	a.position.x = -half_gap
	b.position.x = half_gap
	var chip := P.new()
	for row in chip.slots:
		row.enabled = false
	var first := A.HOOK if hook else A.JAB
	chip.slots[0] = P.rule(P.Sensor.ALWAYS, first, 70)
	chip.slots[0].cooldown = 50
	chip.put_combo(1, P.sequence("Двойка", [first, A.RIBS if ribs else A.BODY, A.COVER_HIGH]))
	chip.assign_combo(0, 1)
	var brain := AI.new(1 if body else 33, chip)
	if hook:
		brain.next_hand = a.lead_hand
	brain.wait_time = 0.
	brain.reaction = 0.
	var hit := Hit.new()
	for i in 65:
		await physics_frame
	if hook:
		stage.judge.phase = stage.Phase.FIGHT
	var start := a.pelvis.position.y
	var level_ok := not hook
	var airborne := 0
	var zones := []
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
		if hook and a.dynamics.level_change > 0. and not (a.foot_down(a.forward_foot) or a.foot_down(a.rear_foot)):
			airborne += 1
		if brain.strikes > seen:
			seen = brain.strikes
			hit = Hit.new()
			if seen == 2:
				if hook:
					var drop := start - a.pelvis.position.y
					var kind := AI.Rig.Punch.UPPERCUT if ribs else AI.Rig.Punch.STRAIGHT
					level_ok = drop > .018 and a.dynamics.level_change > .5 and a.technique == kind
					print("Hip drop ", drop, " technique ", a.technique)
				linked = a.dynamics.link > 0. and a.hand != a.dynamics.last_hand
			print("Strike ", seen, " tick ", i, " hand ", a.hand, " carry ", a.dynamics.link)
		if a.guarding and not cover:
			cover = a.high_guard and a.dynamics.link > 0.
			print("Guard ", i, " carry ", a.dynamics.link)
		overlap = overlap or (a.can_hit() and hit.resolved)
		if a.can_hit() and hit.sample(a, b):
			hit.resolve(a, b)
			b.dynamics.absorb(b, hit)
			zones.append(hit.zone)
			count += 1
			print("Contact ", i, " ", hit.zone, " ", hit.blocked)
		await physics_frame
	print(brain.combo.progress(), " hits ", count)
	if hook and (not level_ok or airborne or zones != [&"Head", &"Torso"] or a.dynamics.level_change > 0.):
		push_error("Level change failed, zones %s, airborne ticks %d" % [zones, airborne])
		quit(1)
		return
	if not (linked and cover and count == 2 and seen == 2 and not overlap
			and brain.activations[0] == 1 and a.dynamics.link == 0.):
		push_error("Expected two independent contacts and a continuous transition to guard")
		quit(1)
		return
	quit()
