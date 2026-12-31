extends Control

signal header_context_changed(context: Dictionary)
signal field_kit_requested(slot_index: int)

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
@onready var word_columns: BoxContainer = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordColumns
@onready var words_header: Label = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordColumns/FoundColumn/WordsHeader
@onready var word_list: GridContainer = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordColumns/FoundColumn/WordList
@onready var bonus_words_header: Label = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordColumns/BonusColumn/BonusWordsHeader
@onready var bonus_word_list: HFlowContainer = $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordColumns/BonusColumn/BonusWordList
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
const GLASS_BLUR := preload("res://scripts/glass_blur.gd")
const LOADOUT_SCENE := preload("res://scenes/garden_boost_loadout.tscn")

# From the original WordSprout's src/constants.ts (HIGHLIGHT_COLORS).
const TARGET_COLORS := [
	"#74c365", "#a4f792", "#4a9b3e", "#89da79",
	"#9b5de5", "#c49dff", "#dab9ff", "#b185e0",
]
const BONUS_COLOR := "#d99222"
const TARGET_FOUND_COLORS := ["#39a85a", "#56c96d", "#2f8f4b"]
const WORD_ROWS_BEFORE_SPLIT := 6
const IDLE_STATUS_TEXT := "Swipe across adjacent tiles"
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
var percent_label: Label
var summary_details: BoxContainer
var _compact_word_cards := false
var board_column: VBoxContainer
var boost_loadout: GardenBoostLoadout
var reset_selection_button: Button
var status_row: HBoxContainer
var mobile_board_header: PanelContainer
var mobile_board_category: Label
var mobile_board_target_count: Label
var mobile_board_bonus_count: Label

func _update_word_list_columns(viewport_width: float) -> void:
	var can_split := viewport_width >= 430.0
	word_list.columns = 2 if can_split and word_list.get_child_count() > WORD_ROWS_BEFORE_SPLIT else 1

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
	style.shadow_color = GLASS_BLUR.SHADOW_COLOR
	style.shadow_size = 8
	return style

func _build_summary_card() -> void:
	if summary_card != null:
		return
	summary_card = PanelContainer.new()
	summary_card.name = "SummaryCard"
	var summary_style := StyleBoxFlat.new()
	summary_style.bg_color = GLASS_BLUR.PANEL_COLOR
	summary_style.border_color = GLASS_BLUR.BORDER_COLOR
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
	GLASS_BLUR.apply(summary_card)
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
	goal_label.add_theme_font_size_override("font_size", 13)
	goal_label.add_theme_color_override("font_color", Color("9fbea1"))
	goal_count_label = Label.new()
	goal_count_label.add_theme_font_override("font", AppFonts.headline(800))
	goal_count_label.add_theme_font_size_override("font_size", 22)
	goal_count_label.add_theme_color_override("font_color", Color("f2fff0"))
	goal_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent_label = Label.new()
	percent_label.add_theme_font_override("font", AppFonts.body(600))
	percent_label.add_theme_font_size_override("font_size", 12)
	percent_label.add_theme_color_override("font_color", Color("9fbea1"))
	percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Relocated into the word panel instead of the collapsed hero card --
	# the reference design surfaces target progress next to the word list,
	# with a leaf badge + title/subtitle on the left and the fraction on the
	# right, matching the reference's "Target Words · 8/24" header block.
	var found_column := words_header.get_parent()
	var header_index := words_header.get_index()
	var title_column := VBoxContainer.new()
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_column.add_theme_constant_override("separation", 2)
	words_header.reparent(title_column)
	title_column.add_child(goal_label)
	var count_column := VBoxContainer.new()
	count_column.add_theme_constant_override("separation", 0)
	count_column.add_child(goal_count_label)
	count_column.add_child(percent_label)
	var words_icon := TextureRect.new()
	words_icon.texture = preload("res://assets/navigation/garden.webp")
	words_icon.custom_minimum_size = Vector2(40, 40)
	words_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	words_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var words_header_row := HBoxContainer.new()
	words_header_row.name = "TargetWordsHeaderRow"
	words_header_row.add_theme_constant_override("separation", 10)
	words_header_row.add_child(words_icon)
	words_header_row.add_child(title_column)
	words_header_row.add_child(count_column)
	found_column.add_child(words_header_row)
	found_column.move_child(words_header_row, header_index)
	goal_progress = ProgressBar.new()
	goal_progress.show_percentage = false
	goal_progress.custom_minimum_size.y = 8
	goal_progress.add_theme_stylebox_override("background", _summary_style(Color("18291f"), Color("2c4436"), UiTokens.RADIUS["full"], 0))
	goal_progress.add_theme_stylebox_override("fill", _summary_style(Color("4fdc7a"), Color("4fdc7a"), UiTokens.RADIUS["full"], 0))
	found_column.add_child(goal_progress)
	found_column.move_child(goal_progress, words_header_row.get_index() + 1)
	var bonus_panel := PanelContainer.new()
	bonus_panel.add_theme_stylebox_override("panel", _summary_style(Color(0.45, 0.43, 0.23, 0.24), Color("8b8455"), UiTokens.RADIUS["lg"], UiTokens.SPACE["sm"] + 4))
	GLASS_BLUR.apply(bonus_panel, 0.9)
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
	for node in [seeds_label, mastery_label]:
		node.reparent(details)
		if node is Label:
			node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	seeds_label.hide()
	mastery_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	mastery_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	mastery_claim_button.reparent(column)
	status_row = HBoxContainer.new()
	status_row.name = "StatusStrip"
	status_row.add_theme_constant_override("separation", 10)
	column.add_child(status_row)
	status_label.reparent(status_row)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reset_selection_button = Button.new()
	reset_selection_button.text = "Reset selection"
	reset_selection_button.tooltip_text = "Cancel the current tile selection without changing the board."
	reset_selection_button.pressed.connect(_reset_selection)
	status_row.add_child(reset_selection_button)
	# Category, goal, bonus, and mastery now live in the shared header and word
	# panel. Keep the node for existing contracts, but make the in-page chrome a
	# single quiet status strip instead of a tall summary stack.
	category_label.hide()
	stage_progress_label.hide()
	bonus_panel.hide()
	details.hide()
	mastery_claim_button.hide()
	summary_style.content_margin_top = UiTokens.SPACE["sm"]
	summary_style.content_margin_bottom = UiTokens.SPACE["sm"]
	summary_style.content_margin_left = UiTokens.SPACE["md"]
	summary_style.content_margin_right = UiTokens.SPACE["md"]
	summary_card.add_theme_stylebox_override("panel", summary_style)
	_build_mobile_board_header(parent)

