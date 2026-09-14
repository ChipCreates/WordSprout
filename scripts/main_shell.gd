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
## Settings is a secondary utility view; About/Store remain future utility
## views.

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

@onready var content_container: Control = $VBox/Content
@onready var nav_bar: HBoxContainer = $VBox/NavSurface/NavBar
@onready var lock_status_label: Label = $VBox/LockStatusLabel
@onready var coachmark_banner: PanelContainer = $VBox/CoachmarkBanner
@onready var coachmark_title: Label = $VBox/CoachmarkBanner/CoachmarkMargin/CoachmarkRow/CoachmarkText/CoachmarkTitle
@onready var coachmark_body: Label = $VBox/CoachmarkBanner/CoachmarkMargin/CoachmarkRow/CoachmarkText/CoachmarkBody
@onready var coachmark_dismiss: Button = $VBox/CoachmarkBanner/CoachmarkMargin/CoachmarkRow/CoachmarkDismiss

var tab_instances: Dictionary = {}
var nav_buttons: Dictionary = {}
var active_tab: String = "play"
var settings_view: Control
var settings_button: Button

func _ready() -> void:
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
		nav_bar.add_child(button)
		nav_buttons[tab_id] = button

	settings_view = load("res://scenes/settings_view.tscn").instantiate()
	settings_view.visible = false
	content_container.add_child(settings_view)
	settings_button = NAV_BUTTON.new()
	settings_button.column = 4
	settings_button.caption = "Settings"
	settings_button.toggle_mode = true
	settings_button.tooltip_text = "Open accessibility and audio settings."
	settings_button.pressed.connect(_select_settings)
	nav_bar.add_child(settings_button)

	tab_instances["levels"].level_selected.connect(_on_level_selected)
	for tab_id in ["levels", "garden", "trophies", "field_kit"]:
		tab_instances[tab_id].visibility_changed.connect(_make_rebuild_callback(tab_id))

	coachmark_dismiss.pressed.connect(_on_coachmark_dismissed)

	_update_gating()
	_select_tab("play")
	_refresh_coachmark()
	get_viewport().size_changed.connect(_resize_shell_for_viewport)
	_resize_shell_for_viewport()

func _resize_shell_for_viewport() -> void:
	var width := get_viewport_rect().size.x
	var mobile := width < 900.0
	$VBox/Header/HeaderMargin/HeaderRow/BrandCopy.visible = not mobile
	nav_bar.add_theme_constant_override("separation", 0 if mobile else 8)
	var nav_style: StyleBoxFlat = $VBox/NavSurface.get_theme_stylebox("panel").duplicate()
	nav_style.content_margin_left = 6 if mobile else 14
	nav_style.content_margin_right = 6 if mobile else 14
	$VBox/NavSurface.add_theme_stylebox_override("panel", nav_style)
	var cell_width := clampf(floorf((width - 24.0) / 6.0), 44.0, 64.0)
	for button in nav_buttons.values() + [settings_button]:
		button.set_mobile_layout(mobile, cell_width)

func _configure_mobile_display() -> void:
	var physical_size := Vector2(DisplayServer.window_get_size())
	var density := maxf(1.0, float(DisplayServer.screen_get_dpi()) / 160.0)
	# Keep high-density Android displays in logical phone units.
	var logical_size := Vector2i((physical_size / density).round())
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if window.content_scale_size != logical_size:
		window.content_scale_size = logical_size

func _refresh_coachmark() -> void:
	if active_tab != "play":
		coachmark_banner.visible = false
		return
	var levels_completed: int = GameState.data["completed_levels"].size()
	var step: Variant = Onboarding.next_step(levels_completed, GameState.data["onboarding_seen"])
	if step == null:
		coachmark_banner.visible = false
		return
	coachmark_title.text = step["title"]
	coachmark_body.text = step["body"]
	coachmark_banner.visible = true

func _on_coachmark_dismissed() -> void:
	var levels_completed: int = GameState.data["completed_levels"].size()
	var step: Variant = Onboarding.next_step(levels_completed, GameState.data["onboarding_seen"])
	if step == null:
		return
	GameState.data["onboarding_seen"] = Onboarding.dismiss_step(GameState.data["onboarding_seen"], step["id"])
	_refresh_coachmark()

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
	settings_button.button_pressed = false
	if tab_id != active_tab:
		AudioManager.play_event("navigation")

	for id in TAB_ORDER:
		tab_instances[id].visible = (id == tab_id)
		nav_buttons[id].button_pressed = (id == tab_id)
	active_tab = tab_id
	_refresh_coachmark()

func _select_settings() -> void:
	for id in TAB_ORDER:
		tab_instances[id].visible = false
		nav_buttons[id].button_pressed = false
	settings_view.visible = true
	settings_button.button_pressed = true
	lock_status_label.text = ""
	lock_status_label.hide()
	AudioManager.play_event("navigation")

func _on_level_selected(level: int) -> void:
	tab_instances["play"].load_level(level)
	_select_tab("play")
