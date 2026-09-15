class_name AudioManifest
extends RefCounted

## Ported from the original WordSprout's src/audioManifest.ts: maps abstract
## game events to a filename stem, so call sites never hardcode filenames.
## Haptics are skipped -- no direct desktop-Godot equivalent, and the
## original itself only fires them through navigator.vibrate (mobile web).

const MANIFEST := {
	"tap": "interaction_tap", "navigation": "interaction_navigation",
	"purchase": "interaction_purchase", "invalid": "interaction_invalid",
	"selection-start": "puzzle_selection-start", "target-found": "puzzle_target-found",
	"bonus-found": "puzzle_bonus-found", "duplicate": "puzzle_duplicate",
	"hint-used": "puzzle_hint-used", "powerup-used": "puzzle_hint-used", "shuffle": "puzzle_shuffle",
	"level-complete": "progress_level-complete", "achievement-unlocked": "progress_achievement-unlocked",
	"rank-up": "progress_rank-up", "region-complete": "progress_region-complete",
	"watering": "garden_watering", "fertilizing": "garden_fertilizing",
	"growth-stage": "garden_growth-stage", "bloom": "garden_bloom",
	"remedy-applied": "garden_remedy-applied",
}

const SOUND_EFFECTS_DIR := "res://assets/sounds/sound-effects/"

## Resolves an event name to its .ogg path, or "" if the event is unknown.
static func get_sfx_path(event: String) -> String:
	if not MANIFEST.has(event):
		return ""
	return "%ssfx_%s.ogg" % [SOUND_EFFECTS_DIR, MANIFEST[event]]
