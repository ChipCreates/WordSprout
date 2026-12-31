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
@onready var seed_icon: TextureRect = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SeedPill/SeedPillMargin/SeedRow/SeedIcon
@onready var seed_count_label: Label = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SeedPill/SeedPillMargin/SeedRow/SeedCountLabel
@onready var add_seeds_button: TextureButton = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SeedPill/SeedPillMargin/SeedRow/AddSeedsButton
@onready var header_settings_button: TextureButton = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SettingsButton
@onready var header_help_button: TextureButton = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/HelpButton
@onready var refresh_timer: Timer = $RefreshTimer
@onready var header: PanelContainer = $Shell/VBox/Header
var forest_backdrop: TextureRect
@onready var header_row: HBoxContainer = $Shell/VBox/Header/HeaderMargin/HeaderRow
@onready var header_logo: Control = $Shell/VBox/Header/HeaderMargin/HeaderRow/Logo
@onready var header_settings_icon: TextureRect = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/SettingsButton/Stack/Icon
@onready var header_help_icon: TextureRect = $Shell/VBox/Header/HeaderMargin/HeaderRow/HeaderActions/HelpButton/Stack/Icon
@onready var sidebar_column: VBoxContainer = $Shell/Sidebar/Margin/Column
@onready var nav_surface: PanelContainer = $Shell/VBox/NavSurface
@onready var context_block: VBoxContainer = $Shell/VBox/Header/HeaderMargin/HeaderRow/ContextBlock
@onready var context_title: Label = $Shell/VBox/Header/HeaderMargin/HeaderRow/ContextBlock/TitleRow/Title
@onready var context_subtitle: RichTextLabel = $Shell/VBox/Header/HeaderMargin/HeaderRow/ContextBlock/Subtitle
@onready var context_progress: Label = $Shell/VBox/Header/HeaderMargin/HeaderRow/ContextBlock/Progress
@onready var context_action: Button = $Shell/VBox/Header/HeaderMargin/HeaderRow/ContextBlock/ContextAction
var desktop_nav: CenterContainer

var tab_instances: Dictionary = {}
var nav_buttons: Dictionary = {}
var active_tab: String = "play"
var sidebar_context: String = "play"
var settings_view: Control
var help_view: Control
var store_view: SeedStoreView
var field_note_popover: PanelContainer
var hd_prompt_banner: PanelContainer
var _hd_prompt_status: Label
var _hd_prompt_progress: ProgressBar
var _hd_prompt_download_btn: Button
var _hd_prompt_dismiss_btn: Button

func _ready() -> void:
	add_to_group("word_sprout_shell")
	header.add_to_group("app_header")
	seed_pill.add_to_group("onboarding_anchor_seeds")
	seed_pill.add_to_group("onboarding_anchor_store")
	if OS.has_feature("mobile") or OS.has_feature("web"):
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
		if tab_id == "field_kit":
			button.add_to_group("field_kit_navigation_button")

	settings_view = load("res://scenes/settings_view.tscn").instantiate()
	settings_view.visible = false
	content_container.add_child(settings_view)
	header_settings_button.pressed.connect(_select_settings)

	store_view = load("res://scenes/seed_store_view.tscn").instantiate()
	store_view.visible = false
	content_container.add_child(store_view)
	store_view.back_requested.connect(_select_tab.bind("play"))
	seed_pill.gui_input.connect(_on_seed_pill_input)
	add_seeds_button.pressed.connect(_select_store)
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
	for tab_id in TAB_ORDER:
		var page: Control = tab_instances[tab_id]
		if page.has_signal("header_context_changed"):
			page.header_context_changed.connect(_set_header_context)
	if tab_instances["play"].has_signal("field_kit_requested"):
		tab_instances["play"].field_kit_requested.connect(_on_field_kit_requested)
	GameState.field_note_ready.connect(_on_field_note_ready)
	context_action.pressed.connect(_on_context_action_pressed)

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
	_refresh_seed_asset()
	_update_field_note_badge()
	if GameState.unread_field_note_count() > 0:
		_show_field_note_popover.call_deferred()
	if HDContent.should_prompt():
		_show_hd_pack_prompt.call_deferred()

