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
## The tactical toolkit is wired through activate_powerup() below. The basic
## target-path hint remains free; all other tools consume charges.

@onready var background: TextureRect = $Background
@onready var board_container: BoxContainer = $Margin/Scroll/VBox/HBox
@onready var word_list: GridContainer = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordList
@onready var bonus_word_list: GridContainer = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/BonusWordList
@onready var category_label: Label = $Margin/Scroll/VBox/CategoryLabel
@onready var seeds_label: Label = $Margin/Scroll/VBox/SeedsLabel
@onready var status_label: Label = $Margin/Scroll/VBox/StatusLabel
@onready var stage_progress_label: Label = $Margin/Scroll/VBox/StageProgressLabel
@onready var mastery_label: Label = $Margin/Scroll/VBox/MasteryLabel
@onready var mastery_claim_button: Button = $Margin/Scroll/VBox/MasteryClaimButton
@onready var new_puzzle_button: Button = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/NewPuzzleButton
@onready var next_level_button: Button = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/NextLevelButton
@onready var hint_button: Button = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/HintButton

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
var playing_game_index: int = 0
var bonus_words_this_level: int = 0
var remedy_earned_this_level: int = 0
var hint_used_this_level: bool = false
var reward_multiplier: int = 1
var active_powerup_id := ""
var active_powerup_cells: Array = []
var level_complete: bool = false
var visual_theme: VisualTheme
var board_frame: PanelContainer
var _advance_pending := false
var goal_label: Label
var goal_progress: ProgressBar
var bonus_goal_label: Label
var summary_card: PanelContainer
var goal_count_label: Label
var summary_details: BoxContainer

func _summary_style(fill: Color, outline: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

func _build_summary_card() -> void:
	if summary_card != null:
		return
	summary_card = PanelContainer.new()
	summary_card.name = "SummaryCard"
	var summary_style := StyleBoxFlat.new()
	summary_style.bg_color = Color(0.102, 0.141, 0.129, 0.76)
	summary_style.border_color = Color(0.208, 0.310, 0.322, 0.55)
	summary_style.set_border_width_all(1)
	summary_style.set_corner_radius_all(UiTokens.CARD_RADIUS)
	summary_style.content_margin_top = 22
	summary_style.content_margin_bottom = UiTokens.SPACE["md"]
	summary_style.content_margin_left = UiTokens.SPACE["lg"]
	summary_style.content_margin_right = UiTokens.SPACE["lg"]
	summary_style.shadow_color = Color(0, 0, 0, 0.18)
	summary_style.shadow_size = 20
	summary_style.shadow_offset = Vector2(0, 6)
	summary_card.add_theme_stylebox_override("panel", summary_style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE["md"])
	summary_card.add_child(column)
	var parent := category_label.get_parent()
	parent.add_child(summary_card)
	parent.move_child(summary_card, 0)
	for label in [category_label, stage_progress_label, seeds_label]:
		label.reparent(column)
	category_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	category_label.add_theme_font_override("font", AppFonts.headline(800))
	category_label.add_theme_font_size_override("font_size", 34)
	goal_label = Label.new()
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.add_theme_font_override("font", AppFonts.body(600))
	goal_label.add_theme_font_size_override("font_size", 20)
	goal_label.add_theme_color_override("font_color", Color("c9d9c5"))
	var goal_row := HBoxContainer.new()
	column.add_child(goal_row)
	goal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_row.add_child(goal_label)
	goal_count_label = Label.new()
	goal_count_label.add_theme_font_override("font", AppFonts.headline(800))
	goal_count_label.add_theme_font_size_override("font_size", 24)
	goal_count_label.add_theme_color_override("font_color", Color("91b599"))
	goal_row.add_child(goal_count_label)
	goal_progress = ProgressBar.new()
	goal_progress.show_percentage = false
	goal_progress.custom_minimum_size.y = 10
	goal_progress.add_theme_stylebox_override("background", _summary_style(Color("304744"), Color("405754"), UiTokens.RADIUS["full"], 0))
	goal_progress.add_theme_stylebox_override("fill", _summary_style(Color("86ad89"), Color("86ad89"), UiTokens.RADIUS["full"], 0))
	column.add_child(goal_progress)
	var bonus_panel := PanelContainer.new()
	bonus_panel.add_theme_stylebox_override("panel", _summary_style(Color(0.45, 0.43, 0.23, 0.24), Color("8b8455"), UiTokens.RADIUS["lg"], UiTokens.SPACE["sm"] + 4))
	column.add_child(bonus_panel)
	bonus_goal_label = Label.new()
	bonus_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bonus_goal_label.add_theme_font_override("font", AppFonts.body(650))
	bonus_goal_label.add_theme_font_size_override("font_size", 18)
	bonus_goal_label.add_theme_color_override("font_color", Color("f4d27b"))
	bonus_panel.add_child(bonus_goal_label)
	# Wrapped labels need an allocated width; a FlowContainer measures them
	# at their tiny minimum width and can turn a sentence into a tall column.
	var details := BoxContainer.new()
	summary_details = details
	details.add_theme_constant_override("separation", 16)
	column.add_child(details)
	for node in [seeds_label, status_label, mastery_label]:
		node.reparent(details)
		if node is Label:
			node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	seeds_label.hide()
	mastery_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	mastery_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	mastery_claim_button.reparent(column)

func _refresh_goal_summary() -> void:
	if goal_label == null:
		return
	var targets: Array = puzzle.get("target_words", [])
	var found := targets.filter(func(word): return found_words.has(word)).size()
	goal_label.text = "LEVEL GOAL   Find all %d target words" % targets.size()
	goal_count_label.text = "%d/%d" % [found, targets.size()]
	goal_progress.max_value = maxi(1, targets.size())
	goal_progress.value = found
	# Bonus hints are not a cap on discoveries.
	bonus_goal_label.text = "✦  BONUS GOAL   Find extra words for Seeds · %d discovered" % bonus_words_this_level

func _word_card_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1)
	style.border_width_left = 4
	style.set_corner_radius_all(UiTokens.RADIUS["xl"])
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style

