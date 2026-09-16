# GDScript Code Review — Findings (all items resolved)

Scope: all 86 `.gd` files outside `addons/` (~11.8k lines). Every finding below has been
fixed and verified: `script_check` clean on every touched file, plus a whole-project
`lsp_project_diagnostics` scan (88/88 files, 0 diagnostics) after the final batch.

---

## Confirmed bugs (fixed)

### 1. Non-rectangle board shape was never actually random — FIXED
**[scripts/region_tuning.gd:121](scripts/region_tuning.gd:121)**
A fresh `RandomNumberGenerator` defaults to seed `0` until `.randomize()` is called; this
was the one `RandomNumberGenerator.new()` in the codebase missing that call, so
`chosen_shape` resolved to the same index every time, contradicting the "each puzzle picks
randomly among them" comment two lines above it. Fixed by adding `shape_rng.randomize()`.

### 2. Test failures were logged twice — FIXED
**[tests/field_kit_header_contract.gd](tests/field_kit_header_contract.gd)**
`_check()` push_error'd immediately AND `_ready()` looped over `failures` a second time at
the end. Fixed by removing the redundant end-of-run loop (now delegates to `TestHarness.report()`,
which logs once).

---

## `autoload/game_state.gd` — FIXED (first pass)

1. CQS violation — `get_garden_boost_loadout()` no longer mutates `data` as a side effect.
2. DRY — the three loadout mutators now share `_commit_garden_boost_loadout()`.
3. Typing — `var parsed: Variant = JSON.parse_string(...)`.
4. Save doing two jobs silently — extracted into named `_normalize_before_save()`.

---

## DRY — copy-pasted mutator/lookup logic — FIXED

| File | Fix |
|---|---|
| [scripts/level_flow.gd](scripts/level_flow.gd) | Extracted `_claim_region_reward()`; both entry and completion reward blocks now call it |
| [scripts/garden_manager.gd](scripts/garden_manager.gd) | `water_all_ready` now calls the shared `_apply_bloom_if_crossed()` (given an explicit, documented `batch` param) instead of reimplementing bloom-crossing/bounty logic |
| [scripts/seed_store_view.gd](scripts/seed_store_view.gd) | Extracted `_attempt_purchase()`; `_buy_plant`/`_buy_powerup`/`_buy_cosmetic` delegate to it |
| [scripts/garden_view.gd](scripts/garden_view.gd) | Extracted `_apply_plant_action()`; water/fertilize handlers delegate to it |
| [scripts/journey_background_motion.gd](scripts/journey_background_motion.gd), [journey_motion_editor.gd](scripts/journey_motion_editor.gd), [journey_parallax_editor.gd](scripts/journey_parallax_editor.gd) | New [scripts/journey_editor_preview_helper.gd](scripts/journey_editor_preview_helper.gd) holds the shared "advance cycle preview" logic + the `CYCLE_ANIMATION_NAME` constant |
| [scripts/visuals/tile_visual_set.gd](scripts/visuals/tile_visual_set.gd) | Extracted `_build_letter_atlas()`; both atlas branches call it |
| Test harness (4 files) | See below |
| `AudioManager` teardown (7 files) | All now call `TestHarness.stop_music()` |

**Presentation "event kind" single source of truth** — `presentation_queue.gd`'s
`KIND_ORDER` is now enforced as the canonical kind list: `reward_intensity.gd`,
`presentation_layer.gd`, and `presentation_celebration.gd` each `assert()` when their
match/dict fallback path is reached for a kind that *is* registered in `KIND_ORDER`, so a
typo'd or newly-added kind fails loudly in debug instead of silently rendering generic
copy/badge/scene in whichever of the four places wasn't updated.

## Test harness — FIXED
New [tests/test_harness.gd](tests/test_harness.gd) (`class_name TestHarness`) centralizes
`check()` (dedupe + accumulate), `report()` (log once, print summary, return exit code),
and `stop_music()`. `field_kit_header_contract.gd`, `gameplay_contract.gd`,
`generator_parity_contract.gd`, and `journey_animation_contract.gd` now delegate their local
`_check()`/`_failures` to it instead of each reimplementing slightly different
dedupe/logging behavior. `play_panel_render.gd` and `puzzle_theme_contract.gd` — previously
bare `assert()`, which Godot compiles out entirely in release/export builds — were rewritten
onto the same harness, so both now fail loudly regardless of build type.
`gameplay_contract.gd`'s `_rng(seed: int)` param (shadowing GDScript's built-in `seed()`)
was renamed to `seed_value`, matching its sibling in `generator_parity_contract.gd`.

## `_process`/`_physics_process` overuse — FIXED

| File | Fix |
|---|---|
| [scripts/levels_view.gd](scripts/levels_view.gd) | `set_process(false)` when the tab isn't visible, driven by `visibility_changed` |
| [scripts/garden_view.gd](scripts/garden_view.gd) | Cooldown timer now updates just the water button per card instead of rebuilding the whole grid |
| [scripts/navigation_button.gd](scripts/navigation_button.gd) | `_process` removed; resize via `size_changed`, state via `button_down`/`button_up`/`toggled`/`pressed`, plus a public `refresh_art()` for external `.disabled` writes (used by `main_shell.gd`'s gating) |
| [scripts/viewport_scrollbar.gd](scripts/viewport_scrollbar.gd) | `_process` removed; now driven by the wrapped scrollbar's `changed`/`value_changed` and the container's `resized` |
| [scripts/journey_painted_motion.gd](scripts/journey_painted_motion.gd) | 6 of the 7 shader params now change-detected (only re-pushed when they change); `phase` stays unconditional since it animates every frame |
| [scripts/journey_authoring_preview.gd](scripts/journey_authoring_preview.gd) | `_process` gated behind `Engine.is_editor_hint()`, matching sibling scripts |

## Fragile node lookups — FIXED

- [scripts/main_shell.gd](scripts/main_shell.gd) — ad hoc `get_node(...)` calls replaced with cached `@onready` vars.
- [scripts/word_path_overlay.gd](scripts/word_path_overlay.gd) now has `class_name WordPathOverlay`; [puzzle_board_view.gd](scripts/puzzle_board_view.gd) calls it directly (typed) instead of via stringly-typed `.set()`/`.call()`.
- [scripts/journey_background_motion.gd](scripts/journey_background_motion.gd), [journey_parallax.gd](scripts/journey_parallax.gd) — `get_node("AnimationPlayer")` lookups now null-checked with a `push_warning` + skip instead of an unchecked cast.
- [scripts/journey_parallax.gd](scripts/journey_parallax.gd) — lantern-cord lookup now uses `get_node_or_null`; skips setting the meta on a miss instead of storing a bad reference.

## Typing inconsistencies — FIXED

- `scripts/region_tuning.gd`, `scripts/category_loader.gd` (3 vars), `scripts/plant_affliction.gd`, `scripts/context_sidebar.gd` — all untyped vars now annotated (`Variant` where genuinely polymorphic, a concrete type where the usage made one clear).
- `scripts/visuals/region_visual_manager.gd:get_theme_for_region` now returns `-> VisualTheme`, matching its sibling in `visual_theme_manager.gd`.

## Misc — FIXED / reported

- Magic string `"cycle"` now lives as `JourneyEditorPreviewHelper.CYCLE_ANIMATION_NAME`, referenced from all 4 files that previously hardcoded it.
- `scripts/region_map.gd` — confirmed unreferenced by anything except its own scene
  (`scenes/region_map.tscn`, which has no other purpose). **Not deleted** — flagging for a
  human call on whether to remove both files.