func _resize_shell_for_viewport() -> void:
	var width := get_viewport_rect().size.x
	var mobile := width < 900.0
	var narrow_phone := width < 480.0
	header_logo.custom_minimum_size.x = 104 if narrow_phone else 196
	# Icon glyph size stays independent of the button's (larger) tap target,
	# matching the nav buttons' art size at each breakpoint (68 desktop) --
	# and the seed pill matches that same icon height, not the tap-target box.
	var action_icon_size := 48.0 if width >= 1100 else (40.0 if not narrow_phone else 28.0)
	# Keep the seed pill visible on phones (matching legacy mobile header where
	# the numeric count stays visible and only the "Seeds" word hides).
	var seed_pill_height := action_icon_size if not narrow_phone else 34.0
	seed_pill.visible = true
	seed_pill.custom_minimum_size = Vector2(0, seed_pill_height)
	var pill_style: StyleBoxFlat = seed_pill.get_theme_stylebox("panel").duplicate()
	pill_style.bg_color = GLASS_BLUR.PANEL_COLOR
	pill_style.border_color = Color("f1ca5e")
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(int(seed_pill_height / 2.0))
	pill_style.content_margin_left = 8 if narrow_phone else 14
	pill_style.content_margin_right = 8 if narrow_phone else 14
	seed_pill.add_theme_stylebox_override("panel", pill_style)
	var seed_icon_size := roundi(seed_pill_height * (0.72 if narrow_phone else 0.8))
	var add_button_size := roundi(seed_pill_height * (0.62 if narrow_phone else 0.7))
	seed_icon.custom_minimum_size = Vector2.ONE * seed_icon_size
	add_seeds_button.custom_minimum_size = Vector2.ONE * add_button_size
	header_settings_button.custom_minimum_size = Vector2(72, 66) if width >= 1100 else Vector2(52, 52) if not narrow_phone else Vector2(40, 40)
	header_help_button.custom_minimum_size = Vector2(72, 66) if width >= 1100 else Vector2(52, 52) if not narrow_phone else Vector2(40, 40)
	header_settings_icon.custom_minimum_size = Vector2.ONE * action_icon_size
	header_help_icon.custom_minimum_size = Vector2.ONE * action_icon_size
	# On narrow phones, category/progress moves into the puzzle view's compact
	# mobile board header bar so the top bar stays clean and never overflows.
	context_block.visible = not narrow_phone
	context_block.custom_minimum_size.x = 260 if width >= 1100 else (140 if not narrow_phone else 0)
	var header_style := header.get_theme_stylebox("panel")
	if header_style is StyleBoxFlat:
		var hs: StyleBoxFlat = header_style.duplicate()
		hs.content_margin_left = 8 if narrow_phone else 14
		hs.content_margin_right = 8 if narrow_phone else 14
		hs.content_margin_top = 4 if narrow_phone else 6
		hs.content_margin_bottom = 4 if narrow_phone else 6
		header.add_theme_stylebox_override("panel", hs)
	var desktop := width >= 1100.0
	if desktop and header.get_parent() != self:
		header.reparent(self)
		header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		header.offset_bottom = 80
		$Shell.offset_top = 80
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
			button.custom_minimum_size = Vector2(80, 66)
			button.art.custom_minimum_size = Vector2(48, 48)
			button.caption_label.add_theme_font_size_override("font_size", 13)
	if desktop:
		header_logo.custom_minimum_size = Vector2(196, 66)
		seed_pill.custom_minimum_size = Vector2(124, seed_pill_height)
		header_settings_button.custom_minimum_size = Vector2(72, 66)
		header_help_button.custom_minimum_size = Vector2(72, 66)
		# Top-align, not center -- the settings/help/nav icons are themselves
		# top-aligned within their taller (icon + caption) buttons, so a
		# vertically centered pill of the same height visibly overshot their
		# bottom edge.
		seed_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sidebar.visible = desktop and _sidebar_is_needed(sidebar_context)
	_apply_sidebar_width(width)
	_layout_hd_prompt_banner(desktop)
	_refresh_seed_asset()
	_refresh_background_asset()
	_refresh_seed_count_text()

