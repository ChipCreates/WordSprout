# WordSprout Play, Levels, and Field Kit Implementation Plan

Status: design approved; implementation not started.

Purpose: handoff-ready execution plan for a new Luna task. Work through the phases sequentially. Every phase gate is mandatory: do not advance through a failed gate.

## Locked design decisions

### Shared header

- Retain only the existing WordSprout word-art logo. Remove extra logo art and duplicate brand copy.
- Use one prominent contextual block beside the logo.
- Keep primary navigation centered.
- Keep Seeds, compact player progression, Settings, and Help on the right.
- Move relevant profile, level, region, category, and XP information out of the oversized sidebar.
- Preserve the existing Godot background colors, transparency, blur, and border colors.
- Hide the sidebar on Play, Levels, and Field Kit.
- Do not redesign Garden, Trophies, Store, Settings, or Help in this project.

### Seed-count pill asset

- Use the newly replaced seed asset as the canonical seed-pill icon.
- The new artwork uses the same filename/path as the original and includes 2x and 3x versions.
- Preserve all supplied variants.
- Verify which resolution Godot actually loads; do not assume suffix-based automatic density switching.
- Keep the icon crisp without changing the pill's intended size or aspect ratio.
- Review import filtering, mipmaps, and scaling at every target resolution.
- Ensure no stale imported copy of the original seed artwork appears.
- Updating the seed count must not resize or shift the header.

### Play page

- Use the approved two-panel desktop layout:
  - Board and Garden Boosts on the left.
  - Target words and bonus discoveries on the right.
- Remove vines and decorative foliage from the board's immediate background.
- Remove the redundant pills above the board.
- Add one integrated status strip containing:
  - Idle instruction.
  - Target-found feedback.
  - Bonus-found reward feedback.
  - Invalid-word feedback.
  - Active boost status.
  - Reset-selection action.
- Do not display selected letters in the strip; the existing tile-selection animation already handles selection feedback.
- Target words use one or two columns only as needed.
- Bonus discoveries remain compact and readable and wrap responsively.
- Preserve large word-list type, compact card height, thin low strikethrough, found leaves, and current colors.

### Garden Boosts

- Provide six board slots.
- A new player begins with Hint assigned to slot one.
- The remaining five slots are empty cards with a centered `+`.
- Hint remains the free starter action.
- Other boosts consume their existing inventory charges.
- Empty slots direct the player to Field Kit.
- The selected loadout persists between sessions.
- Boosts are assigned, removed, replaced, and reordered from Field Kit.
- A boost can occupy only one slot.
- Hint may be removed or replaced after the initial default is established.

### Levels page

- No sidebar.
- No visible scrollbar.
- The panorama occupies the complete content area beneath the header.
- The visible region title, tagline, current frontier, and player progression move into the shared header where appropriate.
- Retain level stones, map navigation, frontier control, selected-level card, atmosphere, and journey motion.
- Remove the map's redundant inset title overlay after its information is available in the header.

### Field Kit page

- Treat Field Kit as the expedition-preparation hub.
- The desktop layout contains:
  - Board Loadout.
  - Garden Boost inventory/catalog.
  - Field Notes.
  - A compact Expedition Log derived from existing progression statistics.
- Field Notes are not repeated on Play or Levels.
- Newly claimable notes trigger a nonmodal popover anchored to the Field Kit navigation button.
- An unread marker remains until Field Kit is opened.
- Claiming all current notes and rotating the expedition may produce a “new expedition notes available” notification.

---

## Phase 0 — Baseline and scope protection

### Step 0.1 — Preserve the current worktree

Tasks:

- Record the existing dirty-worktree state.
- Do not reset or overwrite current tile-animation, bonus-word, diagonal-selection, responsive-list, window-size, or sidebar work.
- Capture baseline screenshots at:
  - 1920x1080.
  - 1600x900.
  - 1366x768.
  - 1024x768.
  - A representative phone viewport.
- Run existing gameplay, puzzle-theme, generator, and journey contracts.
- Record any failures that existed before implementation.

Primary files:

