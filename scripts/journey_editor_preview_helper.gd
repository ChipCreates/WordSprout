class_name JourneyEditorPreviewHelper
extends RefCounted

## Shared by the editor-preview `_process` loops in JourneyBackgroundMotion,
## journey_motion_editor.gd and journey_parallax_editor.gd (and any other script
## that plays back an authored "cycle" AnimationPlayer track while editing).

const CYCLE_ANIMATION_NAME := "cycle"

## Starts the AnimationPlayer's cycle preview if it isn't already playing, then
## advances it by delta. Callers are responsible for walking to their own
## AnimationPlayer node; this only owns the "play if not playing + advance" part.
static func advance_cycle_preview(player: AnimationPlayer, delta: float) -> void:
	if player == null:
		push_warning("JourneyEditorPreviewHelper: cannot advance a null AnimationPlayer")
		return
	if not player.is_playing():
		player.play(CYCLE_ANIMATION_NAME)
	player.advance(delta)
