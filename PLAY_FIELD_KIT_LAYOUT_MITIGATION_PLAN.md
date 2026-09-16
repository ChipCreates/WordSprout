# Play / Field Kit Layout Mitigation Plan

Companion to [PLAY_LEVELS_FIELD_KIT_IMPLEMENTATION_PLAN.md](PLAY_LEVELS_FIELD_KIT_IMPLEMENTATION_PLAN.md). Addresses every finding from the reference-design layout audit (2026-09-16). Each item is scoped to be independently implementable and testable — no need to do them in strict order except where noted.

---

## 1. Garden Boosts row is above the board — move it below

**File:** [scripts/puzzle_view.gd](scripts/puzzle_view.gd), `_rebuild_board()` (~line 469-502).

Root cause: on first build, `boost_loadout` is added to `board_column` *before* `board_frame`, so it lands at child index 0 regardless of the (redundant) `move_child(boost_loadout, 0)` call.

Fix:
- Swap the add order in the `if board_column == null:` branch: add `board_frame` first, then `boost_loadout`.
- Delete the now-pointless `board_column.move_child(boost_loadout, 0)` line.
- No change needed to the `else` branch (regeneration path already appends new `board_frame` instances after the persistent `boost_loadout`, but double-check post-fix that a regenerated board doesn't reorder itself above the loadout — add a one-line `board_column.move_child(board_frame, 0)` in the `else` branch if it does, so the board always stays on top).

**Verify:** regenerate a puzzle (`New Puzzle`) and confirm the boost row stays below the board across regenerations, not just on first load.

---

## 2. Garden Boost cards too dense for the Play row — add a compact mode

**Files:** [scripts/garden_boost_slot.gd](scripts/garden_boost_slot.gd), [scripts/garden_boost_loadout.gd](scripts/garden_boost_loadout.gd), [scripts/puzzle_view.gd](scripts/puzzle_view.gd).

- Add a `compact` bool to `GardenBoostSlot`. When true: hide `detail_label` (the description sentence), keep `title_label` + `quantity_label` only, and shrink the card's content margins in `_apply_card_style()`.
- Add a `compact` bool to `GardenBoostLoadout.configure()`/`refresh()`, threaded down to each slot's `configure()` call. Store it on the instance so `refresh()` (which doesn't currently take the flag) can reuse it.
- Reduce `slot.custom_minimum_size` from `Vector2(108, 92)` to something like `Vector2(84, 84)` when compact, to match the reference's smaller circular-icon tiles.
- In `puzzle_view.gd`'s `_rebuild_board()`, right after `boost_loadout = LOADOUT_SCENE.instantiate()`, set the loadout to compact mode. The Field Kit catalog/loadout instances (in `field_kit_view.gd`) keep `compact = false` so they retain full description text.

**Verify:** Play row shows icon + name + cost/status only, at the smaller footprint from the reference; Field Kit catalog cards are unchanged.

---

## 3. Header context shows region+progress instead of mastery stars

**Files:** [scripts/puzzle_view.gd](scripts/puzzle_view.gd), `get_header_context()` (~line 381) and `_refresh_mastery()` (~line 939).

