class_name PlantsCatalog
extends RefCounted

## Ported from the original WordSprout's src/plantsCatalog.ts. Static plant
## data (20 species across 7 rarity tiers) plus lifecycle image-path
## resolution. `tier` values: Common, Rare, Epic, Mythic, Legendary,
## Ascended, Cosmic.

const PLANTS: Array[Dictionary] = [
	{ "id": "moss-sprout", "name": "Deep Moss Sprout", "species": "Bryophyta Lumina", "tier": "Common", "icon": "🌱", "bloom_image": "moss-sprout.png", "seed_cost": 100, "description": "Soft glowing moss that drinks in the mist beneath the glass." },
	{ "id": "emerald-fern", "name": "Emerald Fern", "species": "Polypodiopsida Emeraldus", "tier": "Common", "icon": "🌿", "bloom_image": "emerald-fern.png", "seed_cost": 250, "description": "Bright green fronds glowing inside an old brass frame." },
	{ "id": "succulent-rosette", "name": "Succulent Rosette", "species": "Echeveria Elegans", "tier": "Rare", "icon": "🌸", "bloom_image": "succulent-rosette.png", "seed_cost": 400, "description": "A compact, fleshy rosette that thrives in arid greenhouse conditions." },
	{ "id": "midnight-lotus", "name": "Midnight Lotus", "species": "Nelumbo Nocturna", "tier": "Rare", "icon": "🪷", "bloom_image": "midnight-lotus.png", "seed_cost": 600, "description": "Opens beneath the moon and floats in a quiet pool." },
	{ "id": "golden-sunflower", "name": "Golden Sunflower", "species": "Helianthus Solis", "tier": "Epic", "icon": "🌻", "bloom_image": "golden-sunflower.png", "seed_cost": 850, "description": "Catches the sun and fills the room with warm golden light." },
	{ "id": "bonsai-bloom", "name": "Bonsai Bloom", "species": "Pinus Ancientis", "tier": "Epic", "icon": "🪴", "bloom_image": "bonsai-bloom.png", "seed_cost": 1200, "description": "Miniature ancient tree sculpted over decades of bioluminescent cultivation." },
	{ "id": "crystal-succulent", "name": "Prismatic Echeveria", "species": "Succulenta Refracta", "tier": "Epic", "icon": "💎", "bloom_image": "crystal-succulent.png", "seed_cost": 1600, "description": "Its leaf tips catch the light like tiny crystals." },
	{ "id": "solar-vine", "name": "Solaris Vine", "species": "Hedera Aureus", "tier": "Epic", "icon": "🌿", "bloom_image": "solar-vine.png", "seed_cost": 2000, "description": "Climbs vertical trellises, illuminating structural conservatory arches." },
	{ "id": "starlight-dahlia", "name": "Starlight Dahlia", "species": "Dahlia Stellaris", "tier": "Mythic", "icon": "✨", "bloom_image": "starlight-dahlia.png", "seed_cost": 2500, "description": "Radiant silver-white petals glowing with concentrated starlight brilliance." },
	{ "id": "monstera-deliciosa", "name": "Monstera Deliciosa", "species": "Monstera Deliciosa", "tier": "Mythic", "icon": "🌌", "bloom_image": "monstera-deliciosa.png", "seed_cost": 3000, "description": "A classic large-leafed beauty with iconic fenestrations, bringing jungle vibes indoors." },
	{ "id": "frost-rose", "name": "Celestial Frost Rose", "species": "Rosa Cryonis", "tier": "Mythic", "icon": "❄️", "bloom_image": "starlight-dahlia.png", "seed_cost": 3600, "description": "Crystalline icy blue petals shimmering with sub-zero bioluminescent aura." },
	{ "id": "lunar-bamboo", "name": "Luminescent Bamboo", "species": "Bambusa Nocturna", "tier": "Mythic", "icon": "🎋", "bloom_image": "emerald-fern.png", "seed_cost": 4200, "description": "Tall green bamboo with lantern-bright joints." },
	{ "id": "amber-flytrap", "name": "Amber Glow Flytrap", "species": "Dionaea Aureus", "tier": "Legendary", "icon": "🪴", "bloom_image": "golden-sunflower.png", "seed_cost": 5000, "description": "Golden pitcher leaves that curl toward every little spark." },
	{ "id": "calathea-orbifolia", "name": "Calathea Orbifolia", "species": "Calathea Orbifolia", "tier": "Legendary", "icon": "🌷", "bloom_image": "calathea-orbifolia.png", "seed_cost": 6000, "description": "A broad-leafed plant with beautiful silver striping that thrives in the humid greenhouse air." },
	{ "id": "ether-cherry", "name": "Ether Blossom Cherry", "species": "Prunus Aetheris", "tier": "Legendary", "icon": "🌸", "bloom_image": "bonsai-bloom.png", "seed_cost": 7200, "description": "A cherry branch dusted with drifting pink light." },
	{ "id": "prism-cactus", "name": "Prismatic Cactus", "species": "Cactaceae Refracta", "tier": "Legendary", "icon": "🌵", "bloom_image": "crystal-succulent.png", "seed_cost": 8500, "description": "A crystal cactus that scatters rainbows across the shelves." },
	{ "id": "shadow-thistle", "name": "Shadow Moon Thistle", "species": "Cirsium Umbra", "tier": "Ascended", "icon": "🔮", "bloom_image": "nebula-pitcher.png", "seed_cost": 10000, "description": "A violet thistle that shines brightest after dark." },
	{ "id": "pothos-trailing", "name": "Trailing Pothos", "species": "Epipremnum Aureum", "tier": "Ascended", "icon": "🌺", "bloom_image": "pothos-trailing.png", "seed_cost": 12500, "description": "A resilient vine that cascades beautifully over shelves and hanging baskets." },
	{ "id": "aurora-clover", "name": "Four-Leaf Aurora Clover", "species": "Trifolium Borealis", "tier": "Ascended", "icon": "🍀", "bloom_image": "solar-vine.png", "seed_cost": 15000, "description": "Ultra-rare four-leaf emerald clover glowing with celestial aurora ribbons." },
	{ "id": "ficus-lyrata", "name": "Fiddle Leaf Fig", "species": "Ficus Lyrata", "tier": "Cosmic", "icon": "🌳", "bloom_image": "ficus-lyrata.png", "seed_cost": 20000, "description": "An elegant, tall indoor tree with violin-shaped leaves that command the room." },
]

