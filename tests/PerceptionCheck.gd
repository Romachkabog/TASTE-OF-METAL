extends SceneTree

const P = preload("res://scripts/ChipProgram.gd")
const R = P.Rack
const S = P.Sensor
const Readout = preload("res://scripts/OpponentRead.gd")
const DT := 1. / 120.
var failed := false
var ring


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func sweep(bot: P.Rig, foe: P.Rig) -> void:
	var errors := [0., 0., 0., 0., 0., 0.]
	for percent in range(1, 101):
		foe.hp.Head = roundi(foe.capacity.Head * percent * .01)
		foe.stamina = percent
		foe.cpu_heat = percent
		for id in [R.EMPTY, R.OPTICS, R.THERMAL]:
			var scan := Readout.new()
			bot.modules.put(0, id)
			scan.observe(bot, foe, 1., DT)
			var armor_error := absf(scan.integrity.Head - 100. * foe.hp.Head / foe.capacity.Head)
			if id == R.EMPTY:
				errors[0] += armor_error
				errors[2] += absf(scan.heat - percent)
				errors[4] += absf(scan.energy - percent)
			elif id == R.OPTICS:
				errors[1] += armor_error
			else:
				errors[3] += absf(scan.heat - percent)
				errors[5] += absf(scan.energy - percent)
	for i in [0, 2, 4]:
		check(errors[i + 1] < errors[i], "No improvement in " + str(i))
	print(
		(
			"Static sweep, mean absolute error in pp (base, specialist): HP %.2f / %.2f, heat %.2f / %.2f, stamina %.2f / %.2f"
			% errors.map(func(v): return v / 100.)
		)
	)
	foe.cpu_heat = 0.


func timing(bot: P.Rig, foe: P.Rig) -> void:
	for id in [R.EMPTY, R.OPTICS, R.THERMAL]:
		bot.modules.put(0, id)
		var chip := P.new()
		var view := chip.readout
		view.observe(bot, foe, 1., DT)
		foe.cpu_heat = 81.
		foe.hp.Head = foe.capacity.Head / 4
		foe.hp.ArmL = foe.capacity.ArmL / 4
		foe.hp.LegR = foe.capacity.LegR / 4
		foe.faults[&"ArmR"] = true
		check(not chip.matches(S.HEAD, bot, foe, 1., 40), "Instant HP leak")
		for i in 12:
			view.observe(bot, foe, 1., DT)
		check(chip.matches(S.FOE_FAULT, bot, foe, 1.) == (id == R.OPTICS), "Wrong fault latency")
		check(chip.matches(S.HEAD, bot, foe, 1., 40) == (id == R.OPTICS), "Wrong head latency")
		check(chip.matches(S.FOE_HEAT, bot, foe, 1., 40) == (id != R.THERMAL), "Wrong heat latency")
		for i in 24:
			view.observe(bot, foe, 1., DT)
		check(
			chip.matches(S.FOE_ARM, bot, foe, 1., 40) and chip.matches(S.FOE_LEG, bot, foe, 1., 40),
			"Weakest limb"
		)
		check(view.integrity.Head <= 30 and view.fault and view.heat >= 75, "Missed visible cues")
		foe.hp = foe.capacity.duplicate()
		foe.cpu_heat = 0.
		foe.faults.clear()
		for i in 36:
			view.observe(bot, foe, 1., DT)
		check(
			view.integrity.Head > 50 and view.integrity.Head < 100 and not view.fault,
			"Repair or scuffs lost"
		)
		check(chip.copy().readout.scars.is_empty(), "Observation leaked to saved chip")
	bot.modules.put(0, R.EMPTY)
	var scan := Readout.new()
	foe.attacking = true
	for i in 40:
		scan.observe(bot, foe, 1., DT)
	check(scan.energy == 80, "Single wind-up counted repeatedly")
	foe.attacking = false
	for i in 240:
		scan.observe(bot, foe, 1., DT)
	check(scan.energy == 100, "Rest ignored")
	print("Checked motion, sampling, weakest limb, repair and copy isolation")


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://scan_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	current_scene = ring
	ring.set_physics_process(false)
	ring.set_process(false)
	sweep(ring.rig, ring.rival)
	timing(ring.rig, ring.rival)
	ring.open_editor()
	var e = ring.editor
	e.open_modules()
	var ui = e.module_panel
	for id in [R.OPTICS, R.THERMAL]:
		ui.select(0)
		var pick: int = ui.choices().find(id)
		check(ui.catalogue[pick].button.visible, "Missing sensor")
		ui.catalogue[pick].button.pressed.emit()
		check(ui.draft.cost() == R.MHZ[id] and not ui.draft.allows(1, id), "Wrong socket or cost")
		check(R.decode(ui.draft.slots).slots[0] == id, "Lost sensor")
		ui.select(1)
		check(not ui.catalogue[pick].button.visible, "Stale sensor")
	ui.confirm()
	e.confirm()
	ring.start_bout(54)
	ring.judge.phase = ring.Phase.FIGHT
	ring._physics_process(DT)
	check(ring.brains[0].program.readout.sensor == R.THERMAL, "Module missing in match")
	ring.brains[0].program.readout.scars.Head = 120
	ring.start_brains()
	check(ring.brains[0].program.readout.scars.Head == 120, "Lost scars in corner")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ring.save_path))
	quit(int(failed))
