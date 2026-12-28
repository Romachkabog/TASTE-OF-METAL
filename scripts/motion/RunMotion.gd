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
	Vector4(0., -1.28, -.39, .03),
	Vector4(.22, -.93, .12, .02),
	Vector4(.45, -.12, 1.48, -.04),
	Vector4(.66, .62, 2.19, -.105),
	Vector4(.88, 1.01, 2.57, -.14),
	Vector4(1., 1.13, 2.69, -.13)
]

# Retreat: load over the front leg, pull the visor behind the guard,
# then fold over the landing. Pitch, lead reach, rear cover.
const BACKSTEP := [
	Vector4(0., 0., 0., 0.),
	Vector4(.13, -.09, -.12, .08),
	Vector4(.34, .22, .36, .12),
	Vector4(.53, .19, .29, .08),
	Vector4(.76, -.11, -.16, -.09),
	Vector4(1., 0., 0., 0.)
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
	var phase: float = bot.motion.age / bot.motion.duration
	var back: bool = bot.motion.kind == bot.Motion.BACK
	var retreat := FootClips.pose(BACKSTEP, phase) if back else Vector3.ZERO
	if back:
		bot.targets.Torso += retreat.x
		bot.targets.Head -= .32 * retreat.x
	for side in ["R", "L"]:
		var arm: String = "Arm" + side
		var fore: String = "Fore" + side
		if not bot.working(arm):
			continue
		if back:
			var lead: bool = side == bot.lead_hand
			bot.targets[arm] += retreat.y if lead else retreat.z
			bot.targets[fore] += -.55 * retreat.y if lead else retreat.z
		else:
			var mirror := 1. if side == "R" else -1.
			var axis: Vector2 = bot.motion.axis
			var reach := mirror * (axis.y + .65 * axis.x)
			bot.targets[arm] += reach * .32 * sin(TAU * phase)
			bot.targets[fore] += reach * .26 * sin(TAU * pow(phase, 1.32))
		var upper: float = bot.targets[arm]
		bot.targets[fore] = clampf(bot.targets[fore], upper + .025, upper + 2.52)


# Open the trailing elbow even as the arm passes vertical, where yaw
# alone cannot move it away from the ribs.
func flare(side: float) -> float:
	return -side * (.035 + .19 * smoothstep(-.40, .78, side * shoulder))


func arm_pose(side: float) -> Vector3:
	var pose := FootClips.pose(ARMS, .5 - .5 * side * shoulder)
	pose.y = FootClips.pose(ARMS, .5 - .5 * side * lerpf(shoulder, elbow, .32)).y
	pose.y = clampf(pose.y, pose.x + .025, pose.x + 2.52)
	return pose
