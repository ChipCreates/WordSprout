extends Control

## Screen-level puzzle controller: loads a category's word list, generates a
## board via PuzzleGenerator, wires up PuzzleBoardView for input, and
## classifies each dragged selection via WordSelection.

@onready var board_container: HBoxContainer = $Margin/VBox/HBox
@onready var word_list: VBoxContainer = $Margin/VBox/HBox/Sidebar/WordList
@onready var category_label: Label = $Margin/VBox/CategoryLabel
@onready var new_puzzle_button: Button = $Margin/VBox/HBox/Sidebar/NewPuzzleButton

const CATEGORY_PATH := "res://data/categories/gardening.json"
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
var bonus_candidate_set: Dictionary = {}

func _ready() -> void:
	new_puzzle_button.pressed.connect(_generate)
	_generate()

func _generate() -> void:
	found_words.clear()
	var data := _load_category(CATEGORY_PATH)
	var words: Array = data["words"].duplicate()
	words.shuffle()

	var difficulty := PuzzleGenerator.get_puzzle_difficulty(LEVEL, MODE)
	var target_count: int = difficulty["target_count"]
	var bonus_count: int = difficulty["bonus_candidate_count"]
	var target_words: Array = words.slice(0, target_count)
	var bonus_pool: Array = words.slice(target_count, target_count + bonus_count)

	puzzle = PuzzleGenerator.generate_puzzle(target_words, bonus_pool, data["name"], LEVEL, MODE)

	bonus_candidate_set.clear()
	for w in bonus_pool:
		bonus_candidate_set[w] = true

	category_label.text = "%s — Level %d" % [data["name"], LEVEL]
	_rebuild_board()
	_rebuild_word_list()

func _load_category(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var text := file.get_as_text()
	return JSON.parse_string(text)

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

func _on_word_selected(word: String, path: Array) -> void:
	var reversed := ""
	for i in range(word.length() - 1, -1, -1):
		reversed += word[i]

	var result := WordSelection.classify(word, reversed, puzzle["target_words"], found_words, bonus_candidate_set)
	var kind: String = result["kind"]
	var found_word: String = result["word"]

	if kind == "target-found":
		found_words[found_word] = found_word
		var color := Color(TARGET_COLORS[found_words.size() % TARGET_COLORS.size()])
		board_view.add_found_path(found_word, path, color)
		if word_labels.has(found_word):
			word_labels[found_word].add_theme_color_override("font_color", color)
			word_labels[found_word].text = "✓ " + found_word
	elif kind == "bonus-found":
		found_words[found_word] = found_word
		board_view.add_found_path(found_word, path, Color(BONUS_COLOR))