func _build_mobile_board_header(parent: Node) -> void:
	if mobile_board_header != null:
		return
	mobile_board_header = PanelContainer.new()
	mobile_board_header.name = "MobileBoardHeader"
	mobile_board_header.visible = false
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color(0.03, 0.11, 0.08, 0.78)
	header_style.border_color = Color(0.569, 0.678, 0.388, 0.5)
	header_style.set_border_width_all(1)
	header_style.set_corner_radius_all(12)
	header_style.content_margin_left = 10
	header_style.content_margin_right = 10
	header_style.content_margin_top = 6
	header_style.content_margin_bottom = 6
	mobile_board_header.add_theme_stylebox_override("panel", header_style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	mobile_board_header.add_child(row)
	mobile_board_category = Label.new()
	mobile_board_category.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mobile_board_category.clip_text = true
	mobile_board_category.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mobile_board_category.add_theme_font_override("font", AppFonts.headline(700))
	mobile_board_category.add_theme_font_size_override("font_size", 15)
	mobile_board_category.add_theme_color_override("font_color", Color("f2fff0"))
	row.add_child(mobile_board_category)
	var counts := VBoxContainer.new()
	counts.size_flags_horizontal = Control.SIZE_SHRINK_END
	counts.add_theme_constant_override("separation", 1)
	row.add_child(counts)
	mobile_board_target_count = Label.new()
	mobile_board_target_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mobile_board_target_count.add_theme_font_override("font", AppFonts.body(800))
	mobile_board_target_count.add_theme_font_size_override("font_size", 12)
	mobile_board_target_count.add_theme_color_override("font_color", Color("a8e67e"))
	counts.add_child(mobile_board_target_count)
	mobile_board_bonus_count = Label.new()
	mobile_board_bonus_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mobile_board_bonus_count.visible = false
	mobile_board_bonus_count.add_theme_font_override("font", AppFonts.body(800))
	mobile_board_bonus_count.add_theme_font_size_override("font_size", 11)
	mobile_board_bonus_count.add_theme_color_override("font_color", Color("f4d27b"))
	counts.add_child(mobile_board_bonus_count)
	parent.add_child(mobile_board_header)
	parent.move_child(mobile_board_header, 0)

func _refresh_goal_summary() -> void:
	if goal_label == null:
		return
	var targets: Array = puzzle.get("target_words", [])
	var total := targets.size()
	var found := targets.filter(func(word): return found_words.has(word)).size()
	var percent := (float(found) / float(maxi(1, total))) * 100.0
	goal_label.text = "Find all %d target words" % total
	percent_label.text = "%.1f%% Completed" % percent
	goal_count_label.text = "%d / %d" % [found, total]
	goal_progress.max_value = maxi(1, total)
	goal_progress.value = found
	if words_header != null:
		words_header.text = "Target Words"
	# Bonus hints are not a cap on discoveries.
	bonus_goal_label.text = "•  BONUS GOAL   Find extra words for Seeds · %d discovered" % bonus_words_this_level
	var bonus_seeds_earned := bonus_words_this_level * int(Economy.REWARDS["BONUS_WORD_SEEDS"])
	bonus_words_header.text = "• Bonus discoveries (%d) · +%d Seeds earned" % [bonus_word_labels.size(), bonus_seeds_earned]
	if mobile_board_header != null:
		mobile_board_category.text = category_label.text
		mobile_board_target_count.text = "%d / %d words" % [found, total]
		mobile_board_bonus_count.visible = bonus_words_this_level > 0
		mobile_board_bonus_count.text = "+%d bonus" % bonus_words_this_level

## bonus rows read as rounded chips (reference's stadium-shaped pills);
## target rows read as a plain, thin-outlined list -- not a bold button.
func _word_card_style(fill: Color, outline: Color, bonus: bool = false, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(UiTokens.RADIUS["full"] if bonus else 14)
	var horizontal_padding := 14 if bonus else (10 if _compact_word_cards else 16)
	var vertical_padding := 7 if bonus else (5 if _compact_word_cards else 7)
	style.content_margin_left = horizontal_padding
	style.content_margin_right = horizontal_padding
	style.content_margin_top = vertical_padding
	style.content_margin_bottom = vertical_padding
	return style

func _style_word_card(label: Label, bonus: bool = false) -> void:
	var style := _word_card_style(Color(0.07, 0.14, 0.11, 0.6) if not bonus else Color("3a2d16"), Color(Color("4b7868"), 0.4) if not bonus else Color("a87924"), bonus)
	label.add_theme_stylebox_override("normal", style)
	label.add_theme_font_override("font", AppFonts.headline(700))
	label.add_theme_color_override("font_color", Color("ffd77a") if bonus else Color("f2fff0"))
	label.custom_minimum_size.y = 0 if bonus else (48 if _compact_word_cards else 52)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if bonus else Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF if bonus else TextServer.AUTOWRAP_WORD_SMART
	var word_font_size := (16 if _compact_word_cards else 17) if bonus else (20 if _compact_word_cards else 21)
	label.add_theme_font_size_override("font_size", word_font_size + (3 if bool(GameState.data.get("large_text", false)) else 0))
	_apply_reading_style(label, word_font_size)
	if bonus:
		label.text = "• %s" % label.text
	else:
		_add_word_card_length(label)

## Restyles a word card once its word is found. Target rows gain a bright
## green outline and a found checkmark badge in place of the letter-count
## tag; bonus chips (only ever shown once found) get a brighter glow. Neither
## strikes through the word -- the reference keeps found words fully readable.
func _style_word_card_found(label: Label, color: Color, bonus: bool = false) -> void:
	var fill := Color("75470f") if bonus else Color(0.09, 0.32, 0.19, 0.8)
	var outline := Color("ffc34d") if bonus else Color("55e08a")
	var style := _word_card_style(fill, outline, bonus, 1 if bonus else 2)
	style.shadow_color = Color(outline, 0.4)
	style.shadow_size = 10
	if not bonus:
		# Reserve room on the right for the overlaid found checkmark so it
		# doesn't cover the word's last letters (it replaces the length tag).
		style.content_margin_right = 36 if _compact_word_cards else 40
	label.add_theme_stylebox_override("normal", style)
	label.add_theme_color_override("font_color", Color("fff5d6") if bonus else Color("f2fff0"))
	if not bonus:
		for child in label.get_children():
			if child.name == "LengthTag":
				label.remove_child(child)
				child.queue_free()
		_add_word_card_check(label)
	_animate_word_card_found(label)

## Small muted "6L" tag anchored to the row's right edge, matching the
## reference's letter-count readout for not-yet-found target words.
func _add_word_card_length(label: Label) -> void:
	for child in label.get_children():
		if child.name == "LengthTag":
			label.remove_child(child)
			child.queue_free()
	var tag := Label.new()
	tag.name = "LengthTag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.text = "%dL" % label.text.length()
	var tag_font := AppFonts.body(600)
	tag.add_theme_font_override("font", tag_font)
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", Color(0.7, 0.78, 0.72, 0.75))
	tag.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var tag_width: float = tag_font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x
	tag.size = Vector2(tag_width, 16.0)
	tag.position = Vector2(-tag_width - 14.0, -8.0)
	label.add_child(tag)

## Small green circular checkmark badge anchored to a found target row's
## right edge, matching the reference's found-word indicator.
func _add_word_card_check(label: Label) -> void:
	for child in label.get_children():
		if child.name == "FoundCheck":
			label.remove_child(child)
			child.queue_free()
	var badge := PanelContainer.new()
	badge.name = "FoundCheck"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color("3fae5c")
	badge_style.set_corner_radius_all(UiTokens.RADIUS["full"])
	badge_style.content_margin_left = 0
	badge_style.content_margin_right = 0
	badge_style.content_margin_top = 0
	badge_style.content_margin_bottom = 0
	badge.add_theme_stylebox_override("panel", badge_style)
	var check := Label.new()
	check.text = "✓"
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.add_theme_font_size_override("font_size", 14)
	check.add_theme_color_override("font_color", Color.WHITE)
	check.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(check)
	var badge_size := 22.0 if _compact_word_cards else 24.0
	badge.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.size = Vector2.ONE * badge_size
	badge.position = Vector2(-badge_size - 8.0, -badge_size * 0.5)
	label.add_child(badge)

func _wire_word_card_interaction(label: Label, word: String, bonus: bool) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.focus_mode = Control.FOCUS_ALL
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.modulate.a = 0.92
	label.mouse_entered.connect(_animate_word_card_hover.bind(label, true))
	label.mouse_exited.connect(_animate_word_card_hover.bind(label, false))
	label.focus_entered.connect(_animate_word_card_hover.bind(label, true))
	label.focus_exited.connect(_animate_word_card_hover.bind(label, false))
	label.gui_input.connect(_on_word_card_input.bind(label, word, bonus))

func _animate_word_card_hover(label: Label, hovered: bool) -> void:
	if not is_instance_valid(label):
		return
	label.pivot_offset = label.size * 0.5
	if bool(GameState.data.get("reduced_motion", false)):
		label.modulate.a = 1.0 if hovered else 0.92
		return
	var tween := label.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2(1.025, 1.025) if hovered else Vector2.ONE, 0.12)
	tween.tween_property(label, "modulate:a", 1.0 if hovered else 0.92, 0.12)

func _animate_word_card_found(label: Label) -> void:
	if bool(GameState.data.get("reduced_motion", false)):
		return
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(0.92, 0.92)
	var tween := label.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2(1.06, 1.06), 0.16)
	tween.tween_property(label, "scale", Vector2.ONE, 0.12)

