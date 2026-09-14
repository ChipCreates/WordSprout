# Panorama parallax and atmosphere

## Connected foreground pilot (scene 13)

Scene 13 now uses a connected alpine meadow bank of embedded granite, moss,
grass and small flowers in place of the oversized blue flower clump. A smaller
windswept pine uses a cooler scene tint; the original rock silhouette remains as
a small near-plane accent. The bank retains the reference's sunlight orientation
and hides its base below the viewport. Other scenes retain their existing layouts.

The built-in image generator supplied the new bank, using Slice-13 as its visual
reference. Both generation attempts returned painted checkerboards. The existing
alpha-cleanup routine removed border-connected matte, with interior neutral areas
preserved and edge cleanup limited to one pixel. The lateral 12% of the bank fades
to transparency to blend into adjacent scenery. Assets are installed under
`assets/backgrounds/parallax/patches/alpine-bank-v2*`, with 1x/2x/3x RGBA tiers,
mipmaps and the shared silhouette-softening shader. Larger tiers are
resampled from the generated source, rather than separately generated detail.
The final prompt and processing notes are in `tools/connected-bank-generation.json`.

Run `tests/parallax_render.tscn -- --alpine-only` to capture scene 13 and its camera
motion sequence. Its preview is `Scene-13.png`; motion frames are
`Working/Motion-13-XX.png` in the preview directory below.

The replacement panorama now has five independent depth planes: far haze (0.72 camera speed), valley cloud ribbons (0.86), middle vegetation (0.95), nearby plants (1.09), and foreground plants/canopies (1.23). The painted terrain, paths and water remain fixed. Lantern vegetation lights, crystal glints, leaf sway, localized rain, fog, autumn wind and luminous motes are connected to the scene again. Plants have been raised and enlarged so the middle and near layers remain visible above the bottom of the viewport.

## Artwork

`assets/backgrounds/parallax/resolution-manifest.json` lists31 graphics, each with explicit1x,2x and3x RGBA versions. Unsuffixed filenames remain1x compatibility copies for older references. The14 existing graphics received matching resolution tiers; flowers, leaves, bark, crystals, lantern hardware and stone were refined with the built-in image-generation tool. The framing graphic was assembled from those refined cutouts. Mist retains the earlier clean transparent artwork and its intentionally soft appearance.

New panorama-derived artwork includes hanging conservatory wisteria, luminous fern/mushroom foliage, a separate valley-cloud ribbon, and an autumn overhead canopy. Cloud and autumn variants were assembled from the matching detailed/transparent graphics. The two direct panorama extractions were created from the approved conservatory and luminous backgrounds.

Full generation prompts and reference roles are recorded in `tools/parallax-generated.json`. Mode: built-in image editing with local image references; no API/CLI image-generation fallback. Some outputs contained a painted checkerboard, so their alpha was cleaned and inspected on contrasting surfaces. The generated haze variant was rejected in favor of the clean earlier overlay. Optional additional conifer and luminous-vine generation attempts reached the image-generation usage limit and were not installed.

At the user's request, Scenario generated ten additional high-detail RGBA sprites using GPT Image2 and the approved backgrounds as style references: a tall spruce, windswept pine, rounded boulder, low scree cluster, heart-leaf vines, ivy, chain-hung iron lantern, round glass lantern, luminous mushrooms and luminous flowering plant. These are installed under `assets/backgrounds/parallax/scenario/` in three resolution tiers. All ten outputs had real alpha. Prompts and reference roles are in `tools/scenario-parallax-prompts.json`; asset IDs are in `tools/scenario-parallax-assets.json`. The jobs used558 Scenario CU in total, in batches of seven and three because of the team's concurrency limit. `tools/install_scenario_parallax.cjs` installs downloaded artwork and records its placement bounds.

Earlier graphics are preserved at `C:/Users/chips/Panorma Slices/Parallax Upgrade/Earlier Graphics/`. Background PNGs were not edited during this pass.

## Placement and settings

Complete grounded sprites use stable variation in scale (0.78–1.22), vertical root depth and horizontal mirroring. Roots stay below the viewport, and decorative objects draw beneath interactive level stones. Nearby textures select the appropriate resolution tier; distant texture references are released. Linear mipmap filtering prevents fine texture from becoming grainy when large cutouts are displayed smaller.

