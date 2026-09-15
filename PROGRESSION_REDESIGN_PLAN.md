# WordSprout Progression Redesign — Architecture Proposal

> Board rollout: levels 1–2 are square; from level 3, odd levels use a diamond and even levels a triangle inside the square grid. Masked cells are empty and unselectable. Campaign difficulty grows smoothly per level through diagonal/reversed placement and overlap pressure. Shape-preserving fallback retains all targets, expanding the grid only when necessary.

> Current rollout (September 14): all levels now require multiple games. The minimum is 3 for levels 1–5, 5 for 6–10, 10 for 11–20, 20 for 21–30, then 10 additional games per ten-level band. Authored stages meet the same minimum. Content unlocks require every required game; XP rank is independent. The puzzle header counts remaining games and loading resumes saved progress. Generated per-game difficulty and XP modifiers are capped so larger game counts do not inflate them without bound. Historical one-puzzle descriptions below describe the pre-redesign baseline.

> Status: **approved**, with three decisions locked in (see the callouts marked "Decided" below). WP1–7 of the implementation sequence in §8 are done — see `PROGRESSION_REDESIGN_HANDOFF.md` in this same directory for exactly what's been built, verified, and what's next.

This is a research-and-design deliverable, not a build plan on its own — it answers the original "First Task" research questions in order, grounded in the actual Godot codebase.

## 1–3. What exists today, and what's reusable

**The level system is strictly one-puzzle-per-level, full stop.** `scripts/puzzle_view.gd` holds `playing_level: int` as a bare integer passed straight into `RegionTuning.get_region_puzzle_difficulty()`, `CategoryLoader.get_puzzle_words()`, `PuzzleGenerator.generate_puzzle()`, and `LevelFlow.complete_level()`. There is no array-of-puzzles, no sub-index, nothing. `scenes/levels_view.tscn` (`levels_view.gd`) renders exactly one button per level number along a hand-painted journey panorama (`scripts/journey_panorama.gd`), gated by `level > highest_unlocked_level`. This is the one hard architectural fact the whole proposal has to design around.

**The good news: almost every OTHER axis is already decoupled from level number**, via patterns worth reusing directly rather than reinventing:

| Axis | Existing mechanism | File |
|---|---|---|
| Difficulty (grid size, word length, direction probabilities, overlap) | `PuzzleGenerator.generate_puzzle()` takes a `difficulty: Dictionary` override; `RegionTuning.get_region_puzzle_difficulty()` builds one by layering a per-region **delta table** (`REGION_DIFFICULTY_BIAS`) over a base, then clamps (`DIFFICULTY_CLAMP_BOUNDS`) | `scripts/puzzle_generator.gd`, `scripts/region_tuning.gd` |
| Word/category source | `CategoryLoader.get_puzzle_words(request: Dictionary)` — accepts an exact `category_name`, or a `tier`+cycling-index+optional `bias` dict | `scripts/category_loader.gd` |
| Region category bias | A small JSON file, `data/region_category_bias.json`, keyed by region id → `{favoredCategories, weight}` — the **one** existing precedent for external-JSON progression config (everything else is a hardcoded GDScript const) | `data/region_category_bias.json` |
| Board visuals (tile art, glyphs, chrome colors) | `VisualTheme`/`TileVisualSet` are real Godot `Resource` classes; `board_view.setup(grid, tile_visual_set)` already takes the visual set as an injected argument, proven by `tests/puzzle_theme_contract.gd` swapping one in ad hoc | `scripts/visuals/*.gd` |
| Bonus word / diagonal / reverse / hint tracking | Already a discrete event vocabulary (`GameState.record_field_note_event({"kind": ...})`) consumed identically by both `FieldNotes` and `Achievements` | `scripts/word_selection.gd`, `puzzle_view.gd::_on_word_selected` |
| Garden discovery moments (first bloom, new rarity tier, remedy earned from a bonus word) | Already discrete, gated events distinct from passive lifetime counters — `GardenManager.register_blooms()` only fires on a genuinely new tier, remedy is never seed-purchasable | `scripts/garden_manager.gd` |
| Reward-tier → celebration intensity | **Fully built as data** (`scripts/reward_intensity.gd`: 5 levels, duration/scrim/particle-intensity per tier) but **zero consumers** — `presentation_celebration.gd` hardcodes its own durations by event `kind` instead | `scripts/reward_intensity.gd` |
| Claim-gated (vs. auto-granted) rewards | `FieldNotes` already models `completed` vs. `claimed` as separate states with an explicit `claim_field_note()` call | `scripts/field_notes.gd` |
| "Predicate over a stats snapshot, diffed against an already-granted set" | This is exactly how `Achievements.evaluate_achievements(stats)` + `GameState.check_for_new_achievements()` work — the template for any new one-time-grant rule (XP-on-discovery, mastery thresholds) | `scripts/achievements.gd`, `autoload/game_state.gd` |
| "Big moment" sequencing/UI | `PresentationBus` → `PresentationQueue.build_presentation_queue()` (a `KIND_ORDER` priority table) → `presentation_layer.gd` → `presentation_celebration.gd` already sequences level-complete/rank-promotion/milestone/achievement/rare-word/reward-summary correctly, including re-entrancy for events that fire mid-sequence | `scripts/presentation_*.gd` |
| Existing rank system | `BotanistRanks` — 10 ranks, **purely a function of `highest_unlocked_level`, no XP field, nothing persisted but the level itself** | `scripts/botanist_ranks.gd` |
| Level-gated feature unlocks | Two hardcoded constants compared against `highest_unlocked_level` in `main_shell.gd::_update_gating()` (`Onboarding.GARDEN_UNLOCK_LEVEL`, `STORE_AND_TROPHIES_UNLOCK_LEVEL`) — the only existing "unlock at threshold" precedent, and it's ad hoc, not a registry | `main_shell.gd`, `scripts/onboarding.gd` |
| Level → visual world position | Already a **second, independent** mapping off the same level int, via `JourneyPanorama.sample_levels()` — proof the codebase already treats "level number" as a key that fans out into multiple unrelated lookup tables | `scripts/journey_panorama.gd` |