func _style_word_card(label: Label, bonus: bool = false) -> void:
	var style := _word_card_style(Color(0.21, 0.27, 0.25, 0.8) if bonus else Color(0.19, 0.28, 0.27, 0.8), Color("827e51") if bonus else Color("527c70"))
	label.add_theme_stylebox_override("normal", style)
	label.add_theme_font_override("font", AppFonts.headline(700))
	label.add_theme_color_override("font_color", Color("f2d789") if bonus else Color("d9e3d5"))
	label.custom_minimum_size.y = 54
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_reading_style(label, 19)

## Restyles a word card once its word is found -- approximates the original's
## `.ws-found-word-card--found` gradient + glow (a flat tint here, since
## StyleBoxFlat has no linear-gradient background).
func _style_word_card_found(label: Label, color: Color) -> void:
	var style := _word_card_style(Color(color, 0.2), color)
	style.border_width_left = 4
	style.shadow_color = Color(color, 0.35)
	style.shadow_size = 10
	label.add_theme_stylebox_override("normal", style)

func _completion_mark() -> String:
	return "◆" if bool(GameState.data.get("color_blind_safe", false)) else "✓"

func _apply_reading_style(label: Label, base_size: int = 0) -> void:
	if bool(GameState.data.get("reading_friendly_text", false)):
		label.add_theme_constant_override("line_spacing", 5)
		if base_size > 0:
			label.add_theme_font_size_override("font_size", base_size + (3 if bool(GameState.data.get("large_text", false)) else 1))

func _ready() -> void:
	bonus_word_list.get_parent().get_node("BonusWordsHeader").add_to_group("onboarding_anchor_bonus")
	new_puzzle_button.pressed.connect(_generate)
	next_level_button.pressed.connect(_on_next_level_pressed)
	hint_button.pressed.connect(_on_hint_pressed)
	mastery_claim_button.pressed.connect(_on_mastery_claim_pressed)
	PresentationBus.event_emitted.connect(_on_presentation_finished)
	new_puzzle_button.tooltip_text = "Start a new word puzzle."
	next_level_button.tooltip_text = "Open the next unlocked level."
	hint_button.tooltip_text = "Highlight the path of the first unfound target word."
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	resized.connect(_resize_board_for_viewport)
	playing_level = int(GameState.data.get("highest_unlocked_level", 1))
	playing_game_index = Stages.next_required_game_index(Stages.get_stage(playing_level), GameState.get_stage_progress(playing_level)["games_completed"])
	_generate()