func _apply_sidebar_width(viewport_width: float) -> void:
	# Every desktop page uses the same slim progression rail.
	sidebar.custom_minimum_size.x = clampf(viewport_width * 0.22, 310.0, 400.0)

func _sidebar_is_needed(_context: String) -> bool:
	return not ["play", "levels", "field_kit"].has(_context)

func _set_sidebar_context(context: String) -> void:
	sidebar_context = context
	sidebar.set_active_tab(context)
	sidebar.visible = get_viewport_rect().size.x >= 1100.0 and _sidebar_is_needed(context)
	_apply_sidebar_width(get_viewport_rect().size.x)

func _build_desktop_header() -> void:
	var forest := TextureRect.new()
	forest.name = "ForestBackdrop"
	forest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	forest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	forest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forest.modulate = Color(0.7, 0.7, 0.7, 1)
	forest.z_index = -1
	add_child(forest)
	forest_backdrop = forest
	_refresh_background_asset()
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
	sidebar_column.add_child(help_button)

func _configure_mobile_display() -> void:
	var window := get_window()
	if OS.has_feature("web"):
		# On Web/PWA exports, query the browser's CSS viewport directly so
		# HiDPI phones always get logical phone pixels (even if web_android is
		# false or screen_get_scale() reports 1.0).
		var css_w := 0.0
		var css_h := 0.0
		if Engine.has_singleton("JavaScriptBridge"):
			var raw_w = JavaScriptBridge.eval("window.innerWidth")
			var raw_h = JavaScriptBridge.eval("window.innerHeight")
			if raw_w != null and raw_h != null:
				css_w = float(raw_w)
				css_h = float(raw_h)
		if css_w <= 0.0 or css_h <= 0.0:
			var physical_web := Vector2(DisplayServer.window_get_size())
			var dpr := maxf(1.0, DisplayServer.screen_get_scale())
			css_w = physical_web.x / dpr
			css_h = physical_web.y / dpr
		var is_portrait_or_compact := css_h > css_w or css_w < 1100.0
		var target_size := Vector2i(1600, 900)
		if is_portrait_or_compact and css_w > 0.0 and css_h > 0.0:
			target_size = Vector2i(maxi(360, roundi(css_w)), maxi(480, roundi(css_h)))
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		if window.content_scale_size != target_size:
			window.content_scale_size = target_size
			_resize_shell_for_viewport.call_deferred()
		return
	var physical_size := Vector2(DisplayServer.window_get_size())
	var density := maxf(1.0, float(DisplayServer.screen_get_dpi()) / 160.0)
	# Keep high-density Android/iOS displays in logical phone units.
	var logical_size := Vector2i((physical_size / density).round())
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if window.content_scale_size != logical_size:
		window.content_scale_size = logical_size
		_resize_shell_for_viewport.call_deferred()

func _refresh_seed_count_text() -> void:
	var count := int(GameState.data.get("seeds", 0))
	if get_viewport_rect().size.x < 480.0:
		seed_count_label.text = "%d" % count
	else:
		seed_count_label.text = "%d Seeds" % count

func _refresh_header() -> void:
	_refresh_seed_count_text()
	_refresh_seed_asset()
	_update_field_note_badge()
	sidebar.refresh_profile()
	sidebar.refresh_field_notes()
	if active_tab == "play":
		sidebar.refresh_toolkit()
	if tab_instances.has(active_tab) and tab_instances[active_tab].has_method("get_header_context"):
		_set_header_context(tab_instances[active_tab].get_header_context())

func _refresh_seed_asset() -> void:
	if seed_icon == null:
		return
	var stretch := get_viewport().get_stretch_transform().get_scale().abs()
	var axis := stretch.max_axis_index()
	var pixel_scale := maxf(stretch[axis], get_viewport_rect().size.y / 768.0)
	var selected_path := JourneyArtResolution.select_path("res://assets/ui/seed.png", pixel_scale)
	if seed_icon.texture == null or seed_icon.texture.resource_path != selected_path:
		seed_icon.texture = load(selected_path) as Texture2D

