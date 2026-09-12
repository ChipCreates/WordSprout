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

func _set_preference(enabled: bool, key: String) -> void:
	GameState.data[key] = enabled
