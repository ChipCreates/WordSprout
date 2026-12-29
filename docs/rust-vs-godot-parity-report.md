# WordSprout: Rust/Tauri vs. Godot Port — Completeness Report

**Date**: 2026-09-14 (update note added 2026-12-29)
**Scope**: `C:\Users\chips\Projects\WordSprout` (Rust/Tauri + React, the original/source-of-truth implementation) vs. `wordsprout-godot` (Godot 4.8 port; originally written against Godot 4.7.2).

> **2026-12-29 Update:** Several items flagged as unwired/missing below have since been completed in the codebase:
> - **Power-ups**: `scripts/context_sidebar.gd` now enables all 6 power-ups when charges or sufficient seeds are available (no longer Hint-only).
> - **`RewardIntensity` & `"xp-award"`**: `scripts/presentation_layer.gd` now consumes `RewardIntensity.get_event_presentation()` / `duration_seconds()` and explicitly maps `"xp-award"` in `_scene_for_event()`.
> - **Authored stages**: `data/stages.json` now has 7 authored two-game stages (levels 10, 23, 25, 35, 45, 60, 80) across all 6 regions (up from just level 23).
> - **Godot 4.8**: Project upgraded to Godot 4.8; all 5 headless contract suites pass.
>
> The historical snapshot below is preserved as originally written on 2026-09-14.

## Executive summary

The Godot port has reached **structural and gameplay parity** with the Rust/Tauri original — the puzzle generator, category/dictionary content, region system, garden, achievements, onboarding, and accessibility layer are all faithfully ported, and in one significant area (progression) the Godot version has actually gone **beyond** the original with a new XP/Rank/Stage/Mastery system that the Rust app never had. The generator port is validated by a dedicated 500-seed statistical parity test suite, which is a genuinely rigorous cross-language verification most ports never bother with.

Where the port currently falls short is almost entirely in **breadth of wiring and content authoring**, not architecture: most power-ups beyond the free Hint are visibly present but disabled, the new `RewardIntensity` presentation system is built but has zero consumers, `data/stages.json` has only one authored level out of 130+, the cosmetics/store economy from the original has no confirmed Godot equivalent, and the automated test suite, while solid (8 contract-test scenes with real assertions), is far smaller in raw case count than the original's 372 TypeScript + 16 Rust tests. None of these are architectural gaps — they're "finish wiring what's already built" work, which is a much better position to be in than a redesign.

**Bottom line**: the Godot port is not a shallow reproduction — it's a disciplined, mostly-complete re-architecture that matches or exceeds the original's design sophistication in the systems it has finished, with a clear, enumerable punch list of what's left rather than open architectural questions.

---

## Scorecard

| System | Rating | One-line reason |
|---|---|---|
| Puzzle generation | **Meets** (near-exact port) | Same quality-scoring/attempt-budget algorithm, content-safety sanitization, and shaped-board (diamond/triangle) support, verified by a new 500-seed parity harness against the original. |
| Progression (XP/Rank) | **Exceeds** | Godot has a full XP/rank/multi-game-stage/mastery system; the original only had simple level-frontier + Botanist Ranks with no per-level replay mechanic. |
| Regions | **Meets** | Same 6 regions, same category-bias/reward-banding data, explicitly "frozen" as a 1:1 port. |
| Garden / Plants | **Meets, narrower on content depth** | Core mechanics (watering, afflictions, remedies, composting) ported; plant catalog breadth not independently reconfirmed at 20/7-tier level. |
| Achievements / Trophies | **Close to meets** | Achievements ported and toast system built; 16 legacy achievements fall back to emoji icons (bespoke art gap, not a logic gap). |
| Power-ups / economy | **Falls short** | Only the free Hint is wired; all other power-up buttons exist in UI but are explicitly disabled. No confirmed cosmetics/store equivalent to the original's 3-theme unlockable store. |
| Onboarding / Coachmarks | **Meets, arguably exceeds in polish** | New shader-driven spotlight coachmark system with careful flash-avoidance sequencing — more visually sophisticated than the original's anchored-tooltip approach. |
| Presentation / Celebration | **Mostly meets, one system unwired** | Presentation queue/sequencing ported faithfully; the `RewardIntensity` unifying-scale system exists in code but has zero real consumers (celebration durations are still hardcoded per-kind). |
| Audio / Haptics | **Meets, Godot adds semantic haptics** | Audio manager ported; Godot adds a dedicated semantic haptics API the original (desktop/web-first) didn't need. |
| Theming / Accessibility | **Meets or exceeds** | Reduced-motion, high-contrast, color-blind-safe palette, large-text, reading-friendly-text, no-timers all persisted and threaded through multiple screens — a broader accessibility surface than confirmed in the original. |
| Persistence / Save | **Falls short on robustness, by design** | No schema-migration chain (explicit clean-break decision) vs. the original's versioned (v5), corruption-safe, multi-migration save system. Reasonable for a pre-release game, but a real robustness gap if judged strictly against the original. |
| Content volume (categories/dictionary) | **Meets exactly** | Same 113 categories, same 125k-word dictionary, ported via matching ordering logic. |
| Stage/level content authoring | **Falls short** | Only 1 of 130+ levels has authored multi-game stage data; the rest run on synthesized defaults (safe, but shallow). |
| Testing | **Falls short on volume, meets on rigor** | 8 hand-rolled contract-test scenes with real assertions vs. 372 TS + 16 Rust tests; Godot's generator-parity suite is arguably *more* rigorous than anything single-platform in the original. |
| Platform / build pipeline | **Falls short** | No confirmed Android/PWA-web build pipeline, code-signing, or CI test-gating equivalent to the original's 3-platform + web release automation. |

