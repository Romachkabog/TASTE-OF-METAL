extends RefCounted

const Clips = preload("res://scripts/MotionClips.gd")
const B = preload("res://scripts/BalanceConfig.gd")

# Right ankle offset in the pelvis frame (+x forward, +y to the right).
# The left has the opposite offset. Only change support after touchdown.
var offset := Vector2.ZERO
var load_step := false
var flank_step := false
var intent := Vector2.ZERO
var start := Vector2.ZERO
var finish := Vector2.ZERO
var swing := 0
var next := 0
var phase := 0.0
var duration := 0.0
var lift := 0.0
var transfer := 0.0
var waiting := 0.0
var slip := 0.0
var dodge_time := 0.0
var dodge_side := 0.
var dodge_step := false
var dodge_launched := false
var cooldown := 0.
var sprint := 0.
var brake := 0.
var compression := 0.
var heel := 0.
var twist := 0.
var pump := 0.
var arm_arc := 0.
var fore_arc := 0.
var bank := 0.
var settle := 0.
var yaw := 0.
var pivot := false
var clip: Array = Clips.STEP
var run_motion: RefCounted
var sprint_step := false


func ankle_x(side: int, relaxed: float) -> float:
	# The stance leg carries the pelvis at a steady speed. The swinging
	# ankle eases away from the floor and slows again before touchdown.
	if swing == 0 or swing == side:
		return offset.x * side
	var support := lerpf(start.x, finish.x, phase)
	if load_step:
		return lerpf(offset.x, support, .22) * side
	return lerpf(offset.x, support, maxf(relaxed, .52)) * side


func landing(side: int, relaxed: float) -> float:
	if swing == 0:
		return 0.
	if relaxed <= 0.:
		# Transfer load on touchdown. If a heavy chassis left the swing ankle
		# hanging, extend that knee and soften the old support until contact.
		var settle := .029 * smoothstep(.085, .245, waiting)
		return settle if side == swing else -settle * .68
	var transfer_load := smoothstep(.72, 1., phase) * relaxed
	return transfer_load * (.012 if swing == side else -.009)


func evade(side: float) -> void:
	dodge_step = false
	dodge_launched = false
	dodge_time = B.DODGE_TIME
	cooldown = B.DODGE_RECOVERY
	dodge_side = signf(side)


