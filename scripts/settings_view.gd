extends Control

@onready var reduced_motion: CheckButton = $SettingsCard/Margin/Column/ReducedMotion
@onready var particles_enabled: CheckButton = $SettingsCard/Margin/Column/ParticlesEnabled
@onready var high_contrast: CheckButton = $SettingsCard/Margin/Column/HighContrast
@onready var color_blind_safe: CheckButton = $SettingsCard/Margin/Column/ColorBlindSafe
@onready var reading_friendly_text: CheckButton = $SettingsCard/Margin/Column/ReadingFriendlyText
@onready var large_text: CheckButton = $SettingsCard/Margin/Column/LargeText
@onready var no_timers: CheckButton = $SettingsCard/Margin/Column/NoTimers
@onready var music_muted: CheckButton = $SettingsCard/Margin/Column/MusicMuted
@onready var sfx_muted: CheckButton = $SettingsCard/Margin/Column/SfxMuted
@onready var music_volume: HSlider = $SettingsCard/Margin/Column/MusicVolume
@onready var sfx_volume: HSlider = $SettingsCard/Margin/Column/SfxVolume
@onready var column: VBoxContainer = $SettingsCard/Margin/Column

var _hd_section_status: Label
var _hd_progress_bar: ProgressBar
var _hd_buttons: Dictionary = {}

func _ready() -> void:
	reduced_motion.toggled.connect(_set_preference.bind("reduced_motion"))
	particles_enabled.toggled.connect(_set_preference.bind("particles_enabled"))
	high_contrast.toggled.connect(_set_preference.bind("high_contrast"))
	color_blind_safe.toggled.connect(_set_preference.bind("color_blind_safe"))
	reading_friendly_text.toggled.connect(_set_preference.bind("reading_friendly_text"))
	large_text.toggled.connect(_set_preference.bind("large_text"))
	no_timers.toggled.connect(_set_preference.bind("no_timers"))
	music_muted.toggled.connect(AudioManager.set_music_muted)
	sfx_muted.toggled.connect(AudioManager.set_sfx_muted)
	music_volume.value_changed.connect(AudioManager.set_music_volume)
	sfx_volume.value_changed.connect(AudioManager.set_sfx_volume)
	if HDContent.is_supported_platform():
		_build_hd_content_section()
		HDContent.pack_state_changed.connect(_on_hd_pack_state_changed)
		HDContent.download_progress.connect(_on_hd_download_progress)
		HDContent.download_finished.connect(_on_hd_download_finished)
	_refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and is_node_ready():
		_refresh()

func _refresh() -> void:
	var data: Dictionary = GameState.data
	reduced_motion.button_pressed = bool(data.get("reduced_motion", false))
	particles_enabled.button_pressed = bool(data.get("particles_enabled", true))
	high_contrast.button_pressed = bool(data.get("high_contrast", false))
	color_blind_safe.button_pressed = bool(data.get("color_blind_safe", false))
	reading_friendly_text.button_pressed = bool(data.get("reading_friendly_text", false))
	large_text.button_pressed = bool(data.get("large_text", false))
	no_timers.button_pressed = bool(data.get("no_timers", false))
	music_muted.button_pressed = bool(data.get("music_muted", false))
	sfx_muted.button_pressed = bool(data.get("sfx_muted", false))
	music_volume.value = float(data.get("music_volume", 1.0))
	sfx_volume.value = float(data.get("sfx_volume", 1.0))
	_refresh_hd_section()

func _set_preference(enabled: bool, key: String) -> void:
	GameState.data[key] = enabled

