class_name TutorialDirector
extends Node


const SFX_BAHM_1 := "res://assets/audio/tutorial/tutorial_bahm_1.ogg"
const SFX_BAHM_2 := "res://assets/audio/tutorial/tutorial_bahm_2.ogg"
const SFX_ALARM_LOOP := "res://assets/audio/tutorial/tutorial_alarm_loop.ogg"
const SIREN_CUT := 9.0
const SFX_NUMBERS := "res://assets/audio/tutorial/tutorial_numbers_eerie.ogg"
const SFX_PULSE := "res://assets/audio/tutorial/tutorial_weird_pulse.ogg"
const SFX_DRONE := "res://assets/audio/tutorial/tutorial_eerie_drone.ogg"
const RED_SPRITE_SHADER: Shader = preload("res://shaders/red_sprite_lightning.gdshader")
const MAT_DARK_CONCRETE: Material = preload("res://materials/dark_concrete.tres")
const MAT_HAZARD: Material = preload("res://materials/slide_hazard.tres")
const MAT_RUST_STEEL: Material = preload("res://materials/rust_steel.tres")

const GHOST_SCRIPT: Script = preload("res://scripts/ghost_player.gd")

const MUSIC_TIP_MS := 14000
const SPEEDRUN_ROOM_ORIGIN := Vector3(0.0, 10.0, -50.0)
const SPEEDRUN_SPAWN := Vector3(0.0, 10.0, -156.0)

const PERK_PROMPT_DEFS: Dictionary = {
	0: {
		"title": "PULL GRAPPLE",
		"body": "AIM AT THE ANCHOR AND HOLD [{PERK}] TO FLY THERE.",
		"key": "activate_perk",
	},
	2: {
		"title": "GREAT STOMP",
		"body": "PRESS [{PERK}] TO LAUNCH UP. IN THE AIR IT DIVES: LET GO JUST ABOVE THE GROUND TO SWOOP.",
		"key": "activate_perk",
	},
	8: {
		"title": "CONCRETE CONJURE",
		"body": "JUMP, PRESS [{PERK}] AND AIM. [{PERK}] AGAIN SWITCHES GROUND AND WALL.\n[{FIRE}] PLACES THE BLOCK.",
		"key": "activate_perk",
	},
}

const COL_BONE := Color(0.92, 0.91, 0.87, 1.0)
const COL_CRIMSON := Color(0.86, 0.24, 0.20, 1.0)
const COL_AMBER := Color(0.88, 0.66, 0.30, 1.0)
const COL_MUTED := Color(0.68, 0.66, 0.64, 0.92)

@export var player_path: NodePath
@export var intro_rail_path: NodePath
@export var hud_layer_path: NodePath
@export var intro_glide_speed: float = 19.0
@export var total_course_length_z: float = 1120.0
@export var skip_intro_for_quick_test: bool = false
@export var ending_shift: Vector3 = Vector3.ZERO
@export var void_profile: PackedVector2Array = PackedVector2Array()
@export var haze_z: PackedFloat32Array = PackedFloat32Array()
@export var haze_colors: PackedColorArray = PackedColorArray()
@export var haze_ranges: PackedVector2Array = PackedVector2Array()

var _player: PlayerController
var _intro_rail: GrindRail
var _hud_layer: CanvasLayer

var _overlay_layer: CanvasLayer
var _text_root: Control
var _texts_hidden_ms: int = 0
var _curtain: ColorRect
var _intro_holder: Control
var _intro_title: Label
var _intro_rule: ColorRect
var _intro_sub: Label

var _prompt_root: Control
var _prompt_panel: PanelContainer
var _prompt_title: Label
var _prompt_key_badge: Label
var _prompt_body: Label
var _prompt_bar_fill: ColorRect
var _prompt_time_lbl: Label
var _prompt_hint_lbl: Label
var _prompt_click_corner: PanelContainer
var _prompt_click_lbl: Label

var _perk_prompts_shown: Dictionary = {}
var _reload_prompt_shown: bool = false
var _draw_prompt_shown: bool = false
var _empty_prompt_shown: bool = false
var _first_gun_arena: String = ""
var _final_wave_rationed: String = ""

var _haze_mat: ShaderMaterial = null
var _haze_base := Color(0.48, 0.20, 0.17)
var _haze_top := Color(0.24, 0.10, 0.10)
var _haze_base_range := Vector2(42.0, 165.0)
var _haze_now := Color(0.48, 0.20, 0.17)
var _haze_range := Vector2(42.0, 165.0)
var _flash_now: float = 0.0
var _flash_dir := Vector3(0.0, 0.0, -1.0)

var _finish_root: Control
var _finish_title: Label
var _finish_sub: Label
var _finish_stats: Label
var _finish_speedrun_btn: Button

var _speedrun: bool = false
var _result_line: String = ""

var _intro_phase: int = 0
var _intro_t: float = 0.0
var _intro_active: bool = false
var _finish_active: bool = false
var _finish_t: float = 0.0
var _finish_shown: bool = false
var _finish_time_sec: float = 0.0
var _finish_peak_spd: float = 0.0

var _prompt_active: bool = false
var _prompt_toast_only: bool = false
var _music_tip: bool = false
var _prompt_start_ms: int = 0
var _prompt_dur_ms: int = 11000
var _prompt_slowmo_scale: float = 0.12
var _prompt_dismiss_action: String = ""
var _prompt_fade_t: float = 0.0
var _prompt_restoring: bool = false

var _bahm_player: AudioStreamPlayer
var _drone_player: AudioStreamPlayer
var _alarm_bed: AudioStreamPlayer
var _alarm_3d: AudioStreamPlayer3D
var _numbers_3d: AudioStreamPlayer3D
var _pulse_3d: AudioStreamPlayer3D
var _elapsed: float = 0.0
var _numbers_cd: float = 7.5
var _pulse_cd: float = 4.5
var _dread_level: float = 0.0

# Ambient red-sprite lightning system
var _sprite_pool: Array[Dictionary] = []
var _sprite_next_cd: float = 4.5
var _last_sprite_angle: float = 99.0
var _sun_light: DirectionalLight3D = null
var _sun_base_energy: float = 1.24
var _sun_base_color: Color = Color(1.0, 0.56, 0.42, 1.0)
var _thunder_player: AudioStreamPlayer = null
var _crack_player: AudioStreamPlayer = null
var _psx_crack_wav: AudioStreamWAV = null
var _psx_thunder_wav: AudioStreamWAV = null
var _psx_roar_wav: AudioStreamWAV = null
var _pending_thunders: Array[Dictionary] = []

# Ending cinematic rig & state
var _end_rig: Node3D = null
var _end_city_root: Node3D = null
var _end_city_mats: Array[ShaderMaterial] = []
var _end_city_reveal: Array[float] = [0.0, 0.0, 0.0]
var _end_monster_root: Node3D = null
var _end_monster_mat: StandardMaterial3D = null
var _end_sprite_mesh: MeshInstance3D = null
var _end_sprite_mat: ShaderMaterial = null
var _end_beam: Node3D = null
var _end_beam_base_pos: Vector3 = Vector3.ZERO
var _end_beam_vel_y: float = 0.0
var _end_cable_top: MeshInstance3D = null
var _end_cable_bot: MeshInstance3D = null
var _end_pipes: Array[Dictionary] = []
var _end_roar_rings: Array[Dictionary] = []
var _end_final_rail: Node3D = null
var _end_sfx_players: Array[AudioStreamPlayer] = []
var _fade_buses: Dictionary = {}
var _scene_hushed: bool = false
var _end_strike_fired: bool = false
var _end_roar_fired: bool = false
var _end_snap_fired: bool = false
var _end_impact_fired: bool = false
var _end_fall_t: float = 0.0
var _end_hold_pos: Vector3 = Vector3.ZERO
var _end_start_yaw: float = 0.0
var _end_start_pitch: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"tutorial_director")

	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController

	if intro_rail_path != NodePath():
		_intro_rail = get_node_or_null(intro_rail_path) as GrindRail
	if _intro_rail == null:
		_intro_rail = get_tree().root.find_child("IntroRail", true, false) as GrindRail

	if hud_layer_path != NodePath():
		_hud_layer = get_node_or_null(hud_layer_path) as CanvasLayer
	if _hud_layer == null:
		_hud_layer = get_tree().root.find_child("HUDLayer", true, false) as CanvasLayer

	_build_overlay_ui()
	_setup_eerie_audio()
	if _player != null:
		if not _player.perk_collected.is_connected(_on_perk_collected):
			_player.perk_collected.connect(_on_perk_collected)
	call_deferred("_setup_tutorial_enhancements")
	call_deferred("_begin_sequence")


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_restore_scene_audio()
	if _player != null and is_instance_valid(_player):
		_player.tutorial_slowmo_active = false
		_player.intro_locked = false
		_player.intro_rail_audio_mix = 1.0
		_player.tutorial_completed_lock = false
		_player.cutscene_hold_player = false
	for p in [_bahm_player, _drone_player, _alarm_bed, _thunder_player, _crack_player]:
		if p != null and is_instance_valid(p):
			p.stop()
			p.stream = null
	for ep in _end_sfx_players:
		if ep != null and is_instance_valid(ep):
			ep.stop()
			ep.stream = null
	_end_sfx_players.clear()
	for p3 in [_alarm_3d, _numbers_3d, _pulse_3d]:
		if p3 != null and is_instance_valid(p3):
			p3.stop()
			p3.stream = null


func _load_audio(path: String, looping: bool = false) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st := ResourceLoader.load(path) as AudioStream
	if st != null and looping and st is AudioStreamOggVorbis:
		var dup := st.duplicate() as AudioStreamOggVorbis
		dup.loop = true
		return dup
	return st


func _setup_eerie_audio() -> void:
	_bahm_player = AudioStreamPlayer.new()
	_bahm_player.bus = &"Master"
	_bahm_player.volume_db = -1.5
	add_child(_bahm_player)

	_drone_player = AudioStreamPlayer.new()
	_drone_player.bus = &"Ambience"
	_drone_player.volume_db = -13.0
	_drone_player.stream = _load_audio(SFX_DRONE, true)
	add_child(_drone_player)
	if _drone_player.stream != null:
		_drone_player.play()

	_alarm_bed = AudioStreamPlayer.new()
	_alarm_bed.bus = &"Ambience"
	_alarm_bed.volume_db = -26.0 - SIREN_CUT
	_alarm_bed.pitch_scale = 0.85
	_alarm_bed.stream = _load_audio(SFX_ALARM_LOOP, true)
	add_child(_alarm_bed)
	if _alarm_bed.stream != null:
		_alarm_bed.play()

	_alarm_3d = AudioStreamPlayer3D.new()
	_alarm_3d.name = "PursuingAlarm3D"
	_alarm_3d.bus = &"SFX_World"
	_alarm_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_alarm_3d.unit_size = 54.0
	_alarm_3d.max_distance = 320.0
	_alarm_3d.max_db = 6.0 - SIREN_CUT
	_alarm_3d.volume_db = -12.0 - SIREN_CUT
	_alarm_3d.pitch_scale = 0.86
	_alarm_3d.stream = _load_audio(SFX_ALARM_LOOP, true)
	add_child(_alarm_3d)
	if _alarm_3d.stream != null:
		_alarm_3d.play()

	_numbers_3d = AudioStreamPlayer3D.new()
	_numbers_3d.name = "GhostNumbersStation3D"
	_numbers_3d.bus = &"Ambience"
	_numbers_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_numbers_3d.unit_size = 44.0
	_numbers_3d.max_distance = 240.0
	_numbers_3d.volume_db = -7.0
	_numbers_3d.stream = _load_audio(SFX_NUMBERS, false)
	add_child(_numbers_3d)

	_pulse_3d = AudioStreamPlayer3D.new()
	_pulse_3d.name = "StructureKlaxonPulse3D"
	_pulse_3d.bus = &"SFX_World"
	_pulse_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_pulse_3d.unit_size = 58.0
	_pulse_3d.max_distance = 320.0
	_pulse_3d.max_db = 5.0
	_pulse_3d.volume_db = -7.0
	_pulse_3d.stream = _load_audio(SFX_PULSE, false)
	add_child(_pulse_3d)

	_thunder_player = AudioStreamPlayer.new()
	_thunder_player.bus = &"Out_Sky"
	_thunder_player.volume_db = -1.5
	add_child(_thunder_player)

	_crack_player = AudioStreamPlayer.new()
	_crack_player.bus = &"Out_Sky"
	_crack_player.volume_db = -2.5
	add_child(_crack_player)

	_psx_crack_wav = _build_psx_crack_wav()
	_psx_thunder_wav = _build_psx_thunder_wav()
	_psx_roar_wav = _build_psx_roar_wav()


