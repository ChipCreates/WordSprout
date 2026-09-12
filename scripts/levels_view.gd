extends Control

## Functional level-select: one section per region (using the same region
## background art already migrated), a button per level. Locked levels
## (beyond highest_unlocked_level) are disabled; completed levels show a
## checkmark. NOT a recreation of the original's hand-authored winding
## trail map (src/data/trailLayout.json) -- see project plan notes; this is
## the "browse regions, pick a level" mechanic without that large art-layout
## recreation effort.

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

		var grid := GridContainer.new()
		grid.columns = 10
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for level in range(region["start"], region["end"] + 1):
			var button := Button.new()
			var locked: bool = level > highest_unlocked
			var mark := "✓" if completed.has(level) else str(level)
			button.text = mark
			button.custom_minimum_size = Vector2(36, 36)
			button.disabled = locked
			if not locked:
				button.pressed.connect(_on_level_pressed.bind(level))
			grid.add_child(button)
		section.add_child(grid)

		region_list.add_child(section)
		region_list.add_child(HSeparator.new())

func _on_level_pressed(level: int) -> void:
	level_selected.emit(level)
