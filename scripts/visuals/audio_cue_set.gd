class_name AudioCueSet
extends Resource

## Data-driven policy for semantic audio events. Clip lookup remains in the
## manifest; this resource owns presentation decisions around each clip.
@export var default_bus := "UI"
@export var default_volume_scale := 1.0
@export var default_pitch_min := 0.96
@export var default_pitch_max := 1.04
@export var cues: Dictionary = {}

func get_cue(event: String) -> Dictionary:
	var cue: Dictionary = cues.get(event, {})
	return {
		"bus": str(cue.get("bus", default_bus)),
		"volume_scale": float(cue.get("volume_scale", default_volume_scale)),
		"pitch_min": float(cue.get("pitch_min", default_pitch_min)),
		"pitch_max": float(cue.get("pitch_max", default_pitch_max)),
	}
