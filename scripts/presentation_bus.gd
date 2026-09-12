extends Node

## Presentation-only event channel. Domain code publishes facts here; scenes
## subscribe and decide how those facts should look, sound, and animate.

signal event_emitted(event_name: String, payload: Dictionary)

func emit_event(event_name: String, payload: Dictionary = {}) -> void:
	event_emitted.emit(event_name, payload)

