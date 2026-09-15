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

## Current-state findings

- `data/stages.json` contains an authored level-23 entry with two games.
- `scripts/stages.gd` synthesizes three-game defaults for levels without authored entries.
- `scripts/context_sidebar.gd` disables every power-up except the free hint.
- `scripts/reward_intensity.gd` defines the intensity model but has no live consumer.
- `scripts/player_progression.gd`, `scripts/stages.gd`, and `scripts/mastery.gd` are present, with partial live wiring documented in `PROGRESSION_REDESIGN_HANDOFF.md`.
- No `.github` workflow or confirmed export pipeline is present in the repository root.

## Phase 0 limitation

Phase 0 runtime checks are pending a Godot 4.7.2 environment. Subsequent phase gates must not be marked complete until the listed Godot contract tests and diagnostics can run successfully.
