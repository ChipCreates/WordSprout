extends Control

## Screen-level puzzle controller: sources a category's words via
## CategoryLoader, generates a board via PuzzleGenerator, wires up
## PuzzleBoardView for input, classifies each dragged selection via
## WordSelection, and hands off to LevelFlow when every target word is found.
##
## Bonus-word discovery mirrors the original's real mechanic (see
## useWordSearchGame.ts's submitSelection): the generator's placed bonus
## words are shown as a suggested "also look for" list, but ANY dragged
## selection that's a real dictionary word (checked live via
## CategoryLoader.validate_word) and isn't a target counts as a bonus find
## too -- not just the pre-placed candidates.
##
## NOT YET WIRED: the remaining tactical powerup activation UI. The basic
## target-path hint is available directly on this screen. Completion celebrations
## are emitted as domain events and sequenced by PresentationLayer.

@onready var background: TextureRect = $Background
@onready var board_container: BoxContainer = $Margin/Scroll/VBox/HBox
@onready var word_list: GridContainer = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordList
@onready var bonus_word_list: GridContainer = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/BonusWordList
@onready var category_label: Label = $Margin/Scroll/VBox/CategoryLabel
@onready var seeds_label: Label = $Margin/Scroll/VBox/SeedsLabel
@onready var status_label: Label = $Margin/Scroll/VBox/StatusLabel
@onready var new_puzzle_button: Button = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/NewPuzzleButton
@onready var next_level_button: Button = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/NextLevelButton
@onready var hint_button: Button = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/HintButton
@onready var field_notes_list: VBoxContainer = $Margin/Scroll/VBox/HBox/FieldKitCard/FieldKit/FieldKitMargin/FieldKitBody/FieldNotesList

const MODE := "standard"

# From the original WordSprout's src/constants.ts (HIGHLIGHT_COLORS).
const TARGET_COLORS := [
	"#74c365", "#a4f792", "#4a9b3e", "#89da79",
	"#9b5de5", "#c49dff", "#dab9ff", "#b185e0",
]
const BONUS_COLOR := "#f4c95d"
const COLOR_BLIND_SAFE_TARGET_COLORS := [
	"#0072b2", "#e69f00", "#009e73", "#d55e00",
	"#cc79a7", "#56b4e9", "#f0e442", "#882255",
]

var board_view: PuzzleBoardView
var puzzle: Dictionary = {}
var found_words: Dictionary = {}
var word_labels: Dictionary = {}
var bonus_word_labels: Dictionary = {}
var playing_level: int = 1
var bonus_words_this_level: int = 0
var hint_used_this_level: bool = false
var level_complete: bool = false
var visual_theme: VisualTheme
var board_frame: PanelContainer

func _completion_mark() -> String:
	return "◆" if bool(GameState.data.get("color_blind_safe", false)) else "✓"

func _apply_reading_style(label: Label, base_size: int = 0) -> void:
	if bool(GameState.data.get("reading_friendly_text", false)):
		label.add_theme_constant_override("line_spacing", 5)
		if base_size > 0:
			label.add_theme_font_size_override("font_size", base_size + (3 if bool(GameState.data.get("large_text", false)) else 1))

func _ready() -> void:
	new_puzzle_button.pressed.connect(_generate)
	next_level_button.pressed.connect(_on_next_level_pressed)
	hint_button.pressed.connect(_on_hint_pressed)
	new_puzzle_button.tooltip_text = "Start a new word puzzle."
	next_level_button.tooltip_text = "Open the next unlocked level."
	hint_button.tooltip_text = "Highlight the path of the first unfound target word."
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	resized.connect(_resize_board_for_viewport)
	playing_level = int(GameState.data.get("highest_unlocked_level", 1))
	_generate()

