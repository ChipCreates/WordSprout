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
const SAVE_TMP_SUFFIX := ".tmp"
const SAVE_CORRUPT_SUFFIX := ".corrupt"
const LEGACY_WEB_SAVE_KEY := "word_sprout_save_v1"
const SCHEMA_VERSION := 1
const LOADOUT_SLOT_COUNT := 6

signal field_note_ready(note_ids: Array)
signal field_notes_rotated(expedition_index: int)
signal garden_boost_loadout_changed(loadout: Array)

var data: Dictionary = {}
## Non-empty when writing to SAVE_PATH must be skipped to preserve data on disk
## (for example, a save created by a newer schema_version than this build knows).
var save_blocked_reason := ""

func _ready() -> void:
	load_data()

## Gameplay never calls save_data() directly on every mutation (that would be a
## write per keystroke); LevelFlow.complete_level() saves at the one highest-
## value checkpoint. This is the safety net for everything else (garden
## actions, settings, purchases) so quitting -- including a mobile app being
## backgrounded, which never fires WM_CLOSE_REQUEST -- doesn't silently drop
## unsaved progress.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_data()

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

		# Achievements (src/achievements.ts) -- lifetime stats the achievement
		# predicates are evaluated against.
		"unlocked_achievements": [],
		"found_diagonal": false,
		"bonus_words_found": 0,
		"levels_completed_without_hint": 0,
		"max_bonus_words_in_level": 0,
		"reverse_words_found": 0,
		"unique_categories_completed": 0, # a running Math.max count, not a collection -- see LevelFlow.complete_level
		"powerups_used": 0,

		# Field Notes (src/fieldNotes.ts)
		"field_notes_state": FieldNotes.create_field_notes_state(0),

		# Powerups (src/powerups.ts)
		"powerup_inventory": Powerups.default_inventory(),
		"garden_boost_loadout": default_garden_boost_loadout(),
		"unread_field_note_ids": [],

		# Player progression (XP/Rank/Mastery redesign) -- additive fields so
		# old saves backfill them safely via _merge_with_defaults() below.
		"xp": 0,
		"xp_granted_discovery_ids": [], # one-time discovery grants already awarded, mirrors unlocked_achievements
		"stage_progress": {}, # Dictionary[String level_id -> {games_completed, best_time_ms, bonus_words_found, hint_free_games, claimed_rewards}]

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
		"reduced_motion": false,
		"particles_enabled": true,
		"high_contrast": false,
		"color_blind_safe": false,
		"reading_friendly_text": false,
		"large_text": false,
		"no_timers": false,
		"hd_pack_prompt_dismissed": false,

		# Onboarding (src/onboarding.ts)
		"onboarding_seen": Onboarding.default_seen(),
	}

## Backfills any field missing from a loaded (or partial) save onto a fresh
## default -- so adding a new field later never breaks an existing save,
## the same purpose normalizeSaveData() serves in the original, just without
## its version-migration machinery.
static func _merge_with_defaults(loaded: Dictionary) -> Dictionary:
	var merged := default_data()
	for key in loaded:
		merged[key] = loaded[key]
	# A missing loadout means an old save: establish the free Hint starter.
	# A present loadout is user data, so normalize it without silently adding Hint.
	if loaded.has("garden_boost_loadout"):
		merged["garden_boost_loadout"] = normalize_garden_boost_loadout(loaded["garden_boost_loadout"])
	else:
		merged["garden_boost_loadout"] = default_garden_boost_loadout()
	var unread: Variant = merged.get("unread_field_note_ids", [])
	merged["unread_field_note_ids"] = unread.duplicate() if unread is Array else []
	var xp_value: Variant = merged.get("xp", 0)
	merged["xp"] = maxi(0, int(xp_value)) if xp_value is int or xp_value is float else 0
	var discovery_ids: Variant = merged.get("xp_granted_discovery_ids", [])
	merged["xp_granted_discovery_ids"] = discovery_ids.duplicate() if discovery_ids is Array else []
	var stage_progress: Variant = merged.get("stage_progress", {})
	merged["stage_progress"] = stage_progress.duplicate(true) if stage_progress is Dictionary else {}
	return merged

static func default_garden_boost_loadout() -> Array:
	return ["single-letter-sprout", "", "", "", "", ""]