---

## Detailed comparison by system

### Where Godot meets parity

- **Puzzle generation**: `scripts/puzzle_generator.gd` reimplements the original's longest-word-first placement, candidate scoring against diagonal/reverse/overlap probabilities, 0.45 quality threshold with a 20-attempt/6-valid-attempt budget, guaranteed-solvable emergency fallback, and content-safety sanitization — the same algorithm shape as `src/puzzleGenerator.ts`. This is now backed by `tests/generator_parity_contract.gd`, a 500-seed statistical harness checking placement legality, content safety, attempt bounds, reproducibility, and per-mode diagonal/reverse/overlap distribution margins against the same thresholds the original certifies itself against.
- **Content**: identical 113 categories and 125,311/125,312-word dictionary on both sides, with matching tier splits (easy/standard/challenging) and load-order logic (`CategoryLoader` mirrors the original's `import.meta.glob` ordering).
- **Regions**: `scripts/regions.gd` ports the same 6 fixed-range regions (Glowing Grove → Verdant Beyond), banded seed rewards, category-bias weighting, and exactly-once reward claiming — explicitly commented as "frozen by the original's design doc."
- **Onboarding & accessibility**: both apps gate navigation by level thresholds and provide anchored (non-modal) contextual tooltips; Godot's accessibility preference set (reduced motion, high contrast, color-blind-safe, large text, reading-friendly text, no-timers) matches or slightly exceeds what was confirmed in the original, and is verified by `_test_accessibility_contract` in `gameplay_contract.gd`.
- **Garden core loop**: watering cooldowns, affliction onset/escalation/cure-via-bonus-word, and composting are all present in `scripts/garden_manager.gd`/`plant_affliction.gd`, mirroring the original's `gardenCare.ts`/`plantAffliction.ts` mechanics.

### Where Godot exceeds the original

- **Progression system**: the Rust/Tauri app has no XP, no ranks-with-real-thresholds beyond decorative Botanist Ranks, and one puzzle per level. The Godot port adds a full `PlayerProgression` (XP formula, 7-rank ladder, region-banded multipliers), `Stages` (multiple required games per level, growing by 10-level band), and `Mastery` (5-star weighted completion scoring, claim-once rewards) system — and critically, per the exploration, **this is already wired into live gameplay** (`puzzle_view.gd` calls `Mastery.compute_mastery()`/`claim_mastery_reward()`, `LevelFlow.complete_level()` gates frontier advancement on `Stages.all_required_games_completed()`). This is a meaningfully deeper replay/mastery loop than the original ever had.
- **Botanist Ranks retirement**: the old rank-only system has been fully superseded by `PlayerProgression.get_rank()`, cleanly removed from live code paths (only an orphaned, unused file remains) — a completed migration, not a half-done one.
- **Onboarding coachmark polish**: `coachmark_layer.gd` + `shaders/coachmark_spotlight.gdshader` implement a shader-driven spotlight cutout with a pulsing ring and explicit flash-avoidance sequencing (hidden-measure-then-reveal) — more visually sophisticated than the original's DOM-anchored tooltip approach, and it's covered by tests.
- **Semantic haptics**: `autoload/haptics.gd` provides a purpose-built semantic pulse API (`word_found`, `level_complete`, `promotion`, etc.) that the desktop/web-first original doesn't need but which is appropriate given Godot's stronger mobile push.
- **Generator parity test suite**: `docs/puzzle-generator-parity.md` + `tests/generator_parity_contract.gd` is a dedicated cross-implementation verification system that goes beyond what either side of the original (TS vs. Rust) does for *itself* — it's specifically built to catch drift between the old and new implementations, which is unusually disciplined for a port.

### Where Godot falls short

- **Power-ups / economy**: the original has 6 purchasable, stockable power-ups and a 3-item cosmetic store (two alternate theme palettes plus a "Golden Sprout Crest"). In Godot, `context_sidebar.gd::refresh_toolkit()` explicitly disables every power-up button except the free Hint, with a code comment confirming this is intentional and temporary ("Only the free first-letter hint is wired to real gameplay for now"). No cosmetic-store equivalent was found in the Godot exploration. This is the largest concrete feature-completeness gap.
- **`RewardIntensity` unwired**: Godot ported the original's unifying 5-tier celebration-intensity design (duration/scrim/audio-cue/particle-intensity per tier), including the assert-guarded per-achievement classification — but grep confirms it has zero real consumers; `presentation_celebration.gd` still hardcodes its own per-event-kind durations. The system exists but isn't doing its job yet.
- **Save robustness**: the original's `persistence.ts` (698 lines) has a versioned schema (v5), structural coercion of malformed fields, corrupted/future-version-save preservation with an explicit user-triggered reset flow, and multiple documented "never revoke an earned achievement" migrations. Godot's `game_state.gd` has a single schema version and, per its own code comment, **no migration chain by design** ("confirmed with the user"). This is a deliberate simplification appropriate for pre-release, but it is a real robustness gap if the port is judged strictly against the original's save-safety guarantees — and it will need attention before Godot's save schema changes for the first time post-launch.
- **Stage content authoring**: `data/stages.json` has exactly one authored entry (level 23, a 2-game pilot). The other 129+ campaign levels run on synthesized single-game defaults via `Stages.get_stage()`'s fallback logic — safe (verified "no behavior change" in tests) but means the multi-game system's actual content depth is almost entirely unauthored.
- **Unvalidated tuning**: `PlayerProgression.RANKS` XP thresholds are explicitly flagged in the handoff docs as untested placeholders pending real playtesting data — a real design-completeness gap distinct from a code gap.
- **Test volume**: 8 hand-rolled contract-test scenes (no GUT or similar framework) vs. 372 TypeScript + 16 Rust tests in the original. The Godot tests that exist are substantive (e.g., the 436-line `gameplay_contract.gd` and the 500-seed parity harness), but the original's sheer breadth — dedicated test files per domain module, CI-gated on every push — isn't yet matched.
- **Platform/build pipeline**: the original ships Windows/macOS/Linux/Android native builds plus an installable PWA web build, with full release automation (`release.yml`, `deploy-web.yml`) and a build-budget guard that fails the build if dev tooling leaks into production. No equivalent multi-platform build/release pipeline was surfaced in the Godot exploration — the project currently appears to target desktop + generic mobile via the GL Compatibility renderer, without confirmed platform-specific export/release automation.
- **Achievement art coverage**: 16 legacy achievements fall back to an emoji icon rather than bespoke artwork in `achievement_toast.gd` — a content/art gap, not a logic gap.
- **Small dispatcher gap**: `presentation_layer.gd::_scene_for_event()` has no explicit `"xp-award"` case in its otherwise-exhaustive event-kind `match`, silently falling through to the level-complete scene default. Currently harmless (both map to the same base scene) but worth closing for correctness clarity as more event kinds are added.

---

## Notable divergences worth flagging (design choices, not gaps)

- **Single currency, no confirmed cosmetics store** in Godot vs. Seeds + a 3-item cosmetic theme store in the original — may be an intentional scope cut for the port rather than an oversight; worth confirming with design intent rather than assuming it needs to be rebuilt.
- **No save-schema migration chain by design** — the Godot team made an explicit, documented decision to skip this for now rather than reaching version 1 with the original's full migration machinery. Reasonable pre-launch, but flagged above as a gap that will matter once a live schema change is needed.
- **GL Compatibility renderer** — a deliberate choice for broader device reach, unrelated to the original's Tauri/WebView rendering approach; not a completeness axis, just a different platform strategy.
- **Multi-game-per-level Stages/Mastery system** — this is a genuine design expansion beyond the original's scope, not a "port gap" in the other direction; it changes the core replay loop in a way the original never had, which is worth the user's explicit product sign-off if it hasn't already happened (the XP thresholds being flagged as unvalidated placeholders suggests it hasn't been playtested yet).

