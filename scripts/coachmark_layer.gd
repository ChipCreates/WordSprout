extends Control

## Godot equivalent of the original WordSprout's OnboardingCoachmark.tsx: an
## anchored, non-modal popover (spotlight + arrow) pointing at the actual
## live control a step is teaching, instead of a static docked banner.
##
## The original resolves each step's `anchorSelector` against the live DOM;
## Godot has no selector equivalent, so each anchor is instead a node tagged
## with the group "onboarding_anchor_<step_id with - replaced by _>" (see
## puzzle_view.gd, main_shell.gd for where those tags get added). Polling on
## a timer + on resize mirrors the original's resize/scroll/500ms-interval
## re-measure loop.

const BUBBLE_MARGIN := 12.0
const BUBBLE_WIDTH := 280.0
const SPOTLIGHT_OUTSET := 6.0
const REFRESH_INTERVAL := 0.5

@onready var spotlight: ColorRect = $Spotlight
@onready var refresh_timer: Timer = $RefreshTimer

var _bubble: PanelContainer
var _title_label: Label
var _body_label: Label
var _dismiss_button: Button
var _arrow: Polygon2D
var _active_step: Variant = null
var _pulse_time := 0.0
var _layout_revision := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	spotlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_bubble()
	refresh_timer.timeout.connect(_refresh)
	get_viewport().size_changed.connect(_refresh)
	visible = false
	_refresh()

func _build_bubble() -> void:
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	_bubble.custom_minimum_size = Vector2(BUBBLE_WIDTH, 0)
	var bubble_style := StyleBoxFlat.new()
	bubble_style.bg_color = Color(0.07, 0.24, 0.19, 0.96)
	bubble_style.border_width_left = 1
	bubble_style.border_width_top = 1
	bubble_style.border_width_right = 1
	bubble_style.border_width_bottom = 1
	bubble_style.border_color = Color(0.35, 0.65, 0.4, 0.7)
	bubble_style.corner_radius_top_left = 16
	bubble_style.corner_radius_top_right = 16
	bubble_style.corner_radius_bottom_right = 16
	bubble_style.corner_radius_bottom_left = 16
	bubble_style.content_margin_left = 16.0
	bubble_style.content_margin_top = 14.0
	bubble_style.content_margin_right = 16.0
	bubble_style.content_margin_bottom = 14.0
	bubble_style.shadow_color = Color(0, 0.894, 0.475, 0.2)
	bubble_style.shadow_size = 10
	_bubble.add_theme_stylebox_override("panel", bubble_style)
	add_child(_bubble)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_bubble.add_child(column)

	_title_label = Label.new()
	_title_label.add_theme_color_override("font_color", Color(0.0, 0.894, 0.475, 1))
	_title_label.add_theme_font_size_override("font_size", 16)
	column.add_child(_title_label)

	_body_label = Label.new()
	_body_label.add_theme_color_override("font_color", Color(0.94, 0.98, 0.86, 1))
	_body_label.add_theme_font_size_override("font_size", 13)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_body_label)

	_dismiss_button = Button.new()
	_dismiss_button.text = "Got it"
	_dismiss_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_dismiss_button.pressed.connect(_on_dismiss_pressed)
	column.add_child(_dismiss_button)

	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(0, -7), Vector2(7, 0), Vector2(0, 7), Vector2(-7, 0)])
	_arrow.color = bubble_style.bg_color
	add_child(_arrow)

func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta
	var pulse: float = 0.65 + 0.2 * sin(_pulse_time * (TAU / 1.8))
	(spotlight.material as ShaderMaterial).set_shader_parameter("ring_strength", pulse)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_on_dismiss_pressed()

func _refresh() -> void:
	var levels_completed: int = GameState.data["completed_levels"].size()
	var seen: Dictionary = GameState.data["onboarding_seen"]
	for step in Onboarding.eligible_steps(levels_completed, seen):
		var group_name := "onboarding_anchor_%s" % str(step["id"]).replace("-", "_")
		var anchor: Control = get_tree().get_first_node_in_group(group_name)
		if anchor == null or not anchor.is_visible_in_tree():
			continue
		var rect := anchor.get_global_rect()
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		_active_step = step
		_present(rect, step)
		return
	_active_step = null
	_layout_revision += 1
	visible = false

