class_name KineticAudio
extends Node


@export var player_path: NodePath

var _player: PlayerController
var _audio_player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _muted: bool = false
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx: int = 0
var _sfx_streams: Dictionary = {}

var _sample_rate: float = 22050.0
var _lp_wind: float = 0.0
var _lp_scrape: float = 0.0
var _drone_phase: float = 0.0
var _rail_phase: float = 0.0

var _step_env: float = 0.0
var _step_click_env: float = 0.0
var _step_phase: float = 0.0
var _step_freq: float = 110.0
var _lp_step_noise: float = 0.0

var _ping_env: float = 0.0
var _ping_freq: float = 220.0
var _ping_phase: float = 0.0
var _thump_env: float = 0.0
var _thump_phase: float = 0.0
var _thump_freq: float = 95.0
var _chord_env: float = 0.0
var _chord_time: float = 0.0
var _chord_p1: float = 0.0
var _chord_p2: float = 0.0
var _chord_p3: float = 0.0
var _chord_p4: float = 0.0
var _gun_snap_env: float = 0.0


func _ready() -> void:
	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController

	_audio_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.08
	_audio_player.stream = gen
	_audio_player.volume_db = -5.5
	add_child(_audio_player)
	_audio_player.play()
	_playback = _audio_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_load_sfx_library()
	for i in range(10):
		var sp := AudioStreamPlayer.new()
		sp.volume_db = 0.0
		add_child(sp)
		_sfx_pool.append(sp)

	if _player != null:
		_player.kinetic_event.connect(_on_kinetic_event)
		_player.footstep_triggered.connect(_on_footstep)
		_player.perk_switched.connect(_on_perk_switched)
		_player.weapon_sfx_requested.connect(_on_weapon_sfx)
		_player.player_damaged.connect(_on_player_damaged)
		_player.arena_cleared.connect(_on_arena_cleared)


func _load_sfx_library() -> void:
	var paths := {
		"smg": "res://assets/audio/guns/smg.wav",
		"rifle": "res://assets/audio/guns/rifle.wav",
		"shotgun": "res://assets/audio/guns/shotgun.wav",
		"flak": "res://assets/audio/guns/flak.wav",
		"cock_down": "res://assets/audio/guns/cock_down.wav",
		"cock_up": "res://assets/audio/guns/cock_up.wav",
		"explosion": "res://assets/audio/guns/explosion.ogg",
		"rocket_launch": "res://assets/audio/guns/rocket_launch.ogg",
		"mortar_fire": "res://assets/audio/guns/mortar_fire.ogg",
		"disc_fire": "res://assets/audio/guns/disc_fire.ogg",
		"prism_fire": "res://assets/audio/guns/prism_fire.ogg",
		"shrapnel_fire": "res://assets/audio/guns/shrapnel_fire.ogg",
		"enemy_hit": "res://assets/audio/guns/enemy_hit.ogg",
		"enemy_kill": "res://assets/audio/guns/enemy_kill.ogg",
		"weapon_switch": "res://assets/audio/guns/weapon_switch.ogg",
	}
	for k in paths.keys():
		var p: String = paths[k]
		if ResourceLoader.exists(p):
			var st := ResourceLoader.load(p) as AudioStream
			if st != null:
				_sfx_streams[k] = st


func _play_sfx(key: String, vol_db: float = 0.0, pitch_base: float = 1.0, jitter: float = 0.05) -> void:
	if _muted or _sfx_pool.is_empty() or not _sfx_streams.has(key):
		return
	var sp := _sfx_pool[_sfx_pool_idx]
	_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()
	sp.stream = _sfx_streams[key]
	sp.volume_db = vol_db
	sp.pitch_scale = clampf(pitch_base + randf_range(-jitter, jitter), 0.5, 2.0)
	sp.play()


func _on_weapon_sfx(key: String, vol_db: float, pitch_base: float, sub_thump: float) -> void:
	_play_sfx(key, vol_db - 7.8, pitch_base, 0.05)
	if not _muted and sub_thump > 0.05:
		_thump_freq = lerpf(92.0, 48.0, clampf(sub_thump, 0.0, 1.0))
		_thump_env = clampf(sub_thump * 0.72, 0.0, 0.82)
		_gun_snap_env = maxf(_gun_snap_env, clampf(sub_thump * 0.45, 0.14, 0.52))


