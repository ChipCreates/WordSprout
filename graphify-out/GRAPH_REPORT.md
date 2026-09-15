# Graph Report - wordsprout-godot  (2026-09-14)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 69 nodes · 65 edges · 12 communities (8 shown, 4 thin omitted)
- Extraction: 98% EXTRACTED · 2% INFERRED · 0% AMBIGUOUS · INFERRED: 1 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `8f627df1`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- build_parallax_assets.cjs
- build_journey_motion.cjs
- finish_parallax_placement.cjs
- install_scenario_parallax.cjs
- build_rock_variants.cjs
- magick
- build_tile_atlases.py
- scenario_upload.cjs
- remove_daisy_checkerboard.py
- build_parallax_previews.cjs
- build_puzzle_backgrounds.py
- install_panorama.py

## God Nodes (most connected - your core abstractions)
1. `magick()` - 4 edges
2. `fmt()` - 3 edges
3. `clean()` - 3 edges
4. `dimensions()` - 3 edges
5. `packed()` - 2 edges
6. `vector()` - 2 edges
7. `tiers()` - 2 edges
8. `bands()` - 2 edges
9. `pack()` - 2 edges
10. `branch` - 1 edges

## Surprising Connections (you probably didn't know these)
- None detected - all connections are within the same source files.

## Import Cycles
- None detected.

## Communities (12 total, 4 thin omitted)

### Community 0 - "build_parallax_assets.cjs"
Cohesion: 0.13
Nodes (14): branch, clouds, {execFileSync}, fern, frame, fs, jobs, manifest (+6 more)

### Community 1 - "build_journey_motion.cjs"
Cohesion: 0.18
Nodes (11): dir, fmt(), fs, nodes, packed(), path, resources, root (+3 more)

### Community 2 - "finish_parallax_placement.cjs"
Cohesion: 0.22
Nodes (7): bounds, {execFileSync}, fs, index, record, records, tiers

### Community 3 - "install_scenario_parallax.cjs"
Cohesion: 0.29
Nodes (5): bounds, cp, fs, jobs, records

### Community 4 - "build_rock_variants.cjs"
Cohesion: 0.40
Nodes (3): {execFileSync}, fs, records

### Community 5 - "magick"
Cohesion: 0.67
Nodes (4): clean(), dimensions(), magick(), tiers()

### Community 6 - "build_tile_atlases.py"
Cohesion: 0.67
Nodes (3): bands(), pack(), Pack generated 6x5 letter sheets into aligned 1x/2x/3x game atlases.

### Community 7 - "scenario_upload.cjs"
Cohesion: 0.50
Nodes (3): cp, fs, plan

## Knowledge Gaps
- **41 isolated node(s):** `branch`, `clouds`, `{execFileSync}`, `fern`, `frame` (+36 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 53 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **4 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `magick()` connect `magick` to `build_parallax_assets.cjs`?**
  _High betweenness centrality (0.000) - this node is a cross-community bridge._
- **What connects `branch`, `clouds`, `{execFileSync}` to the rest of the system?**
  _41 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `build_parallax_assets.cjs` be split into smaller, more focused modules?**
  _Cohesion score 0.13333333333333333 - nodes in this community are weakly interconnected._