# Resolution and late-campaign spacing

Implemented automatic 1x/2x/3x landscape selection based on the map's actual rendered pixel scale. Existing six 3x landscapes are 4128x2304; new 2x versions are 2752x1536, downsampled from those masters (not enlarged from 1x). Standard paintings remain 1376x768. Texture swaps on resize preserve the world layout and proportional export-border cropping.

Verified at a 3840x2160 window: world viewport 3840x1958, zoom 2.549479, Beyond selected its 3x painting. Resolution/gameplay contracts pass.

Remaining art work: five authored transition paintings are only 1536x1024 and have no higher-detail masters. The fallback selector does not pretend enlarged copies restore detail. These need high-resolution regeneration that preserves composition and path alignment. Existing 3x landscapes' pixel dimensions also do not guarantee their source detail; visual QA is still necessary.

Late-campaign crowding: levels 51–70 share one Path2D panel; levels 71–100 share two. Earlier ten-level regions generally have two panels. Adding three visual lands and enough intervening journey panels will provide room, but the distinction between visual chapters and new progression regions must be decided. Progression regions currently own difficulty bias, entry/completion rewards, and persisted reward-claim IDs; changing those is not merely an art change.

Follow-up: three scenery chapters are now wired into the live fifteen-panel journey, without campaign reward/range changes. See `levels-night-handoff.md` for current status and remaining painted-seam QA.