## Normalizes persisted loadout data without assigning a missing starter.
## Unknown IDs, duplicates, and malformed values become empty slots; the first
## valid occurrence wins and the result is always exactly six slots.
static func normalize_garden_boost_loadout(value: Variant) -> Array:
	var normalized: Array = []
	var seen := {}
	var source: Array = value if value is Array else []
	for raw_id in source:
		var boost_id := str(raw_id)
		if boost_id.is_empty() or not Powerups.POWERUP_DEFINITIONS.has(boost_id) or seen.has(boost_id):
			normalized.append("")
			continue
		seen[boost_id] = true
		normalized.append(boost_id)
	while normalized.size() < LOADOUT_SLOT_COUNT:
		normalized.append("")
	if normalized.size() > LOADOUT_SLOT_COUNT:
		normalized.resize(LOADOUT_SLOT_COUNT)
	return normalized

## Pure read: normalizes without writing back to `data`. Callers that need
## the corrected shape persisted go through _commit_garden_boost_loadout().
func get_garden_boost_loadout() -> Array:
	var normalized := normalize_garden_boost_loadout(data.get("garden_boost_loadout", default_garden_boost_loadout()))
	return normalized.duplicate()

## Shared tail for every garden-boost mutator: normalize, persist, notify.
func _commit_garden_boost_loadout(next: Array) -> void:
	var normalized := normalize_garden_boost_loadout(next)
	data["garden_boost_loadout"] = normalized
	save_data()
	garden_boost_loadout_changed.emit(normalized.duplicate())

func assign_garden_boost(slot_index: int, boost_id: String) -> bool:
	if slot_index < 0 or slot_index >= LOADOUT_SLOT_COUNT or not Powerups.POWERUP_DEFINITIONS.has(boost_id):
		return false
	var next := get_garden_boost_loadout()
	var previous_slot := find_garden_boost_slot(boost_id)
	if previous_slot >= 0 and previous_slot != slot_index:
		next[previous_slot] = ""
	next[slot_index] = boost_id
	_commit_garden_boost_loadout(next)
	return true

