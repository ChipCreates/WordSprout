class_name BoardTile
extends Control

@onready var background: Panel = $Background
@onready var border: ColorRect = $Border
@onready var glyph: Label = $Glyph
@onready var overlay: ColorRect = $Overlay
@onready var found_mark: Label = $FoundMark
@onready var particles: GPUParticles2D = $FXAnchor/FoundParticles
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var cell := Vector2i.ZERO
var visual_set: TileVisualSet
var grid_size_hint := 0
var _base_scale := Vector2.ONE
var artwork: TextureRect
var _found_tint := Color.TRANSPARENT
var _powerup_tint := Color.TRANSPARENT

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
		add_child(artwork)
		move_child(artwork, 1)
		artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	artwork.texture = visual_set.letter_texture(glyph.text, cell_size / 96.0 * pixel_scale)
	artwork.visible = artwork.texture != null and not bool(GameState.data.get("high_contrast", false))
	background.visible = not artwork.visible
	glyph.visible = not artwork.visible

func _ready() -> void:
	found_mark.visible = false
	particles.emitting = false

func configure(letter: String, cell_position: Vector2i, next_visual_set: TileVisualSet, grid_size: int = 0) -> void:
	cell = cell_position
	visual_set = next_visual_set
	grid_size_hint = grid_size
	glyph.text = letter
	tooltip_text = "Letter %s. Not found." % letter
	_apply_visuals()
	_install_feedback_animations()

func set_visual_variant(next_visual_set: TileVisualSet) -> void:
	visual_set = next_visual_set
	_apply_visuals()
	_install_feedback_animations()

func set_selected(selected: bool) -> void:
	if visual_set == null:
		return
	var high_contrast := bool(GameState.data.get("high_contrast", false))
	overlay.color = (Color(1, 1, 1, 0.42) if high_contrast else visual_set.selected_color) if selected else (_found_tint if _found_tint.a > 0.0 else _powerup_tint)
	if selected:
		play_pressed()

func set_found(color: Color, word: String = "") -> void:
	_powerup_tint = Color.TRANSPARENT
	_found_tint = Color(1, 1, 1, 0.16) if bool(GameState.data.get("high_contrast", false)) else Color(color, 0.12)
	overlay.color = _found_tint
	found_mark.visible = bool(GameState.data.get("color_blind_safe", false)) or bool(GameState.data.get("high_contrast", false))
	found_mark.text = "◆" if bool(GameState.data.get("color_blind_safe", false)) else "✓"
	found_mark.modulate = Color.WHITE if bool(GameState.data.get("high_contrast", false)) else color.lightened(0.28)
	tooltip_text = "Found word tile%s." % ((" for %s" % word) if not word.is_empty() else "")
	play_found()

func play_hover() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	animation_player.play("hover")

func play_pressed() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	animation_player.play("press")

func play_found() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	animation_player.play("word_found")
	if bool(GameState.data.get("particles_enabled", true)):
		particles.restart()

func play_found_final() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	animation_player.play("word_found_final")

func _install_feedback_animations() -> void:
	var library := AnimationLibrary.new()
	library.add_animation("idle", _make_scale_animation(0.01, [[0.0, _base_scale]]))
	library.add_animation("hover", _make_scale_animation(0.16, [
		[0.0, _base_scale], [0.07, _base_scale * visual_set.hover_scale], [0.16, _base_scale]
	]))
	library.add_animation("press", _make_scale_animation(0.12, [
		[0.0, _base_scale], [0.04, _base_scale * 0.94], [0.12, _base_scale]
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
	animation.track_set_path(track, NodePath(".:scale"))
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
	_powerup_tint = Color(color, 0.42)
	overlay.color = _powerup_tint if _found_tint.a <= 0.0 else _found_tint
	if not bool(GameState.data.get("reduced_motion", false)) and animation_player.has_animation(animation):
		animation_player.play(animation)

func clear_powerup() -> void:
	_powerup_tint = Color.TRANSPARENT
	overlay.color = _found_tint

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
	glyph.add_theme_color_override("font_color", Color("#ffffff") if high_contrast else visual_set.glyph_color)
	glyph.add_theme_color_override("font_outline_color", visual_set.glyph_outline_color)
	glyph.add_theme_constant_override("outline_size", 0 if high_contrast else 2)
	glyph.add_theme_font_size_override("font_size", 28 if bool(GameState.data.get("large_text", false)) else 22)
	found_mark.add_theme_font_size_override("font_size", 20 if bool(GameState.data.get("large_text", false)) else 16)
	overlay.color = _found_tint
	modulate = Color.WHITE
	resize_cell(maxf(custom_minimum_size.x, 48.0))
