# Full panorama seam QA — September 13

All 14 boundaries captured in the running game. No boundary is accepted as a finished seamless join. This is a composition problem, not an upscaling failure.

| Boundaries | Findings |
| --- | --- |
| 1–2: Grove → connector → Falls | Different trail elevations, bridge geometry and waterfall/cliff ledges; broad fade ghosts structures. |
| 3–4: Falls → connector → Crystal | Bridges/stairs and main route disagree; independent waterfall geology, gradual color alone is insufficient. |
| 5–6: Crystal → connector → Hollows | Repeated conservatory architecture and inconsistent bridge/rock positions. |
| 7–8: Hollows → connector → Summit | Elevated suspension bridge and new ledges do not carry the painted trail continuously. |
| 9: Summit → Terraces | Floating-island gap changes to a solid flower terrace; native route crosses unsupported scenery. |
| 10: Terraces → Ridge | Lighting/time-of-day jump and incompatible cliff silhouettes. |
| 11–12: Ridge → connector → Orchard | Correct palette is not a matched edge; narrow feather made a cliff cut obvious. Vertical warp stretched terrain rather than repairing it. |
| 13–14: Orchard → connector → Beyond | Better palette continuity but ledge/path heights and cliff shapes still diverge. |

## Rendering corrections

Removed panel-local vignettes that repeated dark bands at boundaries. Removed animated background UV drift so painted trails stay still. Removed the recent narrow irregular feather and Ridge/Orchard vertical warp. Existing broad overlap remains a temporary presentation measure, not a seamless-art solution. Layered vegetation, particles, lights and weather remain animated.

## Required art correction

Compose connectors against both neighbors' actual overlap strips, not merely style references. Match trail center and width throughout the overlap, then stone planes, cliffs, water flow and horizon. Shared Curve2D endpoints only prove numerical route continuity; current internal curves also leave painted trails. Register native curves after the panorama is stable. Do not upscale replacements until they pass both boundary captures.

One Grove/Falls candidate was generated with built-in image generation before the scope expanded to all seams. It is deliberately not wired in or requested for upscaling: an independent painting is not evidence of matched edges. Its prompt is recorded in the accompanying candidate notes. Existing user-upscaled assets remain untouched.