- `scripts/main_shell.gd`
- `scripts/puzzle_view.gd`
- `scripts/levels_view.gd`
- `scripts/field_kit_view.gd`
- `tests/gameplay_contract.gd`

### Phase Gate 0

Pass only when:

- Baseline tests and screenshots are recorded.
- Existing user changes are identified and preserved.
- No implementation files were altered during baseline inspection.
- The three-page scope and locked decisions above appear in the task notes.

---

## Phase 1 — Persistent loadout and notification contracts

### Step 1.1 — Define the Garden Boost loadout model

Tasks:

- Add a six-slot loadout to `GameState`.
- Use this default for a save that does not yet contain the loadout field:

```gdscript
[
    "single-letter-sprout",
    "",
    "",
    "",
    "",
    "",
]
```

- Normalize older or malformed saves:
  - Always return exactly six slots.
  - Reject unknown boost IDs.
  - Remove duplicate assignments.
  - Preserve the first valid occurrence.
  - Backfill Hint only when the loadout field does not exist.
- Add helper operations for:
  - Assigning a boost.
  - Removing a boost.
  - Swapping or reordering slots.
  - Finding the slot containing a boost.
- Save immediately after a Field Kit assignment.

### Step 1.2 — Add Field Note unread state

Tasks:

- Add persisted `unread_field_note_ids` state.
- Compare Field Note state before and after each event.
- Detect transitions from incomplete to completed.
- Add newly claimable note IDs to unread state.
- Detect expedition rotation after the third claim.
- Expose signals or events for:
  - `field_note_ready`.
  - `field_notes_rotated`.
  - `garden_boost_loadout_changed`.
- Clear the unread marker when Field Kit is opened, without claiming the reward.

### Step 1.3 — Extend automated contracts

Tasks:

- Test default loadout creation.
- Test old-save backfill.
- Test unknown and duplicate boost normalization.
- Test assignment, removal, and reordering.
- Test loadout persistence.
- Test newly completed Field Notes becoming unread exactly once.
- Test expedition rotation notification.
- Confirm existing inventory purchase and consumption behavior remains unchanged.

Primary files:

- `autoload/game_state.gd`
- `scripts/powerups.gd`
- `scripts/field_notes.gd`
- `tests/gameplay_contract.gd`

### Phase Gate 1

Pass only when:

- Existing saves load safely.
- The new loadout always normalizes to six valid, unique slots.
- Hint appears only as the missing-field default.
- Field Note notifications are transition-based and do not repeat.
- All persistence and gameplay contracts pass.
- No page redesign begins until the data contract is stable.

---

## Phase 2 — Shared header and reusable UI components

### Step 2.1 — Rebuild the desktop header

Tasks:

- Restructure `main_shell.tscn` around:
  - Word-art logo.
  - Page-context block.
  - Centered navigation.
  - Seed-count pill.
  - Compact player/rank/XP block.
  - Settings and Help.
- Remove the extra brand-copy/logo treatment.
- Prevent the category/context block from colliding with navigation at 1600x900.
- Define desktop, tablet, and phone breakpoints from available width rather than OS type.
- Allow the context block to change content by page.
- Integrate the new seed asset and its supplied density variants.

### Step 2.2 — Add a header-context API

Tasks:

- Give child pages a clean way to publish:
  - Context title.
  - Context subtitle.
  - Level or region.
  - Optional progress.
  - Optional contextual action.
- Connect Levels' visible-region changes to the header.
- Connect Play's category, level, and mastery state to the header.
- Connect Field Kit's expedition and ready-note count to the header.
- Avoid having child pages reach directly into header node paths.

### Step 2.3 — Create shared Garden Boost components

Tasks:

- Create a reusable boost-slot card supporting:
  - Assigned state.
  - Empty `+` state.
  - Disabled or unavailable state.
  - Quantity.
  - Free Hint state.
  - Focus, hover, pressed, and keyboard/controller states.
- Create a reusable six-slot loadout strip.
- Use the same component on Play and Field Kit to prevent visual drift.

### Step 2.4 — Scope sidebar visibility

