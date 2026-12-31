# A descending glove can become a prop on a rival's arm or shoulder.
# Give at the elbow and shoulder before the last toe loses the mat.
extends RefCounted

var unload := 0.


func advance(bot, dt: float) -> void:
	if not bot.live or not bot.attacking or not bot.upright() or not bot.kit \
			or bot.kicking or bot.motion.active or bot.feint or bot.yielding \
			or bot.Punch.jumping(bot.technique) or bot.Punch.charge(bot.technique) \
			or not bot.working("Arm" + bot.hand) or not is_instance_valid(bot.punch_node):
		unload = 0.
		return
	var rise: float = bot.pelvis.position.y - bot.hip_height - bot.B.ANKLE_Y
	var projected := rise + .065 * maxf(0., bot.pelvis.linear_velocity.y)
	var risk := smoothstep(.022, .064, projected)
	if risk > 0.:
		var rival: Node = bot.punch_node.get_parent()
		var lift := supporting(bot.get_node("Fore" + bot.hand), rival)
		lift += supporting(bot.get_node("Arm" + bot.hand), rival)
		# A grazing normal, or a stale manifold with no load, cannot
		# support the machine. Compare with one tick of its weight.
		risk *= smoothstep(.12, .70, lift / (bot.total_mass * bot.B.GRAVITY * dt))
	unload = move_toward(unload, risk, dt * (32. if risk > unload else 6.))


func supporting(part: RigidBody3D, rival: Node) -> float:
	var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
	var lift := 0.
	for i in state.get_contact_count():
		var body := state.get_contact_collider_object(i) as RigidBody3D
		if body and body.get_parent() == rival:
			var normal := state.get_contact_local_normal(i)
			lift += normal.y * absf(state.get_contact_impulse(i).dot(normal))
	return lift


func touches(part: RigidBody3D, target: RigidBody3D) -> bool:
	var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i) == target:
			var owner := part.shape_find_owner(state.get_contact_local_shape(i))
			if part.shape_owner_get_owner(owner).name == &"Glove":
				return true
	return false


# A catch step can hit the canvas before its walking clip starts
# lowering the boot. Let the loaded knee take the compression instead
# of completing the rest of the stride through the floor.
func cushion(bot) -> void:
	if not bot.live or not bot.kit or not bot.upright() or not bot.mobile() or bot.motion.active \
			or bot.kicking or bot.evading or bot.running:
		return
	# Keep yielding while a severe stagger is still carrying the
	# chassis out of the footprint. Leave voluntary steps alone.
	var reaction = bot.dynamics.reaction
	var struck: bool = reaction.age < .25 or reaction.stagger.length_squared() > .04
	var recoil: bool = bot.attacking and bot.connected and not bot.Punch.jumping(bot.technique)
	if recoil:
		var height: float = bot.pelvis.position.y - bot.hip_height - bot.B.ANKLE_Y
		recoil = height < -.01 or bot.pelvis.linear_velocity.y > .38 or unload > 0.
	if not (struck or recoil):
		return
	var rising := smoothstep(-.20, .55, bot.pelvis.linear_velocity.y)
	var extra := lerpf(.026, .006, rising)
	var span: float = 2. * bot.leg_segment
	for side: String in ["R", "L"]:
		if not bot.foot_down(bot.forward_foot if side == "R" else bot.rear_foot):
			continue
		var thigh := "Thigh" + side
		var shin := "Shin" + side
		var upper: RigidBody3D = bot.get_node(thigh)
		var lower: RigidBody3D = bot.get_node(shin)
		var actual := (upper.basis.inverse() * lower.basis).get_euler().z
		var desired: float = (bot.targets[thigh] - bot.targets[shin]) * .5
		var limit := cos(.5 * actual) + extra / span
		if cos(desired) > limit:
			# Preserve the hip-to-ankle direction of the step.
			var give := acos(limit) - desired
			bot.targets[thigh] += give
			bot.targets[shin] -= give
