extends Node

## Single source of truth for the player's save data, modeled on the
## original WordSprout's src/persistence.ts SaveData shape -- but a fresh,
## native Godot schema: no version-migration chain or legacy-key folding
## from the old app (confirmed with the user: no save import from the
## original game), no Tauri/localStorage dual-write. Just one JSON blob at
## user://save.json via FileAccess, which is Godot's own per-user data
## directory on every platform Godot targets.
##
## Registered as an autoload singleton (see project.godot's [autoload]
## section) so any script can reach it as `GameState.data[...]`.

const SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 1

var data: Dictionary = {}

func _ready() -> void:
	load_data()

static func default_data() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,

		# Progression
		"highest_unlocked_level": 1,
		"completed_levels": [],
		"total_puzzle_completions": 0,
		"categories_seen": [],
		"claimed_region_rewards": [],

		# Currency & economy
		"seeds": 0,

		# Garden / plants (src/plantAffliction.ts, gardenCare.ts, plantsCatalog.ts)
		"owned_plants": [Economy.STARTER_PLANT_ID], # matching the original's default save data
		"watered_timestamps": {},
		"growth_by_plant": {},
		"afflictions": {},
		"remedy_charges": 0,
		"plants_bloomed": 0,
		"bloomed_rarity_tier_ids": [],

		# Achievements (src/achievements.ts)
		"unlocked_achievements": [],

		# Field Notes (src/fieldNotes.ts)
		"field_notes_state": {
			"expedition_index": 0,
			"active_ids": [],
			"progress": {},
			"claimed_ids": [],
			"categories": [],
		},

		# Powerups (src/powerups.ts)
		"powerup_inventory": {},

		# Preferences
		"difficulty_mode": "standard",
		"favorite_categories": [],
		"use_favorites": false,
		"theme_mode": "system",
		"unlocked_themes": [],
		"has_golden_crest": false,
		"music_volume": 1.0,
		"sfx_volume": 1.0,
		"music_muted": false,
		"sfx_muted": false,

		# Onboarding (src/onboarding.ts)
		"onboarding_seen": {
			"version": 1,
			"dismissed": {},
		},
	}

## Backfills any field missing from a loaded (or partial) save onto a fresh
## default -- so adding a new field later never breaks an existing save,
## the same purpose normalizeSaveData() serves in the original, just without
## its version-migration machinery.
static func _merge_with_defaults(loaded: Dictionary) -> Dictionary:
	var merged := default_data()
	for key in loaded:
		merged[key] = loaded[key]
	return merged

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		data = default_data()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		data = default_data()
		return
	var parsed = JSON.parse_string(file.get_as_text())
	data = _merge_with_defaults(parsed) if parsed is Dictionary else default_data()

func save_data() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("GameState: could not open %s for writing" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(data))

func reset_to_defaults() -> void:
	data = default_data()
	save_data()
