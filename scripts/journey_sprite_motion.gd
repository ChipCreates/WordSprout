@tool
class_name JourneySpriteMotion
extends Node

## Saved, editable motion rig attached to a parallax Sprite2D.
@export_enum("Foliage", "Hanging vine", "Cloud drift", "Lantern swing", "Glow", "Crystal") var motion_kind := 0
@export var sway_world := 4.0
@export var swing_degrees := 2.2
@export var drift_world := 28.0
@export_range(0.0, 1.0) var phase := 0.0:
	set(value):
		phase = value
		_apply_phase()

var _running := true

func _ready() -> void:
	_apply_phase()

func set_running(running: bool) -> void:
	if running == _running:
		return
	_running = running
	var player := $AnimationPlayer as AnimationPlayer
	if running:
		player.play(JourneyEditorPreviewHelper.CYCLE_ANIMATION_NAME)
	else:
		player.pause()
		phase = 0.0

func _apply_phase() -> void:
	var sprite := get_parent() as Sprite2D
	if sprite == null or sprite.material == null:
		return
	var material := sprite.material as ShaderMaterial
	material.set_shader_parameter("animation_phase", phase * TAU)
	var width := maxf(1.0, float(sprite.texture.get_width()) * absf(sprite.scale.x)) if sprite.texture else 1.0
	material.set_shader_parameter("sway_uv", sway_world / width)
	material.set_shader_parameter("drift_uv", drift_world / width)
	if motion_kind == 3:
		sprite.rotation = sin(phase * TAU) * deg_to_rad(swing_degrees)
