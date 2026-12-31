extends Control

signal store_requested
const VIEWPORT_SCROLLBAR := preload("res://scripts/viewport_scrollbar.gd")
const TOUCH_SCROLL := preload("res://scripts/touch_scroll.gd")

## Godot equivalent of the original WordSprout's src/components/GardenView.tsx:
## a gold-bordered "storybook" summary panel (seed/remedy counts, a bloom
## progress meter, a conservatory shelf of owned-plant tokens, and My Flora/
## Bloomed/Seedlings filters) above a card grid, one card per owned plant
## (hero art, stage/affliction badges, tier pill, growth bar, and Water/
## Fertilize/Treat/Compost actions). Wires those actions to GardenManager,
## which owns the actual save-data mutation.

@onready var summary_panel: PanelContainer = $Margin/VBox/SummaryPanel
@onready var summary_column: VBoxContainer = $Margin/VBox/SummaryPanel/SummaryColumn
@onready var header_row: BoxContainer = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow
@onready var title_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow/TitleLabel
@onready var vitality_row: BoxContainer = $Margin/VBox/SummaryPanel/SummaryColumn/VitalityRow
@onready var shelf_scroll: ScrollContainer = $Margin/VBox/SummaryPanel/SummaryColumn/ShelfScroll
@onready var remedy_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow/StatsColumn/RemedyLabel
@onready var seeds_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow/StatsColumn/SeedsLabel
@onready var collection_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/VitalityRow/CollectionLabel
@onready var bloomed_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/VitalityRow/BloomedLabel
@onready var vitality_progress: ProgressBar = $Margin/VBox/SummaryPanel/SummaryColumn/VitalityProgress
@onready var conservatory_shelf: HFlowContainer = $Margin/VBox/SummaryPanel/SummaryColumn/ShelfScroll/ConservatoryShelf
@onready var flora_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/ActionRow/FloraButton
@onready var bloomed_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/ActionRow/BloomedButton
@onready var seedlings_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/ActionRow/SeedlingsButton
@onready var water_all_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/ActionRow/WaterAllButton
@onready var store_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/ActionRow/StoreButton
@onready var status_label: Label = $Margin/VBox/StatusLabel
@onready var plant_grid: GridContainer = $Margin/VBox/ScrollContainer/PlantGrid
@onready var scroll_container: ScrollContainer = $Margin/VBox/ScrollContainer

const CARD_WIDTH := 420.0
const SHELF_TOKEN_SIZE := 40.0

var _filter := "flora"
var _cooldown_timer: Timer
var _edge_scrollbar: VScrollBar
var _water_buttons: Dictionary = {}

func _ready() -> void:
	$Margin/VBox/SummaryPanel.add_theme_stylebox_override("panel", StorybookStyle.summary_panel())
	var group := ButtonGroup.new()
	for button in [flora_button, bloomed_button, seedlings_button]:
		button.button_group = group
		var style_normal := StorybookStyle.pill_button(false)
		var style_selected := StorybookStyle.pill_button(true)
		button.add_theme_stylebox_override("normal", style_normal)
		button.add_theme_stylebox_override("hover", style_normal)
		button.add_theme_stylebox_override("pressed", style_selected)
	flora_button.pressed.connect(func(): _set_filter("flora"))
	bloomed_button.pressed.connect(func(): _set_filter("bloomed"))
	seedlings_button.pressed.connect(func(): _set_filter("seedlings"))
	for button in [water_all_button, store_button]:
		button.add_theme_stylebox_override("normal", StorybookStyle.action_button())
	water_all_button.pressed.connect(_on_water_all_pressed)
	water_all_button.tooltip_text = "Water every plant that is ready."
	store_button.pressed.connect(_on_store_pressed)
	plant_grid.resized.connect(_refresh_grid_columns)
	get_viewport().size_changed.connect(_refresh_responsive_layout)
	_edge_scrollbar = VIEWPORT_SCROLLBAR.new()
	add_child(_edge_scrollbar)
	_edge_scrollbar.configure(scroll_container)
	_refresh_responsive_layout()

	_cooldown_timer = Timer.new()
	_cooldown_timer.wait_time = 1.0
	add_child(_cooldown_timer)
	_cooldown_timer.timeout.connect(_update_cooldowns)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()

	_rebuild()

