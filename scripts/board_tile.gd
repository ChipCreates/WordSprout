class_name BoardTile
extends Control

@onready var background: ColorRect = $Background
@onready var border: ColorRect = $Border
@onready var glyph: Label = $Glyph
@onready var overlay: ColorRect = $Overlay
@onready var found_mark: Label = $FoundMark
@onready var particles: GPUParticles2D = $FXAnchor/FoundParticles

var cell := Vector2i.ZERO
var visual_set: TileVisualSet
var _base_scale := Vector2.ONE

func _ready() -> void:
	found_mark.visible = false
	particles.emitting = false

func configure(letter: String, cell_position: Vector2i, next_visual_set: TileVisualSet) -> void:
	cell = cell_position
	visual_set = next_visual_set
	glyph.text = letter
	_apply_visuals()

func set_visual_variant(next_visual_set: TileVisualSet) -> void:
	visual_set = next_visual_set
	_apply_visuals()

func set_selected(selected: bool) -> void:
	if visual_set == null:
		return
	overlay.color = visual_set.selected_color if selected else Color(1, 1, 1, 0)
	if selected:
		play_pressed()

func set_found(color: Color) -> void:
	overlay.color = Color(color, 0.48)
	found_mark.visible = true
	found_mark.modulate = color.lightened(0.28)
	play_found()

func play_hover() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", _base_scale * visual_set.hover_scale, 0.08)
	tween.tween_property(self, "scale", _base_scale, 0.10)

func play_pressed() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", _base_scale * 0.94, 0.04)
	tween.tween_property(self, "scale", _base_scale, 0.08)

func play_found() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", _base_scale * visual_set.found_scale, 0.10)
	tween.tween_property(self, "scale", _base_scale, 0.18)
	if bool(GameState.data.get("particles_enabled", true)):
		particles.restart()

func play_hint() -> void:
	if visual_set == null or GameState.data.get("reduced_motion", false):
		return
	var tween := create_tween().set_loops(2)
	tween.tween_property(self, "modulate", Color(1.0, 0.92, 0.45, 1.0), 0.12)
	tween.tween_property(self, "modulate", Color.WHITE, 0.12)

func _apply_visuals() -> void:
	if visual_set == null:
		return
	background.color = visual_set.normal_color
	border.color = visual_set.border_color
	glyph.add_theme_color_override("font_color", visual_set.glyph_color)
	overlay.color = Color(1, 1, 1, 0)
	modulate = Color.WHITE
