class_name KineticAudio
extends Node


@export var player_path: NodePath

static var instance: KineticAudio = null
static var inside_flesh: float = 0.0
static var mute_steps: bool = false
static var hush_db: float = 0.0
static var _shared_streams: Dictionary = {}

const BUS_AMBIENCE := &"Ambience"
const BUS_FOLEY := &"SFX_Foley"
const BUS_WEAPONS := &"SFX_Weapons"
const BUS_WORLD := &"SFX_World"

var _player: PlayerController
var _muted: bool = false

var _sfx_2d_pool: Array[AudioStreamPlayer] = []
var _sfx_2d_idx: int = 0
var _sfx_3d_pool: Array[AudioStreamPlayer3D] = []
var _sfx_3d_idx: int = 0
var _death_sfx_player: AudioStreamPlayer
var _streams: Dictionary = {}

const OUT_AIR: StringName = &"Out_Air"
const OUT_WORLD: StringName = &"Out_World"
const OUT_SKY: StringName = &"Out_Sky"
const OPEN_HZ := 20500.0
const ROOM_HZ := 780.0
const GUT_HZ := 230.0
const ROOM_ECHO := 0.35
const WATER_HZ := 520.0
const ROOF_RAYS: Array[Vector4] = [
	Vector4(0.0, 1.0, 0.0, 0.28),
	Vector4(1.0, 1.0, 0.0, 0.12), Vector4(-1.0, 1.0, 0.0, 0.12), Vector4(0.0, 1.0, 1.0, 0.12), Vector4(0.0, 1.0, -1.0, 0.12),
	Vector4(1.0, 0.45, 1.0, 0.06), Vector4(-1.0, 0.45, 1.0, 0.06), Vector4(1.0, 0.45, -1.0, 0.06), Vector4(-1.0, 0.45, -1.0, 0.06),
]

static var indoors: float = 0.0
static var room_override: float = -1.0

var _roof: float = 0.0
var _out_cuts: Array[AudioEffectLowPassFilter] = []
var _out_gains: Array[AudioEffectAmplify] = []
var _amb_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _slide_player: AudioStreamPlayer
var _wall_player: AudioStreamPlayer
var _rail_player: AudioStreamPlayer
var _cable_player: AudioStreamPlayer

var _master_lp: AudioEffectLowPassFilter
var _hush: AudioEffectAmplify
var _foley_reverb: AudioEffectReverb
var _foley_delay: AudioEffectDelay
var _world_reverb: AudioEffectReverb
var _world_delay: AudioEffectDelay
var _weapon_reverb: AudioEffectReverb
var _weapon_delay: AudioEffectDelay

var _acoustics_timer: float = 0.0
var _enclosure_smooth: float = 0.35
var _avg_wall_dist_smooth: float = 28.0
var _dmg_muffle: float = 0.0
var _pause_muffled: bool = false
var _water_muffle: float = 0.0
var _creak_timer: float = 5.5
var _step_idx: int = 0
var _rail_clink_timer: float = 0.0
var _rail_was_grinding: bool = false
var _last_rail_variant: int = -1
var _last_land_ms: int = 0
var _last_whiz_ms: int = 0


func _ready() -> void:
	instance = self
	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController

	_setup_audio_buses()
	_load_audio_library()
	_setup_pools()
	_setup_continuous_loops()

	if _player != null:
		_player.kinetic_event.connect(_on_kinetic_event)
		_player.footstep_triggered.connect(_on_footstep)
		_player.perk_switched.connect(_on_perk_switched)
		_player.weapon_sfx_requested.connect(_on_weapon_sfx)
		_player.player_damaged.connect(_on_player_damaged)
		_player.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if instance == self:
		instance = null
	for p2 in _sfx_2d_pool:
		if is_instance_valid(p2):
			p2.stop()
			p2.stream = null
	for p3 in _sfx_3d_pool:
		if is_instance_valid(p3):
			p3.stop()
			p3.stream = null
	for lp in [_amb_player, _wind_player, _slide_player, _wall_player, _rail_player, _cable_player]:
		if lp != null and is_instance_valid(lp):
			lp.stop()
			lp.stream = null
	_sfx_2d_pool.clear()
	_sfx_3d_pool.clear()
	_streams.clear()
	if _master_lp != null:
		_master_lp.cutoff_hz = 20500.0


func _ensure_bus(bus_name: StringName, send_to: StringName = &"Master") -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send_to)
	while AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.remove_bus_effect(idx, 0)
	return idx


func _setup_audio_buses() -> void:
	var master_idx := 0
	while AudioServer.get_bus_effect_count(master_idx) > 0:
		AudioServer.remove_bus_effect(master_idx, 0)
	_master_lp = AudioEffectLowPassFilter.new()
	_master_lp.cutoff_hz = 20500.0
	_master_lp.resonance = 0.55
	AudioServer.add_bus_effect(master_idx, _master_lp)
	var deep_cut := AudioEffectHighPassFilter.new()
	deep_cut.cutoff_hz = 45.0
	deep_cut.resonance = 0.4
	deep_cut.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(master_idx, deep_cut)
	hush_db = 0.0
	_hush = AudioEffectAmplify.new()
	AudioServer.add_bus_effect(master_idx, _hush)
	var limiter := AudioEffectHardLimiter.new()
	limiter.pre_gain_db = 1.9
	limiter.ceiling_db = -1.0
	limiter.release = 0.14
	AudioServer.add_bus_effect(master_idx, limiter)

	var amb_idx := _ensure_bus(BUS_AMBIENCE, &"Master")
	AudioServer.set_bus_volume_db(amb_idx, -6.5)
	var amb_rev := AudioEffectReverb.new()
	amb_rev.room_size = 0.88
	amb_rev.damping = 0.62
	amb_rev.spread = 1.0
	amb_rev.hipass = 0.15
	amb_rev.dry = 0.85
	amb_rev.wet = 0.24
	AudioServer.add_bus_effect(amb_idx, amb_rev)

	var foley_idx := _ensure_bus(BUS_FOLEY, &"Master")
	AudioServer.set_bus_volume_db(foley_idx, -5.5)
	_foley_reverb = AudioEffectReverb.new()
	_foley_reverb.room_size = 0.62
	_foley_reverb.damping = 0.54
	_foley_reverb.spread = 0.85
	_foley_reverb.hipass = 0.24
	_foley_reverb.dry = 0.94
	_foley_reverb.wet = 0.24
	AudioServer.add_bus_effect(foley_idx, _foley_reverb)
	_foley_delay = AudioEffectDelay.new()
	_foley_delay.dry = 1.0
	_foley_delay.tap1_active = true
	_foley_delay.tap1_delay_ms = 165.0
	_foley_delay.tap1_level_db = -16.5
	_foley_delay.tap1_pan = -0.35
	_foley_delay.tap2_active = true
	_foley_delay.tap2_delay_ms = 310.0
	_foley_delay.tap2_level_db = -22.5
	_foley_delay.tap2_pan = 0.35
	_foley_delay.feedback_active = false
	AudioServer.add_bus_effect(foley_idx, _foley_delay)

	var wpn_idx := _ensure_bus(BUS_WEAPONS, &"Master")
	AudioServer.set_bus_volume_db(wpn_idx, 3.5)
	var eq := AudioEffectEQ6.new()
	eq.set_band_gain_db(0, 2.5)
	eq.set_band_gain_db(1, 3.5)
	eq.set_band_gain_db(2, 0.5)
	eq.set_band_gain_db(3, 1.5)
	eq.set_band_gain_db(4, 2.2)
	eq.set_band_gain_db(5, 1.0)
	AudioServer.add_bus_effect(wpn_idx, eq)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 2.6
	comp.gain = 4.5
	comp.attack_us = 180.0
	comp.release_ms = 70.0
	AudioServer.add_bus_effect(wpn_idx, comp)
	_weapon_reverb = AudioEffectReverb.new()
	_weapon_reverb.room_size = 0.68
	_weapon_reverb.damping = 0.56
	_weapon_reverb.spread = 0.92
	_weapon_reverb.hipass = 0.28
	_weapon_reverb.dry = 1.0
	_weapon_reverb.wet = 0.24
	AudioServer.add_bus_effect(wpn_idx, _weapon_reverb)
	_weapon_delay = AudioEffectDelay.new()
	_weapon_delay.dry = 1.0
	_weapon_delay.tap1_active = true
	_weapon_delay.tap1_delay_ms = 145.0
	_weapon_delay.tap1_level_db = -12.5
	_weapon_delay.tap1_pan = -0.42
	_weapon_delay.tap2_active = true
	_weapon_delay.tap2_delay_ms = 265.0
	_weapon_delay.tap2_level_db = -19.5
	_weapon_delay.tap2_pan = 0.42
	_weapon_delay.feedback_active = false
	AudioServer.add_bus_effect(wpn_idx, _weapon_delay)

	var world_idx := _ensure_bus(BUS_WORLD, &"Master")
	AudioServer.set_bus_volume_db(world_idx, -4.5)
	_world_reverb = AudioEffectReverb.new()
	_world_reverb.room_size = 0.84
	_world_reverb.damping = 0.48
	_world_reverb.spread = 0.92
	_world_reverb.hipass = 0.22
	_world_reverb.dry = 0.90
	_world_reverb.wet = 0.34
	AudioServer.add_bus_effect(world_idx, _world_reverb)
	_world_delay = AudioEffectDelay.new()
	_world_delay.dry = 1.0
	_world_delay.tap1_active = true
	_world_delay.tap1_delay_ms = 195.0
	_world_delay.tap1_level_db = -13.0
	_world_delay.tap1_pan = -0.40
	_world_delay.tap2_active = true
	_world_delay.tap2_delay_ms = 365.0
	_world_delay.tap2_level_db = -18.5
	_world_delay.tap2_pan = 0.40
	_world_delay.feedback_active = true
	_world_delay.feedback_delay_ms = 410.0
	_world_delay.feedback_level_db = -20.5
	_world_delay.feedback_lowpass = 1550.0
	AudioServer.add_bus_effect(world_idx, _world_delay)
	_setup_outside_buses()
	GameSettings.apply_audio_volumes()


