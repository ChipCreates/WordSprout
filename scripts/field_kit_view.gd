class_name FieldKitView
extends Control

## Expedition-preparation hub: persistent six-slot loadout, Garden Boost
## catalog, rotating Field Notes, and a compact progression log.

signal header_context_changed(context: Dictionary)

const SLOT_SCENE := preload("res://scenes/garden_boost_slot.tscn")
const TOUCH_SCROLL := preload("res://scripts/touch_scroll.gd")

@onready var summary_label: Label = $Margin/Scroll/VBox/SummaryLabel
@onready var status_label: Label = $Margin/Scroll/VBox/StatusLabel
@onready var loadout_strip: GardenBoostLoadout = $Margin/Scroll/VBox/Columns/LeftColumn/LoadoutPanel/Body/LoadoutStrip
@onready var catalog: GridContainer = $Margin/Scroll/VBox/Columns/LeftColumn/CatalogPanel/Body/Catalog
@onready var note_list: VBoxContainer = $Margin/Scroll/VBox/Columns/RightColumn/NotesPanel/Body/NoteList
@onready var expedition_label: Label = $Margin/Scroll/VBox/Columns/RightColumn/NotesPanel/Body/Heading/ExpeditionLabel
@onready var log_grid: GridContainer = $Margin/Scroll/VBox/Columns/RightColumn/LogPanel/Body/LogGrid
@onready var remove_button: Button = $Margin/Scroll/VBox/Columns/LeftColumn/LoadoutPanel/Body/LoadoutActions/RemoveButton
@onready var move_left_button: Button = $Margin/Scroll/VBox/Columns/LeftColumn/LoadoutPanel/Body/LoadoutActions/MoveLeftButton
@onready var move_right_button: Button = $Margin/Scroll/VBox/Columns/LeftColumn/LoadoutPanel/Body/LoadoutActions/MoveRightButton

var selected_slot := -1
var _catalog_cards: Array[GardenBoostSlot] = []

func _ready() -> void:
	loadout_strip.slot_pressed.connect(_on_loadout_slot_pressed)
	remove_button.pressed.connect(_remove_selected)
	move_left_button.pressed.connect(func(): _move_selected(-1))
	move_right_button.pressed.connect(func(): _move_selected(1))
	GameState.garden_boost_loadout_changed.connect(_on_loadout_changed)
	GameState.field_notes_rotated.connect(func(_index): _rebuild())
	visibility_changed.connect(_on_visibility_changed)
	get_viewport().size_changed.connect(_on_resized)
	_style_surfaces()
	_rebuild()
	_on_resized()

func _on_visibility_changed() -> void:
	if visible:
		GameState.open_field_kit()
		_rebuild()

func get_header_context() -> Dictionary:
	var state: Dictionary = GameState.data.get("field_notes_state", {})
	return {
		"title": "FIELD KIT",
		"subtitle": "Expedition %d · %d notes ready" % [int(state.get("expedition_index", 0)) + 1, GameState.unread_field_note_count()],
		"progress": "Six-slot Garden Boost loadout",
	}

func _rebuild() -> void:
	if not is_inside_tree():
		return
	var state: Dictionary = GameState.data.get("field_notes_state", FieldNotes.create_field_notes_state())
	var loadout := GameState.get_garden_boost_loadout()
	var inventory := Powerups.normalize_inventory(GameState.data.get("powerup_inventory"))
	loadout_strip.configure(loadout, inventory)
	loadout_strip.focus_slot(selected_slot)
	_rebuild_catalog(loadout, inventory)
	_rebuild_notes(state)
	_rebuild_log(state)
	var rank := PlayerProgression.get_rank(int(GameState.data.get("xp", 0)))
	summary_label.text = "Prepare your next expedition · %s · %d Seeds" % [str(rank["title"]), int(GameState.data.get("seeds", 0))]
	_remove_button_state(loadout)
	TOUCH_SCROLL.enable($Margin/Scroll)
	header_context_changed.emit(get_header_context())

func _rebuild_catalog(loadout: Array, inventory: Dictionary) -> void:
	for child in catalog.get_children():
		child.queue_free()
	_catalog_cards.clear()
	for boost_id in Powerups.POWERUP_IDS:
		var card: GardenBoostSlot = SLOT_SCENE.instantiate()
		var card_height := 142 if get_viewport_rect().size.x >= 1200.0 else 156
		card.custom_minimum_size = Vector2(0, card_height)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var assigned := loadout.has(boost_id)
		catalog.add_child(card)
		card.configure_catalog(boost_id, int(inventory.get(boost_id, 0)), assigned)
		card.slot_activated.connect(func(_unused_slot, selected_boost): _on_catalog_boost_pressed(selected_boost))
		_catalog_cards.append(card)

