class_name LevelFlow
extends RefCounted

## Godot equivalent of the level-completion orchestration in the original
## WordSprout's src/hooks/useWordSearchGame.ts (the `submitSelection`/
## `revealAndSolveWord` "all target words found" branch, plus
## queueFrontierPromotion/queueMilestone/queueRegionRewards). Mirrors
## garden_manager.gd's role for the garden: the pure domain modules
## (PlayerProgression, Milestones, Regions, PlantAffliction via GardenManager)
## stay data/logic-only; this is the one place that sequences them together
## and mutates GameState.data for a level completion.

## Ephemeral presentation queues -- NOT persisted, matching the original's
## promotionQueue/milestoneQueue React state (not SaveData fields).
static var promotion_queue: Array = []
static var milestone_queue: Array = []

static func dismiss_promotion() -> void:
	if not promotion_queue.is_empty():
		promotion_queue.pop_front()

static func dismiss_milestone() -> void:
	if not milestone_queue.is_empty():
		milestone_queue.pop_front()

static func dismiss_presentation_event(event: Dictionary) -> void:
	## Consume only after its celebration has finished. The queues remain
	## ephemeral, but the visual coordinator now owns their timing.
	match str(event.get("kind", "")):
		"rank-promotion":
			dismiss_promotion()
		"milestone", "region-transition":
			dismiss_milestone()

## Call once when every target word in the current puzzle has been found.
## `bonus_words_this_level_count`: how many bonus words were found in THIS
## puzzle (resets each level -- track it in the puzzle screen).
## `reward_multiplier`: 2 if the Nitrogen Booster powerup is active, else 1.
## `game_index` is optional so existing callers remain single-game compatible.
## Returns {"seeds_earned": int, "is_frontier": bool, "stage_complete": bool}.
static func complete_level(playing_level: int, category: String, hint_used_this_level: bool, bonus_words_this_level_count: int, reward_multiplier: int = 1, rng: RandomNumberGenerator = null, game_index: int = 0) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var old_frontier: int = int(GameState.data["highest_unlocked_level"])
	var stage: Dictionary = Stages.get_stage(playing_level)
	var prior_progress := GameState.get_stage_progress(playing_level)
	var was_game_completed: bool = prior_progress["games_completed"].has(game_index)
	var progress := GameState.record_game_completed(playing_level, game_index, bonus_words_this_level_count, hint_used_this_level)
	var stage_complete: bool = Stages.all_required_games_completed(stage, progress["games_completed"])
	var is_frontier: bool = playing_level == old_frontier and stage_complete

	var completed_levels: Array = GameState.data["completed_levels"]
	var is_replay: bool = completed_levels.has(playing_level)
	if not is_replay and stage_complete:
		completed_levels = completed_levels.duplicate()
		completed_levels.append(playing_level)
		GameState.data["completed_levels"] = completed_levels

	if stage_complete:
		GameState.data["highest_unlocked_level"] = max(old_frontier, playing_level + 1)
	GameState.data["total_puzzle_completions"] = int(GameState.data["total_puzzle_completions"]) + 1
	GameState.record_field_note_event({ "kind": "puzzle_completed", "is_frontier": is_frontier, "hint_used": hint_used_this_level, "category": category })
	if not hint_used_this_level:
		GameState.data["levels_completed_without_hint"] = int(GameState.data["levels_completed_without_hint"]) + 1

	var categories_seen: Array = GameState.data["categories_seen"]
	var seen_bump: int = 0 if categories_seen.has(category) else 1
	GameState.data["unique_categories_completed"] = max(int(GameState.data["unique_categories_completed"]), categories_seen.size() + seen_bump)
	GameState.data["max_bonus_words_in_level"] = max(int(GameState.data["max_bonus_words_in_level"]), bonus_words_this_level_count)

	GardenManager.advance_puzzle_completion_afflictions(rng)

	var reward: int = 0
	if stage_complete:
		reward = Economy.REWARDS["REPLAY_COMPLETE_SEEDS"] if is_replay else Economy.REWARDS["LEVEL_COMPLETE_SEEDS"]
	var seeds_earned: int = reward * reward_multiplier
	GameState.data["seeds"] = int(GameState.data["seeds"]) + seeds_earned

	if is_frontier:
		_queue_milestone(playing_level)
		_queue_region_rewards(playing_level)

	return { "seeds_earned": seeds_earned, "is_frontier": is_frontier, "stage_complete": stage_complete, "game_already_completed": was_game_completed }

## Queues the XP-driven rank promotion after the current completion has
## awarded XP. The presentation kind stays unchanged for UI compatibility.
static func queue_xp_promotion(old_xp: int, new_xp: int) -> void:
	var promotion: Variant = PlayerProgression.get_promotion(old_xp, new_xp)
	if promotion == null:
		return
	for existing in promotion_queue:
		if str(existing.get("to", {}).get("title", "")) == str(promotion["to"].get("title", "")):
			return
	promotion_queue.append(promotion)

static func _queue_milestone(completed_level: int) -> void:
	if not Milestones.is_milestone_level(completed_level):
		return
	for existing in milestone_queue:
		if existing["kind"] == "milestone" and existing["level"] == completed_level:
			return
	milestone_queue.append({ "kind": "milestone", "level": completed_level })

## Shared by both region-reward claim sites below: builds the claim key,
## checks/records it in `claimed`, and (if not already claimed) grants the
## seeds and builds the "region-transition" event. Returns
## {"claimed": <possibly-duplicated-and-appended Array>, "event": Dictionary or null}
## so callers can thread `claimed` through and collect events exactly as
## the original inline blocks did.
static func _claim_region_reward(claimed: Array, region_id: String, kind: String, level: int, seeds: int) -> Dictionary:
	var key: String = Regions.region_reward_claim_key(region_id, kind)
	if claimed.has(key):
		return { "claimed": claimed, "event": null }
	var updated_claimed: Array = claimed.duplicate()
	updated_claimed.append(key)
	GameState.data["seeds"] = int(GameState.data["seeds"]) + seeds
	var event: Dictionary = { "kind": "region-transition", "region_id": region_id, "transition": kind, "reward_seeds": seeds, "level": level }
	return { "claimed": updated_claimed, "event": event }

## Grants a region's entry/completion Seed reward exactly once, ever, per
## save -- claimed_region_rewards is the actual exactly-once source of
## truth. Regions are contiguous with no gaps, so completing a region's
## final level is exactly the moment the frontier crosses into the next one.
static func _queue_region_rewards(completed_level: int) -> void:
	var region: Dictionary = Regions.region_for_level(completed_level)
	if completed_level != region["end"]:
		return
	var claimed: Array = GameState.data["claimed_region_rewards"]
	var events: Array = []

	var completion_result: Dictionary = _claim_region_reward(claimed, region["id"], "completion", completed_level, int(region["completion_reward"]["seeds"]))
	claimed = completion_result["claimed"]
	if completion_result["event"] != null:
		events.append(completion_result["event"])

	var next_region: Dictionary = Regions.region_for_level(completed_level + 1)
	if next_region["id"] != region["id"] and next_region["entry_reward"] != null:
		var entry_result: Dictionary = _claim_region_reward(claimed, next_region["id"], "entry", completed_level, int(next_region["entry_reward"]["seeds"]))
		claimed = entry_result["claimed"]
		if entry_result["event"] != null:
			events.append(entry_result["event"])

	GameState.data["claimed_region_rewards"] = claimed
	if not events.is_empty():
		milestone_queue.append_array(events)