static func get_plant_by_id(plant_id: String) -> Variant:
	for plant in PLANTS:
		if plant["id"] == plant_id:
			return plant
	return null

const LIFECYCLE_DIR := "res://assets/plants/lifecycle/"

## stage: "vessel" | "sprout" | "young" | "bloom" | "sick" | "critical".
## resolution: "1x" | "2x" | "3x".
static func get_lifecycle_image(plant_id: String, stage: String, resolution: String = "1x") -> String:
	var suffix := "" if resolution == "1x" else "-%s" % resolution
	return "%s%s-%s%s.webp" % [LIFECYCLE_DIR, plant_id, stage, suffix]

## growth: 0-100. >=100 bloom, >=50 young, >=25 sprout, else vessel.
static func get_stage_image(growth: float, plant_id: String, resolution: String = "1x") -> String:
	var stage := "bloom" if growth >= 100 else ("young" if growth >= 50 else ("sprout" if growth >= 25 else "vessel"))
	return get_lifecycle_image(plant_id, stage, resolution)

static func get_stage_name(growth: float) -> String:
	if growth >= 100:
		return "Fully Bloomed 🌸"
	if growth >= 50:
		return "Young Plant 🌿"
	if growth >= 25:
		return "Sprout 🌱"
	return "Seed Vessel 🟤"
