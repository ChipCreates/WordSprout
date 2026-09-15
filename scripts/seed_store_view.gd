class_name SeedStoreView
extends Control

signal back_requested
const VIEWPORT_SCROLLBAR := preload("res://scripts/viewport_scrollbar.gd")

@onready var balance_label: Label = $Margin/VBox/BalancePanel/BalanceRow/BalanceLabel
@onready var status_label: Label = $Margin/VBox/StatusLabel
@onready var catalog: VBoxContainer = $Margin/VBox/Scroll/Catalog
@onready var scroll_container: ScrollContainer = $Margin/VBox/Scroll
var _active_grid: GridContainer
var _grids: Array[GridContainer] = []
var _edge_scrollbar: VScrollBar

func _ready() -> void:
	$Margin/VBox/Header/BackButton.pressed.connect(func(): back_requested.emit())
	catalog.resized.connect(_refresh_grid_columns)
	_edge_scrollbar = VIEWPORT_SCROLLBAR.new()
	add_child(_edge_scrollbar)
	_edge_scrollbar.configure(scroll_container)
	_rebuild()

func _rebuild() -> void:
	balance_label.text = "%d SEEDS" % int(GameState.data.get("seeds", 0))
	for child in catalog.get_children():
		child.queue_free()
	_grids.clear()
	_add_section("Botanical Seeds", "Acquire new species for the conservatory.")
	for plant in PlantsCatalog.PLANTS:
		_add_plant_card(plant)
	_add_section("Power-Ups & Relics", "Spend Seeds on charges and permanent keepsakes.")
	for powerup_id in Powerups.POWERUP_IDS:
		_add_powerup_card(powerup_id)
	_add_cosmetic_card("autumn-theme", "🍁  Autumn Canopy Theme", "Unlock the warm amber forest theme.")
	_add_cosmetic_card("ocean-theme", "🌊  Ocean Trench Theme", "Unlock the deep-sea blue theme.")
	_add_cosmetic_card("golden-crest", "🏆  Golden Sprout Crest", "Equip a prestigious profile badge.")

func _add_section(title: String, description: String) -> void:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", Color("f4d27b"))
	catalog.add_child(heading)
	var copy := Label.new()
	copy.text = description
	copy.modulate = Color(1, 1, 1, 0.7)
	catalog.add_child(copy)
	_active_grid = GridContainer.new()
	_active_grid.columns = 2
	_active_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_grid.add_theme_constant_override("h_separation", 14)
	_active_grid.add_theme_constant_override("v_separation", 14)
	_grids.append(_active_grid)
	catalog.add_child(_active_grid)
	_refresh_grid_columns()

func _refresh_grid_columns() -> void:
	var available_width := catalog.size.x
	if available_width <= 0.0:
		return
	var card_width := 360.0
	var gap := 14.0
	var columns := clampi(int(floor((available_width + gap) / (card_width + gap))), 1, 4)
	for grid in _grids:
		grid.columns = columns

func _card(title: String, description: String, cost: int, action_text: String, action: Callable, owned: bool = false, image_path: String = "", badge_text: String = "", secondary_text: String = "", bounty: int = -1) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 248)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.035, 0.16, 0.12, 0.94)
	card_style.border_color = Color("8b702b")
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(22)
	card_style.content_margin_left = 18
	card_style.content_margin_top = 18
	card_style.content_margin_right = 18
	card_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", card_style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	column.add_child(top)
	if image_path != "":
		var image_panel := PanelContainer.new()
		image_panel.custom_minimum_size = Vector2(108, 108)
		var image_style := StyleBoxFlat.new()
		image_style.bg_color = Color(0.02, 0.23, 0.15, 0.9)
		image_style.border_color = Color(0.0, 0.75, 0.4, 0.5)
		image_style.set_border_width_all(1)
		image_style.set_corner_radius_all(18)
		image_panel.add_theme_stylebox_override("panel", image_style)
		var image := TextureRect.new()
		image.texture = load(image_path) as Texture2D
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.tooltip_text = title
		image_panel.add_child(image)
		top.add_child(image_panel)
	var copy := VBoxContainer.new()
	copy.name = "Copy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(copy)
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(title_label)
	if secondary_text != "":
		var secondary := Label.new()
		secondary.text = secondary_text
		secondary.add_theme_color_override("font_color", Color("a7d4b2"))
		secondary.add_theme_font_size_override("font_size", 15)
		copy.add_child(secondary)
	var description_label := Label.new()
	description_label.text = description
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.modulate = Color(1, 1, 1, 0.7)
	description_label.add_theme_font_size_override("font_size", 15)
	copy.add_child(description_label)
	if badge_text != "":
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(spacer)
		var badge := Label.new()
		badge.text = badge_text
		badge.add_theme_color_override("font_color", Color("98d49e"))
		badge.add_theme_stylebox_override("normal", _pill_style(Color(0.02, 0.33, 0.2, 0.9), Color(0.0, 0.75, 0.4, 0.7)))
		top.add_child(badge)
	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 10)
	column.add_child(footer)
	var cost_copy := VBoxContainer.new()
	cost_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cost_label := Label.new()
	cost_label.text = "Free" if cost == 0 else "🌱 %d Seeds" % cost
	cost_label.add_theme_color_override("font_color", Color("98b99b"))
	cost_label.add_theme_font_size_override("font_size", 19)
	cost_copy.add_child(cost_label)
	if bounty >= 0:
		var bounty_label := Label.new()
		bounty_label.text = "Bloom Bounty: +%d Seeds" % bounty
		bounty_label.modulate = Color(1, 1, 1, 0.72)
		cost_copy.add_child(bounty_label)
	footer.add_child(cost_copy)
	var button := Button.new()
	button.text = "IN CONSERVATORY 🌱" if owned else action_text
	button.disabled = owned or int(GameState.data.get("seeds", 0)) < cost
	button.pressed.connect(action)
	button.add_theme_stylebox_override("normal", _pill_style(Color(0.06, 0.34, 0.23, 0.95), Color("8bc99d")))
	button.add_theme_stylebox_override("disabled", _pill_style(Color(0.06, 0.34, 0.23, 0.95), Color("8bc99d")))
	footer.add_child(button)
	_active_grid.add_child(panel)
	return panel

