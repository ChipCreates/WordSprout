extends Control

@onready var reduced_motion: CheckButton = $Margin/Column/ReducedMotion
@onready var particles_enabled: CheckButton = $Margin/Column/ParticlesEnabled
@onready var high_contrast: CheckButton = $Margin/Column/HighContrast
@onready var large_text: CheckButton = $Margin/Column/LargeText
@onready var no_timers: CheckButton = $Margin/Column/NoTimers

func _ready() -> void:
	reduced_motion.toggled.connect(_set_preference.bind("reduced_motion"))
	particles_enabled.toggled.connect(_set_preference.bind("particles_enabled"))
	high_contrast.toggled.connect(_set_preference.bind("high_contrast"))
	large_text.toggled.connect(_set_preference.bind("large_text"))
	no_timers.toggled.connect(_set_preference.bind("no_timers"))
	_refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and is_node_ready():
		_refresh()

func _refresh() -> void:
	var data: Dictionary = GameState.data
	reduced_motion.button_pressed = bool(data.get("reduced_motion", false))
	particles_enabled.button_pressed = bool(data.get("particles_enabled", true))
	high_contrast.button_pressed = bool(data.get("high_contrast", false))
	large_text.button_pressed = bool(data.get("large_text", false))
	no_timers.button_pressed = bool(data.get("no_timers", false))

func _set_preference(enabled: bool, key: String) -> void:
	GameState.data[key] = enabled