func _refresh_responsive_layout() -> void:
	var mobile := get_viewport_rect().size.x < 560.0
	var pad := 8 if mobile else 24
	for side in ["left", "right", "top"]:
		$Margin.add_theme_constant_override("margin_%s" % side, pad)
	$Margin.add_theme_constant_override("margin_bottom", 4 if mobile else 24)
	$Margin/VBox.add_theme_constant_override("separation", 8 if mobile else 16)
	summary_column.add_theme_constant_override("separation", 6 if mobile else 12)
	var panel_style := StorybookStyle.summary_panel()
	if mobile:
		panel_style.content_margin_left = 10.0
		panel_style.content_margin_right = 10.0
		panel_style.content_margin_top = 8.0
		panel_style.content_margin_bottom = 8.0
		panel_style.set_corner_radius_all(14)
	summary_panel.add_theme_stylebox_override("panel", panel_style)
	header_row.vertical = false
	vitality_row.vertical = false
	title_label.add_theme_font_size_override("font_size", 18 if mobile else 26)
	remedy_label.add_theme_font_size_override("font_size", 11 if mobile else 13)
	seeds_label.add_theme_font_size_override("font_size", 12 if mobile else 16)
	remedy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	seeds_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	collection_label.add_theme_font_size_override("font_size", 11 if mobile else 13)
	bloomed_label.add_theme_font_size_override("font_size", 11 if mobile else 13)
	vitality_progress.custom_minimum_size.y = 6 if mobile else 12
	shelf_scroll.visible = not mobile
	for button in [flora_button, bloomed_button, seedlings_button]:
		var s_norm := StorybookStyle.pill_button(false)
		var s_sel := StorybookStyle.pill_button(true)
		if mobile:
			for s in [s_norm, s_sel]:
				s.content_margin_left = 10.0
				s.content_margin_right = 10.0
				s.content_margin_top = 4.0
				s.content_margin_bottom = 4.0
		button.add_theme_stylebox_override("normal", s_norm)
		button.add_theme_stylebox_override("hover", s_norm)
		button.add_theme_stylebox_override("pressed", s_sel)
		button.add_theme_font_size_override("font_size", 12 if mobile else 14)
	for button in [water_all_button, store_button]:
		var s_act := StorybookStyle.action_button()
		if mobile:
			s_act.content_margin_left = 10.0
			s_act.content_margin_right = 10.0
			s_act.content_margin_top = 4.0
			s_act.content_margin_bottom = 4.0
			s_act.set_corner_radius_all(12)
		button.add_theme_stylebox_override("normal", s_act)
		button.add_theme_font_size_override("font_size", 12 if mobile else 14)
	status_label.visible = not status_label.text.is_empty()
	_refresh_grid_columns()

func _refresh_grid_columns() -> void:
	var available_width := plant_grid.size.x
	if available_width <= 0.0:
		return
	var columns := clampi(int(floor((available_width + 16.0) / (CARD_WIDTH + 16.0))), 1, 4)
	plant_grid.columns = columns

func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_cooldown_timer.start()
	else:
		_cooldown_timer.stop()

func _set_filter(filter: String) -> void:
	_filter = filter
	_rebuild_plant_grid()

func _on_store_pressed() -> void:
	store_requested.emit()

func _rebuild() -> void:
	_update_header("")
	_rebuild_summary()
	_rebuild_plant_grid()

func _update_header(message: String) -> void:
	if message != "":
		status_label.text = message
	status_label.visible = not status_label.text.is_empty()
	var mobile := get_viewport_rect().size.x < 560.0
	var rem := int(GameState.data.get("remedy_charges", 0))
	var seeds := int(GameState.data.get("seeds", 0))
	remedy_label.text = ("%d Rem" % rem) if mobile else ("%d GARDEN REMEDIES" % rem)
	seeds_label.text = ("%d Seeds" % seeds) if mobile else ("%d AVAILABLE SEEDS" % seeds)

