extends "res://scripts/ContactStand.gd"

const MatchMenu = preload("res://scripts/MatchMenu.gd")
@export var with_menu := false
@export var physical_body_balance := false
var menu: MatchMenu
var menu_controller: Script
var training := false
var drill := preload("res://scripts/Practice.gd").new()
var duel: MatchMenu.Duel:
	get:
		return menu.duel if menu else null
var swap_button: Button
const Show = preload("res://scripts/ShowMove.gd")
var skip_button: Button
var celebration := false
var show_time := 0.
var subject := -1
var camera_angle := 0.
var cancel_shot := false

const Program = preload("res://scripts/ChipProgram.gd")
const Editor = preload("res://scripts/ChipEditor.gd")
const Brain = preload("res://scripts/BoxerAI.gd")
const Referee = preload("res://scripts/Referee.gd")
const Phase = Referee.Phase
const Walk = preload("res://scripts/CornerWalk.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const Replay = preload("res://scripts/ReplayPanel.gd")
var tape := Tape.new()
var wear_view := preload("res://scripts/WearView.gd").new()
const Collision = preload("res://scripts/CollisionDamage.gd")
var collisions := Collision.new()
var replay := Replay.new()
var walk: Walk
var gong: AudioStreamPlayer
const DEFAULT_NAMES := ["Янтарь", "Рубин"]
const Garage = preload("res://scripts/Garage.gd")
var names := DEFAULT_NAMES.duplicate()
var garage: Garage
var garage_button: Button
const Loadout = preload("res://scripts/ChipLoadout.gd")
const CornerUI = preload("res://scripts/CornerPanel.gd")
const Card = preload("res://scripts/ScoreCard.gd")
var save_path := Loadout.FILE
var loadouts: Array
# Snapshot the programs and the starting pack. Round edits affect only
# the live robots and cannot mutate the garage or add a fourth chip.
var profiles: Array
var installed := [0, 2]
var history: Array = []
var corner: CornerUI
var service := preload("res://scripts/ServiceBreak.gd").new()
var scorecard: Card
var keys: HBoxContainer
var banner := Panel.new()
var pause_help := Label.new()
var result_shade := ColorRect.new()
const Steel = preload("res://scripts/SteelUI.gd")
var length_button: Button
var stats_button: Button
var analysis_button: Button
var review_panel := preload("res://scripts/MatchReview.gd").new()
var round_label: Label
var length_index := 0
var rounds := B.ROUNDS
var settings: HBoxContainer
var rounds_label: Label
var match_seed := 0
var editor: Editor
var editor_button: Button
var judge := Referee.new()
var bots: Array[Rig] = []
var brains: Array[Brain] = []
var builds := [false, false]
var last_hit := ""
var last_time := 0.0
var landed := [0, 0]
var panels: Array[Dictionary] = []
var scores: Array[Label] = []
var time_label: Label
var start_button: Button
var leave_button: Button
const Broadcast = preload("res://scripts/FightCamera.gd")
var broadcast := Broadcast.new()
var match_paused := false
var mechanic := preload("res://scripts/MechanicPanel.gd").new()
var mechanic_button: Button
var resume_after_review := false
var restore_hidden_hud := false
var hud: CanvasLayer
var pause_button: Button
var camera_button: Button
var ring_physics := preload("res://scripts/RingPhysics.gd").new()
var ring_view := preload("res://scripts/RingView.gd").new()
var dock := preload("res://scripts/DockArena.gd").new()
var original: Array[MeshInstance3D] = []
var venue_button: Button
var backdrop: Array[MeshInstance3D] = []
var rear_visible := true
var kick_direction := 0.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	loadouts = Loadout.load_pair(save_path)
	if with_menu:
		menu_controller = rig.get_script()
		for profile in loadouts:
			if not profile.kit:
				profile.kit = Loadout.Kit.new()
	if DisplayServer.get_name() != "headless":
		gong = AudioStreamPlayer.new()
		gong.stream = bell_sound()
		gong.volume_db = -8.0
		add_child(gong)
	bots = [rig, rival]
	for bot in bots:
		bot.process_mode = Node.PROCESS_MODE_PAUSABLE
		bot.dueling = true
		bot.sparring = true
	super()
	if sounds:
		sounds.process_mode = Node.PROCESS_MODE_PAUSABLE
		gong.process_mode = Node.PROCESS_MODE_PAUSABLE
		sounds.played.connect(record_sound)
	if with_menu:
		menu = MatchMenu.new()
		hud.add_child(menu)
		hud.move_child(menu, corner.get_index())
		menu.build(self)


func record_sound(stream: AudioStreamWAV, db: float, pitch: float) -> void:
	tape.cue(stream, db, pitch)


func ring_bell() -> void:
	gong.play()
	tape.cue(gong.stream, gong.volume_db, gong.pitch_scale)


func build_ring() -> void:
	var first := get_child_count()
	build_workshop()
	for i in range(first, get_child_count()):
		var part := get_child(i)
		if part is MeshInstance3D:
			original.append(part)
			if part.position.z < -2.15:
				backdrop.append(part)
	add_child(dock)
	add_child(ring_physics)
	add_child(ring_view)
	add_child(wear_view)
	for part in original:
		part.hide()


func change_venue() -> void:
	if not setup_allowed() or scorecard.visible:
		return
	dock.visible = not dock.visible
	for part in original:
		part.visible = not dock.visible
	rear_visible = true
	venue_button.text = "[V] Док 07" if dock.visible else "[V] Цех"
	show_background()


func show_background() -> void:
	ring_view.sightline(camera.position)
	if dock.visible:
		return
	var show_rear := camera.position.z > -2.06
	if show_rear != rear_visible:
		rear_visible = show_rear
		for part in backdrop:
			part.visible = show_rear


# A short brass bell with faster decay on the upper partials.
func bell_sound() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(2 * sound.mix_rate * 2)
	for i in 2 * sound.mix_rate:
		var t := float(i) / sound.mix_rate
		var wave := 0.44 * sin(TAU * 542 * t) + 0.24 * sin(TAU * 547 * t)
		wave += 0.21 * sin(TAU * 1307 * t) * exp(-3 * t) + 0.11 * sin(TAU * 2045 * t) * exp(-7 * t)
		var envelope := smoothstep(0, 0.003, t) * exp(-2.2 * t) * (1.0 - smoothstep(1.7, 2.0, t))
		samples.encode_s16(2 * i, roundi(wave * envelope * 32767))
	sound.data = samples
	return sound


func select_build(index: int) -> void:
	builds[0] = index == 1
	prepare()


func setup_pair() -> Array:
	return menu.fighters() if menu else loadouts


func leave_bout() -> void:
	prepare()
	if menu:
		menu.open_setup(training)


func prepare() -> void:
	if replay.visible or service.visible or judge.phase in [Phase.CORNER, Phase.RETURNING]:
		return
	if match_paused:
		toggle_pause()
	celebration = false
	subject = -1
	cancel_shot = false
	replay.clear()
	tape = Tape.new()
	judge = Referee.new()
	judge.round_limit = rounds
	judge.round_seconds = B.ROUND_LENGTHS[length_index]
	if drill.active:
		drill.reset()
		judge.round_limit = 1
		judge.round_seconds = drill.SECONDS
	judge.remaining = judge.round_seconds
	brains = []
	history = []
	landed = [0, 0]
	scorecard.hide()
	stats_button.hide()
	var picked := setup_pair()
	profiles = [picked[0].copy(), picked[1].copy()]
	for i in 2:
		if not profiles[i].kit:
			profiles[i].kit = Loadout.Kit.new(builds[i])
	installed = [profiles[0].choice, profiles[1].choice]
	reset_ring()
	refresh_programs()


func reset_ring(plans: Array = []) -> void:
	# Keep ring nodes and references intact. Switch only before a new bout.
	if menu and plans.is_empty():
		var living := menu.home.enabled_option("living_robots")
		var controller: Script = menu_controller if living else Rig
		for i in bots.size():
			var bot := bots[i]
			if bot.get_script() != controller:
				bot.set_script(controller)
				bot.opponent = i == 1
				bot.dueling = true
				bot.sparring = true
		physical_body_balance = living
	wear_view.clear()
	walk = null
	collisions = Collision.new()
	ring_physics.reset()
	ring_view.display({})
	if sounds:
		sounds.reset()
		gong.stop()
	broadcast.reset()
	last_hit = ""
	last_time = 0.0
	flash = 0
	for i in 2:
		var robot := bots[i]
		robot.position = Vector3((i - 0.5) * B.OPENING_DISTANCE, 0, 0)
		robot.reset(
			builds[i],
			plans[i].health if not plans.is_empty() else {},
			profiles[i].kit,
			profiles[i].make_chip(installed[i]).stance
		)
		robot.modules = (plans[i].modules if not plans.is_empty() else profiles[i].modules).copy()
		if not plans.is_empty():
			robot.faults = plans[i].faults.duplicate()
			robot.cpu_heat = plans[i].cpu_heat
		names[i] = robot.kit.title if not robot.kit.title.is_empty() else DEFAULT_NAMES[i]
		if duel:
			names[i] = duel.title(i)
		var label: Label = panels[i].nameplate
		label.text = names[i].to_upper()
		label.tooltip_text = names[i]


func start_bout(bout_seed: int) -> void:
	if not setup_allowed() or (duel and not duel.can_start()):
		return
	if menu and menu.visible:
		menu.enter_ring()
	prepare()
	present_round(true)
	match_seed = bout_seed
	tape.begin(self)
	wear_view.bind_links(tape, tape.tracks)
	start_brains()
	judge.start()
	if with_menu and not drill.active:
		judge.intro += 2. * Show.INTRO
		track_show(0.)


func present_round(first: bool) -> void:
	# Exercises start from a prescribed distance. Set the opening mark
	# before binding the replay and before the first physics tick.
	if with_menu and not drill.active:
		for bot in bots:
			if bot.has_method("enter_round"):
				bot.enter_round(first)


func start_brains() -> void:
	brains = []
	for i in 2:
		var chip: Program = profiles[i].make_chip(installed[i])
		bots[i].wear_rng.seed = match_seed + 7919 * judge.round_number + 101 * i
		brains.append(
			Brain.new(
				match_seed + 43 * (judge.round_number - 1) + i,
				chip,
				bots[i].kit.clock(),
				bots[i].modules
			)
		)
		bots[i].audit = brains[i].stats
		bots[i].audit.sample(bots[i])
		if training:
			brains[i].cpu.trace = Brain.Scheduler.Log.new()
		if not history.is_empty():
			brains[i].program.memory = history[-1][i].program.memory
			brains[i].program.memory.new_round()
			brains[i].program.readout.scars = history[-1][i].program.readout.scars.duplicate()
	history.append(brains)
	if sounds:
		sounds.play(RingAudio.Cue.READY, -10)


func start_walk() -> void:
	walk = Walk.new()
	if gong:
		ring_bell()
	keys.hide()
	for i in 2:
		brains[i].stop(bots[i])


func show_decision() -> void:
	if sounds:
		sounds.announce(judge.winner, names)
	if with_menu and not drill.active and judge.winner >= 0 and bots[judge.winner].upright():
		celebration = true
		cancel_shot = false
		show_time = -.42
		track_show(0.)
	else:
		reveal_result()


func reveal_result() -> void:
	celebration = false
	subject = -1
	for bot in bots:
		bot.gesture.stop()
	scorecard.display(judge.records, names)
	scorecard.modulate.a = 0.
	scorecard.create_tween().tween_property(scorecard, "modulate:a", 1., .25)
	stats_button.show()
	if tape.recording:
		tape.finish(judge)
		replay.offer(tape)
		if drill.active:
			replay.cancel_auto()
			var last: String = menu.exercises.previous[drill.lesson] if menu else ""
			scorecard.show_exercise(drill, brains[drill.side], last)
			replay.result_row.position.y = scorecard.practice.get_rect().end.y + 8
			if menu:
				menu.exercises.previous[drill.lesson] = (
					"В прошлый раз    ·    Зачтено %d    ·    Урон нанесён %d    /    получен %d"
					% [drill.count, judge.damage[0], judge.damage[1]]
				)


func track_show(dt: float) -> void:
	var next := -1
	var progress := 0.
	if celebration:
		show_time += dt
		if show_time >= Show.WIN:
			reveal_result()
			return
		next = judge.winner
		progress = show_time / Show.WIN
	elif judge.phase == Phase.INTRO and judge.intro > 2.:
		var elapsed := 2. * Show.INTRO + 2. - judge.intro
		next = 0 if elapsed < Show.INTRO else 1
		progress = elapsed / Show.INTRO - next
	if next != subject and next >= 0:
		var axis := bots[next].pelvis.global_basis.x
		camera_angle = atan2(axis.z, axis.x)
	subject = next
	for i in 2:
		var bot := bots[i]
		if subject == i:
			var id := Show.COUNT + bot.kit.celebration if celebration else bot.kit.greeting
			bot.gesture.sample(bot, id, progress)
		else:
			bot.gesture.stop()


func skip_show() -> void:
	if match_paused:
		return
	if celebration:
		reveal_result()
	elif subject >= 0 and judge.phase == Phase.INTRO:
		judge.intro = 2.
		track_show(0.)


func portrait() -> void:
	var bot := bots[subject]
	# Leave both fighters in frame for their first steps and the reaction
	# to a points decision. The selected greeting and victory keep their clocks.
	if physical_body_balance and broadcast.mode in [Broadcast.TV, Broadcast.DIRECTOR]:
		if celebration:
			if show_time < .50 and bots[1 - subject].upright():
				return
		elif judge.intro > 2. + 2. * Show.INTRO - .54:
			return
	var t := show_time / Show.WIN if celebration else (2. - judge.intro) / Show.INTRO + 2. - subject
	# Keep the lens on the clear side of the opponent, with headroom for raised gloves.
	var sweep := smoothstep(0., 1., t)
	var side := 1. if subject == 0 else -1.
	var angle := camera_angle + side * (.92 - .31 * sweep)
	var focus := (
		bot.pelvis.global_position.slide(Vector3.UP) + Vector3.UP * (1.20 if celebration else 1.16)
	)
	camera.fov = 43.
	var radius := 4.39
	if physical_body_balance and celebration:
		# Frame the tallest salute below the verdict, even with a tall
		# chassis. Use link lengths so a moving glove cannot pump the zoom.
		var top: float = bot.hip_height + B.ANKLE_Y + .57 * bot.kit.core_scale().y
		top += B.UPPER_ARM + B.LOWER_ARM + .16
		focus.y = .53 * top
		radius = top / (2. * tan(deg_to_rad(camera.fov * .5)) * .72)
		if walk:
			# After a decision the winner stands against the corner ropes.
			angle = atan2(-focus.z, -focus.x) + side * (.53 - .22 * sweep)
	camera.position = (
		focus
		+ Vector3(cos(angle), 0, sin(angle)) * radius
		+ Vector3.UP * (.37 - .51 * sweep)
	)
	camera.look_at(focus)


func finish_walk() -> void:
	judge.after_walk()
	for bot in bots:
		bot.stride = 0.0
	var panel: Control
	if judge.phase == Phase.FINISHED:
		keys.show()
		show_decision()
		return
	else:
		corner.open(bots, installed, profiles, judge, duel.order if duel else [])
		get_tree().paused = true
		panel = corner
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE)


