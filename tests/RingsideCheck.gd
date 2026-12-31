# A complete Main presentation, two short rounds and the real corner panel.
extends "res://tests/MenuCheck.gd"

const Phase = Ref.Phase
const Moves = preload("res://scripts/ShowMove.gd")
const Tape = preload("res://scripts/MatchTape.gd")


func enter(left: int, right: int, skip: int) -> void:
	menu.selected(left + 1, 0)
	menu.selected(right + 1, 1)
	menu.roster.guests[0].kit.greeting = Moves.SALUTE
	menu.roster.guests[1].kit.greeting = Moves.WARMUP
	stage.start_bout(4351)
	var judge = stage.judge
	var start_x: Array = [stage.rig.pelvis.position.x, stage.rival.pelvis.position.x]
	var air := [0, 0]
	var steps := [0, 0]
	var swing := [0, 0]
	var low := [INF, INF]
	var high := [-INF, -INF]
	var initial: float = judge.remaining
	var arm := ""
	var before := 0.
	for t in 870:
		if t == skip:
			arm = "Arm" + stage.rig.lead_hand
			before = stage.rig.targets[arm]
			press(KEY_ENTER)
			check(stage.subject == -1 and judge.intro == 2., "Entrance skip")
		await physics_frame
		if judge.phase != Phase.INTRO:
			break
		if t == skip and t > 0:
			check(absf(stage.rig.targets[arm] - before) < .05, "Salute snapped on skip")
		for i in 2:
			var bot = stage.bots[i]
			if t > 20 and not bot.foot_down(bot.forward_foot) and not bot.foot_down(bot.rear_foot):
				air[i] += 1
			if bot.feet.swing and bot.feet.swing != swing[i]:
				steps[i] += 1
			swing[i] = bot.feet.swing
			if judge.intro > 2. and stage.subject != i:
				var hand: Node3D = bot.get_node("Fore" + bot.lead_hand + "/Glove")
				var h: float = hand.global_position.y - bot.pelvis.global_position.y
				low[i] = minf(low[i], h)
				high[i] = maxf(high[i], h)
	check(judge.phase == Phase.FIGHT and judge.remaining == initial, "Opening clock changed")
	check(judge.score == [0, 0] and judge.hits == [0, 0], "Points for the entrance")
	for i in 2:
		var bot = stage.bots[i]
		var dx: float = bot.pelvis.position.x - start_x[i]
		var span: float = high[i] - low[i] if skip < 0 else 0.
		print("%s / skip %d / %d steps / %.3f m / air %d / waiting glove %.2f m" % [
			bot.kit.title, skip, steps[i], dx, air[i], span
		])
		check(steps[i] >= 2 and absf(dx - bot.Ringside.APPROACH) < .12, "Opening distance")
		check(bot.stance_loaded() and bot.feet.swing == 0 and not air[i], "Gong before landing")
		check(bot.ringside.weight == 0. and bot.live and bot.upright(), "Late greeting")
		check(stage.brains[i].strikes == 0 and bot.stamina >= 99.95, "Entrance charged to fight")
		if skip < 0:
			check(span > .10, "Other fighter idle during introduction")


func between_rounds() -> void:
	var j = stage.judge
	var bot = stage.rig
	var side := "L" if bot.lead_hand == "R" else "R"
	var arm := "Arm" + side
	bot.hp[arm] = int(bot.capacity[arm] * .53)
	bot.stamina = 37.
	j.record_hit(0, 9)
	j.remaining = .008
	var inspect := 0
	for t in 1300:
		await physics_frame
		if j.phase == Phase.CORNER:
			break
		if j.phase == Phase.RETURNING and bot.ringside.weight > .65:
			check(bot.ringside.focus == side, "Inspected the healthy glove")
			if bot.targets.Head < -.16:
				inspect += 1
	print("Corner / inspected ", inspect, " ticks, phase ", j.phase)
	check(inspect >= 12 and bot.upright(), "No inspection on approach to corner")
	check(stage.walk.parked == [true, true] and stage.walk.elapsed < stage.B.RETURN_LIMIT,
			"Reached break on timeout")
	check(paused and stage.corner.visible and j.phase == Phase.CORNER, "Missing break")
	var still: Transform3D = bot.pelvis.global_transform
	var time: float = bot.ringside.time
	for t in 10:
		await physics_frame
	check(still == bot.pelvis.global_transform and time == bot.ringside.time, "Moved during repairs")
	var after: int = stage.corner.plans[0].health[arm]
	stage.advance_round()
	check(not paused and j.round_number == 2 and j.intro == 2., "Round restarted entrance")
	var mark: float = bot.pelvis.position.x
	var ready := false
	for t in 250:
		await physics_frame
		if j.phase == Phase.FIGHT:
			break
		ready = ready or bot.ringside.weight > .9
		check(not bot.ringside.entering and bot.stride == 0., "Duplicate walk-in")
	check(ready and bot.ringside.weight == 0. and bot.hp[arm] == after, "Corner plan lost")
	check(absf(bot.pelvis.position.x - mark) < .09 and j.score == [9, 0], "Moved off mark")


func verdict() -> void:
	var j = stage.judge
	j.record_hit(1, 4)
	j.remaining = .008
	var bowed := false
	var raised := false
	for t in 1800:
		await physics_frame
		if stage.celebration:
			bowed = bowed or stage.rival.targets.Head < -.30
			raised = raised or stage.rig.gesture.weight > .95
		if stage.scorecard.visible:
			break
	print("Decision ", j.score, " / bow ", bowed, " / celebration ", raised)
	check(stage.walk.parked == [true, true] and stage.walk.elapsed < stage.B.RETURN_LIMIT,
			"Reached scorecard on timeout")
	check(stage.scorecard.visible and j.winner == 0 and j.score == [9, 4], "Verdict changed")
	check(bowed and raised and stage.rival.gesture.weight == 0., "Wrong winner or loser")
	check(stage.tape.counts.has(Tape.ENTRY_STATUS) and stage.tape.counts.has(Tape.VICTORY_STATUS),
			"Missing replay chapters")


func run() -> void:
	await start()
	press(KEY_SPACE)
	stage.rounds = 2
	await enter(1, 4, 0)
	stage.leave_bout()
	await enter(2, 3, 155)
	stage.leave_bout()
	await enter(0, 5, -1)
	await between_rounds()
	await verdict()
	stage.free()
	for suffix in ["", ".garage", ".match", ".menu"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	quit(int(failed))