**Conclusion:** difficulty, word source, visuals, and discrete-event tracking are already the right shape to support per-Game variation with little to no change. The genuinely new work is (a) the Stage-contains-multiple-Games structure itself, (b) a persisted XP currency (doesn't exist in any form), and (c) persisted per-stage Mastery tracking (doesn't exist in any form). Grid-mechanic/"evolving grid" modifiers are **purely aspirational** — no code, no prototype, just forward-looking resource-class names (`GlyphSet`, `CelebrationSet`, `ParticlePreset`) in `docs/godot-presentation-foundation-plan.md`'s Phase 3/4 that were never built.

## 4. Where the proposal conflicts with, or exposes gaps in, the current architecture

1. **`playing_level: int` as a flat, atomic unit is load-bearing in five places** (`puzzle_view.gd`, `level_flow.gd`, `region_tuning.gd`, `category_loader.gd` requests, `journey_panorama.gd`'s dense `1..N` assumption, `levels_view.gd`'s one-button-per-level model). None of these have a seam for "this level has 2+ games" today — see §5 for how to add one non-destructively.
2. **`BotanistRanks` is being retired, not run in parallel (decided).** It currently owns the "rank" concept, the `"rank-promotion"` presentation-event kind, the avatar sprite (only 10 `avatar_index` frames exist in `botanist-guardians-sprite.png`), and is read directly by `context_sidebar.gd`'s profile block and by `level_flow.gd`'s `_queue_frontier_promotion`. Retiring it means touching those three call sites once the new system is proven — see §5b and the sequence table for how this is staged so it doesn't destabilize the sidebar work just finished.
3. **`GameState.save_data()` is never called during actual gameplay** — only from `reset_to_defaults()`. Every gameplay mutation (seeds, completed_levels, achievements, everything) currently only lives in memory until... nothing, ever, in the normal play loop. Any new persistent XP/Mastery fields inherit this exact gap. This is a pre-existing bug independent of this proposal, and fixing it once benefits both old and new systems.
4. **Two save-schema fields are already dead**: `total_puzzle_completions` and `powerups_used` are declared and read by `build_achievement_stats()` but never incremented anywhere. Powerup *activation* itself doesn't exist yet in this build (confirmed in an earlier session's audit — only Hint works). Don't design XP formulas that depend on these until they're actually wired.
5. **`RewardIntensity` is fully designed, data-driven, and completely unused.** This is exactly the kind of "bolt on new data without finishing the last data-driven idea" the goal statement warns against. The new system should be the one that finally gives it a consumer.
6. **`PresentationQueue.KIND_ORDER` is a closed dictionary with no fallback** — an unrecognized `kind` throws. `tests/gameplay_contract.gd::_test_presentation_order()` hardcodes the exact expected order. Any new event kind needs an explicit table entry and a test update, not just a new case somewhere.
7. **`Regions.REGIONS`' level ranges are explicitly frozen** ("frozen by the original's design doc and must never change once content/balance work depends on them" — comment in `regions.gd`). The Stage layer must be additive on top of this, never require renumbering or re-ranging the 6 regions.

