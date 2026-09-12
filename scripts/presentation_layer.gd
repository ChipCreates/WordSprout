extends Control

@onready var card: PanelContainer = $Center/Card
@onready var title_label: Label = $Center/Card/Margin/Body/Title
@onready var detail_label: Label = $Center/Card/Margin/Body/Detail

var _dismiss_tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	PresentationBus.event_emitted.connect(_on_presentation_event)

func _on_presentation_event(event_name: String, payload: Dictionary) -> void:
	match event_name:
		"puzzle_completed":
			_show_completion(payload)
		"achievement_unlocked":
			_show_achievement(payload)

func _show_completion(payload: Dictionary) -> void:
	var level := int(payload.get("level", 0))
	var seeds := int(payload.get("seeds_earned", 0))
	title_label.text = "Level %d complete" % level
	detail_label.text = "+%d Seeds" % seeds
	_show_card(2.8)

func _show_achievement(payload: Dictionary) -> void:
	var achievement: Dictionary = payload.get("achievement", {})
	title_label.text = "Achievement unlocked"
	detail_label.text = str(achievement.get("name", "New discovery"))
	_show_card(3.2)

func _show_card(seconds: float) -> void:
	if _dismiss_tween and _dismiss_tween.is_valid():
		_dismiss_tween.kill()
	card.visible = true
	card.modulate = Color(1, 1, 1, 0)
	_dismiss_tween = create_tween()
	_dismiss_tween.tween_property(card, "modulate", Color.WHITE, 0.18)
	_dismiss_tween.tween_interval(seconds)
	_dismiss_tween.tween_property(card, "modulate", Color(1, 1, 1, 0), 0.24)
	_dismiss_tween.tween_callback(card.hide)

