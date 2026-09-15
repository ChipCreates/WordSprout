extends Control

## Presentation coordinator: turns domain events into one deterministic,
## readable sequence without changing reward or queue semantics.
const LEVEL_COMPLETE_SCENE := preload("res://scenes/presentation/level_complete_celebration.tscn")
const PROMOTION_SCENE := preload("res://scenes/presentation/botanist_promotion.tscn")
const REGION_SCENE := preload("res://scenes/presentation/region_transition_celebration.tscn")
const RARE_WORD_SCENE := preload("res://scenes/presentation/rare_word_celebration.tscn")
const REWARD_SUMMARY_SCENE := preload("res://scenes/presentation/reward_summary.tscn")
const ACHIEVEMENT_TOAST_SCENE := preload("res://scenes/presentation/achievement_toast.tscn")

var _pending_achievements: Array = []
var _pending_rare_words: Array = []
var _sequence_active := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	PresentationBus.event_emitted.connect(_on_presentation_event)

func _on_presentation_event(event_name: String, payload: Dictionary) -> void:
	match event_name:
		"presentation_sequence":
			var events: Array = payload.get("events", []).duplicate(true)
			for achievement in _pending_achievements:
				events.append(achievement)
			_pending_achievements.clear()
			events.append_array(_pending_rare_words)
			_pending_rare_words.clear()
			_run_sequence(PresentationQueue.build_presentation_queue(events))
		"puzzle_completed":
			# Compatibility for older callers that still emit the original event.
			_run_sequence([{
				"kind": "level-complete",
				"level": payload.get("level", 0),
				"seeds_earned": payload.get("seeds_earned", 0),
			}])
		"achievement_unlocked":
			_pending_achievements.append({"kind": "achievement", "achievement": payload.get("achievement", {})})
		"rare_word_discovered":
			_pending_rare_words.append({"kind": "rare-word", "word": payload.get("word", "")})

func _run_sequence(events: Array) -> void:
	if _sequence_active:
		return
	_sequence_active = true
	for event in events:
		await _present_event(event)
	_sequence_active = false
	PresentationBus.emit_event("presentation_sequence_finished")
	if not _pending_achievements.is_empty():
		var remaining := _pending_achievements.duplicate(true)
		_pending_achievements.clear()
		_run_sequence(PresentationQueue.build_presentation_queue(remaining))

func _present_event(event: Dictionary) -> void:
	var kind := str(event.get("kind", ""))
	var card: Control = _scene_for_event(kind).instantiate()
	if kind == "achievement":
		$CornerAnchor.add_child(card)
	else:
		$Center.add_child(card)
	match kind:
		"level-complete":
			AudioManager.play_event("level-complete")
			AudioManager.play_signature("level-complete")
		"rank-promotion":
			AudioManager.play_event("rank-up")
			Haptics.pulse("promotion")
		"region-transition":
			if str(event.get("transition", "")) == "completion":
				AudioManager.play_event("region-complete")
				AudioManager.play_signature("region-complete")
				Haptics.pulse("region_transition")
		"achievement":
			AudioManager.play_event("achievement-unlocked")
			Haptics.pulse("achievement")
		"rare-word":
			AudioManager.play_event("bonus-found")
		"reward-summary":
			if int(event.get("bonus_words", 0)) > 0:
				AudioManager.play_event("bonus-found")
	var duration := 2.4
	if kind == "level-complete":
		duration = 2.8
	elif kind == "achievement":
		duration = 6.0
	card.present(event, duration)
	await card.finished
	LevelFlow.dismiss_presentation_event(event)
	card.queue_free()

func _scene_for_event(kind: String) -> PackedScene:
	match kind:
		"level-complete":
			return LEVEL_COMPLETE_SCENE
		"rank-promotion":
			return PROMOTION_SCENE
		"milestone", "region-transition":
			return REGION_SCENE
		"achievement":
			return ACHIEVEMENT_TOAST_SCENE
		"rare-word":
			return RARE_WORD_SCENE
		"reward-summary":
			return REWARD_SUMMARY_SCENE
	return LEVEL_COMPLETE_SCENE
