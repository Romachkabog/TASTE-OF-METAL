extends Node

# Short mono samples, rendered once. Sound must never advance the combat RNG.
signal played(stream: AudioStreamWAV, db: float, pitch: float)

enum Cue { READY, COUNT, HIT, GUARD, STEP }
const BANKS := ["hit", "guard", "step"]
const VARIANTS := 3
var last := [-1, -1, -1]
const RATE := 22050
const CALLS := ["res://audio/left.ogg", "res://audio/right.ogg", "res://audio/draw.ogg"]
var announcer := AudioStreamPlayer.new()
var spoken := false
var players: Array[AudioStreamPlayer] = []
var planted := [true, true, true, true]
var cooldown := [0.0, 0.0]
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 4193
	announcer.volume_db = -4
	add_child(announcer)
	for cue in Cue.HIT + BANKS.size() * VARIANTS:
		var player := AudioStreamPlayer.new()
		if cue < Cue.HIT:
			player.stream = synth(cue, 0.15 if cue == Cue.READY else 0.32)
		else:
			var index := cue - Cue.HIT
			var path := "res://audio/ring/%s%d.wav" % [BANKS[index / VARIANTS], index % VARIANTS]
			# MovieExport reads raw mono PCM. Source checkouts can run before import.
			player.stream = (
				AudioStreamWAV.load_from_file(path) if FileAccess.file_exists(path) else load(path)
			)
		player.max_polyphony = 3
		add_child(player)
		players.append(player)


func synth(cue: int, duration: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	var samples := PackedByteArray()
	var frames := roundi(RATE * duration)
	samples.resize(2 * frames)
	for i in frames:
		var t := float(i) / RATE
		var phase := TAU * t
		var value := 0.0
		match cue:
			Cue.READY:
				value = (0.75 * sin(phase * 876) + 0.16 * sin(phase * 1752)) * exp(-15 * t)
			Cue.COUNT:
				value = (0.64 * sin(phase * 264) + 0.28 * sin(phase * 396)) * exp(-9 * t)
				value += 0.14 * sin(phase * 1056) * exp(-45 * t)
		var fade := smoothstep(0, 0.0015, t) * (1.0 - smoothstep(duration - 0.025, duration, t))
		samples.encode_s16(2 * i, roundi(clampf(value * fade, -1, 1) * 32767))
	sound.data = samples
	return sound


func play(cue: int, db: float, pitch := 1.0) -> void:
	var index := cue
	if cue >= Cue.HIT:
		var bank := cue - Cue.HIT
		var variation := rng.randi_range(0, VARIANTS - 2)
		if last[bank] >= 0 and variation >= last[bank]:
			variation += 1
		last[bank] = variation
		index = Cue.HIT + bank * VARIANTS + variation
	var player := players[index]
	player.volume_db = db
	player.pitch_scale = pitch
	played.emit(player.stream, db, pitch)
	player.play()


func announce(winner: int, names: Array) -> void:
	# Linux builds can report TTS support even when Speech Dispatcher is absent.
	if (
		winner >= 0
		and ProjectSettings.get_setting_with_override("audio/general/text_to_speech")
		and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)
	):
		var voices := DisplayServer.tts_get_voices_for_language("ru")
		if not voices.is_empty():
			spoken = true
			DisplayServer.tts_speak(
				"Победитель. " + names[winner], voices[0], 76, 1.0, 1.0, 0, true
			)
			return
	announcer.stream = load(CALLS[2 if winner < 0 else winner])
	announcer.play()


func stop_announcement() -> void:
	announcer.stop()
	if spoken:
		DisplayServer.tts_stop()
		spoken = false


func _exit_tree() -> void:
	stop_announcement()


func reset() -> void:
	stop_announcement()
	for player in players:
		player.stop()
	planted.fill(true)
	cooldown.fill(0.0)


func impact(impulse: float, blocked: bool) -> void:
	var strength := smoothstep(1., 38., impulse)
	var pitch := lerpf(1.12, .91, strength) if blocked else lerpf(1.12, .82, strength)
	play(
		Cue.GUARD if blocked else Cue.HIT,
		lerpf(-10., -2., strength) - (2.5 if blocked else 0.),
		pitch * rng.randf_range(0.96, 1.04)
	)


func footsteps(bots: Array, dt: float) -> void:
	for i in 2:
		var bot = bots[i]
		cooldown[i] -= dt
		for side in 2:
			var foot: RigidBody3D = bot.forward_foot if side == 0 else bot.rear_foot
			var index := 2 * i + side
			var down: bool = bot.foot_down(foot)
			if (
				down
				and not planted[index]
				and cooldown[i] <= 0
				and bot.upright()
				and (bot.feet.swing == (1 if side == 0 else -1) or bot.hop.launched)
			):
				var pitch := clampf(1.30 - foot.mass * 0.055, 0.80, 1.12)
				play(
					Cue.STEP,
					-17.0 + 3.0 * maxf(absf(bot.stride), absf(bot.sidestep)),
					pitch * rng.randf_range(0.94, 1.06)
				)
				cooldown[i] = 0.19
			planted[index] = down
