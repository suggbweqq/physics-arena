extends Node
## PHYSICS ARENA — Game Mode Definitions (Last Player Standing, Bomb Chaos, King of the Arena)

const MODES := [
	{
		"id": "lps",
		"name": "Last Player Standing",
		"short_name": "LAST STANDING",
		"desc": "Knock rivals into the hazard! One life per round — last player standing wins.",
		"duration": 150.0,
		"lives": 1,
		"respawn": false,
		"bomb_rain": false,
		"king_zone": false,
		"target_score": 0,
		"color": Color(0.24, 0.78, 1.0),
	},
	{
		"id": "bomb_chaos",
		"name": "Bomb Chaos",
		"short_name": "BOMB CHAOS",
		"desc": "Explosive physics party! Bombs drop non-stop. Rack up the most KOs in 2 minutes!",
		"duration": 120.0,
		"lives": 99,
		"respawn": true,
		"bomb_rain": true,
		"king_zone": false,
		"target_score": 0,
		"color": Color(1.0, 0.42, 0.24),
	},
	{
		"id": "king_arena",
		"name": "King of the Arena",
		"short_name": "KING ZONE",
		"desc": "Hold the glowing moving crown zone to score points. First to 100 wins!",
		"duration": 150.0,
		"lives": 99,
		"respawn": true,
		"bomb_rain": false,
		"king_zone": true,
		"target_score": 100,
		"color": Color(1.0, 0.82, 0.18),
	},
]

func get_mode(id: String) -> Dictionary:
	for m in MODES:
		if m["id"] == id:
			return m
	return MODES[0]
