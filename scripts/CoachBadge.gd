extends Control

# Tactical marks on a 44 x 44 grid.
var kind := 0
var ink: Color


func stroke(points: Array) -> void:
	var line := PackedVector2Array()
	for i in range(0, points.size(), 2):
		line.append(Vector2(points[i], points[i + 1]))
	draw_polyline(line, ink, 3., true)


func _draw() -> void:
	match kind:
		0:
			draw_arc(Vector2(22, 22), 13, 0, TAU, 36, ink, 2.5, true)
			for axis in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				draw_line(Vector2(22, 22) + axis * 8., Vector2(22, 22) + axis * 19., ink, 2.5, true)
			draw_circle(Vector2(22, 22), 3., ink)
		1:
			for x in [5, 16, 27]:
				stroke([x, 9, x + 10, 22, x, 35])
		2:
			stroke([6, 9, 25, 9, 35, 19, 35, 28, 29, 34, 8, 34])
			stroke([17, 24, 7, 34, 17, 42])
			stroke([6, 17, 20, 17])
		3:
			stroke([24, 4, 8, 25, 21, 25, 17, 40, 36, 17, 23, 17, 27, 4, 24, 4])
		4:
			stroke([5, 29, 16, 17, 24, 25, 38, 10])
			stroke([26, 10, 38, 10, 38, 22])
			stroke([19, 37, 29, 37, 39, 27])
		5:
			stroke([4, 10, 15, 22, 4, 34])
			stroke([40, 10, 29, 22, 40, 34])
			stroke([22, 5, 22, 17])
			stroke([22, 27, 22, 39])
		6:
			stroke([8, 37, 17, 19, 35, 8, 39, 12, 24, 25, 17, 38, 8, 37])
			stroke([4, 27, 10, 15, 22, 8])
		7:
			stroke([4, 11, 15, 6, 29, 15, 40, 11, 34, 26, 22, 38, 10, 26, 4, 11])
			stroke([12, 18, 22, 25, 32, 18])
			stroke([22, 25, 22, 36])
