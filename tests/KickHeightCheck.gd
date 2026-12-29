extends "res://tests/ImpactCheck.gd"


func run() -> void:
	ring = load("res://scenes/HeightStand.tscn").instantiate()
	ring.save_path = "user://kick-height-%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_process(false)
	ring.set_physics_process(false)
	for retreat in [0., .45, .90]:
		for raised in [false, true]:
			await kick(retreat, raised)
	quit(int(failed))


func kick(retreat: float, raised: bool) -> void:
	ring.judge.phase = ring.Phase.READY
	await setup(2, 1.08)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	ring.rig.high_chamber = raised
	ring.judge.phase = ring.Phase.FIGHT
	a.live = true
	b.live = true
	var origin := b.pelvis.global_position.x
	a.begin_attack(false, false, "R", b.torso, Rig.Punch.KICK)
	var hit := Hit.new()
	for t in 150:
		b.stride = -retreat
		a.dynamics.observe(a, b, false, DT)
		b.dynamics.observe(b, a, false, DT)
		await physics_frame
		if not hit.sample(a, b):
			continue
		var height := hit.impact.y - b.pelvis.global_position.y
		var distance := b.pelvis.global_position.x - origin
		var path := await measure(hit, a, b)
		if raised:
			check(hit.receiver == b.torso and height > .1, "Kick below abdomen")
			check(path < .04, "Boot slipped")
		else:
			check(hit.receiver == b.pelvis, "Control contact changed")
		if retreat > 0.:
			check(distance > .04, "Target did not retreat")
		print("raised %s retreat %.2f moved %.3f t%d %s y%.3f slide %.2f cm" % [
			raised, retreat, distance, t, hit.receiver.name, height, path * 100.])
		return
	check(false, "Expected contact during retreat")
	print("raised %s retreat %.2f miss moved %.3f" % [raised, retreat, b.pelvis.global_position.x - origin])
	check(not ring.rig.pressing and not a.attacking and a.upright(), "Miss recovery")