func _refresh_background_asset() -> void:
	if forest_backdrop == null:
		return
	var stretch := get_viewport().get_stretch_transform().get_scale().abs()
	var axis := stretch.max_axis_index()
	var pixel_scale := maxf(stretch[axis], get_viewport_rect().size.y / 768.0)
	var selected_path := JourneyArtResolution.select_path("res://assets/backgrounds/bg_garden_gate.webp", pixel_scale)
	if forest_backdrop.texture == null or forest_backdrop.texture.resource_path != selected_path:
		forest_backdrop.texture = load(selected_path) as Texture2D

func _set_header_context(context: Dictionary) -> void:
	if context.is_empty():
		return
	context_title.text = str(context.get("title", ""))
	context_subtitle.text = str(context.get("subtitle", ""))
	context_progress.text = str(context.get("progress", ""))
	context_block.tooltip_text = str(context.get("tooltip", context_subtitle.get_parsed_text()))
	context_action.visible = context.has("action_text") and not str(context.get("action_text", "")).is_empty()
	context_action.text = str(context.get("action_text", ""))
	context_action.tooltip_text = str(context.get("action_tooltip", context_action.text))

func _on_context_action_pressed() -> void:
	if tab_instances.has(active_tab) and tab_instances[active_tab].has_method("activate_context_action"):
		tab_instances[active_tab].activate_context_action()

func _update_field_note_badge() -> void:
	if nav_buttons.has("field_kit"):
		nav_buttons["field_kit"].set_notification_badge(GameState.unread_field_note_count())

func _on_field_note_ready(_note_ids: Array) -> void:
	_update_field_note_badge()
	if active_tab != "field_kit":
		_show_field_note_popover()

