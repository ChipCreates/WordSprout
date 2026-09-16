extends PanelContainer

## Godot equivalent of the original WordSprout's ContextSidebar.tsx: a
## persistent profile/rank block, a Play-tab tactical toolkit, and a
## persistent Field Notes list (matching the original's own FieldNotesPanel
## placement -- always visible in the sidebar, not tab-gated). The Found
## Words panel stays where it already works, inside puzzle.tscn.

const AVATAR_SHEET := preload("res://assets/avatars/botanist-guardians-sprite.png")
const AVATAR_COLUMNS := 5
const AVATAR_ROWS := 2

@onready var avatar: TextureRect = $Margin/Column/ProfileBlock/Avatar
@onready var rank_title_label: Label = $Margin/Column/ProfileBlock/RankTitle
@onready var level_label: Label = $Margin/Column/ProfileBlock/LevelLabel
@onready var rank_progress: ProgressBar = $Margin/Column/ProfileBlock/RankProgress
@onready var toolkit_section: VBoxContainer = $Margin/Column/ToolkitSection
@onready var toolkit_grid: GridContainer = $Margin/Column/ToolkitSection/ToolkitGrid
@onready var restart_button: Button = $Margin/Column/ToolkitSection/RestartButton
@onready var expedition_label: Label = $Margin/Column/FieldNotesSection/FieldNotesHeading/ExpeditionLabel
@onready var field_notes_list: VBoxContainer = $Margin/Column/FieldNotesSection/FieldNotesList

var _play_instance: Control
var _toolkit_buttons: Dictionary = {}
var _hint_button: Button
var _rank_detail_label: Label

func _ready() -> void:
	_style_original_profile()
	restart_button.pressed.connect(func():
		if _play_instance:
			_play_instance.restart())
	for powerup_id in Powerups.POWERUP_IDS:
		var definition: Dictionary = Powerups.POWERUP_DEFINITIONS[powerup_id]
		var button := _build_toolkit_button(definition)
		toolkit_grid.add_child(button)
		_toolkit_buttons[powerup_id] = button
		button.pressed.connect(_on_toolkit_pressed.bind(powerup_id))
	_hint_button = _toolkit_buttons["single-letter-sprout"]
	refresh_profile()
	refresh_toolkit()
	refresh_field_notes()

func set_play_instance(instance: Control) -> void:
	_play_instance = instance

func set_active_tab(tab_id: String) -> void:
	toolkit_section.visible = (tab_id == "play")
	if tab_id == "play":
		refresh_toolkit()

func refresh_profile() -> void:
	var level: int = int(GameState.data.get("highest_unlocked_level", 1))
	var xp: int = int(GameState.data.get("xp", 0))
	var rank: Dictionary = PlayerProgression.get_rank(xp)
	var rank_index: int = PlayerProgression.RANKS.find(rank)
	# The current sprite sheet has ten legacy frames; keep the new ladder
	# visually stable until dedicated rank art is authored.
	var avatar_index: int = clampi(rank_index, 0, AVATAR_COLUMNS * AVATAR_ROWS - 1)
	var cell_w := AVATAR_SHEET.get_width() / float(AVATAR_COLUMNS)
	var cell_h := AVATAR_SHEET.get_height() / float(AVATAR_ROWS)
	var atlas := AtlasTexture.new()
	atlas.atlas = AVATAR_SHEET
	atlas.region = Rect2(
		(avatar_index % AVATAR_COLUMNS) * cell_w,
		floori(avatar_index / float(AVATAR_COLUMNS)) * cell_h,
		cell_w, cell_h)
	avatar.texture = atlas
	var crest := " 🏆" if bool(GameState.data.get("has_golden_crest", false)) else ""
	rank_title_label.text = "%s%s" % [rank["title"], crest]
	level_label.text = "Level %d  ·  %d XP" % [level, xp]
	level_label.tooltip_text = "Highest unlocked level: %d. The Play board shows the level currently being played. Player progression: %d XP." % [level, xp]
	rank_progress.value = PlayerProgression.get_rank_progress(xp) * 100.0
	rank_progress.tooltip_text = "%s rank progress: %.0f%%" % [rank["title"], rank_progress.value]
	if _rank_detail_label != null:
		if rank_index >= 0 and rank_index < PlayerProgression.RANKS.size() - 1:
			var next_rank: Dictionary = PlayerProgression.RANKS[rank_index + 1]
			_rank_detail_label.text = "%d XP to %s" % [maxi(0, int(next_rank["min_xp"]) - xp), next_rank["title"]]
		else:
			_rank_detail_label.text = "Highest rank achieved"

