extends Node
## PHYSICS ARENA — Pooled Original Audio Manager (SFX, Music, Ambience, Android Audio Focus)

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _music_player: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _paused_by_os := false

const SFX_FILES := {
	"jump": "res://assets/audio/sfx_jump.wav",
	"land": "res://assets/audio/sfx_land.wav",
	"slide": "res://assets/audio/sfx_slide.wav",
	"attack": "res://assets/audio/sfx_attack.wav",
	"hit": "res://assets/audio/sfx_hit.wav",
	"throw": "res://assets/audio/sfx_throw.wav",
	"bounce": "res://assets/audio/sfx_bounce.wav",
	"explosion": "res://assets/audio/sfx_explosion.wav",
	"freeze": "res://assets/audio/sfx_freeze.wav",
	"ability": "res://assets/audio/sfx_ability.wav",
	"shield": "res://assets/audio/sfx_shield.wav",
	"ko": "res://assets/audio/sfx_ko.wav",
	"ui": "res://assets/audio/sfx_ui.wav",
	"countdown": "res://assets/audio/sfx_countdown.wav",
	"start": "res://assets/audio/sfx_start.wav",
	"victory": "res://assets/audio/sfx_victory.wav",
	"defeat": "res://assets/audio/sfx_defeat.wav",
}

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)
	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)
	_amb_player = AudioStreamPlayer.new()
	add_child(_amb_player)

	for k in SFX_FILES.keys():
		var path: String = SFX_FILES[k]
		if ResourceLoader.exists(path):
			_sfx_cache[k] = load(path)
	if ResourceLoader.exists("res://assets/audio/music_party.wav"):
		var m = load("res://assets/audio/music_party.wav")
		if m is AudioStreamWAV:
			m.loop_mode = AudioStreamWAV.LOOP_FORWARD
			m.loop_end = int(m.get_length() * m.mix_rate)
		_music_player.stream = m
	if ResourceLoader.exists("res://assets/audio/amb_arena.wav"):
		var a = load("res://assets/audio/amb_arena.wav")
		if a is AudioStreamWAV:
			a.loop_mode = AudioStreamWAV.LOOP_FORWARD
			a.loop_end = int(a.get_length() * a.mix_rate)
		_amb_player.stream = a

	SaveSystem.settings_changed.connect(apply_volumes)
	apply_volumes()
	start_music()

func apply_volumes() -> void:
	if not _music_player:
		return
	var muted: bool = bool(SaveSystem.data.get("audio_muted", false))
	var master: float = float(SaveSystem.data.get("audio_master", 0.85))
	var music: float = float(SaveSystem.data.get("audio_music", 0.55))
	_music_player.volume_db = -80.0 if (muted or master <= 0.01 or music <= 0.01) else linear_to_db(master * music * 0.55)
	_amb_player.volume_db = -80.0 if (muted or master <= 0.01) else linear_to_db(master * 0.22)

func play_sfx(sfx_name: String, pitch_jitter := 0.06, vol_mult := 1.0) -> void:
	if _sfx_pool.is_empty() or _paused_by_os:
		return
	if bool(SaveSystem.data.get("audio_muted", false)):
		return
	if not _sfx_cache.has(sfx_name):
		return
	var master: float = float(SaveSystem.data.get("audio_master", 0.85))
	var sfx: float = float(SaveSystem.data.get("audio_sfx", 0.9))
	if master <= 0.01 or sfx <= 0.01:
		return
	var p: AudioStreamPlayer = _sfx_pool[0]
	for cand in _sfx_pool:
		if not cand.playing:
			p = cand
			break
	p.stream = _sfx_cache[sfx_name]
	p.volume_db = linear_to_db(clampf(master * sfx * vol_mult, 0.001, 1.5))
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()

func start_music() -> void:
	if _music_player and _music_player.stream and not _music_player.playing:
		_music_player.play()
	if _amb_player and _amb_player.stream and not _amb_player.playing:
		_amb_player.play()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_paused_by_os = true
		if _music_player: _music_player.stream_paused = true
		if _amb_player: _amb_player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_paused_by_os = false
		if _music_player: _music_player.stream_paused = false
		if _amb_player: _amb_player.stream_paused = false