func _setup_outside_buses() -> void:
	indoors = 0.0
	room_override = -1.0
	for pair: Array in [[OUT_AIR, BUS_AMBIENCE], [OUT_WORLD, BUS_WORLD], [OUT_SKY, &"Master"]]:
		var idx := _ensure_bus(pair[0], pair[1])
		var cut := AudioEffectLowPassFilter.new()
		cut.cutoff_hz = OPEN_HZ
		cut.resonance = 0.35
		cut.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(idx, cut)
		_out_cuts.append(cut)
		var gain := AudioEffectAmplify.new()
		AudioServer.add_bus_effect(idx, gain)
		_out_gains.append(gain)


func _update_outside(delta: float) -> void:
	var goal := room_override if room_override >= 0.0 else smoothstep(0.50, 0.94, _roof)
	indoors = move_toward(indoors, goal, delta * 2.6)
	var hz := OPEN_HZ * pow(ROOM_HZ / OPEN_HZ, indoors)
	hz = lerpf(hz, GUT_HZ, inside_flesh)
	var db := lerpf(-7.0 * indoors, -15.0, inside_flesh)
	for i in _out_cuts.size():
		_out_cuts[i].cutoff_hz = hz
		_out_gains[i].volume_db = db


func _update_hush(delta: float) -> void:
	var goal := -hush_db
	_hush.volume_db = goal if goal < _hush.volume_db else move_toward(_hush.volume_db, goal, delta * 4.0)


func _probe_roof(space: PhysicsDirectSpaceState3D, origin: Vector3) -> void:
	var shut := 0.0
	for ray in ROOF_RAYS:
		var way := Vector3(ray.x, ray.y, ray.z).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + way * 60.0, 1)
		q.collide_with_areas = false
		if not space.intersect_ray(q).is_empty():
			shut += ray.w
	_roof = shut