func _show_field_note_popover() -> void:
	if not nav_buttons.has("field_kit"):
		return
	if field_note_popover != null and is_instance_valid(field_note_popover):
		field_note_popover.queue_free()
	field_note_popover = PanelContainer.new()
	field_note_popover.name = "FieldNotePopover"
	field_note_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	field_note_popover.custom_minimum_size = Vector2(260, 0)
	field_note_popover.modulate.a = 0.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color("173b29")
	style.border_color = Color("f1ca5e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	field_note_popover.add_theme_stylebox_override("panel", style)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	field_note_popover.add_child(body)
	var title := Label.new()
	title.text = "•  New Field Note available"
	title.add_theme_color_override("font_color", Color("f1ca5e"))
	body.add_child(title)
	var note := FieldNotes.get_field_notes_view(GameState.data["field_notes_state"]).filter(func(entry): return GameState.data["unread_field_note_ids"].has(entry["id"]))
	if note.is_empty():
		field_note_popover.queue_free()
		return
	var detail := Label.new()
	detail.text = "%s  ·  +%d Seeds" % [note[0]["title"], int(note[0]["reward"])]
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(detail)
	var view_button := Button.new()
	view_button.text = "View Note"
	view_button.pressed.connect(func():
		_select_tab("field_kit")
		field_note_popover.queue_free())
	body.add_child(view_button)
	add_child(field_note_popover)
	field_note_popover.position = nav_buttons["field_kit"].global_position + Vector2(0, nav_buttons["field_kit"].size.y + 8)
	field_note_popover.size = Vector2(260, 0)
	# Wrapped labels only report their real height once the container has
	# been laid out at its final width -- reset_size() on the same frame
	# it's created left the popover a tall, mostly-blank stale height.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(field_note_popover):
		return
	field_note_popover.reset_size()
	field_note_popover.modulate.a = 1.0
	get_tree().create_timer(7.0).timeout.connect(func():
		if is_instance_valid(field_note_popover):
			field_note_popover.queue_free()
	, CONNECT_ONE_SHOT)

func _make_rebuild_callback(tab_id: String) -> Callable:
	return func():
		if tab_instances[tab_id].visible:
			tab_instances[tab_id]._rebuild()

func _update_gating() -> void:
	var highest_unlocked: int = int(GameState.data.get("highest_unlocked_level", 1))
	nav_buttons["garden"].disabled = highest_unlocked < Onboarding.GARDEN_UNLOCK_LEVEL
	nav_buttons["trophies"].disabled = highest_unlocked < Onboarding.STORE_AND_TROPHIES_UNLOCK_LEVEL
	# NavigationButton no longer polls its art every frame, and Godot doesn't
	# emit a signal for a plain `.disabled = ...` assignment, so nudge its
	# atlas row to match now that the state is no longer read every frame.
	nav_buttons["garden"].refresh_art()
	nav_buttons["trophies"].refresh_art()

func _select_tab(tab_id: String) -> void:
	_update_gating()
	if nav_buttons[tab_id].disabled:
		var needed: int = Onboarding.GARDEN_UNLOCK_LEVEL if tab_id == "garden" else Onboarding.STORE_AND_TROPHIES_UNLOCK_LEVEL
		lock_status_label.text = "Unlocks at level %d" % needed
		lock_status_label.show()
		AudioManager.play_event("invalid")
		return
	lock_status_label.text = ""
	lock_status_label.hide()
	settings_view.visible = false
	help_view.visible = false
	if store_view != null:
		store_view.visible = false
	if tab_id != active_tab:
		AudioManager.play_event("navigation")

	for id in TAB_ORDER:
		tab_instances[id].visible = (id == tab_id)
		nav_buttons[id].button_pressed = (id == tab_id)
	active_tab = tab_id
	_set_sidebar_context(tab_id)
	if tab_id == "field_kit":
		GameState.open_field_kit()
	if tab_instances[tab_id].has_method("get_header_context"):
		_set_header_context(tab_instances[tab_id].get_header_context())

func _select_settings() -> void:
	for id in TAB_ORDER:
		tab_instances[id].visible = false
		nav_buttons[id].button_pressed = false
	settings_view.visible = true
	help_view.visible = false
	lock_status_label.text = ""
	lock_status_label.hide()
	_set_sidebar_context("settings")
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
	_set_sidebar_context("store")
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
	_set_sidebar_context("help")
	AudioManager.play_event("navigation")

func _on_level_selected(level: int) -> void:
	tab_instances["play"].load_level(level)
	_select_tab("play")

func _on_field_kit_requested(slot_index: int) -> void:
	_select_tab("field_kit")
	if tab_instances["field_kit"].has_method("focus_loadout_slot"):
		tab_instances["field_kit"].focus_loadout_slot(slot_index)

func _show_hd_pack_prompt() -> void:
	if hd_prompt_banner != null and is_instance_valid(hd_prompt_banner):
		return
	var tier: String = HDContent.recommended_tier()
	if tier.is_empty():
		return

	hd_prompt_banner = PanelContainer.new()
	hd_prompt_banner.name = "HDPackPromptBanner"
	hd_prompt_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	hd_prompt_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hd_prompt_banner.offset_left = 24
	hd_prompt_banner.offset_right = -24
	hd_prompt_banner.offset_top = -132
	hd_prompt_banner.offset_bottom = -18
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.16, 0.11, 0.94)
	style.border_color = Color("f1ca5e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	hd_prompt_banner.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	hd_prompt_banner.add_child(vbox)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)

	var title := Label.new()
	title.text = "•  %s available" % HDContent.pack_label(tier)
	title.add_theme_color_override("font_color", Color("f1ca5e"))
	title.add_theme_font_size_override("font_size", 17)
	text_col.add_child(title)

	_hd_prompt_status = Label.new()
	_hd_prompt_status.text = "Download optional high-resolution artwork (%s) for your display. You can manage this anytime in Settings." % HDContent.pack_size_hint(tier)
	_hd_prompt_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hd_prompt_status.modulate = Color(1, 1, 1, 0.88)
	text_col.add_child(_hd_prompt_status)

	_hd_prompt_download_btn = Button.new()
	_hd_prompt_download_btn.text = "Download"
	_hd_prompt_download_btn.custom_minimum_size = Vector2(116, 40)
	_hd_prompt_download_btn.pressed.connect(func():
		if HDContent.get_active_download_tier() == tier:
			HDContent.cancel_download()
		else:
			_hd_prompt_download_btn.text = "Cancel"
			_hd_prompt_dismiss_btn.visible = false
			_hd_prompt_progress.visible = true
			HDContent.download_pack(tier))
	row.add_child(_hd_prompt_download_btn)

	_hd_prompt_dismiss_btn = Button.new()
	_hd_prompt_dismiss_btn.text = "Not now"
	_hd_prompt_dismiss_btn.custom_minimum_size = Vector2(96, 40)
	_hd_prompt_dismiss_btn.pressed.connect(func():
		HDContent.dismiss_prompt()
		_close_hd_pack_prompt())
	row.add_child(_hd_prompt_dismiss_btn)

	_hd_prompt_progress = ProgressBar.new()
	_hd_prompt_progress.custom_minimum_size = Vector2(0, 16)
	_hd_prompt_progress.max_value = 100.0
	_hd_prompt_progress.visible = false
	vbox.add_child(_hd_prompt_progress)

	if not HDContent.download_progress.is_connected(_on_hd_prompt_progress):
		HDContent.download_progress.connect(_on_hd_prompt_progress)
	if not HDContent.download_finished.is_connected(_on_hd_prompt_finished):
		HDContent.download_finished.connect(_on_hd_prompt_finished)

	add_child(hd_prompt_banner)
	_layout_hd_prompt_banner(get_viewport_rect().size.x >= 1100.0)

func _layout_hd_prompt_banner(desktop: bool) -> void:
	if hd_prompt_banner == null or not is_instance_valid(hd_prompt_banner):
		return
	hd_prompt_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	if desktop:
		hd_prompt_banner.offset_left = 24
		hd_prompt_banner.offset_right = -24
		hd_prompt_banner.offset_top = -132
		hd_prompt_banner.offset_bottom = -18
	else:
		# Sit cleanly above the mobile bottom navigation bar.
		hd_prompt_banner.offset_left = 10
		hd_prompt_banner.offset_right = -10
		hd_prompt_banner.offset_top = -200
		hd_prompt_banner.offset_bottom = -84

func _on_hd_prompt_progress(tier: String, bytes_received: int, bytes_total: int) -> void:
	if hd_prompt_banner == null or not is_instance_valid(hd_prompt_banner):
		return
	_hd_prompt_progress.visible = true
	if bytes_total > 0:
		_hd_prompt_progress.value = clampf(float(bytes_received) / float(bytes_total) * 100.0, 0.0, 100.0)
		_hd_prompt_status.text = "Downloading %s: %s / %s" % [
			HDContent.pack_label(tier),
			HDContent.format_bytes(bytes_received),
			HDContent.format_bytes(bytes_total),
		]
	else:
		_hd_prompt_progress.value = 0.0
		_hd_prompt_status.text = "Downloading %s: %s" % [
			HDContent.pack_label(tier),
			HDContent.format_bytes(bytes_received),
		]

func _on_hd_prompt_finished(_tier: String, ok: bool, message: String) -> void:
	if hd_prompt_banner == null or not is_instance_valid(hd_prompt_banner):
		return
	_hd_prompt_progress.visible = false
	_hd_prompt_status.text = message
	if ok:
		_hd_prompt_download_btn.visible = false
		_hd_prompt_dismiss_btn.visible = true
		_hd_prompt_dismiss_btn.text = "Close"
		get_tree().create_timer(4.0).timeout.connect(_close_hd_pack_prompt, CONNECT_ONE_SHOT)
	else:
		_hd_prompt_download_btn.text = "Retry"
		_hd_prompt_dismiss_btn.visible = true
		_hd_prompt_dismiss_btn.text = "Not now"

func _close_hd_pack_prompt() -> void:
	if HDContent.download_progress.is_connected(_on_hd_prompt_progress):
		HDContent.download_progress.disconnect(_on_hd_prompt_progress)
	if HDContent.download_finished.is_connected(_on_hd_prompt_finished):
		HDContent.download_finished.disconnect(_on_hd_prompt_finished)
	if hd_prompt_banner != null and is_instance_valid(hd_prompt_banner):
		hd_prompt_banner.queue_free()
	hd_prompt_banner = null
