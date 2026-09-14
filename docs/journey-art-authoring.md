# Journey art authoring

Open `res://scenes/journey_path_editor.tscn` in Godot's 2D editor.

The Paintings node shows the same eleven zone and transition panels, overlap, tint, and border crop used by the game. Under Paths, select a P01–P11 Path2D and use Godot's curve point/handle tools to align its trail to the painted walkable ground. The gold route and numbered stone preview refresh as you move the handles. StonePreview's Show Stones and Show Route properties can hide the overlays while inspecting the art.

Save the curve resources after editing. They are shared with `levels_view.tscn`, not copies; the runtime route and stone locations use those exact resources and the same placement calculation as the preview.

Every panel is spaced 1100 world units apart. Except for the campaign's open ends, each curve ends at local x=1100 and the next begins at x=0 with the same y position. Entry and exit handles face horizontally. If changing a boundary's height, change both neighboring endpoints together. The gameplay contract test checks all ten joins for exact coincidence.

Parallax vegetation uses complete transparent cutouts, never rectangular crops. Repeatable fern and sapling clusters alternate horizontal mirroring and vary height, scale, and wind phase. The hard-entry lantern branch appears only at the far-left world boundary. Separate planes use camera rates 0.9 (atmosphere), 0.96 (mid vegetation), 1.0 (terrain and trail), 1.08 (near vegetation), and 1.18 (extreme foreground). Wind deforms the cutout vertices rather than sampling beyond a cropped texture edge.

The camera covers tall viewports while preserving world bounds. The shell's empty unlock-status row is hidden, so the map extends directly to the navigation surface.