Tasks:

- Hide the sidebar for Play, Levels, and Field Kit.
- Preserve current sidebar behavior on out-of-scope pages.
- Remove Field Notes and Garden Boost dependencies from the scoped pages.
- Do not delete `context_sidebar.gd` until all remaining destinations are verified.

Primary files:

- `scenes/main_shell.tscn`
- `scripts/main_shell.gd`
- `scripts/context_sidebar.gd`
- New reusable boost-slot scene and script.

### Phase Gate 2

Pass only when:

- Header remains balanced at all target desktop widths.
- Only the WordSprout word-art logo is present.
- Navigation and header actions remain usable at 1366x768.
- Scoped pages receive the full content width.
- Out-of-scope pages have not regressed.
- Header keyboard focus order and tooltips are correct.
- Shared boost-slot components render identically in isolation.
- The new seed artwork renders sharply at 1x, 2x, and 3x display densities.
- The seed pill remains balanced with navigation and player controls.
- Updating the seed count does not resize or shift the header.

---

## Phase 3 — Field Kit desktop redesign

### Step 3.1 — Establish the new page structure

Tasks:

- Replace the current single vertical Note list with:
  - Page summary.
  - Board Loadout strip.
  - Garden Boost catalog.
  - Field Notes panel.
  - Expedition Log summary.
- Use a two-column desktop arrangement.
- Stack sections for tablets and phones.
- Retain current glass surfaces, border colors, and typography system.

### Step 3.2 — Implement loadout assignment

Tasks:

- Selecting a loadout slot opens the boost catalog in assignment mode.
- Selecting a catalog card assigns or replaces that slot.
- Assigned boosts cannot appear twice.
- Provide explicit Remove and Replace actions.
- Provide keyboard/controller equivalents.
- Add optional drag-and-drop reordering on desktop only.
- Make tap/click assignment the universal interaction.
- Save each successful change immediately.
- Update the Play page's loadout without restarting the game.

### Step 3.3 — Build the Garden Boost catalog

Tasks:

- Show all six current boost definitions.
- Display:
  - Icon.
  - Player-facing short name.
  - Description.
  - Charge quantity.
  - Purchase cost.
  - Assigned state.
- Reuse existing purchase logic.
- Prevent insufficient-funds purchases.
- Update Seeds in the shared header immediately.
- Rename visible “Tactical Toolkit” and “tactical power-up” language to “Garden Boosts” where player-facing.

### Step 3.4 — Redesign Field Notes

Tasks:

- Divide notes into:
  - Active.
  - Ready to Collect.
  - Completed or claimed.
- Keep progress and reward visible.
- Give ready notes stronger emphasis without blocking other content.
- Retain claim behavior and expedition rotation.
- Refresh the header and unread state after a claim.

### Step 3.5 — Add the Expedition Log

Use existing data only for the first implementation:

- Completed levels.
- Categories explored.
- Bonus words discovered.
- Reverse words found.
- Diagonal discovery.
- Boosts used.
- Current expedition number.

Do not add a new word-definition database in this phase.

Primary files:

- `scenes/field_kit_view.tscn`
- `scripts/field_kit_view.gd`
- `scripts/powerups.gd`

### Phase Gate 3

Pass only when:

- A player can assign, replace, remove, and reorder boosts.
- The loadout survives an application restart.
- Duplicate assignments are impossible.
- Purchasing still updates inventory and Seeds correctly.
- Field Notes can be completed and claimed.
- The page fits at 1600x900 without disproportionate empty space or a mandatory outer scrollbar.
- Tablet and mobile layouts remain fully operable.

---

## Phase 4 — Play page redesign

### Step 4.1 — Replace the current page hierarchy

Tasks:

- Remove the tall summary-card stack from the content area.
- Publish category, level, region, and mastery to the shared header.
- Build the two-panel desktop composition.
- Keep the board panel free of vines and decorative foliage.
- Retain the garden background outside the primary panels.
- Eliminate the visible Play scrollbar.
- Preserve hidden overflow scrolling only for genuinely small viewports.