func _build_psx_crack_wav() -> AudioStreamWAV:
	# Realistic broadband atmospheric lightning bolt crack + ragged electrical discharge (22050 Hz, 16-bit PCM)
	var rate := 22050
	var dur := 0.72
	var samples := int(rate * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44019
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var prev := 0.0
	for i in range(samples):
		var t := float(i) / float(rate)
		# Multi-stroke stepped leader crackle + sharp atmospheric shockwave pop
		var main_pop := exp(-t * 14.5) * 1.05
		var s2 := exp(-pow((t - 0.065) * 38.0, 2.0)) * 0.78
		var s3 := exp(-pow((t - 0.14) * 26.0, 2.0)) * 0.62
		var s4 := exp(-pow((t - 0.25) * 18.0, 2.0)) * 0.44
		var tail := exp(-t * 4.8) * 0.36
		var env := main_pop + s2 + s3 + s4 + tail
		var w := rng.randf_range(-1.0, 1.0)
		# Pink-ish natural atmospheric noise (3-pole filter) + crisp high-freq snap transient
		b0 = 0.996 * b0 + w * 0.055
		b1 = 0.960 * b1 + w * 0.11
		b2 = 0.780 * b2 + w * 0.24
		var pink := (b0 + b1 + b2) * 1.45
		var hp := (w - prev) * 0.45 * exp(-t * 11.0)
		prev = w
		# Natural stochastic crackle spikes along the bolt channel
		var spike := 1.0 + (1.35 if rng.randf() < 0.014 else 0.0)
		var s := clampf(tanh((pink + hp) * env * spike * 1.25), -1.0, 1.0)
		var v := clampi(int(roundf(s * 32767.0)), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _build_psx_thunder_wav() -> AudioStreamWAV:
	# Realistic deep rolling canyon thunder with natural acoustic pressure reflections (22050 Hz, 16-bit PCM)
	var rate := 22050
	var dur := 3.1
	var samples := int(rate * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 88213
	var lp1 := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	var mid1 := 0.0
	for i in range(samples):
		var t := float(i) / float(rate)
		var attack := clampf(t / 0.045, 0.0, 1.0)
		# Realistic rolling thunder peaks (initial boom + 3 delayed canyon echoes)
		var boom0 := exp(-t * 1.35) * 0.95
		var echo1 := exp(-pow((t - 0.34) * 3.8, 2.0)) * 0.72
		var echo2 := exp(-pow((t - 0.88) * 2.4, 2.0)) * 0.58
		var echo3 := exp(-pow((t - 1.55) * 1.7, 2.0)) * 0.38
		var env := attack * (boom0 + echo1 + echo2 + echo3) * clampf((dur - t) / 0.55, 0.0, 1.0)
		var w := rng.randf_range(-1.0, 1.0)
		# Deep brownian pressure rumble (20-160 Hz) + distant mid-band roar (160-500 Hz)
		lp1 = lerpf(lp1, w, 0.022)
		lp2 = lerpf(lp2, lp1, 0.030)
		lp3 = lerpf(lp3, lp2, 0.045)
		mid1 = lerpf(mid1, w, 0.14)
		var rumble := lp3 * 14.5 + (mid1 - lp1) * 1.35 * exp(-t * 1.9)
		var s := clampf(tanh(rumble * env * 1.35), -1.0, 1.0)
		var v := clampi(int(roundf(s * 32767.0)), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _build_psx_roar_wav() -> AudioStreamWAV:
	# Colossal cavernous brutalist eldritch horn-roar (3.4s, 22050 Hz 16-bit PCM):
	# deep dissonant sub-brass + breathy low-passed guttural roar + rolling canyon reverb echoes
	var rate := 22050
	var dur := 3.4
	var samples := int(rate * dur)
	var buf: Array[float] = []
	buf.resize(samples)
	var rng := RandomNumberGenerator.new()
	rng.seed = 66619
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var ph_sub := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(samples):
		var t := float(i) / float(rate)
		var p := t / dur
		var attack := pow(clampf(t / 0.34, 0.0, 1.0), 1.4)
		var release := clampf((dur - t) / 1.05, 0.0, 1.0)
		var breath := 0.84 + 0.16 * sin(t * 11.5)
		var env := attack * release * breath
		# Menacing downward megastructure-horn pitch glide (74 Hz -> 31 Hz) with organic vocal tremor
		var f0 := lerpf(74.0, 31.0, pow(p, 0.58)) + sin(t * 15.0) * 2.1 + sin(t * 6.3) * 1.4
		ph_sub += ((f0 * 0.5) / float(rate)) * TAU
		ph1 += (f0 / float(rate)) * TAU
		ph2 += ((f0 * 1.414) / float(rate)) * TAU  # tritone dissonance
		ph3 += ((f0 * 2.02) / float(rate)) * TAU
		var brass := sin(ph_sub) * 0.55 + sin(ph1) * 0.50 + sin(ph2) * 0.28 + sin(ph3) * 0.16
		brass = tanh(brass * 2.1)
		# Deep cavernous filtered wind/throat roar
		var n := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.055)
		lp2 = lerpf(lp2, lp1, 0.045)
		var throat := (lp1 * 0.45 + lp2 * 1.85) * (0.65 + 0.35 * sin(t * 19.0))
		buf[i] = (brass * 0.62 + throat * 0.58) * env
	# Multi-tap canyon reverb so the roar sounds genuinely 2 km away echoing between Soviet towers!
	var delays: Array[int] = [int(0.16 * rate), int(0.37 * rate), int(0.68 * rate)]
	var gains: Array[float] = [0.34, 0.22, 0.13]
	var data := PackedByteArray()
	data.resize(samples * 2)
	var prev_out := 0.0
	for i in range(samples):
		var s: float = buf[i]
		for di in range(delays.size()):
			var idx: int = i - delays[di]
			if idx >= 0:
				s += buf[idx] * gains[di]
		# Gentle warm low-pass rolloff so it blends darkly into the crimson ambience
		prev_out = lerpf(prev_out, s, 0.42)
		var clamped := clampf(tanh(prev_out * 1.15) * 0.92, -1.0, 1.0)
		var iv := int(round(clamped * 32767.0))
		data[i * 2] = iv & 0xFF
		data[i * 2 + 1] = (iv >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _build_overlay_ui() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 25
	_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay_layer)

	_curtain = ColorRect.new()
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.015, 0.012, 0.014, 1.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_curtain)

	_text_root = Control.new()
	_text_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_text_root)

	_intro_holder = Control.new()
	_intro_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_root.add_child(_intro_holder)

	var intro_center := CenterContainer.new()
	intro_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_holder.add_child(intro_center)

	var intro_vb := VBoxContainer.new()
	intro_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_vb.add_theme_constant_override(&"separation", 16)
	intro_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_center.add_child(intro_vb)

	_intro_title = Label.new()
	_intro_title.text = "RESIDENTIAL AREA"
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_intro_title.add_theme_font_size_override(&"font_size", 74)
	_intro_title.add_theme_color_override(&"font_color", COL_BONE)
	_intro_title.modulate.a = 0.0
	intro_vb.add_child(_intro_title)

	_intro_rule = ColorRect.new()
	_intro_rule.custom_minimum_size = Vector2(680.0, 4.0)
	_intro_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_intro_rule.color = COL_CRIMSON
	_intro_rule.modulate.a = 0.0
	intro_vb.add_child(_intro_rule)

	_intro_sub = Label.new()
	_intro_sub.text = "2137 KM FROM THE MINISTRY"
	_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_sub.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_intro_sub.add_theme_font_size_override(&"font_size", 34)
	_intro_sub.add_theme_color_override(&"font_color", COL_CRIMSON)
	_intro_sub.modulate.a = 0.0
	intro_vb.add_child(_intro_sub)

	_build_prompt_ui()
	_build_finish_ui()


func _build_prompt_ui() -> void:
	_prompt_root = Control.new()
	_prompt_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_prompt_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_root.visible = false
	_text_root.add_child(_prompt_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -238.0
	margin.offset_bottom = -38.0
	margin.add_theme_constant_override(&"margin_left", 40)
	margin.add_theme_constant_override(&"margin_right", 40)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_root.add_child(margin)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.custom_minimum_size = Vector2(580.0, 0.0)
	_prompt_panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.05, 0.048, 0.055, 0.94), COL_CRIMSON, 18))
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_prompt_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 9)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override(&"separation", 12)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)

	_prompt_title = Label.new()
	_prompt_title.text = "TUTORIAL"
	_prompt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_prompt_title.add_theme_font_size_override(&"font_size", 18)
	_prompt_title.add_theme_color_override(&"font_color", COL_AMBER)
	hdr.add_child(_prompt_title)

	_prompt_key_badge = Label.new()
	_prompt_key_badge.text = "[SPACE]"
	_prompt_key_badge.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_prompt_key_badge.add_theme_font_size_override(&"font_size", 15)
	_prompt_key_badge.add_theme_color_override(&"font_color", COL_BONE)
	hdr.add_child(_prompt_key_badge)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.78)
	vb.add_child(rule)

	_prompt_body = Label.new()
	_prompt_body.text = ""
	_prompt_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_body.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_prompt_body.add_theme_font_size_override(&"font_size", 16)
	_prompt_body.add_theme_color_override(&"font_color", COL_BONE)
	vb.add_child(_prompt_body)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0.0, 6.0)
	bar_bg.color = Color(0.18, 0.14, 0.15, 0.92)
	vb.add_child(bar_bg)

	_prompt_bar_fill = ColorRect.new()
	_prompt_bar_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_prompt_bar_fill.anchor_right = 1.0
	_prompt_bar_fill.color = COL_AMBER
	bar_bg.add_child(_prompt_bar_fill)

	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(foot)

	_prompt_time_lbl = Label.new()
	_prompt_time_lbl.text = "SLOW-MO 5.0S"
	_prompt_time_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_time_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_prompt_time_lbl.add_theme_font_size_override(&"font_size", 10)
	_prompt_time_lbl.add_theme_color_override(&"font_color", COL_CRIMSON)
	foot.add_child(_prompt_time_lbl)

	_prompt_hint_lbl = Label.new()
	_prompt_hint_lbl.text = ""
	_prompt_hint_lbl.visible = false
	foot.add_child(_prompt_hint_lbl)

	_prompt_click_corner = PanelContainer.new()
	_prompt_click_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_click_corner.anchor_left = 0.0
	_prompt_click_corner.anchor_right = 0.0
	_prompt_click_corner.anchor_top = 0.0
	_prompt_click_corner.anchor_bottom = 0.0
	_prompt_click_corner.offset_left = 24.0
	_prompt_click_corner.offset_right = 232.0
	_prompt_click_corner.offset_top = 20.0
	_prompt_click_corner.offset_bottom = 60.0
	_prompt_click_corner.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.06, 0.05, 0.055, 0.94), COL_AMBER, 10))
	_prompt_root.add_child(_prompt_click_corner)

	_prompt_click_lbl = Label.new()
	_prompt_click_lbl.text = "CLICK TO SKIP"
	_prompt_click_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_click_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_click_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_prompt_click_lbl.add_theme_font_size_override(&"font_size", 15)
	_prompt_click_lbl.add_theme_color_override(&"font_color", COL_AMBER)
	_prompt_click_corner.add_child(_prompt_click_lbl)


func _build_finish_ui() -> void:
	_finish_root = Control.new()
	_finish_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_finish_root.visible = false
	_text_root.add_child(_finish_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_root.add_child(center)

	var card := RationCard.make(RationCard.GREEN, "0021370", 26.0, 5, 0, 1)
	card.custom_minimum_size = Vector2(830.0, 0.0)
	card.fold_at = 0.645
	card.pen_goods = {0: &"tick", 1: &"tick", 2: &"cross"}
	center.add_child(card)
	_finish_root.visibility_changed.connect(func() -> void:
		if _finish_root.visible:
			card.slam_stamp(RationCard.STAMP_DONE, Vector2(0.70, 0.56), -0.14, Color(RationCard.RED, 0.80), 1.1, true)
	)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 14)
	card.add_child(vb)

	_finish_title = RationCard.make_text("LEVEL COMPLETED", 40)
	vb.add_child(_finish_title)
	vb.add_child(RationCard.make_rule())
	_finish_sub = RationCard.make_text("RESIDENTIAL AREA  //  2137 KM FROM THE MINISTRY", 14, RationCard.BLUE, false)
	vb.add_child(_finish_sub)
	_finish_stats = RationCard.make_text("", 16, RationCard.GREEN)
	_finish_stats.custom_minimum_size = Vector2(0.0, 48.0)
	vb.add_child(_finish_stats)
	var signed := RationCard.make_form_line("PODPIS", RationCard.OWNER_SIGN)
	signed.custom_minimum_size.x = 330.0
	signed.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(signed)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override(&"separation", 12)
	vb.add_child(btn_row)

	_finish_speedrun_btn = Button.new()
	_finish_speedrun_btn.text = "SPEEDRUN"
	_finish_speedrun_btn.custom_minimum_size = Vector2(190.0, 44.0)
	GameSettings.style_pixel_button(_finish_speedrun_btn, 15, RationCard.OCHRE)
	_finish_speedrun_btn.pressed.connect(func() -> void: GameSettings.start_story_speedrun(get_level_id()))
	btn_row.add_child(_finish_speedrun_btn)

	var btn_next := Button.new()
	btn_next.text = "NEXT LEVEL"
	btn_next.custom_minimum_size = Vector2(200.0, 44.0)
	GameSettings.style_pixel_button(btn_next, 15, RationCard.GREEN)
	btn_next.pressed.connect(func() -> void: GameSettings.load_next_map(get_level_id()))
	btn_next.visible = not GameSettings.get_next_story_level(get_level_id()).is_empty()
	btn_row.add_child(btn_next)

	var btn_menu := Button.new()
	btn_menu.text = "MAIN MENU"
	btn_menu.custom_minimum_size = Vector2(200.0, 44.0)
	GameSettings.style_pixel_button(btn_menu, 15, RationCard.INK)
	btn_menu.pressed.connect(func() -> void: GameSettings.return_to_main_menu())
	btn_row.add_child(btn_menu)


func get_level_id() -> String:
	return "tutorial"


func _get_perk_prompts() -> Dictionary:
	return PERK_PROMPT_DEFS


func _get_speedrun_room_origin() -> Vector3:
	return SPEEDRUN_ROOM_ORIGIN


func _get_speedrun_spawn() -> Vector3:
	return SPEEDRUN_SPAWN


func cancel_intro_for_teleport() -> void:
	if not _intro_active:
		return
	_intro_active = false
	if _curtain != null:
		_curtain.color.a = 0.0
		_curtain.visible = false
	if _intro_holder != null:
		_intro_holder.visible = false
	if _hud_layer != null:
		_hud_layer.visible = true
	if _player != null and is_instance_valid(_player):
		_player.intro_locked = false
		_player._detach_rail()


func _assign_record_id(record_id: int) -> void:
	_player.active_course_id = record_id
	_player.course_best_time = GameSettings.get_best_time(record_id)
	for n in get_tree().current_scene.find_children("*", "Area3D", true, false):
		var gate := n as CheckpointGate
		if gate != null:
			gate.course_id = record_id