var _word_card_press_pos := Vector2.ZERO

func _on_word_card_input(event: InputEvent, label: Label, word: String, bonus: bool) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_word_card_press_pos = event.global_position
			return
		# Treat as a tap only if the finger/pointer didn't drag to scroll.
		if event.global_position.distance_to(_word_card_press_pos) > 12.0:
			return
	elif event is InputEventScreenTouch:
		if event.pressed:
			_word_card_press_pos = event.position
			return
		if event.position.distance_to(_word_card_press_pos) > 12.0:
			return
	elif not (event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_SPACE]):
		return
	label.accept_event()
	_animate_word_card_found(label)
	_update_status("%s · %d letters%s" % [word, word.length(), " · bonus discovery" if bonus else " · target word"])

func _apply_reading_style(label: Label, base_size: int = 0) -> void:
	if bool(GameState.data.get("reading_friendly_text", false)):
		label.add_theme_constant_override("line_spacing", 5)
		if base_size > 0:
			label.add_theme_font_size_override("font_size", base_size + (3 if bool(GameState.data.get("large_text", false)) else 1))

func _ready() -> void:
	# Preserve wheel/touch overflow scrolling without drawing a persistent
	# edge scrollbar over Play (or over the next page after navigation).
	$Margin/Scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	$Margin/Scroll.scroll_deadzone = 12
	bonus_words_header.add_to_group("onboarding_anchor_bonus")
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
	GameState.garden_boost_loadout_changed.connect(_on_loadout_changed)
	_generate()

