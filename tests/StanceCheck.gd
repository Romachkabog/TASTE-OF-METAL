extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const Rig = AI.Rig
const P = AI.Program
const A = P.Action
const Stance = P.Stance
const Loadout = preload("res://scripts/ChipLoadout.gd")
const Tape = preload("res://scripts/MatchTape.gd")
var failed := false
var ring


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed = true


func editor_check() -> void:
	ring.menu.open_setup(true)
	ring.open_editor()
	var e = ring.editor
	var panel = e.stances
	e.open_stance()
	panel.choose(Stance.SHELL)
	panel.change_lead(1)
	panel.adjust(2, 0)
	panel.threshold(45)
	panel.move.select(panel.move.get_item_index(P.HAND_MOVES.find(A.HOOK)))
	panel.set_hand(4)
	panel.cover()
	check(panel.sim.boxer.guarding, "Preview block")
	panel.accept()
	check(paused and panel.sim == null, "Preview left match running")
	var source: Loadout = e.selected_profile
	var copy := Loadout.decode(JSON.parse_string(JSON.stringify(source.data())))
	var stance := copy.make_chip().stance
	check(
		(
			stance.left
			and stance.kind == Stance.SHELL
			and stance.trim[0] == 2
			and stance.switch_at == 45
		),
		"Preset stance persistence"
	)
	check(stance.hand_for(A.HOOK, "L", "L") == "R", "Hand preference")
	check(copy.make_chip(1).stance.kind == Stance.CLASSIC, "Preset leaked")
	e.show_page(true)
	e.pick_design(1)
	e.open_stance()
	panel.choose(Stance.PEEK)
	panel.hide()
	check(e.program.stance.kind == Stance.CLASSIC, "Cancelled change leaked")
	e.open_stance()
	panel.choose(Stance.SLUGGER)
	panel.accept()
	check(e.program.copy().stance.kind == Stance.SLUGGER, "Design lost stance")
	var raw: Dictionary = e.program.data()
	raw.erase("stance")
	check(P.from_data(raw).stance.kind == Stance.CLASSIC, "Legacy chip")
	raw.stance = stance.data()
	raw.stance.trim[1] = 900
	check(P.from_data(raw) == null, "Invalid trim")
	e.confirm()
	var reloaded: Loadout = Loadout.load_pair(ring.save_path)[0]
	check(
		reloaded.make_chip().stance.left and reloaded.designs[1].stance.kind == Stance.SLUGGER,
		"Disk save"
	)
	ring.start_bout(130)
	check(ring.rig.lead_hand == "L" and ring.brains[0].program.stance.left, "Match setup")
	for tick in 72:
		await physics_frame
	var tape: Tape = ring.tape
	tape.capture(ring.judge, true)
	var parts: Array[Node3D] = []
	for i in Tape.WIDTH:
		parts.append(Node3D.new())
	tape.pose(parts, tape.board.size() - 1)
	for i in Tape.WIDTH:
		var frame: Transform3D = tape.tracks[i].global_transform
		check(parts[i].transform.is_equal_approx(frame), "Replay changed pose")
		parts[i].free()
	ring.leave_bout()
	ring.menu.hide()
	paused = false
	ring.prepare()


func clear_gloves(bot: Rig, context: String) -> void:
	for side in ["R", "L"]:
		var shape: CollisionShape3D = bot.get_node("Fore" + side + "/Glove")
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape.shape
		query.transform = shape.global_transform
		query.collision_mask = Rig.GOLD_LAYER
		for hit in bot.get_world_3d().direct_space_state.intersect_shape(query):
			check(
				hit.collider.name in ["Fore" + side, "Arm" + side],
				context + " " + side + " overlaps " + hit.collider.name
			)


