# Progression redesign — handoff (WP1–7 complete)

Read `PROGRESSION_REDESIGN_PLAN.md` first for the full rationale. This doc is the practical "what's actually in the tree and how to keep going" companion — written for whoever (human or agent) picks this up next with no memory of the sessions that built it.

## What's actually in the tree right now

**New files (all currently unwired-by-default except where noted):**
- `scripts/player_progression.gd` — `PlayerProgression`: XP formula (`calculate_xp`), rank ladder (`RANKS`, provisional 7-rank Seedling→Master Gardener), region-banded multiplier (`REGION_XP_MULTIPLIER`), rank lookups (`get_rank`, `get_rank_progress`, `get_promotion`) shaped as a drop-in sibling of `BotanistRanks`.
- `scripts/stages.gd` — `Stages`: `get_stage(level)` returns `{level, games}`, synthesizing one implicit single-game default for any level with no entry in `data/stages.json`. `all_required_games_completed(stage, games_completed)` is the guard WP8 needs.
- `scripts/mastery.gd` — `Mastery`: `compute_mastery(stage, progress)` (star rating 0–5), `claim_mastery_reward(progress, level_id, reward_key, reward_seeds)` (claim-once, mirrors `FieldNotes.claim_field_note`).
- `data/stages.json` — currently just `{}`. Sparse by design; WP11 is where real entries get authored.