func _generate() -> void:
	_advance_pending = false
	found_words.clear()
	bonus_words_this_level = 0
	remedy_earned_this_level = 0
	hint_used_this_level = false
	reward_multiplier = 1
	active_powerup_id = ""
	active_powerup_cells.clear()
	level_complete = false
	next_level_button.visible = false
	hint_button.disabled = false

	# Region tuning layers on top of the player's own mode -- never replaces
	# it (see RegionTuning.get_region_puzzle_difficulty).
	var stage: Dictionary = Stages.get_stage(playing_level)
	playing_game_index = clampi(playing_game_index, 0, maxi(0, stage["games"].size() - 1))
	var game: Dictionary = stage["games"][playing_game_index]
	_refresh_stage_header(stage)
	_refresh_mastery(stage)
	var region_id := RegionTuning.region_id_for_level(playing_level)
	var region: Dictionary = Regions.get_region_by_id(region_id)
	AudioManager.play_region_ambience(str(region.get("ambient_theme_key", region_id)))
	var difficulty := RegionTuning.get_region_puzzle_difficulty(playing_level, MODE, region_id)
	difficulty = RegionTuning.apply_region_difficulty_bias(difficulty, game.get("difficulty_override", {}))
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
	var word_request := {
		"tier": MODE,
		"level": playing_level,
		"count": target_count + bonus_count,
		"max_length": max_word_length,
		"max_length_fallback": int(difficulty["grid_size"]),
		"minimum_count": target_count,
		"bias": category_bias,
	}
	for key in game.get("word_source", {}):
		word_request[key] = game["word_source"][key]
	var excluded: Array = word_request.get("exclude_words", []).duplicate()
	excluded.append_array(puzzle.get("target_words", []))
	excluded.append_array(puzzle.get("bonus_words", []))
	word_request["exclude_words"] = excluded
	var result := CategoryLoader.get_puzzle_words(word_request)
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
	_update_status("Find the words! · %s board" % str(difficulty.get("board_shape", "rectangle")).capitalize())
	_rebuild_board()
	_rebuild_word_list()
	category_label.text = result["category"]
	stage_progress_label.tooltip_text = "Level %d · %s" % [playing_level, region["name"]]
	_refresh_goal_summary()
	$Margin/Scroll.set_deferred("scroll_horizontal", 0)
	$Margin/Scroll.set_deferred("scroll_vertical", 0)

func _rebuild_board() -> void:
	if board_view:
		board_container.remove_child(board_frame)
		board_frame.queue_free()
	board_frame = PanelContainer.new()
	board_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	board_frame.add_theme_stylebox_override("panel", visual_theme.panel_style())
	board_frame.add_to_group("onboarding_anchor_play_basics")
	board_container.add_child(board_frame)
	board_container.move_child(board_frame, 0)
	board_view = preload("res://scenes/puzzle_board_view.tscn").instantiate()
	board_view.word_selected.connect(_on_word_selected)
	board_frame.add_child(board_view)
	board_view.setup(puzzle["grid"], visual_theme.tiles)
	_resize_board_for_viewport()

## Matches the original's `.glass-panel.ws-game-board-panel` -- a translucent
## panel with a soft border and drop shadow, padded more generously around
## sparse (small) boards -- while keeping this region's own surface/accent
## hue and corner shape, since region theming stays per-level.
func _board_panel_style(mobile: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(visual_theme.surface_color, 0.85)
	style.set_border_width_all(1)
	style.border_color = Color(visual_theme.accent_color, 0.5)
	style.set_corner_radius_all(visual_theme.corner_radius)
	style.shadow_color = Color(0, 0, 0, 0.2)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 6)
	var grid_size: int = board_view.grid_size if board_view != null else 0
	var padding: int = UiTokens.SPACE["md"]
	if mobile:
		padding = 22
	elif grid_size > 0 and grid_size <= 4:
		padding = 48
	elif grid_size <= 5:
		padding = 38
	elif grid_size <= 6:
		padding = 28
	style.set_content_margin_all(padding)
	return style

