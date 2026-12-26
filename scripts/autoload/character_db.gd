extends Node
## PHYSICS ARENA — Playable Stylized Characters, Classes, Color Variants & Accessories

const CLASSES := {
	"titan": {
		"name": "TITAN",
		"ability_name": "Aegis Dome",
		"ability_desc": "Deploys a protective energy barrier that blocks knockback & blasts.",
		"cooldown": 8.0,
		"duration": 2.8,
		"color": Color(1.0, 0.72, 0.18),
	},
	"ninja": {
		"name": "NINJA",
		"ability_name": "Blink Dash",
		"ability_desc": "Fast forward burst dash that shoves enemies aside.",
		"cooldown": 4.2,
		"duration": 0.25,
		"color": Color(0.95, 0.26, 0.42),
	},
	"engineer": {
		"name": "ENGINEER",
		"ability_name": "Shock Bumper",
		"ability_desc": "Drops a glowing defensive bumper that launches rivals away.",
		"cooldown": 7.5,
		"duration": 5.5,
		"color": Color(0.28, 0.86, 0.56),
	},
	"frost": {
		"name": "FROST",
		"ability_name": "Cryo Pulse",
		"ability_desc": "Creates a frosty slowing field that chills nearby opponents.",
		"cooldown": 7.0,
		"duration": 3.2,
		"color": Color(0.32, 0.88, 1.0),
	},
	"phantom": {
		"name": "PHANTOM",
		"ability_name": "Turbo Phase",
		"ability_desc": "Surge of movement speed, higher jump & lighter bounce.",
		"cooldown": 6.5,
		"duration": 2.8,
		"color": Color(0.76, 0.42, 1.0),
	},
}