func finish_corner() -> void:
	if judge.phase != Phase.CORNER:
		return
	if duel and not corner.finish_turn(judge):
		return
	advance_round()


func advance_round() -> void:
	if judge.phase != Phase.CORNER:
		return
	get_tree().paused = false
	corner.close()
	for i in 2:
		var plan = corner.plans[i]
		installed[i] = plan.choice if plan.choice in plan.choices() else plan.packed[0]
	reset_ring(corner.plans)
	present_round(false)
	judge.next_round()
	if tape.recording:
		tape.bind_round(bots)
		wear_view.bind_links(tape, tape.tracks)
	start_brains()
	refresh_programs()
	keys.show()


func _exit_tree() -> void:
	if (
		match_paused
		or replay.visible
		or judge.phase == Phase.CORNER
		or service.visible
		or (menu and menu.visible)
	):
		get_tree().paused = false


func resume_service() -> void:
	if not service.visible or not service.apply(bots):
		return
	get_tree().paused = false
	last_hit = "Перезапуск завершён"
	last_time = 1.


func _physics_process(dt: float) -> void:
	if menu and menu.visible:
		return
	if service.visible:
		service.tick(dt)
		return
	if match_paused or replay.visible:
		return
	if judge.phase != Phase.CORNER:
		tape.capture(judge)
	flash = maxf(0, flash - dt)
	last_time = maxf(0, last_time - dt)
	if subject >= 0 or celebration or judge.phase == Phase.INTRO:
		track_show(dt)
	if judge.phase in [Phase.READY, Phase.FINISHED]:
		return
	if judge.phase == Phase.CORNER:
		if corner.waiting:
			return
		judge.tick(dt, [], [])
		corner.update_clock(judge.corner_left)
		if judge.corner_left <= 0.000001:
			finish_corner()
		return
	if sounds:
		sounds.footsteps(bots, dt)
	if judge.phase == Phase.RETURNING:
		if walk.tick(bots, dt):
			finish_walk()
		return
	if judge.phase == Phase.FIGHT:
		for i in 2:
			brains[i].program.memory.observe(bots[1 - i], dt)
		for bot in bots:
			bot.passive_tick(dt)
		if drill.active:
			drill.observe(bots[drill.side], dt)
		resolve_impacts(dt)
	elif judge.phase in [Phase.COUNT, Phase.RECOVERY]:
		resolve_crashes(collisions.sample(bots, ring_physics, dt, false))
	elif judge.phase == Phase.INTRO:
		collisions.snapshot(bots, ring_physics)
	var previous := judge.phase
	var intro_second := ceili(judge.intro)
	var count_second := floori(judge.elapsed)
	var left_down: int = judge.knockdowns[0]
	var right_down: int = judge.knockdowns[1]
	judge.tick(
		dt,
		[rig.upright(), rival.upright()],
		[has_hands(rig), has_hands(rival)],
		[rig.head_shock, rival.head_shock],
		[rig.hp.LegL + rig.hp.LegR > 0, rival.hp.LegL + rival.hp.LegR > 0]
	)
	if drill.active and previous == Phase.FIGHT and judge.phase in [Phase.COUNT, Phase.RECOVERY]:
		drill.interrupted(bots[drill.side], brains[drill.side])
	if judge.knockdowns[0] > left_down or judge.knockdowns[1] > right_down:
		tape.mark(
			"Двойной нокдаун" if judge.double_down else "Нокдаун",
			550. if judge.double_down else 250.
		)
	if judge.knockdowns[0] > left_down:
		rig.register_down()
	if judge.knockdowns[1] > right_down:
		rival.register_down()
	# The bell interrupts a count, but cannot restore a destroyed chassis
	# or a CPU that has already shut down permanently.
	if judge.phase != Phase.FINISHED and (rig.disabled or rival.disabled):
		if (
			judge.phase == Phase.RETURNING
			or (rig.disabled and not rig.overloaded)
			or (rival.disabled and not rival.overloaded)
		):
			judge.saved_by_bell = false
			judge.finish(
				-1 if rig.disabled and rival.disabled else int(rig.disabled),
				"Двойной нокаут" if rig.disabled and rival.disabled else "Нокаут"
			)
	if sounds:
		if previous == Phase.INTRO:
			if judge.phase == Phase.FIGHT:
				ring_bell()
			elif intro_second <= 3 and ceili(judge.intro) < intro_second:
				sounds.play(RingAudio.Cue.READY, -10, 1.12)
		elif (
			previous == Phase.COUNT
			and judge.phase == Phase.COUNT
			and floori(judge.elapsed) > count_second
		):
			var urgent := judge.elapsed >= 8.0
			sounds.play(RingAudio.Cue.COUNT, -7 if urgent else -10, 1.25 if urgent else 1.0)
	for bot in bots:
		if bot.audit:
			bot.audit.sample(bot)
			if judge.phase in [Phase.FINISHED, Phase.RETURNING]:
				bot.audit = null
		bot.live = judge.phase == Phase.FIGHT
		bot.dynamics.observe(bot, rival if bot == rig else rig, judge.phase == Phase.COUNT, dt)
	if judge.phase == Phase.RETURNING:
		start_walk()
		return
	if (
		judge.phase in [Phase.FIGHT, Phase.RECOVERY, Phase.COUNT]
		and (not rig.faults.is_empty() or not rival.faults.is_empty())
		and service.open_if_needed(bots, names, duel.order if duel else [])
	):
		update_panel(0)
		update_panel(1)
		update_board()
		get_tree().paused = true
		return
	if judge.phase == Phase.FINISHED:
		if rig.overloaded or rival.overloaded:
			judge.verdict = (
				"Двойная перегрузка ЦПУ"
				if rig.overloaded and rival.overloaded
				else (
					"Нокаут · Перегрузка ЦПУ"
					if judge.winner >= 0
					else "Двойной нокаут · Перегрузка ЦПУ"
				)
			)
		show_decision()
	for i in 2:
		if judge.phase == Phase.FIGHT:
			if brains[i].cpu.trace:
				brains[i].cpu.trace.remaining = judge.remaining
			brains[i].decide(bots[i], bots[1 - i], dt)
		elif judge.phase in [Phase.COUNT, Phase.RECOVERY]:
			brains[i].step_aside(bots[i], bots[1 - i])
		else:
			brains[i].stop(bots[i])
			if judge.phase == Phase.FINISHED:
				if not bots[i].upright() and not bots[i].disabled:
					bots[i].disabled = true
					bots[i].knock_down()
				elif bots[i].attacking:
					bots[i].recoil()


