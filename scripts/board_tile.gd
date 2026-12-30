class_name BoardTile
extends Control

@onready var visual_root: Control = $VisualRoot
@onready var background: Panel = $VisualRoot/Background
@onready var border: ColorRect = $VisualRoot/Border
@onready var glyph: Label = $VisualRoot/Glyph
@onready var overlay: ColorRect = $VisualRoot/Overlay
@onready var found_glow: Panel = $VisualRoot/FoundGlow
@onready var found_mark: Label = $VisualRoot/FoundMark
@onready var particles: GPUParticles2D = $VisualRoot/FXAnchor/FoundParticles
@onready var animation_player: AnimationPlayer = $AnimationPlayer

const FOUND_PRIORITY := {"": 0, "bonus": 1, "target": 2}
const FOUND_BOARD_COLOR := Color("67ec7c")

@export_range(0.25, 4.0, 0.05) var physics_mass := 1.0
@export_range(0.0, 2400.0, 10.0) var gravity := 520.0
@export_range(10.0, 500.0, 5.0) var spring_strength := 165.0
@export_range(1.0, 50.0, 0.5) var linear_damping := 18.0
@export_range(1.0, 100.0, 1.0) var angular_spring := 34.0
@export_range(1.0, 30.0, 0.5) var angular_damping := 10.0

var cell := Vector2i.ZERO
var visual_set: TileVisualSet
var grid_size_hint := 0
var _base_scale := Vector2.ONE
var artwork: TextureRect
var _found_tint := Color.TRANSPARENT
var _found_color := FOUND_BOARD_COLOR
var _powerup_tint := Color.TRANSPARENT
var _found_kind := ""
var _selected := false
var _hovered := false
var _physics_offset := Vector2.ZERO
var _linear_velocity := Vector2.ZERO
var _angular_velocity := 0.0
var _physics_active := false
var _scale_tween: Tween
var _offset_tween: Tween
var _rotation_tween: Tween
var _artwork_pixel_scale := 1.0
var _selection_offset := Vector2.ZERO
var _selection_rotation := 0.0
var _physics_rotation := 0.0

func _get_rest_offset() -> Vector2:
	return Vector2(0.0, gravity / spring_strength)

func set_selection_offset(target_offset: Vector2, animate: bool = true) -> void:
	if _selection_offset == target_offset:
		return
	if _offset_tween and _offset_tween.is_valid():
		_offset_tween.kill()
	if not animate or bool(GameState.data.get("reduced_motion", false)):
		_selection_offset = target_offset
		visual_root.position = (_physics_offset if _physics_active else _get_rest_offset()) + _selection_offset
		return
	_offset_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_offset_tween.tween_method(_apply_selection_offset_step, _selection_offset, target_offset, 0.10)

func _apply_selection_offset_step(offset: Vector2) -> void:
	_selection_offset = offset
	visual_root.position = (_physics_offset if _physics_active else _get_rest_offset()) + _selection_offset

func set_selection_rotation(target_rotation: float, animate: bool = true) -> void:
	if is_equal_approx(_selection_rotation, target_rotation):
		return
	if _rotation_tween and _rotation_tween.is_valid():
		_rotation_tween.kill()
	if not animate or bool(GameState.data.get("reduced_motion", false)):
		_apply_selection_rotation_step(target_rotation)
		return
	_rotation_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_rotation_tween.tween_method(_apply_selection_rotation_step, _selection_rotation, target_rotation, 0.14)

func _apply_selection_rotation_step(rotation: float) -> void:
	_selection_rotation = rotation
	visual_root.rotation = _physics_rotation + _selection_rotation

## Matches GameCanvas.tsx's letterScaleForGrid -- sparser boards get larger
## glyphs relative to their cell than dense ones.
static func _letter_scale_for_grid(grid_size: int) -> float:
	if grid_size <= 4:
		return 0.56
	if grid_size <= 5:
		return 0.62
	if grid_size <= 6:
		return 0.68
	return 0.72

