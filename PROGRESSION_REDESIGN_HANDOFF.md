# Progression redesign — handoff (WP1–12 complete)

Read `PROGRESSION_REDESIGN_PLAN.md` first for the full rationale. This doc is the practical "what's actually in the tree and how to keep going" companion — written for whoever (human or agent) picks this up next with no memory of the sessions that built it.

## What's actually in the tree right now

**New files (all now wired into live gameplay unless noted):**
- `scripts/player_progression.gd` — `PlayerProgression`: XP formula, provisional 7-rank ladder, region-banded multiplier, and live rank/promotion lookups.
- `scripts/stages.gd` — `Stages`: authored/default stage synthesis, required-game gating, and per-game tuning resolution.
- `scripts/mastery.gd` — `Mastery`: weighted 0–5 star scoring and claim-once rewards, wired into the puzzle screen.
- `data/stages.json` — sparse authored content with a level-23 two-game pilot; missing levels receive synthesized progression-band games.
- `data/stages.json` — sparse authored content with one two-game pilot in each campaign region plus the level-23 integration pilot; missing levels receive synthesized progression-band games.
- `scenes/seed_store_view.tscn` / `scripts/seed_store_view.gd` — live Seed Store utility opened from the header seed balance and Garden action; purchases plant seeds, power-up charges, themes, and the Golden Crest through `GameState`.

