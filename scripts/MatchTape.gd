extends RefCounted

# Samples are indexed in simulation time. Never feed them back to Jolt.
const FPS := 60
const PARTS := [
	"Pelvis",
	"Torso",
	"Head",
	"ArmL",
	"ForeL",
	"ArmR",
	"ForeR",
	"ThighL",
	"ShinL",
	"FootL",
	"ThighR",
	"ShinR",
	"FootR"
]
const WIDTH := 26
const ENTRY_STATUS := -12
const VICTORY_STATUS := -13
const FALL_STATUS := -10
const SAVE_STATUS := -11
const Phase = preload("res://scripts/Referee.gd").Phase
const Hardware = preload("res://scripts/RingPhysics.gd")
var hardware: Hardware
var ring_frames: Array[Dictionary] = []
var tracks: Array[Node] = []
# One optional stream per side, sampled with the rigid bodies for random seeking.
var skirts: Array[Node] = []
var skirt_angles: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var positions := PackedVector3Array()
var rotations := PackedVector4Array()
# Per frame and side: six HP values, stamina, CPU heat, actual damage this round.
const ZONES := [&"Head", &"Torso", &"ArmL", &"ArmR", &"LegL", &"LegR"]
const STRIDE := 9
var telemetry := PackedFloat32Array()
# Six peak wear values followed by a drive fault / thermal cutout bit mask.
# Snapshots share the telemetry clock, including cuts, pauses and the final frame.
const SURFACE_STRIDE := 7
const HOT := 1 << 6
var surfaces := PackedByteArray()
var dents := {}
var fighters := []
var board := PackedVector4Array()
var counts := PackedInt32Array()
var rounds := PackedInt32Array()
var masks := PackedInt32Array()
var events: Array[Dictionary] = []
var clips: Array[Dictionary] = []
var audio: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var kits := []
var names := []
var dock := true
var ticks := 0
var recording := false
var verdict := ""
var winner := -1


func begin(stage) -> void:
	names = stage.names.duplicate()
	dock = stage.dock.visible
	hardware = stage.ring_physics
	for bot in stage.bots:
		# Frame height belongs to this fight, not to the garage save.
		var kit = bot.kit.copy()
		kit.frame_rise = bot.kit.frame_rise
		kits.append(kit)
	recording = true
	bind_round(stage.bots)


func bind_round(bots: Array) -> void:
	fighters = bots.duplicate()
	tracks.clear()
	skirts.clear()
	var mask := 0
	rounds.append(board.size())
	for bot in bots:
		skirts.append(bot.get_node_or_null("Pelvis/Skirt"))
		for id in PARTS:
			var body: Node = bot.get_node_or_null(NodePath(id))
			if body:
				mask |= 1 << tracks.size()
			tracks.append(body)
	masks.append(mask)
	ticks = 0


func capture(judge, final := false) -> void:
	if not recording:
		return
	ticks += 1
	if ticks % 2 == 0 and not final:
		return
	ring_frames.append(hardware.snapshot() if hardware else {})
	for bot in fighters:
		var flags := HOT if bot.overheated else 0
		for i in ZONES.size():
			var zone: StringName = ZONES[i]
			telemetry.append(bot.hp[zone])
			if bot.faults.has(zone):
				flags |= 1 << i
			var previous := surfaces.size() - 2 * SURFACE_STRIDE
			var peak := surfaces[previous] if previous >= 0 else 0
			surfaces.append(maxi(peak, roundi(bot.wear(zone) * 255.)))
		surfaces.append(flags)
		telemetry.append(bot.stamina)
		telemetry.append(bot.cpu_heat)
		telemetry.append(bot.round_damage)
	for side in skirts.size():
		if skirts[side]:
			skirt_angles[side].append_array(skirts[side].angles)
	for bone in tracks:
		if bone:
			var pose: Transform3D = bone.global_transform
			positions.append(pose.origin)
			var q := pose.basis.get_rotation_quaternion()
			rotations.append(Vector4(q.x, q.y, q.z, q.w))
		else:
			positions.append(Vector3.ZERO)
			rotations.append(Vector4(0, 0, 0, 1))
	board.append(Vector4(rounds.size() - 1, ceili(judge.remaining), judge.score[0], judge.score[1]))
	var status := 0
	match judge.phase:
		Phase.COUNT:
			status = 1 + floori(judge.elapsed)
		Phase.INTRO:
			status = ENTRY_STATUS if judge.intro > 2. else -1 - ceili(judge.intro)
		Phase.FINISHED:
			if judge.winner >= 0:
				status = VICTORY_STATUS
		Phase.RECOVERY:
			status = FALL_STATUS
		Phase.RETURNING:
			status = SAVE_STATUS if judge.saved_by_bell else -1
	counts.append(status)


