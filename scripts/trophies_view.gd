extends Control

## Trophy case restyled to match the original WordSprout's AchievementsView.tsx:
## an overall progress summary, All/Unlocked/Locked filters, and a grid of
## banner cards reusing the same botanical-banner-frame-circle.png frame the
## achievement popover uses (see achievement_toast.gd).

const FRAME_TEXTURE := preload("res://assets/achievements/botanical-banner-frame-circle.png")
const VIEWPORT_SCROLLBAR := preload("res://scripts/viewport_scrollbar.gd")

@onready var summary_panel: PanelContainer = $Margin/VBox/SummaryPanel
@onready var summary_column: VBoxContainer = $Margin/VBox/SummaryPanel/SummaryColumn
@onready var header_row: BoxContainer = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow
@onready var title_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow/TitleBlock/TitleLabel
@onready var subtitle_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow/TitleBlock/SubtitleLabel
@onready var count_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow/StatsColumn/CountLabel
@onready var percent_label: Label = $Margin/VBox/SummaryPanel/SummaryColumn/HeaderRow/StatsColumn/PercentLabel
@onready var overall_progress: ProgressBar = $Margin/VBox/SummaryPanel/SummaryColumn/OverallProgress
@onready var all_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/FilterRow/AllButton
@onready var unlocked_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/FilterRow/UnlockedButton
@onready var locked_button: Button = $Margin/VBox/SummaryPanel/SummaryColumn/FilterRow/LockedButton
@onready var achievement_grid: GridContainer = $Margin/VBox/ScrollContainer/AchievementGrid
@onready var scroll_container: ScrollContainer = $Margin/VBox/ScrollContainer

const CARD_WIDTH := 380.0
const TOUCH_SCROLL := preload("res://scripts/touch_scroll.gd")

var _filter := "all"
var _edge_scrollbar: VScrollBar

func _ready() -> void:
	var group := ButtonGroup.new()
	for button in [all_button, unlocked_button, locked_button]:
		button.button_group = group
		var style_normal := StorybookStyle.pill_button(false)
		var style_selected := StorybookStyle.pill_button(true)
		button.add_theme_stylebox_override("normal", style_normal)
		button.add_theme_stylebox_override("hover", style_normal)
		button.add_theme_stylebox_override("pressed", style_selected)
	all_button.pressed.connect(func(): _set_filter("all"))
	unlocked_button.pressed.connect(func(): _set_filter("unlocked"))
	locked_button.pressed.connect(func(): _set_filter("locked"))
	$Margin/VBox/SummaryPanel.add_theme_stylebox_override("panel", StorybookStyle.summary_panel())
	achievement_grid.resized.connect(_refresh_grid_columns)
	get_viewport().size_changed.connect(_refresh_responsive_layout)
	_edge_scrollbar = VIEWPORT_SCROLLBAR.new()
	add_child(_edge_scrollbar)
	_edge_scrollbar.configure(scroll_container)
	_refresh_responsive_layout()
	_rebuild()

func _refresh_responsive_layout() -> void:
	var width := get_viewport_rect().size.x
	var mobile := width < 560.0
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
	title_label.text = "Trophies" if mobile else "Achievements & Cultivation"
	title_label.add_theme_font_size_override("font_size", 18 if mobile else 26)
	subtitle_label.visible = not mobile
	count_label.add_theme_font_size_override("font_size", 16 if mobile else 22)
	percent_label.add_theme_font_size_override("font_size", 11 if mobile else 12)
	overall_progress.custom_minimum_size.y = 6 if mobile else 12
	for button in [all_button, unlocked_button, locked_button]:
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
	_refresh_grid_columns()

func _refresh_grid_columns() -> void:
	var available_width := achievement_grid.size.x
	if available_width <= 0.0:
		return
	var columns := clampi(int(floor((available_width + 16.0) / (CARD_WIDTH + 16.0))), 1, 4)
	achievement_grid.columns = columns

func _set_filter(filter: String) -> void:
	_filter = filter
	_rebuild()

func _rebuild() -> void:
	for child in achievement_grid.get_children():
		child.queue_free()

	var stats := GameState.build_achievement_stats()
	var unlocked: Array = GameState.data.get("unlocked_achievements", [])
	var achievements: Array = Achievements.get_achievements()

	var unlocked_count := 0
	for achievement in achievements:
		if unlocked.has(achievement["id"]):
			unlocked_count += 1
	var total := achievements.size()
	count_label.text = "%d / %d" % [unlocked_count, total]
	var percent: int = int(round(100.0 * unlocked_count / float(maxi(total, 1))))
	percent_label.text = "UNLOCKED (%d%%)" % percent
	overall_progress.value = percent
	all_button.text = "All (%d)" % total
	unlocked_button.text = "Unlocked (%d)" % unlocked_count
	locked_button.text = "Locked (%d)" % (total - unlocked_count)

	for achievement in achievements:
		var is_unlocked: bool = unlocked.has(achievement["id"])
		if _filter == "unlocked" and not is_unlocked:
			continue
		if _filter == "locked" and is_unlocked:
			continue
		var progress: float = achievement["get_progress"].call(stats)
		var max_progress: float = achievement["max_progress"]
		achievement_grid.add_child(_build_card(achievement, is_unlocked, progress, max_progress))
	TOUCH_SCROLL.enable(scroll_container)

