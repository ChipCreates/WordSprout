# Puzzle generator comparison — 2026-09-14

Compared against the local original at `C:/Users/chips/Projects/WordSprout/src/puzzleGenerator.ts`, its certification tests in `puzzleGenerator.test.ts`, and `GameCanvas.tsx` for persistent found-word capsules.

| Behavior | Godot result |
| --- | --- |
| Difficulty curve, diagonal/reverse preferences, overlap preference | Same formulas and thresholds as original |
| Longest targets placed first; eight straight directions | Same placement strategy |
| Candidate scoring; choose randomly within 0.75 of top score | Same strategy; engine RNG produces different individual boards |
| Optional bonus goal based on mode, board size, remaining space | Same formula; missing optional bonuses reduce quality instead of rejecting a valid target board |
| Quality score, bounded retries | Same four components, 0.45 threshold, 20 total attempts, six valid candidates |
| English letter frequencies and 40% target-letter filler bias | Same rules |
| Accidental denied-string sanitization, protecting placed letters | Same main-loop sanitization and residual-candidate rejection |
| Deduplication and A–Z character validation | Same defensive rules |
| Emergency fallback | Preserves all targets; additionally accounts for long bonus words and phone row caps |
| Restricted allowed directions | Added configurable `allowed_directions`, defaulting to all eight |
| Opt-in rectangle, diamond, triangle masks | Added the original mask formulas to placement and fill; fallback uses rectangle as in original |
| Canonical board metadata and paths | Added `board` with version, shape, geometry, topology, cells, neighbors, and word paths; field names use Godot snake_case |
| Independent invariant audit | Added bounds, duplicates, characters, board size, and actual letter validation |

Shaped boards and geometry metadata are generator options. The campaign Play UI still uses its existing rectangular tile layout; no shaped pilot content is enabled. The original's path-turn and glyph-rotation defaults are also zero, not implemented generation mechanics.

## Verification

`tests/generator_parity_contract.tscn` passed: 500 seeded representative boards; promised target and bonus letter checks; content safety; attempt and quality bounds; reproducibility; duplicate/invalid inputs; emergency fallback; restricted directions; all three shape masks.

Difficulty sampling over 120 seeds per mode passed the original's distribution margins (challenging exceeds easy by 0.2 diagonal, 0.15 reverse, 0.02 overlap). Observed easy ratios: 0 diagonal, 0 reverse, 0 overlap. Challenging: 0.892 diagonal, 0.552 reverse, 0.043 overlap. These establish the mode distinction rather than claiming identical random layouts across JavaScript and Godot.

`tests/gameplay_contract.tscn` passed with additional checks for capsules surviving drag release and resize, fresh visible target lists, and games remaining decreasing after completion. A live screenshot confirmed the persistent pill on the board.

Found-word pills are now independent of transient tile selection. The original draws round-capped strokes at 75% of cell width; Godot uses the same width with a translucent fill and outline to keep the existing raster letter artwork readable. Capsules remain until the next board is generated.

The Play header always shows `Game N of M` and the number of unfinished required games before the next level; optional games do not delay unlocking.