func has_hands(bot: Rig) -> bool:
	return bot.hp.ArmR + bot.hp.ArmL > 0


func resolve_impacts(dt := 1. / 120.) -> void:
	var hits: Array[Hit] = [null, null]
	for i in 2:
		if bots[i].can_hit() and bots[1 - i].upright():
			var hit := Hit.new()
			if hit.sample(bots[i], bots[1 - i]):
				hits[i] = hit
	var crashes := collisions.sample(bots, ring_physics, dt, hits[0] != null or hits[1] != null)
	for i in 2:
		var hit := hits[i]
		if not hit:
			continue
		var other := bots[1 - i]
		var shock_scale := other.shock_resistance(hit.zone)
		hit.resolve(bots[i], other)
		other.dynamics.absorb(other, hit)
		if bots[i].audit:
			bots[i].audit.contact(hit)
		if drill.active and i == drill.side:
			drill.impact(hit, brains[i])
		show_hit(hit)
		kick_direction = hit.drive.normalized().dot(camera.global_basis.x)
		if not hit.blocked:
			judge.record_hit(i, hit.damage)
			landed[i] += 1
		last_time = 1.2
		last_hit = (
			"%s  ·  %s  −%d" % [names[i], "Блок" if hit.blocked else ZONES[hit.zone], hit.damage]
		)
		if hit.zone != &"Torso" and other.hp[hit.zone] == 0:
			last_hit = "%s  ·  Отрыв  ·  %s" % [names[1 - i], ZONES[hit.zone]]
		tape.impact(hit, last_hit, hit.zone != &"Torso" and other.hp[hit.zone] == 0)
		if (
			other.upright()
			and (
				(hit.zone == &"Head" and hit.impulse >= B.HEAD_SHOCK * shock_scale)
				or (
					hit.zone == &"Torso"
					and not physical_body_balance
					and hit.impulse >= (B.KICK_SHOCK if hit.kick else B.BODY_SHOCK) * shock_scale
				)
			)
		):
			if hit.zone == &"Head":
				other.head_impact()
			else:
				other.knock_down()
	resolve_crashes(crashes)


