extends Control

## Trophy case: every achievement with its unlock status and progress
## toward it, grouped legacy-first then by family. Uses the already-migrated
## achievement icon art where a filename is defined.

@onready var achievement_list: VBoxContainer = $Margin/ScrollContainer/AchievementList

func _ready() -> void:
	_rebuild()

func _rebuild() -> void:
	for child in achievement_list.get_children():
		child.queue_free()

	var stats := GameState.build_achievement_stats()
	var unlocked: Array = GameState.data.get("unlocked_achievements", [])

	for achievement in Achievements.get_achievements():
		var progress: float = achievement["get_progress"].call(stats)
		var max_progress: float = achievement["max_progress"]
		var is_unlocked: bool = unlocked.has(achievement["id"])

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)

		if achievement.has("image"):
			var texture_rect := TextureRect.new()
			texture_rect.custom_minimum_size = Vector2(48, 48)
			texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var texture: Texture2D = load("res://assets/achievements/%s" % achievement["image"])
			if texture != null:
				texture_rect.texture = texture
			if not is_unlocked:
				texture_rect.modulate = Color(1, 1, 1, 0.35)
			row.add_child(texture_rect)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var name_label := Label.new()
		name_label.text = ("🏆 " if is_unlocked else "🔒 ") + achievement["name"]
		if not is_unlocked:
			name_label.modulate = Color(1, 1, 1, 0.55)
		info.add_child(name_label)

		var desc_label := Label.new()
		desc_label.text = "%s (%d/%d)" % [achievement["description"], min(progress, max_progress), max_progress]
		desc_label.modulate = Color(1, 1, 1, 0.6)
		info.add_child(desc_label)

		row.add_child(info)
		var card := PanelContainer.new()
		card.add_theme_constant_override("shadow_size", 4)
		card.add_child(row)
		achievement_list.add_child(card)
