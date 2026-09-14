# Levels page — night handoff

## Wired tonight

- Fifteen scenery panels. Skyblossom Terraces and Starlit Ridge extend Cloudreach Summit; Amberleaf Orchard and its connecting painting extend Verdant Beyond. These are presentation chapters, not progression regions.
- Existing six reward regions, ranges, difficulty/category bias, saved progress and reward-claim IDs are untouched.
- Levels 51–70 use three path panels; 71–100 use four. Minimum adjacent distance across levels 51–100 is about 149 world pixels, rather than overlapping 68-pixel stones.
- Three botanical depth tiers remain active. Terraces add two mirrored foreground cliffs; Ridge adds two real lantern/vegetation lighting rigs. Orchard uses enlarged autumn shrubs and nine small tumbling leaves.
- Terraces use warm drifting pollen/light haze; Ridge uses cool blue motes and denser blue mist; Orchard uses amber haze and windblown leaves.
- Level stones draw over foreground scenery so plants cannot hide their labels.
- Background resolution selection automatically uses sibling `-2x`/`-3x` variants. User-created variants are preserved. No Scenario generations, uploads or charges were started.

## Tomorrow's art work — not complete tonight

The new chapter native drafts are 1672x941. Keep the existing filenames and add `-2x`/`-3x` before `.png` (3344x1882 / 5016x2823). Authored WebP transitions use 3072x2048 / 4608x3072 for 2x/3x. Do not overwrite source art or crop/shift the trails during upscaling.

The painted seams are **not yet seamless**. Numerical Path2D endpoint joins pass, but that does not prove painted geometry alignment. In particular the straight preview path through new chapters needs to follow the painted trail more accurately. Open `scenes/journey_expansion_draft.tscn` in Godot to see all fifteen paintings with the editable shared curves and stone preview. The old `journey_path_editor.tscn` is the retained eleven-panel layout, not the expanded layout.

Check the new artwork joins at world x9900, 11000, 12100, 13200, 14300 and 15400. The first two new chapter curves currently enter/exit at y470; Orchard/connector enter/exit at y500. Preserve shared endpoints while adjusting handles and the connecting artwork. The current alpha overlap can expose ghosted geography; this needs an art pass, not a gray overlay.

## Verification

Godot 4.7.2 OpenGL renderer captured all three live chapters without runtime/shader errors. Gameplay/reward/scenery/resolution contracts pass, including all fifteen exact path joins, expanded spacing, six lantern lights, six crystal clusters, nine windblown leaves and 56 grounded freestanding sprites. The existing shutdown ObjectDB/resource warning remains. Changes are uncommitted.

## Generated draft asset paths

- `assets/backgrounds/levels/chapters/skyblossom-terraces-draft.png`
- `assets/backgrounds/levels/chapters/starlit-ridge-draft.png`
- `assets/backgrounds/levels/chapters/amberleaf-orchard-draft.png`
- `assets/backgrounds/levels/chapters/orchard-to-beyond-draft.png`

Created using built-in image generation. Its 4K size request was not honored; the returned files are native drafts, not native 4K masters.

## Generation prompts

Use case: stylized-concept. Asset: WordSprout landscape journey scenery, sharp 4K master 3840x2160, 16:9. Rich detailed hand-painted fantasy garden game art, crisp foliage and stone facets, no blur, no depth-of-field blur, no UI, numbers, text, watermark, frames or borders. A continuous clearly visible broad golden stone-and-earth walking trail traverses LEFT to RIGHT across lower-middle of image. Path center at left edge and at 80% image width must be 61% of image height with horizontal direction, then continues right into next landscape. Gentle winding trail, no abrupt drops, never hidden by foreground vegetation. Side-on elevated scenic perspective consistent with lush WordSprout gardens; foreground separated by natural vegetation, not a graphic overlay. Skyblossom Terraces: transition from pale slate mountain cliffs and conifers on left into lush high alpine terraces of white daisies, pale blue and pink blossoms, wild grass, small clear waterfalls, distant cloud sea, elegant stone arches and a tiny faraway pavilion. Daylight gold, blue sky, coherent mountain geography, lush calm garden exploration.

Use case: stylized-concept. Asset: WordSprout landscape journey scenery, sharp 4K master 3840x2160, 16:9. Rich detailed hand-painted fantasy garden game art, crisp foliage and stone facets, no blur, no depth-of-field blur, no UI, numbers, text, watermark, frames or borders. A continuous clearly visible broad golden stone-and-earth walking trail traverses LEFT to RIGHT across lower-middle of image. Path center at left edge and at 80% image width must be 61% of image height with horizontal direction, then continues right into next landscape. Gentle winding trail, no abrupt drops, never hidden by foreground vegetation. Side-on elevated scenic perspective consistent with lush WordSprout gardens; foreground separated by natural vegetation, not a graphic overlay. Starlit Ridge: left edge high alpine flower gardens, moving right into a twilight mountaintop botanical ridge with silvery blue wildflowers, softly luminous small lilies, dark slender conifers, lavender slate outcrops, tiny brass lanterns along the golden trail, cloud sea and stars in a gently deepening indigo sky. Keep path golden and readable, distant clouds warm sunset peach on right to lead toward autumn lands. No crystals. Crisp painterly garden detail, subtle enchanted mood.

Use case: stylized-concept. Asset: WordSprout landscape journey scenery, sharp 4K master 3840x2160, 16:9. Rich detailed hand-painted fantasy garden game art, crisp foliage and stone facets, no blur, no depth-of-field blur, no UI, numbers, text, watermark, frames or borders. A continuous clearly visible broad golden stone-and-earth walking trail traverses LEFT to RIGHT across lower-middle of image. Path center at left edge and at 80% image width must be 65% of image height with horizontal direction, then continues right into next landscape. Gentle winding trail, no abrupt drops, never hidden by foreground vegetation. Side-on elevated scenic perspective consistent with lush WordSprout gardens; foreground separated by natural vegetation, not a graphic overlay. Amberleaf Orchard: enter from cloudreach mountain garden on left into a warm suspended garden orchard of small copper-orange and crimson maple trees, amber grasses, moss-covered warm beige boulders, small golden lanterns, a little orchard gazebo far behind trail, white flowers, distant floating islands and peach gold sunset. Genuine terrain under trail. Rich warm autumn leaves, layered lush botanical detail. Not an empty cloud scene.

Use case: stylized-concept. Asset: WordSprout landscape journey scenery, sharp 4K master 3840x2160, 16:9. Rich detailed hand-painted fantasy garden game art, crisp foliage and stone facets, no blur, no depth-of-field blur, no UI, numbers, text, watermark, frames or borders. A continuous clearly visible broad golden stone-and-earth walking trail traverses LEFT to RIGHT across lower-middle of image. Path center at left edge and at 80% image width must be 65% of image height with horizontal direction, then continues right into next landscape. Gentle winding trail, no abrupt drops, never hidden by foreground vegetation. Side-on elevated scenic perspective consistent with lush WordSprout gardens; foreground separated by natural vegetation, not a graphic overlay. Connecting landscape from Amberleaf Orchard to the Verdant Beyond: left side orange-leaved orchard terraces and warm slate rocks, right side spectacular autumn floating islands with conifers, slender stone bridges, distant small golden-roof castles and layered waterfalls flowing into clouds. Same golden path continues coherently underfoot across the entire panel. Gradual botanical and geographic transition, no gray haze panel or hard seam. Sunset amber and peach cloud sea, foreground redorange shrubs flank but never cover trail.