### Step 4.2 — Add the integrated status strip

Tasks:

- Add one quiet strip above the grid.
- Do not show selected letters.
- Supported states:
  - `Swipe across adjacent tiles`.
  - `Target word found`.
  - `Bonus discovery · +N Seeds`.
  - `Not a recognized word`.
  - `Already found`.
  - Active boost state.
- Add Reset Selection at the right.
- Add a public board method that safely cancels an in-progress selection and restores tile transforms.
- Do not make Reset Selection restart or regenerate the board.
- Use direct state changes without another selection animation.
- Return to idle text after transient result feedback.
- Keep persistent boost status visible while an effect remains active.

### Step 4.3 — Preserve existing tile interaction work

Tasks:

- Retain:
  - Found-word animation.
  - Bonus-word animation.
  - Diagonal group rotation.
  - Rotation back to normal after selection.
  - Overlap handling.
  - Path halo and found paths.
- Remove or disable the separate selection-letter readout in `PuzzleBoardView`.
- Verify Reset Selection cancels pending tweens cleanly.

### Step 4.4 — Implement the Garden Boost board row

Tasks:

- Render six reusable loadout slots below the board.
- Default fresh-player state:
  - Hint card.
  - Five empty `+` cards.
- Assigned boosts call the existing `activate_powerup` behavior.
- Hint retains its existing free behavior.
- Empty cards open Field Kit and focus the corresponding loadout slot.
- Show charge count and unavailable state.
- Refresh after use, purchase, assignment, or removal.
- Feed active boost state into the integrated status strip.

### Step 4.5 — Redesign the word panel

Tasks:

- Include found count and progress in the panel header.
- Keep target words at one column until count or available width requires two.
- Never force a second column when it makes the panel disproportionate.
- Preserve:
  - Large text.
  - Compact card height.
  - Thin lowered strike.
  - Completion leaf.
  - Found and bonus color treatments.
- Present bonus discoveries in a compact responsive footer or list.
- Ensure a long bonus list can grow or scroll internally without shrinking the board.
- Preserve acceptance of dictionary-valid bonus words not included in the original candidate list.

Primary files:

- `scenes/puzzle.tscn`
- `scripts/puzzle_view.gd`
- `scripts/puzzle_board_view.gd`
- `scenes/puzzle_board_view.tscn`

### Phase Gate 4

Pass only when:

- Play matches the approved two-panel hierarchy.
- No vines appear behind the grid.
- No redundant status pills or selection-letter display remain.
- The status strip handles all defined states.
- Garden Boost assignments and consumption work end to end.
- Bonus words remain selectable and reward correctly.
- Diagonal and overlapping found-word animations remain correct.
- A large puzzle remains usable at 1600x900 and expands appropriately at 1920x1080.
- No visible Play scrollbar appears on standard desktop resolutions.
- Existing gameplay, generator, and puzzle-theme contracts pass.

---

## Phase 5 — Levels page integration

### Step 5.1 — Publish map context to the header

Tasks:

- Add signals for visible-region and context changes.
- Publish:
  - Region title.
  - Region tagline.
  - Highest unlocked level.
  - Selected level.
  - Frontier action.
- Update the header as the player pans between panorama regions.
- Keep updates throttled enough to avoid layout churn.

### Step 5.2 — Remove redundant map chrome

Tasks:

- Remove `TopShade` and `TitleBlock` after header integration works.
- Move or replace `FrontierButton` with the header contextual action.
- Retain the bottom selected-level detail card.
- Keep the travel hint subtle and responsive.
- Give the panorama the full scoped-page width and height.

### Step 5.3 — Protect journey behavior

Tasks:

- Preserve:
  - Level selection.
  - Frontier travel.
  - Camera clamping.
  - Wheel and drag navigation.
  - Region streaming.
  - Parallax.
  - Atmosphere.
  - Reduced-motion behavior.
  - Existing 130-level and looping-path contracts.
- Ensure the wider viewport does not expose unloaded or unpainted areas.
- Recalculate cover zoom and camera bounds after the sidebar disappears.

Primary files:

