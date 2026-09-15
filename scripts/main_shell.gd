extends Control

## Godot equivalent of App.tsx's primary navigation: 5 tabs (Play, Levels,
## Garden, Trophies, Field Kit), swapped by visibility rather than
## instantiate/free so each tab keeps its own state across switches (the
## puzzle screen keeps its in-progress board, the garden screen keeps its
## scroll position, etc.) -- matching the original's single-page-app model
## more closely than a scene-reload-per-tab approach would.
##
## Level-gating from the original's onboarding.ts: Garden locked until
## highest_unlocked_level >= GARDEN_UNLOCK_LEVEL (3), Trophies locked until
## >= STORE_AND_TROPHIES_UNLOCK_LEVEL (5). Field Kit and Play/Levels are
## always reachable.
##
## Settings and Help are header-only utility views (matching the original's
## top-nav icons), not part of the bottom tab bar.

const TAB_SCENES := {
	"play": "res://scenes/puzzle.tscn",
	"levels": "res://scenes/levels_view.tscn",
	"garden": "res://scenes/garden.tscn",
	"trophies": "res://scenes/trophies_view.tscn",
	"field_kit": "res://scenes/field_kit_view.tscn",
}
const TAB_ORDER := ["play", "levels", "garden", "trophies", "field_kit"]
const NAV_BUTTON := preload("res://scripts/navigation_button.gd")
const NAV_COLUMNS := {"play": 0, "levels": 1, "garden": 2, "trophies": 3, "field_kit": 6}
const TAB_ICONS := {
	"play": "res://assets/navigation/play.webp",
	"levels": "res://assets/navigation/levels.webp",
	"garden": "res://assets/navigation/garden.webp",
	"trophies": "res://assets/navigation/trophies.webp",
	"field_kit": "res://assets/navigation/field-kit.webp",
}
const TAB_LABELS := {
	"play": "Play", "levels": "Levels", "garden": "Garden",
	"trophies": "Trophies", "field_kit": "Field Kit",
}
const SIDEBAR_MIN_WIDTH := 1000.0
const HEADER_REFRESH_INTERVAL := 0.3
const GLASS_BLUR := preload("res://scripts/glass_blur.gd")

@onready var sidebar = $Shell/Sidebar
@onready var content_container: Control = $Shell/VBox/Content
@onready var nav_bar: HBoxContainer = $Shell/VBox/NavSurface/NavBar
@onready var lock_status_label: Label = $Shell/VBox/LockStatusLabel
@onready var seed_pill: PanelContainer = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SeedPill
@onready var seed_count_label: Label = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SeedPill/SeedPillMargin/SeedRow/SeedCountLabel
@onready var header_settings_button: TextureButton = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SettingsButton
@onready var header_help_button: TextureButton = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/HelpButton
@onready var refresh_timer: Timer = $RefreshTimer
@onready var header: PanelContainer = $Shell/VBox/Header
@onready var header_row: HBoxContainer = $Shell/VBox/Header/HeaderMargin/HeaderRow
@onready var nav_surface: PanelContainer = $Shell/VBox/NavSurface
@onready var brand_copy: VBoxContainer = $Shell/VBox/Header/HeaderMargin/HeaderRow/BrandCopy
var desktop_nav: CenterContainer

var tab_instances: Dictionary = {}
var nav_buttons: Dictionary = {}
var active_tab: String = "play"
var settings_view: Control
var help_view: Control
var store_view: SeedStoreView