func _begin_speedrun() -> void:
	_speedrun = true
	_curtain.color.a = 0.0
	_curtain.visible = false
	_intro_holder.visible = false
	if _hud_layer != null:
		_hud_layer.visible = true
	if _intro_rail != null:
		_intro_rail.remove_from_group(&"grind_rails")
		_intro_rail.queue_free()
		_intro_rail = null

	var builder := get_tree().current_scene.find_child("BrutalistWorld", true, false) as BrutalistWorldBuilder
	if builder != null:
		builder.build_runtime_start_room(_get_speedrun_room_origin(), GameSettings.get_speedrun_record_id(get_level_id()), _player.total_checkpoints, String(GameSettings.get_map_info(get_level_id())["name"]))
	_assign_record_id(GameSettings.get_speedrun_record_id(get_level_id()))

	_player.intro_locked = false
	_player.single_map_mode = true
	_player.current_checkpoint = -1
	_player.course_active = false
	_player.course_timer = 0.0
	_player.current_zone = String(GameSettings.get_map_info(get_level_id())["name"])
	var spawn := Transform3D(Basis.IDENTITY, _get_speedrun_spawn())
	_player.active_respawn = spawn
	_player.global_transform = spawn
	_player.velocity = Vector3.ZERO

	var ghost := GHOST_SCRIPT.new() as GhostPlayer
	ghost.name = "GhostPlayer"
	ghost.course_id = GameSettings.get_speedrun_record_id(get_level_id())
	get_tree().current_scene.add_child(ghost)
	if not GameSettings.music_tip_seen:
		get_tree().create_timer(0.8).timeout.connect(_show_music_tip)


func _show_music_tip() -> void:
	if _player == null or _player.is_dead or _player.course_active or _finish_active:
		return
	GameSettings.music_tip_seen = true
	GameSettings.save_settings()
	_music_tip = true
	_prompt_active = true
	_prompt_restoring = false
	_prompt_fade_t = 0.0
	_prompt_start_ms = Time.get_ticks_msec()
	_prompt_dur_ms = MUSIC_TIP_MS
	_prompt_slowmo_scale = 1.0
	_prompt_dismiss_action = "open_cassette"
	_prompt_title.text = "PLAY SOME MUSIC"
	_prompt_body.text = _resolve_keybinds("SPEEDRUN MODE HAS A CASSETTE PLAYER. PRESS [{CASSETTE}] AND PICK A TAPE.")
	_prompt_key_badge.text = _format_key_badge("open_cassette")
	_prompt_key_badge.visible = true
	_prompt_time_lbl.text = ""
	_prompt_bar_fill.anchor_right = 1.0
	_prompt_root.visible = true
	_prompt_root.modulate.a = 1.0
	GameSettings.play_ui_click(0.76)


func _begin_sequence() -> void:
	if _player == null:
		return
	if _player.quick_test_active or skip_intro_for_quick_test:
		_curtain.color.a = 0.0
		_curtain.visible = false
		_intro_holder.visible = false
		_player.intro_locked = false
		if _hud_layer != null:
			_hud_layer.visible = true
		return

	if GameSettings.is_story_speedrun(get_level_id()):
		_begin_speedrun()
		return

	_intro_active = true
	_intro_phase = 0
	_intro_t = 0.0
	_curtain.visible = true
	_curtain.color.a = 1.0
	_intro_holder.visible = true
	_intro_title.modulate.a = 0.0
	_intro_rule.modulate.a = 0.0
	_intro_sub.modulate.a = 0.0

	_player.intro_locked = true
	_player.intro_rail_audio_mix = 0.0
	_player.single_map_mode = true
	_assign_record_id(GameSettings.get_story_record_id(get_level_id()))
	_player.run_untimed = true
	_player.current_checkpoint = 0
	_player.course_active = false
	_player.course_timer = 0.0
	_player.current_zone = "RESIDENTIAL AREA"
	if _hud_layer != null:
		_hud_layer.visible = false

	if _intro_rail != null:
		_player.start_intro_rail_glide(_intro_rail, 10.5, 2.0)
		var deck_respawn := Transform3D(Basis.IDENTITY, _intro_rail.sample_world_pos(_intro_rail.get_rail_length()) + Vector3(0.0, 1.2, -3.5))
		_player.active_respawn = deck_respawn


func is_finish_shown() -> bool:
	return _finish_shown


func set_texts_hidden(hidden: bool) -> void:
	if _text_root == null or _text_root.visible != hidden:
		return
	_text_root.visible = not hidden
	if hidden:
		_texts_hidden_ms = Time.get_ticks_msec()
		return
	if _prompt_active:
		_prompt_start_ms += Time.get_ticks_msec() - _texts_hidden_ms
		Engine.time_scale = _prompt_slowmo_scale


func _fade_scene_audio(amount: float) -> void:
	if _scene_hushed:
		return
	var left := 1.0 - clampf(amount, 0.0, 1.0)
	var drop := linear_to_db(maxf(left, 0.0001))
	for idx in range(1, AudioServer.bus_count):
		var bus_name := StringName(AudioServer.get_bus_name(idx))
		if not _fade_buses.has(bus_name):
			_fade_buses[bus_name] = AudioServer.get_bus_volume_db(idx)
		AudioServer.set_bus_volume_db(idx, float(_fade_buses[bus_name]) + drop)
	for p: AudioStreamPlayer in _end_sfx_players + ([_thunder_player, _crack_player, _bahm_player] as Array[AudioStreamPlayer]):
		if p == null or not is_instance_valid(p):
			continue
		if not p.has_meta(&"full_db"):
			p.set_meta(&"full_db", p.volume_db)
		p.volume_db = float(p.get_meta(&"full_db")) + drop
	if left <= 0.0:
		_hush_scene()


func _hush_scene() -> void:
	_scene_hushed = true
	for idx in range(1, AudioServer.bus_count):
		AudioServer.set_bus_mute(idx, true)
	var level: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for voice in level.find_children("*", kind, true, false):
			voice.call(&"stop")


func _restore_scene_audio() -> void:
	if _fade_buses.is_empty():
		return
	_scene_hushed = false
	for idx in range(1, AudioServer.bus_count):
		AudioServer.set_bus_mute(idx, false)
	for bus_name: StringName in _fade_buses:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx != -1:
			AudioServer.set_bus_volume_db(idx, float(_fade_buses[bus_name]))
	_fade_buses.clear()
	GameSettings.apply_audio_volumes()


func _play_bahm(path: String, vol_db: float) -> void:
	if _bahm_player == null:
		return
	var st := _load_audio(path, false)
	if st != null:
		_bahm_player.stream = st
		_bahm_player.volume_db = vol_db
		_bahm_player.set_meta(&"full_db", vol_db)
		_bahm_player.pitch_scale = 1.0
		_bahm_player.play()


func _format_key_badge(action_spec: String) -> String:
	var s := action_spec.strip_edges()
	if s.is_empty():
		return ""
	if s.begins_with("RAW:"):
		return "[%s]" % s.substr(4).strip_edges()
	if s.contains("+"):
		var parts := s.split("+")
		var out_p: PackedStringArray = PackedStringArray()
		for pt in parts:
			var tr := pt.strip_edges()
			if tr.begins_with("RAW:"):
				out_p.append(tr.substr(4).strip_edges())
			else:
				out_p.append(GameSettings.get_action_bind_label(tr))
		return "[%s]" % " + ".join(out_p)
	return "[%s]" % GameSettings.get_action_bind_label(s)


func _resolve_keybinds(text: String) -> String:
	var out := text
	var map := {
		"{SLIDE}": GameSettings.get_action_bind_label("slide"),
		"{JUMP}": GameSettings.get_action_bind_label("jump"),
		"{GRAPPLE}": GameSettings.get_action_bind_label("grapple_tether"),
		"{PERK}": GameSettings.get_action_bind_label("activate_perk"),
		"{FIRE}": GameSettings.get_action_bind_label("use_perk"),
		"{SWITCH}": GameSettings.get_action_bind_label("perk_next"),
		"{THROW}": GameSettings.get_action_bind_label("throw_weapon"),
		"{STRAFE_R}": GameSettings.get_action_bind_label("move_right"),
		"{STRAFE_L}": GameSettings.get_action_bind_label("move_left"),
		"{KICK}": GameSettings.get_action_bind_label("melee_kick"),
		"{RESTART}": GameSettings.get_action_bind_label("restart"),
		"{CASSETTE}": GameSettings.get_action_bind_label("open_cassette"),
	}
	for tok in map.keys():
		if out.contains(tok):
			out = out.replace(tok, String(map[tok]))
	return out


func _on_perk_collected(perk_type: int, _perk_name: String, _perk_sub: String, _perk_color: Color, slot_index: int) -> void:
	if _player == null or _intro_active or _finish_active:
		return
	if _is_in_sealed_arena():
		_ration_collected_gun(slot_index)
		return
	if not _draw_prompt_shown and _is_near_open_shootout():
		_draw_prompt_shown = true
		show_slowmo_prompt("tut_draw", "DRAW YOUR GUN", "CLICK [{FIRE}] TO DRAW, THEN HOLD IT TO FIRE.\nEVERY GUN IS ALSO A PERK. [{PERK}] SPENDS BOTH.", "use_perk")
		return
	if _perk_prompts_shown.has(perk_type):
		return
	if not _get_perk_prompts().has(perk_type):
		return
	_perk_prompts_shown[perk_type] = true
	var d: Dictionary = _get_perk_prompts()[perk_type]
	show_slowmo_prompt(
		"tut_perk_collect_%d" % perk_type,
		String(d["title"]),
		String(d["body"]),
		String(d["key"]),
		"",
		14.0,
		0.08,
		true
	)


func _get_sealed_arena() -> WaveArena:
	for n in get_tree().get_nodes_in_group(&"wave_arenas"):
		var wa := n as WaveArena
		if wa != null and wa.seals_arena and wa.is_running():
			return wa
	return null


func _is_in_sealed_arena() -> bool:
	return _get_sealed_arena() != null


func _ration_collected_gun(slot_index: int) -> void:
	if _empty_prompt_shown or _speedrun:
		return
	var wa := _get_sealed_arena()
	if _first_gun_arena.is_empty():
		_first_gun_arena = wa.arena_id
	var slot: Dictionary = _player.perks[slot_index]
	slot["reloads_left"] = mini(int(slot["reloads_left"]), 1)
	slot["max_reloads"] = slot["reloads_left"]
	if wa.is_final_wave():
		_final_wave_rationed = ""


func _ration_final_wave() -> void:
	if _empty_prompt_shown or _speedrun or _player.perks.is_empty() or _player.reload_active:
		return
	var wa := _get_sealed_arena()
	if wa == null or not wa.is_final_wave():
		_final_wave_rationed = ""
		return
	if _final_wave_rationed == wa.arena_id:
		return
	_final_wave_rationed = wa.arena_id
	var slot: Dictionary = _player.perks[clampi(_player.active_perk_index, 0, _player.perks.size() - 1)]
	slot["reloads_left"] = 0
	slot["max_reloads"] = 0
	slot["ammo"] = mini(int(slot["ammo"]), 8 if wa.arena_id == _first_gun_arena else 2)
	_player.kinetic_event.emit("LAST ROUNDS", 0.0, 0.45, _player.global_position)


func _check_empty_prompt() -> void:
	if _empty_prompt_shown or _speedrun or _player.perks.is_empty() or _player.reload_active or not _is_in_sealed_arena():
		return
	var slot: Dictionary = _player.perks[clampi(_player.active_perk_index, 0, _player.perks.size() - 1)]
	if int(slot["ammo"]) > 0 or int(slot["reloads_left"]) > 0:
		return
	_empty_prompt_shown = true
	show_slowmo_prompt("tut_empty", "OUT OF AMMO", "PRESS [{THROW}] TO THROW THE GUN AT AN ENEMY.\nA NEW ONE WAITS UNDER THE LIGHT BEAM.", "throw_weapon")


func _is_near_open_shootout() -> bool:
	for n in get_tree().get_nodes_in_group(&"wave_arenas"):
		var wa := n as WaveArena
		if wa != null and not wa.seals_arena and not wa.is_completed() and wa.global_position.distance_to(_player.global_position) < 24.0:
			return true
	return false


func _get_void_y(z: float) -> float:
	for step in void_profile:
		if z >= step.x:
			return step.y
	return void_profile[void_profile.size() - 1].y if not void_profile.is_empty() else -52.0


func _check_reload_prompt() -> void:
	if _reload_prompt_shown or _player.perks.is_empty() or _player.reload_active or not _is_in_sealed_arena():
		return
	var slot: Dictionary = _player.perks[clampi(_player.active_perk_index, 0, _player.perks.size() - 1)]
	if not bool(slot["gun_drawn"]) or int(slot["ammo"]) > 0 or int(slot["reloads_left"]) <= 0:
		return
	_reload_prompt_shown = true
	show_slowmo_prompt("tut_reload", "RELOAD", "CLICK [{FIRE}], THEN MOVE THE MOUSE ALONG THE ARROWS.", "use_perk")


func _setup_tutorial_enhancements() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var custom_lvl := root.find_child("CustomLevel", true, false) as Node3D
	if custom_lvl == null:
		return

	_sun_light = root.find_child("SunLight", true, false) as DirectionalLight3D
	if _sun_light != null:
		_sun_base_energy = _sun_light.light_energy
		_sun_base_color = _sun_light.light_color
	_end_final_rail = custom_lvl.get_node_or_null("FinalEscapeRail") as Node3D
	if _player != null and _player.camera != null:
		_player.camera.far = 5200.0

	# Clear any AutoBackgroundSkyline buildings in front of the ending horizon sightline so nothing blocks the monster/animation!
	_clear_ending_sightline(root)

	_setup_red_sprite_lightning(root)
	_setup_haze()
	_setup_ending_setpiece(custom_lvl)