func _on_loadout_slot_pressed(slot_index: int, _boost_id: String) -> void:
	selected_slot = slot_index
	_remove_button_state(GameState.get_garden_boost_loadout())
	status_label.text = "Slot %d selected. Choose a Garden Boost below." % (slot_index + 1)
	loadout_strip.focus_slot(slot_index)

func _on_catalog_boost_pressed(boost_id: String) -> void:
	if not Powerups.POWERUP_DEFINITIONS.has(boost_id):
		return
	var definition: Dictionary = Powerups.POWERUP_DEFINITIONS[boost_id]
	var inventory := Powerups.normalize_inventory(GameState.data.get("powerup_inventory"))
	if boost_id != "single-letter-sprout" and int(inventory.get(boost_id, 0)) <= 0:
		var purchase := Powerups.purchase_charge(int(GameState.data.get("seeds", 0)), inventory, boost_id)
		if not bool(purchase["purchased"]):
			status_label.text = "Need %d Seeds to buy %s." % [int(definition["cost"]), str(definition["short_label"])]
			return
		GameState.data["seeds"] = purchase["seeds"]
		GameState.data["powerup_inventory"] = purchase["inventory"]
		GameState.save_data()
	if selected_slot < 0:
		var loadout := GameState.get_garden_boost_loadout()
		selected_slot = loadout.find("")
		if selected_slot < 0:
			selected_slot = 0
	if GameState.assign_garden_boost(selected_slot, boost_id):
		var prefix := "Purchased and assigned" if int(inventory.get(boost_id, 0)) <= 0 and boost_id != "single-letter-sprout" else "Assigned"
		status_label.text = "%s %s to slot %d." % [prefix, Powerups.POWERUP_DEFINITIONS[boost_id]["short_label"], selected_slot + 1]
		_rebuild()

func _remove_selected() -> void:
	if GameState.remove_garden_boost(selected_slot):
		status_label.text = "Slot %d is now empty." % (selected_slot + 1)
		_rebuild()

func _move_selected(direction: int) -> void:
	var target := selected_slot + direction
	if selected_slot >= 0 and target >= 0 and target < GameState.LOADOUT_SLOT_COUNT:
		if GameState.swap_garden_boost_slots(selected_slot, target):
			selected_slot = target
			status_label.text = "Loadout reordered."
			_rebuild()

func focus_loadout_slot(slot_index: int) -> void:
	selected_slot = clampi(slot_index, 0, GameState.LOADOUT_SLOT_COUNT - 1)
	loadout_strip.focus_slot(selected_slot)
	status_label.text = "Slot %d selected. Choose a Garden Boost below." % (selected_slot + 1)

func _on_loadout_changed(_next_loadout: Array) -> void:
	if visible:
		_rebuild()

func _rebuild_notes(state: Dictionary) -> void:
	expedition_label.text = "Expedition %d" % (int(state.get("expedition_index", 0)) + 1)
	for child in note_list.get_children():
		child.queue_free()
	for note in FieldNotes.get_field_notes_view(state):
		note_list.add_child(_build_note_card(note))

func _build_note_card(note: Dictionary) -> PanelContainer:
	var completed := bool(note["completed"])
	var claimed := bool(note["claimed"])
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("6b5420") if completed and not claimed else Color("183c2a")
	style.bg_color.a = 0.92 if completed else 0.78
	style.border_color = Color("f1ca5e") if completed and not claimed else Color("46664d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = ("•  " if completed and not claimed else "") + str(note["title"])
	title.add_theme_font_size_override("font_size", 16)
	copy.add_child(title)
	var body := Label.new()
	body.text = str(note["description"])
	body.modulate = Color(1, 1, 1, 0.68)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 12)
	copy.add_child(body)
	var progress := Label.new()
	progress.text = "%d/%d\n+%d Seeds" % [int(note["progress"]), int(note["target"]), int(note["reward"])]
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress.add_theme_color_override("font_color", Color("f1ca5e"))
	row.add_child(copy)
	row.add_child(progress)
	if claimed:
		progress.text += "\nCollected"
	elif completed:
		var claim := Button.new()
		claim.text = "Collect"
		claim.tooltip_text = "Collect the Field Note reward."
		claim.pressed.connect(_on_claim_pressed.bind(str(note["id"]), str(note["title"])))
		row.add_child(claim)
	return card

func _on_claim_pressed(note_id: String, title: String) -> void:
	var reward := GameState.claim_field_note(note_id)
	if reward > 0:
		status_label.text = "Collected %s · +%d Seeds" % [title, reward]
	_rebuild()