## 5. Proposed Godot-native architecture

The core design principle, to satisfy "preserve UI parity, migrate incrementally, never force all 130 levels to change at once": **a level with no explicit Stage data behaves exactly as it does today, byte for byte.** The Stage layer is a lookup that *synthesizes* today's single-puzzle behavior as its default, so introducing the system is zero-risk until you actually start authoring multi-game content for specific levels.

### 5a. Content structure — `Stages` sits *above* the existing level system, doesn't replace it

New pure-data module, mirroring the `Regions`/`Milestones` pattern (a `RefCounted` class wrapping a small hardcoded/JSON table + pure lookup functions):

```gdscript
# scripts/stages.gd
class_name Stages extends RefCounted

# Loaded from data/stages.json: Dictionary[String level_num -> Array[Dictionary]] (games)
# Sparse on purpose -- only levels with authored multi-game content appear here.

static func get_stage(level: int) -> Dictionary:
    # Returns {"level": level, "games": Array[Dictionary]}.
    # If `level` has no entry in the loaded table, synthesizes ONE implicit game
    # matching today's exact behavior: {"id": "%d-0" % level, "kind": "standard",
    # "required": true, "word_source": {}, "difficulty_override": {}, "xp_multiplier": 1.0}.
```

A Game/Challenge entry (data-driven, JSON, one shape reused everywhere):

```json
{
  "id": "23-b",
  "kind": "standard | modifier | mastery",
  "required": false,
  "word_source": { "category_name": null, "bias": null },
  "difficulty_override": { "grid_size_delta": 1, "diagonal_probability_delta": 0.1 },
  "visual_theme_key": null,
  "modifier": null,
  "xp_multiplier": 1.25,
  "mastery_weight": 1.0
}
```

`difficulty_override` reuses the **exact same delta shape** as `RegionTuning.REGION_DIFFICULTY_BIAS` — `RegionTuning.apply_region_difficulty_bias()` already exists and needs zero changes to accept a second delta layered on top. `word_source` reuses `CategoryLoader.get_puzzle_words()`'s existing request fields verbatim.

`puzzle_view.gd` changes needed for this layer: add `playing_game_index: int = 0` alongside the existing `playing_level: int`. In `_generate()`, resolve `var game := Stages.get_stage(playing_level)["games"][playing_game_index]` and merge its `difficulty_override`/`word_source` into the calls it *already makes* to `RegionTuning`/`CategoryLoader` — additive merges, not new call shapes. For every level without JSON data (all 130, initially), this resolves to today's exact call sequence.

**Stage completion / frontier advance**: today, `LevelFlow.complete_level()` unconditionally advances `highest_unlocked_level` on any frontier completion. This needs one guard: advance only when every `required` game in `Stages.get_stage(level)["games"]` is marked done in the new `StageProgress` record (§5c). For today's implicit single-game levels this guard is trivially true on first completion — **no behavior change for any of the 130 levels** unless you actually author a second required game for one of them.

**Levels-view UI**: no changes needed in phase 1. `levels_view.gd` keeps its one-button-per-level model; multi-game sequencing happens *inside* the Play tab (a small "Game 2 of 3" sub-header), not as a new navigation surface. A later, purely additive phase could add a small progress badge to the level detail panel.

### 5b. Player progression — new `PlayerProgression` module, `BotanistRanks` retired

New module mirroring `Economy`'s "centralized constants + pure functions" shape:

```gdscript
# scripts/player_progression.gd
class_name PlayerProgression extends RefCounted

const XP_SOURCES := { "base_completion": 100, "bonus_word": 8, "no_hint": 25, "seed_discovery": 5, "new_rarity_tier": 50 }
const RANKS: Array[Dictionary] = [
  { "title": "Seedling", "min_xp": 0, "max_xp": 499 },
  { "title": "Sprout", "min_xp": 500, "max_xp": 1499 },
  # ... data-driven, one place, easy to re-tune -- never hardcoded elsewhere
]

static func calculate_xp(breakdown: Dictionary, challenge_modifier: float = 1.0, region_id: String = "") -> int
static func get_rank(xp: int) -> Dictionary
static func get_rank_progress(xp: int) -> float
static func get_promotion(old_xp: int, new_xp: int) -> Variant   # mirrors BotanistRanks.get_botanist_promotion exactly
```

