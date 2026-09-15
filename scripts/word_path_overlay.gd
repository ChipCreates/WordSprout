extends Control

## Board-wide capsules stay separate from transient per-tile feedback.
var paths: Array = []
var cell_size := 48.0

func _draw() -> void:
	for path in paths:
		var cells: Array = path["cells"]
		if cells.is_empty():
			continue
		var start := (Vector2(cells.front()) + Vector2.ONE * 0.5) * cell_size
		var end := (Vector2(cells.back()) + Vector2.ONE * 0.5) * cell_size
		var color: Color = path["color"]
		var radius := cell_size * 0.375
		# A thick segment with circular end caps forms one continuous pill,
		# including diagonal and reversed words and overlapping discoveries.
		draw_line(start, end, Color(color, 0.46), radius * 2.0, true)
		draw_circle(start, radius, Color(color, 0.46), true, -1.0, true)
		if start != end:
			draw_circle(end, radius, Color(color, 0.46), true, -1.0, true)
		var tangent := (end - start).normalized()
		var normal := Vector2(-tangent.y, tangent.x) * radius
		if start != end:
			draw_line(start + normal, end + normal, Color(color, 0.95), 2.0, true)
			draw_line(start - normal, end - normal, Color(color, 0.95), 2.0, true)
			var angle := tangent.angle()
			draw_arc(start, radius, angle + PI * 0.5, angle + PI * 1.5, 24, Color(color, 0.95), 2.0, true)
			draw_arc(end, radius, angle - PI * 0.5, angle + PI * 0.5, 24, Color(color, 0.95), 2.0, true)
		else:
			draw_arc(start, radius, 0, TAU, 40, Color(color, 0.95), 2.0, true)