func _present(anchor_rect: Rect2, step: Dictionary) -> void:
	_layout_revision += 1
	var revision := _layout_revision
	var copy_changed: bool = _title_label.text != str(step["title"]) or _body_label.text != str(step["body"])
	# Every eligible-step poll (every REFRESH_INTERVAL) calls _present() again
	# even when nothing changed, just to react to layout/anchor movement. Only
	# a genuinely new step needs the hide -> remeasure -> reveal dance; doing
	# it unconditionally made an already-visible bubble collapse to zero
	# height and pop back every tick.
	var needs_remeasure := copy_changed or not visible
	if needs_remeasure:
		_bubble.modulate.a = 0.0
		_arrow.visible = false
		spotlight.visible = false
		_bubble.size = Vector2(BUBBLE_WIDTH, 0)
	# Containers must be visible to receive their layout sorts; hide their
	# rendering during measurement instead of hiding the entire layer.
	visible = true
	_title_label.text = str(step["title"])
	_body_label.text = str(step["body"])
	if needs_remeasure:
		# Wrapped labels report their height only after the container has
		# assigned their width. Keep the first presentation hidden until both
		# sorts settle.
		await get_tree().process_frame
		await get_tree().process_frame
		if revision != _layout_revision or _active_step == null:
			return

	var viewport_size := get_viewport_rect().size
	var hole := Rect2(
		anchor_rect.position - Vector2(SPOTLIGHT_OUTSET, SPOTLIGHT_OUTSET),
		anchor_rect.size + Vector2(SPOTLIGHT_OUTSET, SPOTLIGHT_OUTSET) * 2.0)
	var mat := spotlight.material as ShaderMaterial
	mat.set_shader_parameter("hole_rect", Vector4(hole.position.x, hole.position.y, hole.size.x, hole.size.y))
	mat.set_shader_parameter("viewport_size", viewport_size)

	var bubble_height: float = _bubble.get_combined_minimum_size().y
	# The app header floats above this layer on desktop, so "space above" the
	# anchor really ends at the header's bottom edge, not the viewport's top.
	var header_floor := BUBBLE_MARGIN
	var header_node: Control = get_tree().get_first_node_in_group("app_header")
	if header_node != null and header_node.is_visible_in_tree():
		header_floor = header_node.get_global_rect().end.y + BUBBLE_MARGIN
	var space_below: float = viewport_size.y - (anchor_rect.position.y + anchor_rect.size.y)
	var place_above: bool = space_below < 160.0 and anchor_rect.position.y > header_floor + 160.0

	var bubble_top: float
	# Both branches must keep the bubble's full height on-screen -- clamping
	# only bubble_top (and not bubble_top + bubble_height) let the bottom
	# edge run past the viewport when placed below a tall anchor.
	var bottom_limit := maxf(header_floor, viewport_size.y - BUBBLE_MARGIN - bubble_height)
	if place_above:
		bubble_top = maxf(header_floor, anchor_rect.position.y - BUBBLE_MARGIN - bubble_height)
	else:
		bubble_top = clampf(anchor_rect.position.y + anchor_rect.size.y + BUBBLE_MARGIN, header_floor, bottom_limit)

	var anchor_center_x: float = anchor_rect.position.x + anchor_rect.size.x / 2.0
	var bubble_left: float = clampf(anchor_center_x - BUBBLE_WIDTH / 2.0, BUBBLE_MARGIN, viewport_size.x - BUBBLE_WIDTH - BUBBLE_MARGIN)

	_bubble.position = Vector2(bubble_left, bubble_top)
	_bubble.size = Vector2(BUBBLE_WIDTH, bubble_height)

	var arrow_x: float = clampf(anchor_center_x - bubble_left, 16.0, BUBBLE_WIDTH - 16.0)
	var arrow_y: float = bubble_top - 7.0 if not place_above else bubble_top + bubble_height + 7.0
	_arrow.rotation = 0.0 if not place_above else PI
	_arrow.position = Vector2(bubble_left + arrow_x, arrow_y)
	_bubble.modulate.a = 1.0
	_arrow.visible = true
	spotlight.visible = true
	visible = true

func _on_dismiss_pressed() -> void:
	if _active_step == null:
		return
	GameState.data["onboarding_seen"] = Onboarding.dismiss_step(GameState.data["onboarding_seen"], _active_step["id"])
	_refresh()