Deliberately shaped as a drop-in sibling of `BotanistRanks` (same function names, same return shapes) so it's trivial to review side by side and, when the time comes, a mechanical swap rather than a rewrite.

**Decision: retire `BotanistRanks`.** `PlayerProgression.get_rank`/`get_rank_progress`/`get_promotion` fully replace it once wired. Concretely, retiring it touches exactly three call sites, staged as their own late work package (WP9) rather than done as foundational work:
- `context_sidebar.gd`'s profile block: swap `BotanistRanks.get_botanist_rank(level)`/`get_rank_progress(level)` for `PlayerProgression.get_rank(xp)`/`get_rank_progress(xp)`.
- `level_flow.gd::_queue_frontier_promotion`: swap `BotanistRanks.get_botanist_promotion(old_frontier, completed_level + 1)` for `PlayerProgression.get_promotion(old_xp, new_xp)`, called *after* that completion's XP has been calculated and added (ordering matters — the promotion check needs the post-award XP total).
- `PlayerProgression.get_promotion()` returns the same `{"from": Dictionary, "to": Dictionary}` shape `BotanistRanks.get_botanist_promotion` does, so the existing `"rank-promotion"` presentation event and `presentation_celebration.gd`'s `event["promotion"]["to"]["title"]` read need **no changes at all** — only the producer changes, not the event contract.
- Avatar art: only 10 `avatar_index` frames exist today. The example ladder (Seedling → Sprout → Sapling → Gardener → Botanist → Naturalist → Master Gardener) is 7 — `PlayerProgression.RANKS` should stay free to pick whatever count reads best; until new art exists, map `avatar_index = clampi(rank_index, 0, 9)` as a stopgap and flag new avatar art as a follow-on content task, not an architecture blocker.
- `botanist_ranks.gd` itself: leave the file in place but unused until the swap lands cleanly (WP9), then delete it — don't delete-and-swap in the same diff.

**XP awards reuse the existing event vocabulary, not new instrumentation.** Every XP source (bonus words, no-hint completion, garden-remedy discovery, new rarity tier) already has a call site emitting a `GameState.record_field_note_event(...)`/`GardenManager`/`LevelFlow` event today. Wiring XP means adding a line at each existing call site, not building new detection logic — and it automatically satisfies the "reward action, not ownership" constraint, since none of those call sites are ownership-based.

**One-time discovery grants** (new rarity tier, etc.) need a persisted "already granted" set, mirroring `unlocked_achievements`: `GameState.data["xp_granted_discovery_ids"]: Array[String]`.

**"seed_discovery" semantics (decided):** counts Garden Remedy charges earned from bonus words during the level (`GardenManager.maybe_earn_remedy_from_bonus_word()` successes) — a genuinely discrete, already-detectable event, not a proxy for raw seed income (which would double-count against the bonus-word XP bucket, since bonus words already pay seeds).

**XP scales with level/region (decided).** There's no existing precedent for a *continuous* per-level reward curve — but there is a precedent for *region-banded* scaling: `Regions.REGIONS` already gives later regions bigger flat seed rewards (150 → 200 → 250 → 300 → 400 → 750 across the 6 regions). `PlayerProgression` extends that exact same banding to XP rather than inventing a new curve:

```gdscript
const REGION_XP_MULTIPLIER := {
  "glowing-grove": 1.0, "sunlit-falls": 1.15, "crystal-conservatory": 1.3,
  "mosswood-hollows": 1.45, "cloudreach-summit": 1.6, "verdant-beyond": 1.85,
}
```
Applied on top of the per-Game `xp_multiplier` (the "challenge difficulty modifier"), not instead of it.

### 5c. Mastery — new `StageProgress` record + `Mastery` scoring module

```gdscript
# GameState.data["stage_progress"]: Dictionary[String level_id -> Dictionary]
{
  "games_completed": [0, 1],
  "best_time_ms": 167000,
  "bonus_words_found": 18,
  "hint_free_games": 2,
  "claimed_rewards": ["23:mastery-3star"]   # mirrors claimed_region_rewards' key format
}
```

```gdscript
# scripts/mastery.gd
class_name Mastery extends RefCounted
const MASTERY_THRESHOLDS := { ... }  # data, not scattered constants
static func compute_mastery(stage: Dictionary, progress: Dictionary) -> Dictionary  # {stars, ratio, fully_mastered}
static func claim_mastery_reward(progress: Dictionary, level_id: String, reward_key: String, reward_seeds: int) -> Variant  # mirrors FieldNotes.claim_field_note's null-or-{state,reward} shape
```