func resize_cell(cell_size: float, pixel_scale: float = 1.0, grid_size: int = 0) -> void:
	custom_minimum_size = Vector2.ONE * cell_size
	pivot_offset = custom_minimum_size * 0.5
	visual_root.pivot_offset = custom_minimum_size * 0.5
	visual_root.scale = _base_scale if not _selected else Vector2.ONE * 1.5
	_artwork_pixel_scale = cell_size / 96.0 * pixel_scale
	if grid_size > 0:
		grid_size_hint = grid_size
	var letter_scale := _letter_scale_for_grid(grid_size_hint) if grid_size_hint > 0 else 0.6
	if bool(GameState.data.get("large_text", false)):
		letter_scale = minf(0.82, letter_scale * 1.18)
	glyph.add_theme_font_override("font", AppFonts.grid(700))
	glyph.add_theme_font_size_override("font_size", int(cell_size * letter_scale))
	if artwork == null:
		artwork = TextureRect.new()
		artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
		artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		visual_root.add_child(artwork)
		# FoundGlow is the first sibling, so the atlas draws over its expanded
		# plate while transient interaction feedback remains above the artwork.
		visual_root.move_child(artwork, 3)
		artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_refresh_artwork_texture()

var _selection_kind := ""

func _refresh_artwork_texture() -> void:
	if artwork == null or visual_set == null:
		return
	var tile_state := "normal"
	if _selected and not _selection_kind.is_empty():
		tile_state = _selection_kind
	elif _found_kind in ["target", "bonus"]:
		tile_state = _found_kind
	artwork.material = null
	artwork.texture = visual_set.letter_texture(glyph.text, _artwork_pixel_scale, tile_state)
	artwork.visible = artwork.texture != null and not bool(GameState.data.get("high_contrast", false))
	background.visible = not artwork.visible
	glyph.visible = not artwork.visible

func _ready() -> void:
	found_mark.visible = false
	found_glow.visible = false
	particles.emitting = false
	visual_root.scale = _base_scale
	visual_root.position = _get_rest_offset()
	visual_root.rotation = 0.0
	set_process(false)

func configure(letter: String, cell_position: Vector2i, next_visual_set: TileVisualSet, grid_size: int = 0) -> void:
	cell = cell_position
	visual_set = next_visual_set
	grid_size_hint = grid_size
	glyph.text = letter
	physics_mass = 0.85 + float((cell_position.x * 7 + cell_position.y * 11 + letter.unicode_at(0)) % 7) * 0.045
	tooltip_text = "Letter %s. Not found." % letter
	_apply_visuals()
	_install_feedback_animations()
	if not bool(GameState.data.get("reduced_motion", false)):
		_physics_offset = Vector2(0.0, -18.0 - float((cell_position.x + cell_position.y) % 4) * 3.0)
		_linear_velocity = Vector2(0.0, 8.0)
		_physics_active = true
		set_process(true)

func set_visual_variant(next_visual_set: TileVisualSet) -> void:
	visual_set = next_visual_set
	_apply_visuals()
	_install_feedback_animations()

func set_selected(selected: bool, selection_kind: String = "") -> void:
	if visual_set == null:
		return
	if _selected == selected and _selection_kind == selection_kind:
		return
	_selected = selected
	_selection_kind = selection_kind if selected else ""
	if selected:
		# Elevates above unselected tiles (z_index 0) and expands meaningfully to 1.5x
		z_as_relative = false
		z_index = 20
		_tween_visual_scale(Vector2.ONE * 1.5)
		_refresh_artwork_texture()
	else:
		z_as_relative = true
		z_index = 0
		set_selection_offset(Vector2.ZERO, true)
		_refresh_artwork_texture()
		if _hovered:
			border.color = Color(visual_set.border_color.lightened(0.35), 0.78)
			_tween_visual_scale(_base_scale * visual_set.hover_scale)
		else:
			border.color = Color(1, 1, 1, 0)
			_tween_visual_scale(_base_scale)

func _found_glow_style() -> StyleBoxFlat:
	var glow_color := _found_color
	var glow_style := StyleBoxFlat.new()
	# The opaque plate is hidden by the tile center, leaving a crisp perimeter
	# in the four-pixel expansion plus a softer bloom outside it.
	glow_style.bg_color = Color(glow_color.darkened(0.12), 0.98)
	glow_style.border_color = glow_color.lightened(0.16)
	glow_style.set_border_width_all(2)
	glow_style.set_corner_radius_all(9)
	glow_style.shadow_color = Color(glow_color, 0.88)
	glow_style.shadow_size = 10
	return glow_style

func _reset_glyph_color() -> void:
	var high_contrast := bool(GameState.data.get("high_contrast", false))
	glyph.add_theme_color_override("font_color", Color("#ffffff") if high_contrast else visual_set.glyph_color)