func get_header_context() -> Dictionary:
	var region := Regions.region_for_level(playing_level)
	var subtitle := "Level %d · %s" % [playing_level, str(region.get("name", "Word garden"))]
	var progress_text := stage_progress_label.text
	var stage: Dictionary = Stages.get_stage(playing_level)
	# Authored (multi-game) stages have a mastery rating -- surface the stars
	# in the header, matching the reference design, instead of the plain
	# games-remaining text. Early, single-game levels keep the fallback.
	if stage["games"].size() > 1:
		var mastery := Mastery.compute_mastery(stage, GameState.get_stage_progress(playing_level))
		var stars := int(mastery["stars"])
		var required_games: int = Stages.required_game_count_for_level(playing_level)
		var game_num: int = mini(playing_game_index + 1, required_games)
		var star_copy := "[color=#f1ca5e]%d/5 stars[/color]" % stars
		subtitle = "Level %d · Game %d/%d · %s" % [playing_level, game_num, required_games, star_copy]
		progress_text = ""
	return {
		"title": str(puzzle.get("category", "PLAY")).to_upper(),
		"subtitle": subtitle,
		"progress": progress_text,
	}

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
	difficulty = Stages.apply_game_tuning(difficulty, game)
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
		"min_length": int(difficulty["min_word_length"]),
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

	visual_theme = PuzzleRegionTheme.for_level(playing_level, str(game.get("visual_theme_key", "")))
	_apply_region_surfaces()
	_apply_background_for_viewport()

	category_label.text = "%s — Level %d — %s" % [result["category"], playing_level, region["name"]]
	category_label.tooltip_text = "Puzzle category %s, level %d, region %s." % [result["category"], playing_level, region["name"]]
	_update_status(IDLE_STATUS_TEXT)
	_rebuild_board()
	_rebuild_word_list()
	category_label.text = result["category"]
	stage_progress_label.tooltip_text = "Level %d · %s" % [playing_level, region["name"]]
	_refresh_goal_summary()
	header_context_changed.emit(get_header_context())
	$Margin/Scroll.set_deferred("scroll_horizontal", 0)
	$Margin/Scroll.set_deferred("scroll_vertical", 0)