func cue(stream: AudioStreamWAV, db: float, pitch: float) -> void:
	if recording:
		audio.append(
			{"at": board.size(), "stream": stream, "gain": db_to_linear(db), "pitch": pitch}
		)


func mark(title: String, weight: float) -> void:
	if recording:
		events.append(
			{"at": board.size(), "round": rounds.size() - 1, "title": title, "weight": weight}
		)


# Retain the first damaging contact per physical link in its own coordinates.
# The same mark follows it after detachment and survives a round rebuild.
func imprint(link: RigidBody3D, point: Vector3) -> void:
	if not link:
		return
	var index := tracks.find(link)
	if index >= 0 and not dents.has(index):
		dents[index] = {"at": board.size(), "local": link.to_local(point)}


func impact(hit, title: String, severed: bool) -> void:
	if not recording:
		return
	if hit.damage > 0:
		imprint(hit.receiver, hit.impact)
	if hit.recoil_damage > 0:
		imprint(hit.source, hit.impact)
	hits.append({"at": board.size(), "power": hit.impulse, "point": hit.impact})
	var weight := clampf(hit.impulse, 0, 100) + minf(50, hit.damage)
	mark(title, 220. if severed else (weight * .15 if hit.blocked else weight))


func finish(judge) -> void:
	capture(judge, true)
	recording = false
	hardware = null
	fighters.clear()
	tracks.clear()
	skirts.clear()
	verdict = judge.verdict
	winner = judge.winner
	# Highest priority first. Exclude overlapping moments and never cross a round cut.
	events.sort_custom(func(a, b): return a.weight > b.weight)
	for event in events:
		var r: int = event.round
		var limit := rounds[r + 1] if r + 1 < rounds.size() else board.size()
		var start := maxi(rounds[r], event.at - 84)
		var end := mini(limit - 1, event.at + 96)
		var overlap := false
		for other in clips:
			# Shorten the lead-in or follow-through for nearby exchanges.
			# Do not replace a clean hit with an earlier block for a few frames.
			if start <= other.end and end >= other.start:
				if event.at + 45 < other.start:
					end = other.start - 1
				elif event.at - 45 > other.end:
					start = other.end + 1
				else:
					overlap = true
		if not overlap and end > start:
			clips.append({"start": start, "end": end, "at": event.at, "title": event.title})
		if clips.size() == 3:
			break
	clips.sort_custom(func(a, b): return a.start < b.start)
	if clips.is_empty() and board.size() > 1:
		var last := board.size() - 1
		clips.append(
			{"start": maxi(rounds[-1], last - 180), "end": last, "at": last, "title": "Финал матча"}
		)


func pose(parts: Array[Node3D], frame: float) -> void:
	var a := int(frame)
	var b := mini(a + 1, board.size() - 1)
	var t := frame - a if board[b].x == board[a].x else 0.
	var mask := masks[int(board[a].x)]
	for i in WIDTH:
		var part := parts[i]
		part.visible = bool(mask & (1 << i))
		if not part.visible:
			continue
		var left := a * WIDTH + i
		var right := b * WIDTH + i
		var q := rotations[left]
		var p := rotations[right]
		var rot := Quaternion(q.x, q.y, q.z, q.w).slerp(Quaternion(p.x, p.y, p.z, p.w), t)
		part.transform = Transform3D(Basis(rot), positions[left].lerp(positions[right], t))
	for side in 2:
		if skirt_angles[side].is_empty():
			continue
		var offset := side * PARTS.size()
		var skirt := parts[offset].get_node_or_null("Skirt")
		if skirt:
			skirt.playback(parts[offset + PARTS.find("ThighL")], parts[offset + PARTS.find("ThighR")],
					skirt_angles[side], a, b, t)