func resolve_crashes(crashes: Array) -> void:
	var strongest := 0
	for i in 2:
		for hit: Collision.Crash in crashes[i].values():
			Collision.apply(bots[i], hit)
			if not hit.damage:
				continue
			var lost: bool = hit.zone != &"Torso" and bots[i].hp[hit.zone] == 0
			var title := (
				"%s · %s · %s −%d"
				% [names[i], Collision.LABEL[hit.surface], ZONES[hit.zone], hit.damage]
			)
			if lost:
				title = "%s · Отрыв · %s" % [names[i], ZONES[hit.zone]]
			tape.impact(hit, title, lost)
			if hit.damage > strongest:
				strongest = hit.damage
				last_hit = title
				last_time = 1.2
				kick_direction = 0.
				play_impact(hit)


func build_controls() -> void:
	var layer := CanvasLayer.new()
	hud = layer
	add_child(layer)
	result_shade.color = Color("#07080abf")
	result_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_shade.size = Vector2(1100, 680)
	result_shade.hide()
	layer.add_child(result_shade)
	banner.position = Vector2(261, 8)
	banner.size = Vector2(578, 65)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backing := style(Color("#101215f2"), 0)
	backing.border_color = Color("#595650")
	backing.set_border_width_all(1)
	backing.set_corner_radius_all(3)
	banner.add_theme_stylebox_override("panel", backing)
	layer.add_child(banner)
	Steel.finish(banner)
	pause_help.position = Vector2(218, 556)
	pause_help.size = Vector2(664, 40)
	pause_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_help.add_theme_stylebox_override("normal", backing)
	pause_help.add_theme_font_size_override("font_size", 15)
	pause_help.text = "ПКМ   Вращать       Колесо   Масштаб       Shift + Tab   Назад       H   Скрыть интерфейс"
	pause_help.hide()
	layer.add_child(pause_help)
	Steel.style_ink(pause_help)
	for i in 2:
		var tint := GOLD if i == 0 else RED
		var board := panel_at(layer, Vector2(18 if i == 0 else 846, 18), 236)
		var heading := HBoxContainer.new()
		board.add_child(heading)
		var title := caption(heading, names[i].to_upper(), 19, tint)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var drops := caption(heading, "", 13, WHITE)
		var setup := caption(board, "", 13, Color("#b4c5d5"))
		var heat := caption(board, "", 13, MINT)
		heat.hide()
		var chip_status := caption(board, "", 13, tint)
		chip_status.mouse_filter = Control.MOUSE_FILTER_PASS
		var telemetry := caption(board, "", 13, MINT)
		telemetry.mouse_filter = Control.MOUSE_FILTER_PASS
		telemetry.hide()
		var meters := {}
		var labels := {}
		for part in ZONES:
			var line := HBoxContainer.new()
			board.add_child(line)
			var label := caption(line, ZONES[part], 13, WHITE)
			label.custom_minimum_size.x = 86
			meters[part] = meter(line, 77, tint)
			var hp_label := caption(line, "", 13, WHITE)
			hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			labels[part] = hp_label
		var state := caption(board, "", 14, MINT)
		var bar := meter(board, 192, MINT)
		panels.append(
			{
				"panel": board.get_parent(),
				"nameplate": title,
				"drops": drops,
				"setup": setup,
				"heat": heat,
				"chip": chip_status,
				"telemetry": telemetry,
				"meters": meters,
				"labels": labels,
				"state": state,
				"bar": bar
			}
		)
	var center := VBoxContainer.new()
	center.position = Vector2(265, 13)
	center.custom_minimum_size.x = 570
	center.add_theme_constant_override("separation", 2)
	layer.add_child(center)
	round_label = caption(center, "", 14, WHITE)
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	center.add_child(row)
	scores.append(caption(row, "", 27, GOLD))
	time_label = caption(row, "", 29, WHITE)
	scores.append(caption(row, "", 27, RED))
	var face: Font = (
		ThemeDB.fallback_font
		if DisplayServer.get_name() == "headless"
		else load("res://ui/RussoOne-Regular.ttf")
	)
	time_label.add_theme_font_override("font", face)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.custom_minimum_size.x = 108
	for item in scores:
		item.add_theme_font_override("font", face)
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.custom_minimum_size.x = 82
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callout = caption(center, "", 19, WHITE)
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result = caption(center, "", 15, MINT)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for label in [round_label, scores[0], time_label, scores[1], callout, result]:
		label.add_theme_color_override("font_outline_color", Color("#0c1524cc"))
		label.add_theme_constant_override("outline_size", 3 if label in [callout, result] else 0)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	keys = HBoxContainer.new()
	keys.position = Vector2(0, 610)
	keys.custom_minimum_size.x = 1100
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 7)
	layer.add_child(keys)
	garage_button = action(keys, "[G] Гараж", open_garage, true)
	editor_button = action(keys, "[C] Чипы", open_editor)
	settings = HBoxContainer.new()
	settings.position = Vector2(0, 552)
	settings.custom_minimum_size.x = 1100
	settings.alignment = BoxContainer.ALIGNMENT_CENTER
	settings.add_theme_constant_override("separation", 10)
	layer.add_child(settings)
	action(settings, "−", change_rounds.bind(-1))
	rounds_label = caption(settings, "", 16, WHITE)
	rounds_label.custom_minimum_size.x = 148
	rounds_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rounds_label.tooltip_text = "N — следующий формат, Shift + N — предыдущий"
	action(settings, "+", change_rounds.bind(1))
	length_button = action(settings, "", cycle_duration)
	venue_button = action(settings, "[V] Док 07", change_venue)
	venue_button.custom_minimum_size.x = 140
	venue_button.tooltip_text = "Сменить арену до начала матча"
	analysis_button = action(keys, "[B] Разбор", open_analysis)
	analysis_button.hide()
	stats_button = action(keys, "[I] Итоги", toggle_stats)
	stats_button.hide()
	start_button = action(keys, "[Пробел] Бой", start_pressed, true)
	swap_button = action(keys, "[X] Реванш со сменой сторон", swapped_rematch)
	swap_button.hide()
	pause_button = action(keys, "[Пробел] Пауза", toggle_pause, true)
	pause_button.custom_minimum_size.x = 173
	skip_button = action(keys, "[Enter] Пропустить", skip_show, true)
	skip_button.hide()
	camera_button = action(keys, "", switch_camera)
	camera_button.custom_minimum_size.x = 218
	mechanic_button = action(keys, "[M] Механик", review)
	mechanic_button.hide()
	leave_button = action(keys, "[R] Прервать бой", leave_bout)
	for item in [garage_button, editor_button, stats_button]:
		item.custom_minimum_size.x = 118
	start_button.custom_minimum_size.x = 184
	leave_button.custom_minimum_size.x = 154
	camera_button.clip_text = true
	camera_button.tooltip_text = "Tab — следующая камера. Shift + Tab — предыдущая."
	scorecard = Card.new()
	layer.add_child(scorecard)
	layer.add_child(review_panel)
	review_panel.watch.connect(watch_round)
	corner = CornerUI.new()
	layer.add_child(corner)
	corner.ready_for_round.connect(finish_corner)
	layer.add_child(service)
	service.confirmed.connect(resume_service)
	editor = Editor.new()
	layer.add_child(editor)
	editor.applied.connect(apply_programs)
	editor.cancelled.connect(close_editor)
	garage = Garage.new()
	layer.add_child(garage)
	garage.cancelled.connect(close_garage)
	garage.applied.connect(apply_garage)
	layer.add_child(mechanic)
	mechanic.closed.connect(close_review)
	var theater := CanvasLayer.new()
	theater.layer = 3
	add_child(theater)
	theater.add_child(replay)
	replay.setup(self)


