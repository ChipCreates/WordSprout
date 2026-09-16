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
var _scrim: ColorRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim = ColorRect.new()
	_scrim.name = "RewardScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.color = Color(0.02, 0.04, 0.03, 0.42)
	_scrim.visible = false
	_scrim.z_index = -1
	add_child(_scrim)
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
	var presentation := RewardIntensity.get_event_presentation(event)
	var card: Control = _scene_for_event(kind).instantiate()
	if kind == "achievement":
		$CornerAnchor.add_child(card)
	else:
		$Center.add_child(card)
	var audio_enabled: bool = str(presentation.get("audio_cue", "none")) != "none"
	match kind:
		"level-complete":
			if audio_enabled:
				AudioManager.play_event("level-complete")
				AudioManager.play_signature("level-complete")
		"rank-promotion":
			if audio_enabled:
				AudioManager.play_event("rank-up")
			Haptics.pulse("promotion")
		"region-transition":
			if str(event.get("transition", "")) == "completion":
				if audio_enabled:
					AudioManager.play_event("region-complete")
					AudioManager.play_signature("region-complete")
				Haptics.pulse("region_transition")
		"achievement":
			if audio_enabled:
				AudioManager.play_event("achievement-unlocked")
			Haptics.pulse("achievement")
		"rare-word":
			if audio_enabled:
				AudioManager.play_event("bonus-found")
		"reward-summary":
			if audio_enabled and int(event.get("bonus_words", 0)) > 0:
				AudioManager.play_event("bonus-found")
	_set_scrim(bool(presentation["scrim"].get("mobile" if OS.has_feature("mobile") else "desktop", false)))
	card.present(event, RewardIntensity.duration_seconds(event), presentation)
	await card.finished
	_set_scrim(false)
	LevelFlow.dismiss_presentation_event(event)
	card.queue_free()

func _set_scrim(visible_state: bool) -> void:
	if _scrim != null:
		_scrim.visible = visible_state and not bool(GameState.data.get("reduced_motion", false))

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
		"xp-award":
			return REWARD_SUMMARY_SCENE
		"reward-summary":
			return REWARD_SUMMARY_SCENE
	# PresentationQueue.KIND_ORDER is the single source of truth for valid
	# presentation event kinds; fail loudly instead of silently falling back
	# to the level-complete card for a typo'd/unregistered kind.
	assert(not PresentationQueue.KIND_ORDER.has(kind), "PresentationLayer._scene_for_event: \"%s\" is a registered kind with no scene mapped here" % kind)
	return LEVEL_COMPLETE_SCENE