func _ready() -> void:
	seed_pill.add_to_group("onboarding_anchor_seeds")
	seed_pill.add_to_group("onboarding_anchor_store")
	if OS.has_feature("mobile"):
		_configure_mobile_display()
		get_window().size_changed.connect(_configure_mobile_display)
	for tab_id in TAB_ORDER:
		var instance: Control = load(TAB_SCENES[tab_id]).instantiate()
		instance.visible = false
		content_container.add_child(instance)
		tab_instances[tab_id] = instance

		var button := NAV_BUTTON.new()
		button.column = NAV_COLUMNS[tab_id]
		button.caption = TAB_LABELS[tab_id]
		button.toggle_mode = true
		button.tooltip_text = "Open the %s tab." % TAB_LABELS[tab_id]
		button.pressed.connect(_select_tab.bind(tab_id))
		if tab_id == "garden":
			button.add_to_group("onboarding_anchor_garden")
		nav_bar.add_child(button)
		nav_buttons[tab_id] = button

	settings_view = load("res://scenes/settings_view.tscn").instantiate()
	settings_view.visible = false
	content_container.add_child(settings_view)
	header_settings_button.pressed.connect(_select_settings)

	store_view = load("res://scenes/seed_store_view.tscn").instantiate()
	store_view.visible = false
	content_container.add_child(store_view)
	store_view.back_requested.connect(_select_tab.bind("play"))
	seed_pill.gui_input.connect(_on_seed_pill_input)
	if tab_instances["garden"].has_signal("store_requested"):
		tab_instances["garden"].store_requested.connect(_select_store)

	help_view = load("res://scenes/help_view.tscn").instantiate()
	help_view.visible = false
	content_container.add_child(help_view)
	header_help_button.pressed.connect(_select_help)

	sidebar.set_play_instance(tab_instances["play"])

	tab_instances["levels"].level_selected.connect(_on_level_selected)
	for tab_id in ["levels", "garden", "trophies", "field_kit"]:
		tab_instances[tab_id].visibility_changed.connect(_make_rebuild_callback(tab_id))

	refresh_timer.timeout.connect(_refresh_header)

	_update_gating()
	_select_tab("play")
	_refresh_header()
	_build_desktop_header()
	GLASS_BLUR.apply(header)
	GLASS_BLUR.apply(sidebar)
	GLASS_BLUR.apply(nav_surface)
	GLASS_BLUR.apply(seed_pill, 0.8)
	get_viewport().size_changed.connect(_resize_shell_for_viewport)
	_resize_shell_for_viewport()

func _resize_shell_for_viewport() -> void:
	var width := get_viewport_rect().size.x
	var mobile := width < 900.0
	header_row.get_node("Logo").custom_minimum_size.x = 120 if width < 480 else 196
	# Icon glyph size stays independent of the button's (larger) tap target,
	# matching the nav buttons' art size at each breakpoint (68 desktop) --
	# and the seed pill matches that same icon height, not the tap-target box.
	var action_icon_size := 68.0 if width >= 1100 else (40.0 if width >= 480 else 28.0)
	seed_pill.visible = width >= 480
	seed_pill.custom_minimum_size = Vector2(0, action_icon_size) if width >= 480 else Vector2.ZERO
	header_settings_button.custom_minimum_size = Vector2(84, 84) if width >= 1100 else Vector2(52, 52) if width >= 480 else Vector2(36, 36)
	header_help_button.custom_minimum_size = Vector2(84, 84) if width >= 1100 else Vector2(52, 52) if width >= 480 else Vector2(36, 36)
	header_settings_button.get_node("Stack/Icon").custom_minimum_size = Vector2.ONE * action_icon_size
	header_help_button.get_node("Stack/Icon").custom_minimum_size = Vector2.ONE * action_icon_size
	brand_copy.hide()
	var desktop := width >= 1100.0
	if desktop and header.get_parent() != self:
		header.reparent(self)
		header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		header.offset_bottom = 104
		$Shell.offset_top = 104
	elif not desktop and header.get_parent() == self:
		header.reparent($Shell/VBox)
		$Shell/VBox.move_child(header, 0)
		$Shell.offset_top = 0
	if desktop and nav_bar.get_parent() != desktop_nav:
		nav_bar.reparent(desktop_nav)
	elif not desktop and nav_bar.get_parent() != nav_surface:
		nav_bar.reparent(nav_surface)
	desktop_nav.visible = desktop
	nav_surface.visible = not desktop
	nav_bar.add_theme_constant_override("separation", 0 if mobile else 8)
	var nav_style: StyleBoxFlat = nav_surface.get_theme_stylebox("panel").duplicate()
	nav_style.content_margin_left = 6 if mobile else 14
	nav_style.content_margin_right = 6 if mobile else 14
	nav_surface.add_theme_stylebox_override("panel", nav_style)
	var cell_width := clampf(floorf((width - 24.0) / 6.0), 44.0, 64.0)
	for button in nav_buttons.values():
		button.set_mobile_layout(mobile, cell_width)
		if desktop:
			button.custom_minimum_size = Vector2(104, 84)
			button.art.custom_minimum_size = Vector2(68, 68)
			button.caption_label.add_theme_font_size_override("font_size", 15)
	if desktop:
		header_row.get_node("Logo").custom_minimum_size = Vector2(250, 84)
		seed_pill.custom_minimum_size = Vector2(116, action_icon_size)
		header_settings_button.custom_minimum_size = Vector2(104, 84)
		header_help_button.custom_minimum_size = Vector2(104, 84)
		seed_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sidebar.visible = desktop
	sidebar.custom_minimum_size.x = 360 if width >= 1500 else 310