func _setup_haze() -> void:
	if _player == null or _player._psx_fog_mat == null or haze_z.is_empty():
		return
	_player.sync_psx_fog_to_world_env()
	_haze_mat = _player._psx_fog_mat
	_haze_base = _haze_mat.get_shader_parameter(&"fog_color")
	_haze_top = _haze_mat.get_shader_parameter(&"sky_top_color")
	_haze_base_range = Vector2(_haze_mat.get_shader_parameter(&"fog_start"), _haze_mat.get_shader_parameter(&"fog_end"))
	_haze_now = _haze_base
	_haze_range = _haze_base_range


func _update_haze(real_dt: float) -> void:
	if _haze_mat == null or _player == null or not is_instance_valid(_player):
		return
	var tint := Color.WHITE
	var span := Vector2.ONE
	if not _finish_active:
		for i in haze_z.size():
			if _player.global_position.z >= haze_z[i]:
				tint = haze_colors[i]
				span = haze_ranges[i]
				break
	var k := clampf(real_dt * 1.3, 0.0, 1.0)
	_haze_now = _haze_now.lerp(_haze_base * tint, k)
	_haze_range = _haze_range.lerp(_haze_base_range * span, k)
	var ratio := Color(_haze_now.r / _haze_base.r, _haze_now.g / _haze_base.g, _haze_now.b / _haze_base.b)
	_haze_mat.set_shader_parameter(&"fog_color", _haze_now)
	_haze_mat.set_shader_parameter(&"sky_top_color", _haze_top * ratio)
	_haze_mat.set_shader_parameter(&"fog_start", _haze_range.x)
	_haze_mat.set_shader_parameter(&"fog_end", _haze_range.y)
	_haze_mat.set_shader_parameter(&"ghost", 0.0 if _finish_active else 0.52)
	_haze_mat.set_shader_parameter(&"flash", 0.0 if _finish_active else _flash_now)
	_haze_mat.set_shader_parameter(&"flash_dir", _flash_dir)


func _clear_ending_sightline(parent: Node) -> void:
	for child in parent.get_children():
		if child is Node3D:
			var n3 := child as Node3D
			var nm := n3.name
			var is_bg := nm.begins_with("EndlessSkyBlock") or nm.begins_with("EndlessPanelkaWall") or nm.begins_with("ImpossibleStack") or nm.begins_with("VoidCoreMonolith") or nm.begins_with("InvertedPanelkaSpire")
			if is_bg and n3.global_position.z < -1515.0 + ending_shift.z:
				n3.visible = false
				continue
		if child.get_child_count() > 0:
			_clear_ending_sightline(child)


func _setup_red_sprite_lightning(scene_root: Node) -> void:
	_sprite_pool.clear()
	for i in range(3):
		var mi := MeshInstance3D.new()
		mi.name = "RedSpriteSky_%d" % i
		var qm := QuadMesh.new()
		qm.size = Vector2(145.0, 175.0)
		mi.mesh = qm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 300.0
		var sm := ShaderMaterial.new()
		sm.shader = RED_SPRITE_SHADER
		sm.set_shader_parameter(&"intensity", 0.0)
		sm.set_shader_parameter(&"growth", 0.0)
		sm.set_shader_parameter(&"seed", float(i + 1) * 13.7)
		mi.material_override = sm
		mi.visible = false
		scene_root.add_child(mi)
		_sprite_pool.append({
			"mesh": mi,
			"mat": sm,
			"active": false,
			"t": 0.0,
			"dur": 0.55,
			"peak": 1.2,
		})


func _setup_ending_setpiece(parent: Node3D) -> void:
	_end_rig = Node3D.new()
	_end_rig.name = "EndingCinematicRig"
	_end_rig.position = ending_shift
	parent.add_child(_end_rig)

	# 1. Colossal red lightning backlight WAY WAY out on the horizon behind the monster (~2.1 km away!)
	_end_sprite_mesh = MeshInstance3D.new()
	_end_sprite_mesh.name = "EndingRedSpriteBacklight"
	var sqm := QuadMesh.new()
	sqm.size = Vector2(2400.0, 1950.0)
	_end_sprite_mesh.mesh = sqm
	_end_sprite_mesh.position = Vector3(0.0, 520.0, -3720.0)
	_end_sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_end_sprite_mesh.extra_cull_margin = 1800.0
	_end_sprite_mat = ShaderMaterial.new()
	_end_sprite_mat.shader = RED_SPRITE_SHADER
	_end_sprite_mat.render_priority = 3
	_end_sprite_mat.set_shader_parameter(&"intensity", 0.0)
	_end_sprite_mat.set_shader_parameter(&"growth", 0.0)
	_end_sprite_mat.set_shader_parameter(&"seed", 77.7)
	_end_sprite_mesh.material_override = _end_sprite_mat
	_end_sprite_mesh.visible = false
	_end_rig.add_child(_end_sprite_mesh)

	# 2. WAY WAY more distant (~1.9 km!), truly megalophobic fleshy ball monster looming HIGH ABOVE the foreground beam (PURE SILHOUETTE)
	_end_monster_root = Node3D.new()
	_end_monster_root.name = "ColossalFungiBallSilhouette"
	_end_monster_root.position = Vector3(0.0, 445.0, -3550.0)
	_end_monster_root.visible = false
	_end_rig.add_child(_end_monster_root)

	_end_monster_mat = StandardMaterial3D.new()
	_end_monster_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_end_monster_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_end_monster_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_end_monster_mat.render_priority = 5
	_end_monster_mat.albedo_color = Color(0.02, 0.006, 0.008, 0.0)
	_end_monster_mat.disable_fog = true
	_end_monster_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rng := RandomNumberGenerator.new()
	rng.seed = 213709

	# 2b. Full Soviet Brutalist Megastructure Cityscape flanking the monster across BOTH horizons (scrolls infinitely down!)
	_setup_ending_cityscape(rng)

	# Massive bloated fleshy central orb (118m radius at 1.9 km distance!) + 24 irregular organic growths
	var core_mi := MeshInstance3D.new()
	var core_sp := SphereMesh.new()
	core_sp.radius = 118.0
	core_sp.height = 220.0
	core_sp.radial_segments = 18
	core_sp.rings = 10
	core_mi.mesh = core_sp
	core_mi.material_override = _end_monster_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_end_monster_root.add_child(core_mi)

	for bi in range(24):
		var ang := rng.randf_range(0.0, TAU)
		var elev := rng.randf_range(-0.80, 0.80)
		var dist := rng.randf_range(82.0, 120.0)
		var b_pos := Vector3(cos(ang) * cos(elev) * dist, sin(elev) * dist * 0.90, sin(ang) * cos(elev) * dist * 0.35)
		var bulge := MeshInstance3D.new()
		var bsp := SphereMesh.new()
		var br := rng.randf_range(26.0, 54.0)
		bsp.radius = br
		bsp.height = br * rng.randf_range(1.4, 2.3)
		bsp.radial_segments = 10
		bsp.rings = 6
		bulge.mesh = bsp
		bulge.material_override = _end_monster_mat
		bulge.position = b_pos
		bulge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_end_monster_root.add_child(bulge)

	# 16 thick sagging fungal mycelium lines spanning all the way across into BOTH distant flanking towers (x = ±580..±690)!
	for side_s in [-1.0, 1.0]:
		for li in range(8):
			var p_start := Vector3(side_s * rng.randf_range(62.0, 112.0), rng.randf_range(-52.0, 96.0), rng.randf_range(-14.0, 14.0))
			var p_end := Vector3(side_s * rng.randf_range(585.0, 695.0), rng.randf_range(-140.0, 440.0), rng.randf_range(-18.0, 30.0))
			var sag := rng.randf_range(38.0, 98.0)
			var prev_p := p_start
			for seg in range(6):
				var t1 := float(seg + 1) / 6.0
				var next_p := p_start.lerp(p_end, t1)
				next_p.y -= sin(t1 * PI) * sag
				var diff := next_p - prev_p
				var seg_len := diff.length()
				if seg_len > 0.5:
					var stalk := MeshInstance3D.new()
					var cyl := CylinderMesh.new()
					var r_s := rng.randf_range(4.2, 9.2)
					cyl.top_radius = r_s * 0.85
					cyl.bottom_radius = r_s
					cyl.height = seg_len + 2.0
					cyl.radial_segments = 6
					stalk.mesh = cyl
					stalk.material_override = _end_monster_mat
					stalk.position = (prev_p + next_p) * 0.5
					var dir_n := diff.normalized()
					var up_ref := Vector3.UP if absf(dir_n.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
					stalk.basis = Basis.looking_at(dir_n, up_ref) * Basis(Vector3.RIGHT, PI * 0.5)
					stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					_end_monster_root.add_child(stalk)
					if (seg == 2 or seg == 4) and rng.randf() < 0.55:
						var nod := MeshInstance3D.new()
						var nsp := SphereMesh.new()
						nsp.radius = r_s * rng.randf_range(2.0, 3.2)
						nsp.height = nsp.radius * 1.6
						nsp.radial_segments = 6
						nsp.rings = 4
						nod.mesh = nsp
						nod.material_override = _end_monster_mat
						nod.position = next_p
						nod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						_end_monster_root.add_child(nod)
				prev_p = next_p

	# Upper fungal stalks rising into the storm ceiling
	for ui in range(8):
		var sx := lerpf(-96.0, 96.0, float(ui) / 7.0) + rng.randf_range(-10.0, 10.0)
		var seg_x := sx
		var seg_y := 86.0
		for seg in range(4):
			var seg_h := rng.randf_range(85.0, 125.0)
			var tilt := rng.randf_range(-0.18, 0.18)
			var stalk := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			var r_b := rng.randf_range(3.8, 8.0) * (1.0 - float(seg) * 0.14)
			cyl.top_radius = r_b * 0.75
			cyl.bottom_radius = r_b
			cyl.height = seg_h
			cyl.radial_segments = 6
			stalk.mesh = cyl
			stalk.material_override = _end_monster_mat
			stalk.position = Vector3(seg_x + sin(tilt) * seg_h * 0.5, seg_y + seg_h * 0.5, rng.randf_range(-12.0, 12.0))
			stalk.rotation = Vector3(0.0, 0.0, -tilt)
			stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_end_monster_root.add_child(stalk)
			seg_x += sin(tilt) * seg_h
			seg_y += seg_h * 0.96

	# Lower drooping fungal hyphae tendrils hanging far down beneath the fleshy ball
	for di in range(16):
		var dx := lerpf(-96.0, 96.0, float(di) / 15.0) + rng.randf_range(-8.0, 8.0)
		var cur_x := dx
		var cur_y := -86.0
		var segs := rng.randi_range(3, 5)
		for seg in range(segs):
			var sh := rng.randf_range(58.0, 92.0)
			var tilt := rng.randf_range(-0.22, 0.22)
			var tend := MeshInstance3D.new()
			var tcyl := CylinderMesh.new()
			var r_t := maxf(1.3, (7.4 - float(seg) * 1.45))
			tcyl.top_radius = r_t
			tcyl.bottom_radius = r_t * 0.55
			tcyl.height = sh
			tcyl.radial_segments = 6
			tend.mesh = tcyl
			tend.material_override = _end_monster_mat
			tend.position = Vector3(cur_x + sin(tilt) * sh * 0.5, cur_y - sh * 0.5, rng.randf_range(-12.0, 12.0))
			tend.rotation = Vector3(0.0, 0.0, tilt)
			tend.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_end_monster_root.add_child(tend)
			cur_x += sin(tilt) * sh
			cur_y -= sh * 0.95

	# 3. Foreground suspended steel/concrete beam & taut tension line OVER FinalEscapeRail at z = -1644!
	# (Timed for dramatic 5.8s live grind from z=-1563 at 13.5 m/s!)
	_end_beam = Node3D.new()
	_end_beam.name = "EndingSuspendedBeam"
	_end_beam_base_pos = Vector3(0.0, -5.5, -1644.0)
	_end_beam.position = _end_beam_base_pos
	_end_rig.add_child(_end_beam)

	var b_main := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(16.0, 2.4, 2.8)
	b_main.mesh = b_box
	b_main.material_override = MAT_DARK_CONCRETE
	_end_beam.add_child(b_main)

	var b_flange := MeshInstance3D.new()
	var bf_box := BoxMesh.new()
	bf_box.size = Vector3(16.4, 0.50, 3.2)
	b_flange.mesh = bf_box
	b_flange.material_override = MAT_RUST_STEEL
	b_flange.position = Vector3(0.0, -1.25, 0.0)
	_end_beam.add_child(b_flange)

	var b_haz := MeshInstance3D.new()
	var bh_box := BoxMesh.new()
	bh_box.size = Vector3(15.6, 0.60, 2.95)
	b_haz.mesh = bh_box
	b_haz.material_override = MAT_HAZARD
	b_haz.position = Vector3(0.0, 0.0, 0.0)
	_end_beam.add_child(b_haz)

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.14, 0.15, 0.16)
	cable_mat.roughness = 0.65
	cable_mat.metallic = 0.55

	_end_cable_top = MeshInstance3D.new()
	var ct_cyl := CylinderMesh.new()
	ct_cyl.top_radius = 0.11
	ct_cyl.bottom_radius = 0.11
	ct_cyl.height = 55.0
	ct_cyl.radial_segments = 6
	_end_cable_top.mesh = ct_cyl
	_end_cable_top.material_override = cable_mat
	_end_cable_top.position = Vector3(0.0, 26.5, -1644.0)
	_end_rig.add_child(_end_cable_top)

	_end_cable_bot = MeshInstance3D.new()
	var cb_cyl := CylinderMesh.new()
	cb_cyl.top_radius = 0.11
	cb_cyl.bottom_radius = 0.11
	cb_cyl.height = 9.0
	cb_cyl.radial_segments = 6
	_end_cable_bot.mesh = cb_cyl
	_end_cable_bot.material_override = cable_mat
	_end_cable_bot.position = Vector3(0.0, -0.5, -1644.0)
	_end_rig.add_child(_end_cable_bot)

	# 4. Shattering pipe debris spawned at the impact zone (z = -1644, y = -17.9) when beam hits FinalEscapeRail
	_end_pipes.clear()
	for pi in range(5):
		var pm := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.30
		pcyl.bottom_radius = 0.30
		pcyl.height = 5.0
		pcyl.radial_segments = 10
		pm.mesh = pcyl
		pm.material_override = MAT_RUST_STEEL
		pm.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var pz := -1636.0 - float(pi) * 4.8
		pm.position = Vector3(0.0, -17.9, pz)
		pm.visible = false
		_end_rig.add_child(pm)
		_end_pipes.append({
			"node": pm,
			"vel": Vector3(rng.randf_range(-5.5, 5.5), rng.randf_range(-3.0, 2.5), rng.randf_range(-4.0, 4.0)),
			"ang": Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(-2.8, 2.8), rng.randf_range(-4.2, 4.2)),
		})

	# 5. Stylized PSX organic acoustic shockwaves radiating from the monster during its roar toward the beam!
	var roar_sh := _build_roar_wave_shader()
	_end_roar_rings.clear()
	for ri in range(4):
		var rmi := MeshInstance3D.new()
		rmi.name = "RoarShockwavePulse_%d" % ri
		var rq := QuadMesh.new()
		rq.size = Vector2(2.0, 2.0)
		rmi.mesh = rq
		rmi.position = Vector3(0.0, 445.0, -3550.0)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rmi.extra_cull_margin = 1600.0
		var rmat := ShaderMaterial.new()
		rmat.shader = roar_sh
		rmat.render_priority = 6
		rmat.set_shader_parameter(&"progress", 0.0)
		rmat.set_shader_parameter(&"intensity", 0.0)
		rmat.set_shader_parameter(&"seed", float(ri + 1) * 19.3)
		rmi.material_override = rmat
		rmi.visible = false
		_end_rig.add_child(rmi)
		_end_roar_rings.append({
			"node": rmi,
			"mat": rmat,
			"delay": float(ri) * 0.44,
		})