func _rebuild_summary() -> void:
	var owned_plants: Array = GameState.data.get("owned_plants", [])
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	var total_catalog: int = PlantsCatalog.PLANTS.size() + 1 # +1 for the free starter plant
	var bloomed_count := 0
	for plant_id in owned_plants:
		if float(growth_by_plant.get(plant_id, 0)) >= 100.0:
			bloomed_count += 1

	collection_label.text = "Garden Collection: %d/%d Seeds Acquired" % [owned_plants.size(), total_catalog]
	var bloom_percent: int = int(round(100.0 * bloomed_count / float(maxi(total_catalog, 1))))
	bloomed_label.text = "%d Bloomed (%d%%)" % [bloomed_count, bloom_percent]
	vitality_progress.max_value = maxf(float(total_catalog), 1.0)
	vitality_progress.value = owned_plants.size()

	for child in conservatory_shelf.get_children():
		child.queue_free()
	for plant_id in owned_plants:
		var plant: Variant = PlantsCatalog.get_plant_by_id(plant_id)
		if plant == null:
			continue
		var token := TextureRect.new()
		token.custom_minimum_size = Vector2(SHELF_TOKEN_SIZE, SHELF_TOKEN_SIZE)
		token.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		token.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var image_path := PlantsCatalog.get_stage_image(float(growth_by_plant.get(plant_id, 0)), plant_id)
		var texture: Texture2D = load(image_path)
		if texture != null:
			token.texture = texture
		token.tooltip_text = str(plant["name"])
		conservatory_shelf.add_child(token)

func _drain_bloom_messages() -> String:
	if GardenManager.bloom_event_queue.is_empty():
		return ""
	var lines: Array = []
	for event in GardenManager.bloom_event_queue.duplicate():
		lines.append("%s bloomed! +%d Seeds" % [event["plant_name"], event["bounty"]])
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
	_rebuild()

func _update_cooldowns() -> void:
	for plant_id in _water_buttons.keys():
		var button: Button = _water_buttons[plant_id]
		if is_instance_valid(button):
			_update_water_button(button, plant_id)

func _update_water_button(button: Button, plant_id: String) -> void:
	var watered_timestamps: Dictionary = GameState.data.get("watered_timestamps", {})
	var last_watered: int = int(watered_timestamps.get(plant_id, 0))
	var now: int = int(Time.get_unix_time_from_system() * 1000)
	var remaining_ms: int = int(GardenCare.GARDEN_WATERING_COOLDOWN_MS) - (now - last_watered)
	if remaining_ms > 0:
		var hours: int = int(remaining_ms / 3600000.0)
		var minutes: int = int((remaining_ms % 3600000) / 60000.0)
		var seconds: int = int((remaining_ms % 60000) / 1000.0)
		button.text = "Water in %dh %dm %ds" % [hours, minutes, seconds]
		button.disabled = true
	else:
		if button.disabled or button.text == "":
			button.add_theme_stylebox_override("normal", StorybookStyle.action_button())
		button.text = "Water Vessel"
		button.disabled = false

func _rebuild_plant_grid() -> void:
	for child in plant_grid.get_children():
		child.queue_free()
	_water_buttons.clear()

	var owned_plants: Array = GameState.data.get("owned_plants", [])
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	var afflictions: Dictionary = GameState.data.get("afflictions", {})

	for plant_id in owned_plants:
		var plant: Variant = PlantsCatalog.get_plant_by_id(plant_id)
		if plant == null:
			continue
		var growth: float = growth_by_plant.get(plant_id, 0)
		if _filter == "bloomed" and growth < 100.0:
			continue
		if _filter == "seedlings" and growth >= 100.0:
			continue
		var affliction: Variant = afflictions.get(plant_id, null)
		plant_grid.add_child(_build_plant_card(plant, growth, affliction))
	TOUCH_SCROLL.enable(scroll_container)