- `scenes/levels_view.tscn`
- `scripts/levels_view.gd`
- `scripts/main_shell.gd`

### Phase Gate 5

Pass only when:

- Levels uses the full content area.
- No sidebar or visible scrollbar remains.
- Region information follows the active panorama region in the header.
- Find Frontier remains easy to reach.
- Level nodes, selection, and Play Level work correctly.
- No panorama seam, camera-bound, or asset-streaming regression appears.
- Journey animation and gameplay contracts pass.

---

## Phase 6 — Field Note popover and cross-page integration

### Step 6.1 — Build the anchored popover

Tasks:

- Anchor the popover to the Field Kit navigation button.
- Display:
  - Note-ready icon.
  - “New Field Note available.”
  - Note title.
  - Reward.
  - View Note action.
- Keep it nonmodal.
- Do not interrupt word-selection input.
- Respect reduced-motion settings.
- Dismiss automatically after a reasonable interval.
- Retain the unread badge until Field Kit is opened.

### Step 6.2 — Handle navigation and synchronization

Tasks:

- View Note navigates to Field Kit and focuses the ready note.
- Empty Garden Boost cards navigate to Field Kit and focus the selected loadout slot.
- Returning to Play immediately reflects loadout changes.
- Header Seeds and XP refresh after claims, purchases, and puzzle rewards.
- Avoid relying solely on the current 0.3-second polling timer where an explicit signal is available.

### Phase Gate 6

Pass only when:

- Completing a note produces one popover.
- Repeated refreshes do not reproduce the notification.
- The unread marker survives a restart.
- View Note opens the correct Field Kit state.
- Loadout and currency changes synchronize across pages without reloads.
- Popovers never block board input or important navigation.

---

## Phase 7 — Responsive, accessibility, and visual QA

### Step 7.1 — Resolution matrix

Verify at minimum:

- 1920x1080.
- 1600x900.
- 1366x768.
- 1280x720.
- 1024x768.
- Large tablet portrait.
- Representative phone portrait.

Check:

- Header balance.
- Category/context width.
- Navigation collisions.
- Seed asset sharpness and density selection.
- Board size.
- Word-list columns.
- Garden Boost slot wrapping.
- Field Kit panel stacking.
- Popover placement.
- Levels camera coverage.
- Scrollbar visibility.

### Step 7.2 — Accessibility

Tasks:

- Verify keyboard and controller focus order.
- Add accessible names and tooltips to icon-only controls.
- Ensure empty `+` slots explain their purpose.
- Verify large-text and reading-friendly modes.
- Verify high-contrast and color-blind-safe modes.
- Verify reduced-motion mode.
- Ensure the status strip does not rely only on color.

### Step 7.3 — Regression and render tests

Tasks:

- Extend `tests/gameplay_contract.gd`.
- Extend `tests/puzzle_theme_contract.gd`.
- Add a Field Kit/loadout UI contract.
- Add a header-context contract.
- Add render captures for Play, Levels, and Field Kit.
- Run startup parsing and runtime smoke tests.
- Review Godot warnings and orphaned nodes/resources.

### Phase Gate 7 — Release gate

Pass only when:

- All automated contracts pass.
- All target resolutions have approved screenshots.
- No visible scrollbar appears on Play or Levels at desktop sizes.
- There are no overlapping header controls.
- No bonus-word, diagonal-animation, or found-word regression exists.
- Save migration works with an older save fixture.
- Loadout, purchases, Field Notes, popovers, and navigation work through a complete manual scenario.
- The final diff contains no unrelated rewrites or generated debug artifacts.

---

## Luna kickoff instructions

Implement the approved WordSprout Play, Levels, and Field Kit redesign using this phased plan. Work sequentially and treat every phase gate as mandatory. Do not cross a failed gate; repair it first and report the evidence. Preserve all existing dirty-worktree changes, especially bonus-word selection, diagonal tile animation, responsive word lists, sidebar sizing, and startup-window work. Use the existing Godot glass colors, transparency, and border colors. Begin with Phase 0 baseline inspection and then proceed through the phases.