func postures() -> void:
	var bot: Rig = ring.rig
	for model in [0, 1, 2, 3, 4, 5, 6, 7]:
		var kit := Rig.Kit.new()
		if model == 6:
			kit.models = [2, 2, 0, 4, 0, 4, 2, 2, 2, 2]
		elif model == 7:
			kit.models = [1, 1, 5, 5, 5, 5, 5, 5, 5, 5]
		else:
			kit.models.fill(model)
		for k in 4:
			for left in [false, true]:
				var plan := Stance.new()
				plan.left = left
				plan.kind = k
				bot.reset(false, {}, kit, plan)
				for i in 84:
					await physics_frame
				var context := "%d %d %s" % [model, k, str(left)]
				check(bot.upright() and bot.planted(), context + " not stable")
				check(
					(bot.get_node("FootL").position.x > bot.get_node("FootR").position.x) == left,
					context + " boot"
				)
				clear_gloves(bot, context)
				var glove := bot.pelvis.to_local(
					bot.get_node("Fore" + bot.lead_hand + "/Glove").global_position
				)
				var other := bot.pelvis.to_local(
					bot.get_node("Fore" + Stance.other(bot.lead_hand) + "/Glove").global_position
				)
				check(glove.distance_to(other) > .17, context + " fists too close")
				match k:
					Stance.PEEK:
						check(minf(glove.y, other.y) > .68, context + " open visor")
					Stance.SHELL:
						check(other.y - glove.y > .25, context + " missing split guard")
					Stance.SLUGGER:
						check(absf(glove.z - other.z) > .62, context + " narrow")
				bot.guarding = true
				for i in 54:
					await physics_frame
				check(bot.upright(), context + " high guard lost balance")
				clear_gloves(bot, context + " guard")
				bot.high_guard = false
				for i in 54:
					await physics_frame
				clear_gloves(bot, context + " low guard")
	print("Checked 64 postures, support and both gloves")


func hands() -> void:
	var bot: Rig = ring.rig
	var foe: Rig = ring.rival
	var p := P.new()
	p.stance.left = true
	p.stance.hands[str(A.HOOK)] = 4
	var ai := AI.new(5, p)
	for move in [A.JAB, A.CROSS, A.HOOK]:
		bot.reset(false, {}, null, p.stance)
		ai.strike(bot, foe, move)
		check(bot.attacking and bot.hand == ("L" if move == A.JAB else "R"), "Wrong punch hand")
		bot.hp.ArmL = 2
		bot.update_lead()
		check(bot.lead_hand == "L", "Changed mid punch")
	bot.reset(false, {}, null, p.stance)
	bot.hp.ArmL = 2
	bot.update_lead()
	check(bot.lead_hand == "R", "Low HP switch")
	bot.hp.ArmL = bot.capacity.ArmL
	bot.update_lead()
	check(bot.lead_hand == "L", "Repair")
	bot.boxing.switch_at = 0
	bot.hp.ArmL = 2
	bot.update_lead()
	check(bot.lead_hand == "L", "Switch disabled")
	bot.faults[&"ArmL"] = true
	bot.update_lead()
	check(
		(
			bot.lead_hand == "R"
			and p.can_execute(A.JAB, bot, foe, 1., true)
			and not p.can_execute(A.CROSS, bot, foe, 1., true)
		),
		"Fault gate"
	)
	bot.reset(false, {"ArmL": 0}, null, p.stance)
	check(bot.lead_hand == "R" and not bot.has_node("ArmL"), "Lost hand")
	ai.strike(bot, foe, A.JAB)
	check(bot.attacking and bot.hand == "R", "Jab with surviving hand")


func run() -> void:
	ring = load("res://scenes/Main.tscn").instantiate()
	ring.save_path = "user://stance_%d.json" % OS.get_process_id()
	root.add_child(ring)
	current_scene = ring
	await process_frame
	await editor_check()
	ring.set_process(false)
	await postures()
	hands()
	for suffix in ["", ".match"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ring.save_path + suffix))
	print("Checked editor, storage, replay, mirrored attacks, wear, repair and faults")
	quit(int(failed))