Ground-contact placement now uses alpha-derived painted bounds (`placement-bounds.json`) rather than the padded canvas bottom. The painted foot is always at least28 world pixels below the viewport bottom, so no unsupported stump, post base or rock foot can appear during scrolling. The foreground intentionally overlaps the scene with its ground contacts occluded beyond the screen edge. Suspended lanterns use `hanging-leaf-lantern` artwork extracted from the actual hanging branch graphic; standing woodland post lanterns are restricted to ground-contact placements. `tools/finish_parallax_placement.cjs` records bounds and finishes the extracted hanging silhouette.

All26 scenes now have individually authored three-column palettes for middle planting, nearby plants and foreground accents. Flowers, daisies, saplings, alpine trees, ferns, shrubs, boulders, crystals, mushrooms and luminous foliage are used in different combinations instead of assigning the same three sprites throughout an entire region. Canopy widths also vary at their authored entrances. The Scenario batch supplies new silhouettes in addition to variations of the earlier library.

All solid parallax graphics now use a subtle 1.4-world-pixel silhouette blur,
including foliage, rocks, canopies, vines, lanterns, crystals and luminous plants.
The shared nine-tap weighted filter blends only where neighboring alpha values
differ, preserving opaque interior detail. Samples are premultiplied before
filtering and restored to straight alpha to avoid dark fringes. Radius is computed
from displayed sprite dimensions so it stays consistent across resolution tiers.
Mist retains its existing soft shader. The foreground keeps its 6% darker grade
and gentle night grade; crystal glints and luminous emission remain active.
Sparse foreground motes draw at z6, between the foreground graphics (z5) and level
stones (z8), while other particles remain behind the graphics. Pendulum rotation
animates suspended lanterns; rooted foliage uses anchored wind deformation.

No guessed normal maps were installed. Reliable surface normals require authored geometry/height information; converting the painted lighting directly would encode shadows and highlights as false geometry. Existing local lights remain masked to vegetation.

Cropped canopy graphics are not randomly repeated. They have authored entrances at slices01,03,05,08,10,18,22,24 and26, with the cropped sides anchored to the viewport edge and smooth fades on scene exit. Separate vine curtains attach only to the top at slices02,04,08,10,22,24 and26; their lateral silhouettes are complete. Additional complete lanterns hang on suspension cords in wooded slices03,08,10,22 and24 and gently swing. Woodland uses chain-hung iron lanterns, luminous scenes use round glass lanterns, and slice03 uses the hanging leaf lantern. Standing post lanterns occur only at slices05 and09. Other cropped bases remain embedded below the viewport. The manifest records edge-placement policies.

Cloudreach uses five rock silhouettes: the original outcrop, broad and tall assemblies from `tools/build_rock_variants.cjs`, and the new rounded boulder and low scree cluster. Tall spruce and windswept pine silhouettes add another visible depth. Adjacent clusters have alternating horizontal orientations, different sizes and root heights. The cloud ribbon crosses the valley at a separate speed from both plant layers and the foreground rocks.

Starry slices08–10 and21–24 have an occasional short shooting star, separated by22–41 seconds of time spent in starry areas. Stars do not appear in daylight and are suppressed by reduced motion or disabled effects.

Rain appears only as light local showers at slices04 and09. Other areas use their mist, wind, light or motes. Reduced motion stops parallax drift, wind and pulsing effects; the effects setting disables mist sprites and environmental glow. Luminous sections use cyan motes instead of autumn leaves. Ambient particles continue through later panorama loops.

## Validation and previews

All93 resolution variants have proportional dimensions and RGBA channels. The gameplay contract verifies five distinct speeds, varied sizes/heights/mirrors, five rock silhouettes, suspended lanterns without post artwork, occluded painted ground contacts, shooting-star activation/reduced motion, authored canopy placement, transparent corners, glow masks/settings, and the existing panorama route and progression behavior. Godot rendered all26 scenes, plus camera-motion sequences for the conservatory, woodland, Cloudreach and luminous forest.

Previews are in `C:/Users/chips/Panorma Slices/Parallax Upgrade/`: `Conservatory-parallax.gif`, `Woodland-parallax.gif`, `Cloudreach-parallax.gif`, `Luminous-parallax.gif`, `Shooting-star.png`, and individually numbered `Scene-XX.png` captures. Source control contains the graphics, import settings, shaders and runtime integration; the large inspection captures stay outside the game folders.