func set_hovered(hovered: bool) -> void:
	if _hovered == hovered or visual_set == null:
		return
	_hovered = hovered
	if _selected:
		return
	border.color = Color(visual_set.border_color.lightened(0.35), 0.78) if hovered else Color(1, 1, 1, 0)
	if bool(GameState.data.get("reduced_motion", false)):
		return
	_tween_visual_scale(_base_scale * visual_set.hover_scale if hovered else _base_scale)
	if hovered:
		apply_physics_impulse(Vector2(0.0, -22.0), randf_range(-0.18, 0.18))

func set_found(color: Color, word: String = "", found_kind: String = "target") -> void:
	if int(FOUND_PRIORITY.get(found_kind, 0)) < int(FOUND_PRIORITY.get(_found_kind, 0)):
		# A bonus word may cross an already-found target. Keep the higher-value
		# green face, but still let the discovery animation play on the tile.
		if found_kind == "bonus":
			play_found()
		return
	_found_kind = found_kind
	_found_color = color if found_kind == "bonus" else FOUND_BOARD_COLOR
	_powerup_tint = Color.TRANSPARENT
	# Preserve distinct discovery colors: green for target words, gold/yellow
	# for bonus words.
	_found_tint = Color.TRANSPARENT
	overlay.color = Color.TRANSPARENT
	glyph.add_theme_color_override("font_color", _found_color)
	_refresh_artwork_texture()
	found_glow.add_theme_stylebox_override("panel", _found_glow_style())
	found_glow.visible = true
	found_mark.visible = bool(GameState.data.get("color_blind_safe", false)) or bool(GameState.data.get("high_contrast", false))
	found_mark.text = "◆" if bool(GameState.data.get("color_blind_safe", false)) else "•"
	found_mark.modulate = _found_color.lightened(0.28)
	tooltip_text = "Found word tile%s." % ((" for %s" % word) if not word.is_empty() else "")
	play_found()

func play_hover() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	animation_player.play("hover")

func play_found() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	_cancel_scale_tween()
	animation_player.play("word_found")
	apply_physics_impulse(Vector2(randf_range(-16.0, 16.0), -175.0), randf_range(-1.4, 1.4))
	if bool(GameState.data.get("particles_enabled", true)):
		particles.restart()

func play_found_final() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	_cancel_scale_tween()
	animation_player.play("word_found_final")
	apply_physics_impulse(Vector2(0.0, -235.0), randf_range(-2.0, 2.0))

func play_invalid(direction: float = 1.0) -> void:
	apply_physics_impulse(Vector2(72.0 * direction, -38.0), 2.8 * direction)

func play_duplicate() -> void:
	apply_physics_impulse(Vector2(0.0, 80.0), randf_range(-0.65, 0.65))

func apply_physics_impulse(impulse: Vector2, torque_impulse: float = 0.0) -> void:
	if bool(GameState.data.get("reduced_motion", false)):
		return
	_linear_velocity += impulse / physics_mass
	_angular_velocity += torque_impulse / physics_mass
	_physics_active = true
	set_process(true)

func _process(delta: float) -> void:
	if not _physics_active:
		return
	var safe_delta := minf(delta, 1.0 / 30.0)
	var rest_offset := Vector2(0.0, gravity / spring_strength)
	var acceleration := -(_physics_offset - rest_offset) * spring_strength
	acceleration /= physics_mass
	acceleration -= _linear_velocity * linear_damping
	_linear_velocity += acceleration * safe_delta
	_physics_offset += _linear_velocity * safe_delta
	var angular_acceleration := (-_physics_rotation * angular_spring / physics_mass) - _angular_velocity * angular_damping
	_angular_velocity += angular_acceleration * safe_delta
	_physics_rotation += _angular_velocity * safe_delta
	visual_root.rotation = _physics_rotation + _selection_rotation
	visual_root.position = _physics_offset + _selection_offset
	if (_physics_offset - rest_offset).length_squared() < 0.02 and _linear_velocity.length_squared() < 0.1 and absf(_physics_rotation) < 0.002 and absf(_angular_velocity) < 0.01:
		_physics_offset = rest_offset
		_linear_velocity = Vector2.ZERO
		_angular_velocity = 0.0
		_physics_rotation = 0.0
		visual_root.position = rest_offset + _selection_offset
		visual_root.rotation = _selection_rotation
		_physics_active = false
		set_process(false)

func _tween_visual_scale(target: Vector2) -> void:
	_cancel_scale_tween()
	_scale_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(visual_root, "scale", target, 0.12)

func _cancel_scale_tween() -> void:
	if _scale_tween and _scale_tween.is_valid():
		_scale_tween.kill()
	_scale_tween = null

