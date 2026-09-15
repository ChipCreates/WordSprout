class_name PresentationQueue
extends RefCounted

## Ported from the original WordSprout's src/presentationQueue.ts. Pure
## ordering/arbitration policy for competing "I want the full screen"
## moments one level completion can produce (rank promotion, region
## transition/milestone, achievement unlock). Does not own any queue state
## itself -- a screen controller owns the actual queues and calls
## build_presentation_queue() to get one combined, correctly-ordered view.
##
## Event dicts:
##   {"kind": "rank-promotion", "promotion": {...BotanistPromotion}}
##   {"kind": "region-transition", "region_id", "transition" ("entry"|"completion"), "reward_seeds", "level"}
##   {"kind": "milestone", "level"}
##   {"kind": "achievement", "achievement": {...Achievement}}

## Chosen order, low (presented first) to high (presented last):
##   0. rank-promotion      -- already visually combined into the completion
##                             summary; this just orders it relative to what
##                             comes after once that screen closes.
##   1. region-transition / -- grouped at the same step; a level can be both
##      milestone              a milestone and a region boundary at once.
##                             Ties fall back to queue order.
##   2. achievement toast    -- smallest and most frequent, shown last so a
##                             bigger moment is never buried underneath it.
## Rank promotion, region-transition/milestone, and achievement never
## visually combine with each other -- they strictly sequence.
const KIND_ORDER := {
	"level-complete": -1,
	"rank-promotion": 0,
	"region-transition": 1,
	"milestone": 1,
	"achievement": 2,
	"rare-word": 2,
	"xp-award": 3,
	"reward-summary": 3,
}

## Stable identity for a queued milestone/region event, so appends to an
## existing queue don't replay the current event.
static func milestone_queue_event_key(event: Variant) -> Variant:
	if event == null:
		return null
	if event["kind"] == "milestone":
		return "milestone-%d" % event["level"]
	return "region-%s-%s-%d" % [event["region_id"], event["transition"], event["level"]]

## Pure ordering function: given every presentable event one level
## completion produced, in whatever order each system happened to produce
## them, returns them in the canonical presentation order. Nothing is
## dropped or duplicated; same-step ties preserve original order (explicit
## index tie-break, not relying on sort stability).
static func build_presentation_queue(events: Array) -> Array:
	var indexed := []
	for i in range(events.size()):
		indexed.append({ "event": events[i], "index": i })
	indexed.sort_custom(func(a, b):
		var order_a: int = KIND_ORDER[a["event"]["kind"]]
		var order_b: int = KIND_ORDER[b["event"]["kind"]]
		if order_a != order_b:
			return order_a < order_b
		return a["index"] < b["index"]
	)
	var result := []
	for item in indexed:
		result.append(item["event"])
	return result