func _on_viewport_size_changed() -> void:
	_apply_background_for_viewport()
	_resize_board_for_viewport()

func _resize_board_for_viewport() -> void:
	if board_view == null:
		return
	var viewport_size := size if size.x > 0.0 and size.y > 0.0 else get_viewport_rect().size
	var mobile := viewport_size.x < 760.0
	if summary_details != null:
		summary_details.vertical = mobile
	var has_toolkit := get_viewport_rect().size.x >= 1100.0
	new_puzzle_button.visible = not has_toolkit
	hint_button.visible = not has_toolkit
	board_container.vertical = mobile
	var sidebar := $Margin/Scroll/VBox/HBox/SidebarCard
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_SHRINK_BEGIN
	sidebar.custom_minimum_size.x = 0 if mobile else 292
	board_container.add_theme_constant_override("separation", UiTokens.SPACE["md"] if mobile else UiTokens.GRID_GUTTER)
	for edge in ["left", "right", "top", "bottom"]:
		$Margin.add_theme_constant_override("margin_%s" % edge, UiTokens.SPACE["md"] if mobile else (40 if edge in ["left", "right"] else 20))
	word_list.columns = 1
	bonus_word_list.columns = 1
	category_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	category_label.add_theme_font_size_override("font_size", 28 if mobile else 36)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if mobile else Control.SIZE_EXPAND_FILL
	board_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board_view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	board_frame.add_theme_stylebox_override("panel", _board_panel_style(mobile))
	var available_width := maxf(180.0, viewport_size.x - (48.0 if mobile else 460.0))
	var header_height := clampf(summary_card.size.y, 180.0, 360.0) if summary_card != null else 260.0
	var available_height := maxf(240.0, viewport_size.y - header_height - 100.0)
	var side := minf(760.0, available_width if mobile else minf(available_width, available_height))
	var physical_size := Vector2(DisplayServer.window_get_size())
	var pixel_scale := maxf(1.0, physical_size.x / maxf(viewport_size.x, 1.0))
	board_view.resize_board(side, pixel_scale)

func _apply_background_for_viewport() -> void:
	if visual_theme != null:
		var viewport_size := get_viewport_rect().size
		var physical_size := Vector2(DisplayServer.window_get_size())
		var pixel_scale := maxf(physical_size.x / maxf(viewport_size.x, 1.0), physical_size.y / maxf(viewport_size.y, 1.0))
		var path := "res://assets/backgrounds/playing-portrait.webp" if viewport_size.x < viewport_size.y else "res://assets/backgrounds/playing-landscape.webp"
		if background.texture == null or background.texture.resource_path != path:
			background.texture = load(path) as Texture2D
		var dark_mode := ThemeTokens.resolve_theme_name(str(GameState.data.get("theme_mode", "system"))) == "midnight"
		background.modulate = Color(0.8, 0.8, 0.8, 1)