func tick(
	dt: float,
	request: Vector2,
	error: float,
	lean: float,
	rate: float,
	relaxed: float,
	right: bool,
	left: bool,
	running := false,
	turn := 0.,
	split := 1.,
	reserve := 1.
) -> void:
	# Follow the actual stride, including backward travel and delayed landings.
	# A second response time lets the forearm trail the shoulder through reversal.
	if relaxed > 0.:
		var drive := clampf(-offset.x / B.RETURN_STRIDE, -1.35, 1.35)
		arm_arc = lerpf(arm_arc, drive, 1. - exp(-dt * 16.))
		fore_arc = lerpf(fore_arc, arm_arc, 1. - exp(-dt * 11.))
		bank = lerpf(bank, -transfer, 1. - exp(-dt * 19.))
		settle = lerpf(settle, absf(arm_arc - fore_arc), 1. - exp(-dt * 14.))
	sprint = move_toward(sprint, 1. if running else 0., dt * (5. if running else 4.))
	compression = 0.
	heel = 0.
	yaw = 0.
	pump = move_toward(pump, 0., dt * 2.)
	twist = move_toward(twist, 0., dt * 1.5)
	cooldown = maxf(0., cooldown - dt)
	dodge_time = maxf(0., dodge_time - dt)
	var elapsed := B.DODGE_TIME - dodge_time
	slip = dodge_side * smoothstep(0., .18, elapsed) * smoothstep(0., .25, dodge_time)
	var control := (1. - smoothstep(.15, .51, error)) * (1. - smoothstep(.14, .36, lean))
	var goal := request.limit_length(1.55) * control if dodge_time <= 0. else Vector2.ZERO
	var opening_dodge := dodge_step and dodge_time > 0. and elapsed < .23
	if opening_dodge and swing == 0 and not (left if dodge_side > 0. else right):
		dodge_step = false
		opening_dodge = false
	if opening_dodge:
		goal = Vector2(-.80, dodge_side) * control
	var braking := goal.dot(intent) < intent.length_squared()
	var acceleration := 9. if opening_dodge else (6. if braking else 4.)
	if load_step and goal.dot(intent) < 0.:
		acceleration = 9.
	intent = intent.move_toward(goal, dt * reserve * acceleration)
	if swing != 0 and phase >= 1.:
		waiting += dt
		# Do not restart the same leg because the landing ran late.
		# Shorten the reach until the sole can take the weight.
		if not (right if swing == 1 else left):
			if waiting < .14:
				return
			offset = offset.move_toward(Vector2.ZERO, dt * .45)
			finish = offset
			return
		next = -swing
		swing = 0
	if swing == 0:
		if dodge_time > 0. and not dodge_step:
			return
		var moving := intent.length() >= .32 and goal.length() > .16 and intent.dot(goal) > 0.
		var pivoting := absf(turn) > .295 and lean < .31 and (relaxed <= 0. or flank_step)
		if not moving and not pivoting and offset.is_zero_approx():
			next = 0
			return
		if not (left or right) or lean > .37:
			return
		var side := 1 if goal.dot(Vector2(B.BOXING_STANCE * split, B.HIP_SPAN)) >= 0. else -1
		if next != 0 and (relaxed > 0. or not offset.is_zero_approx() or not moving):
			side = next
		# On reversal close with the outboard boot while the inside foot is still loaded.
		if flank_step and offset.y > .05 and absf(offset.x) < .04 and next * goal.y > .16:
			side = -next
		pivot = pivoting and not moving
		sprint_step = running and moving
		var opening := pivot and offset.is_zero_approx()
		if opening:
			side = 1 if turn > 0. else -1
		# On the stand a pivot cannot lift the last supporting boot.
		if (load_step or not opening) and not (left if side == 1 else right):
			side = -side
		swing = side
		clip = (
			Clips.RUN if sprint_step else (Clips.CUT if pivot or absf(goal.y) > .54 else Clips.STEP)
		)
		start = offset
		finish = Vector2.ZERO
		if pivot and start.is_zero_approx():
			# Open the stance around the loaded foot and let the trailer
			# close it on the next beat. Never cross the two soles.
			finish = Vector2(.121 * signf(turn), .079)
			if load_step:
				# The rear boot opens sideways. Pulling it forward here
				# shortens the stance and drags the pelvis past the pivot.
				var advance := .025 * swing if swing * split > 0. else 0.
				finish = Vector2(advance, .025)
		if moving:
			var pace := clampf(minf(goal.length(), intent.length() + .45), .71, 1.05)
			var travel := intent.normalized() * pace * swing
			# Plan reach with the available drive at the start of weight transfer.
			if not running:
				travel *= lerpf(.55, 1., reserve)
				# Limit lateral acceleration on repeated steps with fast drives.
				if flank_step and absf(goal.x) < .1:
					travel.y /= lerpf(1., maxf(rate * rate, 1.), smoothstep(.5, 1., absf(intent.y)))
				if load_step and goal.x < 0.:
					travel.x *= minf(rate, 1.)
			finish = Vector2(
				(
					B.RUN_LENGTH * swing
					if running
					else travel.x * lerpf(B.STRIDE_LENGTH, B.RETURN_STRIDE, relaxed)
				),
				maxf(0., travel.y * lerpf(B.STEP_SIDE, .172, relaxed))
			)
			# Set the trailing foot down in stance before changing flanks.
			if (finish - start).length() < .07 and not start.is_zero_approx():
				finish = Vector2.ZERO
		duration = (
			(.46 if finish.is_zero_approx() else .5)
			* lerpf(B.GAIT_TIME, B.RETURN_GAIT, relaxed)
			/ lerpf(rate, 1., relaxed)
		)
		if opening_dodge and moving and start.is_zero_approx():
			swing = int(dodge_side)
			finish = Vector2(-.12 * swing, .26) * reserve
			duration = .31 / rate
		phase = 0.
		waiting = 0.
	# Compress the recovery phase on a stop, never skip contact.
	var braking_step := goal.length() <= .16 and not pivot and not sprint_step
	if braking_step and phase < .095 and start.is_zero_approx() and not finish.is_zero_approx():
		# Still in double support. Avoid launching a new stride at the bell.
		if left and right:
			swing = 0
			lift = 0.
			transfer = 0.
			return
	# Brake a lateral opening before the boot lands. Keep the current spread as a lower bound.
	if flank_step and not pivot and start.is_zero_approx() and phase < .72 \
			and finish.y > .05 and absf(finish.x) < .04:
		if goal.y * swing < -.16 or braking_step:
			finish.y = maxf(offset.y, finish.y - dt * reserve * 1.65)
	if load_step and not pivot and phase < .50 and not finish.is_zero_approx():
		# Shorten a committed step only while the toe is still rising.
		var reversing := goal.dot((finish - start) * swing) < 0.
		if braking_step or reversing:
			finish = finish.move_toward(start, dt * reserve * .85)
	var tempo := 1. if not braking_step else 1. + .25 * reserve
	# Finish the trailing leg's arc sooner, still waiting for sole contact.
	if brake > 0. and sprint_step and swing * split < 0.:
		tempo += .85 * brake * reserve
	if brake > 0. and sprint_step:
		# Reduce time spent on one leg after an early stop request.
		tempo += .55 * brake * reserve * (1. - smoothstep(.3, .7, phase))
	if load_step and braking_step:
		# On slow drives, start braking during the backward stride itself.
		# Keep the landing check before handing support to the other foot.
		if finish.is_zero_approx() and absf(start.y) > absf(start.x):
			# Ease a full lateral stop on fast legs. Keep the quick closure
			# when steering, checking a diagonal or preparing the next move.
			var ease := 0.
			if request.is_zero_approx() and absf(turn) < .15:
				ease = smoothstep(1., 1.12, rate) * (1. - smoothstep(.01, .06, absf(start.x)))
			tempo += .24 * (1. - ease) * reserve
		elif finish.is_zero_approx() or (finish.x - start.x) * swing < 0.:
			tempo += clampf(1. - rate, 0., .24) * reserve
	phase = minf(1., phase + dt * tempo / duration)
	if relaxed > 0.:
		offset = start.lerp(finish, smoothstep(.095, .905, phase))
		var weight := smoothstep(0., .36, phase) * smoothstep(0., .36, 1. - phase)
		twist = 0.
		transfer = swing * weight * .026
		lift = weight * B.STRIDE_LIFT
		if pivot and flank_step:
			yaw = clampf(turn * .65, -.24, .24) * weight
		return
	var drive := sprint_step and run_motion != null
	var key := Clips.pose(run_motion.STRIDE if drive else clip, phase)
	offset = start.lerp(finish, key.x)
	lift = maxf(0., key.y)
	if brake > 0. and sprint_step and swing * split > 0.:
		# Flatten the last forward arc so the boot can take load earlier.
		lift *= 1. - .45 * brake
	compression = key.z
	transfer = swing * lift * (.12 if sprint_step else .21)
	yaw = (
		clampf(turn * .88, -.28, .28) * smoothstep(.0, .46, phase) * smoothstep(0., .44, 1. - phase)
	)
	if sprint_step:
		var action := Clips.pose(run_motion.DRIVE if drive else Clips.SPRINT, phase)
		heel = action.x
		twist = action.y * swing
		pump = action.z * swing * sprint
	else:
		twist = .026 * swing * sin(phase * PI)
		pump = .063 * swing * sin(phase * PI)
