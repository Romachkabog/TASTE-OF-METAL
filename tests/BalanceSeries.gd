# godot --headless --fixed-fps 120 --script tests/BalanceSeries.gd -- 2
extends SceneTree

const Practice = preload("res://scripts/Practice.gd")
const Profile = Practice.Loadout
const Rack = Profile.Rack
const P = Practice.P
const BUILDS := ["light", "medium", "heavy", "mixed"]
var stage


func _initialize() -> void:
	call_deferred("run")


func fighter(model: int, guard: int, gear: int) -> Profile:
	var profile := Profile.new()
	profile.kit = Profile.Kit.new(model == 3)
	if model < 3:
		profile.kit.models.fill(model * 2)
		profile.modules.fit(profile.kit)
	var plan := Practice.example(Practice.CHAIN)
	if guard == 2:
		plan = Practice.reply_series()
	elif guard == 1:
		plan.slots[0].priority = 98
		plan.slots[0].poll_ms = 50
	profile.custom = plan
	profile.equip(0, Profile.CUSTOM)
	if gear:
		profile.modules.put(1, Rack.DAMPER)
		profile.modules.put(3, Rack.DAMPER)
	return profile


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := clampi(int(args[0]), 1, 100) if args.size() else 2
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://balance_series_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	stage.rounds = 1
	stage.length_index = P.B.ROUND_LENGTHS.find(15.)
	print(
		"seed,model,guard,gear,side,result,ko,attacks,hits,misses,blocked,defended,falls,downs,followups,follow_hits,faults,peak_heat,peak_impulse,score,against"
	)
	for sample in seeds:
		for model in BUILDS.size():
			var variants := [0, 1] if args.size() < 2 else [2]
			for guard in variants:
				for gear in 2:
					for side in 2:
						await bout(423 + sample * 137, model, guard, gear, side)
	quit()


func bout(seed_value: int, model: int, guard: int, gear: int, side: int) -> void:
	stage.loadouts[side] = fighter(model, guard, gear)
	stage.loadouts[1 - side] = Practice.opponent(Practice.CHAIN)
	stage.start_bout(seed_value)
	var j = stage.judge
	for tick in 120 * 45:
		await physics_frame
		if stage.service.visible:
			stage.resume_service()
		if j.phase == stage.Phase.FINISHED:
			break
	if j.phase != stage.Phase.FINISHED:
		push_error("Bout timed out")
		quit(1)
		return
	var ai = stage.brains[side]
	var s = ai.stats
	var result := "draw" if j.winner < 0 else ("win" if j.winner == side else "loss")
	var ko := int(
		j.verdict.to_lower().contains("нокаут") or j.verdict.to_lower().contains("перегрузка")
	)
	print(
		(
			"%d,%s,%d,%d,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%.2f,%.2f,%d,%d"
			% [
				seed_value,
				BUILDS[model],
				guard,
				gear,
				side,
				result,
				ko,
				ai.strikes,
				s.clean,
				s.misses,
				s.blocked,
				stage.brains[1 - side].stats.blocked,
				s.falls,
				j.knockdowns[side],
				s.followups,
				s.follow_hits,
				s.faults,
				s.heat,
				s.peak,
				j.score[side],
				j.score[1 - side]
			]
		)
	)
