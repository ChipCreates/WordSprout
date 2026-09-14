class_name JourneyArtResolution
extends RefCounted

static func select_path(base_path: String, pixel_scale: float) -> String:
	var explicit_tier := base_path.get_basename().ends_with("-1x")
	var stem := base_path.get_basename().trim_suffix("-1x") if explicit_tier else base_path.get_basename()
	var desired := clampi(int(ceil(pixel_scale)), 1, 3)
	for tier in range(desired, 4):
		var candidate := base_path if tier == 1 else stem + "-%dx." % tier + base_path.get_extension()
		if ResourceLoader.exists(candidate):
			return candidate
	for tier in range(desired - 1, 0, -1):
		var candidate := base_path if tier == 1 else stem + "-%dx." % tier + base_path.get_extension()
		if ResourceLoader.exists(candidate):
			return candidate
	return base_path
