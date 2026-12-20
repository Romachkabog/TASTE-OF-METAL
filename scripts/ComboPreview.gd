extends SubViewport

const AI = preload("res://scripts/BoxerAI.gd")
const Rig = AI.Rig
const P = AI.Program
const Hit = preload("res://scripts/GloveHit.gd")

var boxer: Rig
var target: Rig
var brain: AI
var camera: Camera3D
var age := 0.
var status := "Подготовка…"
var done := false
var defend := false
var prompted := -1
var isolated := false
var ring_space := RID()
var ring_active := false


# Main.tscn pauses the tree in setup. Jolt is paused globally even on
# PROCESS_MODE_ALWAYS nodes. Keep the match space frozen while previewing.
func start_space() -> void:
	if not get_tree().paused:
		return
	ring_space = get_parent().get_viewport().find_world_3d().space
	ring_active = PhysicsServer3D.space_is_active(ring_space)
	PhysicsServer3D.space_set_active(ring_space, false)
	PhysicsServer3D.set_active(true)
	isolated = true


func restore_space() -> void:
	if isolated:
		PhysicsServer3D.set_active(not get_tree().paused)
		PhysicsServer3D.space_set_active(ring_space, ring_active)
		isolated = false


func _exit_tree() -> void:
	restore_space()


func build_stage() -> void:
	start_space()
	var mat := StaticBody3D.new()
	mat.position.y = -.1
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(12, .2, 12)
	mat.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = shape.shape.size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#283c50")
	mesh.material_override = material
	mat.add_child(mesh)
	add_child(mat)
	camera = Camera3D.new()
	camera.fov = 34.
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("#101c29")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("#b7cde6")
	camera.environment.ambient_light_energy = .84
	add_child(camera)
	for i in 2:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-42, -38 if i == 0 else 145, 0)
		light.light_energy = 1.6
		light.light_color = Color("#ffe4c5") if i == 0 else Color("#81dfed")
		add_child(light)


func build(profile, chip: P, plan: Dictionary, guard: bool) -> void:
	build_stage()
	defend = guard
	var move: int = plan.moves[0]
	var gap := .98
	if move in P.RUNS or move in [P.Action.DASH, P.Action.CLOSE]:
		gap = 1.76 if move == P.Action.DASH else 1.91
	elif move == P.Action.HEADBUTT:
		gap = .89
	elif P.REACH.has(move):
		var reach: Vector2 = P.REACH[move]
		gap = (reach.x + reach.y) * .5
	boxer = Rig.new()
	target = Rig.new()
	target.opponent = true
	target.rotation.y = PI
	for bot: Rig in [boxer, target]:
		bot.dueling = true
		bot.sparring = true
		bot.position.x = gap * (.5 if bot.opponent else -.5)
		add_child(bot)
		bot.reset(
			false, {}, null if bot.opponent else profile.kit, null if bot.opponent else chip.stance
		)
	boxer.modules = profile.modules.copy()
	# Isolate one sequence. The card's trigger and other rules are deliberately absent.
	var test := P.new()
	test.style.values = chip.style.values.duplicate()
	test.stance = chip.stance.copy()
	for row in test.slots:
		row.enabled = false
	test.slots[0] = P.rule(P.Sensor.ALWAYS, move, 100)
	test.put_combo(1, plan)
	test.assign_combo(0, 1)
	brain = AI.new(96, test, profile.cpu(), boxer.modules)
	brain.wait_time = 0.
	reframe()


func reframe() -> void:
	var center := (boxer.pelvis.global_position + target.pelvis.global_position) * .5
	center.y = .96
	camera.position = center + Vector3(.35, .52, 3.98)
	camera.look_at(center)


func _physics_process(dt: float) -> void:
	if not brain or done:
		return
	age += dt
	reframe()
	target.guarding = defend and not target.attacking and target.can_guard()
	if age < .48:
		return
	# A counter or slip needs a real incoming strike, including its recovery.
	var run := brain.combo
	var upcoming := run.step + 1 if run.active else 0
	var moves: Array = brain.program.combos[0].moves
	if (
		upcoming < moves.size()
		and moves[upcoming] in [P.Action.COUNTER, P.Action.SLIP]
		and prompted != upcoming
		and not target.attacking
		and not boxer.attacking
		and target.upright()
	):
		prompted = upcoming
		target.begin_attack(true, false, "R", boxer.get_node("Head"), Rig.Punch.STRAIGHT)
	if target.can_hit():
		var incoming := Hit.new()
		if incoming.sample(target, boxer):
			incoming.resolve(target, boxer)
	if boxer.can_hit():
		var hit := Hit.new()
		if hit.sample(boxer, target):
			hit.resolve(boxer, target)
	if brain.activations[0] > 0:
		brain.program.slots[0].enabled = false
	brain.decide(boxer, target, dt)
	status = run.progress() if not run.plan.is_empty() else "Поиск позиции…"
	if not run.finished.is_empty() or age > 28. or (age > 3. and run.plan.is_empty()):
		done = true
		restore_space()
		if run.finished.is_empty():
			status = "Нет условий для приёма" if run.plan.is_empty() else "Время показа истекло"
		render_target_update_mode = SubViewport.UPDATE_ONCE
		process_mode = Node.PROCESS_MODE_DISABLED
