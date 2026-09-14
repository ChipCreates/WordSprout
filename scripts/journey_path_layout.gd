class_name JourneyPathLayout
extends RefCounted

## Shared by the runtime journey and the Godot authoring preview.
static func sample_levels(paths: Array) -> Dictionary:
	var positions := {}
	for region_index in range(Regions.REGIONS.size()):
		var region: Dictionary = Regions.REGIONS[region_index]
		var expanded := paths.size() == 15
		var indices: Array
		if region_index < 4:
			indices = [region_index * 2, region_index * 2 + 1]
		elif region_index == 4:
			indices = [8, 9, 10] if expanded else [8]
		else:
			indices = [11, 12, 13, 14] if expanded else [9, 10]
		var total_length := 0.0
		for index in indices:
			total_length += (paths[index] as Path2D).curve.get_baked_length()
		var count := int(region["end"]) - int(region["start"]) + 1
		for local_index in range(count):
			var distance := total_length * (float(local_index) + 0.5) / float(count)
			for index in indices:
				var path := paths[index] as Path2D
				var length := path.curve.get_baked_length()
				if distance <= length:
					positions[int(region["start"]) + local_index] = path.position + path.curve.sample_baked(distance, true)
					break
				distance -= length
	return positions
