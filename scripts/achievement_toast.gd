extends Control

## Godot equivalent of the original WordSprout's AchievementBanner.tsx: a
## corner popover using the achievement's own badge art composited into the
## shared botanical-banner-frame-circle.png frame, falling back to the
## achievement's emoji icon for the 16 tiered achievements with no image.
signal finished

@onready var badge_texture: TextureRect = $Badge
@onready var badge_fallback: Label = $BadgeFallback
@onready var name_label: Label = $Copy/Name

var _finished := false

func present(event: Dictionary, duration: float = 6.0, _presentation: Dictionary = {}) -> void:
	_finished = false
	if bool(GameState.data.get("no_timers", false)):
		duration = 0.0
	var achievement: Dictionary = event.get("achievement", {})
	var image_name: String = str(achievement.get("image", ""))
	# Tiered achievements without their own art fall back to a shared rich
	# trophy badge instead of an emoji glyph.
	badge_texture.texture = load("res://assets/achievements/%s" % image_name) if image_name != "" else load("res://assets/achievements/badge-achievement.png")
	badge_texture.visible = true
	badge_fallback.visible = false
	name_label.text = str(achievement.get("name", "New discovery"))

	visible = true
	modulate = Color(1, 1, 1, 0)
	position.y = 28.0
	var base_y := position.y
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.22)
	if not bool(GameState.data.get("reduced_motion", false)):
		tween.parallel().tween_property(self, "position:y", base_y - 28.0, 0.22)
	tween.tween_interval(duration)
	tween.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.28)
	tween.tween_callback(_finish)

func _finish() -> void:
	if _finished:
		return
	_finished = true
	visible = false
	finished.emit()