func _build_card(achievement: Dictionary, is_unlocked: bool, progress: float, max_progress: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", StorybookStyle.card())
	card.modulate = Color(1, 1, 1, 1) if is_unlocked else Color(1, 1, 1, 0.7)

	var mobile := get_viewport_rect().size.x < 560.0
	var outer_margin := MarginContainer.new()
	var card_pad := 10 if mobile else 18
	for side in ["left", "top", "right", "bottom"]:
		outer_margin.add_theme_constant_override("margin_%s" % side, card_pad)
	card.add_child(outer_margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6 if mobile else 12)
	outer_margin.add_child(column)

	column.add_child(_build_banner(achievement, is_unlocked))

	var description := Label.new()
	var locked_copy: String = str(achievement.get("actionable_copy", ""))
	description.text = locked_copy if (not is_unlocked and locked_copy != "") else str(achievement["description"])
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.modulate = Color(1, 1, 1, 0.8)
	description.add_theme_font_size_override("font_size", 13)
	column.add_child(description)

	var tier: String = str(achievement.get("tier", ""))
	if tier != "":
		var tier_color := StorybookStyle.tier_color(tier)
		var badge := PanelContainer.new()
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		badge.add_theme_stylebox_override("panel", StorybookStyle.pill_badge(tier_color if is_unlocked else Color(0.6, 0.6, 0.6)))
		var tier_label := Label.new()
		tier_label.text = tier.to_upper()
		tier_label.add_theme_font_size_override("font_size", 11)
		tier_label.add_theme_color_override("font_color", tier_color if is_unlocked else Color(0.75, 0.75, 0.75))
		badge.add_child(tier_label)
		column.add_child(badge)

	var progress_row := HBoxContainer.new()
	var progress_word := Label.new()
	progress_word.text = "Completed" if is_unlocked else "Progress"
	progress_word.add_theme_font_size_override("font_size", 12)
	progress_word.modulate = Color(1, 1, 1, 0.65)
	progress_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(progress_word)
	var progress_value := Label.new()
	progress_value.text = "%d/%d" % [int(minf(progress, max_progress)), int(max_progress)]
	progress_value.add_theme_font_size_override("font_size", 12)
	progress_row.add_child(progress_value)
	column.add_child(progress_row)

	var progress_bar := ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(0, 6)
	progress_bar.show_percentage = false
	progress_bar.max_value = maxf(max_progress, 1.0)
	progress_bar.value = minf(progress, max_progress)
	column.add_child(progress_bar)

	return card

func _build_banner(achievement: Dictionary, is_unlocked: bool) -> Control:
	var wrapper := AspectRatioContainer.new()
	wrapper.ratio = 2.0
	wrapper.stretch_mode = AspectRatioContainer.STRETCH_FIT
	wrapper.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	wrapper.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	# Keep the ornate 2:1 frame and its medallion badge locked together at any
	# card width/height so the badge stays dead-center inside the circle.
	wrapper.custom_minimum_size = Vector2(0, 118 if get_viewport_rect().size.x < 560.0 else 190)
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var banner := Control.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(banner)

	var frame := TextureRect.new()
	frame.texture = FRAME_TEXTURE
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.modulate = Color(1, 1, 1, 1) if is_unlocked else Color(0.55, 0.55, 0.55, 0.75)
	banner.add_child(frame)

	var badge_rect := Rect2(0.055, 0.1, 0.31, 0.8)
	var image_name: String = str(achievement.get("image", ""))
	if image_name != "":
		var badge := TextureRect.new()
		badge.texture = load("res://assets/achievements/%s" % image_name)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.anchor_left = badge_rect.position.x
		badge.anchor_top = badge_rect.position.y
		badge.anchor_right = badge_rect.position.x + badge_rect.size.x
		badge.anchor_bottom = badge_rect.position.y + badge_rect.size.y
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not is_unlocked:
			badge.modulate = Color(0.5, 0.5, 0.5, 0.7)
		banner.add_child(badge)
	else:
		var emoji := Label.new()
		emoji.text = "★"
		emoji.add_theme_font_size_override("font_size", 46)
		emoji.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emoji.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		emoji.anchor_left = badge_rect.position.x
		emoji.anchor_top = badge_rect.position.y
		emoji.anchor_right = badge_rect.position.x + badge_rect.size.x
		emoji.anchor_bottom = badge_rect.position.y + badge_rect.size.y
		emoji.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not is_unlocked:
			emoji.modulate = Color(0.6, 0.6, 0.6, 0.8)
		banner.add_child(emoji)

	var title := Label.new()
	title.text = str(achievement["name"])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.62, 0.85, 0.48, 1) if is_unlocked else Color(0.85, 0.85, 0.85, 1))
	title.anchor_left = 0.34
	title.anchor_right = 0.97
	title.anchor_top = 0.12
	title.anchor_bottom = 0.82
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(title)

	var status := PanelContainer.new()
	var status_style := StyleBoxFlat.new()
	status_style.bg_color = Color(0.32, 0.85, 0.45, 0.96) if is_unlocked else Color(0.35, 0.38, 0.36, 0.85)
	status_style.border_color = Color(0.95, 0.98, 0.88, 0.8) if is_unlocked else Color(0.55, 0.58, 0.56, 0.7)
	status_style.set_border_width_all(1)
	status_style.set_corner_radius_all(999)
	status.add_theme_stylebox_override("panel", status_style)
	status.custom_minimum_size = Vector2(12, 12)
	status.anchor_left = 0.88
	status.anchor_right = 0.94
	status.anchor_top = 0.12
	status.anchor_bottom = 0.24
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(status)

	return wrapper