func _rebuild_log(state: Dictionary) -> void:
	var completed_levels: Array = GameState.data.get("completed_levels", [])
	var categories: Array = GameState.data.get("categories_seen", [])
	var stats := [
		["Levels completed", str(completed_levels.size())],
		["Categories explored", str(categories.size())],
		["Bonus words discovered", str(int(GameState.data.get("bonus_words_found", 0)))],
		["Reverse words found", str(int(GameState.data.get("reverse_words_found", 0)))],
		["Diagonal discovery", "Found" if bool(GameState.data.get("found_diagonal", false)) else "Not yet"],
		["Garden Boosts used", str(int(GameState.data.get("powerups_used", 0)))],
		["Plants bloomed", str(int(GameState.data.get("plants_bloomed", 0)))],
		["Current expedition", str(int(state.get("expedition_index", 0)) + 1)],
	]
	for child in log_grid.get_children():
		child.queue_free()
	for stat in stats:
		log_grid.add_child(_build_log_stat_card(str(stat[0]), str(stat[1])))

func _build_log_stat_card(caption: String, value: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.086, 0.176, 0.129, 0.7)
	style.border_color = Color("3d5c46")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	card.add_child(column)
	var value_label := Label.new()
	value_label.text = value
	value_label.add_theme_font_size_override("font_size", 20)
	value_label.add_theme_color_override("font_color", Color("f1ca5e"))
	column.add_child(value_label)
	var caption_label := Label.new()
	caption_label.text = caption
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_label.add_theme_font_size_override("font_size", 12)
	caption_label.add_theme_color_override("font_color", Color("9fbea1"))
	column.add_child(caption_label)
	return card

func _remove_button_state(loadout: Array) -> void:
	var valid := selected_slot >= 0 and selected_slot < loadout.size() and not str(loadout[selected_slot]).is_empty()
	remove_button.disabled = not valid
	move_left_button.disabled = selected_slot <= 0
	move_right_button.disabled = selected_slot < 0 or selected_slot >= GameState.LOADOUT_SLOT_COUNT - 1

func _style_surfaces() -> void:
	for panel in [$Margin/Scroll/VBox/Columns/LeftColumn/LoadoutPanel, $Margin/Scroll/VBox/Columns/LeftColumn/CatalogPanel, $Margin/Scroll/VBox/Columns/RightColumn/NotesPanel, $Margin/Scroll/VBox/Columns/RightColumn/LogPanel]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.102, 0.141, 0.129, 0.76)
		style.border_color = Color(0.251, 0.341, 0.278, 0.72)
		style.set_border_width_all(1)
		style.set_corner_radius_all(14)
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 14
		style.content_margin_bottom = 14
		panel.add_theme_stylebox_override("panel", style)
	# Style Loadout action buttons so they read cleanly against the panel.
	for btn in [remove_button, move_left_button, move_right_button]:
		var b_normal := StyleBoxFlat.new()
		b_normal.bg_color = Color(0.11, 0.24, 0.17, 0.92)
		b_normal.border_color = Color(0.45, 0.68, 0.50, 0.72)
		b_normal.set_border_width_all(1)
		b_normal.set_corner_radius_all(8)
		b_normal.content_margin_left = 12
		b_normal.content_margin_right = 12
		b_normal.content_margin_top = 6
		b_normal.content_margin_bottom = 6
		var b_hover := b_normal.duplicate()
		b_hover.bg_color = Color(0.16, 0.34, 0.24, 0.96)
		b_hover.border_color = Color("9fe6a8")
		var b_disabled := b_normal.duplicate()
		b_disabled.bg_color = Color(0.08, 0.14, 0.11, 0.55)
		b_disabled.border_color = Color(0.28, 0.38, 0.31, 0.45)
		btn.add_theme_stylebox_override("normal", b_normal)
		btn.add_theme_stylebox_override("hover", b_hover)
		btn.add_theme_stylebox_override("pressed", b_hover)
		btn.add_theme_stylebox_override("disabled", b_disabled)
		btn.add_theme_font_size_override("font_size", 13)
	# Subtle dark-glass pill behind SummaryLabel so it stays readable over the garden.
	var summary_style := StyleBoxFlat.new()
	summary_style.bg_color = Color(0.06, 0.14, 0.10, 0.72)
	summary_style.border_color = Color(0.45, 0.68, 0.50, 0.35)
	summary_style.set_border_width_all(1)
	summary_style.set_corner_radius_all(999)
	summary_style.content_margin_left = 14
	summary_style.content_margin_right = 14
	summary_style.content_margin_top = 5
	summary_style.content_margin_bottom = 5
	summary_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	summary_label.add_theme_stylebox_override("normal", summary_style)

func _on_resized() -> void:
	if not is_inside_tree():
		return
	var width := get_viewport_rect().size.x
	var columns: BoxContainer = $Margin/Scroll/VBox/Columns
	columns.vertical = width < 900.0
	catalog.columns = 1 if width < 640.0 else (3 if width >= 1200.0 else 2)
