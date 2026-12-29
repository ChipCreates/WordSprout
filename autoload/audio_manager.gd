extends Node

## Godot equivalent of the original WordSprout's src/hooks/useAudio.ts:
## shuffled ambient-music playlist (auto-advancing), a round-robin SFX pool
## so rapid repeats of the same effect don't cut each other off, and the 3
## "signature motif" stingers (level-complete / major-bloom / region-complete)
## the original's audio plan calls out as one melodic family at 3 intensities,
## not interchangeable one-shots.
##
## Registered as an autoload singleton (see project.godot).

const DEFAULT_CUE_SET = preload("res://resources/audio/default_audio_cue_set.tres")

const AMBIENT_TRACKS: Array[String] = [
	"res://assets/sounds/background-music/lotus-meditation.mp3",
	"res://assets/sounds/background-music/quiet-quest.mp3",
	"res://assets/sounds/background-music/word-search-zen.mp3",
]
const REGION_AMBIENT_TRACKS := {
	"glowing-grove": "res://assets/sounds/background-music/lotus-meditation.mp3",
	"sunlit-falls": "res://assets/sounds/background-music/quiet-quest.mp3",
	"crystal-conservatory": "res://assets/sounds/background-music/word-search-zen.mp3",
	"mosswood-hollows": "res://assets/sounds/background-music/lotus-meditation.mp3",
	"cloudreach-summit": "res://assets/sounds/background-music/quiet-quest.mp3",
	"verdant-beyond": "res://assets/sounds/background-music/word-search-zen.mp3",
}
const SIGNATURE_TRACKS := {
	"level-complete": "res://assets/sounds/background-music/music_level-complete.ogg",
	"major-bloom": "res://assets/sounds/background-music/music_major-bloom.ogg",
	"region-complete": "res://assets/sounds/background-music/music_region-complete.ogg",
}

const SFX_POOL_SIZE := 4

var _music_player: AudioStreamPlayer
var _signature_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor := 0
var _playlist: Array[String] = []
var _track_index := 0
var _region_ambient_key := ""
var _ambient_crossfade: Tween
var cue_set = DEFAULT_CUE_SET

func _ready() -> void:
	_ensure_audio_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	_music_player.finished.connect(_play_next_ambient_track)

	_signature_player = AudioStreamPlayer.new()
	_signature_player.bus = "Celebration"
	add_child(_signature_player)

	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_sfx_pool.append(player)

	_playlist = AMBIENT_TRACKS.duplicate()
	_playlist.shuffle()
	_apply_volume_settings()
	# Skip auto-starting ambient MP3 playback in headless runs (CI/tests) where
	# there is no audio output and the dummy mixer can leave stream refs behind
	# on rapid quit.
	if DisplayServer.get_name() != "headless":
		_play_next_ambient_track()

func _apply_volume_settings() -> void:
	var music_muted: bool = GameState.data.get("music_muted", false)
	var music_volume: float = GameState.data.get("music_volume", 1.0)
	_music_player.volume_db = linear_to_db(music_volume) if not music_muted else -80.0
	_signature_player.volume_db = _music_player.volume_db

func _ensure_audio_buses() -> void:
	var buses := {
		"Music": "Master",
		"Ambience": "Master",
		"UI": "Master",
		"Gameplay": "Master",
		"Tile": "Gameplay",
		"Word": "Gameplay",
		"Celebration": "Master",
		"Environmental": "Ambience",
	}
	for bus_name in buses:
		var bus_index := AudioServer.get_bus_index(bus_name)
		if bus_index < 0:
			AudioServer.add_bus()
			bus_index = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(bus_index, bus_name)
		AudioServer.set_bus_send(bus_index, buses[bus_name])

func _play_next_ambient_track() -> void:
	var track_path := ""
	if _region_ambient_key != "":
		track_path = str(REGION_AMBIENT_TRACKS.get(_region_ambient_key, ""))
	elif not _playlist.is_empty():
		track_path = _playlist[_track_index]
		_track_index = (_track_index + 1) % _playlist.size()
	if track_path == "":
		return
	var stream: AudioStream = load(track_path)
	_music_player.stream = stream
	_music_player.play()

func play_region_ambience(region_key: String) -> void:
	if not REGION_AMBIENT_TRACKS.has(region_key) or _region_ambient_key == region_key:
		return
	_region_ambient_key = region_key
	if _music_player == null:
		return
	if _ambient_crossfade and _ambient_crossfade.is_valid():
		_ambient_crossfade.kill()
	var target_db := linear_to_db(float(GameState.data.get("music_volume", 1.0)))
	if bool(GameState.data.get("music_muted", false)):
		target_db = -80.0
	_ambient_crossfade = create_tween()
	_ambient_crossfade.tween_property(_music_player, "volume_db", -80.0, 0.35)
	_ambient_crossfade.tween_callback(_play_next_ambient_track)
	_ambient_crossfade.tween_property(_music_player, "volume_db", target_db, 0.5)

## Plays a one-shot SFX for a manifest event ("target-found", "bonus-found",
## "watering", etc. -- see AudioManifest.MANIFEST for the full list).
func play_event(event: String) -> void:
	var sfx_muted: bool = GameState.data.get("sfx_muted", false)
	if sfx_muted:
		return
	var path := AudioManifest.get_sfx_path(event)
	if path == "":
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	var cue: Dictionary = cue_set.get_cue(event)
	player.bus = cue["bus"]
	player.volume_db = linear_to_db(GameState.data.get("sfx_volume", 1.0) * cue["volume_scale"])
	player.pitch_scale = randf_range(cue["pitch_min"], cue["pitch_max"])
	player.stream = stream
	player.play()

## Plays one of the 3 signature-motif stingers: "level-complete",
## "major-bloom" (reserved for the biggest blooms -- see BloomEvents'
## rarity-to-intensity mapping), or "region-complete".
func play_signature(variant: String) -> void:
	var music_muted: bool = GameState.data.get("music_muted", false)
	if music_muted or not SIGNATURE_TRACKS.has(variant):
		return
	var stream: AudioStream = load(SIGNATURE_TRACKS[variant])
	if stream == null:
		return
	_signature_player.stream = stream
	_signature_player.play()

func set_music_muted(muted: bool) -> void:
	GameState.data["music_muted"] = muted
	_apply_volume_settings()

func set_sfx_muted(muted: bool) -> void:
	GameState.data["sfx_muted"] = muted

func set_music_volume(volume: float) -> void:
	GameState.data["music_volume"] = clampf(volume, 0.0, 1.0)
	_apply_volume_settings()

func set_sfx_volume(volume: float) -> void:
	GameState.data["sfx_volume"] = clampf(volume, 0.0, 1.0)

func _exit_tree() -> void:
	if _ambient_crossfade and _ambient_crossfade.is_valid():
		_ambient_crossfade.kill()
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	if _signature_player != null:
		_signature_player.stop()
		_signature_player.stream = null
	for player in _sfx_pool:
		if player != null:
			player.stop()
			player.stream = null