func refresh_toolkit() -> void:
	var inventory: Dictionary = Powerups.normalize_inventory(GameState.data.get("powerup_inventory"))
	for powerup_id in _toolkit_buttons:
		var button: Button = _toolkit_buttons[powerup_id]
		var count: int = int(inventory.get(powerup_id, 0))
		var definition: Dictionary = Powerups.POWERUP_DEFINITIONS[powerup_id]
		var is_hint: bool = powerup_id == "single-letter-sprout"
		var action_copy := "Free" if is_hint else ("Use ×%d" % count if count > 0 else "Buy %d" % int(definition["cost"]))
		button.get_node("ArtColumn/Caption").text = "%s\n%s" % [definition["short_label"], action_copy]
		button.tooltip_text = "%s. Click to %s." % [definition["description"], "use the free hint" if is_hint else ("activate a charge" if count > 0 else "purchase and activate one charge")]
		button.disabled = false if is_hint else (count <= 0 and int(GameState.data.get("seeds", 0)) < int(definition["cost"]))

func _on_toolkit_pressed(powerup_id: String) -> void:
	if _play_instance == null:
		return
	if powerup_id == "single-letter-sprout":
		_play_instance.activate_hint()
		refresh_toolkit()
		return
	var inventory := Powerups.normalize_inventory(GameState.data.get("powerup_inventory"))
	if int(inventory.get(powerup_id, 0)) <= 0:
		var purchase := Powerups.purchase_charge(int(GameState.data.get("seeds", 0)), inventory, powerup_id)
		if not bool(purchase["purchased"]):
			return
		GameState.data["seeds"] = purchase["seeds"]
		GameState.data["powerup_inventory"] = purchase["inventory"]
		GameState.save_data()
	_play_instance.activate_powerup(powerup_id)
	refresh_toolkit()

func refresh_field_notes() -> void:
	var state: Dictionary = GameState.data["field_notes_state"]
	expedition_label.text = "Expedition %d" % (int(state.get("expedition_index", 0)) + 1)
	for child in field_notes_list.get_children():
		child.queue_free()
	for note in FieldNotes.get_field_notes_view(state):
		field_notes_list.add_child(_build_field_note_row(note))

func _build_field_note_row(note: Dictionary) -> PanelContainer:
	var completed: bool = bool(note["completed"])
	var claimed: bool = bool(note["claimed"])

	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(0.957, 0.788, 0.365, 0.1) if completed else Color(1, 1, 1, 0.045)
	row_style.border_width_left = 1
	row_style.border_width_top = 1
	row_style.border_width_right = 1
	row_style.border_width_bottom = 1
	row_style.border_color = Color(0.957, 0.788, 0.365, 0.42) if completed else Color(1, 1, 1, 0.06)
	row_style.corner_radius_top_left = 11
	row_style.corner_radius_top_right = 11
	row_style.corner_radius_bottom_right = 11
	row_style.corner_radius_bottom_left = 11
	row_style.content_margin_left = 13.0
	row_style.content_margin_top = 7.0
	row_style.content_margin_right = 13.0
	row_style.content_margin_bottom = 7.0

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", row_style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 3)
	var title_label := Label.new()
	title_label.text = str(note["title"])
	title_label.add_theme_font_override("font", AppFonts.headline(700))
	title_label.add_theme_font_size_override("font_size", 16)
	copy.add_child(title_label)
	var body_label := Label.new()
	body_label.text = "Ready to collect" if completed else str(note["description"])
	body_label.modulate = Color(1, 1, 1, 0.65)
	body_label.add_theme_font_override("font", AppFonts.body(500))
	body_label.add_theme_font_size_override("font_size", 13)
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(body_label)
	row.add_child(copy)

	var action := VBoxContainer.new()
	action.alignment = BoxContainer.ALIGNMENT_CENTER
	var progress_label := Label.new()
	progress_label.text = "%d/%d" % [int(note["progress"]), int(note["target"])]
	progress_label.add_theme_font_override("font", AppFonts.headline(700))
	progress_label.add_theme_font_size_override("font_size", 13)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	action.add_child(progress_label)
	if claimed:
		var claimed_label := Label.new()
		claimed_label.text = "Collected"
		claimed_label.add_theme_color_override("font_color", Color(0.5, 0.85, 0.5, 1))
		claimed_label.add_theme_font_size_override("font_size", 12)
		action.add_child(claimed_label)
	elif completed:
		var collect_button := Button.new()
		collect_button.text = "Collect +%d" % int(note["reward"])
		collect_button.pressed.connect(_on_collect_pressed.bind(str(note["id"])))
		action.add_child(collect_button)
	row.add_child(action)

	return card