func _generate() -> void:
	found_words.clear()
	bonus_words_this_level = 0
	hint_used_this_level = false
	level_complete = false
	next_level_button.visible = false
	hint_button.disabled = false

	# Region tuning layers on top of the player's own mode -- never replaces
	# it (see RegionTuning.get_region_puzzle_difficulty).
	var region_id := RegionTuning.region_id_for_level(playing_level)
	var region: Dictionary = Regions.get_region_by_id(region_id)
	AudioManager.play_region_ambience(str(region.get("ambient_theme_key", region_id)))
	var difficulty := RegionTuning.get_region_puzzle_difficulty(playing_level, MODE, region_id)
	var screen_width := size.x if size.x > 0.0 else get_viewport_rect().size.x
	if screen_width < 900.0:
		difficulty = PuzzleViewportPolicy.limit_difficulty(difficulty, screen_width - 36.0)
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
		"level": playing_level,
		"count": target_count + bonus_count,
		"max_length": max_word_length,
		"bias": category_bias,
	})
	var words: Array = result["words"]
	var target_words: Array = words.slice(0, target_count)
	var bonus_pool: Array = words.slice(target_count)

	puzzle = PuzzleGenerator.generate_puzzle(target_words, bonus_pool, result["category"], playing_level, MODE, null, difficulty)

	var categories_seen: Array = GameState.data.get("categories_seen", [])
	if not categories_seen.has(result["category"]):
		categories_seen.append(result["category"])
		GameState.data["categories_seen"] = categories_seen

	visual_theme = PuzzleRegionTheme.for_level(playing_level)
	_apply_region_surfaces()
	_apply_background_for_viewport()

	category_label.text = "%s — Level %d — %s" % [result["category"], playing_level, region["name"]]
	category_label.tooltip_text = "Puzzle category %s, level %d, region %s." % [result["category"], playing_level, region["name"]]
	_update_status("Find the words!")
	_rebuild_board()
	_rebuild_word_list()
	_rebuild_field_notes()
	$Margin/Scroll.set_deferred("scroll_horizontal", 0)
	$Margin/Scroll.set_deferred("scroll_vertical", 0)

func _rebuild_board() -> void:
	if board_view:
		board_frame.queue_free()
	board_frame = PanelContainer.new()
	board_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	board_frame.add_theme_stylebox_override("panel", visual_theme.panel_style())
	board_container.add_child(board_frame)
	board_container.move_child(board_frame, 0)
	board_view = preload("res://scenes/puzzle_board_view.tscn").instantiate()
	board_view.word_selected.connect(_on_word_selected)
	board_frame.add_child(board_view)
	board_view.setup(puzzle["grid"], visual_theme.tiles)
	_resize_board_for_viewport()

func _on_viewport_size_changed() -> void:
	_apply_background_for_viewport()
	_resize_board_for_viewport()

func _resize_board_for_viewport() -> void:
	if board_view == null:
		return
	var viewport_size := size if size.x > 0.0 and size.y > 0.0 else get_viewport_rect().size
	var mobile := viewport_size.x < 900.0
	board_container.vertical = mobile
	board_container.add_theme_constant_override("separation", 16 if mobile else 32)
	for edge in ["left", "right", "top", "bottom"]:
		$Margin.add_theme_constant_override("margin_%s" % edge, 12 if mobile else 24)
	word_list.columns = 2 if mobile else 1
	bonus_word_list.columns = 2 if mobile else 1
	word_list.add_theme_constant_override("h_separation", 20)
	bonus_word_list.add_theme_constant_override("h_separation", 20)
	category_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	category_label.add_theme_font_size_override("font_size", 20 if mobile else 24)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if mobile else Control.SIZE_SHRINK_BEGIN
	board_frame.add_theme_stylebox_override("panel", visual_theme.panel_style(6 if mobile else 14))
	var available_width := maxf(180.0, viewport_size.x - (36.0 if mobile else 580.0))
	var available_height := maxf(240.0, viewport_size.y - 220.0)
	var side := minf(760.0, available_width if mobile else minf(available_width, available_height))
	var physical_size := Vector2(DisplayServer.window_get_size())
	var pixel_scale := maxf(1.0, physical_size.x / maxf(viewport_size.x, 1.0))
	board_view.resize_board(side, pixel_scale)

func _apply_background_for_viewport() -> void:
	if visual_theme != null:
		var viewport_size := get_viewport_rect().size
		var physical_size := Vector2(DisplayServer.window_get_size())
		var pixel_scale := maxf(physical_size.x / maxf(viewport_size.x, 1.0), physical_size.y / maxf(viewport_size.y, 1.0))
		var path := PuzzleRegionTheme.background_path(visual_theme, viewport_size, pixel_scale)
		if background.texture == null or background.texture.resource_path != path:
			background.texture = load(path) as Texture2D
		var dark_mode := ThemeTokens.resolve_theme_name(str(GameState.data.get("theme_mode", "system"))) == "midnight"
		background.modulate = Color(0.18, 0.18, 0.18, 1.0) if dark_mode else Color.WHITE