func _build_hd_content_section() -> void:
	var heading := Label.new()
	heading.name = "HDContentHeading"
	heading.text = "Additional Content"
	heading.add_theme_color_override("font_color", Color(0.62, 0.85, 0.48, 1))
	heading.add_theme_font_size_override("font_size", 22)
	column.add_child(heading)

	var intro := Label.new()
	intro.text = "Optional higher-resolution artwork packs for sharper visuals on high-DPI screens."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.modulate = Color(1, 1, 1, 0.8)
	column.add_child(intro)

	_hd_section_status = Label.new()
	_hd_section_status.name = "HDContentStatus"
	_hd_section_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hd_section_status.add_theme_color_override("font_color", Color(0.96, 0.86, 0.5, 1))
	column.add_child(_hd_section_status)

	_hd_progress_bar = ProgressBar.new()
	_hd_progress_bar.name = "HDContentProgress"
	_hd_progress_bar.custom_minimum_size = Vector2(0, 20)
	_hd_progress_bar.max_value = 100.0
	_hd_progress_bar.visible = false
	column.add_child(_hd_progress_bar)

	var row := HBoxContainer.new()
	row.name = "HDContentButtons"
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)

	for tier in HDContent.available_tiers():
		var button := Button.new()
		button.name = "HDPackButton_%s" % tier
		button.custom_minimum_size = Vector2(0, 42)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_hd_button_pressed.bind(tier))
		row.add_child(button)
		_hd_buttons[tier] = button

func _refresh_hd_section() -> void:
	if _hd_section_status == null:
		return
	var active_tier: String = HDContent.get_active_download_tier()
	var installed_tier: String = HDContent.get_installed_tier()
	if not active_tier.is_empty():
		_hd_section_status.text = "Downloading %s..." % HDContent.pack_label(active_tier)
		_hd_progress_bar.visible = true
	elif not installed_tier.is_empty():
		_hd_section_status.text = "Installed: %s" % HDContent.pack_label(installed_tier)
		_hd_progress_bar.visible = false
	else:
		var rec: String = HDContent.recommended_tier()
		if not rec.is_empty():
			_hd_section_status.text = "Recommended for this display: %s (%s)" % [HDContent.pack_label(rec), HDContent.pack_size_hint(rec)]
		else:
			_hd_section_status.text = "Using standard 1x artwork."
		_hd_progress_bar.visible = false

	for tier in _hd_buttons:
		var button: Button = _hd_buttons[tier]
		if active_tier == tier:
			button.text = "Cancel %s" % tier
			button.disabled = false
		elif not active_tier.is_empty():
			button.text = "Download %s (%s)" % [tier, HDContent.pack_size_hint(tier)]
			button.disabled = true
		elif HDContent.is_pack_installed(tier):
			button.text = "Remove %s" % tier
			button.disabled = false
		else:
			button.text = "Download %s (%s)" % [tier, HDContent.pack_size_hint(tier)]
			button.disabled = false

func _on_hd_button_pressed(tier: String) -> void:
	if HDContent.get_active_download_tier() == tier:
		HDContent.cancel_download()
	elif HDContent.is_pack_installed(tier):
		HDContent.remove_pack(tier)
	else:
		HDContent.download_pack(tier)

func _on_hd_pack_state_changed(_tier: String) -> void:
	_refresh_hd_section()

func _on_hd_download_progress(tier: String, bytes_received: int, bytes_total: int) -> void:
	if _hd_section_status == null:
		return
	_hd_progress_bar.visible = true
	if bytes_total > 0:
		_hd_progress_bar.value = clampf(float(bytes_received) / float(bytes_total) * 100.0, 0.0, 100.0)
		_hd_section_status.text = "Downloading %s: %s / %s" % [
			HDContent.pack_label(tier),
			HDContent.format_bytes(bytes_received),
			HDContent.format_bytes(bytes_total),
		]
	else:
		_hd_progress_bar.value = 0.0
		_hd_section_status.text = "Downloading %s: %s" % [
			HDContent.pack_label(tier),
			HDContent.format_bytes(bytes_received),
		]

func _on_hd_download_finished(_tier: String, ok: bool, message: String) -> void:
	if _hd_section_status == null:
		return
	_hd_progress_bar.visible = false
	_refresh_hd_section()
	_hd_section_status.text = message
	_hd_section_status.add_theme_color_override("font_color", Color(0.62, 0.85, 0.48, 1) if ok else Color(0.96, 0.65, 0.45, 1))
