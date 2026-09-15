class_name Mastery
extends RefCounted

## Per-stage completion-depth scoring, independent of both content
## progression (Stages) and player progression (PlayerProgression).
## The puzzle screen uses this module for authored multi-game stages. Rewards
## are claimed, not auto-granted, mirroring FieldNotes' completed/claimed split
## rather than Regions' auto-grant-on-completion pattern.

const MASTERY_THRESHOLDS := {
	"one_star": 0.25,
	"two_star": 0.5,
	"three_star": 0.75,
	"four_star": 0.9,
	"five_star": 1.0,
}

## `stage` from Stages.get_stage(level); `progress` a StageProgress record
## (GameState.data["stage_progress"][level_id], or {} for a never-played
## stage). Returns {"stars": int, "ratio": float, "fully_mastered": bool}.
static func compute_mastery(stage: Dictionary, progress: Dictionary) -> Dictionary:
	var games: Array = stage.get("games", [])
	var games_completed: Array = progress.get("games_completed", [])
	var total_weight := 0.0
	var earned_weight := 0.0
	for index in range(games.size()):
		var game: Dictionary = games[index]
		var weight: float = float(game.get("mastery_weight", 1.0))
		total_weight += weight
		if games_completed.has(index):
			earned_weight += weight
	var ratio: float = earned_weight / total_weight if total_weight > 0.0 else 0.0
	var stars := 0
	if ratio >= MASTERY_THRESHOLDS["five_star"]:
		stars = 5
	elif ratio >= MASTERY_THRESHOLDS["four_star"]:
		stars = 4
	elif ratio >= MASTERY_THRESHOLDS["three_star"]:
		stars = 3
	elif ratio >= MASTERY_THRESHOLDS["two_star"]:
		stars = 2
	elif ratio >= MASTERY_THRESHOLDS["one_star"]:
		stars = 1
	return { "stars": stars, "ratio": ratio, "fully_mastered": ratio >= 1.0 }

## Mirrors FieldNotes.claim_field_note's pure null-or-{state,reward} shape:
## returns null if already claimed, else a new progress dict (caller writes
## it back into GameState.data) plus the reward amount. `reward_seeds` is a
## caller-supplied placeholder -- mastery reward tuning is content work, not
## architecture.
static func claim_mastery_reward(progress: Dictionary, level_id: String, reward_key: String, reward_seeds: int) -> Variant:
	var claimed: Array = progress.get("claimed_rewards", [])
	var claim_key := "%s:%s" % [level_id, reward_key]
	if claimed.has(claim_key):
		return null
	var next: Dictionary = progress.duplicate(true)
	var next_claimed: Array = claimed.duplicate()
	next_claimed.append(claim_key)
	next["claimed_rewards"] = next_claimed
	return { "state": next, "reward": reward_seeds }
