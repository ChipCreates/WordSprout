extends Control

## Board-wide capsules stay separate from transient per-tile feedback.
var paths: Array = []
var cell_size := 48.0
var preview_cells: Array = []
var hint_cells: Array = []
var preview_color := Color("b8f28f")
var hint_color := Color("ffd75e")

func _draw() -> void:
	_draw_live_path(preview_cells, preview_color, false)
	_draw_live_path(hint_cells, hint_color, true)

func set_preview(cells: Array, color: Color = Color("b8f28f")) -> void:
	preview_cells = cells.duplicate()
	preview_color = color
	queue_redraw()

func clear_preview() -> void:
	preview_cells.clear()
	queue_redraw()

func set_hint(cells: Array, color: Color = Color("ffd75e")) -> void:
	hint_cells = cells.duplicate()
	hint_color = color
	queue_redraw()

func clear_hint() -> void:
	hint_cells.clear()
	queue_redraw()


func _draw_live_path(cells: Array, color: Color, hint: bool) -> void:
	if cells.is_empty():
		return
	var start := (Vector2(cells.front()) + Vector2.ONE * 0.5) * cell_size
	var end := (Vector2(cells.back()) + Vector2.ONE * 0.5) * cell_size
	var glow_width := cell_size * (0.30 if hint else 0.22)
	var core_width := maxf(4.0, cell_size * (0.12 if hint else 0.09))
	draw_line(start, end, Color(color, 0.24), glow_width, true)
	draw_line(start, end, Color(color, 0.98), core_width, true)
	var endpoint_radius := core_width * (1.15 if hint else 0.85)
	for point in [start, end]:
		draw_circle(point, endpoint_radius * 2.0, Color(color, 0.20), true, -1.0, true)
		draw_circle(point, endpoint_radius, color, true, -1.0, true)
