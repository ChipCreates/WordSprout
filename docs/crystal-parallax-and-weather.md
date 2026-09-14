# Crystal parallax and journey weather

The Conservatory has eight isolated amethyst clusters across three independently scrolling depth planes. Repeated clusters are mirrored horizontally and vary in height and scale. Their placement compensates for the zone's distance from the world origin, so faster planes remain associated with the Conservatory rather than drifting into unrelated zones. Crystals stay rigid; the glint shader only changes their violet facets' brightness.

New asset: `assets/backgrounds/parallax/crystals/amethyst-cluster-v1.png`. Generated with the built-in image-generation tool, using the user's garden crop and the existing Conservatory painting as references. Alpha transparency is preserved.

## Final generation prompt

Use case: stylized-concept. Asset type: transparent isolated parallax sprite for WordSprout Crystal Conservatory. Reference images: the attached garden crop and conservatory landscape are style/subject references only, not edit targets. Generate ONE freestanding cluster of five tall faceted luminous amethyst crystals: tallest central spire, asymmetrical shorter angled shards, vivid magenta violet translucent facets with pale pink glowing edges and warm inner light. Small irregular dark stone base with restrained moss and two tiny flowers matching the painterly lush fantasy garden. Entire object fully visible with generous transparent padding on EVERY side. Genuine alpha transparency; no scene, no rectangle, no gray matte, no checkered background, no text, no watermark. Illustrated detailed hand-painted game art, not photorealistic, not flat vector. Glow contained around crystal edges; no huge fog halo. Square canvas.

## Effects in place

- `crystal_glint.gdshader`: restrained moving highlights on crystals, no vegetation bending.
- `journey_fog.gdshader`: world-anchored layered noise wisps, concentrated toward the ground; drawn above the painting instead of hidden behind it. Lavender in the Conservatory, denser in the Hollows.
- `journey_rain.gdshader`: sparse slanting rain in the Falls and Hollows, fading in/out gradually as the camera changes zones.
- Existing foliage wind, background atmosphere, mist drift, and path-flow shaders remain active.
- Ambient particle emitters now cover all eleven journey panels, not just the unlocked frontier. Conservatory motes are lavender; other zones use warm fireflies.

Reduced motion freezes fog/glints and disables rain and particle motion. The particles preference disables rain and motes; static atmospheric mist remains. These are visual effects, not a weather simulation. No thunder or rain audio has been added.

## Verification

Rendered the Conservatory at three camera positions in Godot 4.7.2's actual OpenGL renderer, with no shader/runtime errors. Gameplay contract tests pass; the existing shutdown resource-leak warning remains. This pass does not resolve the previously identified painted-path alignment and background seam issues.