**Decided: mastery rewards are claimed, not auto-granted** — matching `FieldNotes`' `completed`/`claimed`-with-explicit-`claim_*()` pattern rather than `Regions`' auto-grant-on-completion pattern.

### 5d. Presentation integration

New `"xp-award"` kind in `PresentationQueue.KIND_ORDER` (lowest tier alongside `"reward-summary"`, since it's a running total, not a standalone big moment) and matching cases in `presentation_celebration.gd::_copy_for_event`/`_badge_for_kind`/`_accent_for_kind`. Wiring `RewardIntensity` in (durations/particle-intensity keyed by mastery-tier) remains an open stretch goal, not done yet.

## 6. Migration path that preserves the UI-parity work

Every new field above is a **top-level addition** to `GameState.data` (`xp`, `xp_granted_discovery_ids`, `stage_progress`), which the existing `_merge_with_defaults()` flat-merge backfills safely for old saves with zero changes to that function. None of the Garden/Trophies/sidebar/coachmark/splash/header UI-parity work needed to change for the foundational layer — it was built and unit-tested with zero visible UI difference, fully decoupled from parity work. New UI (XP bar, mastery display) is an explicit later phase (WP10), never blocking or touching the current screens.

## 7. Minimum foundational work now vs. wait until parity is complete

**Safe to start immediately, zero risk to UI parity (WP1–5 — done):**
- Fix `GameState.save_data()` never being called during gameplay.
- Resolve the two dead counters (`total_puzzle_completions`, `powerups_used`).
- Add the three new schema fields + a presence test.
- Build `PlayerProgression`, `Stages`, `Mastery` as pure, unwired modules with their own contract tests.

**Real behavior changes, land as their own reviewed diffs (WP6 onward):**
- Wiring XP-award calls into live event sites (WP6/WP7 — done).
- The actual multi-game-per-stage flow in `puzzle_view.gd` (WP8 — not started).
- Retiring `BotanistRanks` (WP9 — not started).
- New UI surfacing (WP10 — not started).
- Authoring real `data/stages.json` content (WP11 — not started).
- Grid-mechanic/"modifier" engineering — its own follow-up proposal once concrete modifiers are designed; nothing to build against yet.

## 8. Implementation sequence (small, reviewable work packages)

| # | Package | Status | Touches live gameplay? | Depends on |
|---|---|---|---|---|
| WP1 | Fix `GameState.save_data()` persistence gap + resolve dead counters | **Done** | Small, isolated fix | — |
| WP2 | New `GameState` schema fields (`xp`, `xp_granted_discovery_ids`, `stage_progress`) + presence test | **Done** | No — additive only | WP1 |
| WP3 | `scripts/player_progression.gd` (XP formula + rank ladder) + standalone contract test | **Done** | No — unwired | WP2 |
| WP4 | `scripts/stages.gd` (Stage/Game model, implicit-default synthesis) + contract test | **Done** | No — unwired | WP2 |
| WP5 | `scripts/mastery.gd` (scoring + claim-gated rewards) + contract test | **Done** | No — unwired | WP2 |
| WP6 | Wire XP awards into existing event call sites | **Done** | Yes — small, additive | WP3 |
| WP7 | New presentation `kind`s + `presentation_celebration.gd` cases + `gameplay_contract.gd` update | **Done** | Yes — small | WP3/WP5 |
| WP8 | Multi-game-per-stage flow in `puzzle_view.gd` + `LevelFlow` frontier-advance guard + `StageProgress` wiring | Not started | Yes — the big one; likely split further (8a sequencing UI, 8b frontier guard, 8c persistence) once reached | WP4 |
| WP9 | Retire `BotanistRanks`: swap `context_sidebar.gd` profile block + `level_flow.gd::_queue_frontier_promotion` to `PlayerProgression`, then delete `botanist_ranks.gd` | Not started | Yes — small, isolated, touches the sidebar UI | WP6 |
| WP10 | UI surfacing (XP/rank display, per-stage mastery panel) | Not started | Yes — visual, follow the storybook language already established | WP6–WP9 |
| WP11 | Author `data/stages.json` for a first pilot batch (e.g. one milestone level per region) | Not started | Content only, never mandatory for the other ~124 levels | WP8 |

See `PROGRESSION_REDESIGN_HANDOFF.md` for exactly what WP1–7 built, how it was verified, and what to watch out for continuing from WP8.