func _pill_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(999)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _add_plant_card(plant: Dictionary) -> void:
	var owned: bool = Array(GameState.data.get("owned_plants", [])).has(plant["id"])
	var economy := Economy.get_plant_economy(plant)
	_card(str(plant["name"]), str(plant["description"]), int(economy["purchase_cost"]), "Buy Seed", _buy_plant.bind(str(plant["id"]), int(economy["purchase_cost"])), owned, PlantsCatalog.get_stage_image(100, str(plant["id"])), str(plant["tier"]), str(plant["species"]), int(economy["bloom_bounty"]))

func _add_powerup_card(powerup_id: String) -> void:
	var definition: Dictionary = Powerups.POWERUP_DEFINITIONS[powerup_id]
	var inventory := Powerups.normalize_inventory(GameState.data.get("powerup_inventory"))
	_card("%s  %s" % [definition["short_label"], definition["title"]], str(definition["description"]), int(definition["cost"]), "Buy Charge", _buy_powerup.bind(powerup_id), false, str(definition["image"]), "", "Current charges: %d" % int(inventory.get(powerup_id, 0)))

func _add_cosmetic_card(cosmetic_id: String, title: String, description: String) -> void:
	var definition: Dictionary = Economy.COSMETIC_DEFINITIONS[cosmetic_id]
	var owned := (cosmetic_id == "golden-crest" and bool(GameState.data.get("has_golden_crest", false))) or Array(GameState.data.get("unlocked_themes", [])).has(cosmetic_id.trim_suffix("-theme"))
	_card(title, description, int(definition["cost"]), "Redeem", _buy_cosmetic.bind(cosmetic_id, int(definition["cost"])), owned)

func _buy_plant(plant_id: String, cost: int) -> bool:
	var owned: Array = GameState.data.get("owned_plants", [])
	if owned.has(plant_id) or int(GameState.data.get("seeds", 0)) < cost:
		return false
	GameState.data["seeds"] = int(GameState.data["seeds"]) - cost
	owned.append(plant_id)
	GameState.data["owned_plants"] = owned
	GameState.save_data()
	_rebuild()
	_show_status("🎉 Plant added to your conservatory.")
	return true

func _buy_powerup(powerup_id: String) -> bool:
	var result := Powerups.purchase_charge(int(GameState.data.get("seeds", 0)), Powerups.normalize_inventory(GameState.data.get("powerup_inventory")), powerup_id)
	if not bool(result["purchased"]):
		return false
	GameState.data["seeds"] = result["seeds"]
	GameState.data["powerup_inventory"] = result["inventory"]
	GameState.save_data()
	_rebuild()
	_show_status("🌱 Charge added to your inventory.")
	return true

func _buy_cosmetic(cosmetic_id: String, cost: int) -> bool:
	if int(GameState.data.get("seeds", 0)) < cost:
		return false
	if cosmetic_id == "golden-crest" and bool(GameState.data.get("has_golden_crest", false)):
		return false
	var existing_themes: Array = GameState.data.get("unlocked_themes", [])
	var theme_id := cosmetic_id.trim_suffix("-theme")
	if cosmetic_id != "golden-crest" and existing_themes.has(theme_id):
		return false
	GameState.data["seeds"] = int(GameState.data["seeds"]) - cost
	if cosmetic_id == "golden-crest":
		GameState.data["has_golden_crest"] = true
	else:
		existing_themes.append(theme_id)
		GameState.data["unlocked_themes"] = existing_themes
	GameState.save_data()
	_rebuild()
	_show_status("✨ Store item unlocked.")
	return true

func _show_status(message: String) -> void:
	status_label.text = message