func _on_arena_cleared(_gate_pos: Vector3) -> void:
	if _muted:
		return
	_ping_freq = 1046.50
	_ping_env = 0.95
	_thump_freq = 58.0
	_thump_env = 1.0
	_chord_env = 1.0
	_chord_time = 0.0
	_play_sfx("enemy_kill", -4.5, 0.74, 0.02)


func _on_player_damaged(amount: float, _from_pos: Vector3) -> void:
	if _muted:
		return
	var sev := clampf(amount / 30.0, 0.45, 1.0)
	_thump_freq = lerpf(86.0, 54.0, sev)
	_thump_env = clampf(0.55 + sev * 0.42, 0.55, 0.98)
	_step_click_env = maxf(_step_click_env, 0.55 * sev)
	_play_sfx("enemy_hit", -8.0 + sev * 3.0, 0.54, 0.05)


func _exit_tree() -> void:
	_playback = null
	if _audio_player != null:
		_audio_player.stop()
		_audio_player.stream = null
	for sp in _sfx_pool:
		if is_instance_valid(sp):
			sp.stop()
			sp.stream = null
	_sfx_pool.clear()
	_sfx_streams.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_audio"):
		_muted = not _muted
		_audio_player.volume_db = -80.0 if _muted else -5.5
		if _muted:
			for sp in _sfx_pool:
				sp.stop()


func _on_footstep(intensity: float, is_wall: bool) -> void:
	if _muted or _player == null:
		return
	var rand_pitch := randf_range(0.88, 1.12)
	if is_wall:
		_step_freq = 165.0 * rand_pitch
		_step_env = clampf(0.45 * intensity, 0.25, 0.6)
		_step_click_env = clampf(0.55 * intensity, 0.3, 0.7)
	else:
		var heavy_t := _player.heavy_factor
		_step_freq = lerpf(132.0, 86.0, heavy_t) * rand_pitch
		_step_env = clampf(lerpf(0.48, 0.82, heavy_t) * intensity, 0.28, 0.85)
		_step_click_env = clampf(0.42 * intensity, 0.22, 0.58)
	_step_phase = 0.0


func _on_perk_switched(_active_idx: int, _perk_type: int) -> void:
	if _muted:
		return
	_play_sfx("weapon_switch", -3.0, 1.05, 0.04)


