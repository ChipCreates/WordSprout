extends Control

## Screen-level puzzle controller: sources a category's words via
## CategoryLoader, generates a board via PuzzleGenerator, wires up
## PuzzleBoardView for input, and classifies each dragged selection via
## WordSelection.
##
## Bonus-word discovery mirrors the original's real mechanic (see
## useWordSearchGame.ts's submitSelection): the generator's placed bonus
## words are shown as a suggested "also look for" list, but ANY dragged
## selection that's a real dictionary word (checked live via
## CategoryLoader.validate_word) and isn't a target counts as a bonus find
## too -- not just the pre-placed candidates.

@onready var board_container: HBoxContainer = $Margin/VBox/HBox
@onready var word_list: VBoxContainer = $Margin/VBox/HBox/Sidebar/WordList
@onready var bonus_word_list: VBoxContainer = $Margin/VBox/HBox/Sidebar/BonusWordList
@onready var category_label: Label = $Margin/VBox/CategoryLabel
@onready var seeds_label: Label = $Margin/VBox/SeedsLabel
@onready var status_label: Label = $Margin/VBox/StatusLabel
@onready var new_puzzle_button: Button = $Margin/VBox/HBox/Sidebar/NewPuzzleButton
@onready var field_notes_list: VBoxContainer = $Margin/VBox/HBox/FieldKit/FieldNotesList

const LEVEL := 11
const MODE := "standard"

# From the original WordSprout's src/constants.ts (HIGHLIGHT_COLORS).
const TARGET_COLORS := [
	"#74c365", "#a4f792", "#4a9b3e", "#89da79",
	"#9b5de5", "#c49dff", "#dab9ff", "#b185e0",
]
const BONUS_COLOR := "#f4c95d"

var board_view: PuzzleBoardView
var puzzle: Dictionary = {}
var found_words: Dictionary = {}
var word_labels: Dictionary = {}
var bonus_word_labels: Dictionary = {}

func _ready() -> void:
	new_puzzle_button.pressed.connect(_generate)
	_generate()

func _generate() -> void:
	found_words.clear()

	# Region tuning layers on top of the player's own mode -- never replaces
	# it (see RegionTuning.get_region_puzzle_difficulty).
	var region_id := RegionTuning.region_id_for_level(LEVEL)
	var region: Dictionary = Regions.get_region_by_id(region_id)
	var difficulty := RegionTuning.get_region_puzzle_difficulty(LEVEL, MODE, region_id)
	var target_count: int = difficulty["target_count"]
	var bonus_count: int = difficulty["bonus_candidate_count"]
	var max_word_length: int = difficulty["max_word_length"]
	var category_bias := RegionTuning.get_category_bias(region_id)

	# Same request shape as useWordSearchGame.ts's initGame: ask for
	# target_count + bonus_count words from one category in one shuffle,
	# then split -- first target_count become targets, the rest are
	# candidates the generator tries to also place as bonus words.
	var result := CategoryLoader.get_puzzle_words({
		"tier": MODE,
		"level": LEVEL,
		"count": target_count + bonus_count,
		"max_length": max_word_length,
		"bias": category_bias,
	})
	var words: Array = result["words"]
	var target_words: Array = words.slice(0, target_count)
	var bonus_pool: Array = words.slice(target_count)

	puzzle = PuzzleGenerator.generate_puzzle(target_words, bonus_pool, result["category"], LEVEL, MODE, null, difficulty)

	var categories_seen: Array = GameState.data.get("categories_seen", [])
	if not categories_seen.has(result["category"]):
		categories_seen.append(result["category"])
		GameState.data["categories_seen"] = categories_seen

	category_label.text = "%s — Level %d — %s" % [result["category"], LEVEL, region["name"]]
	_update_status("Find the words!")
	_rebuild_board()
	_rebuild_word_list()
	_rebuild_field_notes()

func _rebuild_board() -> void:
	if board_view:
		board_view.queue_free()
	board_view = PuzzleBoardView.new()
	board_view.word_selected.connect(_on_word_selected)
	board_container.add_child(board_view)
	board_container.move_child(board_view, 0)
	board_view.setup(puzzle["grid"])

func _rebuild_word_list() -> void:
	for child in word_list.get_children():
		child.queue_free()
	word_labels.clear()
	for word in puzzle["target_words"]:
		var label := Label.new()
		label.text = word
		word_list.add_child(label)
		word_labels[word] = label

	for child in bonus_word_list.get_children():
		child.queue_free()
	bonus_word_labels.clear()
	for word in puzzle["bonus_words"]:
		var label := Label.new()
		label.text = word
		label.modulate = Color(1, 1, 1, 0.6)
		bonus_word_list.add_child(label)
		bonus_word_labels[word] = label