func _apply_region_surfaces() -> void:
	var region_theme := Theme.new()
	var ink := Color.WHITE if bool(GameState.data.get("high_contrast", false)) else visual_theme.text_color
	region_theme.set_color("font_color", "Label", ink)
	region_theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	region_theme.set_constant("outline_size", "Label", 0)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := visual_theme.panel_style(8)
		if state == "hover" or state == "focus":
			style.border_color = visual_theme.accent_color
		region_theme.set_stylebox(state, "Button", style)
		region_theme.set_color("font_%s_color" % state, "Button", ink)
	region_theme.set_color("font_color", "Button", ink)
	theme = region_theme
	var dark_mode := ThemeTokens.resolve_theme_name(str(GameState.data.get("theme_mode", "system"))) == "midnight"
	for label in [category_label, seeds_label, status_label]:
		label.modulate = Color.WHITE
		label.add_theme_color_override("font_color", ink if dark_mode else visual_theme.surface_color)
	for card in [$Margin/Scroll/VBox/HBox/SidebarCard, $Margin/Scroll/VBox/HBox/FieldKitCard]:
		card.add_theme_stylebox_override("panel", visual_theme.panel_style(0))
	for header in [word_list.get_parent().get_node("WordsHeader"), bonus_word_list.get_parent().get_node("BonusWordsHeader"), field_notes_list.get_parent().get_node("FieldKitHeader")]:
		header.add_theme_color_override("font_color", ink if bool(GameState.data.get("high_contrast", false)) else visual_theme.accent_color)

func _rebuild_word_list() -> void:
	for child in word_list.get_children():
		child.queue_free()
	word_labels.clear()
	for word in puzzle["target_words"]:
		var label := Label.new()
		label.text = word
		label.tooltip_text = "Target word: %s. Not found." % word
		if bool(GameState.data.get("large_text", false)):
			label.add_theme_font_size_override("font_size", 22)
		_apply_reading_style(label, 22)
		word_list.add_child(label)
		word_labels[word] = label

	for child in bonus_word_list.get_children():
		child.queue_free()
	bonus_word_labels.clear()
	for word in puzzle["bonus_words"]:
		var label := Label.new()
		label.text = word
		label.tooltip_text = "Bonus word candidate: %s." % word
		label.modulate = Color(1, 1, 1, 0.6)
		if bool(GameState.data.get("large_text", false)):
			label.add_theme_font_size_override("font_size", 22)
		_apply_reading_style(label, 22)
		bonus_word_list.add_child(label)
		bonus_word_labels[word] = label

func _on_word_selected(word: String, path: Array) -> void:
	if level_complete:
		return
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
		AudioManager.play_event("duplicate" if kind == "already-found" else "invalid")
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
		AudioManager.play_event("target-found")
		Haptics.pulse("word_found")
		found_words[found_word] = found_word
		var palette: Array = COLOR_BLIND_SAFE_TARGET_COLORS if bool(GameState.data.get("color_blind_safe", false)) else [visual_theme.tiles.found_color, visual_theme.tiles.found_color.lightened(0.16), visual_theme.accent_color]
		var color := Color(palette[found_words.size() % palette.size()])
		board_view.add_found_path(found_word, path, color)
		PresentationBus.emit_event("word_found", {
			"word": found_word,
			"kind": "target",
			"path": path.duplicate(),
			"color": color,
			"diagonal": is_diagonal,
			"reverse": found_word != word,
		})
		if word_labels.has(found_word):
			word_labels[found_word].add_theme_color_override("font_color", color)
			word_labels[found_word].text = "%s %s" % [_completion_mark(), found_word]
			word_labels[found_word].tooltip_text = "Target word found: %s." % found_word
		_check_achievements()
		if found_words.size() >= target_words.size():
			_complete_level()
	elif kind == "bonus-found":
		AudioManager.play_event("bonus-found")
		Haptics.pulse("bonus_word")
		found_words[found_word] = found_word
		board_view.add_found_path(found_word, path, Color(BONUS_COLOR))
		PresentationBus.emit_event("word_found", {
			"word": found_word,
			"kind": "bonus",
			"path": path.duplicate(),
			"color": Color(BONUS_COLOR),
			"diagonal": is_diagonal,
			"reverse": found_word != word,
		})
		if bonus_word_labels.has(found_word):
			bonus_word_labels[found_word].modulate = Color(BONUS_COLOR)
			bonus_word_labels[found_word].text = "%s %s" % [_completion_mark(), found_word]
			bonus_word_labels[found_word].tooltip_text = "Bonus word found: %s." % found_word

		bonus_words_this_level += 1
		if found_word.length() >= 6:
			PresentationBus.emit_event("rare_word_discovered", {"word": found_word})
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

