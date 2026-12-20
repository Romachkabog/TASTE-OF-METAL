extends RefCounted

# One observer per AI per round. It never writes to the program or physics state.
var row := -1
var starts := {}
var hits := {}
var guards := {}
var damage := {}
var clean := 0
var blocked := 0
var misses := 0
var falls := 0
var faults := 0
var heat := 0.
var peak := 0.
var impulse := 0.
var followups := 0
var follow_hits := 0
var following := false
var stopped := false


func launch(source: int, continuation: bool) -> void:
	row = source
	following = continuation
	followups += int(continuation)
	starts[row] = starts.get(row, 0) + 1


func contact(hit) -> void:
	peak = maxf(peak, hit.impulse)
	impulse += hit.impulse
	if hit.blocked:
		blocked += 1
		guards[row] = guards.get(row, 0) + 1
	else:
		clean += 1
		follow_hits += int(following)
		hits[row] = hits.get(row, 0) + 1
		damage[row] = damage.get(row, 0) + hit.damage


func sample(bot) -> void:
	heat = maxf(heat, bot.cpu_heat)
	if not stopped and not bot.upright():
		falls += 1
	stopped = not bot.upright()