**Edited files:**
- `autoload/game_state.gd` — added `_notification()` handling `NOTIFICATION_WM_CLOSE_REQUEST`/`NOTIFICATION_APPLICATION_PAUSED` to call `save_data()` (previously **never called during gameplay at all** — this was a pre-existing bug, not something the redesign introduced). Added three new `default_data()` fields: `xp` (int, 0), `xp_granted_discovery_ids` (Array, empty), `stage_progress` (Dictionary, empty).
- `scripts/level_flow.gd` — `complete_level()` now increments `GameState.data["total_puzzle_completions"]` (previously declared but never incremented anywhere).
- `scripts/puzzle_view.gd`:
  - `_on_hint_pressed()` now increments `GameState.data["powerups_used"]` and calls `GameState.record_field_note_event({"kind": "powerup_used"})` (previously the only working powerup — Hint — didn't count toward its own achievement stat).
  - New member var `remedy_earned_this_level: int`, reset in `_generate()`, incremented in `_on_word_selected()`'s bonus-found branch whenever `GardenManager.maybe_earn_remedy_from_bonus_word()` returns true.
  - `_complete_level()` calls `GameState.save_data()` at the end (the one real gameplay save checkpoint — deliberately **not** inside `LevelFlow.complete_level()` itself, because `tests/gameplay_contract.gd` calls that function directly and a save there would silently overwrite whoever's real `user://save.json` happens to be running the test suite on that machine).
  - `_complete_level()` also now computes XP via `PlayerProgression.calculate_xp()` using `bonus_words_this_level`, `not hint_used_this_level`, `remedy_earned_this_level`, the level's `RegionTuning.region_id_for_level()`, and `Stages.get_stage(playing_level)["games"][0]["xp_multiplier"]` (always `1.0` today), adds it to `GameState.data["xp"]`, and inserts a `{"kind": "xp-award", "xp_earned", "total_xp"}` presentation event between the rank-promotion/milestone events and the `reward-summary` event.
- `scripts/garden_manager.gd` — `register_blooms()` now grants a one-time `PlayerProgression.XP_SOURCES["new_rarity_tier"]` (50) XP bonus the first time a rarity tier is ever bloomed, tracked via `GameState.data["xp_granted_discovery_ids"]` (mirrors the `unlocked_achievements` already-granted-set pattern — never re-awarded for the same tier).
- `scripts/presentation_queue.gd` — added `"xp-award": 3` to `KIND_ORDER` (same tier as `"reward-summary"`; insertion order in the events array decides which shows first — `puzzle_view.gd` appends `xp-award` before `reward-summary`, so that's the display order).
- `scripts/presentation_celebration.gd` — added `"xp-award"` cases to `_badge_for_kind` (🌟), `_accent_for_kind` (`#8ecae6`), `_copy_for_event` (title `"+N XP"`, detail `"N XP total"`).
- `tests/gameplay_contract.gd` — added `_test_progression_schema_contract()`, `_test_progression_modules_contract()`, `_test_garden_discovery_xp_contract()`, all registered in `_run()`; updated `_test_presentation_order()`'s input/expected-output to include `"xp-award"`; added `total_puzzle_completions` assertions to `_test_level_completion_and_replay()`.

## What's deliberately NOT done yet (don't be surprised)

- **`BotanistRanks` is still fully wired and unchanged.** `context_sidebar.gd`'s profile block and `level_flow.gd::_queue_frontier_promotion` still read from it, not from `PlayerProgression`. This is intentional — retiring it is WP9, staged *after* XP has real data flowing through it, specifically so players never see two competing rank-promotion ceremonies (the old level-driven one and a new XP-driven one) fire on the same completion.
- **XP never triggers a rank-up celebration.** `PlayerProgression.get_promotion()` exists and is tested, but nothing calls it from a live event yet. That's part of WP9.
- **`Stages`/`Mastery` are read in exactly one place** (`puzzle_view.gd::_complete_level()` reads `Stages.get_stage(playing_level)["games"][0]["xp_multiplier"]`, nothing else). No multi-game sequencing exists — every level still plays exactly one puzzle. That's WP8.
- **No UI shows XP, rank, or mastery anywhere** except the transient `"xp-award"` celebration toast. That's WP10.

## How to verify the current state

1. Run the contract-test scene: `mcp__godot-mcp-toolkit__game_start` with `scene_path: "res://tests/gameplay_contract.tscn"`, then check the log (`debugger_get_log`) for `gameplay-contract: passed`. This is the fast, no-UI way to confirm nothing regressed.
2. Whole-project compile check: `mcp__godot-mcp-toolkit__lsp_project_diagnostics` — should report all scripts clean (74 at the time of writing; will grow as WP8+ adds files).
3. Live playtest sanity check (what was actually done to confirm WP6/7 end-to-end): start `res://scenes/main_shell.tscn`, then from `execute_code` (runtime channel) call `get_node('/root/MainShell/Shell/VBox/Content/PuzzleView').call('_complete_level')` to force a completion without playing it out, and screenshot — you should see a distinct blue-accented "+N XP / N XP total" celebration card in the sequence, with the number matching `100 (base) + 8×bonus_words + 25 (if no hint) + 5×remedy_earned`, scaled by the level's region multiplier.

## A known environment gotcha

The Godot editor process hung completely (every single MCP toolkit call timed out, including a plain `editor_screenshot`) **twice** across the sessions that built this. Both times, the fix was: find the two `Godot_v4.7.2*` PIDs via `tasklist`, `taskkill //F` both, then `mcp__godot__launch_editor` fresh and wait ~10–15s before the next toolkit call. No work was ever lost — the project files on disk are unaffected by an editor hang. If a `script_check`/`game_start`/etc. call times out and a retry after a few seconds also times out, don't keep retrying — go straight to the kill-and-relaunch cycle.

## Picking up at WP8 (multi-game-per-stage flow)

This is "the big one" flagged in the plan as likely needing its own further split. Concretely, it needs:

1. **`puzzle_view.gd`**: add `playing_game_index: int = 0`. In `_generate()`, fetch `var game := Stages.get_stage(playing_level)["games"][playing_game_index]` and merge `game["difficulty_override"]` into the difficulty dict already built there (same delta-merge shape as `RegionTuning.apply_region_difficulty_bias` — look at that function for the exact merge pattern to copy) and `game["word_source"]` into the `CategoryLoader.get_puzzle_words()` request dict. For every level today (`Stages.get_stage()` synthesizing the implicit default), both merges are no-ops.
2. **A `StageProgress` read/write helper** — probably belongs on `GameState` itself (mirroring `record_field_note_event`/`claim_field_note`'s shape): something like `GameState.record_game_completed(level, game_index)` that reads `GameState.data["stage_progress"][str(level)]` (defaulting to `{"games_completed": [], ...}` if absent), appends `game_index` to `games_completed` if not already there, and writes it back.
3. **`LevelFlow.complete_level()`'s frontier-advance guard**: currently unconditionally does `highest_unlocked_level = max(old_frontier, playing_level + 1)`. Needs to only do that when `Stages.all_required_games_completed(stage, games_completed)` is true — for every level with no stage data this is trivially true after the one implicit game completes, so **no behavior change for any un-migrated level**. Watch `tests/gameplay_contract.gd::_test_level_completion_and_replay()` and `_test_region_rewards_are_exactly_once()` closely here — they call `LevelFlow.complete_level()` directly and assert exact frontier/seed values; make sure the guard doesn't change those for a level with no stage data (level 1 and level 20/21 in those tests both have no `data/stages.json` entries, so they should be unaffected, but verify).
4. **A small "Game 2 of 3" sequencing UI** inside the Play tab — a sub-header above the board, visible only when `Stages.get_stage(playing_level)["games"].size() > 1`. Don't touch `levels_view.gd`'s one-button-per-level model for this pass; the plan explicitly scopes that as a later, purely additive UI change.
5. Once 1–4 land and are tested, WP11 (authoring one real pilot multi-game level in `data/stages.json`) becomes possible to verify end-to-end.

## Open design question inherited into WP8/WP9

`PlayerProgression.RANKS` currently has 7 provisional ranks with placeholder XP thresholds (0/500/1500/3500/7000/13000/22000) — nobody has tuned these against real XP-earning rates yet (a typical level currently earns roughly 100–170 XP per the formula, so the first rank-up would happen after ~3-5 levels at these thresholds). Whoever does WP9 should sanity-check this curve against actual playtesting before it goes live, since it directly replaces `BotanistRanks`' pacing (which promotes roughly every 3 levels for the first 20 levels).