func _on_kinetic_event(label: String, _bonus: float, intensity: float, _pos: Vector3) -> void:
	if _muted:
		return
	var chain_step := mini(_player.bounce_chain, 8) if _player != null else 1
	if label.contains("CAP"):
		if label.contains("OVERCAP"):
			_ping_freq = 783.99
			_ping_env = 0.95
			_thump_freq = 155.0
			_thump_env = 0.85
		else:
			_ping_freq = 165.0
			_ping_env = 0.45
	elif label.contains("PERK:"):
		_ping_freq = 659.25
		_ping_env = 0.72
		_thump_freq = 180.0
		_thump_env = 0.35
	elif label.contains("SIDE DASH"):
		_ping_freq = 587.33
		_ping_env = 0.88
		_thump_freq = 165.0
		_thump_env = 0.85
	elif label.contains("GREAT STOMP"):
		_ping_freq = 196.0
		_ping_env = 0.75
		_thump_freq = 68.0
		_thump_env = 1.0
	elif label.contains("PULL GRAPPLE"):
		_ping_freq = 523.25
		_ping_env = 0.82
		_thump_freq = 150.0
		_thump_env = 0.62
	elif label.contains("REPULSION"):
		_ping_freq = 293.66
		_ping_env = 0.72
		_thump_freq = 64.0
		_thump_env = 1.0
	elif label.contains("VELOCITY CONVERT"):
		_ping_freq = 880.0
		_ping_env = 0.95
		_thump_freq = 135.0
		_thump_env = 0.78
	elif label.contains("SPATIAL ECHO"):
		_ping_freq = 740.0
		_ping_env = 0.88
		_thump_freq = 195.0
		_thump_env = 0.55
	elif label == "SMG":
		_ping_freq = randf_range(380.0, 440.0)
		_ping_env = 0.28
		_thump_freq = 145.0
		_thump_env = 0.35
	elif label.contains("BOLT RIFLE"):
		_ping_freq = 720.0
		_ping_env = 0.92
		_thump_freq = 86.0
		_thump_env = 1.0
	elif label.contains("BOLT BACK") or label.contains("CHAMBERED"):
		_ping_freq = 640.0 if label.contains("CHAMBERED") else 420.0
		_ping_env = 0.60
		_thump_freq = 170.0
		_thump_env = 0.42
	elif label.contains("SHOTGUN") or label.contains("FLAK") or label.contains("BLAST DETONATION"):
		_ping_freq = 190.0
		_ping_env = 0.65
		_thump_freq = 58.0
		_thump_env = 1.0
	elif label.contains("ROCKET") or label.contains("MORTAR") or label.contains("SHRAPNEL"):
		_ping_freq = 310.0
		_ping_env = 0.68
		_thump_freq = 76.0
		_thump_env = 0.92
	elif label.contains("DISC") or label.contains("PRISM"):
		_ping_freq = 820.0
		_ping_env = 0.78
		_thump_freq = 150.0
		_thump_env = 0.45
	elif label.contains("ARENA CLEARED"):
		_ping_freq = 1046.50
		_ping_env = 0.95
		_thump_freq = 64.0
		_thump_env = 1.0
		_chord_env = 1.0
		_chord_time = 0.0
		_play_sfx("enemy_kill", -4.5, 0.78, 0.02)
	elif label.contains("HOSTILE ELIMINATED"):
		_ping_freq = 880.0
		_ping_env = 0.92
		_thump_freq = 78.0
		_thump_env = 0.88
		_chord_env = maxf(_chord_env, 0.34)
		_chord_time = 0.18
	elif label.contains("CONCRETE CONJURE"):
		_ping_freq = 220.0
		_ping_env = 0.55
		_thump_freq = 82.0
		_thump_env = 0.92
	elif label.contains("RICOCHET"):
		_ping_freq = 659.25
		_ping_env = 0.95
		_thump_freq = 175.0
		_thump_env = 0.92
	elif label.contains("GRAPPLE") or label.contains("TETHER"):
		_ping_freq = 349.23
		_ping_env = 0.65
		_thump_freq = 140.0
		_thump_env = 0.48
	elif label.contains("RAIL"):
		_ping_freq = 523.25
		_ping_env = 0.55
		_thump_freq = 125.0
		_thump_env = 0.45
	elif label.contains("SLAM IMPACT"):
		_ping_freq = 110.0
		_ping_env = 0.40
		_thump_freq = 78.0
		_thump_env = 1.0
	elif label.contains("GROUND SLAM"):
		_thump_freq = 160.0
		_thump_env = 0.45
	elif label.contains("COMPLETE"):
		_ping_freq = 587.33
		_ping_env = 0.9
		_thump_freq = 120.0
		_thump_env = 0.7
	else:
		var scale_notes := [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25, 783.99]
		_ping_freq = scale_notes[clampi(chain_step, 0, scale_notes.size() - 1)]
		_ping_env = clampf(0.35 + intensity * 0.55, 0.35, 0.9)
		_thump_freq = lerpf(85.0, 140.0, clampf(intensity, 0.0, 1.0))
		_thump_env = clampf(0.45 + intensity * 0.5, 0.4, 1.0)


