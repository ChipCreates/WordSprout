# Mountain panorama gap strips

Mode: built-in image generation, compositing/edit.
Input: C:/Users/chips/Untitled.png, 30136 × 2304. Only generated crops are delivered; the source panorama and game assets are unchanged.

Outputs:
- mountains-terraces-gap-slice-v1.png: 773 × 724, crop +468+0 from generated 2172 × 724.
- terraces-ridge-gap-slice-v1.png: 964 × 724, crop +400+0 from generated 2172 × 724.

The generator changed the reference aspect ratio and slightly redrew neighbors. These are painting candidates, not pixel-exact inpainting. Match each actual gap's width and canvas height in Krita, checking terrain/path margins before upscaling. Do not infer final width from output aspect ratio.

## Mountains to terraces prompt

Use case: compositing. Input image 1 is the edit target: cropped fantasy panorama with a BLACK missing strip. Fill ONLY the black strip between 21.55% and 57.16% of canvas width, full image height. Keep all painted areas outside it fixed in place and scale. Maintain canvas framing and edge-to-edge illustration, no borders.
Join the bright alpine mountain trail on the left to the sunlit flower-filled stone terraces on the right. Precisely connect golden path margins: left cut edge path center about 42% image height, right cut edge about 48%. A single gently descending gold stone trail runs through the gap with natural irregular slabs, continuous supporting rocky ground, not floating. Match scale of both neighboring paths. Continue blue sky, white clouds and distant snowy mountains at top; transition rugged pine-lined mountain ledges into pale weathered stone terraces, moss, modest daisies and blue/pink alpine flowers. Gray-blue stone cliffs and grounded foliage fill bottom; waterfalls and cloud depth can continue unobtrusively behind ledges. Match saturated painterly fantasy-game illustration. No new castle or building, no extra major bridge, no new landmark, no abrupt fade, no gray veil, no black, no text. Only reconstruct missing artwork, preserve neighbors.

## Terraces to ridge prompt

Use case: compositing. Input image 1 is the EDIT TARGET with a black missing panorama area. Reconstruct ONLY the full-height black strip from 18.42% to 62.79% canvas width. Keep both painted neighbors fixed, retain their placement and scale. Same framing, no margins.
Connect sunlit alpine flower terraces at left into lantern-lit dusk mountain ridge at right through one continuous landscape. Highest priority path alignment: golden trail crosses left gap boundary around 69% image height and right gap boundary around 46% height. Build a continuous gently rising stone-slab trail across a grounded rocky hillside, following those exact edge margins, not a floating ribbon or cliff dead end. Match trail width/perspective. Continue mossy rocks, small daisies, blue/pink alpine flowers at left into gray-purple stone outcrops, white daisies, lavender flower spikes and evergreen pines at right. Foreground rooted vegetation and rocks fill bottom, no chopped bushes. Continue distant snowy mountain peaks and cloud valley; transition sky naturally from pale daylight blue at left through blue twilight to existing deep starlit indigo at right using coherent sky and distant terrain, NOT a transparent gray overlay or a vertical band. Right neighboring lantern remains in place, warm light may spill naturally on nearby trail. No extra castle, gazebo, new house or bridge, no major new landmark. Same detailed painterly fantasy game art. No black, no text, no borders. Change only missing black area; preserve existing artwork.