func _on_collect_pressed(note_id: String) -> void:
	GameState.claim_field_note(note_id)
	refresh_field_notes()

func _build_toolkit_button(definition: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 80)
	button.tooltip_text = definition["description"]
	var stack := VBoxContainer.new()
	stack.name = "ArtColumn"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 3)
	button.add_child(stack)
	var art := TextureRect.new()
	art.texture = load(definition["image"])
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(36, 36)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(art)
	var caption := Label.new()
	caption.name = "Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", AppFonts.body(650))
	caption.add_theme_font_size_override("font_size", 12)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(caption)
	button.text = ""
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_constant_override("icon_max_width", 26)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button

func _style_original_profile() -> void:
	var column := $Margin/Column
	$Margin.add_theme_constant_override("margin_left", 20)
	$Margin.add_theme_constant_override("margin_top", 12)
	$Margin.add_theme_constant_override("margin_right", 20)
	$Margin.add_theme_constant_override("margin_bottom", 12)
	column.add_theme_constant_override("separation", 12)
	var profile := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.098, 0.227, 0.169, 0.65)
	style.border_color = Color("46664d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(20)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	profile.add_theme_stylebox_override("panel", style)
	column.add_child(profile)
	column.move_child(profile, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	profile.add_child(row)
	avatar.reparent(row)
	avatar.custom_minimum_size = Vector2(100, 154)
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 7)
	row.add_child(copy)
	for label in [rank_title_label, level_label, rank_progress]:
		label.reparent(copy)
		if label is Label:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rank_title_label.add_theme_color_override("font_color", Color("98b99b"))
	rank_title_label.add_theme_font_override("font", AppFonts.headline(800))
	rank_title_label.add_theme_font_size_override("font_size", 22)
	level_label.add_theme_font_override("font", AppFonts.body(700))
	level_label.add_theme_font_size_override("font_size", 16)
	rank_progress.custom_minimum_size.y = 9
	_rank_detail_label = Label.new()
	_rank_detail_label.modulate = Color(1, 1, 1, 0.72)
	_rank_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rank_detail_label.add_theme_font_override("font", AppFonts.body(500))
	_rank_detail_label.add_theme_font_size_override("font_size", 14)
	copy.add_child(_rank_detail_label)
	$Margin/Column/ProfileBlock.hide()
	$Margin/Column/HSeparator.hide()
	toolkit_section.size_flags_vertical = Control.SIZE_FILL
	toolkit_section.add_theme_constant_override("separation", 8)
	$Margin/Column/ToolkitSection/ToolkitHeading.add_theme_font_override("font", AppFonts.headline(800))
	$Margin/Column/ToolkitSection/ToolkitHeading.add_theme_font_size_override("font_size", 18)
	toolkit_grid.columns = 3
	toolkit_grid.add_theme_constant_override("h_separation", 8)
	toolkit_grid.add_theme_constant_override("v_separation", 8)
	restart_button.text = "↻  Restart this board"
	restart_button.custom_minimum_size.y = 42
	restart_button.add_theme_font_override("font", AppFonts.body(700))
	restart_button.add_theme_font_size_override("font_size", 15)
	$Margin/Column/FieldNotesSection.add_theme_constant_override("separation", 10)
	$Margin/Column/FieldNotesSection/FieldNotesHeading/FieldNotesTitle.add_theme_font_override("font", AppFonts.headline(800))
	$Margin/Column/FieldNotesSection/FieldNotesHeading/FieldNotesTitle.add_theme_font_size_override("font_size", 20)
	expedition_label.add_theme_font_override("font", AppFonts.body(700))
	expedition_label.add_theme_font_size_override("font_size", 14)
	field_notes_list.add_theme_constant_override("separation", 10)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
