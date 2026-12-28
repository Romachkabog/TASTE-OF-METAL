# Ordered override and local offset layers. An omitted joint retains its previous goal.
extends RefCounted

class Layer:
	var rotations: Dictionary
	var mask: Dictionary
	var weight := 0.
	var additive := false


var layers: Array[Layer] = []
var count := 0


func clear() -> void:
	count = 0


func push(rotations: Dictionary, mask: Dictionary, weight: float, additive := false) -> void:
	if weight <= 0.:
		return
	if count == layers.size():
		layers.append(Layer.new())
	var layer := layers[count]
	layer.rotations = rotations
	layer.mask = mask
	layer.additive = additive
	layer.weight = minf(weight, 1.)
	count += 1


func weight_at(layer: Layer, part: StringName) -> float:
	if not layer.rotations.has(part):
		return 0.
	return layer.weight * clampf(layer.mask.get(part, 0.), 0., 1.)


func rotation(part: StringName, base: Basis) -> Basis:
	for i in count:
		var layer := layers[i]
		var weight := weight_at(layer, part)
		# Explicit zero preserves the original motor's Basis round trip through slerp.
		if layer.mask.has(part) and layer.rotations.has(part):
			if layer.additive:
				base = base * Basis.IDENTITY.slerp(layer.rotations[part], weight)
			else:
				base = base.slerp(layer.rotations[part], weight)
	return base


func hinge(part: StringName, base: float, parent_angle: float, low: float, high: float) -> float:
	for i in count:
		var layer := layers[i]
		var weight := weight_at(layer, part)
		if weight > 0.:
			var goal: Basis = layer.rotations[part]
			var angle := goal.get_euler().z
			if layer.additive:
				angle += base - parent_angle
			base = lerpf(base, parent_angle + clampf(angle, low, high), weight)
	return base
