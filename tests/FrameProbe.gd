extends SceneTree

const Room = preload("res://scripts/Workshop.gd")
var stage
var home
var previous: int
var samples: Array[float] = []


func _initialize() -> void:
	call_deferred("run")


func frame() -> void:
	await process_frame
	var now := Time.get_ticks_usec()
	samples.append((now - previous) / 1000.)
	previous = now


func report(label: String) -> void:
	samples.sort()
	var slow := samples.filter(func(ms): return ms > 33.).size()
	print(label, " frames/p95/max/>33 ", [samples.size(), samples[ceili(.95 * samples.size()) - 1], samples.back(), slow])
	samples.clear()


func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	stage = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	stage.save_path = "user://probe_%d.json" % Time.get_ticks_usec()
	var mode := OS.get_cmdline_user_args()
	if "mask" in mode:
		var pair = stage.Loadout.load_pair(stage.save_path)
		pair[0].kit = stage.Loadout.Kit.new()
		pair[0].kit.welding_mask = true
		if stage.Loadout.save_pair(pair, stage.save_path) != OK:
			quit(3)
			return
	root.add_child(stage)
	current_scene = stage
	home = stage.menu.home
	print(root.size, home.hero.viewport.size, RenderingServer.get_video_adapter_name())
	previous = Time.get_ticks_usec()
	if "mask" in mode:
		assert(home.hero.costume.welding_mask)
	if "parts" in mode:
		await parts()
	elif "fight" in mode:
		await fight()
	else:
		if not "sites" in mode:
			await greeting()
		else:
			await frame()
			await frame()
			samples.clear()
		await sites()
	for suffix in [".menu", ".match", ""]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.save_path + suffix))
	quit()


func greeting() -> void:
	for i in 6:
		home.hero.time = 0.
		while home.hero.time < home.hero.Move.INTRO + 1.:
			await frame()
		report("hello %d" % i)


func sites() -> void:
	for enabled in [true, false]:
		home.motion = enabled
		home.hero.animate = enabled
		home.hero.set_process(enabled)
		for rapid in [false, true]:
			for i in 6:
				for step in 3:
					var start := Time.get_ticks_usec()
					home.change_site(1)
					print("switch ", (Time.get_ticks_usec() - start) / 1000.)
					if not rapid or step == 2:
						await frame()
						while home.dissolve.texture != null:
							await frame()
						await frame()
				var rooms: Array = home.hero.viewport.get_children().filter(
					func(node): return node is Room
				)
				assert(rooms.size() == 1 and rooms[0].accent == Room.ACCENTS[home.current_site])
				assert(home.site_label.text == Room.NAMES[home.current_site])
				report("motion=%s burst=%s %d" % [enabled, rapid, i])


func fight() -> void:
	await frame()
	for i in 2:
		if i > 0:
			stage.prepare()
		stage.start_bout(123)
		assert(stage.subject == 0)
		samples.clear()
		previous = Time.get_ticks_usec()
		for subject in [0, 1]:
			while stage.subject == subject:
				await frame()
			report("fight %d subject %d" % [i, subject])
		await frame()
		report("return %d" % i)
	stage.prepare()
	stage.start_bout(123)
	stage.skip_show()
	assert(stage.subject == -1 and stage.judge.intro == 2.)
	stage.prepare()
	await create_timer(.5).timeout


# Isolate synchronous costs in microseconds. Excludes the dissolve and disk write.
func parts() -> void:
	await process_frame
	await process_frame
	for i in 6:
		for site in [1, 2, 0]:
			home.current_site = site
			var a := Time.get_ticks_usec()
			home.apply_site_style()
			var b := Time.get_ticks_usec()
			var _texture := ImageTexture.create_from_image(home.hero.viewport.get_texture().get_image())
			var c := Time.get_ticks_usec()
			home.hero.location(site)
			var d := Time.get_ticks_usec()
			home.hero.perform(1.)
			print("parts ", [site, b - a, c - b, d - c, Time.get_ticks_usec() - d])
			await process_frame
