class_name WordPathOverlay
extends Control

## Board-wide capsules stay separate from transient per-tile feedback.
var paths: Array = []
var cell_size := 48.0
## How big a selected tile grows, so the halo can clear its enlarged edges.
var selected_scale := 1.5
var preview_active := false
var hint_cells: Array = []
var hint_color := Color("ffd75e")
var _preview_shadow: Panel
var _preview_bloom: Panel
var _preview_halo: Panel

func _ready() -> void:
	_ensure_panels()

func _ensure_panels() -> void:
	if _preview_shadow == null:
		_preview_shadow = _build_halo_panel("PreviewShadow")
		_preview_shadow.z_as_relative = false
		_preview_shadow.z_index = 18

	if _preview_bloom == null:
		_preview_bloom = _build_halo_panel("PreviewBloom")
		_preview_bloom.z_as_relative = false
		_preview_bloom.z_index = 24

	if _preview_halo == null:
		_preview_halo = _build_halo_panel("PreviewHalo")
		_preview_halo.z_as_relative = false
		_preview_halo.z_index = 25

func _build_halo_panel(panel_name: String) -> Panel:
	var panel := Panel.new()
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	add_child(panel)
	return panel

func _draw() -> void:
	_draw_live_path(hint_cells, hint_color)

## `from`/`to` are the on-board pixel centers of the first and last letters in
## the current selection. Draws one rounded-rectangle bordered glow spanning
## the whole word with a rich drop shadow effect beneath the elevated word.
func set_preview_line(from: Vector2, to: Vector2, color: Color = Color("67ec7c")) -> void:
	_ensure_panels()
	var delta := to - from
	var length := delta.length()
	var scale_factor := maxf(selected_scale, 1.5)
	var height := cell_size * scale_factor + 4.0
	var pad := height * 0.5
	var angle := delta.angle() if length > 0.001 else 0.0
	var center := (from + to) * 0.5
	var radius := int(height * 0.22)
	var box_size := Vector2(length + pad * 2.0, height)

	# Downward drop shadow in screen space (un-rotated so it always falls down)
	var shadow_offset := Vector2(0.0, 10.0).rotated(-angle)
	_layout_halo_panel(_preview_shadow, center, box_size, angle)
	_style_shadow_panel(_preview_shadow, shadow_offset, radius)

	_layout_halo_panel(_preview_bloom, center, box_size + Vector2.ONE * 6.0, angle)
	_style_halo_panel(_preview_bloom, Color(color, 0.45), 4, radius + 3)

	_layout_halo_panel(_preview_halo, center, box_size, angle)
	_style_halo_panel(_preview_halo, Color(color.lightened(0.20), 1.0), 3, radius)
	preview_active = true

func _layout_halo_panel(panel: Panel, center: Vector2, size: Vector2, angle: float) -> void:
	panel.size = size
	panel.pivot_offset = size * 0.5
	panel.position = center - panel.pivot_offset
	panel.rotation = angle
	panel.visible = true

func _style_shadow_panel(panel: Panel, shadow_offset: Vector2, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.45)
	style.draw_center = true
	style.border_color = Color(0, 0, 0, 0)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.70)
	style.shadow_size = 14
	style.shadow_offset = shadow_offset
	style.set_corner_radius_all(radius)
	panel.add_theme_stylebox_override("panel", style)

func _style_halo_panel(panel: Panel, border: Color, width: int, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	panel.add_theme_stylebox_override("panel", style)

func clear_preview() -> void:
	preview_active = false
	if _preview_shadow != null:
		_preview_shadow.visible = false
	if _preview_halo != null:
		_preview_halo.visible = false
	if _preview_bloom != null:
		_preview_bloom.visible = false

func set_hint(cells: Array, color: Color = Color("ffd75e")) -> void:
	hint_cells = cells.duplicate()
	hint_color = color
	queue_redraw()

func clear_hint() -> void:
	hint_cells.clear()
	queue_redraw()

func _draw_live_path(cells: Array, color: Color) -> void:
	if cells.is_empty():
		return
	var start := (Vector2(cells.front()) + Vector2.ONE * 0.5) * cell_size
	var end := (Vector2(cells.back()) + Vector2.ONE * 0.5) * cell_size
	var glow_width := cell_size * 0.30
	var core_width := maxf(4.0, cell_size * 0.12)
	draw_line(start, end, Color(color, 0.24), glow_width, true)
	draw_line(start, end, Color(color, 0.98), core_width, true)
	var endpoint_radius := core_width * 1.15
	for point in [start, end]:
		draw_circle(point, endpoint_radius * 2.0, Color(color, 0.20), true, -1.0, true)
		draw_circle(point, endpoint_radius, color, true, -1.0, true)
