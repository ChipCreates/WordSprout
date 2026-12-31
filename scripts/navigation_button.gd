extends Button

## Preserve native keyboard, toggle and disabled behavior while drawing the
## illustrated atlas states separately from the shared rectangular UI theme.
const CENTERS := [123, 315, 501, 691, 881, 1072, 1267, 1458, 1650]
const ROWS := [144, 337, 538, 739]
var column := 0
var caption := ""
var art: TextureRect
var caption_label: Label
var _sheet: Texture2D
var _tier := 0
var _row := -1
var _depressed := false
var _badge: Label

func _ready() -> void:
	custom_minimum_size = Vector2(88, 88)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 0)
	add_child(stack)
	art = TextureRect.new()
	art.custom_minimum_size = Vector2(64, 64)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(art)
	var label := Label.new()
	caption_label = label
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(label)
	_badge = Label.new()
	_badge.text = ""
	_badge.visible = false
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.add_theme_color_override("font_color", Color("f1ca5e"))
	_badge.add_theme_font_size_override("font_size", 11)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_badge)
	tooltip_text = "Open %s." % caption
	button_down.connect(func(): _depressed = true; _refresh_art())
	button_up.connect(func(): _depressed = false; _refresh_art())
	toggled.connect(func(_toggled_on: bool): _refresh_art())
	pressed.connect(_refresh_art)
	get_viewport().size_changed.connect(_refresh_art)
	_refresh_art()

func set_mobile_layout(mobile: bool, cell_width: float) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(minf(cell_width, 52.0), 62) if mobile else Vector2(88, 88)
	var icon_dim := 36.0 if mobile and cell_width < 60.0 else (40.0 if mobile else 64.0)
	art.custom_minimum_size = Vector2(icon_dim, icon_dim)
	caption_label.add_theme_font_size_override("font_size", 11 if mobile else 13)

func set_notification_badge(count: int) -> void:
	if _badge == null:
		return
	_badge.visible = count > 0
	_badge.text = "●  New Field Note" if count > 0 else ""

## Called externally after something outside this button (e.g. the shell's
## tab-unlock gating) mutates `disabled` directly, since Godot does not emit
## a signal for that property change on its own.
func refresh_art() -> void:
	_refresh_art()

func _refresh_art() -> void:
	if art == null:
		return
	var pixel_scale := get_viewport().get_stretch_transform().get_scale().abs().max_axis_index()
	var stretch := get_viewport().get_stretch_transform().get_scale().abs()
	var scale_value: float = maxf(stretch[pixel_scale], get_viewport_rect().size.y / 768.0)
	var path := JourneyArtResolution.select_path("res://assets/navigation/buttons.png", scale_value)
	var tier := 3 if path.contains("-3x") else (2 if path.contains("-2x") else 1)
	var row := 3 if disabled else (1 if _depressed else (2 if button_pressed else 0))
	if tier == _tier and row == _row:
		return
	if tier != _tier:
		_sheet = load(path)
		_tier = tier
	_row = row
	var atlas := AtlasTexture.new()
	atlas.atlas = _sheet
	atlas.region = Rect2((CENTERS[column] - 96) * tier, (ROWS[row] - 96) * tier, 192 * tier, 192 * tier)
	atlas.filter_clip = true
	art.texture = atlas
