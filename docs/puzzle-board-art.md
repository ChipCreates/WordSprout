# Puzzle board artwork

Built-in ImageGen produced the six illustrated alphabet sets in `assets/tiles`.
The final art direction emphasizes small-phone legibility: large high-contrast
letterforms, broad material shading and bevels, and no corner ornaments or fine
textures. Each region has its own material, listed in `art-manifest.json`.

Final prompt set: simplify each region's 6-column, 5-row alphabet sheet for a
12×12 board displaying tiles at 28–64 pixels. Preserve the exact A–Z arrangement
(A–F, G–L, M–R, S–X, Y/Z/four blanks); remove leaves, moss, cloud motifs, small
facets, cracks, ripples and grain. Use two or three broad painted shading tones,
one broad material bevel, and very large bold ivory letters filling 70% of the
tile face with a thick dark outline. Keep front-facing square tiles uniformly
aligned. Extract the background to genuine transparent PNG alpha.

The crystal set was regenerated with the same requirements and bold sans-serif
letters after background extraction did not produce transparent pixels.

`tools/build_tile_atlases.py` extracts and aligns the sprites, preserving alpha,
then packs 1x/2x/3x atlases with 96/192/288-pixel cells. Source masters are kept
beside the atlases. The renderer selects the tier from the tile's physical
display size and keeps normal text as a high-contrast accessibility fallback.

Phone layout puts the board above word cards and tools. The usable logical board
width selects a generation cap: below 360 pixels → 8×8; 360–407 → 10×10;
408 or more → 12×12. These are caps; early levels retain their smaller boards.
The cap is applied before generation and remains stable during a puzzle.
Android UI uses display density so raw high-resolution pixels do not imply a
desktop layout. These thresholds still need calibration on physical phones.

## Quiet backgrounds

The play screen uses dedicated plain matte-paper backgrounds in
`assets/backgrounds/puzzles`, not journey scenery or level slices. Each has a
light grain and sparse low-contrast theme motifs around the edges. The shared
background prompt requests an almost solid plain surface, barely visible motifs
at 4–6% contrast, an empty center, and no scenery, horizon, text, objects or
dramatic lighting. Region variants: sage/leaves; pale blue/water curves;
lavender/crystal silhouettes; muted olive/ferns; sky gray/cloud contours;
oatmeal/autumn leaves. Generated with built-in ImageGen; exact prompts are saved
in `assets/backgrounds/puzzles/art-prompts.json`.

`tools/build_puzzle_backgrounds.py` builds 512/1024/1536-pixel 1x/2x/3x PNGs.
The same background supports portrait and landscape framing. Midnight mode
darkens the paper surface and uses light heading ink; light mode uses dark ink.

Run `tests/puzzle_theme_contract.tscn` to check all themes, resolution tiers,
phone caps, fallback placement, and dense-board hit testing. With a rendered
viewport it also saves previews to the Godot user directory. `--shell` includes
navigation; `--region=<region-id>` selects one theme. Phone-sized runs verify
touch dragging selects a full vertical word without scrolling the cards.