func _build_plant_card(plant: Dictionary, growth: float, affliction: Variant) -> Control:
	var plant_id: String = plant["id"]
	var is_afflicted := affliction != null
	var severity: int = int(affliction["severity"]) if is_afflicted else 0

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", StorybookStyle.card())

	var mobile := get_viewport_rect().size.x < 560.0
	var outer_margin := MarginContainer.new()
	var card_pad := 10 if mobile else 18
	for side in ["left", "top", "right", "bottom"]:
		outer_margin.add_theme_constant_override("margin_%s" % side, card_pad)
	card.add_child(outer_margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6 if mobile else 12)
	outer_margin.add_child(column)

	column.add_child(_build_hero(plant_id, growth, affliction, severity))

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4 if mobile else 8)
	column.add_child(body)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	var name_label := Label.new()
	name_label.text = str(plant["name"])
	name_label.add_theme_font_size_override("font_size", 16)
	name_row.add_child(name_label)
	var tier_badge := PanelContainer.new()
	tier_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tier_badge.add_theme_stylebox_override("panel", StorybookStyle.pill_badge(Color(0.0, 0.894, 0.475)))
	var tier_label := Label.new()
	tier_label.text = str(plant["tier"])
	tier_label.add_theme_font_size_override("font_size", 11)
	tier_badge.add_child(tier_label)
	name_row.add_child(tier_badge)
	body.add_child(name_row)

	var species_label := Label.new()
	species_label.text = str(plant.get("species", ""))
	species_label.modulate = Color(0.62, 0.85, 0.48, 1)
	species_label.add_theme_font_size_override("font_size", 12)
	body.add_child(species_label)

	var description_label := Label.new()
	description_label.text = str(plant.get("description", ""))
	description_label.modulate = Color(1, 1, 1, 0.75)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.add_theme_font_size_override("font_size", 12)
	body.add_child(description_label)

	if is_afflicted:
		var definition: Dictionary = PlantAffliction.AFFLICTION_DEFINITIONS[affliction["type"]]
		var affliction_label := Label.new()
		affliction_label.text = str(definition["description"])
		affliction_label.modulate = Color(1, 0.55, 0.4, 1)
		affliction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		affliction_label.add_theme_font_size_override("font_size", 12)
		body.add_child(affliction_label)

	var growth_row := HBoxContainer.new()
	var growth_word := Label.new()
	growth_word.text = "Vessel Growth Stage"
	growth_word.modulate = Color(1, 1, 1, 0.65)
	growth_word.add_theme_font_size_override("font_size", 12)
	growth_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	growth_row.add_child(growth_word)
	var bounty: int = int(Economy.get_plant_economy(plant)["bloom_bounty"])
	var growth_value := Label.new()
	growth_value.text = "%d%% (Bounty: +%d Seeds)" % [int(growth), bounty]
	growth_value.add_theme_font_size_override("font_size", 12)
	growth_row.add_child(growth_value)
	body.add_child(growth_row)

	var growth_bar := ProgressBar.new()
	growth_bar.custom_minimum_size = Vector2(0, 6)
	growth_bar.show_percentage = false
	growth_bar.value = growth
	body.add_child(growth_bar)

	var fully_bloomed: bool = growth >= 100.0

	if is_afflicted:
		var treat_button := Button.new()
		var remedy_charges: int = int(GameState.data.get("remedy_charges", 0))
		treat_button.text = "Treat (×%d Remedy)" % remedy_charges if remedy_charges > 0 else "Treat (find a gardening bonus word first)"
		treat_button.disabled = remedy_charges <= 0
		treat_button.add_theme_stylebox_override("normal", StorybookStyle.action_button())
		treat_button.pressed.connect(func(): _on_treat_pressed(plant_id, plant["name"]))
		body.add_child(treat_button)

		if severity >= 3:
			var compost_button := Button.new()
			compost_button.text = "Compost (+%d Seeds)" % int(PlantAffliction.COMPOST_REFUND_SEEDS)
			compost_button.pressed.connect(func(): _on_compost_pressed(plant_id, plant["name"]))
			body.add_child(compost_button)

	var water_button := Button.new()
	if fully_bloomed:
		water_button.text = "Fully Bloomed"
		water_button.disabled = true
	else:
		water_button.pressed.connect(func(): _on_water_pressed(plant_id, plant["name"]))
		_update_water_button(water_button, plant_id)
		_water_buttons[plant_id] = water_button
	body.add_child(water_button)

	if not fully_bloomed:
		var fertilize_cost: int = int(Economy.get_plant_economy(plant)["fertilizer_cost"])
		var fertilize_button := Button.new()
		fertilize_button.text = "Fertilize (%d Seeds)" % fertilize_cost
		fertilize_button.disabled = int(GameState.data.get("seeds", 0)) < fertilize_cost
		fertilize_button.pressed.connect(func(): _on_fertilize_pressed(plant_id, plant["name"]))
		body.add_child(fertilize_button)

	return card

