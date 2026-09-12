class_name WordSelection
extends RefCounted

## Ported from the original WordSprout's src/gameMechanics.ts
## (classifyWordSelection). Given a dragged selection and its reverse,
## decides whether it's a target word, a bonus word, already found, or
## nothing at all -- the dragged direction always takes priority over its
## reverse, since two different real words can share the same cells in
## opposite directions (LOOP / POOL).

const MIN_BONUS_WORD_LENGTH := 3

## found_words: Dictionary keyed by uppercase word, already-found words.
## valid_bonus_candidates: Dictionary keyed by uppercase word (a Set).
static func classify(
	candidate: String,
	reversed_candidate: String,
	target_words: Array,
	found_words: Dictionary,
	valid_bonus_candidates: Dictionary,
) -> Dictionary:
	var word := candidate.to_upper()
	var reversed := reversed_candidate.to_upper()

	if target_words.has(word):
		return { "kind": ("already-found" if found_words.has(word) else "target-found"), "word": word }
	if valid_bonus_candidates.has(word) and word.length() >= MIN_BONUS_WORD_LENGTH:
		return { "kind": ("already-found" if found_words.has(word) else "bonus-found"), "word": word }
	if target_words.has(reversed):
		return { "kind": ("already-found" if found_words.has(reversed) else "target-found"), "word": reversed }
	if reversed != word and valid_bonus_candidates.has(reversed) and reversed.length() >= MIN_BONUS_WORD_LENGTH:
		return { "kind": ("already-found" if found_words.has(reversed) else "bonus-found"), "word": reversed }
	return { "kind": "invalid", "word": word }