const CHARACTERS := [
	{
		"id": "nova_titan",
		"name": "BUMPER",
		"class_id": "titan",
		"tagline": "Unmovable golden guardian",
		"body_color": Color(1.0, 0.52, 0.22),
		"head_color": Color(1.0, 0.76, 0.36),
		"trim_color": Color(0.22, 0.28, 0.46),
		"style": "round",
		"default_acc": "crown",
	},
	{
		"id": "kuro_ninja",
		"name": "SHADOW",
		"class_id": "ninja",
		"tagline": "Swift rooftop dasher",
		"body_color": Color(0.18, 0.20, 0.30),
		"head_color": Color(0.24, 0.26, 0.38),
		"trim_color": Color(1.0, 0.28, 0.42),
		"style": "sleek",
		"default_acc": "headband",
	},
	{
		"id": "gizmo_eng",
		"name": "BOLT",
		"class_id": "engineer",
		"tagline": "Gadget-building troublemaker",
		"body_color": Color(0.24, 0.76, 0.52),
		"head_color": Color(0.95, 0.88, 0.72),
		"trim_color": Color(1.0, 0.80, 0.20),
		"style": "boxy",
		"default_acc": "goggles",
	},
	{
		"id": "glacio_frost",
		"name": "CHILLI",
		"class_id": "frost",
		"tagline": "Snowy chaos bringer",
		"body_color": Color(0.22, 0.74, 0.98),
		"head_color": Color(0.76, 0.94, 1.0),
		"trim_color": Color(0.18, 0.38, 0.78),
		"style": "hood",
		"default_acc": "horns",
	},
	{
		"id": "vex_phantom",
		"name": "SPARK",
		"class_id": "phantom",
		"tagline": "Electric speedster",
		"body_color": Color(0.58, 0.26, 0.94),
		"head_color": Color(0.78, 0.48, 1.0),
		"trim_color": Color(0.32, 0.98, 0.92),
		"style": "slim",
		"default_acc": "halo",
	},
	{
		"id": "melon_pop",
		"name": "MELON",
		"class_id": "titan",
		"tagline": "Juicy bouncy champion",
		"body_color": Color(0.96, 0.24, 0.34),
		"head_color": Color(0.28, 0.80, 0.34),
		"trim_color": Color(1.0, 0.90, 0.24),
		"style": "round",
		"default_acc": "stars",
	},
	{
		"id": "atlas_guard",
		"name": "ATLAS",
		"class_id": "titan",
		"tagline": "Heavy iron shieldbearer",
		"body_color": Color(0.32, 0.44, 0.68),
		"head_color": Color(0.68, 0.78, 0.92),
		"trim_color": Color(1.0, 0.76, 0.18),
		"style": "boxy",
		"default_acc": "crown",
	},
	{
		"id": "kage_blade",
		"name": "KAGE",
		"class_id": "ninja",
		"tagline": "Crimson wind sprinter",
		"body_color": Color(0.76, 0.16, 0.26),
		"head_color": Color(0.95, 0.84, 0.72),
		"trim_color": Color(0.16, 0.16, 0.24),
		"style": "sleek",
		"default_acc": "headband",
	},
	{
		"id": "cog_maker",
		"name": "COG",
		"class_id": "engineer",
		"tagline": "Master bumper architect",
		"body_color": Color(0.92, 0.56, 0.18),
		"head_color": Color(0.84, 0.88, 0.92),
		"trim_color": Color(0.22, 0.68, 0.94),
		"style": "boxy",
		"default_acc": "goggles",
	},
	{
		"id": "yeti_pop",
		"name": "YETI",
		"class_id": "frost",
		"tagline": "Fluffy avalanche pal",
		"body_color": Color(0.86, 0.94, 1.0),
		"head_color": Color(0.46, 0.78, 0.98),
		"trim_color": Color(0.24, 0.36, 0.68),
		"style": "hood",
		"default_acc": "horns",
	},
	{
		"id": "nova_pulse",
		"name": "NOVA",
		"class_id": "phantom",
		"tagline": "Starlight phase racer",
		"body_color": Color(0.96, 0.36, 0.78),
		"head_color": Color(1.0, 0.88, 0.96),
		"trim_color": Color(0.26, 0.94, 0.88),
		"style": "slim",
		"default_acc": "halo",
	},
	{
		"id": "mango_dash",
		"name": "MANGO",
		"class_id": "ninja",
		"tagline": "Tropical trickster",
		"body_color": Color(1.0, 0.72, 0.14),
		"head_color": Color(0.98, 0.52, 0.18),
		"trim_color": Color(0.22, 0.76, 0.34),
		"style": "round",
		"default_acc": "stars",
	},
]

const COLOR_VARIANTS := [
	{"name": "Default", "tint": Color(1, 1, 1)},
	{"name": "Sunset",  "tint": Color(1.0, 0.72, 0.56)},
	{"name": "Aqua",    "tint": Color(0.62, 0.94, 1.0)},
	{"name": "Berry",   "tint": Color(1.0, 0.62, 0.88)},
	{"name": "Mint",    "tint": Color(0.68, 1.0, 0.76)},
	{"name": "Royal",   "tint": Color(0.78, 0.72, 1.0)},
]

const ACCESSORIES := [
	{"id": "none",     "name": "None"},
	{"id": "crown",    "name": "Gold Crown"},
	{"id": "headband", "name": "Ninja Band"},
	{"id": "goggles",  "name": "Pro Goggles"},
	{"id": "horns",    "name": "Tiny Horns"},
	{"id": "halo",     "name": "Glow Halo"},
	{"id": "stars",    "name": "Star Crest"},
]

func get_character(id: String) -> Dictionary:
	for c in CHARACTERS:
		if c["id"] == id:
			return c
	return CHARACTERS[0]

func get_class_info(class_id: String) -> Dictionary:
	return CLASSES.get(class_id, CLASSES["titan"])

func get_tinted(base: Color, color_index: int) -> Color:
	if color_index <= 0 or color_index >= COLOR_VARIANTS.size():
		return base
	var t: Color = COLOR_VARIANTS[color_index]["tint"]
	return Color(base.r * t.r, base.g * t.g, base.b * t.b, 1.0)
