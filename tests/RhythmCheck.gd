extends SceneTree

const Actor = preload("res://scripts/ArenaRig.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const SEED := 92327
var ring
var failed := false
var file: FileAccess
var exits_seen := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func run() -> void:
	check(Engine.physics_ticks_per_second == 120, "Requires 120 Hz")
	var args := OS.get_cmdline_user_args()
	if args.size():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if not file:
			quit(2)
			return
	ring = load("res://scenes/LivingStand.tscn").instantiate()
	ring.save_path = "user://rhythm-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	for left in [false, true]:
		await bout(left, 0)
	await bout(true, 4)
	check(exits_seen > 0, "Never reopened the distance")
	quit(int(failed))


func bout(left: bool, preset: int) -> void:
	ring.prepare()
	ring.loadouts = [Loadout.new(preset), Loadout.new(preset)]
	for profile in ring.loadouts:
		profile.kit = Actor.Kit.new()
	ring.loadouts[1].preset_stances[preset].left = left
	ring.start_bout(SEED)
	var a: Actor = ring.rig
	var b: Actor = ring.rival
	check(a.lead_hand == "R" and b.lead_hand == ("L" if left else "R"), "Starting stance")
	var frames := []
	var rails := []
	var count := 0
	var paired := 0
	var sync := 0
	var close := false
	var entries := 0
	var exits := 0
	var attacks := 0
	var active := [false, false]
	var spread := 0.
	var peak := 0.
	var reach := 0.
	for i in 1440:
		await physics_frame
		if ring.judge.phase == Actor.RoundPhase.INTRO:
			continue
		if ring.judge.phase != Actor.RoundPhase.FIGHT:
			break
		var distance := (a.pelvis.global_position - b.pelvis.global_position).slide(Vector3.UP).length()
		if distance < 1.25 and not close:
			close = true
			entries += 1
		elif distance > 1.5 and close:
			close = false
			exits += 1
		for j in 2:
			var bot: Actor = ring.bots[j]
			if bot.attacking and not active[j]:
				attacks += 1
			active[j] = bot.attacking
			if bot.attacking or bot.evading or bot.guarding:
				check(bot.drift == 0., "Drift during a committed action")
			peak = maxf(peak, bot.close_guard.weight)
			reach = maxf(reach, bot.blend)
		if a.posture.request != Vector2.ZERO and b.posture.request != Vector2.ZERO:
			paired += 1
			if absf(angle_difference(a.beat, b.beat)) < .18:
				sync += 1
			var h1: float = a.get_node("ForeR/Glove").global_position.y - a.pelvis.global_position.y
			var h2: float = b.get_node("Fore" + b.lead_hand + "/Glove").global_position.y - b.pelvis.global_position.y
			spread += absf(h1 - h2)
		if file and count % 5 == 0:
			var frame := []
			for bot in [a, b]:
				for id in Tape.PARTS:
					frame.append(bot.get_node(id).global_transform)
			frames.append(frame)
			rails.append(ring.ring_physics.snapshot())
		count += 1
		if count == 960:
			break
	if ring.judge.phase != Actor.RoundPhase.FIGHT:
		print("Early exit ", Actor.RoundPhase.keys()[ring.judge.phase], " hits ", ring.landed,
				" shocks ", a.head_shock, "/", b.head_shock, " last ", ring.last_hit)
	print("Preset ", preset, " leads ", a.lead_hand, b.lead_hand, " ticks ", count, " paired ", paired, " sync ", sync,
			" spread ", spread / maxi(1, paired), " entries ", entries, " exits ", exits,
			" attacks ", attacks, " guard ", peak, " clip ", reach)
	exits_seen += exits
	if not left:
		check(reach > .7, "Missing lead jab")
	check(count > 120 and paired > 30, "Insufficient exchange")
	check(sync < paired * .35, "Locked rhythms")
	check(entries > 0 and attacks > 0 and peak > .4, "No transition into close guard")
	if file:
		file.store_var([a.kit.data(), frames, rails, null])
		file.flush()
