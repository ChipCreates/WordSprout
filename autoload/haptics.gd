extends Node

## Semantic haptics boundary. Desktop remains a safe no-op; mobile can bind
## pulse_requested to platform-specific vibration without touching gameplay.
signal pulse_requested(style: String)

func pulse(style: String) -> void:
	pulse_requested.emit(style)
	if not OS.has_feature("mobile"):
		return
	var duration_ms := 24
	var amplitude := 0.35
	match style:
		"word_found":
			duration_ms = 18
			amplitude = 0.25
		"bonus_word":
			duration_ms = 28
			amplitude = 0.5
		"powerup_used":
			duration_ms = 32
			amplitude = 0.45
		"level_complete":
			duration_ms = 52
			amplitude = 0.7
		"promotion", "region_transition", "achievement":
			duration_ms = 64
			amplitude = 0.8
	Input.vibrate_handheld(duration_ms, amplitude)
