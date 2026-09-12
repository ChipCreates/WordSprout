extends Control

## Region-aware level map: each region owns a connected 2D node route while
## Regions remains the source of level and gating facts.

signal level_selected(level: int)

@onready var region_list: VBoxContainer = $Margin/ScrollContainer/RegionList

func _ready() -> void:
	_rebuild()

func _rebuild() -> void:
	for child in region_list.get_children():
		child.queue_free()

	var highest_unlocked: int = int(GameState.data.get("highest_unlocked_level", 1))
	var completed: Array = GameState.data.get("completed_levels", [])

	for region in Regions.REGIONS:
		var section := VBoxContainer.new()
		section.add_theme_constant_override("separation", 6)

		var header := Label.new()
		header.text = "%s (Levels %d–%d)" % [region["name"], region["start"], region["end"]]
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

		region_list.add_child(section)
		region_list.add_child(HSeparator.new())

func _on_level_pressed(level: int) -> void:
	level_selected.emit(level)