func _apply_region_surfaces() -> void:
	_build_summary_card()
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
	for label in [category_label, seeds_label, status_label, stage_progress_label]:
		label.modulate = Color.WHITE
		label.add_theme_color_override("font_color", Color.WHITE if bool(GameState.data.get("high_contrast", false)) else Color("b8cfb3"))
	for label in [seeds_label, status_label, stage_progress_label, mastery_label]:
		label.add_theme_font_override("font", AppFonts.body(500))
	category_label.add_theme_color_override("font_color", Color("91b599"))
	seeds_label.add_theme_color_override("font_color", Color("f4d27b"))
	var sidebar := $Margin/Scroll/VBox/HBox/SidebarCard
	sidebar.custom_minimum_size.x = 280
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_stylebox_override("panel", _summary_style(Color(0.102, 0.141, 0.129, 0.76), Color("405747"), UiTokens.RADIUS["xl"], 0))
	word_list.add_theme_constant_override("v_separation", UiTokens.SPACE["sm"])
	bonus_word_list.add_theme_constant_override("v_separation", UiTokens.SPACE["sm"])
	word_list.get_parent().get_node("WordsHeader").text = "Found Words"
	bonus_word_list.get_parent().get_node("BonusWordsHeader").text = "✦ Bonus discoveries"
	for header in [word_list.get_parent().get_node("WordsHeader"), bonus_word_list.get_parent().get_node("BonusWordsHeader")]:
		header.add_theme_color_override("font_color", Color.WHITE if bool(GameState.data.get("high_contrast", false)) else Color("9fbea1"))
		header.add_theme_font_override("font", AppFonts.headline(700))
		header.add_theme_font_size_override("font_size", 20)
	for control_button in [new_puzzle_button, hint_button]:
		control_button.add_theme_font_override("font", AppFonts.body(600))
		control_button.custom_minimum_size.y = 44
	for primary_button in [next_level_button, mastery_claim_button]:
		primary_button.add_theme_font_override("font", AppFonts.headline(800))
		primary_button.custom_minimum_size.y = 44

func _rebuild_word_list() -> void:
	for child in word_list.get_children():
		word_list.remove_child(child)
		child.queue_free()
	word_labels.clear()
	for word in puzzle["target_words"]:
		var label := Label.new()
		label.text = word
		label.tooltip_text = "Target word: %s. Not found." % word
		if bool(GameState.data.get("large_text", false)):
			label.add_theme_font_size_override("font_size", 22)
		_apply_reading_style(label, 22)
		_style_word_card(label)
		word_list.add_child(label)
		word_labels[word] = label

	for child in bonus_word_list.get_children():
		bonus_word_list.remove_child(child)
		child.queue_free()
	bonus_word_labels.clear()
	for word in puzzle["bonus_words"]:
		var label := Label.new()
		label.text = word
		label.tooltip_text = "Bonus word candidate: %s." % word
		label.modulate = Color.WHITE
		if bool(GameState.data.get("large_text", false)):
			label.add_theme_font_size_override("font_size", 22)
		_apply_reading_style(label, 22)
		_style_word_card(label, true)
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
			_style_word_card_found(word_labels[found_word], color)
		_check_achievements()
		if target_words.all(func(target): return found_words.has(target)):
			_complete_level()
		_refresh_goal_summary()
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
		if not bonus_word_labels.has(found_word):
			var label := Label.new()
			_apply_reading_style(label, 22)
			_style_word_card(label, true)
			bonus_word_list.add_child(label)
			bonus_word_labels[found_word] = label
		if bonus_word_labels.has(found_word):
			bonus_word_labels[found_word].modulate = Color.WHITE
			bonus_word_labels[found_word].text = "%s %s" % [_completion_mark(), found_word]
			bonus_word_labels[found_word].tooltip_text = "Bonus word found: %s." % found_word
			_style_word_card_found(bonus_word_labels[found_word], Color(BONUS_COLOR))

		bonus_words_this_level += 1
		_refresh_goal_summary()
		if found_word.length() >= 6:
			PresentationBus.emit_event("rare_word_discovered", {"word": found_word})
		GameState.data["bonus_words_found"] = int(GameState.data["bonus_words_found"]) + 1
		GameState.record_field_note_event({ "kind": "bonus_word_found" })
		var bonus_seeds: int = Economy.REWARDS["BONUS_WORD_SEEDS"]
		GameState.data["seeds"] = int(GameState.data.get("seeds", 0)) + bonus_seeds
		var earned_remedy := GardenManager.maybe_earn_remedy_from_bonus_word(found_word)
		var message := "Bonus sprout! %s +%d Seeds" % [found_word, bonus_seeds]
		if earned_remedy:
			remedy_earned_this_level += 1
			message += " · 🌿 +1 Garden Remedy"
		_update_status(message)
		_check_achievements()