func _build_roar_wave_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 2.0) = 0.0;
uniform float seed = 1.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float bayer4(vec2 p) {
	ivec2 ip = ivec2(mod(p, 4.0));
	int idx = ip.y * 4 + ip.x;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[idx] + 0.5) / 16.0;
}

void vertex() {
	// Full billboard facing camera so the acoustic pressure front rolls squarely down the canyon
	vec3 cam_right = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_up = INV_VIEW_MATRIX[1].xyz;
	vec3 world_pos = MODEL_MATRIX[3].xyz
		+ cam_right * VERTEX.x * length(MODEL_MATRIX[0].xyz)
		+ cam_up * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (intensity <= 0.005) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.99 || r < 0.04) {
		discard;
	}
	float ang = atan(p.y, p.x);

	// Very subtle, natural atmospheric air-turbulence (grounded sonic shockfront, not cartoonish wavy lobes)
	float warp = sin(ang * 4.0 + seed) * 0.008
		+ sin(ang * 9.0 - progress * 4.5 + seed * 2.1) * 0.005;
	float rw = r + warp;

	// Natural soft atmospheric condensation / pressure-wave density variation around the ring
	float mist_var = 0.78 + 0.22 * sin(ang * 3.0 + seed * 1.4) * cos(ang * 5.0 - progress * 2.5);

	// Soft realistic sonic shockfront band + delicate trailing air-compression ripple (bold & crisp crimson)
	float front_band = exp(-pow((rw - 0.80) / 0.044, 2.0)) * mist_var;
	float sharp_edge = exp(-pow((rw - 0.812) / 0.015, 2.0)) * 0.85 * mist_var;
	float trail_wave = exp(-pow((rw - 0.69) / 0.052, 2.0)) * 0.44;

	float edge_fade = (1.0 - smoothstep(0.89, 0.99, r)) * smoothstep(0.15, 0.45, r);
	float energy = (front_band * 1.35 + sharp_edge + trail_wave) * edge_fade * intensity;

	if (energy < 0.02) {
		discard;
	}
	// Subtle PSX Bayer dithering only at the faint outer edges
	if (energy < 0.14 && bayer4(FRAGCOORD.xy) > energy * 7.2) {
		discard;
	}

	vec3 haze_col = vec3(0.92, 0.16, 0.13);
	vec3 crest_col = vec3(1.0, 0.46, 0.36);
	vec3 col = mix(haze_col, crest_col, clamp(sharp_edge * intensity * 0.65, 0.0, 1.0));
	ALBEDO = col * clamp(energy, 0.0, 1.65);
	ALPHA = clamp(energy, 0.0, 0.92);
}
"""
	return sh


func _add_city_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, yaw_rad: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if absf(yaw_rad) > 0.001:
		mi.rotation.y = yaw_rad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1400.0
	parent.add_child(mi)


func _add_city_impossible_stack(parent: Node3D, base_xz: Vector3, w: float, d: float, top_y: float, mat: Material, rng: RandomNumberGenerator) -> void:
	# Matches tutorial.tscn ImpossibleStack archetype: infinite central spine + staggered cantilevered slabs & overhanging concrete collars
	var spine_h := top_y + 3900.0
	_add_city_box(parent, Vector3(base_xz.x, top_y - spine_h * 0.5, base_xz.z), Vector3(w * 0.62, spine_h, d * 0.62), mat)
	var tiers := rng.randi_range(6, 8)
	for ti in range(tiers):
		var ty := top_y - 120.0 - float(ti) * rng.randf_range(240.0, 310.0)
		var ox := rng.randf_range(-w * 0.24, w * 0.24)
		var oz := rng.randf_range(-d * 0.16, d * 0.16)
		var bw := w * rng.randf_range(0.88, 1.24)
		var bh := rng.randf_range(145.0, 215.0)
		var bd := d * rng.randf_range(0.84, 1.15)
		var yaw := rng.randf_range(-0.14, 0.14) if (ti % 3 == 1) else 0.0
		_add_city_box(parent, Vector3(base_xz.x + ox, ty, base_xz.z + oz), Vector3(bw, bh, bd), mat, yaw)
		# Overhanging brutalist floor collar beneath each stacked block
		_add_city_box(parent, Vector3(base_xz.x + ox, ty - bh * 0.5 - 12.0, base_xz.z + oz), Vector3(bw * 1.12, 24.0, bd * 1.10), mat, yaw)
	# Rooftop utility crown + thin Soviet broadcast spire
	_add_city_box(parent, Vector3(base_xz.x + rng.randf_range(-w * 0.15, w * 0.15), top_y + 42.0, base_xz.z), Vector3(w * 0.44, 84.0, d * 0.42), mat)
	_add_city_box(parent, Vector3(base_xz.x + rng.randf_range(-w * 0.12, w * 0.12), top_y + 150.0, base_xz.z), Vector3(9.0, 175.0, 9.0), mat)


func _add_city_panelka_wall(parent: Node3D, base_xz: Vector3, w: float, d: float, top_y: float, mat: Material, rng: RandomNumberGenerator) -> void:
	# Matches tutorial.tscn EndlessPanelkaWall archetype: colossal slab + protruding vertical elevator shafts + cantilevered wings + roof cornice
	var slab_h := top_y + 3900.0
	_add_city_box(parent, Vector3(base_xz.x, top_y - slab_h * 0.5, base_xz.z), Vector3(w, slab_h, d), mat)
	# Heavy brutalist cornice lip near roof & mid-level
	_add_city_box(parent, Vector3(base_xz.x, top_y - 18.0, base_xz.z), Vector3(w * 1.10, 36.0, d * 1.12), mat)
	_add_city_box(parent, Vector3(base_xz.x, top_y - 480.0, base_xz.z), Vector3(w * 1.09, 32.0, d * 1.10), mat)
	# Vertical elevator/staircase shafts protruding from the front/side
	for si in range(3):
		var sx := base_xz.x + lerpf(-w * 0.34, w * 0.34, float(si) / 2.0)
		_add_city_box(parent, Vector3(sx, top_y - slab_h * 0.5 + 32.0, base_xz.z + d * 0.45), Vector3(w * 0.14, slab_h + 64.0, d * 0.28), mat)
	# Cantilevered ImpossibleWing side blocks jutting outward
	for wi in range(3):
		var side_dir := -1.0 if (wi % 2 == 0) else 1.0
		var wy := top_y - 190.0 - float(wi) * rng.randf_range(310.0, 420.0)
		var ww := w * rng.randf_range(0.42, 0.65)
		var wh := rng.randf_range(135.0, 210.0)
		_add_city_box(parent, Vector3(base_xz.x + side_dir * (w * 0.5 + ww * 0.35), wy, base_xz.z), Vector3(ww, wh, d * 0.78), mat)
		_add_city_box(parent, Vector3(base_xz.x + side_dir * (w * 0.5 + ww * 0.35), wy - wh * 0.5 - 10.0, base_xz.z), Vector3(ww * 1.12, 22.0, d * 0.86), mat)
	# Rooftop penthouse + twin industrial masts
	_add_city_box(parent, Vector3(base_xz.x - w * 0.18, top_y + 46.0, base_xz.z), Vector3(w * 0.38, 92.0, d * 0.45), mat)
	_add_city_box(parent, Vector3(base_xz.x + w * 0.24, top_y + 125.0, base_xz.z), Vector3(8.5, 160.0, 8.5), mat)


func _add_city_void_monolith(parent: Node3D, base_xz: Vector3, w: float, d: float, top_y: float, mat: Material, rng: RandomNumberGenerator) -> void:
	# Matches tutorial.tscn VoidCoreMonolith archetype: twin split monolith slabs with a stark void slit bridged by sky-corridors
	var slab_h := top_y + 3900.0
	var gap := w * 0.26
	var half_w := (w - gap) * 0.5
	for side_s: float in [-1.0, 1.0]:
		var sx: float = base_xz.x + side_s * (gap * 0.5 + half_w * 0.5)
		_add_city_box(parent, Vector3(sx, top_y - slab_h * 0.5, base_xz.z), Vector3(half_w, slab_h, d), mat)
	# Chunky brutalist cross-bridges spanning the void slit
	for bi in range(6):
		var by := top_y - 110.0 - float(bi) * rng.randf_range(290.0, 380.0)
		_add_city_box(parent, Vector3(base_xz.x, by, base_xz.z), Vector3(w * 1.06, rng.randf_range(52.0, 88.0), d * 0.82), mat)
	# Heavy overhead lintel bridging both monolith crowns
	_add_city_box(parent, Vector3(base_xz.x, top_y + 24.0, base_xz.z), Vector3(w * 1.12, 56.0, d * 1.04), mat)
	_add_city_box(parent, Vector3(base_xz.x, top_y + 120.0, base_xz.z), Vector3(10.0, 150.0, 10.0), mat)


func _build_ending_skyline_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled;

uniform vec3 fog_color : source_color = vec3(0.48, 0.20, 0.17);
uniform vec3 sky_top_color : source_color = vec3(0.24, 0.10, 0.10);
uniform vec3 silhouette_color : source_color = vec3(0.014, 0.004, 0.005);
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float mist_softness : hint_range(0.0, 1.0) = 0.25;

float bayer4(vec2 p) {
	ivec2 ip = ivec2(mod(p, 4.0));
	int idx = ip.y * 4 + ip.x;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

void fragment() {
	if (reveal <= 0.002) {
		discard;
	}
	vec4 ray_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 ray_dir_view = normalize(ray_view.xyz / max(abs(ray_view.w), 0.000001) * sign(ray_view.w));
	vec3 ray_dir_world = normalize((INV_VIEW_MATRIX * vec4(ray_dir_view, 0.0)).xyz);

	// Match exact vertical crimson sky gradient from psx_camera.gdshader so silhouettes emerge seamlessly from fog!
	vec3 env_fog = mix(fog_color, sky_top_color, smoothstep(0.08, 0.78, max(ray_dir_world.y, 0.0)));
	env_fog = clamp((env_fog - 0.5) * 1.03 + 0.5, vec3(0.0), vec3(1.0));

	// Natural atmospheric mist: softens lower abyss & high storm cloud tops, sharper near the backlit canyon
	float height_mist = smoothstep(-0.55, -0.05, ray_dir_world.y) * (1.0 - smoothstep(0.32, 0.72, ray_dir_world.y) * 0.55);
	float edge_mist = mix(1.0, 0.72, abs(SCREEN_UV.x - 0.5) * 2.0 * mist_softness);
	float eff = clamp(reveal * mix(1.0 - mist_softness, 1.0, height_mist) * edge_mist, 0.0, 1.0);

	vec3 col = mix(env_fog, silhouette_color, eff);
	float d = bayer4(FRAGCOORD.xy);
	col = clamp(col + vec3(d * 0.015), vec3(0.0), vec3(1.0));

	ALBEDO = col;
	ALPHA = smoothstep(0.002, 0.04, reveal);
}
"""
	return sh


