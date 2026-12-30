class_name CategoryLoader
extends RefCounted

## Ported from the original WordSprout's src/backend.ts -- web code path only
## (there's no Tauri IPC branch to preserve in Godot) -- plus the plain,
## no-bias half of src/regionTuning.ts's pickCategoryForLevel (the region
## category-bias weighting itself is Phase 2 scope; the mechanism is built
## here so Phase 2 only needs to supply real bias data, not touch this file).

const CATEGORIES_DIR := "res://data/categories/"
const DICTIONARY_PATH := "res://data/dictionary.json"

static var _categories: Array = []
static var _dictionary: Dictionary = {}

static func _ensure_categories_loaded() -> void:
	if not _categories.is_empty():
		return
	var dir := DirAccess.open(CATEGORIES_DIR)
	if dir == null:
		return
	var filenames: Array = []
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			filenames.append(file_name)
		file_name = dir.get_next()
	dir.list_dir_end()
	# Sorted by filename, matching the original's import.meta.glob (sorted by
	# path) so the same level number lands on the same category as the
	# original -- matters for any future save-data category history, and for
	# keeping content additions a pure "drop in a new file" operation.
	filenames.sort()
	for fname in filenames:
		var file := FileAccess.open(CATEGORIES_DIR + fname, FileAccess.READ)
		var data: Variant = JSON.parse_string(file.get_as_text())
		if data != null:
			_categories.append(data)

static func get_all_categories() -> Array:
	_ensure_categories_loaded()
	return _categories

static func get_categories_by_tier(tier: String) -> Array:
	_ensure_categories_loaded()
	return _categories.filter(func(c): return c["tier"] == tier)

static func get_category_by_name(category_name: String) -> Variant:
	_ensure_categories_loaded()
	for c in _categories:
		if c["name"] == category_name:
			return c
	return null

## Builds a weighted round-robin sequence: every entry in `pool` appears at
## least once; entries whose name is in `favored_names` appear `weight`
## times instead of once. Cycling an index through this sequence (rather
## than through `pool` itself) makes favored categories come up more often
## while guaranteeing every category eventually gets a turn.
static func build_biased_category_sequence(pool: Array, favored_names: Array, weight: float) -> Array:
	var favored := {}
	for n in favored_names:
		favored[n] = true
	var effective_weight: int = max(1, int(floor(weight)))
	var sequence := []
	for item in pool:
		var times: int = effective_weight if favored.has(item["name"]) else 1
		for i in range(times):
			sequence.append(item)
	return sequence

## Picks a category for `level` from `pool`. With no bias (or an empty
## favorites list) this is pool[(level - 1) % pool.size()] -- the plain
## level-indexed cycle every caller gets until Phase 2 wires up real region
## bias data. `bias`, when given: {"favored_categories": Array[String],
## "weight": float}.
static func pick_category_for_level(pool: Array, level: int, bias: Dictionary = {}) -> Variant:
	if pool.is_empty():
		return null
	var favored_categories: Array = bias.get("favored_categories", [])
	if bias.is_empty() or favored_categories.is_empty():
		return pool[(level - 1) % pool.size()]
	var sequence := build_biased_category_sequence(pool, favored_categories, bias.get("weight", 1.0))
	return sequence[(level - 1) % sequence.size()]

static func _fisher_yates_shuffle(arr: Array, rng: RandomNumberGenerator) -> Array:
	var a: Array = arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
	return a

## Ported from getPuzzleWords's web path. `request` fields:
##   category_name (optional exact pick, wins over tier/level cycling)
##   tier (String, required unless category_name given)
##   level (int)
##   count (int) -- words returned, after length filtering/shuffling
##   max_length (int) -- words longer than this are excluded entirely
##   exclude_words (Array[String], optional) -- preferred to skip if enough remain
##   bias (Dictionary, optional) -- see pick_category_for_level
##   rng (RandomNumberGenerator, optional)
## Returns {"category": String, "words": Array[String]}.
static func get_puzzle_words(request: Dictionary) -> Dictionary:
	_ensure_categories_loaded()
	var category: Variant = null
	var category_name: String = request.get("category_name", "")
	if category_name != "":
		category = get_category_by_name(category_name)
	else:
		var pool: Array = get_categories_by_tier(request["tier"])
		category = pick_category_for_level(pool, request["level"], request.get("bias", {}))
	if category == null:
		return { "category": "", "words": [] }

	var exclude := {}
	for w in request.get("exclude_words", []):
		exclude[w] = true
	var min_length := int(request.get("min_length", 1))
	var max_length: int = request["max_length"]
	var count: int = request["count"]
	var min_required := int(request.get("minimum_count", 1))
	var candidates: Array = category["words"].filter(func(w): return w.length() >= min_length and w.length() <= max_length)
	var fresh: Array = candidates.filter(func(w): return not exclude.has(w))
	if candidates.size() < count or fresh.size() < min_required:
		var fallback_length: int = maxi(max_length, int(request.get("max_length_fallback", max_length)))
		candidates = category["words"].filter(func(w): return w.length() <= fallback_length)
		fresh = candidates.filter(func(w): return not exclude.has(w))
	var rng: RandomNumberGenerator = request.get("rng", null)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var shuffled := _balanced_length_shuffle(fresh, rng)
	if shuffled.size() < count:
		# Exhaust unseen words first; a small category may need repeats to
		# fill the board, but should never discard all available fresh words.
		shuffled.append_array(_balanced_length_shuffle(candidates.filter(func(w): return exclude.has(w)), rng))
	return { "category": category["name"], "words": shuffled.slice(0, count) }

## Shuffles within each word-length bucket and deals longest-to-shortest
## round-robin so a large pool of 3-letter words cannot drown out 4- and
## 5-letter words on larger grids.
static func _balanced_length_shuffle(words: Array, rng: RandomNumberGenerator) -> Array:
	if words.size() <= 1:
		return words.duplicate()
	var buckets := {}
	for word in words:
		var length: int = String(word).length()
		if not buckets.has(length):
			buckets[length] = []
		buckets[length].append(word)
	var lengths: Array = buckets.keys()
	lengths.sort_custom(func(a, b): return a > b)
	for length in lengths:
		buckets[length] = _fisher_yates_shuffle(buckets[length], rng)
	var result: Array = []
	var added := true
	var round_index := 0
	while added:
		added = false
		for length in lengths:
			var bucket: Array = buckets[length]
			if round_index < bucket.size():
				result.append(bucket[round_index])
				added = true
		round_index += 1
	return result

static func _ensure_dictionary_loaded() -> void:
	if not _dictionary.is_empty():
		return
	var file := FileAccess.open(DICTIONARY_PATH, FileAccess.READ)
	if file == null:
		return
	var words: Variant = JSON.parse_string(file.get_as_text())
	if words is Array:
		for w in words:
			_dictionary[w] = true

## True if `word` is a real English word. Bonus-word discovery in the
## original is live dictionary lookup on whatever the player actually drags
## out (any real word, not just the generator's pre-placed bonus
## candidates) -- see gameMechanics.ts's classifyWordSelection call site in
## the game hook.
static func validate_word(word: String) -> bool:
	_ensure_dictionary_loaded()
	return _dictionary.has(word.to_upper())