func _complete_level() -> void:
	if level_complete:
		return
	level_complete = true
	_advance_pending = true
	Haptics.pulse("level_complete")
	AudioManager.play_event("level-complete")
	AudioManager.play_signature("level-complete")
	var result := LevelFlow.complete_level(playing_level, puzzle["category"], hint_used_this_level, bonus_words_this_level, reward_multiplier, null, playing_game_index)

	# Progression redesign (player-XP layer): the challenge modifier comes
	# from the active Stage game definition. Rank promotion is detected from the
	# XP delta here, after the award is applied, so the old level-driven
	# BotanistRanks ceremony cannot compete with it.
	var region_id := RegionTuning.region_id_for_level(playing_level)
	var stage_game: Dictionary = Stages.get_stage(playing_level)["games"][playing_game_index]
	var old_xp := int(GameState.data.get("xp", 0))
	var xp_earned := PlayerProgression.calculate_xp({
		"bonus_words": bonus_words_this_level,
		"no_hint": not hint_used_this_level,
		"seed_discoveries": remedy_earned_this_level,
	}, float(stage_game.get("xp_multiplier", 1.0)), region_id)
	GameState.data["xp"] = int(GameState.data.get("xp", 0)) + xp_earned
	LevelFlow.queue_xp_promotion(old_xp, int(GameState.data["xp"]))

	var messages: Array = ["🎉 Triumph! %s complete. +%d Seeds" % ["Stage" if result["stage_complete"] else "Game %d" % (playing_game_index + 1), result["seeds_earned"]]]
	var presentation_events: Array = []
	for promotion in LevelFlow.promotion_queue:
		presentation_events.append({"kind": "rank-promotion", "promotion": promotion})
	for milestone_event in LevelFlow.milestone_queue:
		presentation_events.append(milestone_event.duplicate(true))
	_check_achievements()
	presentation_events.push_front({
		"kind": "level-complete",
		"level": playing_level,
		"stage_complete": result["stage_complete"],
		"game_index": playing_game_index,
		"game_count": Stages.get_stage(playing_level)["games"].size(),
		"seeds_earned": result["seeds_earned"],
		"bonus_words": bonus_words_this_level,
	})
	presentation_events.append({
		"kind": "xp-award",
		"xp_earned": xp_earned,
		"total_xp": int(GameState.data["xp"]),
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
	_refresh_mastery(Stages.get_stage(playing_level))
	_refresh_stage_header(Stages.get_stage(playing_level))
	if not result["stage_complete"]:
		next_level_button.text = "Next Game ▶"
	else:
		next_level_button.text = "Next Level ▶"

	# The single highest-value save checkpoint: covers seeds, completed
	# levels, frontier, and every stat LevelFlow just updated. GameState's own
	# NOTIFICATION_WM_CLOSE_REQUEST/APPLICATION_PAUSED handler is the safety
	# net for everything that happens between completions (garden actions,
	# settings, purchases).
	GameState.save_data()

func _on_presentation_finished(event_name: String, _payload: Dictionary) -> void:
	if event_name == "presentation_sequence_finished" and _advance_pending:
		_advance_after_presentation.call_deferred()

func _advance_after_presentation() -> void:
	if _advance_pending:
		_on_next_level_pressed()

func _on_next_level_pressed() -> void:
	var stage := Stages.get_stage(playing_level)
	var progress := GameState.get_stage_progress(playing_level)
	if not stage["games"].is_empty() and not Stages.all_required_games_completed(stage, progress["games_completed"]):
		for index in range(stage["games"].size()):
			if bool(stage["games"][index].get("required", true)) and not progress["games_completed"].has(index):
				playing_game_index = index
				_generate()
				return
	playing_level = int(GameState.data["highest_unlocked_level"])
	playing_game_index = Stages.next_required_game_index(Stages.get_stage(playing_level), GameState.get_stage_progress(playing_level)["games_completed"])
	_generate()

func _on_hint_pressed() -> void:
	if board_view == null or level_complete or hint_used_this_level:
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
		GameState.data["powerups_used"] = int(GameState.data["powerups_used"]) + 1
		GameState.record_field_note_event({ "kind": "powerup_used" })
		AudioManager.play_event("hint-used")
		Haptics.pulse("hint")
		_update_status("Hint: follow the highlighted path for %s" % word)
		return

func _refresh_stage_header(stage: Dictionary) -> void:
	var completed: Array = GameState.get_stage_progress(playing_level)["games_completed"]
	var remaining := 0
	for index in range(stage["games"].size()):
		if bool(stage["games"][index].get("required", true)) and not completed.has(index):
			remaining += 1
	# Older saves can have an unlocked next level without a StageProgress
	# entry. Replaying must not imply that an existing unlock is still gated.
	if int(GameState.data.get("highest_unlocked_level", 1)) > playing_level:
		remaining = 0
	stage_progress_label.visible = true
	stage_progress_label.add_theme_font_size_override("font_size", 18)
	stage_progress_label.text = "%d %s remaining until Level %d · Game %d of %d" % [remaining, "game" if remaining == 1 else "games", playing_level + 1, playing_game_index + 1, stage["games"].size()]
	if remaining == 0:
		stage_progress_label.text = "0 games remaining until Level %d · Unlocked" % (playing_level + 1)

func _refresh_mastery(stage: Dictionary) -> void:
	var authored_stage: bool = stage["games"].size() > 1
	mastery_label.visible = authored_stage
	mastery_claim_button.visible = false
	if not authored_stage:
		return
	var progress := GameState.get_stage_progress(playing_level)
	var mastery := Mastery.compute_mastery(stage, progress)
	var stars := int(mastery["stars"])
	var star_copy: String = "★".repeat(stars) + "☆".repeat(5 - stars)
	mastery_label.text = "Mastery  %s  (%d%%)" % [star_copy, round(float(mastery["ratio"]) * 100.0)]
	mastery_label.tooltip_text = "Complete every required game to fully master this stage."
	var claim_key := "%d:mastery-5star" % playing_level
	if bool(mastery["fully_mastered"]) and not progress["claimed_rewards"].has(claim_key):
		mastery_claim_button.visible = true
		mastery_claim_button.text = "Claim mastery reward · +50 Seeds"

func _on_mastery_claim_pressed() -> void:
	var progress := GameState.get_stage_progress(playing_level)
	var result: Variant = Mastery.claim_mastery_reward(progress, str(playing_level), "mastery-5star", 50)
	if result == null:
		_refresh_mastery(Stages.get_stage(playing_level))
		return
	GameState.data["stage_progress"][str(playing_level)] = result["state"]
	GameState.data["seeds"] = int(GameState.data.get("seeds", 0)) + int(result["reward"])
	GameState.save_data()
	_update_status("🌟 Mastery reward claimed! +%d Seeds" % int(result["reward"]))
	_refresh_mastery(Stages.get_stage(playing_level))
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
	playing_game_index = Stages.next_required_game_index(Stages.get_stage(level), GameState.get_stage_progress(level)["games_completed"])
	_generate()

## Public entry points for the shell's ContextSidebar toolkit.
func activate_hint() -> void:
	_on_hint_pressed()

func activate_powerup(powerup_id: String) -> bool:
	if powerup_id == "single-letter-sprout":
		_on_hint_pressed()
		return true
	if level_complete or board_view == null or not Powerups.POWERUP_DEFINITIONS.has(powerup_id):
		return false
	if powerup_id in ["super-root", "bioluminescent-compass"] and _first_unfound_target_path().is_empty():
		_update_status("No unfound target is available for this tool.")
		return false
	if powerup_id == "flora-spectrometer" and _unfound_target_starts().is_empty():
		_update_status("No unfound target starts are available for this tool.")
		return false
	if active_powerup_id == powerup_id:
		_update_status("%s is already active." % Powerups.POWERUP_DEFINITIONS[powerup_id]["title"])
		return false
	var inventory := Powerups.normalize_inventory(GameState.data.get("powerup_inventory"))
	var consumed := Powerups.consume_charge(inventory, powerup_id)
	if not bool(consumed["consumed"]):
		_update_status("No %s charges available." % Powerups.POWERUP_DEFINITIONS[powerup_id]["title"])
		return false
	GameState.data["powerup_inventory"] = consumed["inventory"]
	GameState.data["powerups_used"] = int(GameState.data.get("powerups_used", 0)) + 1
	GameState.record_field_note_event({ "kind": "powerup_used" })
	active_powerup_id = powerup_id
	match powerup_id:
		"lumina-cyclone":
			for word in puzzle.get("placements", {}):
				var placement: Dictionary = puzzle["placements"][word]
				placement["col"] = board_view.grid_size - 1 - int(placement.get("col", 0))
				placement["row"] = board_view.grid_size - 1 - int(placement.get("row", 0))
				placement["dc"] = -int(placement.get("dc", 0))
				placement["dr"] = -int(placement.get("dr", 0))
				puzzle["placements"][word] = placement
			var rotated := board_view.rotate_board()
			puzzle["grid"] = rotated["grid"]
			for entry in rotated["found_paths"]:
				found_words[str(entry["word"])] = str(entry["word"])
			_update_status("Lumina Cyclone: the board has been reoriented.")
			_clear_powerup_state()
		"super-root":
			var target_path := _first_unfound_target_path()
			if target_path.is_empty():
				_clear_powerup_state()
				return false
			_on_word_selected(_word_for_path(target_path), target_path)
			_clear_powerup_state()
		"bioluminescent-compass":
			var compass_path := _first_unfound_target_path()
			if compass_path.is_empty():
				_clear_powerup_state()
				return false
			active_powerup_cells = compass_path.duplicate()
			board_view.show_powerup_cells(active_powerup_cells, Color("7ee7ff"), "hint")
			_update_status("Bioluminescent Compass: follow the cyan trail.")
			_clear_powerup_later(4.0)
		"flora-spectrometer":
			active_powerup_cells = _unfound_target_starts()
			board_view.show_powerup_cells(active_powerup_cells, Color("dca7ff"), "hint")
			_update_status("Flora Spectrometer: starting cells are highlighted.")
			_clear_powerup_later(4.0)
		"nitrogen-booster":
			reward_multiplier = 2
			_update_status("Nitrogen Booster active: double Seeds on completion.")
		"_":
			_clear_powerup_state()
			return false
	AudioManager.play_event("powerup-used")
	Haptics.pulse("powerup_used")
	GameState.save_data()
	return true

func _first_unfound_target_path() -> Array:
	for target in puzzle.get("target_words", []):
		var word := str(target)
		if not found_words.has(word):
			var path := _path_for_word(word)
			if not path.is_empty():
				return path
	return []

func _unfound_target_starts() -> Array:
	var starts: Array = []
	for target in puzzle.get("target_words", []):
		var word := str(target)
		if not found_words.has(word):
			var path := _path_for_word(word)
			if not path.is_empty():
				starts.append(path.front())
	return starts

func _word_for_path(path: Array) -> String:
	var word := ""
	for cell in path:
		word += str(puzzle["grid"][cell.y][cell.x])
	return word

func _clear_powerup_later(seconds: float) -> void:
	get_tree().create_timer(seconds).timeout.connect(_clear_powerup_state, CONNECT_ONE_SHOT)

func _clear_powerup_state() -> void:
	if board_view != null and not active_powerup_cells.is_empty():
		board_view.clear_powerup_cells(active_powerup_cells)
	active_powerup_cells.clear()
	active_powerup_id = ""

func restart() -> void:
	_generate()

func _check_achievements() -> void:
	var newly_unlocked: Array = GameState.check_for_new_achievements()
	for achievement_id in newly_unlocked:
		var achievement: Variant = Achievements.get_achievement_by_id(achievement_id)
		if achievement != null:
			AudioManager.play_event("achievement-unlocked")
			PresentationBus.emit_event("achievement_unlocked", {"achievement": achievement})
			_update_status("🏆 Achievement unlocked: %s!" % achievement["name"])

func _update_status(message: String) -> void:
	_refresh_goal_summary()
	status_label.text = message
	status_label.tooltip_text = "Game status: %s" % message
	seeds_label.text = "🌰 %d Seeds   🌿 %d Remedy" % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
	seeds_label.tooltip_text = "Inventory: %d seeds and %d garden remedies." % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