func _on_word_selected(word: String, path: Array) -> void:
	var reversed := ""
	for i in range(word.length() - 1, -1, -1):
		reversed += word[i]

	var target_words: Array = puzzle["target_words"]
	# Live dictionary check, exactly like the original: each direction is
	# judged independently, so a genuinely different real word sharing a
	# target's cells in the opposite direction still gets its own bonus
	# chance (LOOP / POOL).
	var valid_bonus_candidates := {}
	if not target_words.has(word) and CategoryLoader.validate_word(word):
		valid_bonus_candidates[word] = true
	if reversed != word and not target_words.has(reversed) and CategoryLoader.validate_word(reversed):
		valid_bonus_candidates[reversed] = true

	var result := WordSelection.classify(word, reversed, target_words, found_words, valid_bonus_candidates)
	var kind: String = result["kind"]
	var found_word: String = result["word"]
	if kind != "target-found" and kind != "bonus-found":
		return

	# Judged on the raw drag itself, exactly like the original: a diagonal
	# drag is diagonal regardless of which word matched, and "reverse" means
	# the match came from the reversed candidate, not the forward one.
	var is_diagonal: bool = path.size() > 1 and path[1].x != path[0].x and path[1].y != path[0].y
	if is_diagonal and not GameState.data["found_diagonal"]:
		GameState.data["found_diagonal"] = true
		GameState.record_field_note_event({ "kind": "word_found_diagonal" })
	if found_word != word:
		GameState.data["reverse_words_found"] = int(GameState.data["reverse_words_found"]) + 1
		GameState.record_field_note_event({ "kind": "word_found_reverse" })

	if kind == "target-found":
		found_words[found_word] = found_word
		var color := Color(TARGET_COLORS[found_words.size() % TARGET_COLORS.size()])
		board_view.add_found_path(found_word, path, color)
		if word_labels.has(found_word):
			word_labels[found_word].add_theme_color_override("font_color", color)
			word_labels[found_word].text = "✓ " + found_word
		_check_achievements()
	elif kind == "bonus-found":
		found_words[found_word] = found_word
		board_view.add_found_path(found_word, path, Color(BONUS_COLOR))
		if bonus_word_labels.has(found_word):
			bonus_word_labels[found_word].modulate = Color(BONUS_COLOR)
			bonus_word_labels[found_word].text = "✓ " + found_word

		GameState.data["bonus_words_found"] = int(GameState.data["bonus_words_found"]) + 1
		GameState.record_field_note_event({ "kind": "bonus_word_found" })
		var bonus_seeds: int = Economy.REWARDS["BONUS_WORD_SEEDS"]
		GameState.data["seeds"] = int(GameState.data.get("seeds", 0)) + bonus_seeds
		var earned_remedy := GardenManager.maybe_earn_remedy_from_bonus_word(found_word)
		var message := "Bonus sprout! %s +%d Seeds" % [found_word, bonus_seeds]
		if earned_remedy:
			message += " · 🌿 +1 Garden Remedy"
		_update_status(message)
		_check_achievements()

	_rebuild_field_notes()

func _rebuild_field_notes() -> void:
	# Auto-claim any note that just completed -- there's no dedicated Field
	# Kit screen yet (Phase 5), so this readout claims on completion rather
	# than leaving a claim button nobody can reach from here.
	for note in FieldNotes.get_field_notes_view(GameState.data["field_notes_state"]):
		if note["completed"] and not note["claimed"]:
			var reward: int = GameState.claim_field_note(note["id"])
			if reward > 0:
				_update_status("📓 Field Note complete: %s! +%d Seeds" % [note["title"], reward])

	for child in field_notes_list.get_children():
		child.queue_free()
	for note in FieldNotes.get_field_notes_view(GameState.data["field_notes_state"]):
		var label := Label.new()
		var mark := "✓ " if note["claimed"] else ""
		label.text = "%s%s (%d/%d)" % [mark, note["title"], note["progress"], note["target"]]
		if note["claimed"]:
			label.modulate = Color(0.6, 0.9, 0.6, 1)
		field_notes_list.add_child(label)

func _check_achievements() -> void:
	var newly_unlocked: Array = GameState.check_for_new_achievements()
	for achievement_id in newly_unlocked:
		var achievement: Variant = Achievements.get_achievement_by_id(achievement_id)
		if achievement != null:
			_update_status("🏆 Achievement unlocked: %s!" % achievement["name"])

func _update_status(message: String) -> void:
	status_label.text = message
	seeds_label.text = "🌰 %d Seeds   🌿 %d Remedy" % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