func _setup_ending_cityscape(rng: RandomNumberGenerator) -> void:
	_end_city_root = Node3D.new()
	_end_city_root.name = "EndingBrutalistSkyline"
	_end_city_root.position = Vector3(0.0, 445.0, -3550.0)
	_end_city_root.visible = false
	_end_rig.add_child(_end_city_root)

	# 3 sky-matched atmospheric fog-dissolve ShaderMaterials (zero box-overlap seams, natural organic emergence from crimson fog!)
	# Render priority order: far(1) -> mid(2) -> lightning(3) -> near(4) -> monster(5) -> roar rings(6)
	var sky_sh := _build_ending_skyline_shader()
	_end_city_mats.clear()
	_end_city_reveal = [0.0, 0.0, 0.0]
	var mat_defs := [
		[Color(0.012, 0.003, 0.004, 1.0), 4, 0.24],  # Layer 0: nearest canyon anchor towers (in front of lightning!)
		[Color(0.032, 0.007, 0.008, 1.0), 2, 0.42],  # Layer 1: mid-horizon brutalist skyline
		[Color(0.072, 0.016, 0.017, 1.0), 1, 0.58],  # Layer 2: far crimson-haze megastructures
	]
	for md in mat_defs:
		var m := ShaderMaterial.new()
		m.shader = sky_sh
		m.render_priority = int(md[1])
		m.set_shader_parameter(&"silhouette_color", md[0])
		m.set_shader_parameter(&"mist_softness", float(md[2]))
		m.set_shader_parameter(&"reveal", 0.0)
		_end_city_mats.append(m)

	var m_near := _end_city_mats[0]
	var m_mid := _end_city_mats[1]
	var m_far := _end_city_mats[2]

	# 1. Primary monster-anchoring canyon towers at x = ±650 (where the 16 fungal lines physically latch on!)
	_add_city_panelka_wall(_end_city_root, Vector3(-650.0, 0.0, 32.0), 235.0, 185.0, 680.0, m_near, rng)
	_add_city_impossible_stack(_end_city_root, Vector3(650.0, 0.0, 28.0), 245.0, 190.0, 650.0, m_near, rng)

	# 2. Rich flanking Soviet skyline stretching wide across BOTH left and right horizons (central |x| < 520 stays 100% open!)
	var mid_towers := [
		# [x, z_off, width, depth, top_y, archetype(0=stack,1=panelka,2=void)]
		[-960.0, 68.0, 230.0, 175.0, 560.0, 0],
		[960.0, 62.0, 240.0, 175.0, 595.0, 2],
		[-1290.0, -45.0, 265.0, 195.0, 745.0, 2],
		[1300.0, -35.0, 255.0, 190.0, 720.0, 1],
		[-1640.0, 95.0, 245.0, 180.0, 510.0, 1],
		[1660.0, 88.0, 250.0, 185.0, 540.0, 0],
		[-2020.0, -60.0, 280.0, 200.0, 670.0, 0],
		[2040.0, -50.0, 275.0, 200.0, 690.0, 2],
		[-2420.0, 40.0, 290.0, 210.0, 610.0, 1],
		[2440.0, 48.0, 285.0, 205.0, 580.0, 0],
	]
	for td in mid_towers:
		var pos := Vector3(float(td[0]), 0.0, float(td[1]))
		var arch := int(td[5])
		if arch == 0:
			_add_city_impossible_stack(_end_city_root, pos, float(td[2]), float(td[3]), float(td[4]), m_mid, rng)
		elif arch == 1:
			_add_city_panelka_wall(_end_city_root, pos, float(td[2]), float(td[3]), float(td[4]), m_mid, rng)
		else:
			_add_city_void_monolith(_end_city_root, pos, float(td[2]), float(td[3]), float(td[4]), m_mid, rng)

	# Brutalist high-altitude skybridges linking adjacent side towers (iconic brutalist megastructure vibe)
	_add_city_box(_end_city_root, Vector3(-805.0, 140.0, 50.0), Vector3(310.0, 46.0, 52.0), m_mid)
	_add_city_box(_end_city_root, Vector3(-805.0, -340.0, 50.0), Vector3(310.0, 58.0, 58.0), m_mid)
	_add_city_box(_end_city_root, Vector3(805.0, 210.0, 45.0), Vector3(310.0, 48.0, 52.0), m_mid)
	_add_city_box(_end_city_root, Vector3(805.0, -290.0, 45.0), Vector3(310.0, 56.0, 58.0), m_mid)
	_add_city_box(_end_city_root, Vector3(-1465.0, 260.0, 25.0), Vector3(360.0, 52.0, 54.0), m_mid)
	_add_city_box(_end_city_root, Vector3(1480.0, 195.0, 25.0), Vector3(360.0, 52.0, 54.0), m_mid)

	# 3. Far hazy crimson horizon megastructures behind the mid row so neither side ever looks empty
	var far_towers := [
		[-820.0, -290.0, 260.0, 190.0, 820.0, 1],
		[830.0, -280.0, 270.0, 190.0, 795.0, 0],
		[-1150.0, -330.0, 290.0, 210.0, 660.0, 0],
		[1160.0, -320.0, 285.0, 205.0, 685.0, 2],
		[-1510.0, -310.0, 310.0, 220.0, 840.0, 2],
		[1520.0, -305.0, 305.0, 220.0, 815.0, 1],
		[-1890.0, -340.0, 320.0, 220.0, 760.0, 1],
		[1910.0, -335.0, 315.0, 220.0, 780.0, 0],
		[-2280.0, -320.0, 330.0, 230.0, 860.0, 0],
		[2300.0, -325.0, 330.0, 230.0, 835.0, 2],
	]
	for ftd in far_towers:
		var fpos := Vector3(float(ftd[0]), 0.0, float(ftd[1]))
		var farch := int(ftd[5])
		if farch == 0:
			_add_city_impossible_stack(_end_city_root, fpos, float(ftd[2]), float(ftd[3]), float(ftd[4]), m_far, rng)
		elif farch == 1:
			_add_city_panelka_wall(_end_city_root, fpos, float(ftd[2]), float(ftd[3]), float(ftd[4]), m_far, rng)
		else:
			_add_city_void_monolith(_end_city_root, fpos, float(ftd[2]), float(ftd[3]), float(ftd[4]), m_far, rng)

	# 4. Closer peripheral canyon megastructures (world z ~ -2500..-2820, wide out at |x| >= 840 so they frame the edges with huge parallax!)
	_add_city_impossible_stack(_end_city_root, Vector3(-940.0, 0.0, 780.0), 210.0, 170.0, 480.0, m_near, rng)
	_add_city_panelka_wall(_end_city_root, Vector3(950.0, 0.0, 760.0), 215.0, 175.0, 510.0, m_near, rng)
	_add_city_void_monolith(_end_city_root, Vector3(-1340.0, 0.0, 960.0), 220.0, 180.0, 560.0, m_near, rng)
	_add_city_impossible_stack(_end_city_root, Vector3(1350.0, 0.0, 940.0), 225.0, 180.0, 540.0, m_near, rng)


func _end_sun_city_ready() -> bool:
	return _end_city_mats.size() >= 3


func _play_ending_sfx(path: String, vol_db: float, pitch: float, bus_name: StringName = &"SFX_World") -> void:
	var st := _load_audio(path, false)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.stream = st
	add_child(p)
	p.play()
	_end_sfx_players.append(p)


func show_slowmo_prompt(
	_prompt_id: String,
	title: String,
	body: String,
	key_action: String = "",
	dismiss_action: String = "",
	duration_sec: float = 14.0,
	slowmo_scale: float = 0.08,
	_one_shot: bool = true
) -> void:
	if _speedrun or _finish_active or _intro_active or _player == null or _player.is_dead:
		return
	_prompt_dismiss_action = dismiss_action.strip_edges()
	_prompt_active = true
	_prompt_toast_only = false
	_prompt_restoring = false
	_prompt_fade_t = 0.0
	_prompt_start_ms = Time.get_ticks_msec()
	_prompt_dur_ms = maxi(8000, int(round(duration_sec * 1000.0)))
	_prompt_slowmo_scale = clampf(slowmo_scale, 0.05, 0.22)

	_prompt_title.text = title
	_prompt_body.text = _resolve_keybinds(body)
	var badge := _format_key_badge(key_action)
	_prompt_key_badge.text = badge
	_prompt_key_badge.visible = not badge.is_empty()
	if _prompt_click_corner != null:
		_prompt_click_corner.visible = true

	_prompt_bar_fill.anchor_right = 1.0
	_prompt_root.visible = true
	_prompt_root.modulate.a = 1.0

	_player.tutorial_slowmo_active = true
	Engine.time_scale = _prompt_slowmo_scale
	GameSettings.play_ui_click(0.76)


func _input(event: InputEvent) -> void:
	if not _prompt_active or get_tree().paused or not _text_root.visible:
		return
	var elapsed_ms := Time.get_ticks_msec() - _prompt_start_ms
	var accept_press := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_press = true
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER):
			accept_press = true
	if not _prompt_dismiss_action.is_empty() and event.is_action_pressed(_prompt_dismiss_action) and elapsed_ms >= 200:
		_begin_prompt_resume()
		return
	if accept_press:
		get_viewport().set_input_as_handled()
		if elapsed_ms >= 200:
			_begin_prompt_resume()


func _begin_prompt_resume() -> void:
	if not _prompt_active:
		return
	_prompt_active = false
	_prompt_restoring = true
	_prompt_fade_t = 0.0
	if _player != null and is_instance_valid(_player):
		_player.notify_prompt_dismissed()
	GameSettings.play_ui_click(1.08)


func cancel_active_prompt() -> void:
	_music_tip = false
	_prompt_active = false
	_prompt_toast_only = false
	_prompt_restoring = false
	if _prompt_root != null:
		_prompt_root.visible = false
	if _player != null and is_instance_valid(_player):
		_player.tutorial_slowmo_active = false
	if not _finish_active:
		Engine.time_scale = 1.0


func _record_result(run_time: float) -> void:
	var valid := _player != null and _player.finished_run_valid
	if valid and GameSettings.mark_level_beaten(get_level_id()):
		_result_line = "SPEEDRUN MODE UNLOCKED"
	if _speedrun:
		if valid:
			var record_id := GameSettings.get_speedrun_record_id(get_level_id())
			var is_best := GameSettings.submit_course_time(record_id, run_time, _player.get_run_ghost_samples())
			_result_line = "NEW BEST TIME" if is_best else "BEST %s" % GameSettings.format_time(GameSettings.get_best_time(record_id))
		else:
			_result_line = "UNTIMED RUN - NOT SAVED"
	_finish_speedrun_btn.disabled = not GameSettings.is_level_beaten(get_level_id())


func _get_finish_stats_text() -> String:
	if not _speedrun:
		return ("PEAK %.1f M/S\n%s" % [_finish_peak_spd, _result_line]).strip_edges()
	return "TIME %s   PEAK %.1f M/S\n%s" % [GameSettings.format_time(_finish_time_sec), _finish_peak_spd, _result_line]


func _finish_speedrun() -> void:
	_player.tutorial_completed_lock = true
	_player.cutscene_hold_player = true
	_player.course_active = false
	_player.velocity = Vector3.ZERO
	_player._detach_rail()
	_player._release_grapple()
	if _hud_layer != null:
		_hud_layer.visible = false
	_curtain.visible = true
	_finish_shown = true
	_finish_title.text = "SPEEDRUN COMPLETE"
	_finish_stats.text = _get_finish_stats_text()
	_finish_root.visible = true
	_finish_root.modulate.a = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func trigger_finish_sequence(run_time: float, peak_spd: float) -> void:
	if _finish_active:
		return
	cancel_active_prompt()
	_record_result(run_time)
	_finish_active = true
	_finish_t = 0.0
	_finish_shown = false
	_finish_time_sec = run_time
	_finish_peak_spd = peak_spd
	_end_strike_fired = false
	_end_roar_fired = false
	_end_snap_fired = false
	_end_impact_fired = false
	_end_fall_t = 0.0
	_end_beam_vel_y = 0.0

	if _speedrun:
		_finish_speedrun()
		return

	if _player != null and is_instance_valid(_player):
		_player.tutorial_completed_lock = true
		_player.cutscene_hold_player = false
		_player.course_active = false
		# Keep the player LIVE-grinding on FinalEscapeRail (13.5 m/s for dramatic 5.8s approach!)
		if _player._active_rail == null and _end_final_rail is GrindRail:
			_player.attach_to_rail_near_current(_end_final_rail as GrindRail, 13.5)
		else:
			_player.set_intro_rail_speed(13.5)
		_end_start_yaw = _player.rotation.y
		_end_start_pitch = _player._pitch
	if _hud_layer != null:
		_hud_layer.visible = false

	_curtain.visible = true
	_curtain.color.a = 0.0
	_finish_root.visible = false
	_finish_root.modulate.a = 0.0
	if _end_city_root != null:
		_end_city_root.visible = true


func _process(delta: float) -> void:
	if get_tree().paused or (_player != null and is_instance_valid(_player) and _player.console_open):
		return
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.05), 0.08)
	_elapsed += real_dt

	_update_eerie_soundscape(real_dt)
	_update_red_sprite_lightning(real_dt)
	_update_haze(real_dt)

	if _end_city_root != null and _player != null and is_instance_valid(_player):
		var show_city := _finish_active or _player.global_position.z < -1350.0 + ending_shift.z
		_end_city_root.visible = show_city
		if show_city and not _finish_active and _end_city_mats.size() >= 3:
			# Subtle, ghostly emergence out of the crimson fog as the player grinds toward the abyss
			var approach := clampf((-1350.0 + ending_shift.z - _player.global_position.z) / 220.0, 0.0, 1.0)
			var ease_app := approach * approach * (3.0 - 2.0 * approach)
			var targets := [ease_app * 0.24, ease_app * 0.14, ease_app * 0.07]
			for ci in range(3):
				_end_city_reveal[ci] = lerpf(_end_city_reveal[ci], targets[ci], clampf(real_dt * 3.5, 0.0, 1.0))
				_end_city_mats[ci].set_shader_parameter(&"reveal", _end_city_reveal[ci])

	if _intro_active:
		_update_intro(real_dt)
		return

	if _finish_active:
		_update_finish(real_dt)
		return

	if _player != null and is_instance_valid(_player) and not _player.is_dead and _player.global_position.y < _get_void_y(_player.global_position.z):
		_player.die_from_fall()
		return

	if _prompt_active or _prompt_restoring:
		_update_prompt(real_dt)
	elif _player != null and is_instance_valid(_player):
		_ration_final_wave()
		_check_reload_prompt()
		if not _prompt_active:
			_check_empty_prompt()


