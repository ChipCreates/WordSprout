# Approved panorama backgrounds

The Levels screen uses the 26 approved slices in `assets/backgrounds/levels/panorama/`, in numerical order. Each has matching PNG versions:

| Filename ending | Dimensions |
| --- | --- |
| `-1x.png` | 2435 × 1536 |
| `-2x.png` | 4871 × 3072 |
| `-3x.png` | 7306 × 4608 |

The existing full-resolution artwork was renamed to3x, following the requested naming convention. Lower tiers were resized from those masters with Lanczos filtering, without generative edits. Widths are rounded to the closest whole pixel. All78 files were checked for the expected dimensions and matching source/game hashes. Source versions remain in `C:/Users/chips/Panorma Slices/First Slice Enhanced/`.

The three conservatory scenes occupy slices05–07; original6 is now08. Bioluminescent and returning-dawn scenes occupy21–26. `manifest.json` records each slice's versions and first-loop level range.

## Runtime

`JourneyPanorama` defines the ordered artwork, campaign distribution and repeating journey. The first100 levels retain the established region ranges and rewards. Levels101–130 cross the extension, and131 starts the next panorama loop. The map builds additional loops as the frontier advances; each numbered stone still selects exactly one game. The Levels tab refreshes its state when revisited after progress changes.

Slices preserve their aspect ratio at a world height of768. They meet edge to edge with no overlapping fades, white-margin crop, tint or terrain distortion. Only visible slices and one neighboring slice on either side retain texture references. `JourneyArtResolution` selects the smallest suitable tier from the actual display scale, and supports explicit1x filenames as well as older unsuffixed assets.

New editable curves are in `paths/panorama/`. `scenes/journey_panorama_editor.tscn` previews the same artwork, curves and level markers used at runtime. The castle/cliff panel uses three explicit visible landings for markers, avoiding its hidden descent behind the cliff. The painted trail supplies the route visually; the old line overlay and terrain-specific botanical additions are not drawn over the replacement artwork. Previous draft authoring scenes retain their older references.

## Validation

- Godot import completed without script errors.
- `tests/gameplay_contract.tscn` checks tier selection, route endpoint continuity, non-overlapping stones, unchanged campaign boundaries, nearby texture loading/release, and frontier refresh into a second loop.
- `tests/panorama_render.tscn` renders all26 scenes for visual inspection; captures are under `C:/Users/chips/Panorma Slices/Game Integration/`.
- The main game launched successfully with the replacement artwork connected.

No new image-generation pass was used for this integration.

The subsequent [parallax upgrade](parallax-upgrade.md) adds scene-matched depth artwork and atmosphere, with1x/2x/3x cutouts, authored edge placement and local showers.
