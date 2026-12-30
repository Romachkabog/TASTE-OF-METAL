extends "res://tests/ImpactCheck.gd"


func run() -> void:
	ring = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	ring.save_path = "user://defense-flow-%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.menu.hide()
	ring.set_physics_process(false)
	ring.set_process(false)
	paused = false
	for profile in [2, 0]:
		await exchange(profile, false)
		await exchange(profile, true)
	ring.free()
	quit(int(failed))


func exchange(profile: int, slip: bool) -> void:
	ring.judge.phase = ring.Phase.READY
	for loadout in ring.loadouts:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		loadout.kit = kit
	ring.prepare()
	var a = ring.rig
	var b = ring.rival
	a.position.x = -.52
	b.position.x = .52
	for i in 80:
		await physics_frame
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var flow = a.defense
	var side := "L" if slip else "R"
	var hit := Hit.new()
	var window := false
	var peak := 0.
	var launched := false
	for i in 280:
		a.guarding = i < 60 or i >= 235
		a.high_guard = i < 28 or i >= 52
		if i == 60 and slip:
			a.evade(-1.)
		var launch: bool = not launched and i >= 60 and not a.evading and not a.yielding and a.planted()
		if launch:
			launched = true
			a.begin_attack(true, false, side, b.get_node("Head"))
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		peak = maxf(peak, absf(a.feet.slip))
		if launch:
			check(flow.reply_hand == side and flow.bends.size() == 2, "Missing counter transition")
		if a.can_hit():
			window = true
			if not hit.resolved and hit.sample(a, b):
				hit.resolve(a, b)
				b.dynamics.absorb(b, hit)
	check(not slip or peak > .7, "Slip failed")
	check(window and a.upright() and flow.state == flow.COVER, "Missing attack or return")
	check(flow.start.is_empty(), "Stale joint targets")
	print(profile, " slip=", peak, " contact=", hit.resolved)
