extends Node
## PHYSICS ARENA — Persistent Settings, Graphics Presets & Player Progression

const SAVE_PATH := "user://physics_arena_save.json"

signal settings_changed

var data := {
	"player_name": "Brawler",
	"player_id": "",
	"character_id": "nova_titan",
	"color_index": 0,
	"accessory_id": "none",
	"sandbox_map": "sky_islands",
	"sandbox_mode": "lps",
	"sandbox_bomb_rain": false,
	"server_url": GameConfig.DEFAULT_SERVER_URL,
	"graphics_preset": "medium", # low, medium, high, ultra
	"resolution_scale": 0.9,
	"shadows_enabled": true,
	"effects_quality": 1, # 0=low, 1=med, 2=high
	"fps_limit": 60,
	"audio_master": 0.85,
	"audio_music": 0.55,
	"audio_sfx": 0.90,
	"audio_muted": false,
	"control_scale": 1.0,
	"control_opacity": 0.78,
	"camera_distance": 14.0,
	"camera_sensitivity": 1.0,
	"xp": 0,
	"level": 1,
	"matches_played": 0,
	"wins": 0,
	"kos": 0,
	"achievements": [],
	"match_history": [],
}

const PRESETS := {
	"low":    {"resolution_scale": 0.70, "shadows_enabled": false, "effects_quality": 0, "fps_limit": 30},
	"medium": {"resolution_scale": 0.88, "shadows_enabled": true,  "effects_quality": 1, "fps_limit": 60},
	"high":   {"resolution_scale": 1.00, "shadows_enabled": true,  "effects_quality": 2, "fps_limit": 60},
	"ultra":  {"resolution_scale": 1.00, "shadows_enabled": true,  "effects_quality": 2, "fps_limit": 90},
}

func _ready() -> void:
	load_save()
	if data["player_id"] == "":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		data["player_id"] = "pa_%x%x" % [rng.randi(), rng.randi()]
		data["player_name"] = "Player%03d" % (rng.randi() % 900 + 100)
		save()
	apply_graphics()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in parsed.keys():
			data[k] = parsed[k]
	# Auto-migrate saved old US Render URL to the faster Singapore Render server
	if str(data.get("server_url", "")) == "wss://physics-arena-server.onrender.com/ws":
		data["server_url"] = GameConfig.DEFAULT_SERVER_URL
		save()

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

func apply_preset(preset_name: String) -> void:
	if not PRESETS.has(preset_name):
		return
	var p: Dictionary = PRESETS[preset_name]
	data["graphics_preset"] = preset_name
	for k in p.keys():
		data[k] = p[k]
	save()
	apply_graphics()
	settings_changed.emit()

func apply_graphics() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = clampf(float(data.get("resolution_scale", 0.9)), 0.55, 1.0)
	var fps := int(data.get("fps_limit", 60))
	Engine.max_fps = fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	# Shadow atlas size adjusted softly by preset
	var q := str(data.get("graphics_preset", "medium"))
	var shadow_sz := 1024
	match q:
		"low": shadow_sz = 512
		"medium": shadow_sz = 1024
		"high": shadow_sz = 2048
		"ultra": shadow_sz = 2048
	RenderingServer.directional_shadow_atlas_set_size(shadow_sz, false)

func record_match(mode_name: String, map_name: String, placement: int, score: int, kos: int, players_count: int) -> void:
	data["matches_played"] = int(data["matches_played"]) + 1
	data["kos"] = int(data["kos"]) + kos
	var xp_gain: int = 35 + kos * 20 + maxi(0, (players_count - placement) * 25)
	if placement == 1:
		data["wins"] = int(data["wins"]) + 1
		xp_gain += 80
		_unlock("first_win")
	if int(data["matches_played"]) >= 1:
		_unlock("first_match")
	if int(data["kos"]) >= 10:
		_unlock("brawler_10")
	if int(data["wins"]) >= 5:
		_unlock("champion_5")
	data["xp"] = int(data["xp"]) + xp_gain
	data["level"] = 1 + int(data["xp"] / 250)

	var hist: Array = data.get("match_history", [])
	hist.push_front({
		"mode": mode_name,
		"map": map_name,
		"placement": placement,
		"score": score,
		"kos": kos,
		"players": players_count,
		"xp": xp_gain,
	})
	if hist.size() > 12:
		hist.resize(12)
	data["match_history"] = hist
	save()

func _unlock(ach_id: String) -> void:
	var a: Array = data.get("achievements", [])
	if not a.has(ach_id):
		a.append(ach_id)
		data["achievements"] = a

func get_achievements_catalog() -> Array:
	return [
		{"id": "first_match", "title": "Arena Rookie", "desc": "Complete your first match."},
		{"id": "first_win", "title": "Crown Claimed", "desc": "Finish 1st place in a match."},
		{"id": "brawler_10", "title": "Physics Menace", "desc": "Score 10 total knockouts."},
		{"id": "champion_5", "title": "Party Legend", "desc": "Win 5 matches."},
	]
