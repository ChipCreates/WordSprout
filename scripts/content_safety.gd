class_name ContentSafety
extends RefCounted

## Ported from the original WordSprout's src/contentSafety.ts. A single,
## centralized deny/review list for accidental inappropriate strings in a
## generated board's incidental letter runs (filler that was never intended
## as a word, but happens to spell one out).
##
## Deliberately narrow and deliberately EXACT-MATCH ONLY: substring
## containment would flag ordinary words that merely contain a denied term
## (DRAPERY contains RAPE, PEACOCK contains COCK) -- the classic
## profanity-filter false positive. This only flags a window whose full
## text (or its reverse) exactly equals a denied term.

const DENY_LIST: Array[String] = [
	"FUCK", "SHIT", "CUNT", "NIGGER", "NIGGA", "FAGGOT", "RETARD",
	"WHORE", "SLUT", "RAPE", "COCK", "DICK", "PUSSY", "BITCH", "TWAT",
	"ASSHOLE",
]

const REPLACEMENT_LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

# [dc, dr] as Vector2i(dc, dr) -- same axis/direction convention as
# PuzzleGenerator. Only 4 axes are needed since each is scanned both
# forwards and reversed.
const BOARD_SCAN_AXES: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1),
]

static var _deny_set: Dictionary = {}
static var _deny_lengths: Array = []

static func _ensure_deny_index() -> void:
	if _deny_set.is_empty():
		for word in DENY_LIST:
			var upper := word.to_upper()
			_deny_set[upper] = true
			if not _deny_lengths.has(upper.length()):
				_deny_lengths.append(upper.length())

## True only if `word` (as a whole) is itself a deny-listed term.
static func is_denied_word(word: String) -> bool:
	_ensure_deny_index()
	return _deny_set.has(word.to_upper())

## Scans a plain word list (a category's words, or a bonus-word pool) for
## deny-listed entries.
static func find_denied_words(words: Array) -> Array:
	return words.filter(func(w): return is_denied_word(w))

## Every cell any placed word (target or bonus) occupies, as "row,col" keys,
## per word -- used to tell "this window is just a real placed word" apart
## from "this window is accidental filler."
static func _word_cell_sets(placements: Dictionary) -> Array:
	var sets := []
	for word in placements:
		var p: Dictionary = placements[word]
		var cells := {}
		for i in range(word.length()):
			cells["%d,%d" % [p["row"] + i * p["dr"], p["col"] + i * p["dc"]]] = true
		sets.append(cells)
	return sets

static func _is_within_one_placed_word(cell_keys: Array, word_cell_sets: Array) -> bool:
	for cell_set in word_cell_sets:
		var all_in := true
		for key in cell_keys:
			if not cell_set.has(key):
				all_in = false
				break
		if all_in:
			return true
	return false

## Scans a generated board for exact-length, exact-match denied-word windows
## (one length per denied-word length, forwards and reversed) along all 8
## directions, skipping any window that sits entirely inside a single placed
## word's own cells. Returns an Array of {"text": String, "cells": Array[Vector2i]}.
static func _scan_denied_windows(grid: Array, placements: Dictionary) -> Array:
	_ensure_deny_index()
	var size: int = grid.size()
	if size == 0:
		return []

	var word_cell_sets := _word_cell_sets(placements)
	var windows := []

	for length in _deny_lengths:
		for row in range(size):
			for col in range(size):
				for axis in BOARD_SCAN_AXES:
					var letters := ""
					var cell_keys := []
					var cells := []
					var r := row
					var c := col
					var in_bounds := true
					for i in range(length):
						if r < 0 or r >= size or c < 0 or c >= size:
							in_bounds = false
							break
						letters += grid[r][c]
						cell_keys.append("%d,%d" % [r, c])
						cells.append(Vector2i(c, r))
						r += axis.y
						c += axis.x
					if not in_bounds or _is_within_one_placed_word(cell_keys, word_cell_sets):
						continue

					if is_denied_word(letters):
						windows.append({ "text": letters, "cells": cells })
					var reversed_letters := ""
					for i in range(letters.length() - 1, -1, -1):
						reversed_letters += letters[i]
					if is_denied_word(reversed_letters):
						var reversed_cells: Array = cells.duplicate()
						reversed_cells.reverse()
						windows.append({ "text": reversed_letters, "cells": reversed_cells })
	return windows

## Reporting-only: deduped list of accidental deny-listed strings found on
## the board. See sanitize_accidental_denied_strings to fix a board.
static func find_accidental_denied_strings(grid: Array, placements: Dictionary) -> Array:
	var seen := {}
	for window in _scan_denied_windows(grid, placements):
		seen[window["text"]] = true
	return seen.keys()

## Deterministically breaks every accidental denied-string window by
## mutating one non-word cell inside it, in place. `is_word_cell` marks
## cells belonging to an actual placed word, which this never touches --
## if a flagged window has no free filler cell (two placed words
## coincidentally aligned), it's left alone rather than corrupting a
## legitimate word.
static func sanitize_accidental_denied_strings(grid: Array, placements: Dictionary, is_word_cell: Callable, rng: RandomNumberGenerator) -> void:
	for guard in range(200):
		var windows := _scan_denied_windows(grid, placements)
		if windows.is_empty():
			return
		for window in windows:
			var mutable_cell = null
			for cell in window["cells"]:
				if not is_word_cell.call(cell.y, cell.x):
					mutable_cell = cell
					break
			if mutable_cell == null:
				continue
			var original: String = grid[mutable_cell.y][mutable_cell.x]
			var replacement := original
			while replacement == original:
				replacement = REPLACEMENT_LETTERS[rng.randi_range(0, REPLACEMENT_LETTERS.length() - 1)]
			grid[mutable_cell.y][mutable_cell.x] = replacement