func remove_garden_boost(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= LOADOUT_SLOT_COUNT:
		return false
	var next := get_garden_boost_loadout()
	if str(next[slot_index]).is_empty():
		return false
	next[slot_index] = ""
	_commit_garden_boost_loadout(next)
	return true

func swap_garden_boost_slots(first_slot: int, second_slot: int) -> bool:
	if first_slot < 0 or first_slot >= LOADOUT_SLOT_COUNT or second_slot < 0 or second_slot >= LOADOUT_SLOT_COUNT or first_slot == second_slot:
		return false
	var next := get_garden_boost_loadout()
	var temporary: Variant = next[first_slot]
	next[first_slot] = next[second_slot]
	next[second_slot] = temporary
	_commit_garden_boost_loadout(next)
	return true

func find_garden_boost_slot(boost_id: String) -> int:
	return get_garden_boost_loadout().find(boost_id)

static func _read_schema_version(loaded: Dictionary) -> int:
	var raw: Variant = loaded.get("schema_version", 0)
	if raw is int or raw is float:
		return int(raw)
	return 0

## Sequential schema-migration hook. SCHEMA_VERSION is currently 1, so older
## or missing schema_version entries normalize forward cleanly to 1. Add
## explicit step-by-step migration blocks here before bumping SCHEMA_VERSION.
static func migrate_data(loaded: Dictionary) -> Dictionary:
	var migrated := loaded.duplicate(true)
	var version := _read_schema_version(migrated)
	if version < 1:
		version = 1
	migrated["schema_version"] = version
	return migrated

## Preserves an unreadable/corrupt save file beside `path` before falling back
## to defaults so player data is never silently overwritten.
static func backup_corrupt_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var backup_path := path + SAVE_CORRUPT_SUFFIX
	var src := ProjectSettings.globalize_path(path)
	var dst := ProjectSettings.globalize_path(backup_path)
	var err := DirAccess.copy_absolute(src, dst)
	if err != OK:
		push_warning("GameState: failed to back up corrupt save %s to %s (err=%d)" % [path, backup_path, err])
		return ""
	return backup_path

## Converts a legacy React/Tauri web SaveData dictionary (camelCase,
## localStorage key `word_sprout_save_v1`) into Godot's snake_case schema.
## Pure function so unit tests can exercise it outside the Web export.
static func import_legacy_save_dict(legacy: Dictionary) -> Dictionary:
	var mapped := {
		"schema_version": SCHEMA_VERSION,
		"imported_legacy_web_save": true,
	}
	var key_map := {
		"highestUnlockedLevel": "highest_unlocked_level",
		"completedLevels": "completed_levels",
		"totalPuzzleCompletions": "total_puzzle_completions",
		"categoriesSeen": "categories_seen",
		"claimedRegionRewards": "claimed_region_rewards",
		"seeds": "seeds",
		"ownedPlants": "owned_plants",
		"wateredTimestamps": "watered_timestamps",
		"growthByPlant": "growth_by_plant",
		"afflictions": "afflictions",
		"remedyCharges": "remedy_charges",
		"plantsBloomed": "plants_bloomed",
		"bloomedRarityTierIds": "bloomed_rarity_tier_ids",
		"unlockedAchievements": "unlocked_achievements",
		"foundDiagonal": "found_diagonal",
		"bonusWordsFound": "bonus_words_found",
		"levelsCompletedWithoutHint": "levels_completed_without_hint",
		"maxBonusWordsInLevel": "max_bonus_words_in_level",
		"reverseWordsFound": "reverse_words_found",
		"uniqueCategoriesCompleted": "unique_categories_completed",
		"powerupsUsed": "powerups_used",
		"fieldNotes": "field_notes_state",
		"powerupInventory": "powerup_inventory",
		"difficultyMode": "difficulty_mode",
		"favoriteCategories": "favorite_categories",
		"useFavorites": "use_favorites",
		"themeMode": "theme_mode",
		"unlockedThemes": "unlocked_themes",
		"hasGoldenCrest": "has_golden_crest",
		"musicVolume": "music_volume",
		"sfxVolume": "sfx_volume",
		"musicMuted": "music_muted",
		"sfxMuted": "sfx_muted",
		"onboardingSeen": "onboarding_seen",
	}
	for old_key in key_map:
		if legacy.has(old_key):
			mapped[key_map[old_key]] = legacy[old_key]
	# Ensure integer array entries stay ints (JSON parses numbers as floats).
	if mapped.has("completed_levels") and mapped["completed_levels"] is Array:
		var levels: Array = []
		for lv in mapped["completed_levels"]:
			if lv is int or lv is float:
				levels.append(int(lv))
		mapped["completed_levels"] = levels
	if mapped.has("powerup_inventory"):
		mapped["powerup_inventory"] = Powerups.normalize_inventory(mapped["powerup_inventory"])
	if not mapped.has("highest_unlocked_level") and legacy.has("level"):
		var raw_level: Variant = legacy["level"]
		if raw_level is int or raw_level is float:
			mapped["highest_unlocked_level"] = maxi(1, int(raw_level))
	return _merge_with_defaults(mapped)

## One-time Web-only bridge from the legacy React PWA's localStorage save.
## Never deletes `word_sprout_save_v1` so the original data stays safe.
func _try_import_legacy_web_save() -> bool:
	if not OS.has_feature("web") or not Engine.has_singleton("JavaScriptBridge"):
		return false
	var raw_value: Variant = JavaScriptBridge.eval("window.localStorage ? window.localStorage.getItem('%s') : null" % LEGACY_WEB_SAVE_KEY)
	if not (raw_value is String) or raw_value.is_empty():
		return false
	var json := JSON.new()
	if json.parse(raw_value) != OK or not (json.data is Dictionary):
		push_warning("GameState: legacy web save '%s' could not be parsed; leaving untouched" % LEGACY_WEB_SAVE_KEY)
		return false
	data = import_legacy_save_dict(json.data)
	save_data()
	print("GameState: imported legacy web save from localStorage key '%s'" % LEGACY_WEB_SAVE_KEY)
	return true

func load_data(path: String = SAVE_PATH) -> void:
	save_blocked_reason = ""
	if not FileAccess.file_exists(path):
		if path == SAVE_PATH and _try_import_legacy_web_save():
			return
		data = default_data()
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("GameState: could not open %s for reading; using defaults" % path)
		data = default_data()
		return
	var raw_text := file.get_as_text()
	file.close()
	var json := JSON.new()
	var parse_err := json.parse(raw_text)
	if parse_err != OK or not (json.data is Dictionary):
		var backup_path := backup_corrupt_file(path)
		push_warning("GameState: corrupt save at %s (line %d: %s); backed up to %s" % [
			path, json.get_error_line(), json.get_error_message(),
			backup_path if not backup_path.is_empty() else "<none>",
		])
		data = default_data()
		return
	var parsed: Dictionary = json.data
	var version := _read_schema_version(parsed)
	if version > SCHEMA_VERSION:
		save_blocked_reason = "future_schema_version:%d" % version
		push_warning("GameState: save at %s uses newer schema_version %d (supported: %d); writes blocked to preserve it" % [
			path, version, SCHEMA_VERSION,
		])
		data = _merge_with_defaults(parsed)
		return
	data = _merge_with_defaults(migrate_data(parsed))

## Reapplies the progression shape to `data` in place so a malformed or
## partially migrated in-memory value cannot poison the next save. Named and
## called out explicitly (rather than inlined in save_data()) because it
## replaces `data`'s contents as a side effect -- callers holding a reference
## into the old dictionary should not assume it stays unchanged across a save.
func _normalize_before_save() -> void:
	data = _merge_with_defaults(data)

func save_data(path: String = SAVE_PATH) -> bool:
	if path == SAVE_PATH and not save_blocked_reason.is_empty():
		push_warning("GameState: refusing to overwrite %s (%s)" % [path, save_blocked_reason])
		return false
	var tmp_path := path + SAVE_TMP_SUFFIX
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("GameState: could not open %s for writing" % tmp_path)
		return false
	_normalize_before_save()
	file.store_string(JSON.stringify(data))
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		push_error("GameState: could not write %s (err=%d)" % [tmp_path, write_error])
		return false
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(path)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		push_error("GameState: could not replace %s with %s (err=%d)" % [path, tmp_path, rename_err])
		DirAccess.remove_absolute(abs_tmp)
		return false
	return true

func reset_to_defaults() -> void:
	save_blocked_reason = ""
	data = default_data()
	save_data()

## Builds the Achievements.evaluate_achievements() input snapshot from
## current save data -- the Godot equivalent of the original's
## AchievementStats bag, assembled fresh each time rather than persisted
## itself (it's derived from other persisted fields).
func build_achievement_stats() -> Dictionary:
	return {
		"levels_completed": data["completed_levels"].size(),
		"seeds": data["seeds"],
		"categories_seen": data["categories_seen"].size(),
		"found_diagonal": data["found_diagonal"],
		"total_categories": CategoryLoader.get_all_categories().size(),
		"bonus_words_found": data["bonus_words_found"],
		"levels_completed_without_hint": data["levels_completed_without_hint"],
		"max_bonus_words_in_level": data["max_bonus_words_in_level"],
		"reverse_words_found": data["reverse_words_found"],
		"plants_bloomed": data["plants_bloomed"],
		"bloomed_rarity_tiers": data["bloomed_rarity_tier_ids"].size(),
		"unique_categories_completed": data["unique_categories_completed"],
		"powerups_used": data["powerups_used"],
	}

## Evaluates achievements against current stats, records any newly-earned
## ones into unlocked_achievements, and returns just the NEW ids (for a
## caller to show an unlock toast/banner for). Achievements are never
## revoked once earned, matching the original's policy.
func check_for_new_achievements() -> Array:
	var stats := build_achievement_stats()
	var unlockable: Array = Achievements.evaluate_achievements(stats)
	var already_unlocked: Array = data["unlocked_achievements"]
	var newly_unlocked := []
	for achievement_id in unlockable:
		if not already_unlocked.has(achievement_id):
			newly_unlocked.append(achievement_id)
	if not newly_unlocked.is_empty():
		data["unlocked_achievements"] = already_unlocked + newly_unlocked
	return newly_unlocked

## Routes a gameplay event to the active Field Notes and returns a claimed
## reward if this event happened to auto-complete something already claimed
## -- in practice the caller should still call claim_field_note explicitly;
## this just keeps field_notes_state up to date as a side effect.
func record_field_note_event(event: Dictionary) -> void:
	if not data.has("unread_field_note_ids") or not data["unread_field_note_ids"] is Array:
		data["unread_field_note_ids"] = []
	var before: Array = FieldNotes.get_field_notes_view(data["field_notes_state"])
	data["field_notes_state"] = FieldNotes.apply_field_note_event(data["field_notes_state"], event)
	var after: Array = FieldNotes.get_field_notes_view(data["field_notes_state"])
	var newly_ready: Array = []
	for note in after:
		if bool(note["completed"]) and not bool(note["claimed"]):
			var was_ready := false
			for previous in before:
				if previous["id"] == note["id"]:
					was_ready = bool(previous["completed"]) and not bool(previous["claimed"])
					break
			if not was_ready and not data["unread_field_note_ids"].has(note["id"]):
				data["unread_field_note_ids"].append(note["id"])
				newly_ready.append(note["id"])
	if not newly_ready.is_empty():
		field_note_ready.emit(newly_ready.duplicate())

func open_field_kit() -> void:
	if data.get("unread_field_note_ids", []).is_empty():
		return
	data["unread_field_note_ids"] = []
	save_data()

func unread_field_note_count() -> int:
	return Array(data.get("unread_field_note_ids", [])).size()

## Returns the persisted progress record for one level, creating the additive
## StageProgress shape when an older save has no entry yet.
func get_stage_progress(level: int) -> Dictionary:
	var all_progress: Dictionary = data.get("stage_progress", {})
	var key := str(level)
	var progress: Variant = all_progress.get(key, {})
	if not progress is Dictionary:
		progress = {}
	# JSON stores numbers as floats; normalize indices before membership checks.
	var completed: Array = []
	for value in progress.get("games_completed", []):
		if value is int or value is float:
			var index := int(value)
			if index >= 0 and not completed.has(index):
				completed.append(index)
	var normalized := {
		"games_completed": completed,
		"best_time_ms": int(progress.get("best_time_ms", -1)),
		"bonus_words_found": int(progress.get("bonus_words_found", 0)),
		"hint_free_games": int(progress.get("hint_free_games", 0)),
		"claimed_rewards": Array(progress.get("claimed_rewards", [])).duplicate(),
	}
	return normalized

## Records one completed game idempotently and updates the stage-level mastery
## counters. Returns the normalized record after the mutation.
func record_game_completed(level: int, game_index: int, bonus_words: int = 0, hint_used: bool = false, best_time_ms: int = -1) -> Dictionary:
	var progress := get_stage_progress(level)
	var games_completed: Array = progress["games_completed"]
	var was_completed := games_completed.has(game_index)
	if not was_completed:
		games_completed.append(game_index)
	progress["games_completed"] = games_completed
	progress["bonus_words_found"] = int(progress["bonus_words_found"]) + maxi(0, bonus_words)
	if not hint_used and not was_completed:
		progress["hint_free_games"] = int(progress["hint_free_games"]) + 1
	if best_time_ms >= 0 and (int(progress["best_time_ms"]) < 0 or best_time_ms < int(progress["best_time_ms"])):
		progress["best_time_ms"] = best_time_ms
	var all_progress: Dictionary = data.get("stage_progress", {}).duplicate(true)
	all_progress[str(level)] = progress
	data["stage_progress"] = all_progress
	return progress

## Returns the reward seed amount if the note was newly claimed, or -1 if
## it couldn't be claimed (not completed, or already claimed).
func claim_field_note(note_id: String) -> int:
	var previous_expedition := int(data["field_notes_state"].get("expedition_index", 0))
	var result: Variant = FieldNotes.claim_field_note(data["field_notes_state"], note_id)
	if result == null:
		return -1
	data["field_notes_state"] = result["state"]
	data["seeds"] = int(data.get("seeds", 0)) + int(result["reward"])
	data["unread_field_note_ids"] = Array(data.get("unread_field_note_ids", [])).filter(func(id): return id != note_id)
	if int(data["field_notes_state"].get("expedition_index", 0)) != previous_expedition:
		field_notes_rotated.emit(int(data["field_notes_state"]["expedition_index"]))
	save_data()
	return result["reward"]