func swapped_rematch() -> void:
	if duel and judge.phase == Phase.FINISHED and setup_allowed():
		duel.swap()
		start_pressed()


func may_edit() -> bool:
	return setup_allowed() and (not duel or (menu.visible and duel.editing >= 0))


# The editors accept two slots. Never pass the sealed opponent's program
# or rack to either editor, even as the content of a hidden tab.
func editing_pair() -> Array:
	var pair := setup_pair()
	if duel:
		var empty := Loadout.new()
		empty.kit = Loadout.Kit.new()
		pair[1 - duel.editing] = empty
	return pair


func open_garage() -> void:
	if may_edit():
		garage.open(
			editing_pair(),
			bots,
			save_path,
			menu.temporary_sides() if menu else [false, false],
			duel.editing if duel else -1
		)


func close_garage() -> void:
	garage.hide()
	garage.pair = []
	if menu and menu.visible:
		menu.refresh()


func store_setup(pair: Array) -> Error:
	if duel:
		return duel.apply(pair)
	if menu and menu.setup.visible:
		return menu.roster.save(loadouts, pair, save_path)
	var error := Loadout.save_pair(pair, save_path)
	if error == OK:
		loadouts = pair
	return error


func applied_setup() -> void:
	if not menu:
		prepare()
	elif not menu.visible:
		leave_bout()


func apply_garage(pair: Array, edit_chip: bool) -> void:
	var err := store_setup(pair)
	if err != OK:
		garage.status.text = "Ошибка записи. " + error_string(err)
		return
	var index := garage.selected
	close_garage()
	applied_setup()
	if edit_chip:
		open_editor()
		editor.select_robot(index)


func refresh_programs() -> void:
	for i in 2:
		var chip: Program = profiles[i].make_chip(installed[i])
		var extra := roundi(chip.delay(bots[i].kit.clock(), bots[i].modules) * 1000)
		var summary := (
			"%s  ·  %d МГц"
			% [profiles[i].display_chip(installed[i]), chip.load_mhz(bots[i].modules)]
		)
		if extra > 0:
			summary += "  +%d мс" % extra
		panels[i].summary = summary
		panels[i].chip.tooltip_text = "На старте   +%d мс" % extra


