extends RefCounted

const Program = preload("res://scripts/ChipProgram.gd")
const Rig = Program.Rig
const B = Program.B

const Log = preload("res://scripts/DecisionLog.gd")
var trace: Log
var program: Program
var clock: int
var active: Array[int] = []
var pending: Array[int] = []
var due := PackedFloat64Array()
var queued := PackedByteArray()
var hit_cost := PackedFloat64Array()
var miss_cost := PackedFloat64Array()
var samples := []
var checks := PackedInt32Array()
var fixed_mhz: float
var free_mhz: float
var credits: float
var capacity: float
var now := 0.
var spent := 0.
var elapsed := 0.
var previous_work := 0.
var previous_checks := 0
var previous_elapsed := 0.
var wait_sum := 0.
var completed := 0
var used_mhz := 0.
var delay := 0.
var rate := 0.
var heat_rate := 0.


func _init(chip: Program, mhz: int, rack: Program.Rack = null) -> void:
	program = chip
	clock = mhz
	for buffer in [due, queued, hit_cost, miss_cost, samples, checks]:
		buffer.resize(Program.SIZE)
	samples.fill(false)
	var scale := rack.chip_scale() if rack else 1.
	fixed_mhz = chip.style.cost() * scale + (rack.cost() if rack else 0)
	# Even an oversized rack retains a short time slice for control.
	free_mhz = maxf(B.CPU_MIN_RULE_MHZ, clock - fixed_mhz)
	capacity = free_mhz * B.CPU_BURST
	for i in Program.SIZE:
		if not chip.available(chip.slots[i]):
			continue
		active.append(i)
		hit_cost[i] = chip.sample_cost(i) * scale * Program.DEFAULT_MS * .001
		miss_cost[i] = chip.sample_cost(i, false) * scale * Program.DEFAULT_MS * .001
		capacity = maxf(capacity, hit_cost[i])
	credits = capacity
	delay = chip.delay(mhz, rack)


# All jobs age at the same rate. Their relative order is constant while queued.
func earlier(a: int, b: int) -> bool:
	var diff := (
		float(program.slots[a].priority - program.slots[b].priority)
		- (due[a] - due[b]) * B.CPU_AGE_PER_SECOND
	)
	return a < b if absf(diff) < .000001 else diff > 0.


# Commit exactly one transition for the chosen card. Keep global samples,
# their queue positions, CPU credits and all action cooldowns across states.
func activate(index: int) -> void:
	samples[index] = false
	if trace:
		trace.latest.erase(index)
	var target: int = program.slots[index].next_state
	if not target or target == program.current_state:
		return
	program.current_state = target
	for i in active:
		if program.slots[i].state:
			if queued[i]:
				pending.erase(i)
				queued[i] = 0
			samples[i] = false
			if trace:
				trace.latest.erase(i)
			due[i] = now


func tick(bot: Rig, foe: Rig, distance: float, dt: float, timers: Array) -> void:
	program.readout.observe(bot, foe, distance, dt)
	credits = minf(capacity, credits + dt * free_mhz)
	var added := false
	for i in active:
		if (
			not program.live(program.slots[i])
			or timers[i] > 0.
			or queued[i]
			or due[i] > now + .000001
		):
			continue
		# A missed deadline replaces the previous reading, never queues duplicates.
		samples[i] = false
		due[i] = now
		queued[i] = 1
		pending.append(i)
		added = true
	if added and pending.size() > 1:
		pending.sort_custom(earlier)
	while not pending.is_empty():
		var i := pending[0]
		# Reserve the full job to avoid peeking at a condition for free.
		if credits + .000001 < hit_cost[i]:
			break
		pending.pop_front()
		queued[i] = 0
		var slot: Dictionary = program.slots[i]
		var receipt: Variant = {} if trace else null
		samples[i] = program.triggered(slot, bot, foe, distance, receipt)
		if trace:
			trace.sample(i, program, bot, distance, receipt, now, now - due[i])
		var work := hit_cost[i] if samples[i] else miss_cost[i]
		credits -= work
		spent += work
		completed += 1
		checks[i] += 1
		wait_sum += now - due[i]
		due[i] = now + slot.poll_ms * .001
	if trace:
		trace.at = now
	now += dt
	elapsed += dt
	if elapsed + .000001 >= B.CPU_WINDOW:
		measure(bot)
	if heat_rate > 0. and bot.cpu_heat < B.CPU_WORK_CEILING:
		bot.cpu_heat = minf(B.CPU_WORK_CEILING, bot.cpu_heat + heat_rate * dt)


func measure(bot: Rig) -> void:
	# A burst may use saved credits. Report the work at the hardware rate,
	# carrying that burst into the next window instead of losing it.
	var work := minf(spent, free_mhz * elapsed)
	var span := previous_elapsed + elapsed
	used_mhz = minf(clock, fixed_mhz + (work + previous_work) / span)
	rate = (completed + previous_checks) / span
	previous_work = work
	previous_checks = completed
	previous_elapsed = elapsed
	var waiting := wait_sum / maxf(1., completed)
	if not pending.is_empty():
		waiting = maxf(waiting, now - due[pending[0]])
	delay = minf(
		B.CPU_MAX_DELAY, waiting + maxf(0., fixed_mhz + free_mhz - clock) * B.THROTTLE_PER_MHZ
	)
	var load_ratio := used_mhz / clock
	var factor := bot.modules.heat_gain(0.) / B.CPU_PER_DOWN if bot.kit else 1.
	heat_rate = B.CPU_WORK_HEAT * factor * smoothstep(B.CPU_WARM_LOAD, 1., load_ratio)
	elapsed = 0.
	spent -= work
	wait_sum = 0.
	completed = 0


func report() -> String:
	return (
		"ЦПУ   %.1f / %d МГц   ·   %.0f проверок/с\nОчередь   %d   ·   задержка +%d мс\nНагрев от нагрузки   +%.2f %%/с"
		% [used_mhz, clock, rate, pending.size(), roundi(delay * 1000), heat_rate]
	)