- `mastery_label.text` already computes the exact `★★★☆☆ (N%)` string — it's just hidden and never surfaced to the header.
- In `get_header_context()`, when the current stage is "authored" (`stage["games"].size() > 1`, same condition `_refresh_mastery()` already uses) and mastery data exists, set `"progress"` to the mastery stars string instead of `stage_progress_label.text`. Fall back to the existing games-remaining text for early, non-authored stages (most levels won't have mastery stars yet, so this fallback matters).
- Call `_refresh_mastery()` before building the header context dict (or cache the last-computed stars string) so the value is current.

**Verify:** on a level with an authored multi-game stage, header subtitle shows stars; on a plain single-game level, it falls back to the existing progress text (no regression for the common case).

---

## 4. Target Words panel header needs the count/percentage/progress bar

**File:** [scripts/puzzle_view.gd](scripts/puzzle_view.gd), `_build_summary_card()` (~line 103) and `_refresh_goal_summary()` (~line 206).

The progress-bar plumbing (`goal_progress`, `goal_label`, `goal_count_label`) already exists — it's just built into the now-hidden summary card. Relocate it:

- In `_build_summary_card()`, instead of parenting `goal_row`/`goal_progress` into the hidden `column` and calling `.hide()` on them, reparent a slim version into `FoundColumn` (the word-list sidebar), directly above `word_list`, next to `words_header`.
- Restyle `goal_progress` smaller (thin bar, ~4-6px) to fit the sidebar's tighter width.
- Update `_refresh_goal_summary()` to also compute and display a percentage (`"%.1f%% Completed" % (found / max(1, total) * 100.0)`), matching the reference's `33.3% Completed` copy.
- Keep `words_header` as the "Target Words" line; add the fraction/percentage as a sibling label rather than cramming it into one Label, so wrapping behaves at narrow widths.

**Verify:** at 1600x900 and 1366x768, the header block doesn't push the word list off-panel or force premature wrapping.

---

## 5. Bonus Discoveries header missing count + seeds-earned summary

**File:** [scripts/puzzle_view.gd](scripts/puzzle_view.gd), `_refresh_goal_summary()` (~line 218) and `_apply_region_surfaces()` (~line 642, initial text set).

- Track cumulative bonus seeds earned this level: `bonus_words_this_level * Economy.REWARDS["BONUS_WORD_SEEDS"]` (already computable from existing state — no new tracking variable needed).
- Change the header format to: `"✦ Bonus discoveries (%d) · +%d Seeds earned" % [bonus_word_labels.size(), bonus_seeds_earned]`.
- Call this update from the same place `bonus_words_this_level` is incremented in `_on_word_selected()` (it already calls `_refresh_goal_summary()` right after, so just extend that function).

**Verify:** finding a bonus word updates the count and seeds total live, without a manual refresh.

---

## 6. Idle status strip — decision + implementation

The reference screenshot shows no idle strip; the plan (Phase 4.2) requires one to exist for feedback states. Recommended resolution: keep the strip in the tree for all *event* states (target found, bonus found, invalid word, active boost) but collapse/hide it during genuine idle (default "Swipe across adjacent tiles" text with no active boost), matching the reference's clean idle look while preserving the required feedback behavior.

**File:** [scripts/puzzle_view.gd](scripts/puzzle_view.gd), `_update_status()` (~line 1129) and `_return_to_idle_status()` (~line 1146).

- Add `status_row.visible = <non-idle condition>` toggling: visible whenever `status_label.text` isn't the idle string, or `active_powerup_id` isn't empty.
- `_return_to_idle_status()` already restores the idle text after 2.2s — extend it to also hide `status_row` at that point (unless a boost is active, in which case keep it visible per Phase 4.2's "Keep persistent boost status visible while an effect remains active").
- Reserve the strip's layout space (or animate height) so hiding it doesn't cause a visible jump — a `modulate.a` fade to 0 + `mouse_filter = IGNORE` is simpler than collapsing the container and avoids reflow of the board below it.

**This is a judgment call, not a locked requirement** — flag it to design/product before shipping in case the reference simply cropped the strip out rather than omitting it by design.

---

## 7. Field Kit: disproportionate empty space in the right column

**File:** [scenes/field_kit_view.tscn](scenes/field_kit_view.tscn) (`LogPanel`), [scripts/field_kit_view.gd](scripts/field_kit_view.gd).

- Give `LogPanel` `size_flags_vertical = 3` (expand+fill) so it shares remaining vertical space with `NotesPanel` proportionally, instead of sizing to its own content.
- Replace the single wrapped `LogLabel` text block with a small stat grid (2-column `GridContainer` of compact stat cards: "Levels completed", "Categories explored", "Bonus words discovered", etc., each its own small card) — this both fills the space more naturally and reads better than a dense paragraph of stats.
- Alternative/simpler fallback if a stat-grid redesign is out of scope right now: just raise `LogLabel` font size, add generous internal padding, and let `LogPanel` expand-fill — lower effort, smaller visual improvement.

**Verify:** at 1600x900, `RightColumn`'s two panels visually balance against `LeftColumn`'s Board Loadout + Garden Boosts panels, no large dead area at the bottom.

---

## 8. Asset decisions

### 8a. `seed-symbol.png` — resolved, not a bug

Confirmed with design: `seed.png` (the round coin) is correctly wired to the header seed-count pill already and matches the reference — no change needed there. `seed-symbol.png` (+2x/3x) is a deliberate second asset: a compact seed glyph for any *other* spot that needs to reference seeds/seed cost where the full round coin icon would be too heavy (inline cost labels, small badges, etc.). It's currently unused simply because nothing in the Play/Field Kit scope calls for it yet.

Action: no fix required against this audit's findings. Two low-risk opportunities to actually use it, worth a follow-up ticket rather than blocking this plan:

- Garden Boost catalog cards in Field Kit ([scripts/garden_boost_slot.gd](scripts/garden_boost_slot.gd) `configure_catalog()`) currently show cost as plain text (`"Buy charge · %d Seeds"`) — could prefix with the small `seed-symbol` icon instead of the word "Seeds".
- Field Kit's summary line (`"Prepare your next expedition · Seedling · 65 Seeds"` in [field_kit_view.gd](scripts/field_kit_view.gd)) is plain text and could use the same compact glyph inline.

Since git status shows `seed-symbol*.png` as untracked, remember to `git add` them once any of these land so they don't stay perpetually uncommitted.

### 8b. Seed pill "+" button — no asset exists yet

No plus/add glyph exists anywhere in `assets/ui/` or `assets/navigation/`. Recommend avoiding new art entirely: add a small circular `Button` (reusing the existing `WordSproutTheme` button styles already defined in [main_shell.tscn](scenes/main_shell.tscn) — `StyleButtonNormal`/`StyleButtonHover`/etc.) with a plain `"+"` text glyph, sized to match the pill's height. This keeps the header visually consistent without commissioning new art, and is trivial to swap for a real icon later if desired.

- Add a `TextureButton` or themed `Button` node as a new child inside `SeedPill`/`SeedPillMargin`/`SeedRow` in [main_shell.tscn](scenes/main_shell.tscn), after `SeedCountLabel`.
- Wire its `pressed` signal to the existing `_select_store()` in [main_shell.gd](scripts/main_shell.gd) (the seed pill itself already opens the store on click via `_on_seed_pill_input`; the new button can just call the same handler, or `_select_store()` directly, being careful the button's own click doesn't double-fire the pill's `gui_input` handler — set `mouse_filter` appropriately or stop propagation).

---

## Suggested implementation order

1. Item 1 (board/boost order) — one function, lowest risk, immediately visible.
2. Item 2 (compact boost cards) — depends on nothing else, high visual impact.
3. Items 4 & 5 (word panel headers) — same function family, do together.
4. Item 3 (header mastery stars) — independent, small.
5. Item 7 (Field Kit empty space) — independent, small.
6. Item 6 (idle strip) — get the design confirmation first, then implement.
7. Item 8b (new "+" button) — can proceed anytime. Item 8a needs no action against this plan; the follow-up icon-reuse opportunities it lists are optional and separate from this punch list.

## Verification

- Re-run the same live-screenshot method used for the audit (`game_start` → `runtime_screenshot`) after each item, comparing against the reference image.
- Re-run `tests/gameplay_contract.gd` and `tests/generator_parity_contract.gd` after touching `puzzle_view.gd`, since several of these edits sit inside `_rebuild_board()` / `_refresh_goal_summary()`, which those contracts likely exercise.
- Check the 1366x768 and 1024x768 breakpoints specifically for items 2, 4, and 7 — all three add or resize content in already-tight panels.