func _rebuild_board() -> void:
	if board_view:
		if board_frame.get_parent() != null:
			board_frame.get_parent().remove_child(board_frame)
		board_frame.queue_free()
	board_frame = PanelContainer.new()
	board_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var board_style := visual_theme.panel_style()
	board_style.bg_color.a = 0.94
	board_frame.add_theme_stylebox_override("panel", board_style)
	GLASS_BLUR.add_inner_shadow(board_frame, 12.0)
	board_frame.add_to_group("onboarding_anchor_play_basics")
	if board_column == null:
		board_column = VBoxContainer.new()
		board_column.name = "BoardColumn"
		board_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		board_column.add_theme_constant_override("separation", 10)
		board_container.add_child(board_column)
		board_container.move_child(board_column, 0)
		# Board on top, Garden Boosts below it -- matches the reference layout.
		board_column.add_child(board_frame)
		var boosts_heading_panel := PanelContainer.new()
		boosts_heading_panel.name = "GardenBoostsHeadingPanel"
		boosts_heading_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var heading_style := StyleBoxFlat.new()
		heading_style.bg_color = Color(0.05, 0.12, 0.08, 0.78)
		heading_style.border_color = Color(0.808, 0.925, 0.522, 0.35)
		heading_style.set_border_width_all(1)
		heading_style.set_corner_radius_all(999)
		heading_style.content_margin_left = 10
		heading_style.content_margin_right = 14
		heading_style.content_margin_top = 4
		heading_style.content_margin_bottom = 4
		boosts_heading_panel.add_theme_stylebox_override("panel", heading_style)
		var boosts_heading := HBoxContainer.new()
		boosts_heading.name = "GardenBoostsHeading"
		boosts_heading.add_theme_constant_override("separation", 8)
		var boosts_icon := TextureRect.new()
		boosts_icon.texture = preload("res://assets/navigation/garden.webp")
		boosts_icon.custom_minimum_size = Vector2(22, 22)
		boosts_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		boosts_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		boosts_heading.add_child(boosts_icon)
		var boosts_title := Label.new()
		boosts_title.text = "Garden Boosts"
		boosts_title.add_theme_font_override("font", AppFonts.headline(700))
		boosts_title.add_theme_font_size_override("font_size", 16)
		boosts_title.add_theme_color_override("font_color", Color("f2fff0"))
		boosts_heading.add_child(boosts_title)
		boosts_heading_panel.add_child(boosts_heading)
		board_column.add_child(boosts_heading_panel)
		boost_loadout = LOADOUT_SCENE.instantiate()
		boost_loadout.name = "GardenBoostLoadout"
		boost_loadout.compact_mode = true
		boost_loadout.slot_pressed.connect(_on_play_loadout_pressed)
		board_column.add_child(boost_loadout)
	else:
		board_column.add_child(board_frame)
		board_column.move_child(board_frame, 0)
	_refresh_loadout()
	board_view = preload("res://scenes/puzzle_board_view.tscn").instantiate()
	board_view.word_selected.connect(_on_word_selected)
	board_view.word_classifier = _classify_drag_word
	board_frame.add_child(board_view)
	board_view.setup(puzzle["grid"], visual_theme.tiles)
	_allow_touch_scroll_pass($Margin/Scroll)
	_resize_board_for_viewport()

## Allow vertical touch drags started anywhere outside the puzzle board (on
## cards, buttons, boost slots, or panels) to bubble up to the ScrollContainer.
func _allow_touch_scroll_pass(node: Node) -> void:
	if node == board_view:
		return
	if node is Control and node != $Margin/Scroll and node.mouse_filter == Control.MOUSE_FILTER_STOP:
		node.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		_allow_touch_scroll_pass(child)

func _classify_drag_word(word: String) -> String:
	if word.length() < 2 or not puzzle.has("target_words"):
		return ""
	var upper := word.to_upper()
	var reversed := ""
	for i in range(upper.length() - 1, -1, -1):
		reversed += upper[i]

	var target_words: Array = puzzle.get("target_words", [])
	if target_words.has(upper) or target_words.has(reversed):
		return "target"

	if upper.length() >= WordSelection.MIN_BONUS_WORD_LENGTH:
		var bonus_words: Array = puzzle.get("bonus_words", [])
		if bonus_words.has(upper) or bonus_words.has(reversed):
			return "bonus"
		if CategoryLoader.validate_word(upper) or (reversed != upper and CategoryLoader.validate_word(reversed)):
			return "bonus"

	return ""

