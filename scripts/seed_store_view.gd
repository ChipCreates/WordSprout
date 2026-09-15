class_name SeedStoreView
extends Control

signal back_requested

@onready var balance_label: Label = $Margin/VBox/BalancePanel/BalanceRow/BalanceLabel
@onready var status_label: Label = $Margin/VBox/StatusLabel
@onready var catalog: VBoxContainer = $Margin/VBox/Scroll/Catalog
var _active_grid: GridContainer

func _ready() -> void:
	$Margin/VBox/Header/BackButton.pressed.connect(func(): back_requested.emit())
	_rebuild()

func _rebuild() -> void:
	balance_label.text = "%d SEEDS" % int(GameState.data.get("seeds", 0))
	for child in catalog.get_children():
		child.queue_free()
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
	_active_grid.add_theme_constant_override("h_separation", 14)
	_active_grid.add_theme_constant_override("v_separation", 14)
	catalog.add_child(_active_grid)

func _card(title: String, description: String, cost: int, action_text: String, action: Callable, owned: bool = false, image_path: String = "") -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 166)
	panel.add_theme_stylebox_override("panel", StorybookStyle.card())
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	if image_path != "":
		var image := TextureRect.new()
		image.custom_minimum_size = Vector2(88, 88)
		image.texture = load(image_path) as Texture2D
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.tooltip_text = title
		row.add_child(image)
	var copy := VBoxContainer.new()
	copy.name = "Copy"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 17)
	copy.add_child(title_label)
	var description_label := Label.new()
	description_label.text = description
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.modulate = Color(1, 1, 1, 0.7)
	copy.add_child(description_label)
	var cost_label := Label.new()
	cost_label.text = "Free" if cost == 0 else "🌱 %d Seeds" % cost
	cost_label.add_theme_color_override("font_color", Color("98b99b"))
	copy.add_child(cost_label)
	row.add_child(copy)
	var button := Button.new()
	button.text = "Owned" if owned else action_text
	button.disabled = owned or int(GameState.data.get("seeds", 0)) < cost
	button.pressed.connect(action)
	row.add_child(button)
	_active_grid.add_child(panel)
	return panel

func _add_plant_card(plant: Dictionary) -> void:
	var owned: bool = Array(GameState.data.get("owned_plants", [])).has(plant["id"])
	var economy := Economy.get_plant_economy(plant)
	_card("%s  %s" % [plant["icon"], plant["name"]], "%s · %s" % [plant["species"], plant["description"]], int(economy["purchase_cost"]), "Buy Seed", _buy_plant.bind(str(plant["id"]), int(economy["purchase_cost"])), owned, PlantsCatalog.get_stage_image(100, str(plant["id"])))

func _add_powerup_card(powerup_id: String) -> void:
	var definition: Dictionary = Powerups.POWERUP_DEFINITIONS[powerup_id]
	var inventory := Powerups.normalize_inventory(GameState.data.get("powerup_inventory"))
	var card := _card("%s  %s" % [definition["short_label"], definition["title"]], str(definition["description"]), int(definition["cost"]), "Buy Charge", _buy_powerup.bind(powerup_id), false, str(definition["image"]))
	var count := Label.new()
	count.text = "Current charges: %d" % int(inventory.get(powerup_id, 0))
	card.get_node("Row/Copy").add_child(count)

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
