# Parity Completion Execution Baseline

**Date:** 2026-09-15
**Branch:** `codex/parity-completion`
**Source report:** `docs/rust-vs-godot-parity-report.md`

## Repository baseline

- Starting branch: `master`
- Starting working tree: clean
- Remote: `origin`
- Godot runtime/editor: not available in the shell or connected desktop app environment
- Runtime contract tests: not executed because no Godot runtime is available
- Static repository inspection: completed

## Scope decisions for execution

- Power-ups, RewardIntensity, multi-game stage flow, XP/rank migration, authored stages, save robustness, and release validation remain in scope.
- Cosmetics/store functionality is deferred until the core power-up and progression work is complete; it must not be implied by active UI.
- Existing platform intent remains the Godot project's single-engine, cross-platform target, but concrete desktop/Android/web export scope must be confirmed before Phase 8.
- Existing region ranges and the current progression redesign contracts are preserved.

## Current-state findings (updated 2026-12-29 for Godot 4.8)

- Godot `4.8.stable` is installed at `/usr/bin/godot`; all 5 headless contract test suites (`gameplay_contract`, `field_kit_header_contract`, `generator_parity_contract`, `journey_animation_contract`, `puzzle_theme_contract`) pass with exit code `0`.
- `data/stages.json` contains **7 authored two-game stages** (levels 10, 23, 25, 35, 45, 60, 80) spanning all 6 campaign regions.
- `scripts/stages.gd` synthesizes progression-band default games for levels without authored entries.
- `scripts/context_sidebar.gd` enables all 6 power-ups when charges or sufficient seeds are available (no longer Hint-only).
- `scripts/reward_intensity.gd` is wired into `scripts/presentation_layer.gd` (driving duration, scrim, and audio enablement), and `"xp-award"` is explicitly mapped in `_scene_for_event()`.
- `scripts/player_progression.gd`, `scripts/stages.gd`, and `scripts/mastery.gd` are wired into live gameplay; `PlayerProgression.RANKS` thresholds remain provisional pending playtesting.
- No `.github` workflow or confirmed export pipeline is present in the repository root.

## Phase 0 status

Phase 0 headless contract checks now run and pass on Godot 4.8. GUI editor verification (including `addons/godot_mcp_toolkit` dock behavior under 4.8) and export/release pipeline setup remain pending.