## Matches the original's `.glass-panel.ws-game-board-panel` -- a translucent
## panel with a soft border and drop shadow, padded more generously around
## sparse (small) boards -- while keeping this region's own surface/accent
## hue and corner shape, since region theming stays per-level.
## Shared with the height budget in _resize_board_for_viewport so the panel's
## own padding is accounted for there too, not just the inner grid size.
func _board_panel_padding(mobile: bool, grid_size: int) -> int:
	if mobile:
		if grid_size > 0 and grid_size <= 4:
			return 18
		elif grid_size <= 5:
			return 14
		return 10
	elif grid_size > 0 and grid_size <= 4:
		return 48
	elif grid_size <= 5:
		return 38
	elif grid_size <= 6:
		return 28
	return UiTokens.SPACE["md"]

func _board_panel_style(mobile: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	# Keep the play surface visually calm: backdrop foliage belongs around the
	# board, while completion leaves are reserved for the word-list cards.
	style.bg_color = GLASS_BLUR.PANEL_COLOR
	style.set_border_width_all(1)
	style.border_color = GLASS_BLUR.BORDER_COLOR
	style.set_corner_radius_all(visual_theme.corner_radius)
	style.shadow_color = Color(0, 0, 0, 0.2)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 6)
	var grid_size: int = board_view.grid_size if board_view != null else 0
	style.set_content_margin_all(_board_panel_padding(mobile, grid_size))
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
	if mobile_board_header != null:
		mobile_board_header.visible = mobile
	if summary_card != null:
		summary_card.visible = not mobile
	var target_header_row := $Margin/Scroll/VBox/HBox/SidebarCard/Sidebar/SidebarMargin/SidebarBody/WordColumns/FoundColumn.get_node_or_null("TargetWordsHeaderRow")
	if target_header_row != null:
		target_header_row.visible = not mobile
	if goal_progress != null:
		goal_progress.visible = not mobile
	var has_desktop_toolkit := get_viewport_rect().size.x >= 1100.0
	new_puzzle_button.visible = not has_desktop_toolkit
	hint_button.visible = not has_desktop_toolkit
	board_container.vertical = mobile
	var sidebar := $Margin/Scroll/VBox/HBox/SidebarCard
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_SHRINK_BEGIN
	# Target Words and Bonus Discoveries always stack as two full-width
	# sections in the sidebar (matching the reference design), each with its
	# own internal wrapping -- not side-by-side columns sharing a wide panel.
	word_columns.vertical = true
	_compact_word_cards = mobile
	_update_word_list_columns(viewport_size.x)
	if mobile:
		sidebar.custom_minimum_size.x = 0
	else:
		sidebar.custom_minimum_size.x = clampf(viewport_size.x * 0.34, 380.0, 560.0)
	if boost_loadout != null:
		boost_loadout.set_mobile_compact(mobile)
	board_container.add_theme_constant_override("separation", 8 if mobile else UiTokens.GRID_GUTTER)
	if mobile:
		$Margin.add_theme_constant_override("margin_left", 10)
		$Margin.add_theme_constant_override("margin_right", 10)
		$Margin.add_theme_constant_override("margin_top", 8)
		$Margin.add_theme_constant_override("margin_bottom", 10)
	else:
		for edge in ["left", "right", "top", "bottom"]:
			$Margin.add_theme_constant_override("margin_%s" % edge, 40 if edge in ["left", "right"] else 20)
	category_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	category_label.add_theme_font_size_override("font_size", 28 if mobile else 36)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board_view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	board_frame.add_theme_stylebox_override("panel", _board_panel_style(mobile))
	var sidebar_reserve: float = sidebar.custom_minimum_size.x + float(8 if mobile else UiTokens.GRID_GUTTER)
	var available_width := maxf(180.0, viewport_size.x - (20.0 if mobile else sidebar_reserve + 80.0))
	var header_height := maxf(0.0, summary_card.size.y) if (summary_card != null and summary_card.visible) else 0.0
	# The Garden Boost row now sits below the board (see _rebuild_board), so
	# its real height -- not a flat placeholder -- has to come out of the
	# board's height budget or the row gets pushed past the viewport bottom.
	var boost_row_reserve := 0.0
	if boost_loadout != null and boost_loadout.get_child_count() > 0 and board_column != null:
		# The loadout container has no fixed size of its own (a FlowContainer
		# sized by its slots) -- read a slot's explicit custom_minimum_size
		# instead of the container's, which may not have laid out yet.
		var column_separation: float = board_column.get_theme_constant("separation")
		boost_row_reserve = boost_loadout.get_child(0).custom_minimum_size.y + column_separation
		var heading := board_column.get_node_or_null("GardenBoostsHeadingPanel")
		if heading != null:
			heading.visible = not mobile
			if heading.visible:
				boost_row_reserve += heading.get_combined_minimum_size().y + column_separation
	var grid_size_now: int = board_view.grid_size if board_view != null else 0
	var board_panel_padding := float(_board_panel_padding(mobile, grid_size_now)) * 2.0
	# $Margin top+bottom (40, desktop) plus the one VBox gap between the
	# status strip and the board/word-panel row (16).
	var outer_chrome := 56.0
	var available_height := maxf(240.0, viewport_size.y - header_height - boost_row_reserve - board_panel_padding - outer_chrome)
	var side := minf(available_width - board_panel_padding, minf(viewport_size.y * 0.48, 420.0)) if mobile else minf(920.0, minf(available_width, available_height))
	if not mobile and viewport_size.x >= 1100.0:
		side = maxf(side, float(board_view.grid_size) * 30.0)
	var physical_size := Vector2(DisplayServer.window_get_size())
	var pixel_scale := maxf(1.0, physical_size.x / maxf(viewport_size.x, 1.0))
	board_view.resize_board(maxf(180.0, side), pixel_scale)

