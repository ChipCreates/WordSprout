extends Control

## Godot equivalent of the original WordSprout's src/components/GardenView.tsx:
## renders one card per owned plant (art, growth, affliction state) and
## wires water/fertilize/treat/compost actions to GardenManager, which owns
## the actual save-data mutation (mirroring how GardenView.tsx's handlers
## call into useWordSearchGame.ts's hook state).

@onready var seeds_label: Label = $Margin/VBox/SeedsLabel
@onready var status_label: Label = $Margin/VBox/StatusLabel
@onready var water_all_button: Button = $Margin/VBox/WaterAllButton
@onready var plant_list: VBoxContainer = $Margin/VBox/ScrollContainer/PlantList

const CARD_IMAGE_SIZE := 96.0

func _ready() -> void:
	water_all_button.pressed.connect(_on_water_all_pressed)
	water_all_button.tooltip_text = "Water every plant that is ready."
	_rebuild()

func _rebuild() -> void:
	_update_header("")
	_rebuild_plant_list()

func _update_header(message: String) -> void:
	if message != "":
		status_label.text = message
	seeds_label.text = "🌰 %d Seeds   🌿 %d Remedy" % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]
	seeds_label.tooltip_text = "Inventory: %d seeds and %d garden remedies." % [int(GameState.data.get("seeds", 0)), int(GameState.data.get("remedy_charges", 0))]

func _drain_bloom_messages() -> String:
	if GardenManager.bloom_event_queue.is_empty():
		return ""
	var lines: Array = []
	for event in GardenManager.bloom_event_queue.duplicate():
		lines.append("🎉 %s bloomed! +%d Seeds" % [event["plant_name"], event["bounty"]])
		GardenManager.dismiss_bloom_event(event["id"])
	return " ".join(lines)

func _on_water_all_pressed() -> void:
	var result := GardenManager.water_all_ready()
	var bloom_message := _drain_bloom_messages()
	var message: String
	if result["watered"] == 0:
		message = "No plants are ready for watering yet."
	else:
		message = "Watered %d plant%s%s." % [result["watered"], "" if result["watered"] == 1 else "s", " and bloomed %d" % result["bloomed"] if result["bloomed"] > 0 else ""]
	_update_header(bloom_message if bloom_message != "" else message)
	_rebuild_plant_list()

func _rebuild_plant_list() -> void:
	for child in plant_list.get_children():
		child.queue_free()

	var owned_plants: Array = GameState.data.get("owned_plants", [])
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	var afflictions: Dictionary = GameState.data.get("afflictions", {})
	var now: int = int(Time.get_unix_time_from_system() * 1000)

	for plant_id in owned_plants:
		var plant: Variant = PlantsCatalog.get_plant_by_id(plant_id)
		if plant == null:
			continue
		var growth: float = growth_by_plant.get(plant_id, 0)
		var affliction: Variant = afflictions.get(plant_id, null)
		plant_list.add_child(_build_plant_card(plant, growth, affliction, now))