func _update_intro(real_dt: float) -> void:
	_intro_t += real_dt
	if _intro_phase < 3 and _player != null and is_instance_valid(_player):
		_player.intro_rail_audio_mix = 0.0
		_player.set_intro_rail_speed(10.5)
	if _intro_phase == 0 and _intro_t >= 0.45:
		_intro_phase = 1
		_play_bahm(SFX_BAHM_1, -1.5)
	if _intro_phase == 1:
		var a1 := clampf((_intro_t - 0.45) / 0.30, 0.0, 1.0)
		_intro_title.modulate.a = a1
		_intro_rule.modulate.a = a1 * 0.88
		if _intro_t >= 3.15:
			_intro_phase = 2
			_play_bahm(SFX_BAHM_2, -1.0)
	if _intro_phase == 2:
		var a2 := clampf((_intro_t - 3.15) / 0.34, 0.0, 1.0)
		_intro_sub.modulate.a = a2
		if _intro_t >= 6.50:
			_intro_phase = 3
	if _intro_phase == 3:
		var fade_p := clampf((_intro_t - 6.50) / 3.30, 0.0, 1.0)
		var smooth_p := fade_p * fade_p * (3.0 - 2.0 * fade_p)
		_curtain.color.a = 1.0 - smooth_p
		var txt_a := clampf(1.0 - maxf(0.0, fade_p - 0.12) * 1.38, 0.0, 1.0)
		_intro_title.modulate.a = txt_a
		_intro_rule.modulate.a = txt_a * 0.88
		_intro_sub.modulate.a = txt_a
		if _player != null and is_instance_valid(_player):
			_player.intro_rail_audio_mix = smooth_p
			_player.set_intro_rail_speed(lerpf(10.5, intro_glide_speed, smooth_p))
		if fade_p >= 1.0:
			_intro_active = false
			_curtain.visible = false
			_intro_holder.visible = false
			if _player != null and is_instance_valid(_player):
				_player.intro_locked = false
				_player.intro_rail_audio_mix = 1.0
				_player.course_active = true
				_player.course_timer = 0.0
				_player.course_peak_speed = _player.horiz_speed
			if _hud_layer != null:
				_hud_layer.visible = true