func _apply_background_for_viewport() -> void:
	if visual_theme != null:
		var viewport_size := get_viewport_rect().size
		var base_path := "res://assets/backgrounds/playing-portrait.webp" if viewport_size.x < viewport_size.y else "res://assets/backgrounds/bg_garden_gate.webp"
		var stretch := get_viewport().get_stretch_transform().get_scale().abs()
		var axis := stretch.max_axis_index()
		var pixel_scale := maxf(stretch[axis], viewport_size.y / 768.0)
		var path := JourneyArtResolution.select_path(base_path, pixel_scale)
		if background.texture == null or background.texture.resource_path != path:
			background.texture = load(path) as Texture2D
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
	sidebar.add_theme_stylebox_override("panel", _summary_style(GLASS_BLUR.PANEL_COLOR, GLASS_BLUR.BORDER_COLOR, UiTokens.RADIUS["xl"], 0))
	GLASS_BLUR.add_inner_shadow(sidebar, 12.0)
	word_list.add_theme_constant_override("v_separation", UiTokens.SPACE["sm"])
	bonus_word_list.add_theme_constant_override("v_separation", UiTokens.SPACE["sm"])
	words_header.text = "Target Words"
	bonus_words_header.text = "• Bonus discoveries"
	words_header.add_theme_color_override("font_color", Color("f2fff0"))
	words_header.add_theme_font_override("font", AppFonts.headline(700))
	words_header.add_theme_font_size_override("font_size", 20)
	bonus_words_header.add_theme_color_override("font_color", Color.WHITE if bool(GameState.data.get("high_contrast", false)) else Color("9fbea1"))
	bonus_words_header.add_theme_font_override("font", AppFonts.headline(700))
	bonus_words_header.add_theme_font_size_override("font_size", 20)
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
		_wire_word_card_interaction(label, word, false)
		word_list.add_child(label)
		word_labels[word] = label
	words_header.text = "Target Words"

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
		_wire_word_card_interaction(label, word, true)
		bonus_word_list.add_child(label)
		bonus_word_labels[word] = label
	var viewport_width := size.x if size.x > 0.0 else get_viewport_rect().size.x
	_update_word_list_columns(viewport_width)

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
		board_view.reject_path(path, kind == "already-found")
		if word.length() > 1:
			_update_status("Already found" if kind == "already-found" else "Not a recognized word")
			_return_to_idle_status()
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
		var palette: Array = COLOR_BLIND_SAFE_TARGET_COLORS if bool(GameState.data.get("color_blind_safe", false)) else TARGET_FOUND_COLORS
		var color := Color(palette[found_words.size() % palette.size()])
		board_view.add_found_path(found_word, path, color, "target")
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
			# The leaf, glow, and fine strike already communicate completion. Keeping
			# the label to the word alone prevents a leading check from forcing a
			# second line in the compact multi-column layout.
			word_labels[found_word].text = found_word
			word_labels[found_word].tooltip_text = "Target word found: %s." % found_word
			_style_word_card_found(word_labels[found_word], color, false)
		_check_achievements()
		if target_words.all(func(target): return found_words.has(target)):
			_complete_level()
		_refresh_goal_summary()
		if not level_complete:
			_update_status("Target word found")
			_return_to_idle_status()
	elif kind == "bonus-found":
		AudioManager.play_event("bonus-found")
		Haptics.pulse("bonus_word")
		found_words[found_word] = found_word
		board_view.add_found_path(found_word, path, Color(BONUS_COLOR), "bonus")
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
			_wire_word_card_interaction(label, found_word, true)
			bonus_word_list.add_child(label)
			bonus_word_labels[found_word] = label
			_update_word_list_columns(size.x if size.x > 0.0 else get_viewport_rect().size.x)
		if bonus_word_labels.has(found_word):
			bonus_word_labels[found_word].modulate = Color.WHITE
			bonus_word_labels[found_word].text = "• %s" % found_word
			bonus_word_labels[found_word].tooltip_text = "Bonus word found: %s." % found_word
			_style_word_card_found(bonus_word_labels[found_word], Color(BONUS_COLOR), true)

		bonus_words_this_level += 1
		_refresh_goal_summary()
		if found_word.length() >= 6:
			PresentationBus.emit_event("rare_word_discovered", {"word": found_word})
		GameState.data["bonus_words_found"] = int(GameState.data["bonus_words_found"]) + 1
		GameState.record_field_note_event({ "kind": "bonus_word_found" })
		var bonus_seeds: int = Economy.REWARDS["BONUS_WORD_SEEDS"]
		GameState.data["seeds"] = int(GameState.data.get("seeds", 0)) + bonus_seeds
		var earned_remedy := GardenManager.maybe_earn_remedy_from_bonus_word(found_word)
		var message := "Bonus discovery · +%d Seeds" % bonus_seeds
		if earned_remedy:
			remedy_earned_this_level += 1
			message += " · 🌿 +1 Garden Remedy"
		_update_status(message)
		_return_to_idle_status()
		_check_achievements()

