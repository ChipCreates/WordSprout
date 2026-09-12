class_name FieldNotes
extends RefCounted

## Ported from the original WordSprout's src/fieldNotes.ts. A rotating set
## of 3 short-term micro-quests ("expeditions") that reward Seeds on
## completion -- distinct from Achievements (permanent) and Milestones
## (level-triggered). Backs the "Field Kit" nav tab.

const FIELD_NOTE_DEFINITIONS: Array[Dictionary] = [
	{ "id": "frontier-no-hint", "title": "Quiet Frontier", "description": "Complete one frontier puzzle without a hint.", "target": 1, "reward": 30 },
	{ "id": "bonus-words", "title": "Wildword Sketch", "description": "Find two bonus words across puzzles.", "target": 2, "reward": 20 },
	{ "id": "reverse-word", "title": "Root in Reverse", "description": "Find a word placed in reverse.", "target": 1, "reward": 15 },
	{ "id": "diagonal-word", "title": "Diagonal Trail", "description": "Find a word placed diagonally.", "target": 1, "reward": 15 },
	{ "id": "powerup-use", "title": "Pack the Toolkit", "description": "Use one tactical power-up.", "target": 1, "reward": 15 },
	{ "id": "water-plant", "title": "Morning Dew", "description": "Water one plant.", "target": 1, "reward": 15 },
	{ "id": "bloom-plant", "title": "First Blossom", "description": "Bloom one plant.", "target": 1, "reward": 30 },
	{ "id": "category-pair", "title": "Two Groves", "description": "Complete puzzles in two different categories.", "target": 2, "reward": 25 },
]

static func _definition_by_id(note_id: String) -> Variant:
	for note in FIELD_NOTE_DEFINITIONS:
		if note["id"] == note_id:
			return note
	return null

static func create_field_notes_state(expedition_index: int = 0) -> Dictionary:
	var state := { "expedition_index": expedition_index, "active_ids": [], "progress": {}, "claimed_ids": [], "categories": [] }
	return rotate_field_notes(state)

static func rotate_field_notes(state: Dictionary) -> Dictionary:
	var count: int = FIELD_NOTE_DEFINITIONS.size()
	var start: int = (int(state["expedition_index"]) * 3) % count
	var active_ids := []
	for i in range(3):
		active_ids.append(FIELD_NOTE_DEFINITIONS[(start + i) % count]["id"])
	var next: Dictionary = state.duplicate()
	next["active_ids"] = active_ids
	next["progress"] = {}
	next["claimed_ids"] = []
	next["categories"] = []
	return next

static func _note_progress(state: Dictionary, note_id: String) -> int:
	var note: Variant = _definition_by_id(note_id)
	var target: int = note["target"] if note != null else 0
	return min(target, max(0, int(state["progress"].get(note_id, 0))))

## Array of {..definition fields, "progress": int, "completed": bool, "claimed": bool}.
static func get_field_notes_view(state: Dictionary) -> Array:
	var view := []
	for note_id in state["active_ids"]:
		var definition: Dictionary = _definition_by_id(note_id)
		var progress: int = _note_progress(state, note_id)
		var entry: Dictionary = definition.duplicate()
		entry["progress"] = progress
		entry["completed"] = progress >= definition["target"]
		entry["claimed"] = state["claimed_ids"].has(note_id)
		view.append(entry)
	return view

static func _increment(state: Dictionary, note_id: String, amount: int = 1) -> Dictionary:
	if not state["active_ids"].has(note_id):
		return state
	var next: Dictionary = state.duplicate()
	var progress: Dictionary = state["progress"].duplicate()
	progress[note_id] = _note_progress(state, note_id) + amount
	next["progress"] = progress
	return next

## `event`: {"kind": ..., ...}. Kinds: puzzle_completed (+is_frontier,
## hint_used, category), bonus_word_found, word_found_reverse,
## word_found_diagonal, powerup_used, plant_watered, plant_bloomed,
## category_completed (+category).
static func apply_field_note_event(state: Dictionary, event: Dictionary) -> Dictionary:
	var next: Dictionary = state
	match event["kind"]:
		"puzzle_completed":
			if event["is_frontier"] and not event["hint_used"]:
				next = _increment(next, "frontier-no-hint")
			next = apply_field_note_event(next, { "kind": "category_completed", "category": event["category"] })
		"bonus_word_found":
			next = _increment(next, "bonus-words")
		"word_found_reverse":
			next = _increment(next, "reverse-word")
		"word_found_diagonal":
			next = _increment(next, "diagonal-word")
		"powerup_used":
			next = _increment(next, "powerup-use")
		"plant_watered":
			next = _increment(next, "water-plant")
		"plant_bloomed":
			next = _increment(next, "bloom-plant")
		"category_completed":
			if not next["categories"].has(event["category"]):
				var categories: Array = next["categories"].duplicate()
				categories.append(event["category"])
				next = next.duplicate()
				next["categories"] = categories
				if categories.size() >= 2:
					next = _increment(next, "category-pair")
	return next

## Returns {"state": Dictionary, "reward": int} or null if the note isn't
## completed or is already claimed. If claiming this note completes the
## whole expedition (all 3 active notes completed and claimed), auto-rotates
## to the next expedition.
static func claim_field_note(state: Dictionary, note_id: String) -> Variant:
	var view := get_field_notes_view(state)
	var note: Variant = null
	for item in view:
		if item["id"] == note_id:
			note = item
			break
	if note == null or not note["completed"] or note["claimed"]:
		return null

	var claimed_ids: Array = state["claimed_ids"].duplicate()
	claimed_ids.append(note_id)
	var claimed_state: Dictionary = state.duplicate()
	claimed_state["claimed_ids"] = claimed_ids

	var all_claimed := true
	for item in get_field_notes_view(claimed_state):
		if not (item["completed"] and item["claimed"]):
			all_claimed = false
			break

	var result_state: Dictionary
	if all_claimed:
		var advanced: Dictionary = claimed_state.duplicate()
		advanced["expedition_index"] = int(state["expedition_index"]) + 1
		result_state = rotate_field_notes(advanced)
	else:
		result_state = claimed_state
	return { "state": result_state, "reward": note["reward"] }
