extends Node

## Semantic haptics boundary. Desktop remains a safe no-op; mobile can bind
## pulse_requested to platform-specific vibration without touching gameplay.
signal pulse_requested(style: String)

func pulse(style: String) -> void:
	pulse_requested.emit(style)