func _build_plant_card(plant: Dictionary, growth: float, affliction: Variant, now: int) -> Control:
	var plant_id: String = plant["id"]

	var card := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)

	var image_path: String
	if affliction != null:
		var severity: int = affliction["severity"]
		image_path = PlantsCatalog.get_lifecycle_image(plant_id, "critical" if severity >= 3 else "sick")
	else:
		image_path = PlantsCatalog.get_stage_image(growth, plant_id)
	var texture_rect := TextureRect.new()
	texture_rect.custom_minimum_size = Vector2(CARD_IMAGE_SIZE, CARD_IMAGE_SIZE)
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var texture: Texture2D = load(image_path)
	if texture != null:
		texture_rect.texture = texture
	row.add_child(texture_rect)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var name_label := Label.new()
	name_label.text = "%s (%s)" % [plant["name"], plant["tier"]]
	info.add_child(name_label)

	var stage_label := Label.new()
	stage_label.text = "%s — %d%%" % [PlantsCatalog.get_stage_name(growth), int(growth)]
	stage_label.modulate = Color(1, 1, 1, 0.7)
	info.add_child(stage_label)

	if affliction != null:
		var affliction_type: String = affliction["type"]
		var severity: int = affliction["severity"]
		var affliction_label := Label.new()
		var definition: Dictionary = PlantAffliction.AFFLICTION_DEFINITIONS[affliction_type]
		affliction_label.text = "🐛 %s — %s: %s" % [definition["name"], PlantAffliction.SEVERITY_LABELS[severity], definition["description"]]
		affliction_label.modulate = Color(1, 0.55, 0.4, 1)
		affliction_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		info.add_child(affliction_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	info.add_child(buttons)

	var watered_timestamps: Dictionary = GameState.data.get("watered_timestamps", {})
	var last_watered: int = int(watered_timestamps.get(plant_id, 0))
	var on_cooldown: bool = now - last_watered < GardenCare.GARDEN_WATERING_COOLDOWN_MS
	var fully_bloomed: bool = growth >= 100

	var water_button := Button.new()
	water_button.text = "💧 Water"
	water_button.disabled = on_cooldown or fully_bloomed
	water_button.pressed.connect(func(): _on_water_pressed(plant_id, plant["name"]))
	buttons.add_child(water_button)

	var fertilize_cost: int = Economy.get_plant_economy(plant)["fertilizer_cost"]
	var fertilize_button := Button.new()
	fertilize_button.text = "🧪 Fertilize (%d)" % fertilize_cost
	fertilize_button.disabled = fully_bloomed or int(GameState.data.get("seeds", 0)) < fertilize_cost
	fertilize_button.pressed.connect(func(): _on_fertilize_pressed(plant_id, plant["name"]))
	buttons.add_child(fertilize_button)

	if affliction != null:
		var treat_button := Button.new()
		treat_button.text = "🌿 Treat"
		treat_button.disabled = int(GameState.data.get("remedy_charges", 0)) <= 0
		treat_button.pressed.connect(func(): _on_treat_pressed(plant_id, plant["name"]))
		buttons.add_child(treat_button)

		if affliction["severity"] >= 3:
			var compost_button := Button.new()
			compost_button.text = "🍂 Compost"
			compost_button.pressed.connect(func(): _on_compost_pressed(plant_id, plant["name"]))
			buttons.add_child(compost_button)

	return card

func _on_water_pressed(plant_id: String, plant_name: String) -> void:
	var result := GardenManager.water_plant(plant_id, plant_name)
	var bloom_message := _drain_bloom_messages()
	_update_header(bloom_message if bloom_message != "" else result["message"])
	_check_achievements()
	_rebuild_plant_list()

func _on_fertilize_pressed(plant_id: String, plant_name: String) -> void:
	var result := GardenManager.fertilize_plant(plant_id, plant_name)
	var bloom_message := _drain_bloom_messages()
	_update_header(bloom_message if bloom_message != "" else result["message"])
	_check_achievements()
	_rebuild_plant_list()

func _check_achievements() -> void:
	var newly_unlocked: Array = GameState.check_for_new_achievements()
	for achievement_id in newly_unlocked:
		var achievement: Variant = Achievements.get_achievement_by_id(achievement_id)
		if achievement != null:
			_update_header("🏆 Achievement unlocked: %s!" % achievement["name"])

func _on_treat_pressed(plant_id: String, plant_name: String) -> void:
	var success := GardenManager.treat_plant(plant_id)
	_update_header("🌿 %s treated! It's recovering." % plant_name if success else "No Garden Remedy charges — find gardening-related bonus words to earn one.")
	_rebuild_plant_list()

func _on_compost_pressed(plant_id: String, plant_name: String) -> void:
	var success := GardenManager.compost_plant(plant_id)
	_update_header("🍂 Composted %s. Starting fresh with a Seed refund." % plant_name if success else "")
	_rebuild_plant_list()