func _load_audio_library() -> void:
	if not _shared_streams.is_empty():
		_streams = _shared_streams
		return
	var paths := {
		"smg": "res://assets/audio/guns/smg.wav",
		"rifle": "res://assets/audio/guns/rifle.wav",
		"shotgun": "res://assets/audio/guns/shotgun.wav",
		"flak": "res://assets/audio/guns/flak.wav",
		"cock_down": "res://assets/audio/guns/cock_down.wav",
		"cock_up": "res://assets/audio/guns/cock_up.wav",
		"explosion": "res://assets/audio/guns/explosion.ogg",
		"explosion_3d": "res://assets/audio/world/explosion_3d.ogg",
		"rocket_launch": "res://assets/audio/guns/rocket_launch.ogg",
		"mortar_fire": "res://assets/audio/guns/mortar_fire.ogg",
		"shrapnel_fire": "res://assets/audio/guns/shrapnel_fire.ogg",
		"step_concrete_01": "res://assets/audio/foley/step_concrete_01.ogg",
		"step_concrete_02": "res://assets/audio/foley/step_concrete_02.ogg",
		"step_concrete_03": "res://assets/audio/foley/step_concrete_03.ogg",
		"step_concrete_04": "res://assets/audio/foley/step_concrete_04.ogg",
		"step_concrete_05": "res://assets/audio/foley/step_concrete_05.ogg",
		"step_concrete_06": "res://assets/audio/foley/step_concrete_06.ogg",
		"grip_step_01": "res://assets/audio/foley/grip_step_01.wav",
		"grip_step_02": "res://assets/audio/foley/grip_step_02.wav",
		"grip_step_03": "res://assets/audio/foley/grip_step_03.wav",
		"grip_step_04": "res://assets/audio/foley/grip_step_04.wav",
		"grip_on": "res://assets/audio/foley/grip_on.wav",
		"grip_off": "res://assets/audio/foley/grip_off.wav",
		"step_grit_01": "res://assets/audio/foley/step_grit_01.ogg",
		"step_grit_02": "res://assets/audio/foley/step_grit_02.ogg",
		"land_heavy_01": "res://assets/audio/foley/land_heavy_01.ogg",
		"land_heavy_02": "res://assets/audio/foley/land_heavy_02.ogg",
		"slam_concrete_01": "res://assets/audio/foley/slam_concrete_01.ogg",
		"slam_concrete_02": "res://assets/audio/foley/slam_concrete_02.ogg",
		"rubble_scatter_01": "res://assets/audio/foley/rubble_scatter_01.ogg",
		"rubble_scatter_02": "res://assets/audio/foley/rubble_scatter_02.ogg",
		"kick_impact_01": "res://assets/audio/foley/kick_impact_01.ogg",
		"kick_impact_02": "res://assets/audio/foley/kick_impact_02.ogg",
		"metal_clank_01": "res://assets/audio/foley/metal_clank_01.ogg",
		"metal_clank_02": "res://assets/audio/foley/metal_clank_02.ogg",
		"metal_clank_03": "res://assets/audio/foley/metal_clank_03.ogg",
		"rail_attach_01": "res://assets/audio/foley/rail_attach_01.ogg",
		"rail_attach_02": "res://assets/audio/foley/rail_attach_02.ogg",
		"rail_attach_03": "res://assets/audio/foley/rail_attach_03.ogg",
		"rail_attach_04": "res://assets/audio/foley/rail_attach_04.ogg",
		"metal_slam_01": "res://assets/audio/foley/metal_slam_01.ogg",
		"pad_spring_01": "res://assets/audio/foley/pad_spring_01.ogg",
		"pad_spring_02": "res://assets/audio/foley/pad_spring_02.ogg",
		"mech_latch_01": "res://assets/audio/foley/mech_latch_01.ogg",
		"mech_latch_02": "res://assets/audio/foley/mech_latch_02.ogg",
		"gear_equip_01": "res://assets/audio/foley/gear_equip_01.ogg",
		"gear_equip_02": "res://assets/audio/foley/gear_equip_02.ogg",
		"concrete_chip_01": "res://assets/audio/foley/concrete_chip_01.ogg",
		"concrete_chip_02": "res://assets/audio/foley/concrete_chip_02.ogg",
		"armor_hit_01": "res://assets/audio/foley/armor_hit_01.ogg",
		"armor_hit_02": "res://assets/audio/foley/armor_hit_02.ogg",
		"armor_hit_03": "res://assets/audio/foley/armor_hit_03.ogg",
		"enemy_collapse_01": "res://assets/audio/foley/enemy_collapse_01.ogg",
		"enemy_collapse_02": "res://assets/audio/foley/enemy_collapse_02.ogg",
		"enemy_collapse_03": "res://assets/audio/foley/enemy_collapse_03.ogg",
		"gate_heavy_01": "res://assets/audio/foley/gate_heavy_01.ogg",
		"flesh_smash_01": "res://assets/audio/flesh/flesh_smash_01.wav",
		"flesh_smash_02": "res://assets/audio/flesh/flesh_smash_02.wav",
		"flesh_smash_03": "res://assets/audio/flesh/flesh_smash_03.wav",
		"organ_pop_01": "res://assets/audio/flesh/organ_pop_01.wav",
		"organ_pop_02": "res://assets/audio/flesh/organ_pop_02.wav",
		"organ_pop_03": "res://assets/audio/flesh/organ_pop_03.wav",
		"organ_pop_04": "res://assets/audio/flesh/organ_pop_04.wav",
		"flesh_bite_01": "res://assets/audio/flesh/flesh_bite_01.wav",
		"flesh_burst_01": "res://assets/audio/flesh/flesh_burst_01.wav",
		"wing_beat_01": "res://assets/audio/flesh/wing_beat_01.wav",
		"wing_beat_02": "res://assets/audio/flesh/wing_beat_02.wav",
		"wing_beat_03": "res://assets/audio/flesh/wing_beat_03.wav",
		"old_heart_01": "res://assets/audio/flesh/old_heart_01.wav",
		"old_crash_01": "res://assets/audio/flesh/old_crash_01.wav",
		"icon_scrape": "res://assets/audio/bunker/icon_scrape.wav",
		"icon_wake": "res://assets/audio/bunker/icon_wake.wav",
		"icon_strike": "res://assets/audio/bunker/icon_strike.wav",
		"censer_open": "res://assets/audio/bunker/censer_open.wav",
		"censer_throw": "res://assets/audio/bunker/censer_throw.wav",
		"grasp_slap_01": "res://assets/audio/bunker/grasp_slap_01.wav",
		"grasp_slap_02": "res://assets/audio/bunker/grasp_slap_02.wav",
		"grasp_slap_03": "res://assets/audio/bunker/grasp_slap_03.wav",
		"grasp_slap_04": "res://assets/audio/bunker/grasp_slap_04.wav",
		"grasp_crack_01": "res://assets/audio/bunker/grasp_crack_01.wav",
		"grasp_crack_02": "res://assets/audio/bunker/grasp_crack_02.wav",
		"grasp_crack_03": "res://assets/audio/bunker/grasp_crack_03.wav",
		"grasp_clap": "res://assets/audio/bunker/grasp_clap.wav",
		"grasp_run": "res://assets/audio/bunker/grasp_run.wav",
		"grasp_applause": "res://assets/audio/bunker/grasp_applause.wav",
		"grasp_open": "res://assets/audio/bunker/grasp_open.wav",
		"grasp_rub": "res://assets/audio/bunker/grasp_rub.wav",
		"grasp_lunge": "res://assets/audio/bunker/grasp_lunge.wav",
		"grasp_grab": "res://assets/audio/bunker/grasp_grab.wav",
		"grasp_crush": "res://assets/audio/bunker/grasp_crush.wav",
		"flood_horn": "res://assets/audio/bunker/flood_horn.wav",
		"splash_big": "res://assets/audio/bunker/splash_big.wav",
		"splash_out": "res://assets/audio/bunker/splash_out.wav",
		"splash_step_01": "res://assets/audio/bunker/splash_step_01.wav",
		"splash_step_02": "res://assets/audio/bunker/splash_step_02.wav",
		"splash_step_03": "res://assets/audio/bunker/splash_step_03.wav",
		"lung_beat": "res://assets/audio/bunker/lung_beat.wav",
		"lung_gasp": "res://assets/audio/bunker/lung_gasp.wav",
		"incense_burst": "res://assets/audio/bunker/incense_burst.wav",
		"seraph_choir_low": "res://assets/audio/bunker/seraph_choir_low.wav",
		"seraph_choir_high": "res://assets/audio/bunker/seraph_choir_high.wav",
		"seraph_beam": "res://assets/audio/bunker/seraph_beam.wav",
		"seraph_feather": "res://assets/audio/bunker/seraph_feather.wav",
		"seraph_grip": "res://assets/audio/bunker/seraph_grip.wav",
		"hammer_pass": "res://assets/audio/bunker/hammer_pass.wav",
		"laser_burn": "res://assets/audio/bunker/laser_burn.wav",
		"duct_bang_01": "res://assets/audio/bunker/duct_bang_01.wav",
		"duct_bang_02": "res://assets/audio/bunker/duct_bang_02.wav",
		"duct_bang_03": "res://assets/audio/bunker/duct_bang_03.wav",
		"duct_scratch_01": "res://assets/audio/bunker/duct_scratch_01.wav",
		"duct_scratch_02": "res://assets/audio/bunker/duct_scratch_02.wav",
		"stalker_breath_01": "res://assets/audio/bunker/stalker_breath_01.wav",
		"stalker_breath_02": "res://assets/audio/bunker/stalker_breath_02.wav",
		"stalker_step_01": "res://assets/audio/bunker/stalker_step_01.wav",
		"stalker_step_02": "res://assets/audio/bunker/stalker_step_02.wav",
		"stalker_step_03": "res://assets/audio/bunker/stalker_step_03.wav",
		"pipe_knock_01": "res://assets/audio/bunker/pipe_knock_01.wav",
		"pipe_knock_02": "res://assets/audio/bunker/pipe_knock_02.wav",
		"metal_moan_01": "res://assets/audio/bunker/metal_moan_01.wav",
		"metal_moan_02": "res://assets/audio/bunker/metal_moan_02.wav",
		"stalker_step_04": "res://assets/audio/bunker/stalker_step_04.wav",
		"far_door_01": "res://assets/audio/bunker/far_door_01.wav",
		"far_door_02": "res://assets/audio/bunker/far_door_02.wav",
		"far_door_03": "res://assets/audio/bunker/far_door_03.wav",
		"far_steps_01": "res://assets/audio/bunker/far_steps_01.wav",
		"far_steps_02": "res://assets/audio/bunker/far_steps_02.wav",
		"door_pound_01": "res://assets/audio/bunker/door_pound_01.wav",
		"door_pound_02": "res://assets/audio/bunker/door_pound_02.wav",
		"lamp_click": "res://assets/audio/bunker/lamp_click.wav",
		"lamp_fizz": "res://assets/audio/bunker/lamp_fizz.wav",
		"press_slam": "res://assets/audio/bunker/press_slam.wav",
		"tube_shot": "res://assets/audio/bunker/tube_shot.wav",
		"dread_hit": "res://assets/audio/bunker/dread_hit.wav",
		"pipe_burst_01": "res://assets/audio/bunker/pipe_burst_01.wav",
		"pipe_burst_02": "res://assets/audio/bunker/pipe_burst_02.wav",
		"bug_die": "res://assets/audio/frost/bug_die.wav",
		"bug_horn": "res://assets/audio/frost/bug_horn.wav",
		"bug_hurt": "res://assets/audio/frost/bug_hurt.wav",
		"bug_radio": "res://assets/audio/frost/bug_radio.wav",
		"bug_rev": "res://assets/audio/frost/bug_rev.wav",
		"bug_step_01": "res://assets/audio/frost/bug_step_01.wav",
		"bug_step_02": "res://assets/audio/frost/bug_step_02.wav",
		"bug_step_03": "res://assets/audio/frost/bug_step_03.wav",
		"cart_clack": "res://assets/audio/frost/cart_clack.wav",
		"cart_roll": "res://assets/audio/frost/cart_roll.wav",
		"drum_turn": "res://assets/audio/frost/drum_turn.wav",
		"ice_break_01": "res://assets/audio/frost/ice_break_01.wav",
		"ice_break_02": "res://assets/audio/frost/ice_break_02.wav",
		"ice_crack_01": "res://assets/audio/frost/ice_crack_01.wav",
		"ice_crack_02": "res://assets/audio/frost/ice_crack_02.wav",
		"ice_crack_03": "res://assets/audio/frost/ice_crack_03.wav",
		"ice_freeze": "res://assets/audio/frost/ice_freeze.wav",
		"ice_step_01": "res://assets/audio/frost/ice_step_01.wav",
		"ice_step_02": "res://assets/audio/frost/ice_step_02.wav",
		"ice_step_03": "res://assets/audio/frost/ice_step_03.wav",
		"mimic_bite": "res://assets/audio/frost/mimic_bite.wav",
		"mimic_rattle_01": "res://assets/audio/frost/mimic_rattle_01.wav",
		"mimic_rattle_02": "res://assets/audio/frost/mimic_rattle_02.wav",
		"mimic_step_01": "res://assets/audio/frost/mimic_step_01.wav",
		"mimic_step_02": "res://assets/audio/frost/mimic_step_02.wav",
		"mimic_step_03": "res://assets/audio/frost/mimic_step_03.wav",
		"mimic_wake": "res://assets/audio/frost/mimic_wake.wav",
		"rack_arm": "res://assets/audio/frost/rack_arm.wav",
		"rack_fire_01": "res://assets/audio/frost/rack_fire_01.wav",
		"rack_fire_02": "res://assets/audio/frost/rack_fire_02.wav",
		"rocket_loop": "res://assets/audio/frost/rocket_loop.wav",
		"storm_loop": "res://assets/audio/storm/storm_loop.wav",
		"aurora_song": "res://assets/audio/aurora/aurora_song.wav",
		"aurora_rush": "res://assets/audio/aurora/aurora_rush.wav",
		"aurora_lash_01": "res://assets/audio/aurora/aurora_lash_01.wav",
		"aurora_lash_02": "res://assets/audio/aurora/aurora_lash_02.wav",
		"aurora_lash_03": "res://assets/audio/aurora/aurora_lash_03.wav",
		"aurora_warn": "res://assets/audio/aurora/aurora_warn.wav",
		"aurora_cry_01": "res://assets/audio/aurora/aurora_cry_01.wav",
		"aurora_cry_02": "res://assets/audio/aurora/aurora_cry_02.wav",
		"aurora_cry_03": "res://assets/audio/aurora/aurora_cry_03.wav",
		"aurora_burst": "res://assets/audio/aurora/aurora_burst.wav",
		"aurora_hit_01": "res://assets/audio/aurora/aurora_hit_01.wav",
		"aurora_hit_02": "res://assets/audio/aurora/aurora_hit_02.wav",
		"aurora_hit_03": "res://assets/audio/aurora/aurora_hit_03.wav",
		"aurora_fade": "res://assets/audio/aurora/aurora_fade.wav",
		"yard_horn": "res://assets/audio/aurora/yard_horn.wav",
		"deck_lift_01": "res://assets/audio/aurora/deck_lift_01.wav",
		"deck_lift_02": "res://assets/audio/aurora/deck_lift_02.wav",
		"jet_start": "res://assets/audio/aurora/jet_start.wav",
		"jet_loop": "res://assets/audio/aurora/jet_loop.wav",
		"rail_clack": "res://assets/audio/aurora/rail_clack.wav",
		"train_horn": "res://assets/audio/aurora/train_horn.wav",
		"line_bell": "res://assets/audio/storm/line_bell.wav",
		"gust_01": "res://assets/audio/storm/gust_01.wav",
		"gust_02": "res://assets/audio/storm/gust_02.wav",
		"front_roll": "res://assets/audio/storm/front_roll.wav",
		"frost_creep_01": "res://assets/audio/storm/frost_creep_01.wav",
		"frost_creep_02": "res://assets/audio/storm/frost_creep_02.wav",
		"frost_creep_03": "res://assets/audio/storm/frost_creep_03.wav",
		"frost_creep_04": "res://assets/audio/storm/frost_creep_04.wav",
		"shiver_01": "res://assets/audio/storm/shiver_01.wav",
		"shiver_02": "res://assets/audio/storm/shiver_02.wav",
		"shiver_03": "res://assets/audio/storm/shiver_03.wav",
		"coke_loop": "res://assets/audio/storm/coke_loop.wav",
		"coke_lit": "res://assets/audio/storm/coke_lit.wav",
		"coke_out": "res://assets/audio/storm/coke_out.wav",
		"lamp_burst_01": "res://assets/audio/storm/lamp_burst_01.wav",
		"lamp_burst_02": "res://assets/audio/storm/lamp_burst_02.wav",
		"frozen_end": "res://assets/audio/storm/frozen_end.wav",
		"sinew_loop": "res://assets/audio/bunker/sinew_loop.wav",
		"sinew_taut": "res://assets/audio/bunker/sinew_taut.wav",
		"sinew_warn": "res://assets/audio/bunker/sinew_warn.wav",
		"sinew_rise": "res://assets/audio/bunker/sinew_rise.wav",
		"sinew_draw": "res://assets/audio/bunker/sinew_draw.wav",
		"sinew_whip": "res://assets/audio/bunker/sinew_whip.wav",
		"sinew_rush": "res://assets/audio/bunker/sinew_rush.wav",
		"sinew_leap": "res://assets/audio/bunker/sinew_leap.wav",
		"sinew_slam": "res://assets/audio/bunker/sinew_slam.wav",
		"sinew_spit": "res://assets/audio/bunker/sinew_spit.wav",
		"sinew_land": "res://assets/audio/bunker/sinew_land.wav",
		"sinew_harpoon": "res://assets/audio/bunker/sinew_harpoon.wav",
		"sinew_bind": "res://assets/audio/bunker/sinew_bind.wav",
		"sinew_stick": "res://assets/audio/bunker/sinew_stick.wav",
		"sinew_snap": "res://assets/audio/bunker/sinew_snap.wav",
		"sinew_wake": "res://assets/audio/bunker/sinew_wake.wav",
		"sinew_scream": "res://assets/audio/bunker/sinew_scream.wav",
		"sinew_die": "res://assets/audio/bunker/sinew_die.wav",
		"sinew_morph_01": "res://assets/audio/bunker/sinew_morph_01.wav",
		"sinew_morph_02": "res://assets/audio/bunker/sinew_morph_02.wav",
		"sinew_morph_03": "res://assets/audio/bunker/sinew_morph_03.wav",
		"sinew_stab_01": "res://assets/audio/bunker/sinew_stab_01.wav",
		"sinew_stab_02": "res://assets/audio/bunker/sinew_stab_02.wav",
		"sinew_stab_03": "res://assets/audio/bunker/sinew_stab_03.wav",
		"sinew_step_01": "res://assets/audio/bunker/sinew_step_01.wav",
		"sinew_step_02": "res://assets/audio/bunker/sinew_step_02.wav",
		"sinew_step_03": "res://assets/audio/bunker/sinew_step_03.wav",
		"sinew_hit_01": "res://assets/audio/bunker/sinew_hit_01.wav",
		"sinew_hit_02": "res://assets/audio/bunker/sinew_hit_02.wav",
		"sinew_hit_03": "res://assets/audio/bunker/sinew_hit_03.wav",
		"debris_fall_01": "res://assets/audio/breaking/debris_fall_01.ogg",
		"debris_fall_02": "res://assets/audio/breaking/debris_fall_02.ogg",
		"debris_fall_03": "res://assets/audio/breaking/debris_fall_03.ogg",
		"glass_break_01": "res://assets/audio/breaking/glass_break_01.ogg",
		"glass_break_02": "res://assets/audio/breaking/glass_break_02.ogg",
		"glass_break_03": "res://assets/audio/breaking/glass_break_03.ogg",
		"glass_break_04": "res://assets/audio/breaking/glass_break_04.ogg",
		"glass_break_05": "res://assets/audio/breaking/glass_break_05.ogg",
		"glass_break_06": "res://assets/audio/breaking/glass_break_06.ogg",
		"door_smash_01": "res://assets/audio/breaking/door_smash_01.wav",
		"door_smash_02": "res://assets/audio/breaking/door_smash_02.wav",
		"door_smash_03": "res://assets/audio/breaking/door_smash_03.wav",
		"window_smash_01": "res://assets/audio/breaking/window_smash_01.wav",
		"window_smash_02": "res://assets/audio/breaking/window_smash_02.wav",
		"window_smash_03": "res://assets/audio/breaking/window_smash_03.wav",
		"wall_smash_01": "res://assets/audio/breaking/wall_smash_01.wav",
		"wall_smash_02": "res://assets/audio/breaking/wall_smash_02.wav",
		"wall_smash_03": "res://assets/audio/breaking/wall_smash_03.wav",
		"glass_fall_01": "res://assets/audio/breaking/glass_fall_01.ogg",
		"glass_fall_02": "res://assets/audio/breaking/glass_fall_02.ogg",
		"glass_fall_03": "res://assets/audio/breaking/glass_fall_03.ogg",
		"glass_fall_04": "res://assets/audio/breaking/glass_fall_04.ogg",
		"glass_hit_01": "res://assets/audio/breaking/glass_hit_01.ogg",
		"glass_hit_02": "res://assets/audio/breaking/glass_hit_02.ogg",
		"heavy_hit_01": "res://assets/audio/breaking/heavy_hit_01.ogg",
		"heavy_hit_02": "res://assets/audio/breaking/heavy_hit_02.ogg",
		"heavy_hit_03": "res://assets/audio/breaking/heavy_hit_03.ogg",
		"metal_fall_01": "res://assets/audio/breaking/metal_fall_01.ogg",
		"metal_fall_02": "res://assets/audio/breaking/metal_fall_02.ogg",
		"metal_hit_01": "res://assets/audio/breaking/metal_hit_01.ogg",
		"metal_hit_02": "res://assets/audio/breaking/metal_hit_02.ogg",
		"metal_hit_03": "res://assets/audio/breaking/metal_hit_03.ogg",
		"rock_break_01": "res://assets/audio/breaking/rock_break_01.ogg",
		"rock_break_02": "res://assets/audio/breaking/rock_break_02.ogg",
		"rock_break_03": "res://assets/audio/breaking/rock_break_03.ogg",
		"rock_fall_01": "res://assets/audio/breaking/rock_fall_01.ogg",
		"rock_fall_02": "res://assets/audio/breaking/rock_fall_02.ogg",
		"rock_fall_03": "res://assets/audio/breaking/rock_fall_03.ogg",
		"wood_break_01": "res://assets/audio/breaking/wood_break_01.ogg",
		"wood_break_02": "res://assets/audio/breaking/wood_break_02.ogg",
		"wood_break_03": "res://assets/audio/breaking/wood_break_03.ogg",
		"wood_break_04": "res://assets/audio/breaking/wood_break_04.ogg",
		"wood_fall_01": "res://assets/audio/breaking/wood_fall_01.ogg",
		"wood_fall_02": "res://assets/audio/breaking/wood_fall_02.ogg",
		"wood_hit_01": "res://assets/audio/breaking/wood_hit_01.ogg",
		"wood_hit_02": "res://assets/audio/breaking/wood_hit_02.ogg",
		"wood_hit_03": "res://assets/audio/breaking/wood_hit_03.ogg",
		"paper_burst_01": "res://assets/audio/breaking/paper_burst_01.wav",
		"paper_burst_02": "res://assets/audio/breaking/paper_burst_02.wav",
		"paper_burst_03": "res://assets/audio/breaking/paper_burst_03.wav",
		"zap_01": "res://assets/audio/breaking/zap_01.wav",
		"zap_02": "res://assets/audio/breaking/zap_02.wav",
		"zap_03": "res://assets/audio/breaking/zap_03.wav",
		"steam_hiss_01": "res://assets/audio/breaking/steam_hiss_01.wav",
		"acid_burn_01": "res://assets/audio/breaking/acid_burn_01.wav",
		"ambience_megastructure": "res://assets/audio/world/ambience_megastructure.ogg",
		"wind_rush_loop": "res://assets/audio/world/wind_rush_loop.ogg",
		"slide_concrete_loop": "res://assets/audio/world/slide_concrete_loop.ogg",
		"wallrun_scrape_loop": "res://assets/audio/world/wallrun_scrape_loop.ogg",
		"rail_grind_loop": "res://assets/audio/world/rail_grind_loop.ogg",
		"rail_grind_01": "res://assets/audio/world/rail_grind_01.ogg",
		"rail_grind_02": "res://assets/audio/world/rail_grind_02.ogg",
		"rail_grind_03": "res://assets/audio/world/rail_grind_03.ogg",
		"rail_grind_04": "res://assets/audio/world/rail_grind_04.ogg",
		"cable_tension_loop": "res://assets/audio/world/cable_tension_loop.ogg",
		"rocket_thruster_loop": "res://assets/audio/world/rocket_thruster_loop.ogg",
		"bullet_whiz_01": "res://assets/audio/world/bullet_whiz_01.ogg",
		"bullet_whiz_02": "res://assets/audio/world/bullet_whiz_02.ogg",
		"cable_creak_01": "res://assets/audio/world/cable_creak_01.ogg",
		"cable_creak_02": "res://assets/audio/world/cable_creak_02.ogg",
		"struct_screech_01": "res://assets/audio/world/struct_screech_01.ogg",
		"struct_screech_02": "res://assets/audio/world/struct_screech_02.ogg",
		"struct_screech_03": "res://assets/audio/world/struct_screech_03.ogg",
		"struct_screech_04": "res://assets/audio/world/struct_screech_04.ogg",
		"blast_door_unlatch": "res://assets/audio/world/blast_door_unlatch.ogg",
		"pneumatic_boost": "res://assets/audio/world/pneumatic_boost.ogg",
		"grapple_zip": "res://assets/audio/world/grapple_zip.ogg",
		"enemy_charge": "res://assets/audio/world/enemy_charge.ogg",
		"enemy_shot_burst": "res://assets/audio/world/enemy_shot_burst.ogg",
		"enemy_shot_heavy": "res://assets/audio/world/enemy_shot_heavy.ogg",
		"player_hit_thud": "res://assets/audio/world/player_hit_thud.ogg",
		"hit_laser_sear": "res://assets/audio/world/hit_laser_sear.ogg",
		"hit_blast_concuss": "res://assets/audio/world/hit_blast_concuss.ogg",
		"hit_bite_slash": "res://assets/audio/world/hit_bite_slash.ogg",
		"hit_shockwave_ring": "res://assets/audio/world/hit_shockwave_ring.ogg",
		"hit_projectile_crack": "res://assets/audio/world/hit_projectile_crack.ogg",
		"hit_void_crush": "res://assets/audio/world/hit_void_crush.ogg",
		"death_flatline": "res://assets/audio/world/death_flatline.ogg",
		"death_meaty_burst": "res://assets/audio/world/death_meaty_burst.ogg",
		"gate_slam_shut": "res://assets/audio/world/gate_slam_shut.ogg",
		"title_baaam": "res://assets/audio/world/title_baaam.ogg",
	}
	var loop_keys := [
		"ambience_megastructure",
		"wind_rush_loop",
		"slide_concrete_loop",
		"wallrun_scrape_loop",
		"rail_grind_loop",
		"rail_grind_01",
		"rail_grind_02",
		"rail_grind_03",
		"rail_grind_04",
		"cable_tension_loop",
		"rocket_thruster_loop",
	]
	for k in paths.keys():
		var p: String = paths[k]
		if ResourceLoader.exists(p):
			var st := ResourceLoader.load(p) as AudioStream
			if st != null:
				if k == "sinew_loop" or k == "sinew_taut" or k == "bug_radio" or k == "rocket_loop" or k == "drum_turn" or k == "cart_roll" or k == "coke_loop" or k == "storm_loop":
					st = get_loop(paths[k])
				if loop_keys.has(k) and st is AudioStreamOggVorbis:
					(st as AudioStreamOggVorbis).loop = true
				_shared_streams[k] = st
	_streams = _shared_streams