func _complete_level() -> void:
	level_complete = true
	Haptics.pulse("level_complete")
	AudioManager.play_event("level-complete")
	AudioManager.play_signature("level-complete")
	var result := LevelFlow.complete_level(playing_level, puzzle["category"], hint_used_this_level, bonus_words_this_level)

	var messages: Array = ["🎉 Triumph! Level complete. +%d Seeds" % result["seeds_earned"]]
	var presentation_events: Array = []
	for promotion in LevelFlow.promotion_queue:
		presentation_events.append({"kind": "rank-promotion", "promotion": promotion})
	for milestone_event in LevelFlow.milestone_queue:
		presentation_events.append(milestone_event.duplicate(true))
	_check_achievements()
	presentation_events.push_front({
		"kind": "level-complete",
		"level": playing_level,
		"seeds_earned": result["seeds_earned"],
		"bonus_words": bonus_words_this_level,
	})
	presentation_events.append({
		"kind": "reward-summary",
		"level": playing_level,
		"seeds_earned": result["seeds_earned"],
		"bonus_words": bonus_words_this_level,
	})
	PresentationBus.emit_event("presentation_sequence", {
		"level": playing_level,
		"category": puzzle["category"],
		"seeds_earned": result["seeds_earned"],
		"bonus_words": bonus_words_this_level,
		"events": presentation_events,
		"messages": messages,
	})
	_update_status(" · ".join(messages))
	next_level_button.visible = true

func _on_next_level_pressed() -> void:
	playing_level = int(GameState.data["highest_unlocked_level"])
	_generate()

func _on_hint_pressed() -> void:
	if board_view == null or level_complete:
		return
	for target in puzzle.get("target_words", []):
		var word := str(target)
		if found_words.has(word):
			continue
		var path := _path_for_word(word)
		if path.is_empty():
			_update_status("Hint unavailable for %s" % word)
			return
		hint_used_this_level = true
		hint_button.disabled = true
		board_view.show_hint(path)
		AudioManager.play_event("hint-used")
		Haptics.pulse("hint")
		_update_status("Hint: follow the highlighted path for %s" % word)
		return

func _path_for_word(word: String) -> Array:
	var placement: Dictionary = puzzle.get("placements", {}).get(word, {})
	if placement.is_empty():
		return []
	var path: Array = []
	var start := Vector2i(int(placement.get("col", 0)), int(placement.get("row", 0)))
	var step := Vector2i(int(placement.get("dc", 0)), int(placement.get("dr", 0)))
	for index in range(word.length()):
		path.append(start + step * index)
	return path

## Public entry point for other screens (LevelsView) to jump straight to a
## specific level -- e.g. replaying a completed one.
func load_level(level: int) -> void:
	playing_level = level
	_generate()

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
		_apply_reading_style(label)
		field_notes_list.add_child(label)

func _check_achievements() -> void:
	var newly_unlocked: Array = GameState.check_for_new_achievements()
	for achievement_id in newly_unlocked:
		var achievement: Variant = Achievements.get_achievement_by_id(achievement_id)
		if achievement != null:
			AudioManager.play_event("achievement-unlocked")
			PresentationBus.emit_event("achievement_unlocked", {"achievement": achievement})
			_update_status("🏆 Achievement unlocked: %s!" % achievement["name"])

func _update_status(message: String) -> void:
	status_label.text = message
	status_label.tooltip_text = "Game status: %s" % message
	seeds_label.text = "🌰 %d Seeds   🌿 %d Remedy" % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
	seeds_label.tooltip_text = "Inventory: %d seeds and %d garden remedies." % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
