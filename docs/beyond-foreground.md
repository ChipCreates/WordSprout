# Verdant Beyond foreground

Asset: `assets/backgrounds/parallax/beyond/autumn-shrub-v1.png`, generated using the built-in image-generation tool with the user's autumn garden crop as a reference. Alpha transparency preserved.

Three sparse shrubs accompany arrival into Beyond and the final zone. Two near-plane shrubs and one closer mirrored shrub use foliage wind, varied scale and below-viewport root placement. No path stones or curves changed.

Follow-up: increased shrubs to scales 0.34/0.42 and buried their bases 65–81 world pixels below the viewport. Grounding now ignores low-alpha export specks when locating the solid painted base. Nine small orange leaves use three code-native silhouettes, varied 8–14 pixel dimensions, gentle wind drift, rotation and tumbling. Leaves appear only in Beyond and fade out when particles or motion effects are disabled.

Freestanding botanical and crystal sprites now anchor their painted silhouette's base below the actual viewport bottom, accounting for transparent padding and parallax movement. This corrects the reported floating foliage and crystal patch across window sizes. The initial hanging branch is excluded.

## Final prompt

Use case: stylized-concept. Asset type: isolated transparent parallax foliage sprite for WordSprout Verdant Beyond. Input image: user's autumn garden crop is a palette and botanical style reference only. Generate ONE low asymmetrical lush shrub cluster with small broad lobed orange, copper, golden amber and russet-red leaves on natural fine branching stems. A little dark mossy rock and a few tiny golden grasses at base. Painterly detailed fantasy garden illustration matching the reference. Not a tree, not a frame: a low mound of autumn vegetation for bottom-edge foreground. Entire silhouette visible with ample transparent padding on EVERY side. Genuine alpha transparency, no background scene, no path or stepping stones, no hard rectangular edge, no gray/checkered matte, no text/watermark. Square canvas.

## Verification

Rendered arrival and the final zone in Godot 4.7.2's actual OpenGL renderer without shader/runtime errors. Gameplay/scenery contracts pass, including six crystal formations and all 42 freestanding botanical/crystal sprites registered for grounding. The existing shutdown resource warning remains.
