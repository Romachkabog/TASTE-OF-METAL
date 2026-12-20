# Compare the same chassis and opponent in both corners, with paired seeds.
extends SceneTree

const Practice = preload("res://scripts/Practice.gd")
const Profile = Practice.Loadout
var stage


func _initialize():
	call_deferred("run")


func run():
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://practice_report_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	stage.training = true
	var args := OS.get_cmdline_user_args()
	print(
		"lesson,model,example,side,goals,clean,received,score,score_against,strikes,counters,bursts"
	)
	for lesson in Practice.TITLES.size():
		if args.size() and lesson != int(args[0]):
			continue
		for model in 6:
			for example in 2:
				for side in 2:
					var robot := Profile.new()
					robot.kit = Profile.Kit.new()
					robot.kit.models.fill(model)
					if example:
						robot.custom = Practice.example(lesson)
						robot.equip(0, Profile.CUSTOM)
					stage.loadouts[side] = robot
					stage.loadouts[1 - side] = Practice.opponent(lesson)
					stage.drill.lesson = lesson
					stage.drill.side = side
					stage.start_bout(stage.drill.seed_value())
					var j = stage.judge
					for i in 120 * 40:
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
					print(
						(
							"%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"
							% [
								lesson,
								model,
								example,
								side,
								stage.drill.count,
								stage.landed[side],
								stage.landed[1 - side],
								j.score[side],
								j.score[1 - side],
								ai.strikes,
								ai.counters,
								ai.bursts
							]
						)
					)
	quit()