func _complete_level() -> void:
	if level_complete:
		return
	level_complete = true
	_advance_pending = true
	Haptics.pulse("level_complete")
	AudioManager.play_event("level-complete")
	AudioManager.play_signature("level-complete")
	if board_view != null:
		board_view.play_completion_flourish(playing_level)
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

	var messages: Array = ["Triumph! %s complete. +%d Seeds" % ["Stage" if result["stage_complete"] else "Game %d" % (playing_game_index + 1), result["seeds_earned"]]]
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
	stage_progress_label.visible = false
	stage_progress_label.add_theme_font_size_override("font_size", 18)
	stage_progress_label.text = "%d %s remaining until Level %d · Game %d of %d" % [remaining, "game" if remaining == 1 else "games", playing_level + 1, playing_game_index + 1, stage["games"].size()]
	if remaining == 0:
		stage_progress_label.text = "0 games remaining until Level %d · Unlocked" % (playing_level + 1)

func _refresh_mastery(stage: Dictionary) -> void:
	var authored_stage: bool = stage["games"].size() > 1
	mastery_label.visible = false
	mastery_claim_button.visible = false
	if not authored_stage:
		return
	var progress := GameState.get_stage_progress(playing_level)
	var mastery := Mastery.compute_mastery(stage, progress)
	var stars := int(mastery["stars"])
	var star_copy: String = "%d/5" % stars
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

func _on_play_loadout_pressed(slot_index: int, boost_id: String) -> void:
	if boost_id.is_empty():
		field_kit_requested.emit(slot_index)
		return
	if boost_id == "single-letter-sprout":
		activate_hint()
	else:
		activate_powerup(boost_id)
	_refresh_loadout()

func _on_loadout_changed(_loadout: Array) -> void:
	_refresh_loadout()

func _refresh_loadout() -> void:
	if boost_loadout == null:
		return
	boost_loadout.refresh(GameState.get_garden_boost_loadout(), Powerups.normalize_inventory(GameState.data.get("powerup_inventory")))

func _reset_selection() -> void:
	if board_view != null:
		board_view.cancel_selection()
	_update_status(IDLE_STATUS_TEXT)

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
			_update_status("Achievement unlocked: %s!" % achievement["name"])

## Reference design shows a clean board with no idle strip -- fade the status
## row out at true idle (no message, no active boost) and back in for any
## event feedback, without collapsing its layout space (avoids a board jump).
func _set_status_strip_idle(idle: bool) -> void:
	if summary_card == null:
		return
	# Fade the whole card (border included), not just its label -- status_row
	# is the card's only visible content now, so a label-only fade would leave
	# an empty outlined bar floating above the board.
	var target_alpha := 0.0 if idle else 1.0
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE if idle else Control.MOUSE_FILTER_PASS
	if bool(GameState.data.get("reduced_motion", false)):
		summary_card.modulate.a = target_alpha
		return
	var tween := summary_card.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(summary_card, "modulate:a", target_alpha, 0.25)

func _update_status(message: String) -> void:
	_refresh_goal_summary()
	var status_message := message
	if not active_powerup_id.is_empty() and not message.contains("Active"):
		status_message += " · Active: %s" % str(Powerups.POWERUP_DEFINITIONS[active_powerup_id]["short_label"])
	status_label.text = status_message
	status_label.tooltip_text = "Game status: %s" % message
	seeds_label.text = "🌰 %d Seeds   🌿 %d Remedy" % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
	seeds_label.tooltip_text = "Inventory: %d seeds and %d garden remedies." % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
	_set_status_strip_idle(message == IDLE_STATUS_TEXT and active_powerup_id.is_empty())
	if not bool(GameState.data.get("reduced_motion", false)):
		status_label.pivot_offset = status_label.size * 0.5
		status_label.modulate.a = 0.45
		status_label.scale = Vector2(0.985, 0.985)
		var tween := status_label.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(status_label, "modulate:a", 1.0, 0.18)
		tween.tween_property(status_label, "scale", Vector2.ONE, 0.18)

func _return_to_idle_status() -> void:
	get_tree().create_timer(2.2).timeout.connect(func():
		if not level_complete and (board_view == null or not board_view.selecting):
			_update_status(IDLE_STATUS_TEXT)
	, CONNECT_ONE_SHOT)
