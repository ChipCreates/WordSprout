# Summit formations and Hollows lanterns

New assets generated with the built-in image-generation tool, preserving alpha transparency:

- `assets/backgrounds/parallax/summit/cliff-formation-v1.png`
- `assets/backgrounds/parallax/hollows/woodland-lantern-v1.png`

Three Summit formations use two foreground parallax speeds, varied sizes/heights, and horizontal mirroring. Dedicated scenery planes draw before the route so level stones remain readable and usable. No path curves or level positions were changed.

Four Hollows lanterns travel at near and foreground speeds. Each has a real warm PointLight2D attached to its parallax anchor. Light mask 2 illuminates independent vegetation, not the path markers or UI. The lantern glass is unshaded to retain its glow. Nearby ferns are darker outside the light pool. A subtle light flicker stops under reduced motion.

Rain now uses two independent streak depths, wider/longer drops, greater opacity, and a stronger Hollows intensity than Falls. Rain draws over foreground scenery within the world viewport (not over the screen UI). It fades gradually across region boundaries and remains disabled by reduced-motion/particles preferences.

## Final prompts

### Cliff formation

Use case: stylized-concept. Asset type: transparent foreground scenery sprite for WordSprout Cloudreach Summit. Input image 1 (user's mountain crop) is a rock shape/style reference only. Generate one isolated asymmetrical natural rock formation: three chunky weathered pale slate and warm beige cliff boulders with deep angular fissures, irregular stacked geology, moss on ledges, a few ferns and small white daisies at base. These are cliff formations NOT stepping stones, NOT a paved trail: no path or bridge. Painterly lush fantasy game illustration matching reference. Entire freestanding formation visible, ample transparent padding all sides, genuine alpha transparency. Square canvas. No scene/background, no gray/checkered matte, no rectangle, no text/watermark.

### Lantern

Use case: stylized-concept. Asset type: transparent parallax lantern sprite for WordSprout Mosswood Hollows. User's second image (bridge lantern crop) is subject and style reference only. Generate ONE isolated brass-gold woodland lantern mounted on a short weathered wooden upright post. Angular pyramidal pagoda cap, bright warm yellow glass chamber with vertical brass mullions, wooden post beneath down to small irregular mossy rock footing. No bridge, no ropes, no background scenery, no surrounding vegetation (vegetation will be independent in engine). Painterly detailed lush fantasy game art matching reference. Front three-quarter view. Entire post and cap visible, generous transparent padding all sides, genuine alpha transparency. No huge baked halo: glass luminous but dynamic light will be added by Godot. Square canvas. No text/watermark, no gray/checkered matte or rectangle.

## Verification

Captured both zones at two camera positions using Godot 4.7.2's actual OpenGL renderer. Checked four lantern PointLight2D instances and vegetation-only masks; compared light-enabled and light-disabled renders. Gameplay tests run separately. Existing painted-path alignment and background seam issues are outside this pass.