func _process(_delta: float) -> void:
	if _playback == null or _player == null or _muted:
		return

	var frames_avail := _playback.get_frames_available()
	if frames_avail <= 0:
		return

	var speed_t := clampf(maxf(_player.speed_norm, _player.slam_factor * 0.95), 0.0, 1.5)
	var burst_t := clampf(_player.accel_burst, 0.0, 1.2)
	var wind_vol := smoothstep(0.52, 1.32, speed_t) * 0.145 + burst_t * 0.042 + _player.slam_factor * 0.085
	var wind_cutoff := lerpf(0.045, 0.21, clampf((speed_t - 0.45) / 0.95 + burst_t * 0.12, 0.0, 1.0))

	var slide_scrape := _player.slide_factor * clampf(speed_t * 0.95, 0.08, 0.85) * 0.13 if (_player.is_on_floor() and _player.horiz_speed > 3.2) else 0.0
	var scrape_drive := maxf(slide_scrape, _player.wall_cap_drag * 0.18)
	var rail_drive := _player.rail_factor * clampf(speed_t * 0.90, 0.24, 0.92)
	var rail_freq := lerpf(210.0, 390.0, clampf(speed_t, 0.0, 1.2))
	var drone_vol := smoothstep(0.68, 1.32, speed_t) * 0.032 + burst_t * 0.012 + _player.slam_factor * 0.045
	var drone_freq := lerpf(64.0, 108.0, clampf(speed_t, 0.0, 1.3)) + _player.slam_factor * 38.0

	var inv_sr := 1.0 / _sample_rate
	var cap_drag := _player.wall_cap_drag

	for i in range(frames_avail):
		var white := randf_range(-1.0, 1.0)

		_lp_wind += (white - _lp_wind) * wind_cutoff
		var wind := _lp_wind * wind_vol

		_lp_scrape += (white - _lp_scrape) * (0.18 + cap_drag * 0.25)
		var scrape := (white - _lp_scrape) * scrape_drive

		var rail_snd := 0.0
		if rail_drive > 0.01:
			_rail_phase = fmod(_rail_phase + rail_freq * inv_sr, 1.0)
			var metallic := (sin(_rail_phase * TAU) * 0.55 + sin(_rail_phase * TAU * 2.73) * 0.45)
			rail_snd = (metallic * 0.09 + (white - _lp_scrape) * 0.11) * rail_drive

		var step_snd := 0.0
		if _step_env > 0.001 or _step_click_env > 0.001:
			_step_phase = fmod(_step_phase + _step_freq * inv_sr, 1.0)
			var thud := sin(_step_phase * TAU) * _step_env * 0.34
			_lp_step_noise += (white - _lp_step_noise) * 0.32
			var click := (white - _lp_step_noise) * _step_click_env * 0.24
			step_snd = thud + click
			_step_freq = maxf(48.0, _step_freq * 0.9965)
			_step_env *= 0.9942
			_step_click_env *= 0.9910

		_drone_phase = fmod(_drone_phase + drone_freq * inv_sr, 1.0)
		var drone := sin(_drone_phase * TAU) * drone_vol

		var ping := 0.0
		if _ping_env > 0.001:
			_ping_phase = fmod(_ping_phase + _ping_freq * inv_sr, 1.0)
			ping = (sin(_ping_phase * TAU) * 0.7 + sin(_ping_phase * TAU * 2.0) * 0.3) * _ping_env * 0.22
			_ping_env *= 0.9992

		var thump := 0.0
		if _thump_env > 0.001:
			_thump_phase = fmod(_thump_phase + _thump_freq * inv_sr, 1.0)
			thump = sin(_thump_phase * TAU) * _thump_env * 0.36
			_thump_freq = maxf(40.0, _thump_freq * 0.9986)
			_thump_env *= 0.9985

		var snap := 0.0
		if _gun_snap_env > 0.001:
			snap = (white - _lp_scrape) * _gun_snap_env * 0.28
			_gun_snap_env *= 0.986

		var chord := 0.0
		if _chord_env > 0.001:
			_chord_time += inv_sr
			_chord_p1 = fmod(_chord_p1 + 261.63 * inv_sr, 1.0)
			_chord_p2 = fmod(_chord_p2 + 329.63 * inv_sr, 1.0)
			_chord_p3 = fmod(_chord_p3 + 392.00 * inv_sr, 1.0)
			_chord_p4 = fmod(_chord_p4 + 587.33 * inv_sr, 1.0)
			var n1 := sin(_chord_p1 * TAU)
			var n2 := sin(_chord_p2 * TAU) if _chord_time > 0.06 else 0.0
			var n3 := sin(_chord_p3 * TAU) if _chord_time > 0.13 else 0.0
			var n4 := sin(_chord_p4 * TAU) if _chord_time > 0.21 else 0.0
			chord = (n1 * 0.32 + n2 * 0.28 + n3 * 0.26 + n4 * 0.24) * _chord_env * 0.34
			_chord_env *= 0.99982

		var sample := clampf(wind + scrape + rail_snd + step_snd + drone + ping + thump + snap + chord, -0.88, 0.88)
		_playback.push_frame(Vector2(sample, sample))