func open_editor() -> void:
	if may_edit():
		editor.library_path = save_path + ".library"
		editor.open(
			editing_pair(),
			[] if duel else history,
			menu.temporary_sides() if menu else [false, false],
			duel.editing if duel else -1
		)


func close_editor() -> void:
	editor.hide()
	editor.drafts = []
	editor.last_bout = []
	if menu and menu.visible:
		menu.refresh()


func apply_programs(pair: Array) -> void:
	var error := store_setup(pair)
	if error != OK:
		editor.show_save_error(error)
		return
	close_editor()
	applied_setup()


func change_rounds(step: int) -> void:
	if setup_allowed():
		rounds = wrapi(rounds + step, 1, B.MAX_ROUNDS + 1)
		prepare()


func cycle_duration() -> void:
	if setup_allowed():
		length_index = (length_index + 1) % B.ROUND_LENGTHS.size()
		prepare()


func watch_round(index: int) -> void:
	if not review_panel.visible or not replay.tape or replay.visible:
		return
	replay.play(false)
	if index >= 0 and index < replay.tape.rounds.size():
		replay.seek(replay.tape.rounds[index])
	replay.exit_button.text = "[Esc] К разбору"


func open_analysis() -> void:
	if judge.phase == Phase.FINISHED and setup_allowed() and not replay.file.visible:
		replay.cancel_auto()
		scorecard.show()
		review_panel.open(history, names, duel != null)
		review_panel.watch_button.visible = replay.tape != null


func toggle_stats() -> void:
	if judge.phase == Phase.FINISHED:
		scorecard.visible = not scorecard.visible


func review() -> void:
	if not training or not can_pause() or judge.phase == Phase.INTRO or mechanic.visible:
		return
	resume_after_review = not match_paused
	restore_hidden_hud = not hud.visible
	if resume_after_review:
		toggle_pause()
	hud.show()
	mechanic.open(brains, names)


func close_review() -> void:
	mechanic.dismiss()
	if resume_after_review:
		toggle_pause()
	elif restore_hidden_hud:
		hud.hide()