func _install_feedback_animations() -> void:
	var library := AnimationLibrary.new()
	library.add_animation("idle", _make_scale_animation(0.01, [[0.0, _base_scale]]))
	library.add_animation("hover", _make_scale_animation(0.16, [
		[0.0, _base_scale], [0.07, _base_scale * visual_set.hover_scale], [0.16, _base_scale]
	]))
	library.add_animation("word_found", _make_scale_animation(0.28, [
		[0.0, _base_scale], [0.10, _base_scale * visual_set.found_scale], [0.28, _base_scale]
	]))
	library.add_animation("word_found_final", _make_scale_animation(0.36, [
		[0.0, _base_scale], [0.12, _base_scale * (visual_set.found_scale + 0.04)], [0.36, _base_scale]
	]))
	var hint := _make_modulate_animation(0.48, [
		[0.0, Color.WHITE], [0.12, Color(1.0, 0.92, 0.45, 1.0)],
		[0.24, Color.WHITE], [0.36, Color(1.0, 0.92, 0.45, 1.0)], [0.48, Color.WHITE]
	])
	hint.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("hint", hint)
	library.add_animation("locked", _make_modulate_animation(0.18, [
		[0.0, Color.WHITE], [0.09, Color(0.62, 0.66, 0.64, 1.0)], [0.18, Color.WHITE]
	]))
	library.add_animation("transform", _make_scale_animation(0.42, [
		[0.0, _base_scale], [0.16, _base_scale * 0.86], [0.30, _base_scale * 1.12], [0.42, _base_scale]
	]))
	animation_player.add_animation_library("", library)

func _make_scale_animation(duration: float, keys: Array) -> Animation:
	var animation := Animation.new()
	animation.length = duration
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("VisualRoot:scale"))
	for key in keys:
		animation.track_insert_key(track, float(key[0]), key[1])
	return animation

func _make_modulate_animation(duration: float, keys: Array) -> Animation:
	var animation := Animation.new()
	animation.length = duration
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath(".:modulate"))
	for key in keys:
		animation.track_insert_key(track, float(key[0]), key[1])
	return animation

func play_hint() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	animation_player.play("hint")

func show_powerup(color: Color, animation: String = "hint") -> void:
	_powerup_tint = Color(color, 0.62)
	overlay.color = _powerup_tint if _found_tint.a <= 0.0 else _found_tint
	if not bool(GameState.data.get("reduced_motion", false)) and animation_player.has_animation(animation):
		animation_player.play(animation)

func clear_powerup() -> void:
	_powerup_tint = Color.TRANSPARENT
	overlay.color = _found_tint
	if animation_player.current_animation == "hint":
		animation_player.stop()
		modulate = Color.WHITE

func play_locked() -> void:
	if bool(GameState.data.get("reduced_motion", false)):
		return
	animation_player.play("locked")

func play_transform() -> void:
	if bool(GameState.data.get("reduced_motion", false)):
		return
	animation_player.play("transform")

func _apply_visuals() -> void:
	if visual_set == null:
		return
	var high_contrast := bool(GameState.data.get("high_contrast", false))
	var tile_style := StyleBoxFlat.new()
	tile_style.bg_color = Color("#101418") if high_contrast else visual_set.normal_color
	tile_style.set_border_width_all(2 if high_contrast else visual_set.border_width)
	tile_style.border_color = Color("#ffffff") if high_contrast else visual_set.border_color
	tile_style.set_corner_radius_all(visual_set.corner_radius)
	tile_style.shadow_color = Color(0, 0, 0, 0.3)
	tile_style.shadow_size = 4
	background.add_theme_stylebox_override("panel", tile_style)
	border.color = Color(1, 1, 1, 0)
	_reset_glyph_color()
	glyph.add_theme_color_override("font_outline_color", visual_set.glyph_outline_color)
	glyph.add_theme_constant_override("outline_size", 0 if high_contrast else 2)
	glyph.add_theme_font_size_override("font_size", 28 if bool(GameState.data.get("large_text", false)) else 22)
	found_mark.add_theme_font_size_override("font_size", 20 if bool(GameState.data.get("large_text", false)) else 16)
	overlay.color = _found_tint
	modulate = Color.WHITE
	resize_cell(maxf(custom_minimum_size.x, 48.0))
	if not _found_kind.is_empty():
		glyph.add_theme_color_override("font_color", FOUND_BOARD_COLOR)