func _build_hero(plant_id: String, growth: float, affliction: Variant, severity: int) -> Control:
	var hero := Control.new()
	hero.custom_minimum_size = Vector2(0, 110 if get_viewport_rect().size.x < 560.0 else 190)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.clip_contents = true

	var vignette := TextureRect.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = PackedColorArray([Color(0.17, 0.42, 0.26, 0.6), Color(0.024, 0.09, 0.063, 0.0)])
	var vignette_texture := GradientTexture2D.new()
	vignette_texture.gradient = gradient
	vignette_texture.width = 512
	vignette_texture.height = 512
	vignette_texture.fill = GradientTexture2D.FILL_RADIAL
	vignette_texture.fill_from = Vector2(0.5, 0.56)
	vignette_texture.fill_to = Vector2(1.0, 0.56)
	vignette.texture = vignette_texture
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(vignette)

	var is_afflicted := affliction != null
	var image_path: String
	if is_afflicted:
		image_path = PlantsCatalog.get_lifecycle_image(plant_id, "critical" if severity >= 3 else "sick")
	else:
		image_path = PlantsCatalog.get_stage_image(growth, plant_id)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.anchor_left = 0.15
	art.anchor_top = 0.08
	art.anchor_right = 0.85
	art.anchor_bottom = 0.92
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texture: Texture2D = load(image_path)
	if texture != null:
		art.texture = texture
	if is_afflicted:
		art.modulate = Color(0.75, 0.6, 0.55, 1) if severity < 3 else Color(0.55, 0.42, 0.4, 1)
	hero.add_child(art)

	if is_afflicted:
		var definition: Dictionary = PlantAffliction.AFFLICTION_DEFINITIONS[affliction["type"]]
		var affliction_badge := PanelContainer.new()
		affliction_badge.anchor_left = 0.04
		affliction_badge.anchor_top = 0.06
		affliction_badge.anchor_right = 0.6
		affliction_badge.anchor_bottom = 0.2
		affliction_badge.add_theme_stylebox_override("panel", StorybookStyle.pill_badge(Color(1.0, 0.42, 0.42)))
		var affliction_label := Label.new()
		affliction_label.text = "%s · %s" % [str(definition["name"]), str(PlantAffliction.SEVERITY_LABELS[severity])]
		affliction_label.add_theme_font_size_override("font_size", 11)
		affliction_label.add_theme_color_override("font_color", Color(1.0, 0.54, 0.54))
		affliction_badge.add_child(affliction_label)
		hero.add_child(affliction_badge)

	var stage_badge := PanelContainer.new()
	stage_badge.anchor_left = 0.62
	stage_badge.anchor_top = 0.06
	stage_badge.anchor_right = 0.96
	stage_badge.anchor_bottom = 0.2
	stage_badge.add_theme_stylebox_override("panel", StorybookStyle.pill_badge(Color(0.0, 0.894, 0.475)))
	var stage_label := Label.new()
	stage_label.text = PlantsCatalog.get_stage_name(growth)
	stage_label.add_theme_font_size_override("font_size", 11)
	stage_badge.add_child(stage_label)
	hero.add_child(stage_badge)

	return hero

func _apply_plant_action(plant_id: String, plant_name: String, action: Callable) -> void:
	var result: Dictionary = action.call(plant_id, plant_name)
	var bloom_message := _drain_bloom_messages()
	_update_header(bloom_message if bloom_message != "" else result["message"])
	_check_achievements()
	_rebuild()

func _on_water_pressed(plant_id: String, plant_name: String) -> void:
	_apply_plant_action(plant_id, plant_name, GardenManager.water_plant)

func _on_fertilize_pressed(plant_id: String, plant_name: String) -> void:
	_apply_plant_action(plant_id, plant_name, GardenManager.fertilize_plant)

func _check_achievements() -> void:
	var newly_unlocked: Array = GameState.check_for_new_achievements()
	var any_unlocked := false
	for achievement_id in newly_unlocked:
		var achievement: Variant = Achievements.get_achievement_by_id(achievement_id)
		if achievement != null:
			any_unlocked = true
			PresentationBus.emit_event("achievement_unlocked", {"achievement": achievement})
	if any_unlocked:
		# No "level complete" moment to piggyback on here, unlike the Play
		# tab -- flush immediately so a Garden-triggered unlock shows its
		# popover right away instead of sitting queued until some future
		# puzzle completion flushes it.
		PresentationBus.emit_event("presentation_sequence", {"events": []})

func _on_treat_pressed(plant_id: String, plant_name: String) -> void:
	var success := GardenManager.treat_plant(plant_id)
	_update_header("%s treated! It's recovering." % plant_name if success else "No Garden Remedy charges — find gardening-related bonus words to earn one.")
	_rebuild()

func _on_compost_pressed(plant_id: String, plant_name: String) -> void:
	var success := GardenManager.compost_plant(plant_id)
	_update_header("Composted %s. Starting fresh with a Seed refund." % plant_name if success else "")
	_rebuild()
