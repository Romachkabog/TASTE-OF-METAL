# godot --headless --fixed-fps 120 --script tests/DriveCheck.gd
extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Hit = preload("res://scripts/GloveHit.gd")
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func prepare_pair(profile: int, distance: float) -> void:
	for loadout in stage.loadouts:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		loadout.kit = kit
	stage.prepare()
	stage.rig.position.x = -distance * .5
	stage.rival.position.x = distance * .5
	for i in 65:
		await physics_frame


# The current light kit can go straight to the thigh. Exercise the weak
# impulse boundary explicitly, then use the same hit for the real Jolt shot.
func check_brush() -> void:
	await prepare_pair(0, .94)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	a.begin_attack(false, true, "L", b.get_node("ThighR"), Rig.Punch.STRAIGHT)
	var hit := Hit.new()
	hit.select_contact(a, {&"Torso": Rig.B.MIN_HAND_CONTACT - .01})
	check(hit.zone == &"" and hit.impulse == 0., "Brush consumed the low shot")
	for tick in 155:
		await physics_frame
		if not a.can_hit():
			continue
		if hit.sample(a, b):
			check(hit.zone in [&"LegR", &"LegL"], "Low shot missed leg")
			check(hit.contact_impulse >= Rig.B.MIN_HAND_CONTACT, "Weak contact scored")
			return
	push_error("No follow-up contact after the brush")
	failed = true


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://drive_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for kind in [Rig.Punch.STRAIGHT, Rig.Punch.UPPERCUT]:
		var strikes := 0
		var delivered := 0.
		var recoil := 0.
		for profile in [2, 0, 4]:
			for distance in [.94, 1.02]:
				for side in ["R", "L"]:
					await prepare_pair(profile, distance)
					var a: Rig = stage.rig
					var b: Rig = stage.rival
					a.begin_attack(false, false, side, b.torso, kind)
					var hit := Hit.new()
					var at := -1
					var origin := b.torso.global_position.x
					var reach := 0.
					for tick in 155:
						await physics_frame
						if a.can_hit() and hit.sample(a, b):
							hit.resolve(a, b)
							at = tick
							reach = a.extension
							check(hit.contact_impulse >= Rig.B.MIN_HAND_CONTACT, "Brush scored")
							if hit.zone == &"Torso":
								strikes += 1
							delivered += hit.impulse
						if at >= 0 and tick == at + 10:
							check(
								not a.can_hit() and a.extension >= reach - .025,
								"Reopened hit window or snapped back"
							)
							check(
								a.shoulder_drive > .35 and a.hip_drive > .35,
								"Missing body drive after contact"
							)
						if at >= 0 and tick == at + 22:
							recoil += b.torso.global_position.x - origin
							break
		print(
			(
				"Body shot %d / targets %d of 12 / impulse %.2f N s / chest travel %.2f cm"
				% [kind, strikes, delivered / 12., 100. * recoil / 12.]
			)
		)
		check(strikes >= 10, "Unreliable body shots")
		if kind == Rig.Punch.STRAIGHT:
			check(
				delivered / 12. > 37. and recoil / 12. > .11, "Lost straight punch follow-through"
			)
		else:
			check(delivered / 12. > 32. and recoil / 12. > .08, "Lost rising punch follow-through")
	await check_brush()
	quit(1 if failed else 0)