func _update_prompt(real_dt: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		cancel_active_prompt()
		return
	if _prompt_active:
		var elapsed_ms := Time.get_ticks_msec() - _prompt_start_ms
		var rem_ratio := clampf(1.0 - float(elapsed_ms) / float(_prompt_dur_ms), 0.0, 1.0)
		_prompt_bar_fill.anchor_right = rem_ratio
		var rem_s := maxf(0.0, float(_prompt_dur_ms - elapsed_ms) / 1000.0)
		_prompt_time_lbl.text = "" if _music_tip else "SLOW-MO %.1fS" % rem_s

		if elapsed_ms >= _prompt_dur_ms or _music_tip and _player.course_active:
			_begin_prompt_resume()
	elif _prompt_restoring:
		_prompt_fade_t += real_dt
		var t := clampf(_prompt_fade_t / 0.18, 0.0, 1.0)
		Engine.time_scale = lerpf(_prompt_slowmo_scale, 1.0, t)
		_prompt_root.modulate.a = 1.0 - t
		if t >= 1.0:
			_music_tip = false
			_prompt_restoring = false
			_prompt_toast_only = false
			_prompt_root.visible = false
			Engine.time_scale = 1.0
			_player.tutorial_slowmo_active = false


func _update_red_sprite_lightning(real_dt: float) -> void:
	if _finish_active or _player == null or not is_instance_valid(_player):
		return
	# Process delayed PSX thunder rolls
	var ti := _pending_thunders.size() - 1
	while ti >= 0:
		var td: Dictionary = _pending_thunders[ti]
		td["delay"] = float(td["delay"]) - real_dt
		if float(td["delay"]) <= 0.0:
			if _thunder_player != null and _psx_thunder_wav != null:
				_thunder_player.stream = _psx_thunder_wav
				_thunder_player.pitch_scale = float(td["pitch"])
				_thunder_player.volume_db = float(td["vol"])
				_thunder_player.play()
			_pending_thunders.remove_at(ti)
		ti -= 1

	var max_flash := 0.0
	for item in _sprite_pool:
		if bool(item["active"]):
			item["t"] = float(item["t"]) + real_dt
			var t: float = float(item["t"])
			var dur: float = float(item["dur"])
			var sm: ShaderMaterial = item["mat"]
			var mi: MeshInstance3D = item["mesh"]
			if t >= dur:
				item["active"] = false
				mi.visible = false
				sm.set_shader_parameter(&"intensity", 0.0)
				sm.set_shader_parameter(&"growth", 0.0)
			else:
				var p := t / dur
				# Crisp fast downward bolt strike over the first 16%, then atmospheric multi-flicker decay
				var grow_p := clampf(p / 0.16, 0.0, 1.0)
				var f1 := exp(-pow((p - 0.18) * 5.2, 2.0))
				var f2 := exp(-pow((p - 0.48) * 4.8, 2.0)) * 0.78
				var f3 := exp(-pow((p - 0.76) * 5.6, 2.0)) * 0.40
				var env := clampf(f1 + f2 + f3, 0.0, 1.0) * float(item["peak"])
				sm.set_shader_parameter(&"growth", grow_p)
				sm.set_shader_parameter(&"intensity", env)
				max_flash = maxf(max_flash, env)

	_flash_now = clampf(max_flash * 0.46, 0.0, 0.75)
	if _sun_light != null and is_instance_valid(_sun_light):
		if max_flash > 0.01:
			_sun_light.light_energy = _sun_base_energy + max_flash * 0.90
			_sun_light.light_color = _sun_base_color.lerp(Color(1.0, 0.22, 0.16, 1.0), clampf(max_flash * 0.58, 0.0, 0.78))
		else:
			_sun_light.light_energy = lerpf(_sun_light.light_energy, _sun_base_energy, clampf(real_dt * 12.0, 0.0, 1.0))
			_sun_light.light_color = _sun_light.light_color.lerp(_sun_base_color, clampf(real_dt * 12.0, 0.0, 1.0))

	if _intro_active or _finish_active:
		return
	_sprite_next_cd -= real_dt
	if _sprite_next_cd <= 0.0:
		_sprite_next_cd = lerpf(16.0, 10.0, _dread_level) + randf_range(-3.0, 5.0)
		for item in _sprite_pool:
			if not bool(item["active"]):
				item["active"] = true
				item["t"] = 0.0
				item["dur"] = randf_range(0.95, 1.35)
				item["peak"] = randf_range(1.20, 1.85)
				var mi: MeshInstance3D = item["mesh"]
				var sm: ShaderMaterial = item["mat"]
				sm.set_shader_parameter(&"seed", randf_range(1.0, 5000.0))
				sm.set_shader_parameter(&"growth", 0.0)
				# Spread strikes across the ENTIRE wide sky horizon (-82°..+82° around player's look direction), never repeating the same spot!
				var p_pos := _player.global_position
				var fwd := -_player.global_transform.basis.z
				var base_yaw := atan2(fwd.x, fwd.z)
				var rel_ang := randf_range(-1.42, 1.42)
				for _try_i in range(6):
					if absf(rel_ang - _last_sprite_angle) >= 0.52:
						break
					rel_ang = randf_range(-1.42, 1.42)
				_last_sprite_angle = rel_ang
				var world_ang := base_yaw + rel_ang
				var dist := randf_range(185.0, 520.0)
				var height_off := randf_range(42.0, 165.0)
				var sc := randf_range(0.75, 1.55) * (dist / 260.0)
				mi.global_position = Vector3(
					p_pos.x + sin(world_ang) * dist,
					p_pos.y + height_off,
					p_pos.z + cos(world_ang) * dist
				)
				mi.scale = Vector3(sc, sc * randf_range(0.90, 1.25), 1.0)
				_flash_dir = (mi.global_position + Vector3(0.0, -height_off * 0.6, 0.0) - p_pos).normalized()
				mi.visible = true
				# Immediate realistic atmospheric lightning crack + delayed deep rolling canyon thunder!
				if _crack_player != null and _psx_crack_wav != null:
					_crack_player.stream = _psx_crack_wav
					_crack_player.pitch_scale = randf_range(0.84, 1.16)
					_crack_player.volume_db = lerpf(-3.5, 0.5, _dread_level)
					_crack_player.play()
				_pending_thunders.append({
					"delay": randf_range(0.22, 0.52),
					"pitch": randf_range(0.80, 1.08),
					"vol": lerpf(-2.0, 2.0, _dread_level),
				})
				break


func _update_finish(real_dt: float) -> void:
	_finish_t += real_dt
	if _speedrun:
		var a := clampf(_finish_t / 0.35, 0.0, 1.0)
		_curtain.color.a = a * 0.72
		_finish_root.modulate.a = a
		_fade_scene_audio(smoothstep(0.0, 1.4, _finish_t))
		return

	# Keep player live-grinding along FinalEscapeRail at controlled 13.5 m/s while smoothly centering camera!
	if _player != null and is_instance_valid(_player):
		if not _end_impact_fired:
			_player.set_intro_rail_speed(13.5)
			var aim_t := clampf(_finish_t / 1.05, 0.0, 1.0)
			var ease_a := aim_t * aim_t * (3.0 - 2.0 * aim_t)
			_player.rotation.y = lerp_angle(_end_start_yaw, 0.0, ease_a)
			_player._pitch = lerpf(_end_start_pitch, deg_to_rad(14.5), ease_a)
		else:
			# Dynamic, realistic prolonged fall into the crimson abyss!
			_end_fall_t += real_dt
			var ft := _end_fall_t
			# Startled look up at the shattered pipe & falling beam, then dizzying pitch & roll sway as gravity accelerates
			var target_pitch := lerpf(deg_to_rad(32.0), deg_to_rad(54.0), clampf(ft / 2.6, 0.0, 1.0))
			_player._pitch = lerpf(_player._pitch, target_pitch, clampf(real_dt * 2.4, 0.0, 1.0))
			_player.rotation.y += sin(ft * 1.9) * 0.16 * real_dt
			if _player.camera != null:
				var fall_roll := sin(ft * 2.6) * deg_to_rad(11.0) * clampf(ft / 0.8, 0.0, 1.0)
				_player.camera.rotation.z = lerpf(_player.camera.rotation.z, fall_roll, clampf(real_dt * 4.5, 0.0, 1.0))
				_player.camera.fov = lerpf(_player.camera.fov, 114.0, clampf(real_dt * 1.8, 0.0, 1.0))
			# Keep wind/speed rumble intense during freefall
			_player._shake_trauma = maxf(_player._shake_trauma, clampf(0.28 + ft * 0.12, 0.0, 0.58))

	# Phase 1 (1.05s): Dramatic teaser flicker + massive slow-expanding red-sprite lightning revealing the colossal monster & infinite towers!
	if _finish_t >= 1.05 and not _end_strike_fired:
		_end_strike_fired = true
		if _end_monster_root != null:
			_end_monster_root.visible = true
		if _end_sprite_mesh != null:
			_end_sprite_mesh.visible = true
		if _crack_player != null and _psx_crack_wav != null:
			_crack_player.stream = _psx_crack_wav
			_crack_player.pitch_scale = 0.72
			_crack_player.volume_db = 1.5
			_crack_player.play()
		if _thunder_player != null and _psx_thunder_wav != null:
			_thunder_player.stream = _psx_thunder_wav
			_thunder_player.pitch_scale = 0.70
			_thunder_player.volume_db = 2.5
			_thunder_player.play()
		_play_ending_sfx(SFX_BAHM_2, 1.0, 0.65, &"Master")

	var lit := 0.0
	if _finish_t >= 1.05 and _finish_t < 5.6:
		var lt := _finish_t - 1.05
		# Fast dramatic bolt strike (0.35s) + teaser flash, then full backlit reveal of monster & skyline!
		var grow_p := clampf(lt / 0.35, 0.0, 1.0)
		var teaser := exp(-pow((lt - 0.14) * 7.5, 2.0)) * 1.35
		var main_reveal := exp(-pow((lt - 1.10) * 1.75, 2.0)) * 2.35
		var roar_pulse1 := exp(-pow((lt - 2.25) * 1.85, 2.0)) * 2.05
		var roar_pulse2 := exp(-pow((lt - 3.45) * 2.1, 2.0)) * 1.65
		lit = clampf(teaser + main_reveal + roar_pulse1 + roar_pulse2, 0.0, 2.4)
		if _end_sprite_mat != null:
			_end_sprite_mat.set_shader_parameter(&"growth", grow_p)
			_end_sprite_mat.set_shader_parameter(&"intensity", lit)
			if int(lt * 8.0) % 4 == 0:
				_end_sprite_mat.set_shader_parameter(&"seed", 77.7 + floor(lt * 3.0) * 11.3)
		if _end_monster_mat != null:
			# Pure silhouette backlit by the crimson lightning (linger slightly for dread)
			var sil_a := clampf(lit * 1.45, 0.0, 0.99)
			_end_monster_mat.albedo_color = Color(0.015, 0.004, 0.006, sil_a)
		if _end_sun_city_ready():
			# Skyline blooms smoothly out of the crimson fog in sync with the lightning illumination!
			var flash_boost := clampf(lit * 0.72, 0.0, 1.0)
			var t_near := lerpf(0.24, 0.98, flash_boost)
			var t_mid := lerpf(0.14, 0.76, flash_boost)
			var t_far := lerpf(0.07, 0.46, flash_boost)
			var targets := [t_near, t_mid, t_far]
			for ci in range(3):
				var spd := 7.5 if targets[ci] > _end_city_reveal[ci] else 2.2
				_end_city_reveal[ci] = lerpf(_end_city_reveal[ci], targets[ci], clampf(real_dt * spd, 0.0, 1.0))
				_end_city_mats[ci].set_shader_parameter(&"reveal", _end_city_reveal[ci])
		if _sun_light != null and is_instance_valid(_sun_light):
			_sun_light.light_energy = _sun_base_energy + lit * 1.35
			_sun_light.light_color = _sun_base_color.lerp(Color(1.0, 0.14, 0.12, 1.0), clampf(lit * 0.58, 0.0, 0.88))
	elif _finish_t >= 5.6:
		if _end_sprite_mesh != null:
			_end_sprite_mesh.visible = false
		if _end_monster_root != null:
			_end_monster_root.visible = false
		if _end_sun_city_ready():
			# Skyline gently recedes back into atmospheric crimson fog as you plummet into the abyss
			var targets := [0.44, 0.26, 0.14]
			for ci in range(3):
				_end_city_reveal[ci] = lerpf(_end_city_reveal[ci], targets[ci], clampf(real_dt * 1.6, 0.0, 1.0))
				_end_city_mats[ci].set_shader_parameter(&"reveal", _end_city_reveal[ci])
	elif _end_sun_city_ready():
		# Before lightning fires (0.0 -> 1.05s): eerie faint silhouettes slowly emerging out of the crimson storm mist
		var pre_p := clampf(_finish_t / 1.05, 0.0, 1.0)
		var ease_p := pre_p * pre_p * (3.0 - 2.0 * pre_p)
		var targets := [lerpf(0.18, 0.34, ease_p), lerpf(0.10, 0.20, ease_p), lerpf(0.05, 0.11, ease_p)]
		for ci in range(3):
			_end_city_reveal[ci] = lerpf(_end_city_reveal[ci], targets[ci], clampf(real_dt * 2.8, 0.0, 1.0))
			_end_city_mats[ci].set_shader_parameter(&"reveal", _end_city_reveal[ci])

	# Phase 2 (2.45s - 5.15s): COLOSSAL ROAR -> acoustic shockwaves slam into the foreground line & beam, shaking them until the cable snaps!
	if _finish_t >= 2.45 and not _end_roar_fired:
		_end_roar_fired = true
		if _psx_roar_wav != null:
			var rp := AudioStreamPlayer.new()
			rp.bus = &"Master"
			rp.volume_db = 4.0
			rp.pitch_scale = 0.94
			rp.stream = _psx_roar_wav
			add_child(rp)
			rp.play()
			_end_sfx_players.append(rp)
		_play_ending_sfx("res://assets/audio/world/struct_screech_01.ogg", 4.0, 0.30, &"Master")
		_play_ending_sfx("res://assets/audio/world/hit_void_crush.ogg", 3.5, 0.36, &"Master")
		_play_ending_sfx(SFX_BAHM_1, 2.2, 0.32, &"Master")
		_play_ending_sfx(SFX_PULSE, 2.4, 0.35, &"Master")
		_play_ending_sfx("res://assets/audio/world/cable_creak_01.ogg", 3.0, 0.78, &"Master")
		_play_ending_sfx("res://assets/audio/world/struct_screech_02.ogg", 2.0, 0.65, &"Master")
		if _thunder_player != null and _psx_thunder_wav != null:
			_thunder_player.stream = _psx_thunder_wav
			_thunder_player.pitch_scale = 0.56
			_thunder_player.volume_db = 2.5
			_thunder_player.play()

	if _finish_t >= 2.45 and _finish_t < 5.35:
		var rt_elapsed := _finish_t - 2.45
		var roar_p := clampf(rt_elapsed / 2.70, 0.0, 1.0)
		var roar_env := sin(roar_p * PI)
		if _player != null and is_instance_valid(_player):
			_player._shake_trauma = maxf(_player._shake_trauma, 0.78 + 0.22 * roar_env)
			if _player.camera != null:
				var throb := sin(rt_elapsed * 22.0) * 1.6 * roar_env
				_player.camera.fov = lerpf(_player.camera.fov, 88.0 + 7.5 * roar_env + throb, clampf(real_dt * 6.0, 0.0, 1.0))
		if _end_monster_root != null:
			_end_monster_root.scale = Vector3.ONE * (1.0 + 0.11 * roar_env)
		if _sun_light != null and is_instance_valid(_sun_light):
			var roar_pulse_l := (0.5 + 0.5 * sin(rt_elapsed * 18.0)) * roar_env
			_sun_light.light_energy = maxf(_sun_light.light_energy, _sun_base_energy + roar_pulse_l * 1.15)

		# Animate stylized PSX acoustic shockwave pulses rolling down the canyon from the monster toward the cable & beam!
		for ring_d in _end_roar_rings:
			var r_age := rt_elapsed - float(ring_d["delay"])
			var rmi: MeshInstance3D = ring_d["node"]
			var rmat: ShaderMaterial = ring_d["mat"]
			if r_age > 0.0 and r_age < 1.55:
				var rp_t := r_age / 1.55
				var ease_r := 1.0 - pow(1.0 - rp_t, 1.6)
				rmi.visible = true
				rmi.position = Vector3(0.0, lerpf(445.0, -6.0, ease_r), lerpf(-3550.0, -1615.0, ease_r))
				var r_sc := lerpf(135.0, 740.0, ease_r)
				rmi.scale = Vector3(r_sc, r_sc, 1.0)
				var env_w := sin(rp_t * PI) * (1.0 - rp_t * 0.25)
				rmat.set_shader_parameter(&"progress", rp_t)
				rmat.set_shader_parameter(&"intensity", env_w * 1.15)
			else:
				rmi.visible = false

		# Once roar wave hits foreground (~0.30s into roar), cable & beam resonate violently until breaking point!
		if rt_elapsed >= 0.25 and _finish_t < 5.15:
			var res_p := clampf((rt_elapsed - 0.25) / 2.45, 0.0, 1.0)
			var vib_amp := lerpf(0.14, 0.68, res_p * res_p)
			var vib_x := sin(_finish_t * 92.0) * vib_amp
			var vib_z := cos(_finish_t * 71.0) * vib_amp * 0.50
			if _end_cable_top != null:
				_end_cable_top.position.x = vib_x
				_end_cable_top.rotation.z = vib_x * 0.11
			if _end_cable_bot != null:
				_end_cable_bot.position.x = vib_x * 1.25
				_end_cable_bot.rotation.z = -vib_x * 0.18
			if _end_beam != null:
				_end_beam.position = _end_beam_base_pos + Vector3(vib_x * 0.72, sin(_finish_t * 58.0) * vib_amp * 0.45, vib_z)
				_end_beam.rotation.z = sin(_finish_t * 46.0) * 0.085 * res_p
	else:
		for ring_d in _end_roar_rings:
			(ring_d["node"] as MeshInstance3D).visible = false

	# Phase 3a (5.15s): Suspension line snaps -> beam plummets right in front of the grinding player!
	if _finish_t >= 5.15 and not _end_snap_fired:
		_end_snap_fired = true
		_play_ending_sfx("res://assets/audio/world/hit_projectile_crack.ogg", 3.5, 0.78, &"Master")
		_play_ending_sfx("res://assets/audio/foley/metal_clank_01.ogg", 2.5, 0.70, &"Master")
		_end_beam_vel_y = -6.0

	if _end_snap_fired:
		if _end_cable_top != null:
			_end_cable_top.position.y += 32.0 * real_dt
			_end_cable_top.rotation.z += 2.8 * real_dt
		_end_beam_vel_y -= 48.0 * real_dt
		if _end_beam != null:
			_end_beam.position.y += _end_beam_vel_y * real_dt
			_end_beam.rotation.z += 0.38 * real_dt
			_end_beam.rotation.x += 0.20 * real_dt
		if _end_cable_bot != null and _end_beam != null:
			_end_cable_bot.position = _end_beam.position + Vector3(0.0, 4.6, 0.0)
			_end_cable_bot.rotation.z += 1.9 * real_dt

	# Phase 3b (5.65s): Beam smashes FinalEscapeRail right ahead -> pipes shatter & player launches/falls into the infinite abyss!
	if _finish_t >= 5.65 and not _end_impact_fired:
		_end_impact_fired = true
		_play_ending_sfx("res://assets/audio/world/explosion_3d.ogg", 3.5, 0.74, &"Master")
		_play_ending_sfx("res://assets/audio/world/gate_slam_shut.ogg", 3.0, 0.68, &"Master")
		_play_ending_sfx("res://assets/audio/foley/metal_slam_01.ogg", 2.5, 0.80, &"Master")
		_play_ending_sfx("res://assets/audio/foley/rubble_scatter_01.ogg", 2.5, 0.88, &"Master")
		if _end_final_rail != null and is_instance_valid(_end_final_rail):
			_end_final_rail.visible = false
		for item in _end_pipes:
			(item["node"] as MeshInstance3D).visible = true
		if _player != null and is_instance_valid(_player):
			_player._shake_trauma = 1.0
			_player._detach_rail()
			_player.velocity = Vector3(0.0, -2.5, -13.5)
			_player._spawn_parkour_particles(ending_shift + Vector3(0.0, -17.9, -1644.0), Vector3.UP, 1.6)
			_play_ending_sfx("res://assets/audio/world/wind_rush_loop.ogg", -9.0, 0.92, &"Master")

	if _end_impact_fired:
		for item in _end_pipes:
			var pn: MeshInstance3D = item["node"]
			var pv: Vector3 = item["vel"]
			pv.y -= 32.0 * real_dt
			item["vel"] = pv
			pn.position += pv * real_dt
			var pa: Vector3 = item["ang"]
			pn.rotation += pa * real_dt

	# Phase 4 (8.85s - 10.95s): Prolonged 3.2s dynamic freefall past the infinite towers, then smooth fadeout -> Level Completed
	var fade_start := 8.85
	var fade_dur := 2.10
	var fade_p := clampf((_finish_t - fade_start) / fade_dur, 0.0, 1.0)
	var smooth_p := fade_p * fade_p * (3.0 - 2.0 * fade_p)
	_curtain.color.a = smooth_p
	if _finish_t > 7.4:
		_fade_scene_audio(smoothstep(7.4, fade_start + fade_dur, _finish_t))
	if _alarm_3d != null:
		_alarm_3d.volume_db = lerpf(2.5, -44.0, smooth_p) - SIREN_CUT
	if _alarm_bed != null:
		_alarm_bed.volume_db = lerpf(-11.0, -48.0, smooth_p) - SIREN_CUT
	if fade_p >= 1.0 and not _finish_shown:
		_finish_shown = true
		_finish_stats.text = _get_finish_stats_text()
		_finish_root.visible = true
		_finish_root.modulate.a = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _finish_shown:
		var rev := clampf((_finish_t - (fade_start + fade_dur)) / 0.75, 0.0, 1.0)
		_finish_root.modulate.a = rev


func _update_eerie_soundscape(real_dt: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var p_pos := _player.global_position
	var prog := clampf((-p_pos.z) / maxf(total_course_length_z, 120.0), 0.0, 1.0)
	var time_creep := clampf(_elapsed / 320.0, 0.0, 0.34)
	_dread_level = clampf(prog * 0.78 + time_creep, 0.0, 1.0)

	var alarm_dist := lerpf(108.0, 16.0, _dread_level)
	var intro_amb_scale := 0.35 if _intro_active else 1.0
	if _intro_active and _intro_phase == 3:
		intro_amb_scale = lerpf(0.35, 1.0, clampf((_intro_t - 6.50) / 3.30, 0.0, 1.0))

	if _alarm_3d != null and _alarm_3d.is_inside_tree() and not _finish_active:
		var sway_x := sin(_elapsed * 0.28) * 14.0
		_alarm_3d.global_position = p_pos + Vector3(sway_x, 9.5, alarm_dist)
		var base_vol := lerpf(-10.0, 3.5, _dread_level) - (1.0 - intro_amb_scale) * 14.0
		_alarm_3d.volume_db = base_vol - SIREN_CUT
		_alarm_3d.pitch_scale = lerpf(0.86, 1.07, _dread_level) + sin(_elapsed * 0.68) * 0.022

	if _alarm_bed != null and not _finish_active:
		_alarm_bed.volume_db = lerpf(-23.0, -10.5, _dread_level) - (1.0 - intro_amb_scale) * 16.0 - SIREN_CUT
		_alarm_bed.pitch_scale = lerpf(0.83, 1.04, _dread_level) + cos(_elapsed * 0.45) * 0.016

	if _drone_player != null:
		_drone_player.volume_db = lerpf(-12.5, -6.5, _dread_level) - (1.0 - intro_amb_scale) * 7.0

	if _intro_active or _finish_active:
		return

	_numbers_cd -= real_dt
	if _numbers_cd <= 0.0 and _numbers_3d != null and _numbers_3d.is_inside_tree() and _numbers_3d.stream != null:
		_numbers_cd = randf_range(16.0, 26.0)
		var side := -1.0 if randf() < 0.5 else 1.0
		_numbers_3d.global_position = p_pos + Vector3(side * randf_range(28.0, 44.0), randf_range(10.0, 22.0), randf_range(-14.0, 18.0))
		_numbers_3d.pitch_scale = randf_range(0.88, 1.04)
		_numbers_3d.volume_db = lerpf(-7.5, -1.5, _dread_level)
		_numbers_3d.play()

	_pulse_cd -= real_dt
	if _pulse_cd <= 0.0 and _pulse_3d != null and _pulse_3d.is_inside_tree() and _pulse_3d.stream != null:
		_pulse_cd = lerpf(15.5, 8.5, _dread_level) + randf_range(-1.8, 2.2)
		_pulse_3d.global_position = p_pos + Vector3(randf_range(-16.0, 16.0), 13.0, alarm_dist * 0.80)
		_pulse_3d.pitch_scale = lerpf(0.84, 1.02, _dread_level) + randf_range(-0.04, 0.04)
		_pulse_3d.volume_db = lerpf(-7.0, 2.5, _dread_level)
		_pulse_3d.play()
		if _dread_level > 0.18 and not _prompt_active:
			_player._shake_trauma = maxf(_player._shake_trauma, lerpf(0.06, 0.18, _dread_level))
