class_name TouchScroll
extends RefCounted

## Enables smooth 1:1 touch dragging with momentum on any ScrollContainer,
## working identically on mobile Web/PWA, Android, and iOS regardless of which
## card, panel, or button is under the player's finger.
static func enable(scroll: ScrollContainer, deadzone: int = 12) -> void:
	if scroll == null:
		return
	scroll.scroll_deadzone = deadzone
	_apply_pass_recursive(scroll, scroll)
	if scroll.get_node_or_null("_TouchScrollDriver") == null:
		var driver := _TouchScrollDriver.new()
		driver.name = "_TouchScrollDriver"
		driver.scroll = scroll
		driver.deadzone = float(deadzone)
		scroll.add_child(driver)

static func _apply_pass_recursive(node: Node, root_scroll: ScrollContainer) -> void:
	if node is Control and node != root_scroll:
		if node.mouse_filter == Control.MOUSE_FILTER_STOP:
			node.mouse_filter = Control.MOUSE_FILTER_PASS
		if node is BaseButton:
			node.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for child in node.get_children():
		_apply_pass_recursive(child, root_scroll)

class _TouchScrollDriver extends Node:
	var scroll: ScrollContainer
	var deadzone: float = 12.0
	var _active_index: int = -1
	var _press_pos: Vector2 = Vector2.ZERO
	var _last_y: float = 0.0
	var _last_time_usec: int = 0
	var _dragging: bool = false
	var _velocity_y: float = 0.0

	func _ready() -> void:
		set_process(false)

	func _input(event: InputEvent) -> void:
		if scroll == null or not is_instance_valid(scroll) or not scroll.is_visible_in_tree():
			return
		if event is InputEventScreenTouch:
			if event.pressed:
				if _active_index == -1 and scroll.get_global_rect().has_point(event.position):
					_active_index = event.index
					_press_pos = event.position
					_last_y = event.position.y
					_last_time_usec = Time.get_ticks_usec()
					_dragging = false
					_velocity_y = 0.0
					set_process(false)
			elif event.index == _active_index:
				var was_dragging := _dragging
				_active_index = -1
				_dragging = false
				if was_dragging and absf(_velocity_y) > 40.0:
					set_process(true)
		elif event is InputEventScreenDrag and event.index == _active_index:
			if not _dragging:
				if absf(event.position.y - _press_pos.y) < deadzone:
					return
				_dragging = true
				_last_y = event.position.y
				_last_time_usec = Time.get_ticks_usec()
				# Cancel any pressed button under the finger once scrolling starts.
				var focus_owner := get_viewport().gui_get_focus_owner()
				if focus_owner is BaseButton:
					focus_owner.release_focus()
			var now_usec := Time.get_ticks_usec()
			var dt := maxf(0.004, float(now_usec - _last_time_usec) / 1000000.0)
			var event_y: float = event.position.y
			var dy: float = _last_y - event_y
			_last_y = event_y
			_last_time_usec = now_usec
			scroll.scroll_vertical = maxi(0, scroll.scroll_vertical + roundi(dy))
			var instant_v: float = dy / dt
			_velocity_y = lerpf(_velocity_y, instant_v, 0.5)
			get_viewport().set_input_as_handled()

	func _process(delta: float) -> void:
		if scroll == null or not is_instance_valid(scroll) or not scroll.is_visible_in_tree():
			_velocity_y = 0.0
			set_process(false)
			return
		var prev := scroll.scroll_vertical
		scroll.scroll_vertical = maxi(0, prev + roundi(_velocity_y * delta))
		if scroll.scroll_vertical == prev and absf(_velocity_y * delta) >= 1.0:
			# Hit top or bottom edge; stop coasting.
			_velocity_y = 0.0
			set_process(false)
			return
		# Smooth exponential decay matching native mobile fling feel.
		_velocity_y *= exp(-5.0 * delta)
		if absf(_velocity_y) < 15.0:
			_velocity_y = 0.0
			set_process(false)