---

## Recommended next steps (prioritized)

1. **Wire the remaining power-ups** in `context_sidebar.gd`/`puzzle_view.gd` — this is the single largest visible-but-inert gap and likely the most player-facing.
2. **Wire `RewardIntensity` into `presentation_celebration.gd`** so the already-built unifying intensity scale actually drives celebration duration/scrim/particle behavior instead of the current hardcoded per-kind values.
3. **Author more of `data/stages.json`** — even a handful of additional hand-tuned stages beyond the level-23 pilot would validate the multi-game system's content-authoring workflow before scaling to all 130+ levels.
4. **Playtest and tune `PlayerProgression.RANKS` XP thresholds** — currently explicitly-flagged placeholders; this blocks confidently shipping the new progression system.
5. **Decide on a cosmetics/store economy** (or explicitly confirm it's out of scope for the port) — right now it's an unaddressed gap rather than a deliberate cut.
6. **Confirm/build the platform release pipeline** (Android export, any web target, CI test-gating) before this needs to ship on more than one platform.
7. **Revisit save-schema versioning** before the first post-launch schema change, using the original's `persistence.ts` migration/backfill patterns as a reference if a similar level of save-safety is desired.
8. **Close the small `"xp-award"` dispatcher gap** in `presentation_layer.gd` for correctness hygiene.