**Edited files:**
- `autoload/game_state.gd` — added `_notification()` handling `NOTIFICATION_WM_CLOSE_REQUEST`/`NOTIFICATION_APPLICATION_PAUSED` to call `save_data()` (previously **never called during gameplay at all** — this was a pre-existing bug, not something the redesign introduced). Added three new `default_data()` fields: `xp` (int, 0), `xp_granted_discovery_ids` (Array, empty), `stage_progress` (Dictionary, empty).
- `scripts/level_flow.gd` — `complete_level()` now increments `GameState.data["total_puzzle_completions"]` (previously declared but never incremented anywhere).
- `scripts/puzzle_view.gd`:
  - `_on_hint_pressed()` now increments `GameState.data["powerups_used"]` and calls `GameState.record_field_note_event({"kind": "powerup_used"})` (previously the only working powerup — Hint — didn't count toward its own achievement stat).
  - New member var `remedy_earned_this_level: int`, reset in `_generate()`, incremented in `_on_word_selected()`'s bonus-found branch whenever `GardenManager.maybe_earn_remedy_from_bonus_word()` returns true.
  - `_complete_level()` calls `GameState.save_data()` at the end (the one real gameplay save checkpoint — deliberately **not** inside `LevelFlow.complete_level()` itself, because `tests/gameplay_contract.gd` calls that function directly and a save there would silently overwrite whoever's real `user://save.json` happens to be running the test suite on that machine).
- `_complete_level()` computes XP using the active game's bonus/no-hint/discovery breakdown, region multiplier, and active game `xp_multiplier`, then inserts an `{"kind": "xp-award", "xp_earned", "total_xp"}` presentation event.
- `scripts/garden_manager.gd` — `register_blooms()` now grants a one-time `PlayerProgression.XP_SOURCES["new_rarity_tier"]` (50) XP bonus the first time a rarity tier is ever bloomed, tracked via `GameState.data["xp_granted_discovery_ids"]` (mirrors the `unlocked_achievements` already-granted-set pattern — never re-awarded for the same tier).
- `scripts/presentation_queue.gd` — added `"xp-award": 3` to `KIND_ORDER` (same tier as `"reward-summary"`; insertion order in the events array decides which shows first — `puzzle_view.gd` appends `xp-award` before `reward-summary`, so that's the display order).
- `scripts/presentation_celebration.gd` — added `"xp-award"` cases to `_badge_for_kind` (🌟), `_accent_for_kind` (`#8ecae6`), `_copy_for_event` (title `"+N XP"`, detail `"N XP total"`).
- `tests/gameplay_contract.gd` — added `_test_progression_schema_contract()`, `_test_progression_modules_contract()`, `_test_garden_discovery_xp_contract()`, all registered in `_run()`; updated `_test_presentation_order()`'s input/expected-output to include `"xp-award"`; added `total_puzzle_completions` assertions to `_test_level_completion_and_replay()`.

## What's deliberately NOT done yet (don't be surprised)

- **`BotanistRanks` has been retired.** The sidebar reads `PlayerProgression.get_rank()` and `get_rank_progress()`, while `LevelFlow.queue_xp_promotion()` owns rank-promotion events after XP is awarded. The old level-driven rank ceremony is no longer a competing live path.
- **XP triggers rank-up celebrations.** `puzzle_view.gd` queues the promotion after applying the current game's XP award, before building the presentation sequence.
- **`Stages`/`Mastery` are active in the puzzle flow.** The active game drives tuning and XP, `StageProgress` resumes the next required game, and `LevelFlow` gates frontier advancement until required games are complete.
- **XP/rank UI is live in the persistent sidebar.** `context_sidebar.gd` reads `PlayerProgression` and displays the current rank, XP total, and rank progress; `main_shell.gd` refreshes it through the existing header refresh timer.
- **Stage progress and mastery UI are live on the Play tab.** `puzzle_view.gd` displays required-game position, weighted mastery stars, and the claim-once mastery reward for authored multi-game stages.

## How to verify the current state

1. Run the contract-test scene: `mcp__godot-mcp-toolkit__game_start` with `scene_path: "res://tests/gameplay_contract.tscn"`, then check the log (`debugger_get_log`) for `gameplay-contract: passed`. This is the fast way to confirm progression and UI state contracts.
2. Whole-project compile check: run `script_check` across the 78 project GDScript files outside `addons/godot_mcp_toolkit/`; the current run reported all files valid with no diagnostics. The optional `lsp_project_diagnostics` command remains an editor-side equivalent when exposed by the MCP host.
3. Live playtest sanity check: start `res://scenes/main_shell.tscn` and capture the Play tab. The current smoke run reached the live board with XP/rank, stage progress, mastery, and tactical toolkit visible; the post-stop Godot console reported zero errors and warnings. A completion-celebration screenshot remains useful when validating XP pacing changes.

## A known environment gotcha

The Godot editor process hung completely (every single MCP toolkit call timed out, including a plain `editor_screenshot`) **twice** across the sessions that built this. Both times, the fix was: find the two `Godot_v4.7.2*` PIDs via `tasklist`, `taskkill //F` both, then `mcp__godot__launch_editor` fresh and wait ~10–15s before the next toolkit call. No work was ever lost — the project files on disk are unaffected by an editor hang. If a `script_check`/`game_start`/etc. call times out and a retry after a few seconds also times out, don't keep retrying — go straight to the kill-and-relaunch cycle.

## Picking up after WP11

The multi-game flow, rank migration, progression UI, first content pilot, progression save hardening, and Seed Store are now landed. Remaining work is optional content expansion, runtime XP pacing validation, and release preparation.

Completed in WP8–WP12:

- Active stage games are loaded and apply word-source, difficulty, modifier, theme, XP, and mastery metadata.
- `GameState` persists completed game indices and resumes the next required game.
- `LevelFlow` gates frontier advancement and stage rewards on required-game completion.
- The Play tab displays stage progress and game position without changing the level-map navigation model.
- Level 23 provides the authored multi-game pilot used by the contract tests.
- Levels 10, 25, 35, 45, 60, and 80 provide one authored two-game pilot per campaign region; synthesized games still fill each region’s required-game floor.
- The sidebar and Play tab surface the live XP/rank and stage/mastery state without changing level-map navigation.
- Progression save fields are type-normalized on load and before writes; write failures are surfaced instead of being silently ignored.
- The Seed Store smoke test opened the live utility view with the current seed balance and catalog; its runtime log contained no errors.

## Open design question after WP11

`PlayerProgression.RANKS` currently has 7 provisional ranks with placeholder XP thresholds (0/500/1500/3500/7000/13000/22000). Runtime playtesting is still required before release to validate pacing against actual XP-earning rates; no threshold changes should be made from static inspection alone.
