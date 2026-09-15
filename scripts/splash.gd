extends Control

## Themed boot splash, ported from the original WordSprout's AssetSplash.tsx:
## dark garden gradient, logo, "Preparing the garden..." tagline, and a
## filling progress bar, shown for a minimum duration before handing off to
## the main shell.
##
## The original blends a minimum-duration timer with real asset-fetch
## progress because the browser loads images over HTTP. In Godot, load() on
## packed assets is effectively instant, so that blend doesn't map
## meaningfully here -- this is a pure timed fill instead.

const MIN_DURATION_SEC := 3.4
const HOLD_DURATION_SEC := 0.4
const NEXT_SCENE := "res://scenes/main_shell.tscn"

@onready var logo: TextureRect = $Logo
@onready var progress_track: ProgressBar = $ProgressTrack
@onready var percent_label: Label = $PercentLabel

func _ready() -> void:
	_layout_logo()
	get_viewport().size_changed.connect(_layout_logo)

	var tween := create_tween()
	tween.tween_method(_set_progress, 0.0, 100.0, MIN_DURATION_SEC)
	tween.tween_interval(HOLD_DURATION_SEC)
	tween.tween_callback(_finish)

func _set_progress(value: float) -> void:
	progress_track.value = value
	percent_label.text = "%d%%" % int(round(value))

func _layout_logo() -> void:
	var viewport_width := get_viewport_rect().size.x
	var target_width := minf(680.0, viewport_width * 0.86)
	var texture_size := logo.texture.get_size() if logo.texture else Vector2(680, 260)
	var scale_factor := target_width / maxf(texture_size.x, 1.0)
	logo.custom_minimum_size = Vector2(target_width, minf(260.0, texture_size.y * scale_factor))

func _finish() -> void:
	get_tree().change_scene_to_file(NEXT_SCENE)
