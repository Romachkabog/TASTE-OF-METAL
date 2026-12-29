extends "res://tests/MenuCheck.gd"

const Living = preload("res://scripts/HeightRig.gd")
const Classic = preload("res://scripts/ActiveRig.gd")


func switch_mode() -> void:
	press(KEY_S)
	check(menu.home.section == menu.home.Page.SETTINGS, "Settings not accessible")
	click(148, 570)
	press(KEY_ESCAPE)


func launch_match(living: bool, practice: bool) -> void:
	press(KEY_T if practice else KEY_SPACE)
	press(KEY_SPACE)
	await process_frame
	check(not paused and stage.training == practice and stage.judge.phase == Ref.Phase.INTRO, "Launch")
	check(stage.physical_body_balance == living, "Mismatched fall rules")
	for i in 2:
		var actor = stage.bots[i]
		check(actor.get_script() == (Living if living else Classic), "Wrong controller")
		check(actor.dueling and actor.sparring and actor.opponent == (i == 1), "Corner identity")
		check(actor.kit.frame_rise.is_zero_approx() != living, "Chassis height")
		check(stage.tape.kits[i].frame_rise == actor.kit.frame_rise, "Replay height")
		check(stage.loadouts[i].kit.frame_rise.is_zero_approx(), "Garage height leak")
		check(actor.is_physics_processing(), "Inactive controller")
	stage.skip_show()
	stage.judge.intro = .05
	for t in 24:
		await physics_frame
	check(stage.judge.phase == Ref.Phase.FIGHT, "Failed to start combat after switching")
	check(stage.tape.ticks > 0, "No recorded frames")
	stage.leave_bout()
	press(KEY_ESCAPE)
	check(menu.home.visible and paused, "Return to home")


func run() -> void:
	await start()
	check(menu.home.enabled_option("living_robots"), "Expected living mode by default")
	await launch_match(true, false)
	switch_mode()
	check(not menu.home.enabled_option("living_robots"), "Toggle off")
	await launch_match(false, true)
	stage.free()
	await start()
	check(not menu.home.enabled_option("living_robots"), "Lost saved setting")
	await launch_match(false, false)
	switch_mode()
	await launch_match(true, true)
	stage.free()
	for suffix in ["", ".garage", ".match", ".menu"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Living and classic controllers, replay height, persistence and both corners checked")
	quit(int(failed))
