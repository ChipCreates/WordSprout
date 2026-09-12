extends Control

## Region-aware level map: each region owns a connected 2D node route while
## Regions remains the source of level and gating facts.

signal level_selected(level: int)

@onready var region_list: VBoxContainer = $Margin/Content/ScrollContainer/RegionList
@onready var map_scroll: ScrollContainer = $Margin/Content/ScrollContainer

func _ready() -> void:
	_rebuild()

func _rebuild() -> void:
	for child in region_list.get_children():
		child.queue_free()

	var highest_unlocked: int = int(GameState.data.get("highest_unlocked_level", 1))
	var completed: Array = GameState.data.get("completed_levels", [])
	var active_section: Control

	for region in Regions.REGIONS:
		var section := VBoxContainer.new()
		section.add_theme_constant_override("separation", 6)

		var header := Label.new()
		var is_active_region: bool = highest_unlocked >= int(region["start"]) and highest_unlocked <= int(region["end"])
		header.text = "%s%s (Levels %d–%d)" % [region["name"], " · Current" if is_active_region else "", region["start"], region["end"]]
		header.add_theme_font_size_override("font_size", 18)
		section.add_child(header)

		var tagline := Label.new()
		tagline.text = region["tagline"]
		tagline.modulate = Color(1, 1, 1, 0.6)
		section.add_child(tagline)

		var map = preload("res://scenes/region_map.tscn").instantiate()
		map.level_selected.connect(_on_level_pressed)
		map.setup(region, highest_unlocked, completed)
		section.add_child(map)
		var region_card := PanelContainer.new()
		region_card.add_child(section)
		if is_active_region:
			active_section = region_card
		region_list.add_child(region_card)
	if active_section != null:
		call_deferred("_focus_active_region", active_section)

func _focus_active_region(section: Control) -> void:
	if is_instance_valid(section):
		var target_scroll := maxi(0, int(section.position.y) - 80)
		if bool(GameState.data.get("reduced_motion", false)):
			map_scroll.scroll_vertical = target_scroll
		else:
			var camera_arrive := create_tween()
			camera_arrive.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			camera_arrive.tween_property(map_scroll, "scroll_vertical", target_scroll, 0.55)

func _on_level_pressed(level: int) -> void:
	level_selected.emit(level)
