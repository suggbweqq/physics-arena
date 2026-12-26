extends Node
## PHYSICS ARENA — Rich Stylized Map Definitions (Single Source of Truth for Visuals & Authoritative Physics)
## Every platform, slope, moving pad, jump pad, bumper, wind zone & hazard defined here drives BOTH MapBuilder (3D) & ArenaCollision (server+client).

const MAPS := [
	{
		"id": "sky_islands",
		"name": "Sky Islands",
		"theme": "sunny",
		"desc": "Star-shaped grassy islands over sparkling turquoise sea with hover pads & jump zones.",
		"accent": Color(0.24, 0.84, 0.56),
		"sky_top": Color(0.18, 0.58, 0.98),
		"sky_horizon": Color(0.72, 0.91, 1.0),
		"sun_color": Color(1.0, 0.96, 0.84),
		"sun_energy": 1.35,
		"ambient_color": Color(0.68, 0.82, 0.96),
		"ambient_energy": 0.65,
		"fog_color": Color(0.62, 0.86, 1.0),
		"hazard_type": "water",
		"hazard_y": -3.2,
		"kill_y": -6.0,
		"gravity_mult": 1.0,
		"default_friction": 1.0,
		"king_points": [
			Vector3(0, 0.2, 0),
			Vector3(10.5, 0.2, 0),
			Vector3(-10.5, 0.2, 0),
			Vector3(0, 0.2, 10.5),
			Vector3(0, 0.2, -10.5),
		],
		"platforms": [
			# Central cobblestone + grass star core
			{"id": "core", "shape": "cylinder", "pos": Vector3(0, -1.0, 0), "radius": 8.6, "height": 2.0, "tex": "cobble", "trim_tex": "grass", "friction": 1.0},
			# 6 Star petal grassy islands
			{"id": "p0", "shape": "cylinder", "pos": Vector3(11.6, -1.05, 0.0), "radius": 4.4, "height": 2.0, "tex": "grass", "trim_tex": "cliff", "friction": 1.0},
			{"id": "p1", "shape": "cylinder", "pos": Vector3(5.8, -1.05, 10.0), "radius": 4.4, "height": 2.0, "tex": "grass", "trim_tex": "cliff", "friction": 1.0},
			{"id": "p2", "shape": "cylinder", "pos": Vector3(-5.8, -1.05, 10.0), "radius": 4.4, "height": 2.0, "tex": "grass", "trim_tex": "cliff", "friction": 1.0},
			{"id": "p3", "shape": "cylinder", "pos": Vector3(-11.6, -1.05, 0.0), "radius": 4.4, "height": 2.0, "tex": "grass", "trim_tex": "cliff", "friction": 1.0},
			{"id": "p4", "shape": "cylinder", "pos": Vector3(-5.8, -1.05, -10.0), "radius": 4.4, "height": 2.0, "tex": "grass", "trim_tex": "cliff", "friction": 1.0},
			{"id": "p5", "shape": "cylinder", "pos": Vector3(5.8, -1.05, -10.0), "radius": 4.4, "height": 2.0, "tex": "grass", "trim_tex": "cliff", "friction": 1.0},
			# Wooden bridge walkways linking center to petals
			{"id": "b0", "shape": "box", "pos": Vector3(7.8, -0.25, 0), "size": Vector3(4.0, 0.5, 3.0), "tex": "wood", "friction": 1.0},
			{"id": "b3", "shape": "box", "pos": Vector3(-7.8, -0.25, 0), "size": Vector3(4.0, 0.5, 3.0), "tex": "wood", "friction": 1.0},
			{"id": "b1", "shape": "box", "pos": Vector3(3.8, -0.25, 6.8), "size": Vector3(3.0, 0.5, 4.2), "tex": "wood", "friction": 1.0},
			{"id": "b4", "shape": "box", "pos": Vector3(-3.8, -0.25, -6.8), "size": Vector3(3.0, 0.5, 4.2), "tex": "wood", "friction": 1.0},
			# Elevated central stone dais
			{"id": "dais", "shape": "cylinder", "pos": Vector3(0, 0.35, 0), "radius": 3.0, "height": 0.7, "tex": "cobble", "trim_tex": "wood", "friction": 1.0},
		],
		"moving_platforms": [
			{"id": "mp0", "size": Vector3(3.4, 0.6, 3.4), "base": Vector3(11.6, 0.8, 0), "amp": Vector3(0, 1.3, 6.2), "speed": 1.05, "phase": 0.0, "tex": "moving"},
			{"id": "mp1", "size": Vector3(3.4, 0.6, 3.4), "base": Vector3(-11.6, 0.8, 0), "amp": Vector3(0, 1.3, -6.2), "speed": 1.05, "phase": 3.1416, "tex": "moving"},
		],
		"jump_pads": [
			{"pos": Vector3(0, 0.02, 7.2), "radius": 1.25, "boost_y": 17.5},
			{"pos": Vector3(0, 0.02, -7.2), "radius": 1.25, "boost_y": 17.5},
		],
		"bumpers": [
			{"pos": Vector3(5.8, 0.7, 10.0), "radius": 1.05, "force": 17.0, "orbit_center": Vector3(0, 0, 0), "orbit_r": 0.0, "orbit_speed": 0.0, "phase": 0.0},
		],
		"wind_zones": [
			{"pos": Vector3(10.5, 1.4, -5.5), "radius": 3.2, "force": Vector3(-9.0, 4.0, 6.0)},
		],
		"spawns": [
			Vector3(0, 1.5, 5.2),
			Vector3(4.8, 1.5, 2.8),
			Vector3(4.8, 1.5, -2.8),
			Vector3(0, 1.5, -5.2),
			Vector3(-4.8, 1.5, -2.8),
			Vector3(-4.8, 1.5, 2.8),
			Vector3(11.6, 1.5, 0),
			Vector3(-11.6, 1.5, 0),
			Vector3(5.8, 1.5, 10.0),
			Vector3(-5.8, 1.5, -10.0),
		],
	},
	{
		"id": "volcano_arena",
		"name": "Volcano Arena",
		"theme": "volcano",
		"desc": "Chunky basalt stone blocks floating over glowing lava with magma vents & falling tiles!",
		"accent": Color(1.0, 0.44, 0.16),
		"sky_top": Color(0.28, 0.08, 0.08),
		"sky_horizon": Color(0.92, 0.36, 0.12),
		"sun_color": Color(1.0, 0.72, 0.42),
		"sun_energy": 1.45,
		"ambient_color": Color(0.86, 0.36, 0.20),
		"ambient_energy": 0.58,
		"fog_color": Color(0.55, 0.18, 0.09),
		"hazard_type": "lava",
		"hazard_y": -2.0,
		"kill_y": -3.2,
		"gravity_mult": 1.0,
		"default_friction": 1.02,
		"king_points": [
			Vector3(0, 1.1, 0),
			Vector3(8.0, 0.2, 8.0),
			Vector3(-8.0, 0.2, -8.0),
			Vector3(8.0, 0.2, -8.0),
			Vector3(-8.0, 0.2, 8.0),
		],
		"platforms": [
			# Elevated central basalt citadel
			{"id": "vc", "shape": "box", "pos": Vector3(0, -0.5, 0), "size": Vector3(7.4, 3.0, 7.4), "tex": "basalt", "friction": 1.0},
			# 4 Corner stone fort blocks
			{"id": "v0", "shape": "box", "pos": Vector3(8.2, -1.0, 8.2), "size": Vector3(6.8, 2.0, 6.8), "tex": "basalt", "friction": 1.0},
			{"id": "v1", "shape": "box", "pos": Vector3(-8.2, -1.0, 8.2), "size": Vector3(6.8, 2.0, 6.8), "tex": "basalt", "friction": 1.0},
			{"id": "v2", "shape": "box", "pos": Vector3(-8.2, -1.0, -8.2), "size": Vector3(6.8, 2.0, 6.8), "tex": "basalt", "friction": 1.0},
			{"id": "v3", "shape": "box", "pos": Vector3(8.2, -1.0, -8.2), "size": Vector3(6.8, 2.0, 6.8), "tex": "basalt", "friction": 1.0},
			# Cardinal stepping stones over lava
			{"id": "vn", "shape": "box", "pos": Vector3(0, -0.9, -8.6), "size": Vector3(5.6, 1.8, 4.2), "tex": "basalt", "friction": 0.95},
			{"id": "vs", "shape": "box", "pos": Vector3(0, -0.9, 8.6), "size": Vector3(5.6, 1.8, 4.2), "tex": "basalt", "friction": 0.95},
			{"id": "ve", "shape": "box", "pos": Vector3(8.6, -0.9, 0), "size": Vector3(4.2, 1.8, 5.6), "tex": "basalt", "friction": 0.95},
			{"id": "vw", "shape": "box", "pos": Vector3(-8.6, -0.9, 0), "size": Vector3(4.2, 1.8, 5.6), "tex": "basalt", "friction": 0.95},
			# Diagonal stone bridges
			{"id": "vd0", "shape": "box", "pos": Vector3(4.4, -0.45, 4.4), "size": Vector3(2.8, 1.3, 2.8), "tex": "basalt", "friction": 1.0},
			{"id": "vd1", "shape": "box", "pos": Vector3(-4.4, -0.45, 4.4), "size": Vector3(2.8, 1.3, 2.8), "tex": "basalt", "friction": 1.0},
			{"id": "vd2", "shape": "box", "pos": Vector3(-4.4, -0.45, -4.4), "size": Vector3(2.8, 1.3, 2.8), "tex": "basalt", "friction": 1.0},
			{"id": "vd3", "shape": "box", "pos": Vector3(4.4, -0.45, -4.4), "size": Vector3(2.8, 1.3, 2.8), "tex": "basalt", "friction": 1.0},
		],
		"moving_platforms": [
			{"id": "vmp0", "size": Vector3(3.4, 0.7, 3.4), "base": Vector3(0, -0.2, 5.3), "amp": Vector3(0, 1.2, 0), "speed": 1.8, "phase": 0.0, "tex": "moving"},
			{"id": "vmp1", "size": Vector3(3.4, 0.7, 3.4), "base": Vector3(0, -0.2, -5.3), "amp": Vector3(0, 1.2, 0), "speed": 1.8, "phase": 3.1416, "tex": "moving"},
			{"id": "vmp2", "size": Vector3(3.4, 0.7, 3.4), "base": Vector3(5.3, -0.2, 0), "amp": Vector3(0, 1.2, 0), "speed": 1.6, "phase": 1.57, "tex": "moving"},
			{"id": "vmp3", "size": Vector3(3.4, 0.7, 3.4), "base": Vector3(-5.3, -0.2, 0), "amp": Vector3(0, 1.2, 0), "speed": 1.6, "phase": 4.71, "tex": "moving"},
		],
		"jump_pads": [
			{"pos": Vector3(8.6, 0.02, 0), "radius": 1.25, "boost_y": 19.0},
			{"pos": Vector3(-8.6, 0.02, 0), "radius": 1.25, "boost_y": 19.0},
		],
		"bumpers": [
			{"pos": Vector3(0, 1.7, 0), "radius": 1.15, "force": 19.5, "orbit_center": Vector3(0, 1.7, 0), "orbit_r": 2.6, "orbit_speed": 1.4, "phase": 0.0},
		],
		"wind_zones": [
			{"pos": Vector3(0, 1.2, -8.6), "radius": 2.8, "force": Vector3(0, 5.5, 8.5)},
		],
		"spawns": [
			Vector3(8.2, 1.5, 8.2),
			Vector3(-8.2, 1.5, 8.2),
			Vector3(-8.2, 1.5, -8.2),
			Vector3(8.2, 1.5, -8.2),
			Vector3(0, 1.5, -8.6),
			Vector3(0, 1.5, 8.6),
			Vector3(8.6, 1.5, 0),
			Vector3(-8.6, 1.5, 0),
			Vector3(2.2, 2.2, 2.2),
			Vector3(-2.2, 2.2, -2.2),
		],
	},
	{
		"id": "cloud_kingdom",
		"name": "Cloud Kingdom",
		"theme": "sunset",
		"desc": "Glowing rune-stone spire above golden clouds with orbiting donut bumper & low-gravity air!",
		"accent": Color(0.86, 0.44, 0.98),
		"sky_top": Color(0.96, 0.56, 0.24),
		"sky_horizon": Color(1.0, 0.80, 0.44),
		"sun_color": Color(1.0, 0.88, 0.62),
		"sun_energy": 1.38,
		"ambient_color": Color(0.95, 0.72, 0.52),
		"ambient_energy": 0.68,
		"fog_color": Color(0.98, 0.72, 0.40),
		"hazard_type": "clouds",
		"hazard_y": -4.2,
		"kill_y": -7.0,
		"gravity_mult": 0.86,
		"default_friction": 0.92,
		"king_points": [
			Vector3(0, 2.7, 0),
			Vector3(11.0, 0.2, 0),
			Vector3(-11.0, 0.2, 0),
			Vector3(0, 0.2, 9.0),
			Vector3(0, 0.2, -9.0),
		],
		"platforms": [
			# Tall rune-stone central spire
			{"id": "spire", "shape": "cylinder", "pos": Vector3(0, -0.4, 0), "radius": 5.8, "height": 5.6, "tex": "rune_stone", "trim_tex": "rune_stone", "friction": 0.96},
			# Outer floating wing decks
			{"id": "w_east", "shape": "box", "pos": Vector3(11.5, -0.6, 0), "size": Vector3(7.4, 1.4, 9.2), "tex": "rune_stone", "friction": 0.96},
			{"id": "w_west", "shape": "box", "pos": Vector3(-11.5, -0.6, 0), "size": Vector3(7.4, 1.4, 9.2), "tex": "rune_stone", "friction": 0.96},
			# Front & back sky balconies
			{"id": "w_south", "shape": "cylinder", "pos": Vector3(0, -0.8, 10.2), "radius": 4.2, "height": 1.6, "tex": "cobble", "trim_tex": "rune_stone", "friction": 1.0},
			{"id": "w_north", "shape": "cylinder", "pos": Vector3(0, -0.8, -10.2), "radius": 4.2, "height": 1.6, "tex": "cobble", "trim_tex": "rune_stone", "friction": 1.0},
			# Mid-step ledges to spire
			{"id": "step_e", "shape": "box", "pos": Vector3(6.8, 0.8, 0), "size": Vector3(3.0, 0.7, 4.0), "tex": "moving", "friction": 1.0},
			{"id": "step_w", "shape": "box", "pos": Vector3(-6.8, 0.8, 0), "size": Vector3(3.0, 0.7, 4.0), "tex": "moving", "friction": 1.0},
		],
		"moving_platforms": [
			{"id": "cmp0", "size": Vector3(3.6, 0.6, 3.6), "base": Vector3(0, 0.6, 7.0), "amp": Vector3(5.4, 0.9, 0), "speed": 1.15, "phase": 0.0, "tex": "moving"},
			{"id": "cmp1", "size": Vector3(3.6, 0.6, 3.6), "base": Vector3(0, 0.6, -7.0), "amp": Vector3(-5.4, 0.9, 0), "speed": 1.15, "phase": 3.1416, "tex": "moving"},
		],
		"jump_pads": [
			{"pos": Vector3(11.5, 0.12, 3.4), "radius": 1.35, "boost_y": 20.5},
			{"pos": Vector3(-11.5, 0.12, -3.4), "radius": 1.35, "boost_y": 20.5},
			{"pos": Vector3(0, 0.02, 10.2), "radius": 1.35, "boost_y": 20.0},
			{"pos": Vector3(0, 0.02, -10.2), "radius": 1.35, "boost_y": 20.0},
		],
		"bumpers": [
			# Giant bouncy donut bumper orbiting the temple!
			{"pos": Vector3(8.5, 2.2, 0), "radius": 1.55, "force": 21.5, "orbit_center": Vector3(0, 2.2, 0), "orbit_r": 8.4, "orbit_speed": 0.85, "phase": 0.0, "visual": "donut"},
			{"pos": Vector3(-8.5, 2.2, 0), "radius": 1.55, "force": 21.5, "orbit_center": Vector3(0, 2.2, 0), "orbit_r": 8.4, "orbit_speed": 0.85, "phase": 3.1416, "visual": "donut"},
		],
		"wind_zones": [
			{"pos": Vector3(0, 3.6, 0), "radius": 3.0, "force": Vector3(0, 2.5, 0)},
		],
		"spawns": [
			Vector3(11.5, 1.5, 0),
			Vector3(-11.5, 1.5, 0),
			Vector3(11.5, 1.5, -3.0),
			Vector3(-11.5, 1.5, 3.0),
			Vector3(0, 1.5, 10.2),
			Vector3(0, 1.5, -10.2),
			Vector3(3.2, 3.8, 0),
			Vector3(-3.2, 3.8, 0),
			Vector3(0, 3.8, 3.2),
			Vector3(0, 3.8, -3.2),
		],
	},
]

func get_map(id: String) -> Dictionary:
	for m in MAPS:
		if m["id"] == id:
			return m
	return MAPS[0]