func _input(event: InputEvent) -> void:
	if review_panel.visible and not replay.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo:
				review_panel.handle(
					event.physical_keycode if event.physical_keycode else event.keycode
				)
			get_viewport().set_input_as_handled()
		return
	if mechanic.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo:
				mechanic.handle(event.physical_keycode if event.physical_keycode else event.keycode)
			get_viewport().set_input_as_handled()
		return
	if service.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo:
				service.handle(event.physical_keycode if event.physical_keycode else event.keycode)
			get_viewport().set_input_as_handled()
		return
	if replay.visible:
		replay.handle(event)
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if replay.file.visible:
		return
	if subject >= 0 and event is InputEventKey and event.pressed and not event.echo:
		var show_key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if show_key in [KEY_ENTER, KEY_KP_ENTER]:
			skip_show()
			get_viewport().set_input_as_handled()
			return
		if celebration and show_key in [KEY_B, KEY_F, KEY_M, KEY_L, KEY_X, KEY_SPACE, KEY_I]:
			reveal_result()
	if judge.phase == Phase.FINISHED and replay.tape and setup_allowed():
		if event.is_pressed():
			replay.cancel_auto()
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_B:
					open_analysis()
					get_viewport().set_input_as_handled()
					return
				KEY_F, KEY_L:
					replay.play(event.physical_keycode == KEY_L)
					get_viewport().set_input_as_handled()
					return
				KEY_M:
					scorecard.show()
					replay.pick_file()
					get_viewport().set_input_as_handled()
					return
	if judge.phase in [Phase.CORNER, Phase.RETURNING]:
		return
	if (editor and editor.visible) or (garage and garage.visible):
		if (
			event is InputEventKey
			and event.pressed
			and not event.echo
			and event.physical_keycode == KEY_ESCAPE
		):
			var section = garage if garage.visible else editor
			if editor.visible and editor.stances.visible:
				editor.stances.hide()
			elif editor.visible and editor.coach.visible:
				editor.coach.hide()
			elif editor.visible and editor.series.visible:
				editor.series.hide()
			elif editor.visible and editor.workbench.visible:
				editor.workbench.hide()
			elif section.module_panel.visible:
				section.module_panel.hide()
			elif garage.visible and garage.presentation.visible:
				garage.presentation.hide()
			elif garage.visible:
				garage.go_back()
			else:
				close_editor()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if menu and menu.visible:
			menu.handle(key, event.shift_pressed)
			get_viewport().set_input_as_handled()
		elif menu and judge.phase == Phase.FINISHED and key in [KEY_ESCAPE, KEY_N, KEY_T, KEY_V]:
			leave_bout()
			if key != KEY_ESCAPE:
				menu.handle(key, event.shift_pressed)
			get_viewport().set_input_as_handled()
		elif key == KEY_M and training and can_pause():
			review()
			get_viewport().set_input_as_handled()
		elif key == KEY_H and match_paused:
			hud.visible = not hud.visible
			get_viewport().set_input_as_handled()
		elif key == KEY_TAB or (key == KEY_C and can_pause()):
			switch_camera(-1 if event.shift_pressed else 1)
			get_viewport().set_input_as_handled()
		elif can_pause() and key in [KEY_SPACE, KEY_P, KEY_ESCAPE]:
			toggle_pause()
			get_viewport().set_input_as_handled()
	elif match_paused:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			broadcast.inspect(camera, event.relative, 0)
			get_viewport().set_input_as_handled()
		elif (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			broadcast.inspect(
				camera, Vector2.ZERO, 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			)
			get_viewport().set_input_as_handled()


func can_pause() -> bool:
	return (
		not service.visible
		and judge.phase in [Phase.INTRO, Phase.FIGHT, Phase.COUNT, Phase.RECOVERY]
	)


func toggle_pause() -> void:
	if not can_pause() and not match_paused:
		return
	match_paused = not match_paused
	get_tree().paused = match_paused
	if not match_paused:
		hud.show()
		broadcast.orbit = false
		broadcast.dirty = true
	update_board()


func switch_camera(step := 1) -> void:
	if not can_pause() and not setup_allowed():
		return
	if subject >= 0:
		cancel_shot = true
	broadcast.cycle(step)
	camera_button.text = "[Tab] " + broadcast.title(names)


func setup_allowed() -> bool:
	return (
		not replay.visible
		and not review_panel.visible
		and not celebration
		and not garage.visible
		and not editor.visible
		and judge.phase in [Phase.READY, Phase.FINISHED]
	)


func start_pressed() -> void:
	if setup_allowed():
		start_bout(drill.seed_value() if drill.active else randi())


func _unhandled_key_input(event: InputEvent) -> void:
	if (
		editor.visible
		or garage.visible
		or not event is InputEventKey
		or not event.pressed
		or event.echo
	):
		return
	if judge.phase == Phase.RETURNING:
		return
	if judge.phase == Phase.CORNER:
		if corner.module_panel.visible:
			if event.physical_keycode == KEY_ESCAPE:
				corner.module_panel.hide()
			return
		if event.physical_keycode == KEY_SPACE:
			finish_corner()
		return
	match event.physical_keycode:
		KEY_V:
			change_venue()
		KEY_G:
			open_garage()
		KEY_N:
			change_rounds(-1 if event.shift_pressed else 1)
		KEY_T:
			cycle_duration()
		KEY_X:
			swapped_rematch()
		KEY_I:
			toggle_stats()
		KEY_C:
			open_editor()
		KEY_SPACE:
			start_pressed()
		KEY_R:
			leave_bout()


func update_panel(i: int) -> void:
	var bot := bots[i]
	var board := panels[i]
	# Clear the sides of the frame before the boxers reach their corners.
	board.panel.modulate.a = 1.0 - smoothstep(0.0, 0.65, walk.elapsed) if walk else 1.0
	board.setup.text = "%.1f кг   ·   ЦПУ %d МГц" % [bot.kit.total(), bot.kit.clock()]
	if bot.cpu_heat > 0. or training:
		board.setup.text = "Нагрев ЦПУ   %d%%" % floori(bot.cpu_heat)
	if judge.phase not in [Phase.READY, Phase.FINISHED]:
		var state := ""
		if bot.modules.slots[0] == Loadout.Rack.RESERVE:
			state = (
				"Дублёр готов"
				if bot.reserve_ready()
				else ("Дублёр сработал" if bot.reserve_used else "Дублёр выкл.")
			)
		elif bot.modules.slots[0] == Loadout.Rack.TURBO:
			state = "Разгон −30 мс" if bot.turbo_active() else "Разгон выкл."
		if state:
			board.setup.text = "%s  ·  ЦПУ %d%%" % [state, floori(bot.cpu_heat)]
	board.setup.add_theme_color_override(
		"font_color", RED if bot.cpu_heat >= 70. else Color("#b4c5d5")
	)
	board.heat.visible = training and judge.phase == Phase.FIGHT
	if board.heat.visible:
		var joint := bot.thermal.hottest()
		var level: float = bot.thermal.heat[joint]
		board.heat.text = "Приводы   ·   %s  %d%%" % [bot.thermal.LABELS[joint], roundi(level)] if level >= 1. else "Приводы   ·   холодные"
		board.heat.add_theme_color_override("font_color", RED if level >= 65. else (GOLD if level >= 40. else MINT))
	board.chip.text = board.summary
	board.telemetry.visible = training and judge.phase == Phase.FIGHT
	if judge.phase == Phase.FIGHT:
		var ai := brains[i]
		if training:
			var cpu := ai.cpu
			board.telemetry.text = (
				"Опрос ЦПУ…"
				if cpu.now < B.CPU_WINDOW
				else (
					"%d/%d МГц   ·   очередь %d"
					% [roundi(cpu.used_mhz), cpu.clock, cpu.pending.size()]
				)
			)
			board.telemetry.add_theme_color_override("font_color", RED if cpu.delay > 0. else MINT)
			board.chip.text = profiles[i].display_chip(installed[i])
			if (
				board.telemetry.get_global_rect().has_point(
					board.telemetry.get_global_mouse_position()
				)
				or board.chip.get_global_rect().has_point(board.chip.get_global_mouse_position())
			):
				board.telemetry.tooltip_text = cpu.report() + "\n\n" + ai.program.readout.report()
				board.chip.tooltip_text = (
					bot.boxing.describe(bot.lead_hand)
					+ "\nСостояние   "
					+ ai.program.state_label(ai.program.current_state)
					+ "\n"
					+ cpu.report()
					+ "\n"
					+ ai.program.memory_report()
				)
		if ai.active_slot >= 0:
			var slot: Dictionary = ai.program.slots[ai.active_slot]
			var current: int = ai.active_action if ai.active_action >= 0 else slot.action
			board.chip.text = "%02d  ·  %s" % [ai.active_slot + 1, Program.ACTIONS[current]]
		if training and not ai.combo.plan.is_empty():
			if ai.combo.active:
				board.chip.text = (
					"%d/%d  ·  %s"
					% [
						ai.combo.step + 1,
						ai.combo.plan.moves.size(),
						Program.ACTIONS[ai.combo.plan.moves[ai.combo.step]]
					]
				)
			if board.telemetry.get_global_rect().has_point(
				board.telemetry.get_global_mouse_position()
			):
				board.telemetry.tooltip_text += "\n" + ai.combo.progress()
		if ai.throttle > 0:
			board.chip.text += "  +%d мс" % roundi(ai.throttle * 1000)
	board.drops.text = "Нокдауны   %d" % judge.knockdowns[i]
	for part in ZONES:
		board.meters[part].max_value = bot.capacity[part]
		board.meters[part].value = bot.hp[part]
		var failed := bot.faults.has(part)
		board.labels[part].text = (
			"ОТКАЗ" if failed else (str(bot.hp[part]) if bot.hp[part] else "×")
		)
		board.labels[part].add_theme_color_override("font_color", RED if failed else WHITE)
	report_energy(bot, board.state, board.bar)
	if not bot.upright():
		board.state.text = (
			"Перегрузка ЦПУ"
			if bot.overloaded
			else ("Подъём" if bot.phase == Rig.Phase.RISING else "На настиле")
		)
	elif bot.motion.active and not bot.attacking:
		board.state.text = "%s   %d%%" % [Rig.Motion.LABELS[bot.motion.kind], bot.stamina]
	elif bot.support_side() != 0 and not bot.attacking:
		board.state.text = "Одна опора   %d%%" % bot.stamina
	elif bot.running:
		board.state.text = "Сближение   %d%%" % bot.stamina
	elif bot.attacking and bot.feint:
		board.state.text = Rig.Stance.TRICKS[bot.feint]
	elif bot.attacking and not bot.overheated:
		var title := Rig.Punch.title(bot.technique, bot.hand, bot.low_target, bot.lead_hand)
		board.state.text = "%s   %d%%" % [title, bot.stamina]
	board.panel.visible = training
	var final := judge.phase == Phase.FINISHED
	scores[i].visible = final or not training
	scores[i].add_theme_font_size_override("font_size", 18 if not final else 27)
	scores[i].text = str(judge.score[i]) if final else names[i].to_upper()
	scores[i].text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	scores[i].custom_minimum_size.x = 82 if final else 214


func update_board() -> void:
	round_label.text = (
		"%s    /    РАУНД  %d ИЗ %d"
		% ["ДОК 07" if dock.visible else "ЦЕХ", judge.round_number, judge.round_limit]
	)
	if drill.active:
		round_label.text = (
			"ПРАКТИКА   /   " + drill.TITLES[drill.lesson].to_upper() + "   /   " + names[0]
		)
	var showing := subject >= 0 and not match_paused
	banner.visible = not showing
	pause_help.visible = match_paused
	result_shade.visible = scorecard.visible and not showing
	time_label.add_theme_color_override(
		"font_color", RED if judge.remaining <= 10. and judge.phase == Phase.FIGHT else WHITE
	)
	round_label.add_theme_color_override("font_color", GOLD if match_paused else WHITE)
	time_label.get_parent().visible = not showing
	round_label.visible = not showing
	callout.add_theme_font_size_override("font_size", 26 if showing else 19)
	skip_button.visible = subject >= 0 and not match_paused
	pause_button.visible = can_pause()
	mechanic_button.visible = training and can_pause() and judge.phase != Phase.INTRO
	pause_button.text = "[Пробел] Продолжить" if match_paused else "[Пробел] Пауза"
	camera_button.visible = (setup_allowed() and not scorecard.visible) or can_pause()
	camera_button.text = "[Tab] " + broadcast.title(names)
	settings.visible = not menu and setup_allowed() and not scorecard.visible
	rounds_label.text = "[N] Раунды   %d" % rounds
	length_button.text = "[T] Раунд   %d с" % judge.round_seconds
	analysis_button.visible = judge.phase == Phase.FINISHED and setup_allowed()
	stats_button.text = "[I] Скрыть" if scorecard.visible else "[I] Итоги"
	var clock_seconds := ceili(judge.remaining)
	time_label.text = "%02d:%02d" % [floori(clock_seconds / 60.0), clock_seconds % 60]
	garage_button.visible = may_edit()
	editor_button.visible = may_edit()
	start_button.visible = setup_allowed()
	swap_button.visible = duel and judge.phase == Phase.FINISHED and setup_allowed()
	leave_button.visible = match_paused or (judge.phase == Phase.FINISHED and not celebration)
	leave_button.text = "[R] Новый бой" if judge.phase == Phase.FINISHED else "[R] Прервать бой"
	start_button.text = ("[Пробел] Реванш" if judge.phase == Phase.FINISHED else "[Пробел] Бой")
	callout.add_theme_color_override("font_color", WHITE)
	result.text = ""
	match judge.phase:
		Phase.READY:
			callout.text = "Подготовка к бою"
			result.text = "%d × %d с" % [judge.round_limit, judge.round_seconds]
			if judge.round_limit > 1:
				result.text += "  ·  Перерыв %d с" % B.CORNER_SECONDS
		Phase.INTRO:
			if subject >= 0:
				callout.text = names[subject]
				callout.add_theme_color_override("font_color", GOLD if subject == 0 else RED)
				result.text = Show.NAMES[bots[subject].kit.greeting]
			else:
				callout.text = "До гонга   %d" % ceili(judge.intro)
		Phase.FIGHT:
			callout.text = last_hit if training and last_time > 0 else ""
			if training and landed[0] + landed[1] > 0:
				result.text = "Попадания   %d  /  %d" % landed
			if drill.active:
				result.text = drill.progress()
				if drill.achieved():
					result.text += "    ·    Выполнено"
				elif drill.escape_time > 0.:
					result.text += "    ·    %.1f с на ответ" % drill.escape_time
		Phase.RECOVERY:
			callout.text = (
				"Оба бойца упали"
				if not rig.upright() and not rival.upright()
				else "Падение · %s" % names[int(rig.upright())]
			)
			result.text = last_hit if training and last_time > 0 else "Возвращение в стойку"
		Phase.RETURNING:
			callout.text = "Гонг  ·  Раунд %d завершён" % judge.round_number
			result.text = "По углам" if judge.round_number < judge.round_limit else "Решение судей"
			if judge.saved_by_bell:
				result.text = "Гонг прервал отсчёт"
		Phase.COUNT:
			var index := 0 if judge.clocks[0] >= judge.clocks[1] else 1
			var down_name: String = "Оба бойца" if judge.double_down else names[index]
			callout.text = (
				"Нокдаун  ·  %s  ·  %d / 10" % [down_name, mini(10, floori(judge.elapsed))]
			)
			result.text = last_hit if training and last_time > 0 else "Раунд продолжается"
			if training and (rig.overloaded or rival.overloaded):
				result.text = "Перегрузка ЦПУ"
			if judge.counted[0] and judge.counted[1] and not judge.double_down:
				callout.text = (
					"%s   %d / 10      %s   %d / 10"
					% [
						names[0].left(9),
						floori(judge.clocks[0]),
						names[1].left(9),
						floori(judge.clocks[1])
					]
				)
		Phase.FINISHED:
			callout.text = "Ничья" if judge.winner == -1 else "Победитель — " + names[judge.winner]
			if judge.winner >= 0:
				callout.add_theme_color_override("font_color", GOLD if judge.winner == 0 else RED)
			result.text = judge.verdict + ("  ·  10 / 10" if judge.elapsed >= B.COUNT_LIMIT else "")
			if celebration:
				result.text = (
					judge.verdict
					+ "    ·    "
					+ Show.NAMES[Show.COUNT + bots[subject].kit.celebration]
				)
				return
			result.text += "    /    Попадания   %d  /  %d" % landed


func _process(dt: float) -> void:
	if (menu and menu.visible) or service.visible or replay.visible or judge.phase == Phase.CORNER:
		return
	if not tape.board.is_empty() and tape.board.size() > tape.rounds[-1]:
		wear_view.display(tape.board.size() - 1)
	update_sparks()
	update_panel(0)
	update_panel(1)
	update_board()
	var frozen := match_paused and not broadcast.dirty
	broadcast.frame(
		camera,
		rig.pelvis.global_position,
		rival.pelvis.global_position,
		dt,
		match_paused,
		judge.phase in [Phase.FIGHT, Phase.COUNT, Phase.RECOVERY],
		judge.phase == Phase.COUNT,
		judge.phase == Phase.RETURNING
	)
	if subject >= 0 and not cancel_shot and not match_paused:
		portrait()
	ring_view.display(ring_physics.snapshot())
	show_background()
	if match_paused:
		round_label.text = "Ⅱ    ПАУЗА    /    " + round_label.text
		if judge.phase == Phase.FIGHT and last_time <= 0:
			callout.text = ""
		if judge.phase == Phase.FIGHT and not training:
			result.text = ""
		if frozen or broadcast.orbit:
			return
	# A single damped camera kick tied to contact, independent of simulation speed.
	var age := .45 - flash
	var kick := smoothstep(9., 53., effect_impulse) * (1. - smoothstep(.015, .18, age))
	camera.h_offset = kick * .046 * kick_direction * cos(32. * age)
	camera.v_offset = kick * .028 * sin(36. * age)
