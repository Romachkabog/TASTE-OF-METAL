extends "res://tests/RunCheck.gd"


func run() -> void:
	ring = load("res://scenes/MassStand.tscn").instantiate()
	ring.save_path = "user://brake-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	ring.rig.brake_enabled = not OS.get_cmdline_user_args().has("--baseline")
	for profile in [2, 0, 4]:
		# Heavy legs need a longer approach to complete a full arm cycle.
		var stops := [100, 108, 116, 124, 132] if profile == 4 else [100, 84, 92, 108, 116]
		for ticks in stops:
			var cutoff := roundi(ticks / ring.rig.run_tempo())
			var drift := await run_trial(profile, 0, null, cutoff)
			if ring.rig.brake_enabled:
				check(drift < .68, "Long stop kit %d tick %d" % [profile, cutoff])
	quit(int(failed))