func _build_desktop_header() -> void:
	var forest := TextureRect.new()
	forest.name = "ForestBackdrop"
	forest.texture = preload("res://assets/backgrounds/playing-landscape.webp")
	forest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	forest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	forest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forest.modulate = Color(0.7, 0.7, 0.7, 1)
	forest.z_index = -1
	add_child(forest)
	desktop_nav = CenterContainer.new()
	desktop_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(desktop_nav)
	header_row.move_child(desktop_nav, 2)
	var style := StyleBoxFlat.new()
	style.bg_color = GLASS_BLUR.PANEL_COLOR
	style.border_color = GLASS_BLUR.BORDER_COLOR
	style.border_width_bottom = 1
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	header.add_theme_stylebox_override("panel", style)
	var side_style := style.duplicate()
	side_style.bg_color = GLASS_BLUR.PANEL_COLOR
	side_style.border_color = GLASS_BLUR.BORDER_COLOR
	side_style.border_width_right = 1
	sidebar.add_theme_stylebox_override("panel", side_style)
	var help_button := Button.new()
	help_button.text = "?   About & How to Play"
	help_button.pressed.connect(_select_help)
	sidebar.get_node("Margin/Column").add_child(help_button)

func _configure_mobile_display() -> void:
	var physical_size := Vector2(DisplayServer.window_get_size())
	var density := maxf(1.0, float(DisplayServer.screen_get_dpi()) / 160.0)
	# Keep high-density Android displays in logical phone units.
	var logical_size := Vector2i((physical_size / density).round())
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if window.content_scale_size != logical_size:
		window.content_scale_size = logical_size

func _refresh_header() -> void:
	seed_count_label.text = "%d Seeds" % int(GameState.data.get("seeds", 0))
	sidebar.refresh_profile()
	sidebar.refresh_field_notes()
	if active_tab == "play":
		sidebar.refresh_toolkit()

func _make_rebuild_callback(tab_id: String) -> Callable:
	return func():
		if tab_instances[tab_id].visible:
			tab_instances[tab_id]._rebuild()

func _update_gating() -> void:
	var highest_unlocked: int = int(GameState.data.get("highest_unlocked_level", 1))
	nav_buttons["garden"].disabled = highest_unlocked < Onboarding.GARDEN_UNLOCK_LEVEL
	nav_buttons["trophies"].disabled = highest_unlocked < Onboarding.STORE_AND_TROPHIES_UNLOCK_LEVEL

func _select_tab(tab_id: String) -> void:
	_update_gating()
	if nav_buttons[tab_id].disabled:
		var needed: int = Onboarding.GARDEN_UNLOCK_LEVEL if tab_id == "garden" else Onboarding.STORE_AND_TROPHIES_UNLOCK_LEVEL
		lock_status_label.text = "🔒 Unlocks at level %d" % needed
		lock_status_label.show()
		AudioManager.play_event("invalid")
		return
	lock_status_label.text = ""
	lock_status_label.hide()
	settings_view.visible = false
	help_view.visible = false
	if tab_id != active_tab:
		AudioManager.play_event("navigation")

	for id in TAB_ORDER:
		tab_instances[id].visible = (id == tab_id)
		nav_buttons[id].button_pressed = (id == tab_id)
	active_tab = tab_id
	sidebar.set_active_tab(tab_id)

func _select_settings() -> void:
	for id in TAB_ORDER:
		tab_instances[id].visible = false
		nav_buttons[id].button_pressed = false
	settings_view.visible = true
	help_view.visible = false
	lock_status_label.text = ""
	lock_status_label.hide()
	sidebar.set_active_tab("")
	AudioManager.play_event("navigation")

func _select_store() -> void:
	for id in TAB_ORDER:
		tab_instances[id].visible = false
		nav_buttons[id].button_pressed = false
	settings_view.visible = false
	help_view.visible = false
	store_view.visible = true
	lock_status_label.text = ""
	lock_status_label.hide()
	sidebar.set_active_tab("")
	store_view._rebuild()
	AudioManager.play_event("navigation")

func _on_seed_pill_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_select_store()

func _select_help() -> void:
	for id in TAB_ORDER:
		tab_instances[id].visible = false
		nav_buttons[id].button_pressed = false
	settings_view.visible = false
	help_view.visible = true
	lock_status_label.text = ""
	lock_status_label.hide()
	sidebar.set_active_tab("")
	AudioManager.play_event("navigation")

func _on_level_selected(level: int) -> void:
	tab_instances["play"].load_level(level)
	_select_tab("play")
