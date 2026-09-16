class_name ViewportScrollbar
extends VScrollBar

var _scroll_container: ScrollContainer

func configure(scroll_container: ScrollContainer) -> void:
	_scroll_container = scroll_container
	_scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_theme_stylebox_override("scroll", StorybookStyle.scrollbar_track())
	add_theme_stylebox_override("grabber", StorybookStyle.scrollbar_grabber())
	add_theme_stylebox_override("grabber_highlight", StorybookStyle.scrollbar_grabber_highlight())
	add_theme_stylebox_override("grabber_pressed", StorybookStyle.scrollbar_grabber_pressed())
	value_changed.connect(_on_edge_value_changed)
	var source := _scroll_container.get_v_scroll_bar()
	source.changed.connect(_sync)
	source.value_changed.connect(func(_v: float): _sync())
	_scroll_container.resized.connect(_sync)
	_sync()

func _sync() -> void:
	if not is_instance_valid(_scroll_container):
		return
	var parent_control := get_parent() as Control
	if parent_control == null:
		return
	var content_rect := _scroll_container.get_global_rect()
	position = Vector2(parent_control.size.x - 14.0, content_rect.position.y)
	size = Vector2(14.0, content_rect.size.y)
	var source := _scroll_container.get_v_scroll_bar()
	min_value = source.min_value
	max_value = source.max_value
	step = source.step
	page = source.page
	value = source.value

func _on_edge_value_changed(next_value: float) -> void:
	if is_instance_valid(_scroll_container):
		_scroll_container.scroll_vertical = int(next_value)