func _setup_pools() -> void:
	for i in range(18):
		var sp := AudioStreamPlayer.new()
		sp.bus = BUS_FOLEY
		add_child(sp)
		_sfx_2d_pool.append(sp)

	_death_sfx_player = AudioStreamPlayer.new()
	_death_sfx_player.bus = &"Master"
	_death_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	if _streams.has("death_meaty_burst"):
		_death_sfx_player.stream = _streams["death_meaty_burst"] as AudioStream
	elif _streams.has("death_flatline"):
		_death_sfx_player.stream = _streams["death_flatline"] as AudioStream
	add_child(_death_sfx_player)

	for i in range(28):
		var sp3 := AudioStreamPlayer3D.new()
		sp3.bus = BUS_WORLD
		sp3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		sp3.unit_size = 11.0
		sp3.max_distance = 145.0
		sp3.max_db = 4.0
		sp3.attenuation_filter_cutoff_hz = 3600.0
		sp3.attenuation_filter_db = -18.0
		sp3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		add_child(sp3)
		_sfx_3d_pool.append(sp3)


func _make_loop_player(key: String, bus_name: StringName, start_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = start_db
	if _streams.has(key):
		p.stream = _streams[key] as AudioStream
	add_child(p)
	if p.stream != null:
		p.play()
	return p


func _setup_continuous_loops() -> void:
	_amb_player = _make_loop_player("ambience_megastructure", OUT_AIR, -13.5)
	_wind_player = _make_loop_player("wind_rush_loop", BUS_AMBIENCE, -60.0)
	_slide_player = _make_loop_player("slide_concrete_loop", BUS_FOLEY, -60.0)
	_wall_player = _make_loop_player("wallrun_scrape_loop", BUS_FOLEY, -60.0)
	_rail_player = _make_loop_player("rail_grind_loop", BUS_FOLEY, -60.0)
	_cable_player = _make_loop_player("cable_tension_loop", BUS_FOLEY, -60.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_audio"):
		_muted = not _muted
		AudioServer.set_bus_mute(0, _muted)


func _pick(keys: Array[String]) -> String:
	return keys[randi() % keys.size()]


func play_2d(key: String, vol_db: float = 0.0, pitch_base: float = 1.0, jitter: float = 0.05, bus_name: StringName = BUS_FOLEY) -> void:
	if mute_steps and bus_name == BUS_FOLEY:
		return
	if _muted or _sfx_2d_pool.is_empty() or not _streams.has(key):
		return
	var sp := _sfx_2d_pool[_sfx_2d_idx]
	_sfx_2d_idx = (_sfx_2d_idx + 1) % _sfx_2d_pool.size()
	sp.stop()
	sp.bus = bus_name
	sp.stream = _streams[key] as AudioStream
	sp.volume_db = vol_db
	sp.pitch_scale = clampf(pitch_base + randf_range(-jitter, jitter), 0.45, 2.1)
	sp.play()


func play_3d(key: String, world_pos: Vector3, vol_db: float = 0.0, pitch_base: float = 1.0, jitter: float = 0.06, unit_sz: float = 12.0, max_dist: float = 145.0, bus_name: StringName = BUS_WORLD) -> void:
	if mute_steps and bus_name == BUS_FOLEY:
		return
	if _muted or _sfx_3d_pool.is_empty() or not _streams.has(key):
		return
	var sp := _sfx_3d_pool[_sfx_3d_idx]
	_sfx_3d_idx = (_sfx_3d_idx + 1) % _sfx_3d_pool.size()
	sp.stop()
	sp.bus = bus_name
	sp.stream = _streams[key] as AudioStream
	sp.global_position = world_pos
	sp.unit_size = unit_sz
	sp.max_distance = max_dist
	sp.volume_db = vol_db
	sp.pitch_scale = clampf(pitch_base + randf_range(-jitter, jitter), 0.45, 2.1)
	sp.play()


static func play_world_3d(key: String, world_pos: Vector3, vol_db: float = 0.0, pitch_base: float = 1.0, jitter: float = 0.06, unit_sz: float = 12.0, max_dist: float = 145.0, bus_name: StringName = BUS_WORLD) -> void:
	if instance != null and is_instance_valid(instance):
		instance.play_3d(key, world_pos, vol_db, pitch_base, jitter, unit_sz, max_dist, bus_name)


static func get_loop(path: String) -> AudioStreamWAV:
	var wav := load(path).duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav


static func play_any_3d(stem: String, count: int, world_pos: Vector3, vol_db: float, pitch: float, delay: float = 0.0) -> void:
	if instance == null or not is_instance_valid(instance):
		return
	var key := "%s_%02d" % [stem, randi() % count + 1]
	if delay <= 0.0:
		instance.play_3d(key, world_pos, vol_db, pitch, 0.09, 24.0, 170.0, BUS_WORLD)
		return
	instance.get_tree().create_timer(delay).timeout.connect(play_world_3d.bind(key, world_pos, vol_db, pitch, 0.09, 24.0, 170.0, BUS_WORLD))


static func play_body_smash(stem: String) -> void:
	if instance != null and is_instance_valid(instance):
		instance.play_2d("%s_smash_%02d" % [stem, randi() % 3 + 1], 0.0 if stem == "flesh" else 4.5, 0.96, 0.05, BUS_WORLD if stem == "flesh" else BUS_WEAPONS)


static func play_break_glass(pos: Vector3, big: bool) -> void:
	play_any_3d("window_smash", 3, pos, 9.0, 0.86 if big else 1.0)
	if big:
		play_any_3d("window_smash", 3, pos, 5.0, 0.70, 0.05)
		play_any_3d("metal_fall", 2, pos, 2.0, 0.78, 0.22)
		play_any_3d("glass_fall", 4, pos + Vector3.DOWN * 2.0, 1.0, 0.82, 0.62)


static func play_break_wood(pos: Vector3, big: bool, has_steel: bool) -> void:
	play_any_3d("door_smash", 3, pos, 9.0, 0.84 if big else 1.0)
	if has_steel:
		play_any_3d("metal_hit", 3, pos, 1.0, 0.86, 0.02)
	if big:
		play_any_3d("wood_break", 4, pos, 5.0, 0.60, 0.09)
		play_any_3d("debris_fall", 3, pos + Vector3.DOWN, 2.0, 0.82, 0.24)
		play_any_3d("wood_fall", 2, pos + Vector3.DOWN * 2.0, 1.0, 0.70, 0.48)


static func play_break_stone(pos: Vector3) -> void:
	play_any_3d("wall_smash", 3, pos, 10.0, 0.92)
	play_any_3d("rock_fall", 3, pos + Vector3.DOWN, 4.0, 0.74, 0.34)
	play_any_3d("rock_fall", 3, pos + Vector3.DOWN * 2.0, 2.0, 0.92, 0.70)


static func play_gate_slam(world_pos: Vector3) -> void:
	if instance != null and is_instance_valid(instance):
		instance.play_3d("gate_slam_shut", world_pos, 3.5, 1.0, 0.03, 18.0, 120.0, BUS_WORLD)
		instance.play_2d("gate_slam_shut", -3.0, 0.96, 0.02, BUS_WORLD)


static func play_title_baaam() -> void:
	if instance != null and is_instance_valid(instance):
		instance.play_2d("title_baaam", 1.5, 1.0, 0.01, &"Master")


static func play_death_cue() -> void:
	if instance == null or not is_instance_valid(instance) or instance._muted:
		return
	if instance._death_sfx_player != null and instance._death_sfx_player.stream != null:
		instance._death_sfx_player.stop()
		instance._death_sfx_player.volume_db = 2.4
		instance._death_sfx_player.pitch_scale = randf_range(0.95, 1.05)
		instance._death_sfx_player.play()


static func play_flat(key: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if instance != null and is_instance_valid(instance):
		instance.play_2d(key, vol_db, pitch, 0.03, BUS_WORLD)


static func set_water_muffle(amount: float) -> void:
	if instance != null and is_instance_valid(instance):
		instance._water_muffle = amount


static func set_pause_muffle(paused: bool) -> void:
	if instance != null and is_instance_valid(instance):
		instance._pause_muffled = paused
		if instance._master_lp != null:
			instance._master_lp.cutoff_hz = 760.0 if paused else 20500.0


static func play_bullet_whiz_3d(world_pos: Vector3, speed_ratio: float = 1.0) -> void:
	if instance == null or not is_instance_valid(instance) or instance._muted:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - instance._last_whiz_ms < 85:
		return
	instance._last_whiz_ms = now_ms
	var k := "bullet_whiz_01" if (randi() % 2 == 0) else "bullet_whiz_02"
	instance.play_3d(k, world_pos, -4.5, clampf(0.88 + speed_ratio * 0.25, 0.78, 1.38), 0.08, 7.0, 42.0, BUS_WORLD)


static func attach_loop_3d(parent_node: Node3D, key: String, vol_db: float = -4.0, unit_sz: float = 9.0, max_dist: float = 90.0) -> AudioStreamPlayer3D:
	if instance == null or not is_instance_valid(instance) or parent_node == null:
		return null
	if not instance._streams.has(key):
		return null
	var sp := AudioStreamPlayer3D.new()
	sp.bus = BUS_WORLD
	sp.stream = instance._streams[key] as AudioStream
	sp.volume_db = vol_db
	sp.unit_size = unit_sz
	sp.max_distance = max_dist
	sp.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	sp.attenuation_filter_cutoff_hz = 3200.0
	sp.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	parent_node.add_child(sp)
	sp.play()
	return sp


func _on_weapon_sfx(key: String, vol_db: float, pitch_base: float, sub_thump: float) -> void:
	if _muted:
		return
	var mapped_key := key
	var extra_db := 2.5
	var target_bus: StringName = BUS_WEAPONS
	if key == "weapon_switch":
		mapped_key = _pick(["gear_equip_01", "gear_equip_02"])
		extra_db = -4.5
		target_bus = BUS_FOLEY
	elif key == "disc_fire":
		mapped_key = "pneumatic_boost"
		play_2d(_pick(["pad_spring_01", "metal_clank_01"]), -4.5, 1.35, 0.08, BUS_WEAPONS)
		extra_db = 2.0
	elif key == "prism_fire":
		mapped_key = "rifle"
		play_2d("metal_clank_02", -3.5, 0.85, 0.06, BUS_WEAPONS)
		extra_db = 2.5
	elif key == "enemy_hit":
		mapped_key = _pick(["armor_hit_01", "armor_hit_02", "armor_hit_03"])
		extra_db = -5.5
		target_bus = BUS_WORLD
	elif key == "enemy_kill":
		mapped_key = _pick(["enemy_collapse_01", "enemy_collapse_02", "enemy_collapse_03"])
		extra_db = -4.0
		target_bus = BUS_WORLD
	elif key == "cock_down" or key == "cock_up":
		extra_db = -2.5
		target_bus = BUS_FOLEY
	elif key == "explosion":
		if _player != null:
			play_3d("explosion_3d", _player.global_position, vol_db + 1.5, pitch_base, 0.06, 22.0, 190.0, BUS_WEAPONS)
		else:
			play_2d("explosion", vol_db + 1.0, pitch_base, 0.06, BUS_WEAPONS)
		return

	play_2d(mapped_key, vol_db + extra_db, pitch_base, 0.045, target_bus)
	if sub_thump > 0.25 and target_bus == BUS_WEAPONS:
		play_2d("land_heavy_02", -6.5 + sub_thump * 5.0, 0.56, 0.05, BUS_WEAPONS)


func _on_arena_cleared(gate_pos: Vector3) -> void:
	if _muted:
		return
	var pos := gate_pos if gate_pos.length_squared() > 0.1 else (_player.global_position if _player != null else Vector3.ZERO)
	play_3d("blast_door_unlatch", pos, 3.0, 0.92, 0.03, 38.0, 260.0, BUS_WORLD)
	play_3d("gate_heavy_01", pos, 1.5, 0.72, 0.04, 34.0, 240.0, BUS_WORLD)


func _on_player_damaged(amount: float, from_pos: Vector3) -> void:
	if _muted or _player == null:
		return
	var sev := clampf(amount / 32.0, 0.45, 1.0)
	var src := _player.last_hit_source
	var hit_dir := from_pos - _player.global_position
	var hit_pos := _player.global_position + (hit_dir.normalized() * 1.4 if hit_dir.length_squared() > 0.05 else Vector3.ZERO)

	if src.contains("LASER"):
		_dmg_muffle = clampf(maxf(_dmg_muffle, 0.45 + sev * 0.35), 0.0, 1.0)
		play_3d("hit_laser_sear", hit_pos, 1.5 + sev * 2.5, randf_range(0.96, 1.06), 0.03, 10.0, 48.0, BUS_FOLEY)
		play_2d("hit_laser_sear", -2.5 + sev * 2.0, randf_range(0.98, 1.05), 0.02, BUS_FOLEY)
	elif src.contains("BLAST") or src.contains("MORTAR"):
		_dmg_muffle = clampf(maxf(_dmg_muffle, 0.78 + sev * 0.22), 0.0, 1.0)
		play_3d("hit_blast_concuss", hit_pos, 2.0 + sev * 2.5, lerpf(1.02, 0.88, sev), 0.03, 12.0, 55.0, BUS_FOLEY)
		play_2d("hit_blast_concuss", -1.5 + sev * 2.0, 0.95, 0.02, BUS_FOLEY)
	elif src.contains("SPUTNIK") or src.contains("ROVER") or src.contains("CHARGE"):
		_dmg_muffle = clampf(maxf(_dmg_muffle, 0.35 + sev * 0.28), 0.0, 1.0)
		play_3d("hit_bite_slash", hit_pos, 1.0 + sev * 2.5, randf_range(0.95, 1.15), 0.05, 8.0, 40.0, BUS_FOLEY)
		play_2d("hit_bite_slash", -3.0 + sev * 1.5, randf_range(0.98, 1.12), 0.04, BUS_FOLEY)
	elif src.contains("SHOCKWAVE") or src.contains("RING"):
		_dmg_muffle = clampf(maxf(_dmg_muffle, 0.62 + sev * 0.30), 0.0, 1.0)
		play_3d("hit_shockwave_ring", hit_pos, 1.5 + sev * 2.5, 0.96, 0.04, 12.0, 50.0, BUS_FOLEY)
		play_2d("hit_shockwave_ring", -2.5 + sev * 2.0, 0.94, 0.03, BUS_FOLEY)
	elif src.contains("VOID"):
		_dmg_muffle = clampf(maxf(_dmg_muffle, 0.60), 0.0, 1.0)
		play_2d("hit_void_crush", 0.5, 0.96, 0.04, BUS_WORLD)
	else:
		_dmg_muffle = clampf(maxf(_dmg_muffle, 0.42 + sev * 0.35), 0.0, 1.0)
		play_3d("hit_projectile_crack", hit_pos, 1.0 + sev * 2.8, lerpf(1.08, 0.88, sev), 0.05, 9.0, 44.0, BUS_FOLEY)
		play_2d("hit_projectile_crack", -4.0 + sev * 2.0, lerpf(1.06, 0.90, sev), 0.04, BUS_FOLEY)


func _on_footstep(intensity: float, is_wall: bool) -> void:
	if _muted or _player == null:
		return
	_step_idx = (_step_idx + 1) % 6
	if _player.on_ice and not is_wall:
		play_2d("ice_step_0%d" % (_step_idx % 3 + 1), -13.0 + intensity * 4.0, 1.0, 0.08, BUS_FOLEY)
		return
	if _player.grip.on:
		play_2d("grip_step_0%d" % (_step_idx % 4 + 1), -16.0 + intensity * 4.0, 1.0, 0.08, BUS_FOLEY)
		return
	var step_key := "step_concrete_0%d" % (_step_idx + 1)
	if is_wall:
		play_2d(step_key, -10.5 + intensity * 4.0, 1.18, 0.07, BUS_FOLEY)
		play_2d(_pick(["step_grit_01", "step_grit_02"]), -13.5 + intensity * 3.5, 1.24, 0.09, BUS_FOLEY)
	else:
		var heavy_t := _player.heavy_factor
		var pitch := lerpf(1.06, 0.84, heavy_t)
		var vol := lerpf(-10.0, -5.5, heavy_t) + (intensity - 0.6) * 4.5
		play_2d(step_key, vol, pitch, 0.07, BUS_FOLEY)
		if _player.horiz_speed > 14.0 or heavy_t > 0.45:
			play_2d(_pick(["step_grit_01", "step_grit_02"]), vol - 6.5, pitch * 1.05, 0.09, BUS_FOLEY)


func _on_perk_switched(_active_idx: int, _perk_type: int) -> void:
	if _muted:
		return
	play_2d(_pick(["mech_latch_01", "mech_latch_02"]), -8.0, 1.05, 0.06, BUS_FOLEY)


func _on_kinetic_event(label: String, _bonus: float, intensity: float, world_pos: Vector3) -> void:
	if _muted or _player == null:
		return
	var ev_pos := world_pos if world_pos.length_squared() > 0.01 else _player.global_position
	var spd_pitch := clampf(0.94 + _player.speed_norm * 0.14, 0.88, 1.16)

	if label.contains("ARENA CLEARED") or label.contains("COMPLETE"):
		play_3d("blast_door_unlatch", ev_pos, 2.5, 0.90, 0.03, 35.0, 250.0, BUS_WORLD)
	elif label.contains("ARENA SEALED") or label.contains("CHECKPOINT") or label.ends_with(" START"):
		play_3d("gate_heavy_01", ev_pos, -2.5, 0.78, 0.04, 28.0, 180.0, BUS_WORLD)
		play_2d("mech_latch_02", -9.0, 0.82, 0.05, BUS_FOLEY)
	elif label.contains("PERK:"):
		play_2d(_pick(["gear_equip_01", "gear_equip_02"]), -5.5, 1.02, 0.06, BUS_FOLEY)
		play_2d("mech_latch_01", -9.5, 1.12, 0.06, BUS_FOLEY)
	elif label.contains("GREAT STOMP") or label.contains("SLAM IMPACT"):
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_land_ms > 90:
			_last_land_ms = now_ms
			play_3d(_pick(["slam_concrete_01", "slam_concrete_02"]), ev_pos, 0.5, 0.82, 0.06, 18.0, 140.0, BUS_WORLD)
			play_3d(_pick(["rubble_scatter_01", "rubble_scatter_02"]), ev_pos, -4.5, 0.96, 0.08, 14.0, 110.0, BUS_WORLD)
	elif label.contains("GROUND SLAM"):
		play_2d("pneumatic_boost", -8.0, 0.68, 0.05, BUS_FOLEY)
	elif label.contains("AIR JUMP"):
		play_2d("pneumatic_boost", -7.5, 1.18, 0.06, BUS_FOLEY)
	elif label.contains("SIDE DASH") or label.contains("OVERCAP") or label.contains("VELOCITY CONVERT") or label.contains("SPATIAL ECHO"):
		play_2d("pneumatic_boost", -4.0, 0.95 if label.contains("SIDE DASH") else 1.10, 0.06, BUS_FOLEY)
		play_2d("mech_latch_01", -8.5, 0.88, 0.06, BUS_FOLEY)
	elif label.contains("REPULSION"):
		play_2d("pneumatic_boost", -2.5, 0.68, 0.05, BUS_WEAPONS)
		play_2d("metal_slam_01", -7.0, 0.76, 0.05, BUS_WEAPONS)
	elif label.contains("CONCRETE CONJURE"):
		play_3d(_pick(["slam_concrete_01", "slam_concrete_02"]), ev_pos, -2.5, 0.76, 0.06, 16.0, 120.0, BUS_WORLD)
		play_3d(_pick(["rubble_scatter_01", "rubble_scatter_02"]), ev_pos, -6.0, 1.04, 0.08, 14.0, 100.0, BUS_WORLD)
	elif label.contains("RICOCHET"):
		play_3d(_pick(["slam_concrete_01", "land_heavy_01"]), ev_pos, -2.0, 1.05, 0.06, 16.0, 120.0, BUS_WORLD)
		play_3d(_pick(["metal_clank_01", "metal_clank_02"]), ev_pos, -6.5, 0.92, 0.08, 14.0, 100.0, BUS_WORLD)
	elif label.contains("GRAPPLE") or label.contains("TETHER"):
		play_2d("grapple_zip", -5.5, 1.02, 0.06, BUS_FOLEY)
		var anchor_p := _player.grapple_point if _player.grapple_mode != PlayerController.GrappleMode.NONE else ev_pos
		play_3d(_pick(["metal_clank_01", "metal_clank_02", "metal_clank_03"]), anchor_p, -2.5, 1.08, 0.07, 18.0, 130.0, BUS_WORLD)
	elif label.contains("RAIL JUMP"):
		play_3d(_pick(["pad_spring_01", "pad_spring_02"]), ev_pos, -7.5, 1.28, 0.08, 12.0, 90.0, BUS_WORLD)
		play_2d("step_concrete_03", -8.0, 1.18, 0.06, BUS_FOLEY)
	elif label.contains("RAIL GRIND"):
		play_3d(_pick(["rail_attach_01", "rail_attach_02", "rail_attach_03", "rail_attach_04"]), ev_pos, -2.5, 0.98, 0.09, 16.0, 110.0, BUS_WORLD)
		play_3d(_pick(["metal_clank_01", "metal_clank_02"]), ev_pos, -4.5, 1.08, 0.08, 14.0, 100.0, BUS_WORLD)
	elif label.contains("WALL KICK"):
		play_3d(_pick(["kick_impact_01", "kick_impact_02"]), ev_pos, -3.5, spd_pitch, 0.06, 14.0, 100.0, BUS_WORLD)
		play_3d(_pick(["rubble_scatter_01", "step_grit_01"]), ev_pos, -7.5, 1.08, 0.08, 12.0, 85.0, BUS_WORLD)
	elif label.contains("VELOCITY KICK"):
		play_3d(_pick(["kick_impact_01", "kick_impact_02"]), ev_pos, -0.5, 0.85, 0.06, 16.0, 110.0, BUS_WORLD)
		play_3d("metal_slam_01", ev_pos, -5.0, 0.88, 0.06, 16.0, 110.0, BUS_WORLD)
	elif label.contains("WALL RUN"):
		play_2d(_pick(["step_concrete_01", "step_concrete_04"]), -7.5, 1.12, 0.06, BUS_FOLEY)
		play_2d(_pick(["step_grit_01", "step_grit_02"]), -10.5, 1.15, 0.08, BUS_FOLEY)
	elif label.contains("LEDGE SAVE"):
		play_2d("land_heavy_01", -9.5, 1.18, 0.06, BUS_FOLEY)
		play_2d("step_grit_01", -10.0, 1.05, 0.06, BUS_FOLEY)
	elif label.contains("BOUNCE") or label.contains("HOP") or label.contains("SLIDE"):
		play_2d(_pick(["step_concrete_02", "step_concrete_05"]), -6.5 + clampf(intensity, 0.0, 1.0) * 2.5, spd_pitch, 0.06, BUS_FOLEY)
		if intensity >= 0.45:
			play_2d(_pick(["land_heavy_01", "land_heavy_02"]), -10.5 + intensity * 3.5, spd_pitch * 0.92, 0.06, BUS_FOLEY)
	elif label.contains("VOID UPDRAFT"):
		play_2d("hit_void_crush", 0.5, 0.96, 0.04, BUS_WORLD)
		play_2d("pneumatic_boost", -4.0, 0.58, 0.04, BUS_WORLD)
	elif label.contains("HOSTILE ELIMINATED"):
		play_3d(_pick(["enemy_collapse_01", "enemy_collapse_02", "enemy_collapse_03"]), ev_pos, -1.5, 0.92, 0.08, 22.0, 160.0, BUS_WORLD)


func _update_acoustics(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_acoustics_timer -= delta
	if _acoustics_timer <= 0.0:
		_acoustics_timer = 0.14
		var space := _player.get_world_3d().direct_space_state
		if space != null:
			var origin := _player.global_position + Vector3(0.0, 1.5, 0.0)
			var dirs: Array[Vector3] = [
				Vector3.RIGHT,
				Vector3.LEFT,
				Vector3.FORWARD,
				Vector3.BACK,
				Vector3.UP,
				Vector3.DOWN,
			]
			var max_probe := 48.0
			var hit_cnt := 0
			var dist_sum := 0.0
			var ceiling_hit := false
			for i in range(dirs.size()):
				var d: Vector3 = dirs[i]
				var q := PhysicsRayQueryParameters3D.create(origin, origin + d * max_probe, 1)
				q.collide_with_areas = false
				q.collide_with_bodies = true
				var res := space.intersect_ray(q)
				if not res.is_empty():
					var dist := origin.distance_to(res["position"] as Vector3)
					dist_sum += dist
					hit_cnt += 1
					if i == 4 and dist < 24.0:
						ceiling_hit = true
				else:
					dist_sum += max_probe
			var avg_d := dist_sum / float(dirs.size())
			var raw_enc := clampf(float(hit_cnt) / 6.0, 0.0, 1.0)
			if ceiling_hit:
				raw_enc = clampf(raw_enc + 0.25, 0.0, 1.0)
			_probe_roof(space, origin)
			_avg_wall_dist_smooth = lerpf(_avg_wall_dist_smooth, avg_d, 0.28)
			_enclosure_smooth = lerpf(_enclosure_smooth, raw_enc, 0.28)

	var open_t := clampf((_avg_wall_dist_smooth - 10.0) / 34.0, 0.0, 1.0)
	if _foley_reverb != null:
		_foley_reverb.room_size = lerpf(0.46, 0.84, open_t)
		_foley_reverb.wet = lerpf(0.28, 0.18, open_t) + _enclosure_smooth * 0.06
	if _foley_delay != null:
		_foley_delay.tap1_delay_ms = lerpf(110.0, 235.0, open_t)
		_foley_delay.tap2_delay_ms = lerpf(210.0, 395.0, open_t)
	if _world_reverb != null:
		_world_reverb.room_size = lerpf(0.62, 0.94, open_t)
		_world_reverb.wet = lerpf(0.38, 0.28, open_t) + _enclosure_smooth * 0.08
	if _world_delay != null:
		_world_delay.tap1_delay_ms = lerpf(140.0, 280.0, open_t)
		_world_delay.tap2_delay_ms = lerpf(275.0, 470.0, open_t)
	if _weapon_reverb != null:
		_weapon_reverb.room_size = lerpf(0.56, 0.76, open_t)
		_weapon_reverb.wet = lerpf(0.22, 0.28, open_t)
	if _weapon_delay != null:
		_weapon_delay.tap1_delay_ms = lerpf(115.0, 185.0, open_t)
		_weapon_delay.tap2_delay_ms = lerpf(210.0, 315.0, open_t)
	_add_echo(maxf(inside_flesh, indoors * ROOM_ECHO))

	if _dmg_muffle > 0.0:
		_dmg_muffle = maxf(0.0, _dmg_muffle - delta * 2.4)
	if _master_lp != null and not _pause_muffled:
		var target_cut := lerpf(20500.0, 950.0, _dmg_muffle * _dmg_muffle)
		if _water_muffle > 0.0:
			target_cut = minf(target_cut, 20500.0 * pow(WATER_HZ / 20500.0, _water_muffle))
		_master_lp.cutoff_hz = lerpf(_master_lp.cutoff_hz, target_cut, clampf(14.0 * delta, 0.0, 1.0))


func _add_echo(k: float) -> void:
	if _foley_reverb == null or _weapon_reverb == null or _world_reverb == null:
		return
	_foley_reverb.room_size = lerpf(_foley_reverb.room_size, 0.90, k)
	_foley_reverb.damping = lerpf(0.54, 0.30, k)
	_foley_reverb.wet = lerpf(_foley_reverb.wet, 0.52, k)
	_foley_delay.tap1_delay_ms = lerpf(_foley_delay.tap1_delay_ms, 230.0, k)
	_foley_delay.tap2_delay_ms = lerpf(_foley_delay.tap2_delay_ms, 460.0, k)
	_foley_delay.tap1_level_db = lerpf(-16.5, -9.0, k)
	_foley_delay.tap2_level_db = lerpf(-22.5, -14.0, k)
	_weapon_reverb.room_size = lerpf(_weapon_reverb.room_size, 0.92, k)
	_weapon_reverb.damping = lerpf(0.56, 0.34, k)
	_weapon_reverb.wet = lerpf(_weapon_reverb.wet, 0.40, k)
	_weapon_delay.tap1_delay_ms = lerpf(_weapon_delay.tap1_delay_ms, 240.0, k)
	_weapon_delay.tap2_delay_ms = lerpf(_weapon_delay.tap2_delay_ms, 480.0, k)
	_weapon_delay.tap1_level_db = lerpf(-12.5, -8.5, k)
	_weapon_delay.tap2_level_db = lerpf(-19.5, -14.0, k)
	_world_reverb.room_size = lerpf(_world_reverb.room_size, 0.95, k)
	_world_reverb.damping = lerpf(0.48, 0.30, k)
	_world_reverb.wet = lerpf(_world_reverb.wet, 0.54, k)
	_world_delay.tap1_level_db = lerpf(-13.0, -9.0, k)
	_world_delay.tap2_level_db = lerpf(-18.5, -13.5, k)
	_world_delay.feedback_level_db = lerpf(-20.5, -14.0, k)


func _update_ambient_creaks(delta: float) -> void:
	if _player == null or _muted:
		return
	_creak_timer -= delta
	if _creak_timer <= 0.0:
		_creak_timer = randf_range(9.5, 19.0)
		var is_screech := (randf() < 0.72)
		var ang := randf_range(0.0, TAU)
		var dist := randf_range(44.0, 96.0) if is_screech else randf_range(28.0, 58.0)
		var y_off := randf_range(-16.0, 38.0)
		var cpos := _player.global_position + Vector3(cos(ang) * dist, y_off, sin(ang) * dist)
		if is_screech:
			var key := _pick(["struct_screech_01", "struct_screech_02", "struct_screech_03", "struct_screech_04"])
			play_3d(key, cpos, -4.5, randf_range(0.84, 1.08), 0.03, 38.0, 220.0, OUT_WORLD)
		else:
			var key := "cable_creak_01" if (randi() % 2 == 0) else "cable_creak_02"
			play_3d(key, cpos, -8.5, randf_range(0.76, 1.08), 0.04, 24.0, 140.0, OUT_WORLD)


func _set_loop_db(p: AudioStreamPlayer, target_db: float, target_pitch: float, delta: float, rate: float = 10.0) -> void:
	if p == null or p.stream == null:
		return
	p.volume_db = lerpf(p.volume_db, target_db, clampf(rate * delta, 0.0, 1.0))
	p.pitch_scale = lerpf(p.pitch_scale, clampf(target_pitch, 0.55, 1.75), clampf(rate * delta, 0.0, 1.0))


func _process(delta: float) -> void:
	if _player == null or _muted:
		return

	_update_acoustics(delta)
	_update_outside(delta)
	_update_hush(delta)
	_update_ambient_creaks(delta)

	var speed_t := clampf(maxf(_player.speed_norm, _player.slam_factor * 0.95), 0.0, 1.5)
	var burst_t := clampf(_player.accel_burst, 0.0, 1.2)

	var open_amb_db := lerpf(-18.5, -14.0, clampf((_avg_wall_dist_smooth - 12.0) / 30.0, 0.0, 1.0))
	if _amb_player != null and _amb_player.stream != null and not _amb_player.playing:
		_amb_player.play()
	_set_loop_db(_amb_player, open_amb_db, 1.0, delta, 3.0)

	var intro_mix := clampf(_player.intro_rail_audio_mix, 0.0, 1.0)
	var wind_amt := clampf(smoothstep(0.32, 1.25, speed_t) * 0.88 + burst_t * 0.24 + _player.slam_factor * 0.45, 0.0, 1.0)
	var raw_wind_db := lerpf(-60.0, -11.8, pow(wind_amt, 0.62)) if wind_amt > 0.015 else -60.0
	var wind_db := lerpf(-60.0, raw_wind_db, pow(intro_mix, 0.65)) if intro_mix > 0.01 else -60.0
	_set_loop_db(_wind_player, -60.0 if mute_steps else wind_db - 5.0 * inside_flesh, lerpf(0.78, 1.24, wind_amt), delta, 8.5)

	var sliding_now := (_player.slide_factor > 0.05 and _player.is_on_floor() and _player.horiz_speed > 2.5)
	var slide_amt := clampf(_player.slide_factor * clampf(_player.horiz_speed / 24.0, 0.15, 1.0), 0.0, 1.0) if sliding_now else 0.0
	var slide_db := lerpf(-26.0, -8.8, slide_amt) if slide_amt > 0.02 else -60.0
	_set_loop_db(_slide_player, slide_db, lerpf(0.84, 1.24, slide_amt), delta, 14.0)

	var wall_now := (_player.state == PlayerController.MoveState.WALL_RUN and _player.horiz_speed > 3.5)
	var wall_amt := clampf(_player.horiz_speed / 26.0, 0.25, 1.0) if wall_now else 0.0
	var wall_db := lerpf(-24.0, -13.0, wall_amt) + _player.wall_cap_drag * 3.0 if wall_amt > 0.02 else -60.0
	_set_loop_db(_wall_player, wall_db, lerpf(0.92, 1.22, wall_amt), delta, 14.0)

	var grinding_now := (_player.rail_factor > 0.15 and _player.horiz_speed > 3.5)
	if grinding_now and not _rail_was_grinding and _rail_player != null:
		var pick_i := randi() % 4
		if pick_i == _last_rail_variant:
			pick_i = (pick_i + 1 + (randi() % 3)) % 4
		_last_rail_variant = pick_i
		var rkey := "rail_grind_0%d" % (pick_i + 1)
		if _streams.has(rkey):
			_rail_player.stream = _streams[rkey] as AudioStream
			_rail_player.play(randf_range(0.0, 4.2))
	_rail_was_grinding = grinding_now

	var rail_amt := clampf(_player.rail_factor * clampf(_player.horiz_speed / 24.0, 0.30, 1.0), 0.0, 1.0)
	var raw_rail_db := lerpf(-18.5, -4.5, rail_amt) if rail_amt > 0.02 else -60.0
	var rail_db := lerpf(-44.0, raw_rail_db, pow(intro_mix, 0.60)) if (rail_amt > 0.02 and intro_mix > 0.008) else -60.0
	var rail_rate := 5.5 if intro_mix < 0.99 else 15.0
	_set_loop_db(_rail_player, rail_db, lerpf(0.88, 1.32, rail_amt), delta, rail_rate)
	if _player.rail_factor > 0.55 and _player.horiz_speed > 5.0 and intro_mix > 0.16:
		_rail_clink_timer -= delta
		if _rail_clink_timer <= 0.0:
			_rail_clink_timer = clampf(7.8 / maxf(_player.horiz_speed, 8.0), 0.22, 0.54) * randf_range(0.75, 1.35)
			var clink_fade_db := lerpf(-22.0, 0.0, clampf((intro_mix - 0.16) / 0.84, 0.0, 1.0))
			play_2d(_pick(["rail_attach_01", "rail_attach_02", "rail_attach_03", "rail_attach_04", "metal_clank_01", "metal_clank_02"]), -9.5 + rail_amt * 3.0 + clink_fade_db, lerpf(1.12, 1.56, rail_amt), 0.12, BUS_FOLEY)
	else:
		_rail_clink_timer = 0.08

	var cable_on := (_player.grapple_mode != PlayerController.GrappleMode.NONE)
	var cable_amt := clampf(_player.velocity.length() / 28.0, 0.25, 1.0) if cable_on else 0.0
	var cable_db := lerpf(-26.0, -11.0, cable_amt) if cable_on else -60.0
	_set_loop_db(_cable_player, cable_db, lerpf(0.86, 1.28, cable_amt), delta, 12.0)
