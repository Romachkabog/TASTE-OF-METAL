# The elbow follows the shoulder. Keep the final swing through the entry blend.
extends RefCounted

# One support exchange. Recover the heel early, lead with the knee,
# then bring the sole back under the body before the next push.
const FootClips = preload("res://scripts/MotionClips.gd")
const STRIDE := [
	Vector4(0., 0., 0., .012),
	Vector4(.12, -.025, .091, .048),
	Vector4(.30, .092, .277, .032),
	Vector4(.51, .51, .301, .008),
	Vector4(.72, .91, .158, .0),
	Vector4(.88, 1.035, .044, .014),
	Vector4(1., 1., 0., .012)
]
# Heel pitch, chest yaw, opposite arm drive. Reverse sides at contact.
const DRIVE := [
	Vector4(0., 0., .175, -1.),
	Vector4(.20, -.73, .141, -.90),
	Vector4(.39, -.66, .035, -.34),
	Vector4(.61, -.19, -.126, .51),
	Vector4(.84, .105, -.192, .98),
	Vector4(1., 0., -.175, 1.)
]
# Absolute pitches and shoulder bearing, from trailing elbow to high fist.
const ARMS := [
	Vector4(0., -1.02, .38, .14),
	Vector4(.27, -.52, .94, .08),
	Vector4(.5, .08, 1.61, -.045),
	Vector4(.78, .82, 2.26, -.135),
	Vector4(1., 1.23, 2.68, -.19)
]

var shoulder := 0.
var elbow := 0.
var enabled := false
var catch := 0.


func reset() -> void:
	enabled = false
	shoulder = 0.
	elbow = 0.
	catch = 0.


func advance(bot, dt: float) -> void:
	if not bot.live or not bot.mobile() or not bot.upright() or bot.attacking or bot.evading \
			or bot.yielding or bot.stagger > 0. or bot.brace_time_left > 0. \
			or bot.short_entry or bot.bracing_entry:
		reset()
		return
	if not bot.running and not bot.motion.active and bot.entry_guard <= 0. \
			and bot.feet.sprint <= 0. and catch == 0.:
		reset()
		return
	enabled = true
	var heavy := smoothstep(78., 160., bot.total_mass)
	var response := lerpf(28., 18., heavy)
	var target: float = bot.feet.pump if bot.running else 0.
	shoulder = lerpf(shoulder, target, 1. - exp(-dt * response))
	elbow = lerpf(elbow, shoulder, 1. - exp(-dt * response * .72))
	var landing := 0.
	if bot.motion.active and bot.motion.kind != bot.Motion.LEAP:
		var phase: float = bot.motion.age / bot.motion.duration
		if phase > .48 and bot.Motion.supported(bot):
			landing = smoothstep(.48, .74, phase) * (1. - smoothstep(.82, 1., phase))
	elif not bot.running and bot.feet.sprint > 0. and bot.Motion.supported(bot):
		landing = -bot.feet.sprint
	catch = lerpf(catch, landing, 1. - exp(-dt * response))
	if absf(catch) < .001 and landing == 0.:
		catch = 0.


func apply(bot) -> void:
	if not enabled or not bot.upright() or bot.attacking or bot.yielding:
		return
	bot.targets.Torso -= .095 * catch
	bot.targets.Head += .065 * catch
	if bot.running:
		var load := smoothstep(.0, .05, bot.feet.compression)
		bot.targets.Torso -= bot.feet.sprint * (.035 + .075 * load)
		bot.targets.Head += .045 * load
	var burst: bool = bot.motion.active and bot.motion.kind != bot.Motion.LEAP
	if not burst:
		return
	for side in ["R", "L"]:
		var arm: String = "Arm" + side
		var fore: String = "Fore" + side
		if not bot.working(arm):
			continue
		var mirror := 1. if side == "R" else -1.
		var phase: float = bot.motion.age / bot.motion.duration
		var axis: Vector2 = bot.motion.axis
		var reach := mirror * (axis.y + .65 * axis.x)
		bot.targets[arm] += reach * .32 * sin(TAU * phase)
		bot.targets[fore] += reach * .26 * sin(TAU * pow(phase, 1.32))
		var upper: float = bot.targets[arm]
		bot.targets[fore] = clampf(bot.targets[fore], upper + .025, upper + 2.52)


func arm_pose(side: float) -> Vector3:
	var pose := FootClips.pose(ARMS, .5 - .5 * side * shoulder)
	pose.y = FootClips.pose(ARMS, .5 - .5 * side * elbow).y
	pose.y = clampf(pose.y, pose.x + .025, pose.x + 2.52)
	return pose
