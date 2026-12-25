class_name PlayerController
extends CharacterBody3D


const THROWN_WEAPON_SCRIPT := preload("res://scripts/thrown_weapon.gd")


signal kinetic_event(label: String, speed_bonus: float, intensity: float, world_pos: Vector3)
signal shockwave_triggered(intensity: float, world_pos: Vector3)
signal footstep_triggered(intensity: float, is_wall: bool)
signal course_started()
signal course_checkpoint(index: int, total: int, split_time: float, speed: float)
signal course_finished(final_time: float, peak_speed: float, max_chain: int)
signal zone_changed(zone_name: String)
signal perk_collected(perk_type: int, perk_name: String, perk_sub: String, perk_color: Color, slot_index: int)
signal perk_used(perk_type: int, perk_name: String, perk_color: Color)
signal perk_switched(active_index: int, perk_type: int)
signal weapon_sfx_requested(sfx_key: String, vol_db: float, pitch_base: float, sub_thump: float)
signal weapon_ammo_depleted(perk_type: int)
signal player_damaged(amount: float, from_pos: Vector3)
signal player_died(cause_source: String, final_damage: float)
signal arena_cleared(gate_pos: Vector3)

enum MoveState {
	IDLE,
	HEAVY_ACCEL,
	FLOW_RUN,
	SLIDING,
	AIRBORNE,
	SLAM_DIVE,
	WALL_RUN,
	VAULTING,
	RAIL_GRIND,
	GRAPPLE_TETHER,
	GRAPPLE_PULL,
}

enum GrappleMode {
	NONE,
	TETHER,
	PULL,
}

enum PerkType {
	PULL_GRAPPLE,
	SIDE_DASH,
	GREAT_STOMP,
	ACCELERATION,
	REPULSION_BLAST,
	VELOCITY_CONVERTER,
	SPATIAL_ECHO,
	KINETIC_RICOCHET,
	CONCRETE_CONJURE,
}

@export_group("Camera & Feel")
@export var mouse_sensitivity: float = 0.0022
@export var base_fov: float = 80.0
@export var max_fov: float = 119.0
@export var stand_eye_height: float = 1.58
@export var slide_eye_height: float = 0.62
@export var stand_collider_height: float = 1.80
@export var slide_collider_height: float = 0.88
@export var movement_time_scale: float = 0.78

@export_group("Heavy-to-Flow Movement")
@export var base_run_speed: float = 10.8
@export var flow_threshold: float = 8.8
@export var overdrive_threshold: float = 18.0
@export var max_hard_speed: float = 42.0
@export var perk_max_speed: float = 60.0
@export var heavy_start_accel: float = 18.0
@export var flow_ground_accel: float = 34.0
@export var heavy_ramp_duration: float = 0.32
@export var heavy_friction: float = 36.0
@export var back_brake_ground: float = 88.0
@export var back_brake_air: float = 68.0
@export var flow_momentum_decay: float = 2.6
@export var air_accel: float = 28.0
@export var air_strafe_wish_cap: float = 5.6
@export var air_redirect_strength: float = 10.0

@export_group("Jumping & Kinetic Bounce")
@export var gravity: float = 25.0
@export var jump_velocity: float = 9.4
@export var double_jump_velocity: float = 11.4
@export var air_jumps_max: int = 1
@export var coyote_time: float = 0.14
@export var jump_buffer_time: float = 0.16
@export var bounce_grace_window: float = 0.17
@export var bounce_flat_bonus: float = 0.25
@export var bounce_flat_soft_cap: float = 16.0
@export var bounce_fall_conversion: float = 0.14

@export_group("Ground Slam")
@export var slam_initial_down_speed: float = 11.5
@export var slam_accel_base: float = 38.0
@export var slam_accel_ramp: float = 64.0
@export var slam_max_fall_speed: float = 60.0
@export var slam_min_speed_gain_fall: float = 16.0
@export var slam_fall_conversion: float = 0.18
@export var slam_speed_soft_cap: float = 27.0
@export var slam_high_drop_threshold: float = 32.0
@export var slam_high_drop_cap: float = 36.0

@export_group("Sliding & Slopes")
@export var slide_min_speed: float = 5.2
@export var slide_kick_speed: float = 1.35
@export var slide_kick_soft_cap: float = 14.5
@export var slide_boost_cooldown_time: float = 1.45
@export var slide_flat_friction: float = 3.3
@export var slide_uphill_friction: float = 16.0
@export var slope_slide_accel: float = 26.0
@export var slope_slide_soft_cap: float = 36.0
@export var slide_steer_rate: float = 3.4

@export_group("Wall Running & Speed Cap")
@export var wallrun_min_speed: float = 4.8
@export var wallrun_entry_boost: float = 1.35
@export var wallrun_entry_soft_cap: float = 22.0
@export var wallrun_sweet_accel: float = 2.2
@export var wallrun_sweet_soft_cap: float = 25.0
@export var wallrun_cap_delay: float = 1.05
@export var wallrun_cap_ramp: float = 1.05
@export var wallrun_speed_cap: float = 11.8
@export var wallrun_cap_decel: float = 20.0
@export var wallrun_max_duration: float = 4.8
@export var wallrun_recharge_ground: float = 0.52
@export var wallrun_recharge_air: float = 0.16
@export var wallrun_recharge_delay: float = 0.16
@export var wallrun_min_start_charge: float = 0.22
@export var wallrun_gravity_start: float = 1.6
@export var wallrun_gravity_end: float = 9.5
@export var wall_kick_up: float = 9.2
@export var wall_kick_out: float = 8.4
@export var wall_kick_forward_bonus: float = 1.85
@export var wall_kick_soft_cap: float = 28.0
@export var wall_regrab_cooldown: float = 0.16

@export_group("Start Room")
@export var start_room_speed: float = 5.0

@export_group("Grind Rails")
@export var rail_min_speed: float = 13.5
@export var rail_entry_boost: float = 1.4
@export var rail_entry_soft_cap: float = 24.0
@export var rail_flat_accel: float = 2.6
@export var rail_flat_soft_cap: float = 26.0
@export var rail_down_accel: float = 13.5
@export var rail_jump_bonus: float = 1.15
@export var rail_regrab_cooldown: float = 0.34
@export var rail_lean_accel: float = 3.2
@export var rail_lean_penalty: float = 4.6
@export var rail_lean_max_gain: float = 3.5
@export var rail_lean_max_loss: float = 5.0
@export var rail_lean_soft_cap: float = 34.0

@export_group("Grappling Hook")
@export var grapple_max_range: float = 42.0
@export var grapple_falling_range_bonus: float = 4.0
@export var pull_grapple_max_range: float = 60.0
@export var grapple_ideal_rope_len: float = 9.8
@export var grapple_reel_speed: float = 14.0
@export var grapple_swing_target_speed: float = 15.0
@export var grapple_swing_max_speed: float = 26.5
@export var grapple_max_duration: float = 3.8
@export var grapple_recharge_ground: float = 0.50
@export var grapple_recharge_air: float = 0.16
@export var grapple_recharge_delay: float = 0.16
@export var grapple_min_start_charge: float = 0.22
@export var grapple_tether_steer_accel: float = 11.5
@export var grapple_ricochet_bonus: float = 1.45

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var collider: CollisionShape3D = $CollisionShape3D
@onready var ray_wall_left: RayCast3D = $WallRays/RayLeft
@onready var ray_wall_left_fwd: RayCast3D = $WallRays/RayLeftFwd
@onready var ray_wall_right: RayCast3D = $WallRays/RayRight
@onready var ray_wall_right_fwd: RayCast3D = $WallRays/RayRightFwd
@onready var ray_ceiling: RayCast3D = $CeilingRay
@onready var ray_mantle_low: RayCast3D = $Head/MantleLow
@onready var ray_mantle_high: RayCast3D = $Head/MantleHigh
@onready var ray_mantle_down: RayCast3D = $Head/MantleDown

var state: MoveState = MoveState.IDLE
var horiz_speed: float = 0.0
var rail_turn_hint: float = 0.0
var rail_lean: float = 0.0
var finished_run_valid: bool = false
var speed_norm: float = 0.0
var heavy_factor: float = 0.0
var flow_factor: float = 0.0
var slide_factor: float = 0.0
var slam_factor: float = 0.0
var rail_factor: float = 0.0
var grapple_mode: GrappleMode = GrappleMode.NONE
var grapple_point: Vector3 = Vector3.ZERO
var grapple_time_ratio: float = 0.0
var grapple_stamina: float = 1.0
var grapple_stamina_depleted: bool = false
var grapple_target_pos: Vector3 = Vector3.ZERO
var grapple_target_in_range: bool = false
var grapple_using_assist: bool = false
var grapple_target_dist: float = 0.0
var wall_side: float = 0.0
var last_wall_side: float = -1.0
var wall_cap_drag: float = 0.0
var wall_sweetspot_ratio: float = 0.0
var wall_stamina: float = 1.0
var wall_stamina_depleted: bool = false
var bounce_chain: int = 0
var max_bounce_chain: int = 0
var peak_speed: float = 0.0
var speed_history: PackedFloat32Array = PackedFloat32Array()

var sandbox_spawn: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0))
var course_spawn: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-260.0, 0.02, -112.0))
var course_2_spawn: Transform3D = Transform3D(Basis.IDENTITY, Vector3(260.0, 0.02, -112.0))
var course_3_spawn: Transform3D = Transform3D(Basis.IDENTITY, Vector3(780.0, 0.02, -112.0))
var active_respawn: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0))
var quick_test_active: bool = false
var quick_test_start_speed: float = 0.0
var quick_test_perk: int = -1
var current_zone: String = "PROVING GROUNDS"
var active_course_id: int = 1
var course_active: bool = false
var course_timer: float = 0.0
var run_untimed: bool = false
var course_best_time: float = -1.0
var course_best_times: Dictionary = {1: -1.0, 2: -1.0, 3: -1.0}
var last_finish_unlocked_cassette: bool = false
var current_checkpoint: int = -1
var total_checkpoints: int = 1
var course_peak_speed: float = 0.0
var course_max_chain: int = 0
var single_map_mode: bool = false
var _ghost_samples: PackedFloat32Array = PackedFloat32Array()
var _ghost_sample_accum: float = 0.0

var perks: Array[Dictionary] = []
var active_perk_index: int = 0
var console_open: bool = false
var cassette_open: bool = false
var intro_locked: bool = false
var intro_rail_audio_mix: float = 1.0
var tutorial_slowmo_active: bool = false
var tutorial_completed_lock: bool = false
var cutscene_hold_player: bool = false
var god_mode: bool = false
var noclip_mode: bool = false
var _saved_collision_layer: int = 2
var _saved_collision_mask: int = 1
var dash_slowmo_active: bool = false
var dash_slowmo_ratio: float = 0.0
var great_stomp_active: bool = false
var speed_cap_override: float = 42.0
var ricochet_timer: float = 0.0
var ricochet_duration: float = 3.5
var echo_target_pos: Vector3 = Vector3.ZERO
var echo_ready: bool = false

var player_hp: float = 100.0
var player_max_hp: float = 100.0
var damage_flash: float = 0.0
var heal_flash: float = 0.0
var hp_hud_alpha: float = 0.0
var damage_indicators: Array[Dictionary] = []
var last_hit_source: String = ""
var last_hit_amount: float = 0.0
var last_hit_timer: float = 0.0
var death_cause_text: String = ""
var death_cause_timer: float = 0.0
var is_dead: bool = false
var _death_cam_t: float = 0.0
var _death_roll_dir: float = 1.0
var _death_push_vel: Vector3 = Vector3.ZERO
var air_jumps_left: int = 1
var grapple_unlocked: bool = true
var double_jump_unlocked: bool = true
var hitmarker_timer: float = 0.0
var hitmarker_kill: bool = false
var reload_active: bool = false
var reload_steps: Array[String] = []
var reload_step_idx: int = 0
var reload_step_progress: float = 0.0
var reload_step_threshold: float = 64.0
var gun_lock_enemy: KineticEnemy = null
var gun_lock_pos: Vector3 = Vector3.ZERO

var _dash_slowmo_start_ms: int = 0
var _dash_slowmo_duration_ms: int = 2600
var _dash_entry_fwd: Vector3 = Vector3.FORWARD
var _dash_yaw_remaining: float = 0.0
var _dash_turn_speed: float = 0.0
var _dash_input_lock_timer: float = 0.0
var _ricochet_wall_suppress_timer: float = 0.0
var _great_stomp_stored_speed: float = 0.0
var _pull_grapple_speed: float = 0.0
var _pull_grapple_min_hold: float = 0.14
var _mouse_capture_cooldown: float = 0.0
var _weapon_fire_cd: float = 0.0
@export var arena_fire_cooldown_mult: float = 1.8
var _reload_accum: float = 0.0
var _hp_regen_delay: float = 0.0
var _combat_hud_timer: float = 0.0
var _damage_invuln_timer: float = 0.0
var _tether_track_node: Node3D = null
var _tracers: Array[Dictionary] = []
var _tracer_mesh: ArrayMesh
var _tracer_shader: Shader = preload("res://shaders/tracer_25d.gdshader")
var _weapon_rig: Node3D
var _weapon_models: Dictionary = {}
var _weapon_model_paths: Dictionary = {}
var _weapon_model_scales: Dictionary = {}
var _weapon_25d_layer: CanvasLayer
var _weapon_25d_sprite: Sprite2D
var _weapon_25d_flash: Sprite2D
var _weapon_25d_textures: Dictionary = {}
var _psx_fog_mat: ShaderMaterial = null
var _active_weapon_visual_type: int = -1
var _muzzle_flash: MeshInstance3D
var _muzzle_light: OmniLight3D
var _muzzle_flash_timer: float = 0.0
var _wpn_kick_z: float = 0.0
var _wpn_kick_pitch: float = 0.0
var _wpn_kick_roll: float = 0.0
var _wpn_equip_dip: float = 0.0
var _wpn_sway_x: float = 0.0
var _wpn_sway_y: float = 0.0
var _wpn_throw_anim: float = 0.0
var _kick_anim_t: float = 0.0
var _kick_cd: float = 0.0
var _kick_hitbox_timer: float = 0.0
var _kick_hit_done: bool = false
var _kick_launch_speed: float = 0.0
var _echo_history: Array[Dictionary] = []
var _echo_clock: float = 0.0
var _echo_sample_accum: float = 0.0
var _echo_ghost: Node3D
var _echo_ghost_ring: MeshInstance3D
var _conjured_slabs: Array[Dictionary] = []
var _fx_rings: Array[Dictionary] = []

var _pitch: float = 0.0
var _just_launched: bool = false
var _accel_ramp: float = 0.0
var _was_on_floor: bool = false
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _bounce_grace_timer: float = 0.0
var _pre_land_horiz_vel: Vector3 = Vector3.ZERO
var _recent_horiz_vel: Vector3 = Vector3.ZERO
var _recent_horiz_timer: float = 0.0
var _peak_fall_speed: float = 0.0
var _is_slamming: bool = false
var _was_slamming: bool = false
var _slam_time: float = 0.0
var _slam_locked_until_release: bool = false
var _air_time: float = 0.0
var _chain_reset_timer: float = 0.0

var _is_sliding: bool = false
var _slide_boost_cd: float = 0.0
var _slide_dir: Vector3 = Vector3.FORWARD

var _is_wallrunning: bool = false
var _wall_normal: Vector3 = Vector3.ZERO
var _wall_run_dir: Vector3 = Vector3.FORWARD
var _wall_timer: float = 0.0
var _wall_side_int: int = 0
var _last_wall_normal: Vector3 = Vector3.ZERO
var _wall_regrab_timer: float = 0.0
var _wall_recharge_wait: float = 0.0
var _wall_lose_grace: float = 0.0
var _wall_cap_notified: bool = false

var _is_vaulting: bool = false
var _vault_timer: float = 0.0
var _vault_start: Vector3 = Vector3.ZERO
var _vault_target: Vector3 = Vector3.ZERO
var _vault_carry_vel: Vector3 = Vector3.ZERO

var _active_rail: GrindRail = null
var _rail_offset: float = 0.0
var _rail_dir: float = 1.0
var _rail_speed: float = 0.0
var _rail_cooldown: float = 0.0
var _rail_bank_roll: float = 0.0

var _grapple_rope_len: float = 0.0
var _grapple_entry_speed: float = 0.0
var _grapple_ricochet_cd: float = 0.0
var _grapple_time: float = 0.0
var _grapple_recharge_wait: float = 0.0
var _locked_anchor: Node3D = null
var _grapple_root: Node3D
var _grapple_beam: MeshInstance3D
var _grapple_anchor: MeshInstance3D
var _grapple_mat: StandardMaterial3D

var _last_step_index: int = 0
var _wall_step_timer: float = 0.0

var _cam_roll: float = 0.0
var _cam_pitch_kick: float = 0.0
var _cam_land_dip: float = 0.0
var _cam_land_vel: float = 0.0
var _bob_phase: float = 0.0
var _current_eye_height: float = 1.58
var _current_col_height: float = 1.80
var _shake_trauma: float = 0.0
var _world_impact_progress: float = 1.0
var _world_impact_strength: float = 0.0
var _parkour_fx_dust_mat: StandardMaterial3D
var _parkour_fx_chip_mat: StandardMaterial3D
var _parkour_fx_quad: QuadMesh
var _parkour_fx_chip: BoxMesh
var _parkour_fx_last_ms: int = 0
var _history_accum: float = 0.0
var _speed_window_a: float = 0.0
var _speed_window_b: float = 0.0
var accel_burst: float = 0.0
var _fov_impulse: float = 0.0
var _cam_speed_smooth: float = 0.0
var _cam_lean_x: float = 0.0
var _cam_wind_phase: float = 0.0
var _prev_horiz_speed: float = 0.0
var _speed_display_blend: float = 0.0
var _rail_lean_net: float = 0.0
var _rail_lean_rail: GrindRail = null
var _rail_lean_detach_ms: int = 0
var _prev_abs_vy: float = 0.0
var crosshair_bloom: float = 0.0
var arena_clear_banner_timer: float = 0.0
var _hitstop_end_ms: int = 0
var _hitstop_scale: float = 1.0
var _clear_slowmo_start_ms: int = 0
var _clear_slowmo_dur_ms: int = 0
var _fx_particles: Array[Dictionary] = []
var _grind_sparks_fx: GPUParticles3D
var _grind_sparks_pm: ParticleProcessMaterial
var _slide_dust_fx: GPUParticles3D
var _slide_dust_pm: ParticleProcessMaterial
var _wallrun_fx: GPUParticles3D
var _wallrun_pm: ParticleProcessMaterial
var _ambient_ash_fx: GPUParticles3D
var _soft_particle_tex: Texture2D


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	up_direction = Vector3.UP
	_current_eye_height = stand_eye_height
	_current_col_height = stand_collider_height
	speed_cap_override = max_hard_speed
	active_respawn = global_transform
	sandbox_spawn = global_transform
	for i in range(60):
		speed_history.append(0.0)
	_setup_grapple_visuals()
	_setup_perk_visuals()
	_setup_weapon_rig()
	_setup_kinetic_particles()
	_setup_psx_camera_pass()
	refresh_upgrades()
	mouse_sensitivity = GameSettings.mouse_sensitivity
	if not GameSettings.records_changed.is_connected(sync_course_records):
		GameSettings.records_changed.connect(sync_course_records)
	sync_course_records()


func sync_course_records() -> void:
	for cid in GameSettings.get_all_course_ids():
		course_best_times[cid] = GameSettings.get_best_time(cid)
	if active_course_id >= 1:
		course_best_time = GameSettings.get_best_time(active_course_id)
	else:
		course_best_time = -1.0


func apply_quick_test_spawn(spawn_pos: Vector3, yaw_deg: float, start_spd: float = 0.0, perk_idx: int = -1) -> void:
	quick_test_active = true
	quick_test_start_speed = maxf(0.0, start_spd)
	quick_test_perk = perk_idx
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var xf := Transform3D(b, spawn_pos)
	active_respawn = xf
	global_transform = xf
	set_grounded_spawn()
	active_respawn = global_transform
	if quick_test_perk >= 0 and quick_test_perk <= 8:
		collect_perk(quick_test_perk)
	if quick_test_start_speed > 0.1:
		var fwd := -global_basis.z
		fwd.y = 0.0
		if fwd.length_squared() > 0.001:
			velocity = fwd.normalized() * quick_test_start_speed
	kinetic_event.emit("SECTION TEST START [R] RETRY", quick_test_start_speed, 0.75, global_position)


func set_grounded_spawn() -> void:
	velocity = Vector3.ZERO
	_was_on_floor = true
	_peak_fall_speed = 0.0
	_cam_land_dip = 0.0
	_cam_land_vel = 0.0
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.8, 0.0), global_position + Vector3(0.0, -3.5, 0.0), 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			global_position.y = hp.y
			active_respawn.origin.y = hp.y
	velocity.y = -0.5
	move_and_slide()
	velocity = Vector3.ZERO
	_was_on_floor = is_on_floor()


func refresh_upgrades() -> void:
	var scene_path := owner.scene_file_path if owner != null else ""
	grapple_unlocked = GameSettings.owns_upgrade(GameSettings.UPGRADE_GRAPPLE) and not GameSettings.is_upgrade_limited(GameSettings.UPGRADE_GRAPPLE, scene_path)
	double_jump_unlocked = GameSettings.owns_upgrade(GameSettings.UPGRADE_DOUBLE_JUMP) and not GameSettings.is_upgrade_limited(GameSettings.UPGRADE_DOUBLE_JUMP, scene_path)
	if not grapple_unlocked:
		if grapple_mode == GrappleMode.TETHER:
			_release_grapple(false, false)
		if _locked_anchor != null and is_instance_valid(_locked_anchor) and _locked_anchor.has_method(&"set_targeted"):
			_locked_anchor.call(&"set_targeted", false)
		_locked_anchor = null
		grapple_using_assist = false
		grapple_target_in_range = false
	_recharge_air_jump()


func set_ability_unlocked(ability_id: String, unlocked: bool) -> void:
	GameSettings.set_upgrade_owned(ability_id, unlocked)
	refresh_upgrades()
	var title := String(GameSettings.UPGRADE_NAMES.get(ability_id, ability_id))
	kinetic_event.emit(title + (" UNLOCKED" if unlocked else " LOCKED"), 0.0, 0.55, global_position)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	for item in _fx_particles:
		var pn := item["node"] as Node3D
		if pn != null and is_instance_valid(pn):
			pn.queue_free()
	_fx_particles.clear()
	_clear_conjured_slabs()
	_clear_fx_rings()
	_clear_tracers()


func _setup_perk_visuals() -> void:
	_echo_ghost = Node3D.new()
	_echo_ghost.name = "SpatialEchoGhost"
	_echo_ghost.top_level = true
	_echo_ghost.visible = false
	add_child(_echo_ghost)

	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.albedo_color = Color(0.48, 0.58, 0.50, 0.16)
	ghost_mat.cull_mode = BaseMaterial3D.CULL_BACK
	ghost_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var cap_mi := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.22
	cap_m.bottom_radius = 0.28
	cap_m.height = 1.62
	cap_m.radial_segments = 6
	cap_m.rings = 1
	cap_mi.mesh = cap_m
	cap_mi.material_override = ghost_mat
	cap_mi.position = Vector3(0.0, 0.84, 0.0)
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_echo_ghost.add_child(cap_mi)

	var thread_mat := StandardMaterial3D.new()
	thread_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thread_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	thread_mat.albedo_color = Color(0.74, 0.78, 0.70, 0.24)
	thread_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var thread_mi := MeshInstance3D.new()
	var thread_m := BoxMesh.new()
	thread_m.size = Vector3(0.025, 1.75, 0.025)
	thread_mi.mesh = thread_m
	thread_mi.material_override = thread_mat
	thread_mi.position = Vector3(0.0, 0.88, 0.0)
	thread_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_echo_ghost.add_child(thread_mi)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.68, 0.74, 0.64, 0.36)
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_echo_ghost_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.40
	torus.outer_radius = 0.435
	torus.rings = 8
	torus.ring_segments = 4
	_echo_ghost_ring.mesh = torus
	_echo_ghost_ring.material_override = ring_mat
	_echo_ghost_ring.position = Vector3(0.0, 0.06, 0.0)
	_echo_ghost_ring.rotation_degrees = Vector3.ZERO
	_echo_ghost_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_echo_ghost.add_child(_echo_ghost_ring)


func _setup_weapon_rig() -> void:
	if camera == null:
		return
	_weapon_rig = Node3D.new()
	_weapon_rig.name = "WeaponRig"
	_weapon_rig.position = Vector3(0.0, -0.24, -0.52)
	camera.add_child(_weapon_rig)

	_weapon_model_paths = {
		PerkType.PULL_GRAPPLE: "res://assets/sprites/pickups/0_smg.png",
		PerkType.SIDE_DASH: "res://assets/sprites/pickups/1_sniper.png",
		PerkType.GREAT_STOMP: "res://assets/sprites/pickups/2_shotgun.png",
		PerkType.ACCELERATION: "res://assets/sprites/pickups/3_rocket.png",
		PerkType.REPULSION_BLAST: "res://assets/sprites/pickups/4_doublebarrel.png",
		PerkType.VELOCITY_CONVERTER: "res://assets/sprites/pickups/5_gravorb.png",
		PerkType.SPATIAL_ECHO: "res://assets/sprites/pickups/6_needler.png",
		PerkType.KINETIC_RICOCHET: "res://assets/sprites/pickups/7_orbital.png",
		PerkType.CONCRETE_CONJURE: "res://assets/sprites/pickups/8_railgun.png",
	}
	_weapon_model_scales = {
		PerkType.PULL_GRAPPLE: 1.0,
		PerkType.SIDE_DASH: 1.0,
		PerkType.GREAT_STOMP: 1.0,
		PerkType.ACCELERATION: 1.0,
		PerkType.REPULSION_BLAST: 1.0,
		PerkType.VELOCITY_CONVERTER: 1.0,
		PerkType.SPATIAL_ECHO: 1.0,
		PerkType.KINETIC_RICOCHET: 1.0,
		PerkType.CONCRETE_CONJURE: 1.0,
	}

	_weapon_25d_textures.clear()
	for p_type: int in range(9):
		_weapon_25d_textures[p_type] = Sprite25DAtlas.get_weapon_textures(p_type)

	_weapon_25d_layer = CanvasLayer.new()
	_weapon_25d_layer.name = "Weapon25DLayer"
	_weapon_25d_layer.layer = 1
	add_child(_weapon_25d_layer)

	_weapon_25d_sprite = Sprite2D.new()
	_weapon_25d_sprite.name = "WeaponSprite25D"
	_weapon_25d_sprite.centered = true
	_weapon_25d_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weapon_25d_sprite.visible = false
	_weapon_25d_layer.add_child(_weapon_25d_sprite)

	_weapon_25d_flash = Sprite2D.new()
	_weapon_25d_flash.name = "WeaponFlash25D"
	_weapon_25d_flash.centered = true
	_weapon_25d_flash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weapon_25d_flash.visible = false
	_weapon_25d_layer.add_child(_weapon_25d_flash)

	_muzzle_flash = MeshInstance3D.new()
	_muzzle_flash.visible = false
	_weapon_rig.add_child(_muzzle_flash)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(0.95, 0.84, 0.62)
	_muzzle_light.light_energy = 3.2
	_muzzle_light.omni_range = 7.5
	_muzzle_light.position = Vector3(0.0, 0.05, -0.45)
	_muzzle_light.visible = false
	_weapon_rig.add_child(_muzzle_light)


func _apply_brutalist_weapon_grade(node: Node, accent: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var m := mi.mesh
		if m != null:
			for s_idx in range(m.get_surface_count()):
				var src := mi.get_active_material(s_idx)
				var mat := StandardMaterial3D.new()
				var src_col := Color(0.32, 0.33, 0.35)
				if src is StandardMaterial3D:
					src_col = (src as StandardMaterial3D).albedo_color
				var luma := src_col.r * 0.299 + src_col.g * 0.587 + src_col.b * 0.114
				var sat := maxf(src_col.r, maxf(src_col.g, src_col.b)) - minf(src_col.r, minf(src_col.g, src_col.b))
				if sat > 0.24:
					mat.albedo_color = accent.lerp(Color(0.26, 0.27, 0.29), 0.24)
					mat.roughness = 0.84
					mat.metallic = 0.14
				else:
					var steel := clampf(luma * 0.42 + 0.14, 0.14, 0.44)
					mat.albedo_color = Color(steel, steel, steel * 1.02)
					mat.roughness = 0.86
					mat.metallic = 0.18
				mi.set_surface_override_material(s_idx, mat)
	for child in node.get_children():
		_apply_brutalist_weapon_grade(child, accent)


func _setup_grapple_visuals() -> void:
	_grapple_root = Node3D.new()
	_grapple_root.name = "GrappleVisuals"
	_grapple_root.top_level = true
	_grapple_root.visible = false
	add_child(_grapple_root)

	_grapple_mat = StandardMaterial3D.new()
	_grapple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_grapple_mat.albedo_color = Color(0.76, 0.78, 0.78)

	_grapple_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.028
	cyl.bottom_radius = 0.028
	cyl.height = 1.0
	cyl.radial_segments = 8
	_grapple_beam.mesh = cyl
	_grapple_beam.material_override = _grapple_mat
	_grapple_root.add_child(_grapple_beam)

	_grapple_anchor = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.28, 0.28)
	_grapple_anchor.mesh = box
	_grapple_anchor.material_override = _grapple_mat
	_grapple_root.add_child(_grapple_anchor)


func _spawn_fx_spark_burst(world_pos: Vector3, col: Color, count: int, speed_base: float, size_v: float = 0.09, life_dur: float = 0.34, grav_scale: float = 1.0) -> void:
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	var bm := BoxMesh.new()
	bm.size = Vector3(size_v, size_v, size_v * 2.2)
	for i in range(count):
		if _fx_particles.size() >= 120:
			var old: Dictionary = _fx_particles.pop_front()
			var old_n := old["node"] as Node3D
			if is_instance_valid(old_n):
				old_n.queue_free()
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = mat
		mi.top_level = true
		parent_node.add_child(mi)
		mi.global_position = world_pos
		var rdir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.35, 1.15), randf_range(-1.0, 1.0)).normalized()
		var vel := rdir * randf_range(speed_base * 0.55, speed_base * 1.25)
		_fx_particles.append({
			"node": mi,
			"mat": mat,
			"vel": vel,
			"spin": Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)),
			"t": 0.0,
			"dur": life_dur * randf_range(0.75, 1.25),
			"grav": 22.0 * grav_scale,
		})


func _spawn_shell_casing(col: Color) -> void:
	if camera == null:
		return
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node == null:
		return
	if _fx_particles.size() >= 64:
		var old: Dictionary = _fx_particles.pop_front()
		var old_n := old["node"] as Node3D
		if is_instance_valid(old_n):
			old_n.queue_free()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.84, 0.42).lerp(col, 0.35)
	var cm := BoxMesh.new()
	cm.size = Vector3(0.024, 0.024, 0.075)
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.top_level = true
	parent_node.add_child(mi)
	var start_p := _muzzle_pos() + camera.global_basis.x * 0.14 - camera.global_basis.z * -0.18
	mi.global_position = start_p
	var eject_vel := velocity * movement_time_scale + camera.global_basis.x * randf_range(3.2, 5.4) + camera.global_basis.y * randf_range(2.2, 3.8) + camera.global_basis.z * randf_range(0.6, 1.8)
	_fx_particles.append({
		"node": mi,
		"mat": mat,
		"vel": eject_vel,
		"spin": Vector3(randf_range(-22.0, 22.0), randf_range(-22.0, 22.0), randf_range(-22.0, 22.0)),
		"t": 0.0,
		"dur": 0.55,
		"grav": 18.0,
	})


func _make_soft_particle_tex() -> Texture2D:
	if _soft_particle_tex != null:
		return _soft_particle_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.15, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_soft_particle_tex = ImageTexture.create_from_image(img)
	return _soft_particle_tex


func _setup_psx_camera_pass() -> void:
	if camera == null:
		return
	var psx_shader := load("res://shaders/psx_camera.gdshader") as Shader
	if psx_shader == null:
		return
	var quad_inst := MeshInstance3D.new()
	quad_inst.name = "PSXFogPass"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	qm.flip_faces = true
	quad_inst.mesh = qm
	quad_inst.extra_cull_margin = 16384.0
	quad_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = psx_shader
	mat.render_priority = -128
	quad_inst.material_override = mat
	_psx_fog_mat = mat
	camera.add_child(quad_inst)
	sync_psx_fog_to_world_env()
	call_deferred(&"sync_psx_fog_to_world_env")


func sync_psx_fog_to_world_env() -> void:
	if _psx_fog_mat == null or get_tree() == null:
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	if scene_root == null:
		return
	var we := scene_root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null or we.environment == null:
		return
	var env := we.environment
	var fcol := env.fog_light_color
	var scol := Color(fcol.r * 0.91, fcol.g * 0.94, fcol.b * 0.97, 1.0)
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		scol = (env.sky.sky_material as ProceduralSkyMaterial).sky_top_color
	_psx_fog_mat.set_shader_parameter(&"fog_color", fcol)
	_psx_fog_mat.set_shader_parameter(&"sky_top_color", scol)
	var dens := maxf(env.fog_density, 0.0012)
	var scale_f := clampf(0.0026 / dens, 0.58, 1.35)
	_psx_fog_mat.set_shader_parameter(&"fog_start", 42.0 * scale_f)
	_psx_fog_mat.set_shader_parameter(&"fog_end", 165.0 * scale_f)


func _setup_kinetic_particles() -> void:
	var soft_tex := _make_soft_particle_tex()

	_grind_sparks_fx = GPUParticles3D.new()
	_grind_sparks_fx.name = "GrindSparksFX"
	_grind_sparks_fx.position = Vector3(0.0, 0.14, 0.0)
	_grind_sparks_fx.local_coords = false
	_grind_sparks_fx.emitting = false
	_grind_sparks_fx.amount = 64
	_grind_sparks_fx.lifetime = 0.44
	_grind_sparks_fx.visibility_aabb = AABB(Vector3(-18.0, -8.0, -18.0), Vector3(36.0, 18.0, 36.0))
	_grind_sparks_pm = ParticleProcessMaterial.new()
	_grind_sparks_pm.particle_flag_align_y = true
	_grind_sparks_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_grind_sparks_pm.emission_sphere_radius = 0.14
	_grind_sparks_pm.direction = Vector3(0.0, 0.35, 1.0).normalized()
	_grind_sparks_pm.spread = 34.0
	_grind_sparks_pm.initial_velocity_min = 6.5
	_grind_sparks_pm.initial_velocity_max = 15.5
	_grind_sparks_pm.gravity = Vector3(0.0, -24.0, 0.0)
	_grind_sparks_pm.scale_min = 0.65
	_grind_sparks_pm.scale_max = 1.45
	var s_grad := Gradient.new()
	s_grad.colors = PackedColorArray([Color(1.0, 0.94, 0.72, 1.0), Color(0.98, 0.56, 0.18, 0.92), Color(0.74, 0.24, 0.08, 0.0)])
	s_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var s_ramp := GradientTexture1D.new()
	s_ramp.gradient = s_grad
	_grind_sparks_pm.color_ramp = s_ramp
	_grind_sparks_fx.process_material = _grind_sparks_pm
	var spark_q := QuadMesh.new()
	spark_q.size = Vector2(0.045, 0.26)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	spark_mat.albedo_texture = soft_tex
	spark_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	spark_q.material = spark_mat
	_grind_sparks_fx.draw_pass_1 = spark_q
	add_child(_grind_sparks_fx)

	_slide_dust_fx = GPUParticles3D.new()
	_slide_dust_fx.name = "SlideDustFX"
	_slide_dust_fx.position = Vector3(0.0, 0.18, 0.0)
	_slide_dust_fx.local_coords = false
	_slide_dust_fx.emitting = false
	_slide_dust_fx.amount = 42
	_slide_dust_fx.lifetime = 0.72
	_slide_dust_fx.visibility_aabb = AABB(Vector3(-18.0, -4.0, -18.0), Vector3(36.0, 12.0, 36.0))
	_slide_dust_pm = ParticleProcessMaterial.new()
	_slide_dust_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_slide_dust_pm.emission_sphere_radius = 0.34
	_slide_dust_pm.direction = Vector3(0.0, 0.42, 1.0).normalized()
	_slide_dust_pm.spread = 36.0
	_slide_dust_pm.initial_velocity_min = 1.4
	_slide_dust_pm.initial_velocity_max = 4.2
	_slide_dust_pm.gravity = Vector3(0.0, 0.75, 0.0)
	_slide_dust_pm.damping_min = 1.2
	_slide_dust_pm.damping_max = 2.4
	_slide_dust_pm.scale_min = 0.55
	_slide_dust_pm.scale_max = 1.65
	var d_grad := Gradient.new()
	d_grad.colors = PackedColorArray([Color(0.68, 0.69, 0.68, 0.0), Color(0.66, 0.67, 0.66, 0.34), Color(0.58, 0.60, 0.60, 0.14), Color(0.54, 0.56, 0.57, 0.0)])
	d_grad.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	var d_ramp := GradientTexture1D.new()
	d_ramp.gradient = d_grad
	_slide_dust_pm.color_ramp = d_ramp
	_slide_dust_fx.process_material = _slide_dust_pm
	var dust_q := QuadMesh.new()
	dust_q.size = Vector2(0.85, 0.85)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.vertex_color_use_as_albedo = true
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.albedo_texture = soft_tex
	dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dust_q.material = dust_mat
	_slide_dust_fx.draw_pass_1 = dust_q
	add_child(_slide_dust_fx)

	_wallrun_fx = GPUParticles3D.new()
	_wallrun_fx.name = "WallRunFX"
	_wallrun_fx.position = Vector3(0.0, 0.85, 0.0)
	_wallrun_fx.local_coords = false
	_wallrun_fx.emitting = false
	_wallrun_fx.amount = 36
	_wallrun_fx.lifetime = 0.52
	_wallrun_fx.visibility_aabb = AABB(Vector3(-16.0, -6.0, -16.0), Vector3(32.0, 14.0, 32.0))
	_wallrun_pm = ParticleProcessMaterial.new()
	_wallrun_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_wallrun_pm.emission_sphere_radius = 0.24
	_wallrun_pm.direction = Vector3(0.0, 0.25, 1.0).normalized()
	_wallrun_pm.spread = 32.0
	_wallrun_pm.initial_velocity_min = 2.0
	_wallrun_pm.initial_velocity_max = 5.5
	_wallrun_pm.gravity = Vector3(0.0, -7.5, 0.0)
	_wallrun_pm.scale_min = 0.35
	_wallrun_pm.scale_max = 1.05
	var w_grad := Gradient.new()
	w_grad.colors = PackedColorArray([Color(0.82, 0.72, 0.56, 0.0), Color(0.72, 0.70, 0.66, 0.42), Color(0.56, 0.58, 0.59, 0.16), Color(0.52, 0.54, 0.55, 0.0)])
	w_grad.offsets = PackedFloat32Array([0.0, 0.18, 0.64, 1.0])
	var w_ramp := GradientTexture1D.new()
	w_ramp.gradient = w_grad
	_wallrun_pm.color_ramp = w_ramp
	_wallrun_fx.process_material = _wallrun_pm
	var wr_q := QuadMesh.new()
	wr_q.size = Vector2(0.55, 0.55)
	wr_q.material = dust_mat
	_wallrun_fx.draw_pass_1 = wr_q
	add_child(_wallrun_fx)

	_ambient_ash_fx = GPUParticles3D.new()
	_ambient_ash_fx.name = "AmbientAshFX"
	_ambient_ash_fx.position = Vector3(0.0, 3.6, 0.0)
	_ambient_ash_fx.local_coords = false
	_ambient_ash_fx.emitting = true
	_ambient_ash_fx.amount = 64
	_ambient_ash_fx.lifetime = 4.5
	_ambient_ash_fx.preprocess = 2.0
	_ambient_ash_fx.visibility_aabb = AABB(Vector3(-24.0, -14.0, -24.0), Vector3(48.0, 28.0, 48.0))
	var ash_pm := ParticleProcessMaterial.new()
	ash_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ash_pm.emission_box_extents = Vector3(14.0, 7.5, 14.0)
	ash_pm.direction = Vector3(0.35, -0.25, -0.20).normalized()
	ash_pm.spread = 45.0
	ash_pm.initial_velocity_min = 0.35
	ash_pm.initial_velocity_max = 1.15
	ash_pm.gravity = Vector3(0.18, -0.14, -0.10)
	ash_pm.scale_min = 0.05
	ash_pm.scale_max = 0.12
	var a_grad := Gradient.new()
	a_grad.colors = PackedColorArray([Color(0.76, 0.78, 0.78, 0.0), Color(0.74, 0.76, 0.75, 0.30), Color(0.68, 0.70, 0.70, 0.24), Color(0.68, 0.70, 0.70, 0.0)])
	a_grad.offsets = PackedFloat32Array([0.0, 0.22, 0.78, 1.0])
	var a_ramp := GradientTexture1D.new()
	a_ramp.gradient = a_grad
	ash_pm.color_ramp = a_ramp
	_ambient_ash_fx.process_material = ash_pm
	var ash_q := QuadMesh.new()
	ash_q.size = Vector2(0.42, 0.42)
	ash_q.material = dust_mat
	_ambient_ash_fx.draw_pass_1 = ash_q
	add_child(_ambient_ash_fx)


func _update_kinetic_particles() -> void:
	var spd := velocity.length()
	var back_dir := -velocity.normalized() if spd > 0.5 else global_basis.z

	if _grind_sparks_fx != null and _grind_sparks_pm != null:
		var on_rail := (state == MoveState.RAIL_GRIND and _active_rail != null and spd > 2.5)
		_grind_sparks_fx.emitting = on_rail
		if on_rail:
			_grind_sparks_pm.direction = (back_dir * 0.82 + Vector3.UP * 0.42).normalized()
			var sp_scale := clampf(spd / 26.0, 0.55, 1.65)
			_grind_sparks_pm.initial_velocity_min = 6.0 * sp_scale
			_grind_sparks_pm.initial_velocity_max = 15.0 * sp_scale

	if _slide_dust_fx != null and _slide_dust_pm != null:
		var on_slide := (state == MoveState.SLIDING and is_on_floor() and spd > 3.5)
		_slide_dust_fx.emitting = on_slide
		if on_slide:
			_slide_dust_pm.direction = (back_dir * 0.72 + Vector3.UP * 0.55).normalized()

	if _wallrun_fx != null and _wallrun_pm != null:
		var on_wall := (state == MoveState.WALL_RUN and _wall_normal.length_squared() > 0.1 and spd > 3.0)
		_wallrun_fx.emitting = on_wall
		if on_wall:
			_wallrun_fx.global_position = global_position + Vector3(0.0, 0.82, 0.0) - _wall_normal * 0.54
			_wallrun_pm.direction = (back_dir * 0.70 + _wall_normal * 0.48 + Vector3.UP * 0.25).normalized()


func _spawn_dust_burst(pos: Vector3, normal: Vector3, count: int = 10, power: float = 1.0) -> void:
	var parent_n := get_parent()
	if parent_n == null:
		return
	var n_dir := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	var tan_a := n_dir.cross(Vector3.RIGHT if absf(n_dir.dot(Vector3.RIGHT)) < 0.85 else Vector3.FORWARD).normalized()
	var tan_b := n_dir.cross(tan_a).normalized()
	var soft_tex := _make_soft_particle_tex()

	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust_mat.albedo_color = Color(0.64, 0.65, 0.64, 0.46)
	dust_mat.albedo_texture = soft_tex
	dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var chip_mat := StandardMaterial3D.new()
	chip_mat.albedo_color = Color(0.32, 0.33, 0.34)
	chip_mat.roughness = 0.92

	for i in range(count):
		var ang := (float(i) / float(maxi(count, 1))) * TAU + randf_range(-0.35, 0.35)
		var rad_dir := (tan_a * cos(ang) + tan_b * sin(ang)).normalized()
		var is_chip := (i % 3 == 0)
		var mi := MeshInstance3D.new()
		if is_chip:
			var bm := BoxMesh.new()
			var cs := randf_range(0.07, 0.16) * clampf(power, 0.6, 1.5)
			bm.size = Vector3(cs, cs * 0.7, cs * 1.2)
			mi.mesh = bm
			mi.material_override = chip_mat
		else:
			var qm := QuadMesh.new()
			var ds := randf_range(0.65, 1.45) * clampf(power, 0.6, 1.6)
			qm.size = Vector2(ds, ds)
			mi.mesh = qm
			mi.material_override = dust_mat
		parent_n.add_child(mi)
		mi.global_position = pos + rad_dir * randf_range(0.1, 0.45) + n_dir * 0.14
		var v := rad_dir * randf_range(2.2, 6.2) * power + n_dir * randf_range(1.2, 4.4) * power
		_fx_particles.append({
			"node": mi,
			"vel": v,
			"spin": Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)) if is_chip else Vector3.ZERO,
			"t": 0.0,
			"dur": randf_range(0.38, 0.68),
			"grav": 18.0 if is_chip else -0.8,
		})


func _update_fx_particles(delta: float) -> void:
	var i := _fx_particles.size() - 1
	while i >= 0:
		var item: Dictionary = _fx_particles[i]
		var n := item["node"] as MeshInstance3D
		if n == null or not is_instance_valid(n):
			_fx_particles.remove_at(i)
			i -= 1
			continue
		var nt: float = float(item["t"]) + delta
		var dur: float = float(item["dur"])
		item["t"] = nt
		if nt >= dur:
			n.queue_free()
			_fx_particles.remove_at(i)
			i -= 1
			continue
		var vel: Vector3 = item["vel"]
		vel.y -= float(item["grav"]) * delta
		item["vel"] = vel
		n.global_position += vel * delta
		var spin: Vector3 = item["spin"]
		n.rotation += spin * delta
		var p := clampf(nt / maxf(dur, 0.01), 0.0, 1.0)
		n.scale = Vector3.ONE * lerpf(1.0, 0.18, p)
		i -= 1


func _update_cinematic_time_scale() -> void:
	if is_dead:
		return
	if dash_slowmo_active or tutorial_slowmo_active:
		return
	var now_ms := Time.get_ticks_msec()
	if _clear_slowmo_dur_ms > 0:
		var elapsed := now_ms - _clear_slowmo_start_ms
		if elapsed >= _clear_slowmo_dur_ms:
			_clear_slowmo_dur_ms = 0
			Engine.time_scale = 1.0
		else:
			var t := clampf(float(elapsed) / float(_clear_slowmo_dur_ms), 0.0, 1.0)
			var ease_t := t * t * (3.0 - 2.0 * t)
			Engine.time_scale = lerpf(0.36, 1.0, ease_t)
		return
	if _hitstop_end_ms > 0:
		if now_ms >= _hitstop_end_ms:
			_hitstop_end_ms = 0
			Engine.time_scale = 1.0
		else:
			Engine.time_scale = _hitstop_scale
	elif absf(Engine.time_scale - 1.0) > 0.005:
		Engine.time_scale = 1.0


func _trigger_kill_hitstop(dur_ms: int = 38, scale_v: float = 0.26) -> void:
	if dash_slowmo_active or _clear_slowmo_dur_ms > 0:
		return
	_hitstop_end_ms = Time.get_ticks_msec() + dur_ms
	_hitstop_scale = scale_v
	Engine.time_scale = scale_v


func _spawn_arena_clear_fx(gate_pos: Vector3 = Vector3.ZERO) -> void:
	var c_pos := global_position + Vector3(0.0, 0.6, 0.0)
	_spawn_fx_ring(c_pos, Vector3.UP, Color(0.45, 0.88, 0.68), 0.72, 24.0)
	_spawn_fx_ring(c_pos + Vector3(0.0, 1.2, 0.0), Vector3.UP, Color(0.86, 0.84, 0.72), 0.90, 34.0)
	_spawn_fx_spark_burst(c_pos + Vector3(0.0, 1.5, 0.0), Color(0.48, 0.90, 0.70), 16, 18.0, 0.14, 0.90, 0.30)
	_spawn_fx_spark_burst(c_pos + Vector3(0.0, 2.0, 0.0), Color(0.90, 0.88, 0.76), 10, 14.0, 0.12, 1.00, 0.18)
	if gate_pos.length_squared() > 1.0:
		_spawn_fx_ring(gate_pos, Vector3.FORWARD, Color(0.48, 0.92, 0.74), 0.95, 36.0)
		_spawn_fx_ring(gate_pos, Vector3.UP, Color(0.88, 0.86, 0.76), 1.10, 42.0)
		_spawn_fx_spark_burst(gate_pos, Color(0.48, 0.92, 0.74), 18, 22.0, 0.18, 1.15, 0.15)


func _unhandled_input(event: InputEvent) -> void:
	if console_open or cassette_open or is_dead or intro_locked or tutorial_completed_lock:
		return
	if reload_active:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var mm_c := event as InputEventMouseMotion
			_process_reload_gesture_motion(mm_c.relative)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_cancel"):
			_cancel_reload_gesture()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("throw_weapon"):
			_cancel_reload_gesture()
			_throw_active_weapon()
		elif event.is_action_pressed("perk_next"):
			_cancel_reload_gesture()
			_cycle_active_perk(1)
		elif event.is_action_pressed("melee_kick"):
			_cancel_reload_gesture()
			_trigger_melee_kick()
		elif event.is_action_pressed("activate_perk") and not noclip_mode:
			_cancel_reload_gesture()
		return
	if dash_slowmo_active:
		if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
			_execute_side_dash(-1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
			_execute_side_dash(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_cancel"):
			_cancel_side_dash_slowmo()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if absf(_dash_yaw_remaining) <= 0.001:
			var mm := event as InputEventMouseMotion
			rotate_y(-mm.relative.x * mouse_sensitivity)
			_pitch = clampf(_pitch - mm.relative.y * mouse_sensitivity, deg_to_rad(-88.0), deg_to_rad(88.0))
			_wpn_sway_x = clampf(_wpn_sway_x - mm.relative.x * 0.00055, -0.045, 0.045)
			_wpn_sway_y = clampf(_wpn_sway_y + mm.relative.y * 0.00045, -0.035, 0.035)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_mouse_capture_cooldown = 0.16
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_active_perk(-1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_active_perk(1)
	elif event.is_action_pressed("throw_weapon"):
		_throw_active_weapon()
	elif event.is_action_pressed("perk_next"):
		_cycle_active_perk(1)
	elif event.is_action_pressed("melee_kick"):
		_trigger_melee_kick()
	elif event.is_action_pressed("restart"):
		respawn_at_active()
	elif event.is_action_pressed("warp_sandbox") and not single_map_mode:
		teleport_to_sandbox()
	elif event.is_action_pressed("warp_course") and not single_map_mode:
		teleport_to_course(1)
	elif event.is_action_pressed("warp_course_2") and not single_map_mode:
		teleport_to_course(2)
	elif event.is_action_pressed("warp_course_3") and not single_map_mode:
		teleport_to_course(3)


func _surf_vel(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _up_speed(v: Vector3) -> float:
	return v.y


func _set_surf_vel(surf: Vector3) -> void:
	velocity.x = surf.x
	velocity.z = surf.z


func _set_surf_and_up(surf: Vector3, up_spd: float) -> void:
	velocity = Vector3(surf.x, up_spd, surf.z)


func _look_surf_fwd() -> Vector3:
	var f := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z)
	return f.normalized() if f.length_squared() > 0.0004 else Vector3.FORWARD


func _physics_process(delta: float) -> void:
	if console_open or cassette_open:
		if dash_slowmo_active:
			_cancel_side_dash_slowmo()
		_hitstop_end_ms = 0
		_clear_slowmo_dur_ms = 0
		Engine.time_scale = 1.0
		if cassette_open:
			velocity.x = move_toward(velocity.x, 0.0, 32.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 32.0 * delta)
			if not is_on_floor():
				velocity.y -= gravity * delta
			move_and_slide()
			horiz_speed = Vector2(velocity.x, velocity.z).length()
			if _weapon_rig != null:
				_weapon_rig.visible = false
			if _weapon_25d_sprite != null:
				_weapon_25d_sprite.visible = false
			if _weapon_25d_flash != null:
				_weapon_25d_flash.visible = false
		return

	_update_cinematic_time_scale()
	if crosshair_bloom > 0.0:
		crosshair_bloom = maxf(0.0, crosshair_bloom - delta * 11.5)
	if arena_clear_banner_timer > 0.0:
		arena_clear_banner_timer = maxf(0.0, arena_clear_banner_timer - (delta / maxf(Engine.time_scale, 0.05)))

	if dash_slowmo_active:
		var elapsed_ms := Time.get_ticks_msec() - _dash_slowmo_start_ms
		dash_slowmo_ratio = clampf(1.0 - float(elapsed_ms) / float(_dash_slowmo_duration_ms), 0.0, 1.0)
		if elapsed_ms >= _dash_slowmo_duration_ms:
			_cancel_side_dash_slowmo()

	if _dash_input_lock_timer > 0.0:
		_dash_input_lock_timer = maxf(0.0, _dash_input_lock_timer - delta)

	if absf(_dash_yaw_remaining) > 0.0005:
		var step_mag := minf(absf(_dash_yaw_remaining), _dash_turn_speed * delta)
		var turn_step := signf(_dash_yaw_remaining) * step_mag
		rotate_y(turn_step)
		_dash_yaw_remaining -= turn_step

	if _mouse_capture_cooldown > 0.0:
		_mouse_capture_cooldown = maxf(0.0, _mouse_capture_cooldown - delta)
	if _weapon_fire_cd > 0.0:
		_weapon_fire_cd = maxf(0.0, _weapon_fire_cd - delta)
	if _kick_cd > 0.0:
		_kick_cd = maxf(0.0, _kick_cd - delta)
	if _kick_hitbox_timer > 0.0:
		_kick_hitbox_timer = maxf(0.0, _kick_hitbox_timer - delta)
		if not _kick_hit_done:
			_check_kick_hit()
	if _damage_invuln_timer > 0.0:
		_damage_invuln_timer = maxf(0.0, _damage_invuln_timer - delta)
	if damage_flash > 0.0:
		damage_flash = maxf(0.0, damage_flash - delta * 2.4)
	if heal_flash > 0.0:
		heal_flash = maxf(0.0, heal_flash - delta * 2.6)
	var di := damage_indicators.size() - 1
	while di >= 0:
		var item: Dictionary = damage_indicators[di]
		var nt: float = float(item["t"]) + delta
		item["t"] = nt
		if nt >= float(item["dur"]):
			damage_indicators.remove_at(di)
		di -= 1
	if hitmarker_timer > 0.0:
		hitmarker_timer = maxf(0.0, hitmarker_timer - delta)
	if last_hit_timer > 0.0:
		last_hit_timer = maxf(0.0, last_hit_timer - delta)
	if death_cause_timer > 0.0:
		death_cause_timer = maxf(0.0, death_cause_timer - delta)
	var in_combat_now := _is_in_active_combat()
	if _hp_regen_delay > 0.0:
		_hp_regen_delay = maxf(0.0, _hp_regen_delay - delta)
	elif player_hp < player_max_hp and not in_combat_now:
		player_hp = minf(player_max_hp, player_hp + 24.0 * delta)
	if in_combat_now:
		_combat_hud_timer = maxf(_combat_hud_timer, 3.0)
	elif _combat_hud_timer > 0.0:
		_combat_hud_timer = maxf(0.0, _combat_hud_timer - delta)
	var want_hp_hud := (in_combat_now or _combat_hud_timer > 0.0 or player_hp < player_max_hp - 0.5)
	hp_hud_alpha = move_toward(hp_hud_alpha, 1.0 if want_hp_hud else 0.0, (5.5 if want_hp_hud else 1.8) * delta)
	if ricochet_timer > 0.0:
		ricochet_timer = maxf(0.0, ricochet_timer - delta)
	if _ricochet_wall_suppress_timer > 0.0:
		_ricochet_wall_suppress_timer = maxf(0.0, _ricochet_wall_suppress_timer - delta)

	var move_scale := clampf(movement_time_scale, 0.35, 1.0)
	var move_dt := delta * move_scale

	_update_echo_history(move_dt)
	_update_conjured_slabs(delta)
	_update_fx_rings(delta)
	_update_fx_particles(delta)
	_update_kinetic_particles()
	_update_tracers(delta)

	if is_dead:
		var real_dt := delta / maxf(Engine.time_scale, 0.05)
		_death_cam_t += real_dt
		if _weapon_rig != null:
			_weapon_rig.visible = false
		_shake_trauma = maxf(0.0, _shake_trauma - real_dt * 1.65)
		var d_prog := clampf(_death_cam_t / 0.48, 0.0, 1.0)
		var ease_d := 1.0 - pow(1.0 - d_prog, 3.0)
		var drop_y := lerpf(stand_eye_height, 0.36, ease_d)
		var sh_mag := _shake_trauma * _shake_trauma * 0.055
		var sh_v := Vector3(randf_range(-sh_mag, sh_mag), randf_range(-sh_mag, sh_mag), 0.0)
		head.position = Vector3(0.0, drop_y, 0.0) + sh_v
		var d_roll := _death_roll_dir * deg_to_rad(42.0) * ease_d
		var d_pitch := clampf(_pitch + deg_to_rad(22.0) * ease_d, deg_to_rad(-82.0), deg_to_rad(82.0))
		camera.rotation = Vector3(d_pitch, 0.0, d_roll)
		camera.fov = lerpf(camera.fov, 114.0, clampf(8.0 * real_dt, 0.0, 1.0))
		velocity = _death_push_vel * maxf(0.0, 1.0 - d_prog * 1.1)
		velocity.y -= 14.0 * delta
		move_and_slide()
		return

	_update_gun_aim_assist()

	if course_active and not run_untimed and not is_dead and not get_tree().paused:
		course_timer += delta
		_ghost_sample_accum += delta
		if _ghost_sample_accum >= 0.04:
			_ghost_sample_accum -= 0.04
			_ghost_samples.append(course_timer)
			_ghost_samples.append(global_position.x)
			_ghost_samples.append(global_position.y)
			_ghost_samples.append(global_position.z)
			_ghost_samples.append(rotation.y)

	if noclip_mode:
		_process_noclip_movement(delta)
		_update_collider_height(delta)
		_update_state_enum()
		_update_telemetry_and_visuals(delta)
		return

	if intro_locked or tutorial_completed_lock:
		if cutscene_hold_player:
			velocity = Vector3.ZERO
			_update_collider_height(delta)
			_update_state_enum()
			_update_telemetry_and_visuals(delta)
			return
		if _active_rail != null:
			_process_rail_grind(move_dt)
			if _active_rail != null and not tutorial_completed_lock:
				var rail_fwd := _active_rail.sample_world_tangent(_rail_offset) * _rail_dir
				var flat_f := Vector3(rail_fwd.x, 0.0, rail_fwd.z)
				if flat_f.length_squared() > 0.001:
					var target_yaw := atan2(-flat_f.x, -flat_f.z)
					rotation.y = lerp_angle(rotation.y, target_yaw, clampf(4.0 * delta, 0.0, 1.0))
				_pitch = lerpf(_pitch, deg_to_rad(-4.0), clampf(3.0 * delta, 0.0, 1.0))
		else:
			if tutorial_completed_lock:
				velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
			velocity.y -= gravity * move_dt
			move_and_slide()
		_update_collider_height(delta)
		_update_state_enum()
		_update_telemetry_and_visuals(delta)
		return

	if grapple_mode != GrappleMode.TETHER:
		if _grapple_recharge_wait > 0.0:
			_grapple_recharge_wait = maxf(0.0, _grapple_recharge_wait - delta)
		elif grapple_stamina < 1.0:
			var g_rec := grapple_recharge_ground if (is_on_floor() or _active_rail != null) else grapple_recharge_air
			grapple_stamina = minf(1.0, grapple_stamina + g_rec * delta)
			if grapple_stamina_depleted and grapple_stamina >= grapple_min_start_charge:
				grapple_stamina_depleted = false
		grapple_time_ratio = clampf(1.0 - grapple_stamina, 0.0, 1.0)
	if _slide_boost_cd > 0.0:
		_slide_boost_cd = max(0.0, _slide_boost_cd - move_dt)
	if _wall_regrab_timer > 0.0:
		_wall_regrab_timer = max(0.0, _wall_regrab_timer - move_dt)
	if not _is_wallrunning:
		if _wall_recharge_wait > 0.0:
			_wall_recharge_wait = maxf(0.0, _wall_recharge_wait - delta)
		elif wall_stamina < 1.0:
			var rec_rate := wallrun_recharge_ground if (is_on_floor() or _active_rail != null) else wallrun_recharge_air
			wall_stamina = minf(1.0, wall_stamina + rec_rate * delta)
			if wall_stamina_depleted and wall_stamina >= wallrun_min_start_charge:
				wall_stamina_depleted = false
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = max(0.0, _jump_buffer_timer - delta)
	if _bounce_grace_timer > 0.0:
		_bounce_grace_timer = maxf(0.0, _bounce_grace_timer - delta)
	if _rail_cooldown > 0.0:
		_rail_cooldown = maxf(0.0, _rail_cooldown - move_dt)
	if _grapple_ricochet_cd > 0.0:
		_grapple_ricochet_cd = maxf(0.0, _grapple_ricochet_cd - move_dt)
	if _recent_horiz_timer > 0.0:
		_recent_horiz_timer = maxf(0.0, _recent_horiz_timer - move_dt)
	var cur_hvel_sample := Vector3(velocity.x, 0.0, velocity.z)
	if cur_hvel_sample.length() >= _recent_horiz_vel.length() or _recent_horiz_timer <= 0.0:
		_recent_horiz_vel = cur_hvel_sample
		_recent_horiz_timer = 0.16

	if not Input.is_action_pressed("slide"):
		_slam_locked_until_release = false

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time

	if is_in_start_room():
		_process_start_room_movement(move_dt)
		_update_collider_height(delta)
		_update_state_enum()
		_update_telemetry_and_visuals(delta)
		return

	_update_grapple_targeting_and_input()

	if _active_rail != null:
		_process_rail_grind(move_dt)
		_update_collider_height(delta)
		_update_state_enum()
		_update_telemetry_and_visuals(delta)
		return

	if _is_vaulting:
		_process_vault(move_dt)
		_update_telemetry_and_visuals(delta)
		return

	var input_vec := _get_input_vector()
	var wish_dir := global_basis * Vector3(input_vec.x, 0.0, input_vec.y)
	wish_dir.y = 0.0
	if wish_dir.length_squared() > 0.0001:
		wish_dir = wish_dir.normalized()

	var on_floor := is_on_floor() and not _just_launched
	_just_launched = false

	if not on_floor:
		_air_time += move_dt
		if _air_time > 0.055:
			_is_sliding = false
		_pre_land_horiz_vel = Vector3(velocity.x, 0.0, velocity.z)
		if velocity.y < 0.0:
			_peak_fall_speed = maxf(_peak_fall_speed, -velocity.y)
		if _coyote_timer > 0.0:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)
	else:
		if not _was_on_floor and _air_time > 0.055:
			_on_landed(wish_dir)
		_recharge_air_jump()
		_air_time = 0.0
		_coyote_timer = coyote_time

	if on_floor and _bounce_grace_timer <= 0.0 and not _is_sliding:
		_peak_fall_speed = 0.0
		_was_slamming = false
		_is_slamming = false
		_slam_time = 0.0

	var jumped_this_frame := false
	if _jump_buffer_timer > 0.0:
		if grapple_mode != GrappleMode.NONE:
			_perform_grapple_release_jump()
			jumped_this_frame = true
		elif _is_wallrunning:
			_perform_wall_kick(wish_dir)
			jumped_this_frame = true
		elif on_floor or _coyote_timer > 0.0 or _bounce_grace_timer > 0.0:
			_perform_jump_or_bounce(wish_dir)
			jumped_this_frame = true
		elif double_jump_unlocked and air_jumps_left > 0:
			_perform_air_double_jump(wish_dir)
			jumped_this_frame = true

	if not jumped_this_frame:
		if grapple_mode != GrappleMode.NONE:
			_process_grapple_movement(move_dt, wish_dir)
		elif not on_floor:
			if _is_wallrunning:
				_process_wallrun(move_dt, wish_dir)
			else:
				if not _try_start_wallrun(wish_dir):
					_process_air_movement(move_dt, wish_dir, input_vec)
					_try_start_vault(wish_dir)
					_try_falling_rail_magnet()
		else:
			if _is_wallrunning:
				_end_wallrun()
			_process_ground_movement(move_dt, wish_dir, input_vec)

	var cap_now := _effective_speed_cap()
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	if hvel.length() > cap_now:
		hvel = hvel.normalized() * cap_now
		velocity.x = hvel.x
		velocity.z = hvel.z

	floor_snap_length = 0.35 if (on_floor and velocity.y <= 0.1 and not _is_wallrunning and grapple_mode == GrappleMode.NONE) else 0.0

	var pre_move_vel := velocity
	_was_on_floor = on_floor
	velocity *= move_scale
	move_and_slide()
	velocity /= move_scale

	if speed_cap_override > max_hard_speed:
		var post_hspd := Vector2(velocity.x, velocity.z).length()
		var floor_cap := maxf(max_hard_speed, post_hspd + 0.6)
		if speed_cap_override > floor_cap:
			speed_cap_override = maxf(floor_cap, speed_cap_override - 5.5 * delta)

	var did_perk_ricochet := false
	if ricochet_timer > 0.0:
		did_perk_ricochet = _check_perk_kinetic_ricochet(pre_move_vel)

	if not did_perk_ricochet and not on_floor:
		_catch_wall_from_collision(pre_move_vel, wish_dir)

	if not did_perk_ricochet and grapple_mode != GrappleMode.NONE and _grapple_ricochet_cd <= 0.0:
		_check_grapple_wall_ricochet(pre_move_vel)

	var void_y := -105.0 if active_course_id == 3 else -185.0
	if global_position.y < void_y:
		respawn_at_active()

	_update_collider_height(delta)
	_update_state_enum()
	_update_telemetry_and_visuals(delta)


func is_in_start_room() -> bool:
	if quick_test_active or noclip_mode:
		return false
	for g in get_tree().get_nodes_in_group(&"start_gates"):
		var gate := g as CheckpointGate
		if gate != null and gate.is_point_in_start_room(global_position):
			return true
	return false


func _process_start_room_movement(delta: float) -> void:
	_jump_buffer_timer = 0.0
	_slam_locked_until_release = Input.is_action_pressed("slide")
	_is_sliding = false
	_is_slamming = false
	_is_vaulting = false
	_accel_ramp = 0.0
	_air_time = 0.0
	_end_wallrun()
	if grapple_mode != GrappleMode.NONE:
		_release_grapple()

	var input_vec := _get_input_vector()
	var wish := global_basis * Vector3(input_vec.x, 0.0, input_vec.y)
	wish.y = 0.0
	wish = wish.limit_length(1.0)
	var hvel := Vector3(velocity.x, 0.0, velocity.z).move_toward(wish * start_room_speed, 45.0 * delta)
	velocity = Vector3(hvel.x, velocity.y - gravity * delta, hvel.z)

	var move_scale := clampf(movement_time_scale, 0.35, 1.0)
	floor_snap_length = 0.35
	velocity *= move_scale
	move_and_slide()
	velocity /= move_scale
	_was_on_floor = is_on_floor()


func _normalize_start_speed(gate_forward: Vector3) -> void:
	var dir := Vector3(velocity.x, 0.0, velocity.z)
	if dir.length() < 0.5:
		dir = Vector3(gate_forward.x, 0.0, gate_forward.z)
	dir = dir.normalized()
	velocity = Vector3(dir.x * start_room_speed, minf(velocity.y, 0.0), dir.z * start_room_speed)
	horiz_speed = start_room_speed
	_speed_display_blend = 0.0
	_recent_horiz_vel = Vector3(velocity.x, 0.0, velocity.z)
	_recent_horiz_timer = 0.0
	_pre_land_horiz_vel = _recent_horiz_vel
	_accel_ramp = 0.0
	_jump_buffer_timer = 0.0
	speed_cap_override = max_hard_speed
	bounce_chain = 0


func _get_input_vector() -> Vector2:
	if dash_slowmo_active:
		return Vector2.ZERO
	var x := 0.0 if _dash_input_lock_timer > 0.0 else Input.get_axis("move_left", "move_right")
	var y := Input.get_axis("move_forward", "move_backward")
	if _dash_input_lock_timer > 0.0:
		y = minf(y, 0.0)
	var v := Vector2(x, y)
	if v.length() > 1.0:
		v = v.normalized()
	return v


func _on_landed(wish_dir: Vector3) -> void:
	_bounce_grace_timer = bounce_grace_window
	var impact_speed := _peak_fall_speed

	if great_stomp_active:
		great_stomp_active = false
		_is_slamming = false
		_was_slamming = false
		_slam_time = 0.0
		_peak_fall_speed = 0.0
		_bounce_grace_timer = 0.0
		_is_sliding = false
		_just_launched = true
		floor_snap_length = 0.0
		var release_spd := _great_stomp_stored_speed
		_great_stomp_stored_speed = 0.0
		var release_dir := _look_surf_fwd()
		if wish_dir.length_squared() > 0.01:
			release_dir = release_dir.slerp(wish_dir.normalized(), 0.35).normalized()
		var out_h_spd := 0.0
		if release_spd > 1.0:
			out_h_spd = minf(release_spd + 2.5, perk_max_speed)
			if out_h_spd > max_hard_speed:
				speed_cap_override = minf(maxf(speed_cap_override, out_h_spd), perk_max_speed)
		elif wish_dir.length_squared() > 0.01:
			out_h_spd = 9.0
		var carry_h := release_dir * out_h_spd
		var stomp_jump_y := clampf(22.5 + impact_speed * 0.12, 23.0, 28.5)
		_set_surf_and_up(carry_h, stomp_jump_y)
		_recent_horiz_vel = carry_h
		_recent_horiz_timer = 0.22
		_cam_land_vel -= 7.2
		_cam_pitch_kick += 0.085
		_shake_trauma = clampf(_shake_trauma + 0.58, 0.0, 1.0)
		_trigger_kinetic_feedback("GREAT STOMP LAUNCH!", 2.5 if release_spd > 1.0 else 0.0, 1.15)
		_trigger_world_impact(1.35, global_position)
		_spawn_dust_burst(global_position, Vector3.UP, 16, 1.45)
		return

	if _is_slamming or _was_slamming:
		_is_slamming = false
		_slam_time = 0.0
		var slam_spd := maxf(impact_speed, slam_initial_down_speed)
		var slam_power := clampf(slam_spd / 24.0, 0.65, 1.55)
		_cam_land_vel -= slam_power * 6.4
		_shake_trauma = clampf(_shake_trauma + slam_power * 0.40, 0.0, 1.0)
		_trigger_world_impact(clampf(0.85 + slam_power * 0.25, 0.85, 1.25), global_position)
		_spawn_dust_burst(global_position, Vector3.UP, 14, clampf(slam_power, 0.85, 1.45))

		if Input.is_action_pressed("slide") and _jump_buffer_timer <= 0.0 and (_pre_land_horiz_vel.length() > 2.5 or wish_dir.length_squared() > 0.01):
			_start_slide(wish_dir, true, slam_spd)
		elif _jump_buffer_timer <= 0.0:
			kinetic_event.emit("SLAM IMPACT", 0.0, clampf(0.55 + slam_power * 0.25, 0.55, 1.0), global_position)
		return

	var dip_scale := clampf(impact_speed / 16.0, 0.15, 1.45)
	_cam_land_vel -= dip_scale * (4.6 - flow_factor * 1.4)
	_shake_trauma = clampf(_shake_trauma + dip_scale * 0.28, 0.0, 1.0)
	if impact_speed > 5.0:
		var land_db := lerpf(-13.0, -3.5, clampf((impact_speed - 5.0) / 18.0, 0.0, 1.0))
		KineticAudio.play_world_3d("land_heavy_01" if (randi() % 2 == 0) else "land_heavy_02", global_position, land_db, lerpf(1.12, 0.84, clampf(impact_speed / 22.0, 0.0, 1.0)), 0.06, 12.0, 85.0, KineticAudio.BUS_FOLEY)
	if impact_speed > 8.5:
		_spawn_dust_burst(global_position, Vector3.UP, 7, clampf(impact_speed / 18.0, 0.55, 1.05))

	if Input.is_action_pressed("slide") and _jump_buffer_timer <= 0.0 and (impact_speed > 7.5 or _pre_land_horiz_vel.length() > slide_min_speed):
		_start_slide(wish_dir, true, impact_speed)
	elif impact_speed > 10.0 and _jump_buffer_timer <= 0.0:
		_trigger_world_impact(clampf(impact_speed / 22.0, 0.25, 0.75), global_position)


func _process_ground_movement(delta: float, wish_dir: Vector3, input_vec: Vector2) -> void:
	var slide_held := Input.is_action_pressed("slide")
	var hvel := _surf_vel(velocity)
	var speed := hvel.length()

	if not _is_sliding:
		if slide_held and (speed >= slide_min_speed or _get_slope_downhill_factor(wish_dir) > 0.18):
			_start_slide(wish_dir, false, 0.0)
			return
	else:
		var must_stay_low := _is_ceiling_blocked()
		if not slide_held and not must_stay_low:
			_is_sliding = false
		else:
			_process_slide_physics(delta, wish_dir, input_vec)
			return

	if _bounce_grace_timer <= 0.0:
		_chain_reset_timer += delta
		if _chain_reset_timer > 0.45:
			bounce_chain = 0

	var pressing_back := input_vec.y > 0.35

	if wish_dir.length_squared() > 0.001:
		if speed < flow_threshold:
			_accel_ramp = minf(1.0, _accel_ramp + delta / heavy_ramp_duration)
		else:
			_accel_ramp = 1.0

		var smooth_t := _accel_ramp * _accel_ramp * (3.0 - 2.0 * _accel_ramp)
		var speed_flow_t := smoothstep(flow_threshold * 0.65, flow_threshold * 1.15, speed)
		var agility_t := maxf(smooth_t * 0.55, speed_flow_t)

		var effective_accel := lerpf(heavy_start_accel, flow_ground_accel, agility_t)
		var align := hvel.normalized().dot(wish_dir) if speed > 1.0 else 1.0

		if speed > 1.2 and (align < -0.20 or (pressing_back and align < 0.0)):
			var opp := clampf((-align - 0.10) / 0.90, 0.40, 1.0)
			var brake_rate := (back_brake_ground + speed * 1.65) * opp
			hvel = hvel.move_toward(Vector3.ZERO, brake_rate * delta)
		elif speed <= base_run_speed + 0.25:
			var target_vel := wish_dir * base_run_speed
			var turn_boost := lerpf(1.9, 1.0, clampf(align, 0.0, 1.0))
			hvel = hvel.move_toward(target_vel, effective_accel * turn_boost * delta)
		else:
			var current_dir := hvel.normalized()
			var steer_speed := lerpf(3.8, 6.6, speed_flow_t)
			var new_dir := current_dir.slerp(wish_dir, clampf(steer_speed * delta, 0.0, 1.0)).normalized()
			var decay := 0.0 if _bounce_grace_timer > 0.0 else flow_momentum_decay
			var new_speed := maxf(base_run_speed, speed - decay * delta)
			hvel = new_dir * new_speed
	else:
		_accel_ramp = maxf(0.0, _accel_ramp - delta * 4.5)
		var stop_friction := lerpf(heavy_friction, 30.0, smoothstep(flow_threshold, overdrive_threshold, speed)) + speed * 0.45
		if _bounce_grace_timer > 0.0:
			stop_friction *= 0.15
		hvel = hvel.move_toward(Vector3.ZERO, stop_friction * delta)

	_set_surf_vel(hvel)


func _start_slide(wish_dir: Vector3, from_landing: bool, impact_speed: float) -> void:
	_is_sliding = true
	_chain_reset_timer = 0.0
	var cur_surf := _surf_vel(velocity)
	var pre_surf := _surf_vel(_pre_land_horiz_vel)
	var hvel := pre_surf if (from_landing and pre_surf.length() > cur_surf.length()) else cur_surf
	var speed := hvel.length()

	if speed > 1.5:
		_slide_dir = hvel.normalized()
	elif wish_dir.length_squared() > 0.01:
		_slide_dir = wish_dir.normalized()
	else:
		_slide_dir = _look_surf_fwd()

	var bonus := 0.0

	if from_landing and (_was_slamming or impact_speed > 9.5):
		if _was_slamming:
			var excess_fall := maxf(0.0, impact_speed - slam_min_speed_gain_fall)
			var high_t := smoothstep(slam_high_drop_threshold, slam_max_fall_speed, impact_speed)
			var eff_cap := lerpf(slam_speed_soft_cap, slam_high_drop_cap, high_t)
			var eff_conv := lerpf(slam_fall_conversion, 0.24, high_t)
			var headroom := maxf(0.0, eff_cap - speed)
			bonus = minf(excess_fall * eff_conv, headroom)
			speed += bonus
			bounce_chain += 1
			max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
			course_max_chain = maxi(course_max_chain, bounce_chain)
			var s_lbl := "SKY SLAM SLIDE x%d" % bounce_chain if (high_t > 0.25 and bonus > 0.5) else ("SLAM SLIDE x%d" % bounce_chain if bonus > 0.15 else "SLAM SLIDE")
			_trigger_kinetic_feedback(
				s_lbl,
				bonus,
				clampf(0.45 + excess_fall * 0.022, 0.45, 0.96)
			)
		else:
			var high_drop := smoothstep(22.0, 48.0, impact_speed)
			var drop_cap := lerpf(26.0, 34.0, high_drop)
			var drop_conv := lerpf(bounce_fall_conversion * 0.85, 0.18, high_drop)
			var headroom := maxf(0.0, drop_cap - speed)
			bonus = minf(maxf(0.0, impact_speed - 9.5) * drop_conv, headroom)
			speed += bonus
			bounce_chain += 1
			max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
			course_max_chain = maxi(course_max_chain, bounce_chain)
			_trigger_kinetic_feedback("DROP SLIDE", bonus, clampf(0.50 + impact_speed * 0.02, 0.50, 0.95))
	elif _slide_boost_cd <= 0.0:
		_slide_boost_cd = slide_boost_cooldown_time
		if speed < slide_kick_soft_cap:
			bonus = minf(slide_kick_speed, slide_kick_soft_cap - speed)
		else:
			bonus = 0.20
		speed += bonus
		_trigger_kinetic_feedback("POWER SLIDE", bonus, 0.42)

	_set_surf_vel(_slide_dir * speed)
	_cam_pitch_kick -= 0.045
	_was_slamming = false
	_is_slamming = false
	_slam_time = 0.0
	_peak_fall_speed = 0.0


func _process_slide_physics(delta: float, wish_dir: Vector3, input_vec: Vector2) -> void:
	var hvel := _surf_vel(velocity)
	var speed := hvel.length()
	if speed > 0.5:
		_slide_dir = hvel.normalized()

	var pressing_back := input_vec.y > 0.35
	var slow_crouch_mode := speed < 6.4

	if wish_dir.length_squared() > 0.01:
		var slide_align := _slide_dir.dot(wish_dir)
		if not slow_crouch_mode and (slide_align < -0.25 or (pressing_back and slide_align < 0.0)):
			var opp := clampf((-slide_align - 0.15) / 0.85, 0.40, 1.0)
			speed = maxf(0.0, speed - (back_brake_ground + speed * 1.4) * opp * delta)
		elif slow_crouch_mode:
			_slide_dir = _slide_dir.slerp(wish_dir, clampf(10.5 * delta, 0.0, 1.0)).normalized()
			speed = maxf(speed, 5.6)
		else:
			var perp := wish_dir - _slide_dir * slide_align
			_slide_dir = (_slide_dir + perp * slide_steer_rate * delta).normalized()

	var floor_n := get_floor_normal()
	var slope_vec := Vector3.DOWN - floor_n * Vector3.DOWN.dot(floor_n)
	var slope_sin := slope_vec.length()

	if slope_sin > 0.06:
		var slope_dir := slope_vec.normalized()
		var slope_horiz := Vector3(slope_dir.x, 0.0, slope_dir.z)
		if slope_horiz.length_squared() > 0.001:
			slope_horiz = slope_horiz.normalized()
			var align := _slide_dir.dot(slope_horiz)
			if align > 0.15:
				var slope_taper := lerpf(1.0, 0.48, smoothstep(18.0, slope_slide_soft_cap, speed))
				if speed > slope_slide_soft_cap:
					slope_taper *= lerpf(1.0, 0.12, smoothstep(slope_slide_soft_cap, max_hard_speed, speed))
				var accel := slope_slide_accel * slope_sin * align * slope_taper
				speed += accel * delta
				_slide_dir = _slide_dir.slerp(slope_horiz, clampf(2.2 * slope_sin * delta, 0.0, 1.0)).normalized()
			elif align < -0.15:
				speed = maxf(0.0, speed - (slide_uphill_friction * slope_sin * absf(align) + slide_flat_friction) * delta)
			else:
				speed = maxf(0.0, speed - slide_flat_friction * delta)
	else:
		if not (slow_crouch_mode and wish_dir.length_squared() > 0.01):
			var flat_drag := slide_flat_friction * (1.75 if wish_dir.length_squared() < 0.01 else 1.0)
			speed = maxf(0.0, speed - flat_drag * delta)

	if _is_ceiling_blocked() and wish_dir.length_squared() > 0.01:
		speed = maxf(speed, 5.6)

	_set_surf_vel(_slide_dir * speed)


func _process_air_movement(delta: float, wish_dir: Vector3, input_vec: Vector2) -> void:
	if not _is_slamming and not _slam_locked_until_release:
		var fresh_slam := Input.is_action_just_pressed("slide") and _air_time > 0.10
		var held_slam := Input.is_action_pressed("slide") and _air_time > 0.22 and velocity.y < 5.0
		if fresh_slam or held_slam:
			_is_slamming = true
			_was_slamming = true
			_slam_time = 0.0
			velocity.y = minf(velocity.y, -slam_initial_down_speed)
			_cam_pitch_kick -= 0.055
			kinetic_event.emit("GROUND SLAM", 0.0, 0.35, global_position)

	if _is_slamming:
		_slam_time += delta
		if great_stomp_active:
			var stomp_accel := gravity + 88.0 + 125.0 * _slam_time
			velocity.x = 0.0
			velocity.z = 0.0
			velocity.y = maxf(-74.0, velocity.y - stomp_accel * delta)
			return
		else:
			var down_accel := gravity + slam_accel_base + slam_accel_ramp * _slam_time
			velocity.y = maxf(-slam_max_fall_speed, velocity.y - down_accel * delta)
	else:
		velocity.y = maxf(-slam_max_fall_speed, velocity.y - gravity * delta)

	if wish_dir.length_squared() < 0.001:
		return

	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := hvel.length()

	var current_proj := hvel.dot(wish_dir)
	var add_speed := air_strafe_wish_cap - current_proj
	if add_speed > 0.0:
		var accel_speed := minf(air_accel * delta * air_strafe_wish_cap, add_speed)
		hvel += wish_dir * accel_speed

	var pressing_back := input_vec.y > 0.35

	if speed > 4.2:
		var cur_dir := hvel.normalized()
		var align := cur_dir.dot(wish_dir)
		if align < -0.22 or (pressing_back and align < 0.0):
			var opp := clampf((-align - 0.12) / 0.88, 0.40, 1.0)
			var air_brake := (back_brake_air + speed * 1.15) * opp
			hvel = hvel.move_toward(Vector3.ZERO, air_brake * delta)
		elif align > -0.45:
			var redirect_rate := lerpf(air_redirect_strength, 3.6, smoothstep(flow_threshold, overdrive_threshold, speed))
			var steered_dir := cur_dir.slerp(wish_dir, clampf(redirect_rate * delta, 0.0, 1.0)).normalized()
			hvel = steered_dir * hvel.length()
	else:
		hvel = hvel.move_toward(wish_dir * base_run_speed * 0.92, 38.0 * delta)

	velocity.x = hvel.x
	velocity.z = hvel.z


func _recharge_air_jump() -> void:
	air_jumps_left = air_jumps_max if double_jump_unlocked else 0


func _perform_air_double_jump(wish_dir: Vector3) -> void:
	air_jumps_left = maxi(0, air_jumps_left - 1)
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	_bounce_grace_timer = 0.0
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_slam_time = 0.0
	_peak_fall_speed = 0.0
	_just_launched = true
	floor_snap_length = 0.0

	var hvel := _surf_vel(velocity)
	var cur_spd := hvel.length()
	if wish_dir.length_squared() > 0.01:
		var target_spd := maxf(cur_spd, 12.2)
		var out_dir := wish_dir if cur_spd < 4.0 else hvel.normalized().slerp(wish_dir, 0.76).normalized()
		hvel = out_dir * target_spd
	var new_y := maxf(velocity.y * 0.25 + double_jump_velocity, double_jump_velocity)
	_set_surf_and_up(hvel, new_y)
	_recent_horiz_vel = hvel
	_recent_horiz_timer = 0.20
	_cam_pitch_kick += 0.042
	_spawn_parkour_particles(global_position + Vector3(0.0, 0.14, 0.0), Vector3.UP, 0.55)
	weapon_sfx_requested.emit("weapon_switch", -1.5, 1.45, 0.12)
	_trigger_kinetic_feedback("AIR JUMP", 0.0, 0.38)


func _perform_jump_or_bounce(wish_dir: Vector3) -> void:
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0

	var was_slide_hop := _is_sliding
	var pre_surf := _surf_vel(_pre_land_horiz_vel)
	var is_kinetic_bounce := (_bounce_grace_timer > 0.0) and (not _was_on_floor or pre_surf.length() > 6.5)
	_bounce_grace_timer = 0.0

	if _is_sliding and not _is_ceiling_blocked():
		_is_sliding = false

	var hvel := _surf_vel(velocity)
	if is_kinetic_bounce and pre_surf.length() > hvel.length():
		hvel = pre_surf

	var speed := hvel.length()
	var dir := wish_dir if wish_dir.length_squared() > 0.01 else (hvel.normalized() if speed > 0.5 else _look_surf_fwd())
	dir = _surf_vel(dir)
	if dir.length_squared() > 0.001:
		dir = dir.normalized()

	var jump_y := jump_velocity
	var speed_bonus := 0.0

	if is_kinetic_bounce and (speed >= 7.5 or _peak_fall_speed >= 6.5):
		bounce_chain += 1
		max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
		course_max_chain = maxi(course_max_chain, bounce_chain)
		_chain_reset_timer = 0.0

		var bounce_dir := hvel.normalized().slerp(dir, 0.55).normalized() if speed > 1.0 else dir

		if _peak_fall_speed > 6.5:
			if _was_slamming:
				var excess_fall := maxf(0.0, _peak_fall_speed - slam_min_speed_gain_fall)
				var high_t := smoothstep(slam_high_drop_threshold, slam_max_fall_speed, _peak_fall_speed)
				var eff_cap := lerpf(slam_speed_soft_cap, slam_high_drop_cap, high_t)
				var eff_conv := lerpf(slam_fall_conversion, 0.24, high_t)
				var headroom := maxf(0.0, eff_cap - speed)
				speed_bonus = minf(excess_fall * eff_conv, headroom)
				jump_y = jump_velocity * (1.06 if high_t > 0.25 else (1.04 if speed_bonus > 0.15 else 1.0))
				speed += speed_bonus
				var b_lbl := "SKY SLAM BOUNCE x%d" % bounce_chain if (high_t > 0.25 and speed_bonus > 0.5) else ("SLAM BOUNCE x%d" % bounce_chain if speed_bonus > 0.15 else "SLAM HOP x%d" % bounce_chain)
				_trigger_kinetic_feedback(b_lbl, speed_bonus, clampf(0.42 + excess_fall * 0.022, 0.42, 0.94))
			else:
				var high_drop := smoothstep(22.0, 48.0, _peak_fall_speed)
				var drop_cap := lerpf(26.0, 34.0, high_drop)
				var drop_conv := lerpf(bounce_fall_conversion, 0.19, high_drop)
				var headroom := maxf(0.0, drop_cap - speed)
				speed_bonus = minf(maxf(0.0, _peak_fall_speed - 6.5) * drop_conv, headroom)
				jump_y = jump_velocity * 1.05
				speed += speed_bonus
				_trigger_kinetic_feedback("KINETIC BOUNCE x%d" % bounce_chain, speed_bonus, clampf(0.48 + _peak_fall_speed * 0.025, 0.48, 0.92))
		else:
			if speed < bounce_flat_soft_cap:
				speed_bonus = minf(bounce_flat_bonus, bounce_flat_soft_cap - speed)
			speed += speed_bonus
			_trigger_kinetic_feedback("MOMENTUM HOP x%d" % bounce_chain, speed_bonus, 0.36)

		hvel = bounce_dir * speed
	elif was_slide_hop:
		bounce_chain += 1
		max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
		course_max_chain = maxi(course_max_chain, bounce_chain)
		_chain_reset_timer = 0.0
		speed_bonus = 0.30 if speed < bounce_flat_soft_cap else 0.0
		hvel = (hvel.normalized() if speed > 0.5 else dir) * (speed + speed_bonus)
		jump_y = jump_velocity * 1.04
		_trigger_kinetic_feedback("SLIDE HOP x%d" % bounce_chain, speed_bonus, 0.45)

	_set_surf_and_up(hvel, jump_y)
	_cam_pitch_kick += 0.032
	_slam_locked_until_release = Input.is_action_pressed("slide")
	_was_slamming = false
	_is_slamming = false
	_slam_time = 0.0
	_peak_fall_speed = 0.0
	_air_time = 0.0
	_accel_ramp = 1.0


func _is_no_wallrun(body: Object) -> bool:
	return body is Node and (body as Node).is_in_group(&"no_wallrun")


func _detect_wall_candidate() -> Dictionary:
	var result := {"found": false, "normal": Vector3.ZERO, "side": 0}
	var best_dist := 999.0
	var origin_top := global_position + Vector3(0.0, 1.05, 0.0)
	var origin_mid := global_position + Vector3(0.0, 0.62, 0.0)
	var space := get_world_3d().direct_space_state

	if _is_wallrunning and _wall_normal.length_squared() > 0.1:
		var stick_dir := -_wall_normal.normalized()
		var probes_keep: Array[Vector3] = [
			origin_top,
			origin_mid,
			origin_top + _wall_run_dir * 0.45,
			origin_top - _wall_run_dir * 0.35,
		]
		for p0 in probes_keep:
			var qk := PhysicsRayQueryParameters3D.create(p0, p0 + stick_dir * 1.48, 1)
			qk.collide_with_areas = false
			qk.collide_with_bodies = true
			var hk := space.intersect_ray(qk)
			if not hk.is_empty():
				var hn: Vector3 = hk["normal"]
				if absf(hn.y) < 0.30 and hn.dot(_wall_normal) > 0.35:
					var side_k := -1 if hn.dot(global_basis.x) > 0.0 else 1
					return {"found": true, "normal": Vector3(hn.x, 0.0, hn.z).normalized(), "side": side_k}

	var ray_checks := [
		[ray_wall_left, -1],
		[ray_wall_left_fwd, -1],
		[ray_wall_right, 1],
		[ray_wall_right_fwd, 1],
	]
	for rc in ray_checks:
		var ray := rc[0] as RayCast3D
		if ray != null and ray.is_colliding() and not _is_no_wallrun(ray.get_collider()):
			var hn := ray.get_collision_normal()
			if absf(hn.y) < 0.30:
				var d := ray.global_position.distance_to(ray.get_collision_point())
				if d < best_dist:
					best_dist = d
					result = {"found": true, "normal": Vector3(hn.x, 0.0, hn.z).normalized(), "side": int(rc[1])}

	if result["found"]:
		return result

	var right_v := global_basis.x
	var fwd_v := -global_basis.z
	var reach := 1.52 if velocity.y < -4.0 else 1.35
	var fan_dirs: Array = [
		[right_v * -1.0, -1],
		[(right_v * -0.82 + fwd_v * 0.57).normalized(), -1],
		[(right_v * -0.82 - fwd_v * 0.57).normalized(), -1],
		[right_v, 1],
		[(right_v * 0.82 + fwd_v * 0.57).normalized(), 1],
		[(right_v * 0.82 - fwd_v * 0.57).normalized(), 1],
	]
	var fan_origins: Array[Vector3] = [origin_top, origin_mid]
	for fd in fan_dirs:
		var p_dir: Vector3 = fd[0]
		var side_i: int = int(fd[1])
		for orig: Vector3 in fan_origins:
			var q := PhysicsRayQueryParameters3D.create(orig, orig + p_dir * reach, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and not _is_no_wallrun(hit["collider"]):
				var hn: Vector3 = hit["normal"]
				if absf(hn.y) < 0.30:
					var d: float = orig.distance_to(hit["position"] as Vector3)
					if d < best_dist:
						best_dist = d
						result = {"found": true, "normal": Vector3(hn.x, 0.0, hn.z).normalized(), "side": side_i}

	return result


func _try_start_wallrun(wish_dir: Vector3) -> bool:
	if ricochet_timer > 0.0 or _ricochet_wall_suppress_timer > 0.0:
		return false
	if wall_stamina_depleted or wall_stamina < 0.06:
		return false
	var cand := _detect_wall_candidate()
	if not cand["found"]:
		return false

	var wn: Vector3 = cand["normal"]
	var side: int = cand["side"]

	if _wall_regrab_timer > 0.0 and wn.dot(_last_wall_normal) > 0.78:
		return false

	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	if hvel.length() < wallrun_min_speed:
		return false

	var wall_tangent := wn.cross(Vector3.UP).normalized()
	var look_fwd := -global_basis.z
	look_fwd.y = 0.0
	if look_fwd.length_squared() > 0.001:
		look_fwd = look_fwd.normalized()
	if wall_tangent.dot(look_fwd) < 0.0:
		wall_tangent = -wall_tangent

	var h_dir := hvel.normalized()
	var moving_into_wall := h_dir.dot(wn) < -0.10 or (wish_dir.length_squared() > 0.01 and wish_dir.dot(wn) < -0.10)
	if not moving_into_wall and h_dir.dot(wall_tangent) < -0.10 and wish_dir.dot(wall_tangent) < -0.10:
		return false

	_begin_wallrun(wn, side, wall_tangent, hvel)
	return true


func _begin_wallrun(wn: Vector3, side: int, wall_tangent: Vector3, hvel: Vector3) -> void:
	_is_wallrunning = true
	_is_sliding = false
	_was_slamming = false
	_is_slamming = false
	_slam_time = 0.0
	_wall_normal = wn
	_wall_side_int = side
	last_wall_side = float(side)
	_wall_run_dir = wall_tangent
	_wall_timer = 0.0
	_wall_lose_grace = 0.0
	_wall_cap_notified = false
	_chain_reset_timer = 0.0

	var entry_speed := hvel.length()
	var bonus := 0.0
	if entry_speed < wallrun_entry_soft_cap:
		bonus = min(wallrun_entry_boost, wallrun_entry_soft_cap - entry_speed)
	entry_speed += bonus

	var pull_in := -_wall_normal * 3.8
	velocity.x = _wall_run_dir.x * entry_speed + pull_in.x
	velocity.z = _wall_run_dir.z * entry_speed + pull_in.z
	velocity.y = clamp(velocity.y * 0.35 + 2.6, 1.6, 5.4)

	_trigger_kinetic_feedback("WALL RUN", bonus, 0.32)


func _catch_wall_from_collision(pre_vel: Vector3, wish_dir: Vector3) -> bool:
	if _is_wallrunning or is_on_floor() or grapple_mode != GrappleMode.NONE or _active_rail != null:
		return false
	if ricochet_timer > 0.0 or _ricochet_wall_suppress_timer > 0.0 or _just_launched:
		return false
	if wall_stamina_depleted or wall_stamina < 0.06:
		return false
	var pre_h := Vector3(pre_vel.x, 0.0, pre_vel.z)
	if pre_h.length() < wallrun_min_speed:
		return false
	var look_fwd := _look_surf_fwd()
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var wn := col.get_normal()
		if absf(wn.y) >= 0.30 or _is_no_wallrun(col.get_collider()):
			continue
		wn = Vector3(wn.x, 0.0, wn.z).normalized()
		if _wall_regrab_timer > 0.0 and wn.dot(_last_wall_normal) > 0.78:
			continue
		var tangent := wn.cross(Vector3.UP).normalized()
		var pre_dir := pre_h.normalized()
		var ref_dir := pre_dir if absf(tangent.dot(pre_dir)) > 0.22 else look_fwd
		if tangent.dot(ref_dir) < 0.0:
			tangent = -tangent
		var side_i := -1 if wn.dot(global_basis.x) > 0.0 else 1
		_begin_wallrun(wn, side_i, tangent, pre_h)
		return true
	return false


func _process_wallrun(delta: float, _wish_dir: Vector3) -> void:
	_wall_timer += delta

	var cand := _detect_wall_candidate()
	if not cand["found"]:
		_wall_lose_grace += delta
		if _wall_lose_grace > 0.085:
			_end_wallrun()
			return
	else:
		_wall_lose_grace = 0.0
		_wall_normal = _wall_normal.slerp(cand["normal"], clamp(14.0 * delta, 0.0, 1.0)).normalized()
		_wall_side_int = int(cand["side"])
		var wall_tangent := _wall_normal.cross(Vector3.UP).normalized()
		if wall_tangent.dot(_wall_run_dir) < 0.0:
			wall_tangent = -wall_tangent
		_wall_run_dir = wall_tangent

	var along_speed := Vector3(velocity.x, 0.0, velocity.z).dot(_wall_run_dir)
	wall_stamina = maxf(0.0, wall_stamina - delta / maxf(wallrun_max_duration, 0.5))

	if wall_stamina <= 0.0:
		wall_stamina_depleted = true
		kinetic_event.emit("WALL GRIP DEPLETED", 0.0, 0.35, global_position)
		_end_wallrun()
		return

	if along_speed < 3.6 or Input.is_action_pressed("slide"):
		_end_wallrun()
		return

	if _wall_timer <= wallrun_cap_delay:
		wall_cap_drag = 0.0
		wall_sweetspot_ratio = 1.0 - (_wall_timer / wallrun_cap_delay)
		if along_speed < wallrun_sweet_soft_cap:
			along_speed = minf(wallrun_sweet_soft_cap, along_speed + wallrun_sweet_accel * delta)
	else:
		wall_sweetspot_ratio = 0.0
		var over_time := _wall_timer - wallrun_cap_delay
		wall_cap_drag = clamp(over_time / wallrun_cap_ramp, 0.0, 1.0)

		if along_speed > wallrun_speed_cap:
			along_speed = move_toward(along_speed, wallrun_speed_cap, wallrun_cap_decel * (0.35 + 0.65 * wall_cap_drag) * delta)
			if not _wall_cap_notified and wall_cap_drag > 0.15:
				_wall_cap_notified = true
				kinetic_event.emit("WALL SPEED CAP", 0.0, 0.25, global_position)

	var wall_stick := -_wall_normal * 4.2
	velocity.x = _wall_run_dir.x * along_speed + wall_stick.x
	velocity.z = _wall_run_dir.z * along_speed + wall_stick.z

	var grav_t := clampf(1.0 - wall_stamina, 0.0, 1.0)
	var cur_wall_grav := lerpf(wallrun_gravity_start, wallrun_gravity_end, grav_t * grav_t)
	velocity.y -= cur_wall_grav * delta

	_wall_step_timer += delta
	var step_interval := clampf(2.6 / maxf(along_speed, 8.0), 0.13, 0.25)
	if _wall_step_timer >= step_interval:
		_wall_step_timer = 0.0
		footstep_triggered.emit(clampf(along_speed / 16.0, 0.55, 1.0), true)


func _perform_wall_kick(wish_dir: Vector3) -> void:
	_jump_buffer_timer = 0.0
	var kick_normal := _wall_normal
	var run_dir := _wall_run_dir
	var sweet_spot_kick := (_wall_timer <= wallrun_cap_delay + 0.12)

	var cur_speed := Vector3(velocity.x, 0.0, velocity.z).length()
	var bonus := wall_kick_forward_bonus if sweet_spot_kick else (wall_kick_forward_bonus * 0.45)
	if cur_speed >= wall_kick_soft_cap:
		bonus *= 0.25

	var look_fwd := -global_basis.z
	look_fwd.y = 0.0
	if look_fwd.length_squared() > 0.001:
		look_fwd = look_fwd.normalized()

	var launch_fwd := run_dir.slerp(look_fwd, 0.42).normalized()
	if wish_dir.length_squared() > 0.01 and wish_dir.dot(kick_normal) > 0.0:
		launch_fwd = launch_fwd.slerp(wish_dir, 0.25).normalized()

	var target_horiz_speed := maxf(cur_speed + bonus, 12.2)
	var kick_vel := launch_fwd * target_horiz_speed + kick_normal * wall_kick_out
	var final_h_speed := minf(maxf(cur_speed + bonus, 12.5), _effective_speed_cap())
	var final_dir := Vector3(kick_vel.x, 0.0, kick_vel.z).normalized()

	velocity.x = final_dir.x * final_h_speed
	velocity.z = final_dir.z * final_h_speed
	velocity.y = wall_kick_up

	bounce_chain += 1
	max_bounce_chain = max(max_bounce_chain, bounce_chain)
	course_max_chain = max(course_max_chain, bounce_chain)
	_chain_reset_timer = 0.0

	var label := "WALL KICK x%d" % bounce_chain if sweet_spot_kick else "LATE WALL KICK"
	_trigger_kinetic_feedback(label, bonus, 0.72 if sweet_spot_kick else 0.45)
	_end_wallrun()


func _end_wallrun() -> void:
	if _is_wallrunning:
		_last_wall_normal = _wall_normal
		_wall_regrab_timer = wall_regrab_cooldown
		_wall_recharge_wait = wallrun_recharge_delay
	_is_wallrunning = false
	_wall_side_int = 0
	_wall_timer = 0.0
	_wall_lose_grace = 0.0
	wall_cap_drag = 0.0
	wall_sweetspot_ratio = 0.0


func _try_start_vault(wish_dir: Vector3) -> void:
	if _is_wallrunning or velocity.y < -22.0:
		return
	var look_fwd := -global_basis.z
	look_fwd.y = 0.0
	if look_fwd.length_squared() < 0.001:
		return
	look_fwd = look_fwd.normalized()
	var moving_into := (wish_dir.length_squared() > 0.01 and wish_dir.dot(look_fwd) >= 0.15)
	var falling_save := (velocity.y < -4.0 and (Input.is_action_pressed("jump") or wish_dir.length_squared() > 0.01))
	if not moving_into and not falling_save:
		return

	if ray_mantle_low.is_colliding() and not ray_mantle_high.is_colliding():
		ray_mantle_down.force_raycast_update()
		if ray_mantle_down.is_colliding():
			var top_pt := ray_mantle_down.get_collision_point()
			var top_n := ray_mantle_down.get_collision_normal()
			var lift := top_pt.y - global_position.y
			if top_n.y > 0.72 and lift > 0.25 and lift < 2.15:
				_begin_vault_to(top_pt, look_fwd)
				return

	var space := get_world_3d().direct_space_state
	var probe_dir := wish_dir if wish_dir.length_squared() > 0.01 else look_fwd
	var chest := global_position + Vector3(0.0, 1.05, 0.0)
	var q_front := PhysicsRayQueryParameters3D.create(chest, chest + probe_dir * 1.25, 1)
	q_front.collide_with_areas = false
	q_front.collide_with_bodies = true
	var front_hit := space.intersect_ray(q_front)
	if front_hit.is_empty():
		return
	var fn: Vector3 = front_hit["normal"]
	if absf(fn.y) > 0.38:
		return
	var top_probe_xz := (front_hit["position"] as Vector3) + probe_dir * 0.42
	var top_start := Vector3(top_probe_xz.x, global_position.y + 2.45, top_probe_xz.z)
	var top_end := Vector3(top_probe_xz.x, global_position.y + 0.20, top_probe_xz.z)
	var q_top := PhysicsRayQueryParameters3D.create(top_start, top_end, 1)
	q_top.collide_with_areas = false
	q_top.collide_with_bodies = true
	var top_hit := space.intersect_ray(q_top)
	if top_hit.is_empty():
		return
	var top_p: Vector3 = top_hit["position"]
	var top_norm: Vector3 = top_hit["normal"]
	var lift_h := top_p.y - global_position.y
	if top_norm.y > 0.72 and lift_h > 0.25 and lift_h < 2.25:
		var q_head := PhysicsRayQueryParameters3D.create(top_p + Vector3(0.0, 0.25, 0.0), top_p + Vector3(0.0, 1.85, 0.0), 1)
		q_head.collide_with_areas = false
		q_head.collide_with_bodies = true
		if space.intersect_ray(q_head).is_empty():
			_begin_vault_to(top_p, probe_dir)


func _begin_vault_to(top_pt: Vector3, fwd_dir: Vector3) -> void:
	_is_vaulting = true
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_slam_time = 0.0
	_recharge_air_jump()
	_vault_timer = 0.0
	_vault_start = global_position
	_vault_target = Vector3(top_pt.x, top_pt.y + 0.14, top_pt.z)
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var carry_speed := maxf(hvel.length() * 0.94, 9.2)
	_vault_carry_vel = fwd_dir.normalized() * carry_speed
	_trigger_kinetic_feedback("LEDGE SAVE", 0.0, 0.34)


func _try_falling_rail_magnet() -> void:
	if _active_rail != null or _rail_cooldown > 0.0 or velocity.y > -5.5:
		return
	var p_mid := global_position + Vector3(0.0, 0.9, 0.0)
	var best_rail: GrindRail = null
	var best_d := 2.45
	for n in get_tree().get_nodes_in_group(&"grind_rails"):
		var r := n as GrindRail
		if r == null or r.get_rail_length() < 0.5:
			continue
		var off := r.get_closest_offset_world(p_mid)
		var rp := r.sample_world_pos(off)
		var d := p_mid.distance_to(rp)
		if d < best_d:
			best_d = d
			best_rail = r
	if best_rail != null:
		try_attach_rail(best_rail)


func _process_vault(delta: float) -> void:
	var vault_duration := 0.15
	_vault_timer += delta
	var t := clampf(_vault_timer / vault_duration, 0.0, 1.0)
	var ease_t := 1.0 - pow(1.0 - t, 3.0)
	var pos := _vault_start.lerp(_vault_target, ease_t)
	pos.y += sin(t * PI) * 0.18
	global_position = pos
	velocity = _vault_carry_vel

	if t >= 1.0:
		_is_vaulting = false
		velocity = _vault_carry_vel + Vector3(0.0, 1.2, 0.0)


func set_intro_rail_speed(spd: float) -> void:
	if _active_rail != null:
		_rail_speed = maxf(spd, 2.0)


func attach_to_rail_near_current(rail: GrindRail, speed_val: float) -> void:
	if rail == null or rail.curve == null:
		return
	var local_p := rail.to_local(global_position)
	var off := rail.curve.get_closest_offset(local_p)
	_active_rail = rail
	_rail_offset = clampf(off, 0.0, maxf(rail.get_rail_length() - 2.0, 0.5))
	_rail_dir = 1.0
	_rail_speed = maxf(speed_val, 8.0)
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	_end_wallrun()
	_release_grapple()


func start_intro_rail_glide(rail: GrindRail, glide_speed: float = 19.0, start_offset: float = 2.0) -> void:
	if rail == null or rail.get_rail_length() < 0.5:
		return
	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	_is_vaulting = false
	_active_rail = rail
	_rail_dir = 1.0
	_rail_offset = clampf(start_offset, 0.1, maxf(0.2, rail.get_rail_length() - 2.0))
	_rail_speed = glide_speed
	_rail_bank_roll = 0.0
	var p := rail.sample_world_pos(_rail_offset)
	var t := rail.sample_world_tangent(_rail_offset)
	global_position = p + Vector3(0.0, 0.22, 0.0)
	velocity = t * _rail_speed
	var flat_t := Vector3(t.x, 0.0, t.z)
	if flat_t.length_squared() > 0.001:
		rotation.y = atan2(-flat_t.x, -flat_t.z)
	_pitch = deg_to_rad(-4.0)


func _get_rail_curvature() -> float:
	var total_len := _active_rail.get_rail_length()
	var o_back := clampf(_rail_offset - _rail_dir * 2.0, 0.0, total_len)
	var o_ahead := clampf(_rail_offset + _rail_dir * 3.0, 0.0, total_len)
	var span := absf(o_ahead - o_back)
	if span < 0.5:
		return 0.0
	var a := _active_rail.sample_world_tangent(o_back) * _rail_dir
	var b := _active_rail.sample_world_tangent(o_ahead) * _rail_dir
	a.y = 0.0
	b.y = 0.0
	return atan2(a.cross(b).y, a.dot(b)) / span


func _process_rail_lean(delta: float) -> void:
	var curvature := _get_rail_curvature()
	rail_turn_hint = signf(curvature) * smoothstep(0.004, 0.024, absf(curvature))

	var lean_input := 0.0
	if not intro_locked and not tutorial_completed_lock:
		lean_input = -_get_input_vector().x
	rail_lean = move_toward(rail_lean, lean_input, 7.0 * delta)

	var drive := rail_lean * rail_turn_hint
	if drive > 0.01:
		var taper := 1.0 - smoothstep(rail_lean_soft_cap - 8.0, rail_lean_soft_cap, _rail_speed)
		var gain := minf(drive * rail_lean_accel * taper * delta, rail_lean_max_gain - _rail_lean_net)
		gain = minf(gain, _effective_speed_cap() - _rail_speed)
		if gain > 0.0:
			_rail_speed += gain
			_rail_lean_net += gain
	elif drive < -0.01:
		var loss := minf(-drive * rail_lean_penalty * delta, rail_lean_max_loss + _rail_lean_net)
		loss = minf(loss, _rail_speed - rail_min_speed)
		if loss > 0.0:
			_rail_speed -= loss
			_rail_lean_net -= loss


func try_attach_rail(rail: GrindRail) -> void:
	if _active_rail != null or _rail_cooldown > 0.0 or rail == null:
		return
	if rail.get_rail_length() < 0.5:
		return

	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	_slam_time = 0.0
	_is_vaulting = false

	_active_rail = rail
	rail_lean = 0.0
	rail_turn_hint = 0.0
	var now_ms := Time.get_ticks_msec()
	if rail != _rail_lean_rail or now_ms - _rail_lean_detach_ms > 4000:
		_rail_lean_net = 0.0
	_rail_lean_rail = rail
	_recharge_air_jump()
	_rail_offset = rail.get_closest_offset_world(global_position + collider.position)

	var tangent := rail.sample_world_tangent(_rail_offset)
	var ref_dir := velocity if velocity.length() > 1.5 else _look_surf_fwd()
	_rail_dir = 1.0 if tangent.dot(ref_dir) >= 0.0 else -1.0

	var incoming_3d := maxf(velocity.length(), _recent_horiz_vel.length())
	var entry_gain := minf(rail_entry_boost, maxf(0.0, rail_entry_soft_cap - incoming_3d))
	_rail_speed = clampf(maxf(incoming_3d + entry_gain, rail_min_speed), rail_min_speed, _effective_speed_cap())
	_rail_bank_roll = 0.0
	bounce_chain += 1
	max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
	course_max_chain = maxi(course_max_chain, bounce_chain)
	_chain_reset_timer = 0.0

	_trigger_kinetic_feedback("RAIL GRIND x%d" % bounce_chain, entry_gain, 0.48)


func _process_rail_grind(delta: float) -> void:
	if _active_rail == null:
		return

	var total_len := _active_rail.get_rail_length()
	var t_now := _active_rail.sample_world_tangent(_rail_offset) * _rail_dir

	if t_now.y < -0.06:
		_rail_speed = minf(_effective_speed_cap(), _rail_speed + absf(t_now.y) * rail_down_accel * delta)
	elif t_now.y < 0.14 and _rail_speed < rail_flat_soft_cap:
		_rail_speed = minf(rail_flat_soft_cap, _rail_speed + rail_flat_accel * delta)
	_process_rail_lean(delta)

	if not intro_locked and not tutorial_completed_lock:
		if _jump_buffer_timer > 0.0:
			_jump_buffer_timer = 0.0
			var j_bonus := rail_jump_bonus if _rail_speed < 28.0 else (rail_jump_bonus * 0.35)
			var launch_spd := minf(_rail_speed + j_bonus, _effective_speed_cap())
			velocity = t_now * launch_spd
			velocity.y = maxf(velocity.y + jump_velocity * 0.82, jump_velocity * 0.95)
			_detach_rail()
			_trigger_kinetic_feedback("RAIL JUMP", j_bonus, 0.55)
			return

		if Input.is_action_just_pressed("slide"):
			velocity = t_now * _rail_speed
			_detach_rail()
			return

	_rail_offset += _rail_dir * _rail_speed * delta
	if _rail_offset <= 0.0 or _rail_offset >= total_len:
		var end_offset := clampf(_rail_offset, 0.0, total_len)
		var end_t := _active_rail.sample_world_tangent(end_offset) * _rail_dir
		global_position = _active_rail.sample_world_pos(end_offset) + Vector3(0.0, 0.22, 0.0)
		velocity = end_t * _rail_speed
		if end_t.y > -0.25:
			velocity.y = maxf(velocity.y, 2.2)
		_detach_rail()
		return

	var t_next := _active_rail.sample_world_tangent(_rail_offset) * _rail_dir
	var turn_cross_y := t_now.cross(t_next).y
	var target_bank := clampf(turn_cross_y * 16.0, -deg_to_rad(18.0), deg_to_rad(18.0))
	_rail_bank_roll = lerpf(_rail_bank_roll, target_bank, clampf(10.0 * delta, 0.0, 1.0))

	var rail_pos := _active_rail.sample_world_pos(_rail_offset)
	var target_pos := rail_pos + Vector3(0.0, 0.22, 0.0)
	global_position = global_position.lerp(target_pos, clampf(26.0 * delta, 0.0, 1.0))
	velocity = t_next * _rail_speed
	_recent_horiz_vel = Vector3(velocity.x, 0.0, velocity.z)
	_recent_horiz_timer = 0.16


func _detach_rail() -> void:
	_active_rail = null
	_rail_cooldown = rail_regrab_cooldown
	_rail_bank_roll = 0.0
	_rail_lean_detach_ms = Time.get_ticks_msec()
	rail_lean = 0.0
	rail_turn_hint = 0.0


func _find_aim_assist_anchor(range_override: float = -1.0) -> Node3D:
	var anchors := get_tree().get_nodes_in_group(&"grapple_anchors")
	if anchors.is_empty():
		return null

	var origin := camera.global_position
	var cam_fwd := (-camera.global_basis.z).normalized()
	var space := get_world_3d().direct_space_state

	var best_anchor: Node3D = null
	var best_score: float = INF

	var falling_assist := (not is_on_floor() and velocity.y < -9.0)
	for node in anchors:
		var anchor := node as Node3D
		if anchor == null or not anchor.is_inside_tree() or not anchor.has_method(&"get_anchor_point"):
			continue

		var pt: Vector3 = anchor.call(&"get_anchor_point")
		var to_pt := pt - origin
		var dist := to_pt.length()
		var max_r: float = float(anchor.get(&"assist_max_range")) + (grapple_falling_range_bonus if falling_assist else 0.0)
		if range_override > 0.0:
			max_r = range_override
		if dist < 2.2 or dist > max_r:
			continue

		var dir := to_pt / dist
		var cone_deg: float = float(anchor.get(&"assist_cone_deg")) + (12.0 if falling_assist else 0.0)
		var cos_limit := cos(deg_to_rad(cone_deg))
		var dot_val := cam_fwd.dot(dir)
		if dot_val < cos_limit:
			continue

		var query := PhysicsRayQueryParameters3D.create(origin, pt, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var los := space.intersect_ray(query)
		if not los.is_empty():
			var hit_col: Object = los["collider"]
			var hit_pos: Vector3 = los["position"]
			if hit_col != anchor and hit_pos.distance_to(pt) > 1.85:
				continue

		var score := dist * (0.65 if anchor is WeaponProjectile else 1.0)
		if score < best_score:
			best_score = score
			best_anchor = anchor

	return best_anchor


func _update_grapple_targeting_and_input() -> void:
	var raw_anchor := _find_aim_assist_anchor()
	var assist_anchor: Node3D = raw_anchor if grapple_unlocked else null

	if _locked_anchor != assist_anchor:
		if _locked_anchor != null and is_instance_valid(_locked_anchor) and _locked_anchor.has_method(&"set_targeted"):
			_locked_anchor.call(&"set_targeted", false)
		_locked_anchor = assist_anchor
		if _locked_anchor != null and _locked_anchor.has_method(&"set_targeted"):
			_locked_anchor.call(&"set_targeted", true)

	var has_target := false
	var resolved_pos := Vector3.ZERO

	if assist_anchor != null:
		has_target = true
		resolved_pos = assist_anchor.call(&"get_anchor_point")
		grapple_using_assist = true
		grapple_target_pos = resolved_pos
		grapple_target_in_range = true
		grapple_target_dist = camera.global_position.distance_to(resolved_pos)
	else:
		grapple_using_assist = false
		grapple_target_in_range = false
		grapple_target_dist = 0.0

	var perk_anchor := raw_anchor
	if perk_anchor == null and Input.is_action_just_pressed("activate_perk"):
		perk_anchor = _find_aim_assist_anchor(pull_grapple_max_range)
	var perk_has_anchor := perk_anchor != null
	var perk_anchor_pos: Vector3 = perk_anchor.call(&"get_anchor_point") if perk_has_anchor else Vector3.ZERO

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if grapple_mode != GrappleMode.NONE:
			_release_grapple()
		return

	if grapple_mode == GrappleMode.TETHER and (not grapple_unlocked or not Input.is_action_pressed("grapple_tether")):
		_release_grapple(false, true)
	elif grapple_mode == GrappleMode.PULL and not Input.is_action_pressed("activate_perk") and _grapple_time >= _pull_grapple_min_hold:
		_release_grapple(false, true)

	if _mouse_capture_cooldown <= 0.0 and not reload_active and not tutorial_slowmo_active:
		if Input.is_action_just_pressed("activate_perk") and not noclip_mode:
			if dash_slowmo_active:
				_cancel_side_dash_slowmo()
			elif not perks.is_empty():
				_try_use_active_perk(perk_has_anchor, perk_anchor_pos)

		if not perks.is_empty():
			var idx := clampi(active_perk_index, 0, perks.size() - 1)
			var p_type: int = int(perks[idx]["type"])
			var is_drawn := bool(perks[idx]["gun_drawn"])
			var has_ammo := int(perks[idx]["ammo"]) > 0
			var wants_fire := Input.is_action_pressed("use_perk") if (is_drawn and is_gun_auto(p_type) and has_ammo) else Input.is_action_just_pressed("use_perk")
			if wants_fire:
				if dash_slowmo_active:
					_cancel_side_dash_slowmo()
				elif _weapon_fire_cd <= 0.0:
					_try_fire_active_weapon()

	if _mouse_capture_cooldown <= 0.0 and Input.is_action_just_pressed("grapple_tether"):
		if not grapple_unlocked:
			kinetic_event.emit("NO GRAPPLE IN THIS LEVEL" if GameSettings.owns_upgrade(GameSettings.UPGRADE_GRAPPLE) else "GRAPPLE LOCKED", 0.0, 0.25, global_position)
		elif grapple_stamina_depleted or grapple_stamina < 0.06:
			pass
		elif dash_slowmo_active:
			_cancel_side_dash_slowmo()
		elif has_target:
			_start_grapple(resolved_pos, assist_anchor)
		else:
			var far_anchor := _find_aim_assist_anchor(90.0)
			if far_anchor != null:
				var far_dist := camera.global_position.distance_to(far_anchor.call(&"get_anchor_point"))
				kinetic_event.emit("ANCHOR OUT OF RANGE  %dm" % int(round(far_dist)), 0.0, 0.25, global_position)


func _start_grapple(hit_pos: Vector3, anchor_node: Node3D = null) -> void:
	var was_on_rail := _active_rail != null
	if was_on_rail:
		_detach_rail()
	_end_wallrun()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	_slam_time = 0.0

	grapple_mode = GrappleMode.TETHER
	grapple_point = hit_pos
	_tether_track_node = anchor_node if (anchor_node is WeaponProjectile) else null
	_grapple_time = 0.0
	var center_pos := global_position + Vector3(0.0, 1.0, 0.0)
	var dist := center_pos.distance_to(hit_pos)
	_grapple_rope_len = maxf(dist, 3.5)
	floor_snap_length = 0.0

	var entry_spd := maxf(velocity.length(), _recent_horiz_vel.length())
	_grapple_entry_speed = clampf(maxf(entry_spd, grapple_swing_target_speed), grapple_swing_target_speed, _effective_speed_cap())

	if is_on_floor() or was_on_rail:
		_set_surf_and_up(_surf_vel(velocity), maxf(_up_speed(velocity), 4.6))
	var hvel := _surf_vel(velocity)
	if hvel.length() < 10.0:
		var boost_dir := _look_surf_fwd()
		_set_surf_vel(hvel.lerp(boost_dir * 11.5, 0.45))

	var lbl := "ANCHOR TETHER" if grapple_using_assist else "TETHER LINE"
	if _tether_track_node != null:
		var wp := _tether_track_node as WeaponProjectile
		lbl = "ORB TETHER!" if (wp != null and wp.kind == WeaponProjectile.ProjKind.GRAV_ORB) else "ROCKET TETHER!"
	_trigger_kinetic_feedback(lbl, 0.0, 0.45 if _tether_track_node != null else 0.35)


func _process_grapple_movement(delta: float, wish_dir: Vector3) -> void:
	_grapple_time += delta
	if _tether_track_node != null:
		if is_instance_valid(_tether_track_node):
			grapple_point = _tether_track_node.global_position
		else:
			_tether_track_node = null
			_release_grapple(true, true)
			return

	var center_pos := global_position + Vector3(0.0, 1.0, 0.0)
	var to_anchor := grapple_point - center_pos
	var dist := to_anchor.length()

	if grapple_mode == GrappleMode.PULL:
		if dist < 2.6 or _grapple_time > 1.65 or dist > pull_grapple_max_range + 16.0:
			velocity.y = maxf(velocity.y, 8.2)
			_release_grapple(false, false)
			return
		var pull_dir := to_anchor / dist
		var target_pull := maxf(40.0, _effective_speed_cap())
		_pull_grapple_speed = move_toward(_pull_grapple_speed, target_pull, 52.0 * delta)
		velocity = pull_dir * _pull_grapple_speed + Vector3(0.0, 1.4, 0.0)
		return

	if dist < 0.05 or dist > grapple_max_range + 18.0:
		_release_grapple(false, false)
		return

	grapple_stamina = maxf(0.0, grapple_stamina - delta / maxf(grapple_max_duration, 0.25))
	grapple_time_ratio = clampf(1.0 - grapple_stamina, 0.0, 1.0)
	if grapple_stamina <= 0.0:
		grapple_stamina_depleted = true
		KineticAudio.play_world_3d("metal_clank_03", grapple_point, 0.5, 1.45, 0.06, 18.0, 120.0, KineticAudio.BUS_WORLD)
		_trigger_kinetic_feedback("TETHER DEPLETED", 0.0, 0.42)
		_release_grapple(false, true)
		return

	var dir_to_anchor := to_anchor / dist
	var radial_out := -dir_to_anchor

	var target_len := grapple_ideal_rope_len
	if dist < target_len:
		_grapple_rope_len = maxf(3.5, minf(_grapple_rope_len, dist))
	elif _grapple_rope_len > target_len:
		_grapple_rope_len = move_toward(_grapple_rope_len, target_len, grapple_reel_speed * delta)

	velocity.y -= gravity * 0.78 * delta

	if wish_dir.length_squared() > 0.01:
		var tang_wish := wish_dir - radial_out * wish_dir.dot(radial_out)
		if tang_wish.length_squared() > 0.001:
			velocity += tang_wish.normalized() * grapple_tether_steer_accel * delta

	if dist >= _grapple_rope_len:
		var pre_spd := velocity.length()
		var out_speed := velocity.dot(radial_out)
		if out_speed > 0.0:
			velocity -= radial_out * out_speed
			var post_spd := velocity.length()
			var keep_target := minf(pre_spd, maxf(_grapple_entry_speed, grapple_swing_target_speed))
			if post_spd > 0.5 and post_spd < keep_target:
				var recovered := lerpf(post_spd, keep_target, 0.86)
				velocity = (velocity / post_spd) * recovered
		var stretch := minf(dist - _grapple_rope_len, 4.5)
		velocity += dir_to_anchor * (stretch * 12.0) * delta

	var preserve_floor := maxf(grapple_swing_target_speed, _grapple_entry_speed * 0.90)
	var swing_ceiling := maxf(grapple_swing_max_speed, _grapple_entry_speed + 0.6)
	var spd := velocity.length()
	if spd > 1.0:
		if spd < preserve_floor:
			var assisted := move_toward(spd, preserve_floor, 20.0 * delta)
			velocity = (velocity / spd) * assisted
		elif spd > swing_ceiling:
			var damped := move_toward(spd, swing_ceiling, 18.0 * delta)
			velocity = (velocity / spd) * damped


func _perform_grapple_release_jump() -> void:
	_jump_buffer_timer = 0.0
	_release_grapple(true, true)


func _grapple_carry_speed(entry_speed: float) -> float:
	var hspd := _surf_vel(velocity).length()
	var min_keep := minf(entry_speed * 0.90, maxf(velocity.length() * 0.94, entry_speed * 0.84))
	if hspd < min_keep:
		hspd = lerpf(hspd, min_keep, 0.78)
	var release_cap := maxf(grapple_swing_max_speed, entry_speed + 0.6)
	if hspd > release_cap:
		hspd = lerpf(hspd, release_cap, 0.65)
	return hspd


func _release_grapple(with_jump_boost: bool = false, shape_arc: bool = false) -> void:
	var was_active := (grapple_mode != GrappleMode.NONE)
	var held_time := _grapple_time
	var stored_entry := _grapple_entry_speed
	grapple_mode = GrappleMode.NONE
	_tether_track_node = null
	_grapple_time = 0.0
	grapple_time_ratio = clampf(1.0 - grapple_stamina, 0.0, 1.0)
	if was_active:
		_grapple_recharge_wait = grapple_recharge_delay

	if not was_active or not shape_arc or held_time < 0.06:
		return

	var hvel := _surf_vel(velocity)
	var hspd := hvel.length()
	var hdir := hvel.normalized() if hspd > 0.5 else _look_surf_fwd()
	var up_spd := _up_speed(velocity)
	hvel = hdir * _grapple_carry_speed(stored_entry)

	if with_jump_boost:
		up_spd = clampf(maxf(up_spd + 3.0, 8.5), 7.2, 11.4)
		_trigger_kinetic_feedback("TETHER LAUNCH", 0.0, 0.55)
	else:
		if up_spd > 0.0:
			up_spd = clampf(up_spd, 4.2, 10.4)
		else:
			up_spd = maxf(up_spd, -7.5)
	_set_surf_and_up(hvel, up_spd)


func _check_grapple_wall_ricochet(pre_vel: Vector3) -> void:
	var count := get_slide_collision_count()
	if count <= 0:
		return
	var pre_speed := pre_vel.length()
	if pre_speed < 6.0:
		return

	for i in range(count):
		var col := get_slide_collision(i)
		var wn := col.get_normal()
		if absf(wn.dot(up_direction)) < 0.62:
			var pre_dir := pre_vel / pre_speed
			if pre_dir.dot(wn) < -0.15:
				var reflected := pre_vel.bounce(wn)
				var look_dir := -camera.global_basis.z
				if look_dir.dot(wn) < 0.25:
					look_dir = (look_dir - wn * (look_dir.dot(wn) - 0.25)).normalized()
				var out_dir := reflected.normalized().slerp(look_dir, 0.35).normalized()

				var out_speed := clampf(maxf(pre_speed + grapple_ricochet_bonus, 14.5), 14.5, _effective_speed_cap())
				var new_vel := out_dir * out_speed
				var new_up := _up_speed(new_vel)
				if new_up < 8.2:
					new_vel += up_direction * (8.2 - new_up)
				velocity = new_vel

				var center_pos := global_position + Vector3(0.0, 1.0, 0.0)
				_grapple_rope_len = maxf(center_pos.distance_to(grapple_point) + 1.5, 3.0)

				_grapple_ricochet_cd = 0.24
				bounce_chain += 1
				max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
				course_max_chain = maxi(course_max_chain, bounce_chain)
				_chain_reset_timer = 0.0
				_trigger_kinetic_feedback("GRAPPLE RICOCHET x%d" % bounce_chain, grapple_ricochet_bonus, 0.92)
				_trigger_world_impact(1.1, col.get_position())
				return


func _update_grapple_visuals() -> void:
	if _grapple_root == null:
		return
	if grapple_mode == GrappleMode.NONE:
		_grapple_root.visible = false
		return

	_grapple_root.visible = true
	_grapple_mat.albedo_color = Color(0.18, 0.94, 1.0) if grapple_mode == GrappleMode.PULL else (Color(1.0, 0.76, 0.22).lerp(Color(1.0, 0.24, 0.16), smoothstep(0.68, 1.0, grapple_time_ratio)))

	var hand_pos := camera.global_position + camera.global_basis * Vector3(0.32, -0.24, -0.45)
	var diff := grapple_point - hand_pos
	var dist := diff.length()
	if dist < 0.05:
		_grapple_root.visible = false
		return

	var dir := diff / dist
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := up_ref.cross(dir).normalized()
	var fwd := dir.cross(right).normalized()

	_grapple_beam.global_position = (hand_pos + grapple_point) * 0.5
	_grapple_beam.global_basis = Basis(right, dir, fwd)
	_grapple_beam.scale = Vector3(1.0, dist, 1.0)
	_grapple_anchor.global_position = grapple_point


func apply_speed_arrestor(min_exit_speed: float, max_exit_speed: float) -> void:
	speed_cap_override = max_hard_speed
	var hvel := _surf_vel(velocity)
	var spd := hvel.length()
	var target_spd := spd
	if spd > min_exit_speed:
		var t := clampf((spd - min_exit_speed) / 40.0, 0.0, 1.0)
		target_spd = lerpf(min_exit_speed, max_exit_speed, t)
		var damped := hvel.normalized() * target_spd
		_set_surf_vel(damped)
		_recent_horiz_vel = damped
		_recent_horiz_timer = 0.16
	if _active_rail != null and _rail_speed > max_exit_speed:
		var rt := clampf((_rail_speed - min_exit_speed) / 40.0, 0.0, 1.0)
		_rail_speed = maxf(rail_min_speed, lerpf(min_exit_speed, max_exit_speed, rt))
	velocity.y = minf(velocity.y, 4.0)
	_trigger_kinetic_feedback("SPEED ARRESTED -> %.0f M/S" % target_spd, 0.0, 0.45)


func apply_bounce_pad(launch_dir: Vector3, base_impulse: float, preserve_ratio: float, pad_pos: Vector3) -> void:
	_end_wallrun()
	_release_grapple()
	_recharge_air_jump()
	wall_stamina = minf(1.0, wall_stamina + 0.35)
	if wall_stamina >= wallrun_min_start_charge:
		wall_stamina_depleted = false
	grapple_stamina = minf(1.0, grapple_stamina + 0.35)
	if grapple_stamina >= grapple_min_start_charge:
		grapple_stamina_depleted = false
	if _active_rail != null:
		_detach_rail()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_slam_time = 0.0
	slam_factor = 0.0
	_slam_locked_until_release = Input.is_action_pressed("slide")
	slide_factor = 0.0
	_air_time = 0.20
	_peak_fall_speed = 0.0
	_just_launched = true
	floor_snap_length = 0.0
	KineticAudio.play_world_3d("pad_spring_01" if (randi() % 2 == 0) else "pad_spring_02", pad_pos, -2.5, 0.92, 0.06, 16.0, 110.0, KineticAudio.BUS_WORLD)
	KineticAudio.play_world_3d("pneumatic_boost", pad_pos, -4.5, 0.78, 0.05, 16.0, 110.0, KineticAudio.BUS_WORLD)

	var dir := launch_dir.normalized()

	var cur_hvel := Vector3(velocity.x, 0.0, velocity.z)
	var stored_hvel := _recent_horiz_vel if _recent_horiz_vel.length() > cur_hvel.length() else cur_hvel
	var incoming_speed := stored_hvel.length()

	var pad_h := Vector3(dir.x, 0.0, dir.z)
	var pad_h_len := pad_h.length()
	var pad_h_dir := pad_h.normalized() if pad_h_len > 0.01 else Vector3.ZERO
	var pad_h_impulse := base_impulse * pad_h_len

	var out_h_dir := pad_h_dir
	if incoming_speed > 1.5:
		var in_dir := stored_hvel.normalized()
		if pad_h_len > 0.01:
			var align := in_dir.dot(pad_h_dir)
			var blend := lerpf(0.35, 0.65, clampf(1.0 - preserve_ratio * 0.4, 0.0, 1.0))
			if align < -0.15:
				blend = 0.85
			out_h_dir = in_dir.slerp(pad_h_dir, blend).normalized()
		else:
			out_h_dir = in_dir
	elif pad_h_len <= 0.01:
		var look_fwd := -global_basis.z
		look_fwd.y = 0.0
		out_h_dir = look_fwd.normalized() if look_fwd.length_squared() > 0.001 else Vector3.FORWARD

	var momentum_carry := incoming_speed * (1.0 + preserve_ratio * 0.02)
	var pad_boost_floor := pad_h_impulse + incoming_speed * preserve_ratio * 0.25
	var out_h_speed := minf(maxf(momentum_carry, pad_boost_floor), _effective_speed_cap())
	var out_y := maxf(dir.y * base_impulse, base_impulse * 0.52)

	velocity = Vector3(out_h_dir.x * out_h_speed, out_y, out_h_dir.z * out_h_speed)
	_recent_horiz_vel = Vector3(velocity.x, 0.0, velocity.z)
	_recent_horiz_timer = 0.18

	bounce_chain += 1
	max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
	course_max_chain = maxi(course_max_chain, bounce_chain)
	_chain_reset_timer = 0.0

	var gain := maxf(0.0, out_h_speed - incoming_speed)
	_trigger_kinetic_feedback("KINETIC PAD x%d" % bounce_chain, gain, 0.85)
	_trigger_world_impact(1.0, pad_pos)


func notify_checkpoint(
	cp_index: int,
	cp_total: int,
	spawn_xform: Transform3D,
	is_start: bool,
	is_finish: bool,
	course_id: int = 1,
	course_title: String = "COURSE 1"
) -> void:
	total_checkpoints = cp_total
	if is_start:
		clear_perks()
		player_hp = player_max_hp
		get_tree().call_group(&"perk_pickups", &"reset_pickup", false)
		get_tree().call_group(&"kinetic_enemies", &"reset_enemy")
		get_tree().call_group(&"arena_barriers", &"reset_barrier")
		get_tree().call_group(&"arena_triggers", &"reset_trigger")
		for proj in get_tree().get_nodes_in_group(&"weapon_projectiles"):
			if is_instance_valid(proj):
				proj.queue_free()
		for eproj in get_tree().get_nodes_in_group(&"enemy_projectiles"):
			if is_instance_valid(eproj):
				eproj.queue_free()
		active_course_id = course_id
		course_best_time = GameSettings.get_best_time(course_id)
		course_best_times[course_id] = course_best_time
		course_active = true
		course_timer = 0.0
		_ghost_samples.clear()
		_ghost_sample_accum = 0.0
		_ghost_samples.append(0.0)
		_ghost_samples.append(global_position.x)
		_ghost_samples.append(global_position.y)
		_ghost_samples.append(global_position.z)
		_ghost_samples.append(rotation.y)
		current_checkpoint = 0
		if not quick_test_active and not noclip_mode:
			_normalize_start_speed(-spawn_xform.basis.z)
		peak_speed = horiz_speed
		max_bounce_chain = bounce_chain
		course_peak_speed = horiz_speed
		course_max_chain = bounce_chain
		_speed_window_a = horiz_speed
		_speed_window_b = horiz_speed
		active_respawn = spawn_xform
		current_zone = course_title
		zone_changed.emit(current_zone)
		course_started.emit()
		_shake_trauma = maxf(_shake_trauma, 0.36)
		var minfo := GameSettings.get_map_info_by_course_id(course_id)
		var loc_title := String(minfo.get("location_title", course_title))
		var loc_sector := String(minfo.get("sector_tag", ""))
		if KineticHUD.instance != null and is_instance_valid(KineticHUD.instance):
			KineticHUD.instance.show_location_banner(loc_title, loc_sector, global_position)
		KineticAudio.play_title_baaam()
		_trigger_kinetic_feedback(course_title + " START", 0.0, 0.55)
	elif is_finish:
		var tut_dirs := get_tree().get_nodes_in_group(&"tutorial_director")
		if not tut_dirs.is_empty():
			if not tutorial_completed_lock:
				finished_run_valid = course_active and active_course_id == course_id and not quick_test_active
				_append_ghost_sample()
				course_active = false
				for td in tut_dirs:
					if td != null and td.has_method(&"trigger_finish_sequence"):
						td.call(&"trigger_finish_sequence", course_timer, course_peak_speed)
						break
			return
		if course_active and active_course_id == course_id:
			course_active = false
			var was_unbeaten := (course_id >= 1 and course_id <= 3 and GameSettings.get_best_time(course_id) < 0.0)
			last_finish_unlocked_cassette = was_unbeaten
			_append_ghost_sample()
			GameSettings.submit_course_time(course_id, course_timer, _ghost_samples)
			course_best_times[course_id] = GameSettings.get_best_time(course_id)
			course_best_time = course_best_times[course_id]
			course_finished.emit(course_timer, course_peak_speed, course_max_chain)
			_trigger_kinetic_feedback("COURSE COMPLETE!", 0.0, 1.0)
	else:
		if active_course_id == course_id and cp_index > current_checkpoint:
			current_checkpoint = cp_index
			active_respawn = spawn_xform
			if course_id == 3 and (cp_index == 1 or cp_index == 3) and not perks.is_empty():
				clear_perks()
			course_checkpoint.emit(cp_index, cp_total, course_timer, horiz_speed)
			_trigger_kinetic_feedback("CHECKPOINT %d/%d" % [cp_index, cp_total], 0.0, 0.45)


func _append_ghost_sample() -> void:
	_ghost_samples.append(course_timer)
	_ghost_samples.append(global_position.x)
	_ghost_samples.append(global_position.y)
	_ghost_samples.append(global_position.z)
	_ghost_samples.append(rotation.y)


func get_run_ghost_samples() -> PackedFloat32Array:
	return PackedFloat32Array(_ghost_samples)


func respawn_at_active() -> void:
	_cancel_side_dash_slowmo()
	_cancel_reload_gesture()
	tutorial_slowmo_active = false
	get_tree().call_group(&"tutorial_director", &"cancel_active_prompt")
	_hitstop_end_ms = 0
	_clear_slowmo_dur_ms = 0
	arena_clear_banner_timer = 0.0
	Engine.time_scale = 1.0
	global_transform = active_respawn
	velocity = Vector3.ZERO
	is_dead = false
	_death_cam_t = 0.0
	_death_push_vel = Vector3.ZERO
	_cam_roll = 0.0
	_current_eye_height = stand_eye_height
	player_hp = player_max_hp
	damage_flash = 0.0
	heal_flash = 0.0
	_combat_hud_timer = 0.0
	hp_hud_alpha = 0.0
	damage_indicators.clear()
	last_hit_timer = 0.0
	_recharge_air_jump()
	_hp_regen_delay = 0.0
	_just_launched = false
	_end_wallrun()
	_wall_regrab_timer = 0.0
	_wall_recharge_wait = 0.0
	wall_stamina = 1.0
	wall_stamina_depleted = false
	_release_grapple()
	_grapple_recharge_wait = 0.0
	grapple_stamina = 1.0
	grapple_stamina_depleted = false
	grapple_time_ratio = 0.0
	if _active_rail != null:
		_detach_rail()
	_is_sliding = false
	_is_vaulting = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_dash_yaw_remaining = 0.0
	_dash_turn_speed = 0.0
	_dash_input_lock_timer = 0.0
	ricochet_timer = 0.0
	_ricochet_wall_suppress_timer = 0.0
	_echo_history.clear()
	_echo_clock = 0.0
	_echo_sample_accum = 0.0
	echo_ready = false
	for item in _fx_particles:
		var pn := item["node"] as Node3D
		if pn != null and is_instance_valid(pn):
			pn.queue_free()
	_fx_particles.clear()
	_clear_conjured_slabs()
	speed_cap_override = max_hard_speed
	if quick_test_active:
		if quick_test_perk >= 0 and quick_test_perk <= 8:
			collect_perk(quick_test_perk)
		if quick_test_start_speed > 0.1:
			var qt_fwd := -global_basis.z
			qt_fwd.y = 0.0
			if qt_fwd.length_squared() > 0.001:
				velocity = qt_fwd.normalized() * quick_test_start_speed
	_slam_time = 0.0
	_peak_fall_speed = 0.0
	_air_time = 0.0
	_accel_ramp = 0.0
	bounce_chain = 0
	_pitch = 0.0
	_recent_horiz_vel = Vector3.ZERO
	_recent_horiz_timer = 0.0
	_speed_window_a = 0.0
	_speed_window_b = 0.0
	if not course_active:
		peak_speed = 0.0
		max_bounce_chain = 0
		course_timer = 0.0
		course_peak_speed = 0.0
		course_max_chain = 0
	if course_active or current_zone.begins_with("COURSE"):
		clear_perks()
	get_tree().call_group(&"perk_pickups", &"reset_pickup", false)
	get_tree().call_group(&"kinetic_enemies", &"reset_enemy")
	get_tree().call_group(&"arena_barriers", &"reset_barrier")
	get_tree().call_group(&"arena_triggers", &"reset_trigger")
	for proj in get_tree().get_nodes_in_group(&"weapon_projectiles"):
		if is_instance_valid(proj):
			proj.queue_free()
	for eproj in get_tree().get_nodes_in_group(&"enemy_projectiles"):
		if is_instance_valid(eproj):
			eproj.queue_free()


func teleport_to_location(pos: Vector3, yaw_deg: float, zone_label: String, is_course_zone: bool = false, course_id: int = 1) -> void:
	_cancel_side_dash_slowmo()
	var xform := Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0)), pos)
	active_respawn = xform
	course_active = false
	current_checkpoint = -1
	if is_course_zone:
		active_course_id = course_id
		course_best_time = course_best_times.get(course_id, -1.0)
	current_zone = zone_label
	zone_changed.emit(current_zone)
	respawn_at_active()
	_trigger_kinetic_feedback("TP // " + zone_label, 0.0, 0.40)


func _effective_speed_cap() -> float:
	return minf(maxf(max_hard_speed, speed_cap_override), perk_max_speed)


static func get_perk_name(perk_type: int) -> String:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return "PULL GRAPPLE"
		PerkType.SIDE_DASH:
			return "SIDE DASH"
		PerkType.GREAT_STOMP:
			return "GREAT STOMP"
		PerkType.ACCELERATION:
			return "ACCELERATION"
		PerkType.REPULSION_BLAST:
			return "REPULSION BLAST"
		PerkType.VELOCITY_CONVERTER:
			return "VELOCITY CONVERTER"
		PerkType.SPATIAL_ECHO:
			return "SPATIAL ECHO"
		PerkType.KINETIC_RICOCHET:
			return "KINETIC RICOCHET"
		PerkType.CONCRETE_CONJURE:
			return "CONCRETE CONJURE"
		_:
			return "PERK"


static func get_perk_subtitle(perk_type: int) -> String:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return "[SHIFT] Zip-Pull  |  [LMB] Vortex SMG (36x4)"
		PerkType.SIDE_DASH:
			return "[SHIFT] 90° Dash  |  [LMB] Bolt Sniper (1x5)"
		PerkType.GREAT_STOMP:
			return "[SHIFT] Super Stomp  |  [LMB] Kinetic Shotgun (2x4)"
		PerkType.ACCELERATION:
			return "[SHIFT] +10 m/s  |  [LMB] Grapple Rocket (1-Shot)"
		PerkType.REPULSION_BLAST:
			return "[SHIFT] Recoil Blast  |  [LMB] Breach Double-Barrel (1x5)"
		PerkType.VELOCITY_CONVERTER:
			return "[SHIFT] Sky Launch  |  [LMB] Grav-Orb Launcher (1-Shot)"
		PerkType.SPATIAL_ECHO:
			return "[SHIFT] Rewind Pos  |  [LMB] Ricochet Needler (8x4)"
		PerkType.KINETIC_RICOCHET:
			return "[SHIFT] 118% Bounce  |  [LMB] Orbital Cannon (1x3)"
		PerkType.CONCRETE_CONJURE:
			return "[SHIFT] Mid-Air Slab  |  [LMB] Railgun Sniper (1x4)"
		_:
			return "[SHIFT] Perk  |  [LMB] Gun"


static func get_gun_name(perk_type: int) -> String:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return "VORTEX SMG"
		PerkType.SIDE_DASH:
			return "BOLT SNIPER"
		PerkType.GREAT_STOMP:
			return "KINETIC SHOTGUN"
		PerkType.ACCELERATION:
			return "GRAPPLE ROCKET"
		PerkType.REPULSION_BLAST:
			return "BREACH DOUBLE-BARREL"
		PerkType.VELOCITY_CONVERTER:
			return "GRAV-ORB LAUNCHER"
		PerkType.SPATIAL_ECHO:
			return "RICOCHET NEEDLER"
		PerkType.KINETIC_RICOCHET:
			return "ORBITAL CANNON"
		PerkType.CONCRETE_CONJURE:
			return "RAILGUN SNIPER"
		_:
			return "WEAPON"


static func is_gun_auto(perk_type: int) -> bool:
	return (
		perk_type == PerkType.PULL_GRAPPLE
		or perk_type == PerkType.SPATIAL_ECHO
	)


static func get_gun_max_ammo(perk_type: int) -> int:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return 36
		PerkType.SIDE_DASH:
			return 1
		PerkType.GREAT_STOMP:
			return 2
		PerkType.ACCELERATION:
			return 1
		PerkType.REPULSION_BLAST:
			return 1
		PerkType.VELOCITY_CONVERTER:
			return 1
		PerkType.SPATIAL_ECHO:
			return 8
		PerkType.KINETIC_RICOCHET:
			return 1
		PerkType.CONCRETE_CONJURE:
			return 1
		_:
			return 1


static func get_gun_max_reloads(perk_type: int) -> int:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return 3
		PerkType.SIDE_DASH:
			return 4
		PerkType.GREAT_STOMP:
			return 3
		PerkType.ACCELERATION:
			return 0
		PerkType.REPULSION_BLAST:
			return 4
		PerkType.VELOCITY_CONVERTER:
			return 0
		PerkType.SPATIAL_ECHO:
			return 3
		PerkType.KINETIC_RICOCHET:
			return 2
		PerkType.CONCRETE_CONJURE:
			return 3
		_:
			return 0


static func get_gun_reload_steps(perk_type: int) -> Array[String]:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return ["UP", "DOWN", "UP", "DOWN", "UP", "DOWN", "UP", "DOWN", "UP", "DOWN"]
		PerkType.SIDE_DASH:
			return ["UP", "RIGHT", "DOWN", "LEFT"]
		PerkType.GREAT_STOMP:
			return ["DOWN", "UP"]
		PerkType.REPULSION_BLAST:
			return ["DOWN", "RIGHT", "UP"]
		PerkType.SPATIAL_ECHO:
			return ["LEFT", "RIGHT", "LEFT", "RIGHT"]
		PerkType.KINETIC_RICOCHET:
			return ["LEFT", "DOWN", "RIGHT", "UP", "DOWN", "UP"]
		PerkType.CONCRETE_CONJURE:
			return ["DOWN", "LEFT", "RIGHT", "DOWN", "UP"]
		_:
			return []


static func get_gun_reload_threshold(perk_type: int) -> float:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return 38.0
		PerkType.SPATIAL_ECHO:
			return 52.0
		PerkType.KINETIC_RICOCHET:
			return 58.0
		PerkType.CONCRETE_CONJURE:
			return 60.0
		_:
			return 66.0


static func get_gun_reload_hint(perk_type: int) -> String:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return "CRANK 5x: ↑↓↑↓↑↓↑↓↑↓"
		PerkType.SIDE_DASH:
			return "BOLT CYCLE: ↑ → ↓ ←"
		PerkType.GREAT_STOMP:
			return "PUMP: ↓ ↑"
		PerkType.REPULSION_BLAST:
			return "BREAK & SNAP: ↓ → ↑"
		PerkType.SPATIAL_ECHO:
			return "SHAKE FEED: ← → ← →"
		PerkType.KINETIC_RICOCHET:
			return "HEAVY BREACH: ← ↓ → ↑ ↓ ↑"
		PerkType.CONCRETE_CONJURE:
			return "COIL RACK: ↓ ← → ↓ ↑"
		_:
			return "SINGLE-SHOT"


static func get_gun_subtitle(perk_type: int) -> String:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return "Hold [LMB] 36-rd Auto SMG  |  Reload: 5x ↑↓"
		PerkType.SIDE_DASH:
			return "[LMB] 155 DMG Auto-Lock Sniper  |  Reload: ↑→↓←"
		PerkType.GREAT_STOMP:
			return "[LMB] 2-Shot Pump Buckshot + Kick  |  Reload: ↓↑"
		PerkType.ACCELERATION:
			return "[LMB] 1-Shot Grappleable Rocket (185 AoE)"
		PerkType.REPULSION_BLAST:
			return "[LMB] 1-Shot Twin-Barrel Mega-Kick  |  Reload: ↓→↑"
		PerkType.VELOCITY_CONVERTER:
			return "[LMB] 1-Shot Grappleable Vortex Orb (170 AoE)"
		PerkType.SPATIAL_ECHO:
			return "Hold [LMB] 8-rd Homing Needler  |  Reload: ←→←→"
		PerkType.KINETIC_RICOCHET:
			return "[LMB] 280 DMG Explosive Beam  |  Reload: ←↓→↑↓↑"
		PerkType.CONCRETE_CONJURE:
			return "[LMB] 200 DMG Piercing Railgun  |  Reload: ↓←→↓↑"
		_:
			return "[LMB] Fire"


static func get_perk_color(perk_type: int) -> Color:
	match perk_type:
		PerkType.PULL_GRAPPLE:
			return Color(0.24, 0.68, 0.72)
		PerkType.SIDE_DASH:
			return Color(0.62, 0.40, 0.74)
		PerkType.GREAT_STOMP:
			return Color(0.86, 0.44, 0.22)
		PerkType.ACCELERATION:
			return Color(0.80, 0.78, 0.28)
		PerkType.REPULSION_BLAST:
			return Color(0.82, 0.24, 0.26)
		PerkType.VELOCITY_CONVERTER:
			return Color(0.86, 0.68, 0.28)
		PerkType.SPATIAL_ECHO:
			return Color(0.28, 0.74, 0.50)
		PerkType.KINETIC_RICOCHET:
			return Color(0.80, 0.34, 0.56)
		PerkType.CONCRETE_CONJURE:
			return Color(0.32, 0.62, 0.84)
		_:
			return Color(0.76, 0.78, 0.78)


func collect_perk(perk_type: int) -> void:
	var clamped_t := clampi(perk_type, 0, 8)
	var max_a := get_gun_max_ammo(clamped_t)
	var max_r := get_gun_max_reloads(clamped_t)
	perks.append({
		"type": clamped_t,
		"ammo": max_a,
		"max_ammo": max_a,
		"reloads_left": max_r,
		"max_reloads": max_r,
		"committed_gun": false,
		"gun_drawn": false,
	})
	var slot_idx := perks.size() - 1
	if perks.size() == 1:
		active_perk_index = 0
	var p_name := get_perk_name(clamped_t)
	var p_sub := get_perk_subtitle(clamped_t)
	var p_col := get_perk_color(clamped_t)
	perk_collected.emit(clamped_t, p_name, p_sub, p_col, slot_idx)
	kinetic_event.emit("PERK: " + p_name, 0.0, 0.48, global_position)


func holds_perk(entry: Dictionary) -> bool:
	for held in perks:
		if is_same(held, entry):
			return true
	return false


func equip_arena_weapon(perk_type: int) -> void:
	clear_perks()
	collect_perk(perk_type)
	if not perks.is_empty():
		perks[0]["gun_drawn"] = true
		perks[0]["committed_gun"] = true
		active_perk_index = 0
		_wpn_equip_dip = 0.24
		weapon_sfx_requested.emit("weapon_switch", 0.0, 1.04, 0.12)


func drop_empty_guns() -> void:
	for i in range(perks.size() - 1, -1, -1):
		if int(perks[i]["ammo"]) <= 0 and int(perks[i].get("reloads_left", 0)) <= 0:
			perks.remove_at(i)
	active_perk_index = clampi(active_perk_index, 0, maxi(perks.size() - 1, 0))


func draw_collected_weapon() -> void:
	if perks.is_empty():
		return
	active_perk_index = perks.size() - 1
	_draw_active_weapon(perks[active_perk_index])


func notify_prompt_dismissed() -> void:
	_mouse_capture_cooldown = maxf(_mouse_capture_cooldown, 0.14)


func clear_perks() -> void:
	_cancel_side_dash_slowmo()
	_cancel_reload_gesture()
	perks.clear()
	active_perk_index = 0


func notify_mouse_recaptured() -> void:
	_mouse_capture_cooldown = 0.18


func _cycle_active_perk(step: int) -> void:
	if perks.size() <= 1:
		return
	active_perk_index = posmod(active_perk_index + step, perks.size())
	perk_switched.emit(active_perk_index, int(perks[active_perk_index]["type"]))


func _consume_active_perk() -> int:
	if perks.is_empty():
		return -1
	active_perk_index = clampi(active_perk_index, 0, perks.size() - 1)
	var p_type: int = int(perks[active_perk_index]["type"])
	perks.remove_at(active_perk_index)
	if perks.is_empty():
		active_perk_index = 0
	else:
		active_perk_index = clampi(active_perk_index, 0, perks.size() - 1)
	perk_used.emit(p_type, get_perk_name(p_type), get_perk_color(p_type))
	return p_type


func _try_use_active_perk(has_anchor: bool, anchor_pos: Vector3) -> void:
	if perks.is_empty():
		return
	_cancel_reload_gesture()
	active_perk_index = clampi(active_perk_index, 0, perks.size() - 1)
	var slot: Dictionary = perks[active_perk_index]
	var p_type: int = int(slot["type"])
	match p_type:
		PerkType.PULL_GRAPPLE:
			_activate_pull_grapple_perk(has_anchor, anchor_pos)
		PerkType.SIDE_DASH:
			_begin_side_dash_slowmo()
		PerkType.GREAT_STOMP:
			_activate_great_stomp_perk()
		PerkType.ACCELERATION:
			_activate_acceleration_perk()
		PerkType.REPULSION_BLAST:
			_activate_repulsion_blast_perk()
		PerkType.VELOCITY_CONVERTER:
			_activate_velocity_converter_perk()
		PerkType.SPATIAL_ECHO:
			_activate_spatial_echo_perk()
		PerkType.KINETIC_RICOCHET:
			_activate_kinetic_ricochet_perk()
		PerkType.CONCRETE_CONJURE:
			_activate_concrete_conjure_perk()


func _find_pull_grapple_point(has_anchor: bool, anchor_pos: Vector3) -> Dictionary:
	if has_anchor:
		return {"hit": true, "pos": anchor_pos}
	var origin := camera.global_position
	var fwd := (-camera.global_basis.z).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + fwd * pull_grapple_max_range, 1)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var res := get_world_3d().direct_space_state.intersect_ray(query)
	if res.is_empty():
		return {"hit": false, "pos": Vector3.ZERO}
	var hit_p: Vector3 = res["position"]
	if origin.distance_to(hit_p) < 2.2:
		return {"hit": false, "pos": Vector3.ZERO}
	return {"hit": true, "pos": hit_p}


func _activate_pull_grapple_perk(has_anchor: bool, anchor_pos: Vector3) -> void:
	var target := _find_pull_grapple_point(has_anchor, anchor_pos)
	if not target["hit"]:
		kinetic_event.emit("NO GRAPPLE TARGET", 0.0, 0.25, global_position)
		return
	_consume_active_perk()
	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_slam_time = 0.0

	grapple_mode = GrappleMode.PULL
	grapple_point = target["pos"]
	_grapple_time = 0.0
	floor_snap_length = 0.0
	_just_launched = true
	var cur_spd := maxf(velocity.length(), _recent_horiz_vel.length())
	_pull_grapple_speed = clampf(maxf(cur_spd + 5.0, 26.0), 26.0, maxf(42.0, _effective_speed_cap()))
	_trigger_kinetic_feedback("PULL GRAPPLE", 5.0, 0.85)


func _begin_side_dash_slowmo() -> void:
	dash_slowmo_active = true
	dash_slowmo_ratio = 1.0
	_dash_slowmo_start_ms = Time.get_ticks_msec()
	_dash_entry_fwd = _look_surf_fwd()
	Engine.time_scale = 0.10


func _cancel_side_dash_slowmo() -> void:
	if dash_slowmo_active:
		dash_slowmo_active = false
		dash_slowmo_ratio = 0.0
		Engine.time_scale = 1.0


func _execute_side_dash(dir_sign: int) -> void:
	dash_slowmo_active = false
	dash_slowmo_ratio = 0.0
	Engine.time_scale = 1.0
	_consume_active_perk()

	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_slam_time = 0.0
	_just_launched = true
	floor_snap_length = 0.0

	var base_fwd := _dash_entry_fwd
	if base_fwd.length_squared() < 0.0004:
		base_fwd = _look_surf_fwd()
	var side_vec := Vector3(-base_fwd.z, 0.0, base_fwd.x) * float(dir_sign)
	side_vec = side_vec.normalized()

	var cur_h := maxf(_surf_vel(velocity).length(), _recent_horiz_vel.length())
	var dash_spd := clampf(maxf(cur_h + 3.5, 24.0), 24.0, _effective_speed_cap())
	var dash_up := clampf(maxf(velocity.y, 6.2), 6.2, 8.2)
	_set_surf_and_up(side_vec * dash_spd, dash_up)
	_recent_horiz_vel = _surf_vel(velocity)
	_recent_horiz_timer = 0.22

	_dash_yaw_remaining = 0.0
	_dash_turn_speed = 0.0
	_dash_input_lock_timer = 0.12
	_cam_roll += -float(dir_sign) * deg_to_rad(6.0)
	_trigger_kinetic_feedback("SIDE DASH RIGHT" if dir_sign > 0 else "SIDE DASH LEFT", 3.5, 0.90)


func _activate_great_stomp_perk() -> void:
	_consume_active_perk()
	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_release_grapple()
	_is_sliding = false

	var stored_spd := maxf(_surf_vel(velocity).length(), _recent_horiz_vel.length())
	if is_on_floor():
		_just_launched = true
		floor_snap_length = 0.0
		var release_dir := _look_surf_fwd()
		var out_h_spd := minf(stored_spd + 2.5, perk_max_speed) if stored_spd > 1.0 else 0.0
		if out_h_spd > max_hard_speed:
			speed_cap_override = minf(maxf(speed_cap_override, out_h_spd), perk_max_speed)
		var out_h := release_dir * out_h_spd
		_set_surf_and_up(out_h, 24.0)
		_recent_horiz_vel = out_h
		_recent_horiz_timer = 0.22
		_cam_land_vel -= 6.8
		_cam_pitch_kick += 0.085
		_shake_trauma = clampf(_shake_trauma + 0.55, 0.0, 1.0)
		_trigger_kinetic_feedback("GREAT STOMP LAUNCH!", 2.5 if stored_spd > 1.0 else 0.0, 1.15)
		_trigger_world_impact(1.35, global_position)
	else:
		great_stomp_active = true
		_great_stomp_stored_speed = stored_spd
		_is_slamming = true
		_was_slamming = true
		_slam_time = 0.0
		velocity = Vector3(0.0, minf(velocity.y, -28.0), 0.0)
		_cam_pitch_kick -= 0.075
		kinetic_event.emit("GREAT STOMP DIVE", 0.0, 0.70, global_position)


func _activate_acceleration_perk() -> void:
	_consume_active_perk()
	if _active_rail != null:
		_rail_speed = minf(_rail_speed + 10.0, perk_max_speed)
		speed_cap_override = minf(maxf(speed_cap_override, _rail_speed), perk_max_speed)
		_cam_pitch_kick += 0.045
		_trigger_kinetic_feedback("OVERCAP SURGE", 10.0, 1.05)
		return

	var cur_h := _surf_vel(velocity)
	var cur_spd := cur_h.length()
	var boost_dir := cur_h.normalized() if cur_spd > 1.0 else _look_surf_fwd()
	var new_spd := minf(cur_spd + 10.0, perk_max_speed)
	speed_cap_override = minf(maxf(speed_cap_override, new_spd), perk_max_speed)
	_set_surf_vel(boost_dir * new_spd)
	_recent_horiz_vel = _surf_vel(velocity)
	_recent_horiz_timer = 0.22
	_cam_pitch_kick += 0.045
	_trigger_kinetic_feedback("OVERCAP SURGE", 10.0, 1.05)


func _activate_repulsion_blast_perk() -> void:
	_consume_active_perk()
	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_just_launched = true
	floor_snap_length = 0.0

	var aim_dir := (-camera.global_basis.z).normalized()
	var blast_dir := -aim_dir
	var impulse := blast_dir * 19.5
	var new_vel := velocity + impulse
	if blast_dir.y > 0.55:
		new_vel.y = clampf(maxf(velocity.y, 0.0) + blast_dir.y * 20.0, 14.0, 27.0)
	elif blast_dir.y > -0.15:
		new_vel.y = maxf(new_vel.y, 6.2)

	var new_h := Vector3(new_vel.x, 0.0, new_vel.z).length()
	if new_h > perk_max_speed:
		var h_clamped := Vector3(new_vel.x, 0.0, new_vel.z).normalized() * perk_max_speed
		new_vel.x = h_clamped.x
		new_vel.z = h_clamped.z
		new_h = perk_max_speed
	if new_h > max_hard_speed:
		speed_cap_override = minf(maxf(speed_cap_override, new_h), perk_max_speed)
	velocity = new_vel
	_recent_horiz_vel = _surf_vel(velocity)
	_recent_horiz_timer = 0.22
	_cam_pitch_kick += 0.065
	_spawn_parkour_particles(camera.global_position + aim_dir * 1.1, aim_dir, 0.95)
	_trigger_kinetic_feedback("REPULSION BLAST", 0.0, 0.95)


func _activate_velocity_converter_perk() -> void:
	_consume_active_perk()
	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_just_launched = true
	floor_snap_length = 0.0

	var cur_h := maxf(_surf_vel(velocity).length(), _recent_horiz_vel.length())
	var launch_y := clampf(13.0 + cur_h * 0.62, 16.0, 40.0)
	var rem_h := clampf(cur_h * 0.36, 9.5, 16.5)
	var fwd := _surf_vel(velocity).normalized() if _surf_vel(velocity).length() > 1.2 else _look_surf_fwd()
	_set_surf_and_up(fwd * rem_h, launch_y)
	_recent_horiz_vel = fwd * rem_h
	_recent_horiz_timer = 0.20
	_cam_pitch_kick += 0.095
	var est_h := (launch_y * launch_y) / (2.0 * gravity)
	_spawn_parkour_particles(global_position + Vector3(0.0, 0.25, 0.0), Vector3.UP, 1.0)
	_trigger_kinetic_feedback("VELOCITY CONVERT +%.0fM" % est_h, 0.0, 1.05)


func _activate_spatial_echo_perk() -> void:
	if not echo_ready:
		kinetic_event.emit("ECHO BUILDING...", 0.0, 0.25, global_position)
		return
	_consume_active_perk()
	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_just_launched = true
	floor_snap_length = 0.0

	var cur_h_vec := _surf_vel(velocity)
	var fall_harvest := absf(minf(velocity.y, 0.0)) * 1.12
	var keep_spd := maxf(maxf(cur_h_vec.length(), _recent_horiz_vel.length()), maxf(velocity.length() * 1.02, fall_harvest))
	if fall_harvest > 12.0:
		keep_spd = maxf(keep_spd + 4.5, 30.0)
	else:
		keep_spd = maxf(keep_spd, 20.0)
	keep_spd = minf(keep_spd, perk_max_speed)
	if keep_spd > max_hard_speed:
		speed_cap_override = minf(maxf(speed_cap_override, keep_spd), perk_max_speed)

	var out_dir := _look_surf_fwd()
	if cur_h_vec.length() > 8.0 and cur_h_vec.normalized().dot(out_dir) > 0.35:
		out_dir = cur_h_vec.normalized().slerp(out_dir, 0.65).normalized()

	var dest := echo_target_pos + Vector3(0.0, 0.35, 0.0)
	global_position = dest
	var out_y := clampf(maxf(velocity.y, 10.4), 10.4, 13.5)
	_set_surf_and_up(out_dir * keep_spd, out_y)
	_recent_horiz_vel = out_dir * keep_spd
	_recent_horiz_timer = 0.24
	_echo_history.clear()
	echo_ready = false
	_spawn_parkour_particles(dest + Vector3(0.0, 0.65, 0.0), out_dir, 0.95)
	_trigger_kinetic_feedback("SPATIAL ECHO  %.0f M/S" % keep_spd, 0.0, 1.05)


func _activate_kinetic_ricochet_perk() -> void:
	_consume_active_perk()
	if _is_wallrunning:
		_end_wallrun()
	ricochet_timer = ricochet_duration
	_spawn_parkour_particles(global_position + Vector3(0.0, 0.9, 0.0), _look_surf_fwd(), 0.65)
	_trigger_kinetic_feedback("RICOCHET ARMED (3.5S)", 0.0, 0.65)


func _activate_concrete_conjure_perk() -> void:
	_consume_active_perk()
	var fwd := _look_surf_fwd()
	var spawn_pos := global_position + fwd * 2.2 + Vector3(0.0, -0.58, 0.0)
	var yaw := atan2(-fwd.x, -fwd.z)

	var body := StaticBody3D.new()
	body.name = "ConjuredConcreteSlab"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = spawn_pos
	body.rotation = Vector3(0.0, yaw, 0.0)

	var slab_sz := Vector3(6.8, 0.68, 9.8)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.42, 0.56, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(0.36, 0.80, 1.0)
	mat.emission_energy_multiplier = 1.25
	mat.roughness = 0.42
	mat.metallic = 0.25
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = slab_sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = slab_sz
	col.shape = bs
	body.add_child(col)

	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node != null:
		parent_node.add_child(body)
		_conjured_slabs.append({"node": body, "mat": mat, "life": 4.5})

	_spawn_parkour_particles(spawn_pos + Vector3(0.0, 0.35, 0.0), Vector3.UP, 0.80)
	_trigger_kinetic_feedback("CONCRETE CONJURE", 0.0, 0.72)


func _check_perk_kinetic_ricochet(pre_vel: Vector3) -> bool:
	var count := get_slide_collision_count()
	if count <= 0:
		return false
	var pre_h := _surf_vel(pre_vel)
	var pre_speed := maxf(maxf(pre_h.length(), pre_vel.length()), _recent_horiz_vel.length())
	if pre_speed < 5.0:
		return false

	for i in range(count):
		var col := get_slide_collision(i)
		var wn := col.get_normal()
		if wn.y < 0.65:
			var is_ceiling := wn.y <= -0.60
			var out_speed := clampf(maxf(pre_speed * 1.18, 28.0), 28.0, perk_max_speed)
			if out_speed > max_hard_speed:
				speed_cap_override = minf(maxf(speed_cap_override, out_speed), perk_max_speed)

			var new_vel := Vector3.ZERO
			if is_ceiling:
				var reflected_3d := pre_vel.bounce(wn)
				var ref_3d_dir := reflected_3d.normalized() if reflected_3d.length() > 0.5 else wn
				new_vel = ref_3d_dir * out_speed
			else:
				var wn_h := Vector3(wn.x, 0.0, wn.z)
				if wn_h.length_squared() < 0.001:
					continue
				wn_h = wn_h.normalized()
				var in_h := pre_h if pre_h.length() > 1.0 else (_recent_horiz_vel if _recent_horiz_vel.length() > 1.0 else _look_surf_fwd() * pre_speed)
				var in_dir := in_h.normalized()
				var ref_h := in_dir.bounce(wn_h)
				if ref_h.dot(wn_h) < 0.15:
					ref_h = (ref_h + wn_h * 0.45).normalized()
				else:
					ref_h = ref_h.normalized()
				new_vel = Vector3(ref_h.x * out_speed, maxf(pre_vel.y, 9.4), ref_h.z * out_speed)

			if _active_rail != null:
				_detach_rail()
			_end_wallrun()
			_release_grapple()
			_is_sliding = false
			_is_slamming = false
			_was_slamming = false
			great_stomp_active = false
			_just_launched = true
			floor_snap_length = 0.0
			ricochet_timer = 0.0
			_ricochet_wall_suppress_timer = 0.55
			_last_wall_normal = wn
			_wall_regrab_timer = 0.55

			global_position += wn * 0.35
			velocity = new_vel
			_recent_horiz_vel = _surf_vel(velocity)
			_recent_horiz_timer = 0.24
			bounce_chain += 1
			max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
			course_max_chain = maxi(course_max_chain, bounce_chain)
			_chain_reset_timer = 0.0

			_spawn_parkour_particles(col.get_position() + wn * 0.16, wn, 1.15)
			_trigger_kinetic_feedback("KINETIC RICOCHET x118%", out_speed - pre_speed, 1.15)
			return true
	return false


func _update_echo_history(delta: float) -> void:
	_echo_clock += delta
	_echo_sample_accum += delta
	if _echo_sample_accum >= 0.05 or _echo_history.is_empty():
		_echo_sample_accum = 0.0
		_echo_history.append({"t": _echo_clock, "pos": global_position})
		while _echo_history.size() > 48:
			_echo_history.remove_at(0)

	var target_t := _echo_clock - 1.45
	if _echo_history.size() >= 2 and float(_echo_history[0]["t"]) <= target_t + 0.65:
		var chosen_pos: Vector3 = _echo_history[0]["pos"]
		for entry in _echo_history:
			if float(entry["t"]) <= target_t:
				chosen_pos = entry["pos"]
			else:
				break
		echo_target_pos = chosen_pos
		echo_ready = true
	else:
		echo_ready = false

	if _echo_ghost != null:
		var show_ghost := false
		if echo_ready and not perks.is_empty():
			var idx := clampi(active_perk_index, 0, perks.size() - 1)
			var s: Dictionary = perks[idx]
			show_ghost = (int(s["type"]) == PerkType.SPATIAL_ECHO)
		_echo_ghost.visible = show_ghost
		if show_ghost:
			_echo_ghost.global_position = echo_target_pos
			if _echo_ghost_ring != null:
				_echo_ghost_ring.rotation.y += delta * 0.75


func _update_conjured_slabs(delta: float) -> void:
	var i := _conjured_slabs.size() - 1
	while i >= 0:
		var item: Dictionary = _conjured_slabs[i]
		var node: Node3D = item["node"]
		var mat: StandardMaterial3D = item["mat"]
		var life: float = float(item["life"]) - delta
		item["life"] = life
		if not is_instance_valid(node) or life <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			_conjured_slabs.remove_at(i)
		elif life < 0.85 and is_instance_valid(mat):
			var blink := 0.35 + 0.55 * absf(sin(life * 22.0))
			mat.albedo_color.a = blink
		i -= 1


func _clear_conjured_slabs() -> void:
	for item in _conjured_slabs:
		var node: Node3D = item["node"]
		if is_instance_valid(node):
			node.queue_free()
	_conjured_slabs.clear()


func _spawn_fx_ring(world_pos: Vector3, normal_dir: Vector3, col: Color, dur: float, max_scale: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.92
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.9)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = mat

	var n := normal_dir.normalized() if normal_dir.length_squared() > 0.001 else Vector3.UP
	var up_ref := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := up_ref.cross(n).normalized()
	var fwd := n.cross(right).normalized()
	ring.global_transform = Transform3D(Basis(right, n, fwd), world_pos)
	ring.scale = Vector3.ONE * 0.35

	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node != null:
		parent_node.add_child(ring)
		_fx_rings.append({"node": ring, "mat": mat, "t": 0.0, "dur": dur, "max_s": max_scale})


func _update_fx_rings(delta: float) -> void:
	var i := _fx_rings.size() - 1
	while i >= 0:
		var item: Dictionary = _fx_rings[i]
		var node: MeshInstance3D = item["node"]
		var mat: StandardMaterial3D = item["mat"]
		var t: float = float(item["t"]) + delta
		var dur: float = float(item["dur"])
		item["t"] = t
		if not is_instance_valid(node) or t >= dur:
			if is_instance_valid(node):
				node.queue_free()
			_fx_rings.remove_at(i)
		else:
			var r := clampf(t / dur, 0.0, 1.0)
			var s := lerpf(0.35, float(item["max_s"]), 1.0 - pow(1.0 - r, 3.0))
			node.scale = Vector3(s, 1.0, s)
			if is_instance_valid(mat):
				mat.albedo_color.a = (1.0 - r) * 0.85
		i -= 1


func _clear_fx_rings() -> void:
	for item in _fx_rings:
		var node: MeshInstance3D = item["node"]
		if is_instance_valid(node):
			node.queue_free()
	_fx_rings.clear()


func teleport_to_sandbox() -> void:
	active_respawn = sandbox_spawn
	course_active = false
	current_checkpoint = -1
	current_zone = "PROVING GROUNDS"
	zone_changed.emit(current_zone)
	respawn_at_active()
	_trigger_kinetic_feedback("SANDBOX", 0.0, 0.35)


func teleport_to_course(course_id: int = 1) -> void:
	active_course_id = course_id
	course_best_time = course_best_times.get(course_id, -1.0)
	if course_id == 3:
		active_respawn = course_3_spawn
		current_zone = "COURSE 3"
	elif course_id == 2:
		active_respawn = course_2_spawn
		current_zone = "COURSE 2"
	else:
		active_respawn = course_spawn
		current_zone = "COURSE 1"
	course_active = false
	current_checkpoint = -1
	zone_changed.emit(current_zone)
	respawn_at_active()
	_trigger_kinetic_feedback(current_zone, 0.0, 0.50)


func _is_in_active_combat() -> bool:
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.is_alive and e.is_spawned:
			if global_position.distance_to(e.global_position) < 125.0:
				return true
	return false


func heal_player(amount: float, label: String = "") -> void:
	if amount <= 0.0 or player_hp >= player_max_hp:
		return
	var gained := minf(amount, player_max_hp - player_hp)
	player_hp += gained
	heal_flash = 0.85
	_combat_hud_timer = maxf(_combat_hud_timer, 4.5)
	if not label.is_empty():
		kinetic_event.emit(label, 0.0, 0.45, global_position)


func on_arena_cleared(gate_pos: Vector3 = Vector3.ZERO) -> void:
	player_hp = player_max_hp
	heal_flash = 1.0
	_combat_hud_timer = minf(_combat_hud_timer, 2.5)
	_recharge_air_jump()
	arena_clear_banner_timer = 1.85
	_fov_impulse = clampf(_fov_impulse + 9.0, 0.0, 12.0)
	_shake_trauma = clampf(_shake_trauma + 0.45, 0.0, 1.0)
	shockwave_triggered.emit(1.0, global_position)
	_trigger_world_impact(1.25, global_position)
	_spawn_arena_clear_fx(gate_pos)
	arena_cleared.emit(gate_pos)
	if not dash_slowmo_active:
		_hitstop_end_ms = 0
		_clear_slowmo_start_ms = Time.get_ticks_msec()
		_clear_slowmo_dur_ms = 620
		Engine.time_scale = 0.36


func apply_void_updraft(return_target: Vector3, up_spd: float, hp_cost: float) -> void:
	if noclip_mode:
		return
	_end_wallrun()
	_release_grapple()
	if _active_rail != null:
		_detach_rail()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_slam_time = 0.0
	slam_factor = 0.0
	_slam_locked_until_release = Input.is_action_pressed("slide")
	_peak_fall_speed = 0.0
	_recharge_air_jump()

	if not god_mode:
		player_hp -= hp_cost
		damage_flash = 1.0
		_hp_regen_delay = 5.0
		_combat_hud_timer = 6.0
		last_hit_source = "VOID UPDRAFT"
		last_hit_amount = hp_cost
		last_hit_timer = 1.75
		if player_hp <= 0.0:
			_trigger_player_death("VOID", hp_cost, global_position + Vector3(0.0, -3.0, 0.0))
			return

	_just_launched = true
	floor_snap_length = 0.0
	var to_center := return_target - global_position
	to_center.y = 0.0
	var horiz_pull := Vector3.ZERO
	if to_center.length() > 3.0:
		horiz_pull = to_center.normalized() * clampf(to_center.length() * 0.42, 10.0, 20.0)
	velocity = Vector3(horiz_pull.x, up_spd, horiz_pull.z)
	_recent_horiz_vel = Vector3(velocity.x, 0.0, velocity.z)
	_recent_horiz_timer = 0.25
	_cam_pitch_kick += 0.085
	_shake_trauma = clampf(_shake_trauma + 0.50, 0.0, 1.0)
	_spawn_parkour_particles(global_position + Vector3(0.0, 0.2, 0.0), Vector3.UP, 1.05)
	weapon_sfx_requested.emit("mortar_fire", 1.5, 0.62, 0.85)
	_trigger_kinetic_feedback("VOID UPDRAFT! -%d HP" % int(round(hp_cost)), 0.0, 0.95)


func set_god_mode(enabled: bool) -> void:
	god_mode = enabled
	if god_mode:
		player_hp = player_max_hp
		damage_flash = 0.0
	kinetic_event.emit("GOD MODE: ON" if god_mode else "GOD MODE: OFF", 0.0, 0.55, global_position)


func set_noclip_mode(enabled: bool) -> void:
	if noclip_mode == enabled:
		return
	noclip_mode = enabled
	if noclip_mode:
		_saved_collision_layer = collision_layer
		_saved_collision_mask = collision_mask
		collision_layer = 0
		collision_mask = 0
		if _active_rail != null:
			_detach_rail()
		_end_wallrun()
		_release_grapple()
		_is_sliding = false
		_is_slamming = false
		_was_slamming = false
		_is_vaulting = false
		great_stomp_active = false
		velocity = Vector3.ZERO
		kinetic_event.emit("NOCLIP: ON [SPACE/CTRL/SHIFT]", 0.0, 0.65, global_position)
	else:
		collision_layer = _saved_collision_layer if _saved_collision_layer != 0 else 2
		collision_mask = _saved_collision_mask if _saved_collision_mask != 0 else 1
		velocity = Vector3.ZERO
		_just_launched = false
		kinetic_event.emit("NOCLIP: OFF", 0.0, 0.55, global_position)


func _process_noclip_movement(delta: float) -> void:
	var input_vec := _get_input_vector()
	var fwd := (-camera.global_basis.z).normalized() if camera != null else (-global_basis.z).normalized()
	var right := camera.global_basis.x.normalized() if camera != null else global_basis.x.normalized()
	var wish := fwd * (-input_vec.y) + right * input_vec.x
	if Input.is_action_pressed("jump"):
		wish += Vector3.UP
	if Input.is_action_pressed("slide"):
		wish -= Vector3.UP
	var fly_speed := 78.0 if Input.is_key_pressed(KEY_SHIFT) else 28.0
	var target_vel := wish.normalized() * fly_speed if wish.length_squared() > 0.001 else Vector3.ZERO
	velocity = velocity.lerp(target_vel, clampf(14.0 * delta, 0.0, 1.0))
	global_position += velocity * delta


func take_damage(amount: float, from_pos: Vector3, knockback_force: float = 0.0, source_label: String = "") -> void:
	if is_dead:
		return
	if god_mode:
		player_hp = player_max_hp
		return
	if _damage_invuln_timer > 0.0:
		return
	var src := source_label.strip_edges().to_upper()
	if src.is_empty():
		src = "HOSTILE FIRE"
	_damage_invuln_timer = 0.38
	player_hp -= amount
	damage_flash = clampf(maxf(damage_flash, 0.55 + amount / 45.0), 0.55, 1.0)
	_hp_regen_delay = 5.0
	_combat_hud_timer = 6.5
	last_hit_source = src
	last_hit_amount = amount
	last_hit_timer = 1.95
	_shake_trauma = clampf(_shake_trauma + clampf(amount / 45.0, 0.28, 0.72), 0.0, 1.0)
	if camera != null:
		var to_src := from_pos - camera.global_position
		var side_dot := to_src.normalized().dot(camera.global_basis.x) if to_src.length_squared() > 0.001 else 0.0
		_cam_roll += clampf(-side_dot * 0.055, -0.055, 0.055)
		_cam_pitch_kick -= 0.026
	damage_indicators.append({
		"pos": from_pos,
		"amount": amount,
		"source": src,
		"t": 0.0,
		"dur": 1.35,
		"strength": clampf(amount / 28.0, 0.50, 1.0),
	})
	while damage_indicators.size() > 6:
		damage_indicators.remove_at(0)
	player_damaged.emit(amount, from_pos)
	if knockback_force > 0.1:
		var push := global_position + Vector3(0.0, 0.9, 0.0) - from_pos
		push.y = clampf(push.y, -0.15, 0.35)
		if push.length_squared() > 0.001:
			velocity += push.normalized() * knockback_force + Vector3(0.0, 2.2, 0.0)
			if not is_on_floor():
				_recent_horiz_vel = _surf_vel(velocity)
				_recent_horiz_timer = 0.16
	if player_hp <= 0.0:
		_trigger_player_death(src, amount, from_pos)


func _spawn_player_death_explosion(from_pos: Vector3) -> void:
	var body_p := global_position + Vector3(0.0, 1.05, 0.0)
	var fwd := (-camera.global_basis.z).normalized() if camera != null else (-global_basis.z).normalized()
	var right_v := camera.global_basis.x.normalized() if camera != null else global_basis.x.normalized()
	var lens_p := (camera.global_position if camera != null else body_p) + fwd * 1.25 - Vector3(0.0, 0.12, 0.0)

	_spawn_fx_ring(body_p, Vector3.UP, Color(0.92, 0.08, 0.06), 0.58, 9.5)
	_spawn_fx_ring(lens_p, fwd, Color(0.75, 0.04, 0.04), 0.45, 5.4)
	_spawn_fx_ring(body_p + Vector3(0.0, 0.35, 0.0), right_v, Color(1.0, 0.34, 0.14), 0.42, 6.8)

	_spawn_fx_spark_burst(lens_p, Color(0.78, 0.04, 0.04), 20, 11.5, 0.16, 1.15, 0.95)
	_spawn_fx_spark_burst(body_p, Color(0.46, 0.02, 0.025), 16, 8.8, 0.22, 1.25, 1.18)
	_spawn_fx_spark_burst(lens_p + fwd * 0.35, Color(0.96, 0.12, 0.08), 16, 16.5, 0.08, 0.85, 0.65)
	_spawn_fx_spark_burst(body_p, Color(0.84, 0.76, 0.66), 10, 14.5, 0.11, 1.05, 1.05)
	_spawn_fx_spark_burst(lens_p, Color(0.14, 0.12, 0.12), 10, 12.0, 0.15, 0.95, 0.50)


func _trigger_player_death(cause_src: String, final_dmg: float, from_pos: Vector3) -> void:
	if is_dead:
		return
	var src := cause_src.strip_edges().to_upper()
	if src.is_empty():
		src = "HOSTILE FIRE"
	player_hp = 0.0
	is_dead = true
	_death_cam_t = 0.0
	_death_roll_dir = 1.0 if randf() >= 0.5 else -1.0
	_cancel_side_dash_slowmo()
	_cancel_reload_gesture()
	_release_grapple()
	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_is_sliding = false
	_is_slamming = false
	damage_flash = 1.0
	_shake_trauma = 1.0
	_fov_impulse = 11.0
	if _weapon_25d_sprite != null:
		_weapon_25d_sprite.visible = false
	if _weapon_25d_flash != null:
		_weapon_25d_flash.visible = false
	if _weapon_rig != null:
		_weapon_rig.visible = false
	var away := (global_position + Vector3(0.0, 0.9, 0.0)) - from_pos
	away.y = 0.0
	var away_dir := away.normalized() if away.length_squared() > 0.01 else (global_basis.z).normalized()
	_death_push_vel = away_dir * 7.5 + Vector3(0.0, 4.2, 0.0)
	death_cause_text = "ELIMINATED BY " + src
	death_cause_timer = 3.2
	_spawn_player_death_explosion(from_pos)
	KineticAudio.play_death_cue()
	shockwave_triggered.emit(1.0, global_position)
	kinetic_event.emit(death_cause_text, 0.0, 1.0, global_position)
	if player_died.get_connections().is_empty():
		respawn_at_active()
	else:
		player_died.emit(src, final_dmg)


func notify_shielded_hit(pos: Vector3) -> void:
	hitmarker_timer = 0.12
	hitmarker_kill = false
	_spawn_fx_spark_burst(pos, Color(0.28, 0.92, 1.0), 6, 12.0, 0.08, 0.24, 0.70)
	_spawn_fx_ring(pos, Vector3.UP, Color(0.28, 0.92, 1.0), 0.16, 2.2)
	kinetic_event.emit("SHIELDED — DESTROY SHIELD PYLON!", 0.0, 0.42, pos)


func notify_enemy_hit(killed: bool, is_minor: bool = false) -> void:
	hitmarker_timer = 0.24 if (killed and is_minor) else (0.32 if killed else 0.16)
	hitmarker_kill = killed
	if killed:
		if is_minor:
			crosshair_bloom = minf(1.4, crosshair_bloom + 0.18)
			if player_hp < player_max_hp:
				heal_player(6.0)
			return
		crosshair_bloom = minf(1.6, crosshair_bloom + 0.55)
		_fov_impulse = clampf(_fov_impulse + 5.0, 0.0, 11.0)
		_shake_trauma = clampf(_shake_trauma + 0.28, 0.0, 1.0)
		shockwave_triggered.emit(0.45, global_position)
		_trigger_kill_hitstop(38, 0.26)
		if player_hp < player_max_hp:
			heal_player(30.0)
			kinetic_event.emit("HOSTILE ELIMINATED  +30 HP", 0.0, 0.78, global_position)
		else:
			kinetic_event.emit("HOSTILE ELIMINATED", 0.0, 0.74, global_position)


func notify_projectile_explosion(pos: Vector3, radius: float, proj: Node3D) -> void:
	if _tether_track_node == proj:
		_tether_track_node = null
		_release_grapple(true, true)
	var is_big := radius > 7.5
	KineticAudio.play_world_3d("explosion_3d", pos, 3.0 if is_big else -2.5, 0.90 if is_big else 1.22, 0.06, 26.0, 220.0, KineticAudio.BUS_WEAPONS)
	if is_big:
		KineticAudio.play_world_3d("rubble_scatter_01" if (randi() % 2 == 0) else "rubble_scatter_02", pos, -2.0, 0.88, 0.08, 22.0, 170.0, KineticAudio.BUS_WORLD)
	_spawn_fx_ring(pos, Vector3.UP, Color(1.0, 0.62, 0.16), 0.36 if is_big else 0.18, radius * 0.92)
	if is_big:
		_trigger_world_impact(1.15, pos)
		kinetic_event.emit("BLAST DETONATION", 0.0, 0.85, pos)
	else:
		_shake_trauma = clampf(_shake_trauma + 0.08, 0.0, 1.0)
	var diff := (global_position + Vector3(0.0, 0.9, 0.0)) - pos
	var dist := diff.length()
	var push_rad := 9.0 if is_big else 5.5
	if dist < push_rad and dist > 0.1:
		var push_dir := diff / dist
		var strength := lerpf(15.0 if is_big else 7.0, 5.0 if is_big else 2.2, clampf(dist / push_rad, 0.0, 1.0))
		velocity += push_dir * strength + Vector3(0.0, 6.5 if is_big else 3.2, 0.0)
		_just_launched = true
		floor_snap_length = 0.0
		var hspd := _surf_vel(velocity).length()
		if hspd > max_hard_speed:
			speed_cap_override = minf(maxf(speed_cap_override, hspd), perk_max_speed)


func _update_gun_aim_assist() -> void:
	gun_lock_enemy = null
	if perks.is_empty() or camera == null:
		return
	var active_idx := clampi(active_perk_index, 0, perks.size() - 1)
	var active_slot: Dictionary = perks[active_idx]
	if not bool(active_slot["gun_drawn"]) or int(active_slot["ammo"]) <= 0:
		return
	var origin := camera.global_position
	var fwd := (-camera.global_basis.z).normalized()
	var space := get_world_3d().direct_space_state
	var best_e: KineticEnemy = null
	var best_score: float = INF
	var cos_limit := cos(deg_to_rad(20.0))

	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var pt := e.get_aim_target_pos()
		var to_e := pt - origin
		var dist := to_e.length()
		if dist < 1.0 or dist > 92.0:
			continue
		var dir := to_e / dist
		var dot_v := fwd.dot(dir)
		if dot_v < cos_limit:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, pt, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		if not space.intersect_ray(q).is_empty():
			continue
		var ang := acos(clampf(dot_v, -1.0, 1.0))
		var score := ang * 40.0 + dist * 0.25
		if score < best_score:
			best_score = score
			best_e = e

	if best_e != null:
		gun_lock_enemy = best_e
		gun_lock_pos = best_e.get_aim_target_pos()


func _cancel_reload_gesture() -> void:
	reload_active = false
	reload_steps.clear()
	reload_step_idx = 0
	reload_step_progress = 0.0
	_reload_accum = 0.0


func _begin_reload_gesture(p_type: int) -> void:
	var steps := get_gun_reload_steps(p_type)
	if steps.is_empty():
		return
	reload_active = true
	reload_steps = steps
	reload_step_idx = 0
	reload_step_progress = 0.0
	reload_step_threshold = get_gun_reload_threshold(p_type)
	_reload_accum = 0.0
	weapon_sfx_requested.emit("cock_down", 0.5, 0.92, 0.14)


func _process_reload_gesture_motion(rel: Vector2) -> void:
	if perks.is_empty() or reload_steps.is_empty() or reload_step_idx >= reload_steps.size():
		_cancel_reload_gesture()
		return
	var idx := clampi(active_perk_index, 0, perks.size() - 1)
	var slot: Dictionary = perks[idx]
	var step_dir: String = reload_steps[reload_step_idx]

	var delta_amt := 0.0
	match step_dir:
		"DOWN":
			delta_amt = maxf(0.0, rel.y)
		"UP":
			delta_amt = maxf(0.0, -rel.y)
		"RIGHT":
			delta_amt = maxf(0.0, rel.x)
		"LEFT":
			delta_amt = maxf(0.0, -rel.x)

	if delta_amt <= 0.0:
		return

	_reload_accum += delta_amt
	reload_step_progress = clampf(_reload_accum / maxf(reload_step_threshold, 10.0), 0.0, 1.0)
	if _reload_accum >= reload_step_threshold:
		reload_step_idx += 1
		_reload_accum = 0.0
		reload_step_progress = 0.0
		var progress_ratio := float(reload_step_idx) / float(maxi(reload_steps.size(), 1))
		if reload_step_idx >= reload_steps.size():
			slot["reloads_left"] = maxi(0, int(slot["reloads_left"]) - 1)
			slot["ammo"] = int(slot["max_ammo"])
			_cancel_reload_gesture()
			_weapon_fire_cd = 0.12
			_wpn_equip_dip = 0.14
			_wpn_kick_pitch = -0.14
			weapon_sfx_requested.emit("cock_up", 2.0, 1.15, 0.34)
			kinetic_event.emit("CHAMBERED — READY!", 0.0, 0.48, global_position)
		else:
			var click_key := "cock_up" if (reload_step_idx % 2 == 0) else "cock_down"
			weapon_sfx_requested.emit(click_key, 0.6, lerpf(0.95, 1.38, progress_ratio), 0.16)
			_wpn_kick_z = maxf(_wpn_kick_z, 0.045)


func _draw_active_weapon(slot: Dictionary) -> void:
	var p_type: int = int(slot["type"])
	slot["gun_drawn"] = true
	_weapon_fire_cd = 0.24
	_wpn_equip_dip = 0.36
	_wpn_kick_pitch = -0.22
	_wpn_kick_roll = -0.18
	_cam_pitch_kick -= 0.015
	match p_type:
		PerkType.PULL_GRAPPLE:
			weapon_sfx_requested.emit("weapon_switch", 1.5, 1.18, 0.15)
		PerkType.SIDE_DASH:
			weapon_sfx_requested.emit("cock_up", 2.0, 0.94, 0.22)
		PerkType.GREAT_STOMP:
			weapon_sfx_requested.emit("cock_down", 2.5, 0.72, 0.28)
		PerkType.ACCELERATION:
			weapon_sfx_requested.emit("cock_down", 2.4, 0.62, 0.35)
		PerkType.REPULSION_BLAST:
			weapon_sfx_requested.emit("weapon_switch", 1.5, 1.32, 0.18)
		PerkType.VELOCITY_CONVERTER:
			weapon_sfx_requested.emit("cock_up", 1.8, 0.80, 0.22)
		PerkType.SPATIAL_ECHO:
			weapon_sfx_requested.emit("weapon_switch", 1.2, 1.48, 0.14)
		PerkType.KINETIC_RICOCHET:
			weapon_sfx_requested.emit("cock_up", 2.0, 1.28, 0.20)
		PerkType.CONCRETE_CONJURE:
			weapon_sfx_requested.emit("cock_down", 2.2, 0.82, 0.25)
		_:
			weapon_sfx_requested.emit("weapon_switch", 1.0, 1.0, 0.12)
	kinetic_event.emit("DREW " + get_gun_name(p_type), 0.0, 0.35, global_position)


func _try_fire_active_weapon() -> void:
	if perks.is_empty():
		return
	active_perk_index = clampi(active_perk_index, 0, perks.size() - 1)
	var slot: Dictionary = perks[active_perk_index]
	var p_type: int = int(slot["type"])

	if not bool(slot["gun_drawn"]):
		_draw_active_weapon(slot)
		return

	var rem_ammo: int = int(slot["ammo"])
	var rem_reloads: int = int(slot.get("reloads_left", 0))
	if rem_ammo <= 0:
		if rem_reloads > 0 and not get_gun_reload_steps(p_type).is_empty():
			_begin_reload_gesture(p_type)
			return
		_weapon_fire_cd = 0.20
		_wpn_kick_z = 0.022
		_wpn_kick_pitch = 0.026
		weapon_sfx_requested.emit("cock_down", -1.5, 1.62, 0.0)
		kinetic_event.emit("DRY CLICK - [Q] THROW / [SHIFT] PERK", 0.0, 0.22, global_position)
		return

	slot["committed_gun"] = true
	var cur_ammo: int = rem_ammo - 1
	slot["ammo"] = cur_ammo

	match p_type:
		PerkType.PULL_GRAPPLE:
			_fire_vortex_smg()
		PerkType.SIDE_DASH:
			_fire_bolt_sniper()
		PerkType.GREAT_STOMP:
			_fire_kinetic_shotgun()
		PerkType.ACCELERATION:
			_fire_grapple_rocket()
		PerkType.REPULSION_BLAST:
			_fire_breach_double_barrel()
		PerkType.VELOCITY_CONVERTER:
			_fire_grav_orb_launcher()
		PerkType.SPATIAL_ECHO:
			_fire_ricochet_needler()
		PerkType.KINETIC_RICOCHET:
			_fire_orbital_cannon()
		PerkType.CONCRETE_CONJURE:
			_fire_railgun_sniper()

	if _is_in_active_combat():
		_weapon_fire_cd *= arena_fire_cooldown_mult

	if cur_ammo <= 0:
		if rem_reloads > 0 and not get_gun_reload_steps(p_type).is_empty():
			weapon_sfx_requested.emit("cock_down", -3.0, 1.42, 0.0)
			kinetic_event.emit("CLICK [LMB] TO RELOAD (%d LEFT)" % rem_reloads, 0.0, 0.34, global_position)
		else:
			weapon_sfx_requested.emit("cock_down", -3.0, 1.54, 0.0)
			kinetic_event.emit("EMPTY - [Q] THROW / [SHIFT] PERK", 0.0, 0.32, global_position)
			weapon_ammo_depleted.emit(p_type)


func _muzzle_pos(depth: float = 0.85) -> Vector3:
	if _weapon_25d_sprite != null and _weapon_25d_sprite.visible and _weapon_25d_sprite.texture != null and camera != null:
		var vp_sz := get_viewport().get_visible_rect().size
		if vp_sz.x > 16.0 and vp_sz.y > 16.0:
			var h_px := float(_weapon_25d_sprite.texture.get_height())
			var tip_off := Vector2(0.0, -h_px * _weapon_25d_sprite.scale.y * 0.40).rotated(_weapon_25d_sprite.rotation)
			var screen_tip := _weapon_25d_sprite.position + tip_off
			screen_tip.x = clampf(screen_tip.x, vp_sz.x * 0.36, vp_sz.x * 0.64)
			screen_tip.y = clampf(screen_tip.y, vp_sz.y * 0.54, vp_sz.y * 0.92)
			return camera.project_position(screen_tip, maxf(depth, 0.22))
	return camera.global_position + camera.global_basis * Vector3(0.0, -0.22, -maxf(depth, 0.25))


func _ray_hit_shot(origin: Vector3, dir: Vector3, max_range: float, dmg: float, knock: float, col: Color, thick: float = 0.045) -> void:
	var space := get_world_3d().direct_space_state
	var end_pt := origin + dir * max_range
	var q_wall := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q_wall.collide_with_areas = false
	q_wall.collide_with_bodies = true
	var wall_hit := space.intersect_ray(q_wall)
	if not wall_hit.is_empty():
		end_pt = wall_hit["position"]

	var seg_len := origin.distance_to(end_pt)
	var hit_enemy: KineticEnemy = null
	var best_proj := seg_len
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var pt := e.get_aim_target_pos()
		var proj := (pt - origin).dot(dir)
		if proj > 0.3 and proj < best_proj:
			var closest := origin + dir * proj
			if closest.distance_to(pt) <= 1.35:
				best_proj = proj
				hit_enemy = e
				end_pt = closest

	var muzzle_d := clampf(origin.distance_to(end_pt) * 0.34, 0.24, 0.85)
	_spawn_tracer(_muzzle_pos(muzzle_d), end_pt, col, 0.17, thick)
	var is_pellet := dmg < 20.0
	if hit_enemy != null:
		_spawn_fx_spark_burst(end_pt, col, 2 if is_pellet else 6, 11.5, 0.075, 0.26, 0.85)
		if not is_pellet or randf() < 0.35:
			_spawn_fx_ring(end_pt, -dir, col, 0.16, 1.65)
		var killed := hit_enemy.take_damage(dmg, end_pt, dir * knock)
		notify_enemy_hit(killed, hit_enemy.is_minor_enemy())
	elif not wall_hit.is_empty():
		var wn: Vector3 = wall_hit["normal"]
		_spawn_fx_spark_burst(end_pt + wn * 0.08, col.lerp(Color(1.0, 0.92, 0.75), 0.45), 1 if is_pellet else 4, 8.5, 0.055, 0.22, 1.0)
		if not is_pellet or randf() < 0.25:
			KineticAudio.play_world_3d("concrete_chip_01" if (randi() % 2 == 0) else "concrete_chip_02", end_pt, -9.5 if is_pellet else -5.5, 1.05, 0.12, 12.0, 95.0, KineticAudio.BUS_WORLD)
		if not is_pellet or randf() < 0.28:
			_spawn_fx_ring(end_pt + wn * 0.04, wn, col, 0.14, 0.95)


func _trigger_weapon_punch(kick_z: float, kick_pitch: float, flash_col: Color, flash_scale: float = 1.0) -> void:
	_wpn_kick_z = minf(0.28, _wpn_kick_z + kick_z * 1.18)
	_wpn_kick_pitch = minf(0.52, _wpn_kick_pitch + kick_pitch * 1.15)
	_wpn_kick_roll = clampf(_wpn_kick_roll + randf_range(-0.14, 0.14), -0.26, 0.26)
	crosshair_bloom = minf(1.5, crosshair_bloom + clampf(kick_z * 4.5, 0.22, 1.05))
	_fov_impulse = clampf(_fov_impulse + kick_z * 16.0, 0.0, 10.5)
	_spawn_shell_casing(flash_col)
	_muzzle_flash_timer = 0.065
	if _muzzle_flash != null:
		_muzzle_flash.visible = true
		_muzzle_flash.scale = Vector3.ONE * (flash_scale * 1.22)
		var fm := _muzzle_flash.material_override as StandardMaterial3D
		if fm != null:
			fm.albedo_color = flash_col
	if _muzzle_light != null:
		_muzzle_light.visible = true
		_muzzle_light.light_color = flash_col
		_muzzle_light.light_energy = 4.5 * clampf(flash_scale, 0.85, 2.0)


func _fire_vortex_smg() -> void:
	_weapon_fire_cd = 0.055
	var origin := camera.global_position
	var fwd := (-camera.global_basis.z).normalized()
	if gun_lock_enemy != null and is_instance_valid(gun_lock_enemy) and gun_lock_enemy.is_alive and gun_lock_enemy.is_spawned:
		var to_e := (gun_lock_pos - origin).normalized()
		fwd = fwd.slerp(to_e, 0.60).normalized()
	var spread_x := randf_range(-0.095, 0.095)
	var spread_y := randf_range(-0.075, 0.075)
	var dir := (fwd + camera.global_basis.x * spread_x + camera.global_basis.y * spread_y).normalized()
	_ray_hit_shot(origin, dir, 82.0, 24.0, 5.5, Color(0.95, 0.68, 0.30), 0.040)
	_cam_pitch_kick += 0.012
	_shake_trauma = clampf(_shake_trauma + 0.058, 0.0, 1.0)
	_trigger_weapon_punch(0.055, 0.075, Color(0.90, 0.86, 0.76), 0.88)
	weapon_sfx_requested.emit("smg", -1.2, 1.12, 0.35)


func _fire_bolt_sniper() -> void:
	_weapon_fire_cd = 0.22
	var origin := camera.global_position
	var dir := (-camera.global_basis.z).normalized()
	if gun_lock_enemy != null and is_instance_valid(gun_lock_enemy) and gun_lock_enemy.is_alive and gun_lock_enemy.is_spawned:
		dir = (gun_lock_pos - origin).normalized()
	_ray_hit_shot(origin, dir, 155.0, 155.0, 18.0, Color(0.96, 0.64, 0.26), 0.092)
	_cam_pitch_kick += 0.078
	_shake_trauma = clampf(_shake_trauma + 0.36, 0.0, 1.0)
	_trigger_weapon_punch(0.18, 0.28, Color(0.92, 0.88, 0.78), 1.48)
	weapon_sfx_requested.emit("rifle", 2.8, 0.96, 0.95)


func _fire_kinetic_shotgun() -> void:
	_weapon_fire_cd = 0.28
	var origin := camera.global_position
	var fwd := (-camera.global_basis.z).normalized()
	var lock_dir := (gun_lock_pos - origin).normalized() if (gun_lock_enemy != null and is_instance_valid(gun_lock_enemy) and gun_lock_enemy.is_alive and gun_lock_enemy.is_spawned) else fwd

	for i in range(14):
		var is_core := i < 7
		var base_d := fwd.slerp(lock_dir, 0.70 if is_core else 0.24).normalized()
		var sx := randf_range(-0.085, 0.085) if is_core else randf_range(-0.145, 0.145)
		var sy := randf_range(-0.068, 0.068) if is_core else randf_range(-0.11, 0.11)
		var d := (base_d + camera.global_basis.x * sx + camera.global_basis.y * sy).normalized()
		_ray_hit_shot(origin, d, 92.0, 18.0, 9.0, Color(0.94, 0.62, 0.28), 0.042)

	if fwd.y < -0.45:
		if _active_rail != null:
			_detach_rail()
		_end_wallrun()
		_just_launched = true
		floor_snap_length = 0.0
		var recoil := -fwd * 14.5
		velocity += recoil
		if recoil.y > 2.0:
			velocity.y = clampf(maxf(velocity.y, recoil.y + 3.5), 6.0, 22.0)
		var new_h := _surf_vel(velocity).length()
		if new_h > max_hard_speed:
			speed_cap_override = minf(maxf(speed_cap_override, new_h), perk_max_speed)
		_recent_horiz_vel = _surf_vel(velocity)
		_recent_horiz_timer = 0.22
	_cam_pitch_kick += 0.11
	_shake_trauma = clampf(_shake_trauma + 0.52, 0.0, 1.0)
	_trigger_weapon_punch(0.22, 0.36, Color(0.90, 0.82, 0.68), 1.85)
	weapon_sfx_requested.emit("shotgun", 3.8, 0.92, 1.0)


func _fire_grapple_rocket() -> void:
	_weapon_fire_cd = 0.40
	var origin := _muzzle_pos()
	var dir := (-camera.global_basis.z).normalized()
	var proj := WeaponProjectile.new()
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node != null:
		parent_node.add_child(proj)
		proj.setup(WeaponProjectile.ProjKind.ROCKET, origin + dir * 1.1, dir * 22.0, self)
	_cam_pitch_kick += 0.08
	_shake_trauma = clampf(_shake_trauma + 0.36, 0.0, 1.0)
	_trigger_weapon_punch(0.19, 0.24, Color(0.88, 0.84, 0.72), 1.6)
	weapon_sfx_requested.emit("rocket_launch", 2.8, 0.85, 0.90)
	kinetic_event.emit("GRAPPLE ROCKET LAUNCHED [RMB] TO HOOK!", 0.0, 0.72, global_position)


func _fire_breach_double_barrel() -> void:
	_weapon_fire_cd = 0.28
	var origin := camera.global_position
	var fwd := (-camera.global_basis.z).normalized()
	var lock_dir := (gun_lock_pos - origin).normalized() if (gun_lock_enemy != null and is_instance_valid(gun_lock_enemy) and gun_lock_enemy.is_alive and gun_lock_enemy.is_spawned) else fwd

	for i in range(18):
		var fan_t := lerpf(-0.22, 0.22, float(i) / 17.0)
		var base_d := fwd.slerp(lock_dir, 0.64 if absf(fan_t) < 0.11 else 0.22).normalized()
		var sx := fan_t + randf_range(-0.022, 0.022)
		var sy := randf_range(-0.060, 0.060)
		var d := (base_d + camera.global_basis.x * sx + camera.global_basis.y * sy).normalized()
		_ray_hit_shot(origin, d, 108.0, 16.0, 12.0, Color(0.95, 0.56, 0.26), 0.048)

	if fwd.y < -0.45:
		if _active_rail != null:
			_detach_rail()
		_end_wallrun()
		_just_launched = true
		floor_snap_length = 0.0
		var recoil := -fwd * 18.5
		velocity += recoil
		if recoil.y > 1.8:
			velocity.y = clampf(maxf(velocity.y, recoil.y + 4.4), 7.5, 26.0)
		var new_h := _surf_vel(velocity).length()
		if new_h > max_hard_speed:
			speed_cap_override = minf(maxf(speed_cap_override, new_h), perk_max_speed)
		_recent_horiz_vel = _surf_vel(velocity)
		_recent_horiz_timer = 0.22
	_cam_pitch_kick += 0.135
	_shake_trauma = clampf(_shake_trauma + 0.62, 0.0, 1.0)
	_trigger_weapon_punch(0.24, 0.40, Color(0.88, 0.78, 0.68), 2.1)
	weapon_sfx_requested.emit("flak", 3.0, 0.74, 1.0)


func _fire_grav_orb_launcher() -> void:
	_weapon_fire_cd = 0.44
	var origin := _muzzle_pos()
	var dir := (-camera.global_basis.z).normalized()
	var proj := WeaponProjectile.new()
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node != null:
		parent_node.add_child(proj)
		proj.setup(WeaponProjectile.ProjKind.GRAV_ORB, origin + dir * 1.2, dir * 16.5, self)
	_cam_pitch_kick += 0.072
	_shake_trauma = clampf(_shake_trauma + 0.30, 0.0, 1.0)
	_trigger_weapon_punch(0.18, 0.22, Color(0.86, 0.82, 0.72), 1.55)
	weapon_sfx_requested.emit("mortar_fire", 2.2, 0.72, 0.85)
	kinetic_event.emit("GRAV-ORB LAUNCHED [RMB] TO HOOK!", 0.0, 0.72, global_position)


func _fire_ricochet_needler() -> void:
	_weapon_fire_cd = 0.095
	var origin := _muzzle_pos()
	var dir := (-camera.global_basis.z).normalized()
	if gun_lock_enemy != null and is_instance_valid(gun_lock_enemy) and gun_lock_enemy.is_alive and gun_lock_enemy.is_spawned:
		dir = dir.slerp((gun_lock_pos - origin).normalized(), 0.65).normalized()
	dir = (dir + camera.global_basis.x * randf_range(-0.045, 0.045) + camera.global_basis.y * randf_range(-0.035, 0.035)).normalized()
	var proj := WeaponProjectile.new()
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node != null:
		parent_node.add_child(proj)
		proj.setup(WeaponProjectile.ProjKind.DISC, origin + dir * 0.9, dir * 48.0, self)
	_cam_pitch_kick += 0.012
	_trigger_weapon_punch(0.055, 0.075, Color(0.84, 0.86, 0.84), 0.92)
	weapon_sfx_requested.emit("disc_fire", -1.5, 1.28, 0.28)


func _fire_orbital_cannon() -> void:
	_weapon_fire_cd = 0.30
	var origin := camera.global_position
	var dir := (-camera.global_basis.z).normalized()
	if gun_lock_enemy != null and is_instance_valid(gun_lock_enemy) and gun_lock_enemy.is_alive and gun_lock_enemy.is_spawned:
		dir = (gun_lock_pos - origin).normalized()

	var space := get_world_3d().direct_space_state
	var end_pt := origin + dir * 185.0
	var q_wall := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q_wall.collide_with_areas = false
	q_wall.collide_with_bodies = true
	var wall_hit := space.intersect_ray(q_wall)
	if not wall_hit.is_empty():
		end_pt = wall_hit["position"]

	var seg_len := origin.distance_to(end_pt)
	var impact_pt := end_pt
	var hit_ids: Dictionary = {}
	var muzzle_d := clampf(seg_len * 0.34, 0.26, 0.85)
	var m_pos := _muzzle_pos(muzzle_d)
	_spawn_tracer(m_pos, end_pt, Color(1.0, 0.72, 0.28), 0.32, 0.16)
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var pt := e.get_aim_target_pos()
		var proj := (pt - origin).dot(dir)
		if proj > 0.3 and proj < seg_len:
			var closest := origin + dir * proj
			if closest.distance_to(pt) <= 2.15:
				hit_ids[e.get_instance_id()] = true
				impact_pt = closest
				var killed := e.take_damage(280.0, closest, dir * 32.0)
				notify_enemy_hit(killed, e.is_minor_enemy())

	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned or hit_ids.has(e.get_instance_id()):
			continue
		var d_blast := impact_pt.distance_to(e.get_aim_target_pos())
		if d_blast <= 8.5:
			var falloff := lerpf(1.0, 0.45, clampf(d_blast / 8.5, 0.0, 1.0))
			var bdir := (e.get_aim_target_pos() - impact_pt).normalized()
			var killed := e.take_damage(130.0 * falloff, impact_pt, bdir * 20.0)
			notify_enemy_hit(killed, e.is_minor_enemy())

	_spawn_fx_ring(impact_pt, Vector3.UP, Color(0.90, 0.84, 0.74), 0.38, 7.8)
	_trigger_world_impact(1.15, impact_pt)
	velocity += -dir * 8.5
	_cam_pitch_kick += 0.115
	_shake_trauma = clampf(_shake_trauma + 0.56, 0.0, 1.0)
	_trigger_weapon_punch(0.24, 0.38, Color(0.92, 0.88, 0.78), 2.1)
	weapon_sfx_requested.emit("rifle", 3.5, 0.62, 1.0)


func _fire_railgun_sniper() -> void:
	_weapon_fire_cd = 0.24
	var origin := camera.global_position
	var dir := (-camera.global_basis.z).normalized()
	if gun_lock_enemy != null and is_instance_valid(gun_lock_enemy) and gun_lock_enemy.is_alive and gun_lock_enemy.is_spawned:
		dir = (gun_lock_pos - origin).normalized()

	var space := get_world_3d().direct_space_state
	var end_pt := origin + dir * 165.0
	var q_wall := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q_wall.collide_with_areas = false
	q_wall.collide_with_bodies = true
	var wall_hit := space.intersect_ray(q_wall)
	if not wall_hit.is_empty():
		end_pt = wall_hit["position"]

	var seg_len := origin.distance_to(end_pt)
	var muzzle_d := clampf(seg_len * 0.34, 0.26, 0.85)
	var m_pos := _muzzle_pos(muzzle_d)
	_spawn_tracer(m_pos, end_pt, Color(0.32, 0.92, 1.0), 0.28, 0.135)
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var pt := e.get_aim_target_pos()
		var proj := (pt - origin).dot(dir)
		if proj > 0.3 and proj < seg_len:
			var closest := origin + dir * proj
			if closest.distance_to(pt) <= 2.0:
				var killed := e.take_damage(200.0, closest, dir * 26.0)
				notify_enemy_hit(killed, e.is_minor_enemy())

	_cam_pitch_kick += 0.095
	_shake_trauma = clampf(_shake_trauma + 0.44, 0.0, 1.0)
	_trigger_weapon_punch(0.21, 0.32, Color(0.48, 0.95, 1.0), 1.70)
	weapon_sfx_requested.emit("rifle", 3.2, 0.78, 1.0)


func _ensure_tracer_mesh() -> ArrayMesh:
	if _tracer_mesh != null:
		return _tracer_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(Vector3(-0.5, -0.5, 0.0))
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(Vector3(0.5, -0.5, 0.0))
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(0.5, 0.5, 0.0))
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(Vector3(-0.5, -0.5, 0.0))
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(0.5, 0.5, 0.0))
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(Vector3(-0.5, 0.5, 0.0))

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(Vector3(-0.5, 0.0, -0.5))
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(Vector3(0.5, 0.0, -0.5))
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(0.5, 0.0, 0.5))
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(Vector3(-0.5, 0.0, -0.5))
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(0.5, 0.0, 0.5))
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(Vector3(-0.5, 0.0, 0.5))

	_tracer_mesh = st.commit()
	return _tracer_mesh


func _place_tracer_ribbon(mi: MeshInstance3D, p0: Vector3, p1: Vector3, width: float) -> void:
	var diff := p1 - p0
	var dist := diff.length()
	if dist < 0.02:
		mi.visible = false
		return
	mi.visible = true
	var dir := diff / dist
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var side := dir.cross(up_ref).normalized()
	var up_v := side.cross(dir).normalized()
	mi.global_transform = Transform3D(Basis(dir * dist, up_v * width, side * width), (p0 + p1) * 0.5)


func _spawn_tracer(p0: Vector3, p1: Vector3, col: Color, dur: float, radius: float = 0.045) -> void:
	var dist := p0.distance_to(p1)
	if dist < 0.15:
		return
	if _tracers.size() > 28:
		return
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node == null:
		return
	var ribbon_w := clampf(radius * 1.48, 0.060, 0.22)
	var life := maxf(dur, 0.19) * 1.25
	var mat := ShaderMaterial.new()
	mat.shader = _tracer_shader
	var core_c := col.lerp(Color(1.0, 0.97, 0.86), 0.68)
	mat.set_shader_parameter(&"core_color", core_c)
	mat.set_shader_parameter(&"trail_color", col)
	mat.set_shader_parameter(&"progress", 0.0)
	mat.set_shader_parameter(&"beam_len", dist)
	mat.set_shader_parameter(&"pixel_density", 9.0 if radius > 0.10 else 11.5)
	mat.set_shader_parameter(&"seed_val", randf() * 97.0)

	var mi := MeshInstance3D.new()
	mi.mesh = _ensure_tracer_mesh()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(mi)
	_place_tracer_ribbon(mi, p0, p1, ribbon_w)
	_tracers.append({
		"node": mi,
		"mat": mat,
		"t": 0.0,
		"dur": life,
	})


func _update_tracers(delta: float) -> void:
	var i := _tracers.size() - 1
	while i >= 0:
		var item: Dictionary = _tracers[i]
		var node: MeshInstance3D = item["node"]
		var t: float = float(item["t"]) + delta
		var dur: float = float(item["dur"])
		item["t"] = t
		if not is_instance_valid(node) or t >= dur:
			if is_instance_valid(node):
				node.queue_free()
			_tracers.remove_at(i)
		else:
			var mat := item["mat"] as ShaderMaterial
			if mat != null:
				mat.set_shader_parameter(&"progress", clampf(t / maxf(dur, 0.01), 0.0, 1.0))
		i -= 1


func _clear_tracers() -> void:
	for item in _tracers:
		var node: MeshInstance3D = item["node"]
		if is_instance_valid(node):
			node.queue_free()
	_tracers.clear()

func _is_ceiling_blocked() -> bool:
	ray_ceiling.force_raycast_update()
	if ray_ceiling.is_colliding():
		return true
	var space := get_world_3d().direct_space_state
	var base_y := global_position.y + 0.45
	var top_y := global_position.y + stand_collider_height + 0.14
	var offsets: Array[Vector2] = [
		Vector2(0.36, 0.0),
		Vector2(-0.36, 0.0),
		Vector2(0.0, 0.36),
		Vector2(0.0, -0.36),
	]
	for off: Vector2 in offsets:
		var p0 := Vector3(global_position.x + off.x, base_y, global_position.z + off.y)
		var p1 := Vector3(global_position.x + off.x, top_y, global_position.z + off.y)
		var q := PhysicsRayQueryParameters3D.create(p0, p1, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		if not space.intersect_ray(q).is_empty():
			return true
	return false


func _get_slope_downhill_factor(dir: Vector3) -> float:
	if not is_on_floor():
		return 0.0
	var fn := get_floor_normal()
	var slope_vec := Vector3.DOWN - fn * Vector3.DOWN.dot(fn)
	if slope_vec.length() < 0.05:
		return 0.0
	var sh := Vector3(slope_vec.x, 0.0, slope_vec.z)
	if sh.length_squared() < 0.0001:
		return 0.0
	return maxf(0.0, dir.dot(sh.normalized())) * slope_vec.length()


func _spawn_parkour_particles(pos: Vector3, normal: Vector3, intensity: float = 0.55) -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms - _parkour_fx_last_ms < 55:
		return
	_parkour_fx_last_ms = now_ms
	var parent_n := get_parent()
	if parent_n == null:
		return
	if _parkour_fx_dust_mat == null:
		_parkour_fx_dust_mat = StandardMaterial3D.new()
		_parkour_fx_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_parkour_fx_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_parkour_fx_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_parkour_fx_dust_mat.albedo_color = Color(0.76, 0.78, 0.79, 0.42)
		_parkour_fx_dust_mat.albedo_texture = _make_soft_particle_tex()
		_parkour_fx_dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if _parkour_fx_chip_mat == null:
		_parkour_fx_chip_mat = StandardMaterial3D.new()
		_parkour_fx_chip_mat.albedo_color = Color(0.42, 0.44, 0.45)
		_parkour_fx_chip_mat.roughness = 0.92
	if _parkour_fx_quad == null:
		_parkour_fx_quad = QuadMesh.new()
		_parkour_fx_quad.size = Vector2(0.58, 0.58)
	if _parkour_fx_chip == null:
		_parkour_fx_chip = BoxMesh.new()
		_parkour_fx_chip.size = Vector3(0.08, 0.06, 0.10)

	var pwr := clampf(intensity, 0.30, 1.25)
	var count := clampi(int(round(3.0 + pwr * 5.0)), 4, 9)
	var n_dir := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	var tan_a := n_dir.cross(Vector3.RIGHT if absf(n_dir.dot(Vector3.RIGHT)) < 0.85 else Vector3.FORWARD).normalized()
	var tan_b := n_dir.cross(tan_a).normalized()
	for i in range(count):
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.4, 0.4)
		var rad_dir := (tan_a * cos(ang) + tan_b * sin(ang)).normalized()
		var is_chip := (i % 2 == 0)
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_chip:
			mi.mesh = _parkour_fx_chip
			mi.material_override = _parkour_fx_chip_mat
			mi.scale = Vector3.ONE * randf_range(0.7, 1.3) * clampf(pwr, 0.7, 1.25)
		else:
			mi.mesh = _parkour_fx_quad
			mi.material_override = _parkour_fx_dust_mat
			mi.scale = Vector3.ONE * randf_range(0.7, 1.35) * clampf(pwr, 0.65, 1.25)
		parent_n.add_child(mi)
		mi.global_position = pos + rad_dir * randf_range(0.18, 0.55) + n_dir * randf_range(0.06, 0.24)
		var v := rad_dir * randf_range(2.0, 5.2) * pwr + n_dir * randf_range(0.8, 3.2) * pwr
		_fx_particles.append({
			"node": mi,
			"vel": v,
			"spin": Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)) if is_chip else Vector3.ZERO,
			"t": 0.0,
			"dur": randf_range(0.22, 0.40),
			"grav": 14.0 if is_chip else -0.6,
		})


func _trigger_kinetic_feedback(label: String, speed_bonus: float, intensity: float) -> void:
	kinetic_event.emit(label, speed_bonus, intensity, global_position)
	var burst_n := _wall_normal if (_is_wallrunning and _wall_normal.length_squared() > 0.1) else Vector3.UP
	var burst_p := global_position + Vector3(0.0, 0.25, 0.0)
	if _is_wallrunning and _wall_normal.length_squared() > 0.1:
		burst_p = global_position + Vector3(0.0, 0.85, 0.0) - _wall_normal * 0.45
	_spawn_parkour_particles(burst_p, burst_n, intensity)
	if intensity >= 0.28:
		accel_burst = clampf(maxf(accel_burst, intensity * 0.85), 0.0, 1.35)
		_fov_impulse = clampf(_fov_impulse + intensity * 5.2, 0.0, 10.5)
	_shake_trauma = clampf(_shake_trauma + intensity * 0.22, 0.0, 1.0)


func _trigger_world_impact(strength: float, world_pos: Vector3) -> void:
	_spawn_parkour_particles(world_pos + Vector3(0.0, 0.18, 0.0), Vector3.UP, strength)


func _update_collider_height(delta: float) -> void:
	var target_h := slide_collider_height if _is_sliding else stand_collider_height
	_current_col_height = lerpf(_current_col_height, target_h, clampf(16.0 * delta, 0.0, 1.0))
	var cap := collider.shape as CapsuleShape3D
	if cap != null:
		cap.height = _current_col_height
		collider.position.y = _current_col_height * 0.5


func _update_state_enum() -> void:
	if _active_rail != null:
		state = MoveState.RAIL_GRIND
	elif grapple_mode == GrappleMode.PULL:
		state = MoveState.GRAPPLE_PULL
	elif grapple_mode == GrappleMode.TETHER:
		state = MoveState.GRAPPLE_TETHER
	elif _is_vaulting:
		state = MoveState.VAULTING
	elif _is_wallrunning:
		state = MoveState.WALL_RUN
	elif _is_sliding:
		state = MoveState.SLIDING
	elif not is_on_floor():
		state = MoveState.SLAM_DIVE if _is_slamming else MoveState.AIRBORNE
	elif horiz_speed < 0.8:
		state = MoveState.IDLE
	elif horiz_speed < flow_threshold:
		state = MoveState.HEAVY_ACCEL
	else:
		state = MoveState.FLOW_RUN


func _update_displayed_speed(delta: float) -> void:
	var raw := minf(Vector2(velocity.x, velocity.z).length(), _effective_speed_cap())
	if grapple_mode == GrappleMode.TETHER:
		_speed_display_blend = 0.35
		var carry := minf(_grapple_carry_speed(_grapple_entry_speed), _effective_speed_cap())
		horiz_speed = move_toward(horiz_speed, carry, 42.0 * delta)
	elif _speed_display_blend > 0.0:
		_speed_display_blend = maxf(0.0, _speed_display_blend - delta)
		horiz_speed = move_toward(horiz_speed, raw, 60.0 * delta)
		if _speed_display_blend <= 0.0 or absf(horiz_speed - raw) < 0.05:
			_speed_display_blend = 0.0
			horiz_speed = raw
	else:
		horiz_speed = raw


func _update_telemetry_and_visuals(delta: float) -> void:
	_update_displayed_speed(delta)
	var sustained_speed := minf(horiz_speed, minf(_speed_window_a, _speed_window_b))
	_speed_window_b = _speed_window_a
	_speed_window_a = horiz_speed

	peak_speed = maxf(peak_speed, sustained_speed)
	if course_active:
		course_peak_speed = maxf(course_peak_speed, sustained_speed)

	var vert_rush := maxf(0.0, absf(velocity.y) - 10.0) * 0.78
	var effective_vis_speed := maxf(horiz_speed, vert_rush)
	var target_sn := clampf(effective_vis_speed / 16.5, 0.0, 1.5)
	speed_norm = lerpf(speed_norm, target_sn, clampf(12.5 * delta, 0.0, 1.0))

	var speed_gain := maxf(0.0, horiz_speed - _prev_horiz_speed)
	var vert_gain := maxf(0.0, absf(velocity.y) - _prev_abs_vy)
	var gain_drive := clampf(speed_gain * 0.19 + vert_gain * 0.10, 0.0, 1.2)
	if gain_drive > 0.05:
		accel_burst = clampf(maxf(accel_burst, gain_drive) + gain_drive * 0.36, 0.0, 1.4)
		_fov_impulse = clampf(_fov_impulse + gain_drive * 7.8, 0.0, 12.5)
	accel_burst = maxf(0.0, accel_burst - delta * 2.1)
	_fov_impulse = lerpf(_fov_impulse, 0.0, clampf(5.8 * delta, 0.0, 1.0))
	_prev_horiz_speed = horiz_speed
	_prev_abs_vy = absf(velocity.y)

	var moving_heavy := 1.0 if (is_on_floor() and horiz_speed > 0.6 and horiz_speed < flow_threshold and not _is_sliding) else 0.0
	var heavy_curve := moving_heavy * (1.0 - smoothstep(flow_threshold * 0.5, flow_threshold * 1.05, horiz_speed))
	heavy_factor = lerpf(heavy_factor, heavy_curve, clampf(7.5 * delta, 0.0, 1.0))

	var target_flow := smoothstep(flow_threshold * 0.82, overdrive_threshold * 0.9, effective_vis_speed)
	flow_factor = lerpf(flow_factor, target_flow, clampf(8.0 * delta, 0.0, 1.0))

	var grounded_slide := (_is_sliding and is_on_floor())
	if grounded_slide:
		slide_factor = lerpf(slide_factor, 1.0, clampf(16.0 * delta, 0.0, 1.0))
	else:
		slide_factor = 0.0 if not is_on_floor() else lerpf(slide_factor, 0.0, clampf(24.0 * delta, 0.0, 1.0))
	rail_factor = lerpf(rail_factor, 1.0 if _active_rail != null else 0.0, clampf(14.0 * delta, 0.0, 1.0))
	var target_slam := clampf((-velocity.y) / 34.0, 0.45, 1.35) if (_is_slamming and not is_on_floor()) else 0.0
	slam_factor = lerpf(slam_factor, target_slam, clampf(14.0 * delta, 0.0, 1.0))
	wall_side = lerpf(wall_side, float(_wall_side_int), clampf(12.0 * delta, 0.0, 1.0))

	_history_accum += delta
	if _history_accum >= 0.033:
		_history_accum = 0.0
		if speed_history.size() >= 60:
			speed_history.remove_at(0)
		speed_history.append(horiz_speed)

	if _world_impact_progress < 1.0:
		_world_impact_progress = minf(1.0, _world_impact_progress + delta / 0.85)
		RenderingServer.global_shader_parameter_set(&"impact_progress", _world_impact_progress)

	RenderingServer.global_shader_parameter_set(&"player_world_pos", global_position)
	RenderingServer.global_shader_parameter_set(&"player_velocity", velocity)
	RenderingServer.global_shader_parameter_set(&"player_speed_norm", speed_norm)

	_update_camera_rig(delta)
	_update_weapon_rig(delta)
	if _kick_anim_t > 0.0:
		_kick_anim_t = maxf(0.0, _kick_anim_t - delta)
	_update_grapple_visuals()


func _throw_active_weapon() -> void:
	if perks.is_empty() or camera == null:
		return
	if dash_slowmo_active:
		_cancel_side_dash_slowmo()
	active_perk_index = clampi(active_perk_index, 0, perks.size() - 1)
	var p_type: int = int(perks[active_perk_index]["type"])
	var g_name := get_gun_name(p_type)
	var path: String = str(_weapon_model_paths.get(p_type, ""))
	var sc: float = float(_weapon_model_scales.get(p_type, 0.62))
	var fwd := (-camera.global_basis.z).normalized()
	var start_xf := _weapon_rig.global_transform if _weapon_rig != null else Transform3D(camera.global_basis, camera.global_position + fwd * 0.6)
	start_xf.origin += fwd * 0.35

	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node != null and not path.is_empty():
		var thrown := THROWN_WEAPON_SCRIPT.new() as RigidBody3D
		parent_node.add_child(thrown)
		var throw_vel := velocity * 0.55 + fwd * 30.0 + Vector3(0.0, 4.2, 0.0)
		var spin_vel := camera.global_basis.x * -15.5 + camera.global_basis.z * 6.5
		thrown.call(&"setup", path, sc, start_xf, throw_vel, spin_vel, self)

	_consume_active_perk()
	_wpn_throw_anim = 0.22
	_wpn_equip_dip = 0.26
	_cam_pitch_kick -= 0.022
	weapon_sfx_requested.emit("weapon_switch", 0.5, 1.32, 0.15)
	kinetic_event.emit("THREW " + g_name, 0.0, 0.42, global_position)


func _trigger_melee_kick() -> void:
	if _kick_cd > 0.0 or camera == null or is_in_start_room():
		return
	if dash_slowmo_active:
		_cancel_side_dash_slowmo()
	_kick_cd = 0.44
	_kick_anim_t = 0.28
	_kick_hitbox_timer = 0.11
	_kick_hit_done = false
	_kick_launch_speed = maxf(velocity.length(), maxf(horiz_speed, _recent_horiz_vel.length()))
	_cam_pitch_kick -= 0.048
	_wpn_equip_dip = maxf(_wpn_equip_dip, 0.16)
	weapon_sfx_requested.emit("weapon_switch", 1.5, 0.68, 0.38)
	_check_kick_hit()


func _check_kick_hit() -> void:
	if camera == null:
		return
	var origin := camera.global_position
	var fwd := (-camera.global_basis.z).normalized()
	var cos_cone := cos(deg_to_rad(44.0))
	var hit_list: Array[KineticEnemy] = []

	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var pt := e.get_aim_target_pos()
		var to_e := pt - origin
		var dist := to_e.length()
		if dist > 5.4:
			continue
		if dist <= 2.6 or fwd.dot(to_e / maxf(dist, 0.001)) >= cos_cone:
			hit_list.append(e)

	if hit_list.is_empty():
		_check_wall_kickoff(origin, fwd)
		return

	_kick_hit_done = true
	_kick_hitbox_timer = 0.0
	_recharge_air_jump()
	heal_player(20.0)
	var spd := maxf(_kick_launch_speed, velocity.length())
	var kick_dmg := 38.0 + spd * 3.6
	var enemy_kb := fwd * (22.0 + spd * 1.15) + Vector3(0.0, 8.5, 0.0)
	var impact_pos := origin + fwd * 2.2

	for e in hit_list:
		var pt := e.get_aim_target_pos()
		impact_pos = pt
		var killed := e.take_damage(kick_dmg, pt, enemy_kb)
		notify_enemy_hit(killed, e.is_minor_enemy())

	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	_just_launched = true
	floor_snap_length = 0.0

	var recoil_spd := clampf(16.0 + spd * 0.45, 16.5, 34.0)
	var recoil_vec := (-fwd) * recoil_spd
	recoil_vec.y = clampf(maxf(recoil_vec.y + 6.8, 7.8), 7.8, 22.0)
	velocity = recoil_vec
	var new_h := _surf_vel(velocity).length()
	if new_h > max_hard_speed:
		speed_cap_override = minf(maxf(speed_cap_override, new_h), perk_max_speed)
	_recent_horiz_vel = _surf_vel(velocity)
	_recent_horiz_timer = 0.25

	_shake_trauma = clampf(_shake_trauma + 0.58, 0.0, 1.0)
	_cam_pitch_kick += 0.095
	_spawn_parkour_particles(impact_pos, -fwd, 0.95)
	weapon_sfx_requested.emit("shotgun", 2.5, 0.72, 1.0)
	kinetic_event.emit("VELOCITY KICK! %d DMG" % int(round(kick_dmg)), 0.0, 0.92, impact_pos)


func _check_wall_kickoff(origin: Vector3, fwd: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var right := camera.global_basis.x
	var up_v := camera.global_basis.y
	var chest := global_position + Vector3(0.0, 0.92, 0.0)
	var probes := [
		[origin, fwd],
		[chest, fwd],
		[origin, (fwd + right * 0.28).normalized()],
		[origin, (fwd - right * 0.28).normalized()],
		[origin, (fwd - up_v * 0.28).normalized()],
	]
	var best_hit: Dictionary = {}
	var best_dist: float = 3.5
	for pr in probes:
		var p_start: Vector3 = pr[0]
		var p_dir: Vector3 = pr[1]
		var q := PhysicsRayQueryParameters3D.create(p_start, p_start + p_dir * 3.5, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var res := space.intersect_ray(q)
		if res.is_empty():
			continue
		var hn: Vector3 = res["normal"]
		if is_on_floor() and hn.y > 0.72:
			continue
		var d := p_start.distance_to(res["position"] as Vector3)
		if d < best_dist:
			best_dist = d
			best_hit = res

	if best_hit.is_empty():
		return

	_kick_hit_done = true
	_kick_hitbox_timer = 0.0
	var hit_pos: Vector3 = best_hit["position"]
	var wn: Vector3 = (best_hit["normal"] as Vector3).normalized()

	if _active_rail != null:
		_detach_rail()
	_end_wallrun()
	_release_grapple()
	_is_sliding = false
	_is_slamming = false
	_was_slamming = false
	great_stomp_active = false
	_great_stomp_stored_speed = 0.0
	_slam_time = 0.0
	_slam_locked_until_release = Input.is_action_pressed("slide")
	_just_launched = true
	floor_snap_length = 0.0
	_last_wall_normal = wn
	_wall_regrab_timer = wall_regrab_cooldown

	var spd := maxf(_kick_launch_speed, velocity.length())
	var launch_dir := (wn * 0.58 + (-fwd) * 0.42).normalized()
	var launch_spd := clampf(maxf(spd * 1.05 + 3.5, 18.0), 18.0, _effective_speed_cap())
	var out_vel := launch_dir * launch_spd
	out_vel.y = clampf(maxf(out_vel.y + 5.6, 9.6), 9.6, 20.5)
	velocity = out_vel
	var new_h := _surf_vel(velocity).length()
	if new_h > max_hard_speed:
		speed_cap_override = minf(maxf(speed_cap_override, new_h), perk_max_speed)
	_recent_horiz_vel = _surf_vel(velocity)
	_recent_horiz_timer = 0.25

	bounce_chain += 1
	max_bounce_chain = maxi(max_bounce_chain, bounce_chain)
	course_max_chain = maxi(course_max_chain, bounce_chain)
	_chain_reset_timer = 0.0

	_shake_trauma = clampf(_shake_trauma + 0.42, 0.0, 1.0)
	_cam_pitch_kick += 0.072
	_spawn_dust_burst(hit_pos + wn * 0.12, wn, 10, 0.95)
	weapon_sfx_requested.emit("shotgun", 0.5, 0.88, 0.72)
	kinetic_event.emit("WALL KICKOFF x%d" % bounce_chain, 0.0, 0.72, hit_pos)


func _update_weapon_rig(delta: float) -> void:
	if _weapon_rig == null:
		return

	var target_type := -1
	if not perks.is_empty():
		var idx := clampi(active_perk_index, 0, perks.size() - 1)
		if bool(perks[idx]["gun_drawn"]):
			target_type = int(perks[idx]["type"])

	if target_type != _active_weapon_visual_type:
		_active_weapon_visual_type = target_type
		_wpn_equip_dip = maxf(_wpn_equip_dip, 0.30)

	if _wpn_throw_anim > 0.0:
		_wpn_throw_anim = maxf(0.0, _wpn_throw_anim - delta)

	_wpn_kick_z = lerpf(_wpn_kick_z, 0.0, clampf(16.0 * delta, 0.0, 1.0))
	_wpn_kick_pitch = lerpf(_wpn_kick_pitch, 0.0, clampf(14.0 * delta, 0.0, 1.0))
	_wpn_kick_roll = lerpf(_wpn_kick_roll, 0.0, clampf(12.0 * delta, 0.0, 1.0))
	_wpn_equip_dip = lerpf(_wpn_equip_dip, 0.0, clampf(11.0 * delta, 0.0, 1.0))
	_wpn_sway_x = lerpf(_wpn_sway_x, 0.0, clampf(10.0 * delta, 0.0, 1.0))
	_wpn_sway_y = lerpf(_wpn_sway_y, 0.0, clampf(10.0 * delta, 0.0, 1.0))

	_weapon_rig.visible = (target_type >= 0)
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)
		if _muzzle_flash_timer <= 0.0 and _muzzle_light != null:
			_muzzle_light.visible = false

	if _weapon_25d_sprite == null:
		return
	if target_type < 0:
		_weapon_25d_sprite.visible = false
		if _weapon_25d_flash != null:
			_weapon_25d_flash.visible = false
		return

	var tex_set: Dictionary = _weapon_25d_textures.get(target_type, {})
	var base_tex := tex_set.get("idle", null) as Texture2D
	if reload_active:
		var r_tex := tex_set.get("reload", null) as Texture2D
		if r_tex != null:
			base_tex = r_tex
	elif _muzzle_flash_timer > 0.0 or _wpn_kick_z > 0.035:
		var k_tex := tex_set.get("recoil", null) as Texture2D
		if k_tex != null:
			base_tex = k_tex
	if base_tex == null:
		_weapon_25d_sprite.visible = false
		return

	var vp_sz := get_viewport().get_visible_rect().size
	var px_scale := maxf(2.0, roundf(vp_sz.y / 305.0))
	if target_type == PerkType.KINETIC_RICOCHET:
		px_scale *= 0.96

	var run_bob_x := sin(_bob_phase) * 26.0 if horiz_speed > 1.2 and is_on_floor() else 0.0
	var run_bob_y := absf(cos(_bob_phase)) * 18.0 if horiz_speed > 1.2 and is_on_floor() else 0.0

	var rel_x := 0.0
	var rel_y := 0.0
	var rel_rot := 0.0
	if reload_active and reload_step_idx < reload_steps.size():
		var cur_step: String = reload_steps[reload_step_idx]
		rel_rot = deg_to_rad(8.0)
		match cur_step:
			"DOWN":
				rel_y = reload_step_progress * 68.0
			"UP":
				rel_y = -reload_step_progress * 52.0
			"LEFT":
				rel_x = -reload_step_progress * 74.0
				rel_rot = deg_to_rad(-10.0 * reload_step_progress)
			"RIGHT":
				rel_x = reload_step_progress * 74.0
				rel_rot = deg_to_rad(10.0 * reload_step_progress)

	var throw_t := clampf(_wpn_throw_anim / 0.22, 0.0, 1.0)
	var throw_y := -sin(throw_t * PI) * 180.0
	var throw_rot := sin(throw_t * PI) * 0.48

	var slide_tilt := deg_to_rad(-11.0) if _is_sliding else 0.0
	var wind_vib := smoothstep(0.45, 1.15, speed_norm) * 3.6
	var vib_x := sin(_bob_phase * 5.0 + float(Time.get_ticks_msec()) * 0.055) * wind_vib
	var vib_y := cos(_bob_phase * 4.0 + float(Time.get_ticks_msec()) * 0.048) * wind_vib

	var h_px := float(base_tex.get_height())
	var dip_y := _wpn_equip_dip * 420.0 + _wpn_kick_z * 280.0
	var base_x := vp_sz.x * 0.50 + _wpn_sway_x * 620.0 + run_bob_x + rel_x + vib_x
	var base_y := vp_sz.y + 18.0 - (h_px * px_scale * 0.5) + _wpn_sway_y * 420.0 + run_bob_y + dip_y + rel_y + vib_y + throw_y

	_weapon_25d_sprite.texture = base_tex
	_weapon_25d_sprite.scale = Vector2(px_scale, px_scale)
	_weapon_25d_sprite.position = Vector2(roundf(base_x), roundf(base_y))
	_weapon_25d_sprite.rotation = slide_tilt - _cam_roll * 0.52 + rel_rot + throw_rot + _wpn_kick_roll * 0.35
	_weapon_25d_sprite.modulate = Color(1.26, 1.18, 1.05, 1.0) if _muzzle_flash_timer > 0.0 else Color(0.94, 0.94, 0.95, 1.0)
	_weapon_25d_sprite.visible = true

	if _weapon_25d_flash != null:
		var f_tex := tex_set.get("flash", null) as Texture2D
		if _muzzle_flash_timer > 0.0 and f_tex != null:
			_weapon_25d_flash.texture = f_tex
			_weapon_25d_flash.scale = Vector2(px_scale, px_scale)
			var fh := float(f_tex.get_height()) * px_scale
			_weapon_25d_flash.position = Vector2(roundf(base_x), roundf(base_y - h_px * px_scale * 0.48 - fh * 0.08))
			_weapon_25d_flash.rotation = _weapon_25d_sprite.rotation
			_weapon_25d_flash.modulate = Color(1.25, 1.16, 0.96, 0.96)
			_weapon_25d_flash.visible = true
		else:
			_weapon_25d_flash.visible = false

	_weapon_rig.position = Vector3(0.06, -0.22, -0.58)
	_weapon_rig.rotation = Vector3.ZERO


func _update_camera_rig(delta: float) -> void:
	var target_eye := slide_eye_height if _is_sliding else stand_eye_height
	_current_eye_height = lerpf(_current_eye_height, target_eye, clampf(16.5 * delta, 0.0, 1.0))

	var spring_k := 148.0
	var spring_d := 17.5
	var spring_acc := -spring_k * _cam_land_dip - spring_d * _cam_land_vel
	_cam_land_vel += spring_acc * delta
	_cam_land_dip = clampf(_cam_land_dip + _cam_land_vel * delta, -0.38, 0.24)

	var bob_y := 0.0
	var bob_roll := 0.0
	if is_on_floor() and not _is_sliding and _active_rail == null and grapple_mode == GrappleMode.NONE and horiz_speed > 0.8:
		var freq := lerpf(9.2, 16.8, clampf(horiz_speed / 15.0, 0.0, 1.0))
		_bob_phase += delta * freq
		var glide := 1.0 - 0.58 * smoothstep(13.0, 28.0, horiz_speed)
		var bob_amp := lerpf(0.072, 0.025, flow_factor) * clampf(horiz_speed / 4.5, 0.0, 1.0) * glide
		bob_y = sin(_bob_phase * 2.0) * bob_amp
		bob_roll = cos(_bob_phase) * lerpf(0.024, 0.010, flow_factor) * glide

		var step_idx := int(floor(_bob_phase / PI))
		if step_idx > _last_step_index and horiz_speed > 1.3:
			_last_step_index = step_idx
			footstep_triggered.emit(clampf(horiz_speed / 11.0, 0.42, 1.0), false)
	else:
		_bob_phase = 0.0
		_last_step_index = 0

	var local_vel := global_basis.inverse() * velocity
	var strafe_roll := clampf(-local_vel.x * 0.0066, -0.092, 0.092)
	var target_roll := strafe_roll + bob_roll

	if _active_rail != null:
		target_roll = _rail_bank_roll * 1.18 + rail_lean * deg_to_rad(8.0)
	elif _is_wallrunning:
		target_roll = -float(_wall_side_int) * deg_to_rad(15.5)
	elif _is_sliding:
		target_roll += deg_to_rad(5.2) * (1.0 if local_vel.x >= 0.0 else -1.0)

	_cam_roll = lerpf(_cam_roll, target_roll, clampf(12.5 * delta, 0.0, 1.0))

	_cam_pitch_kick = lerpf(_cam_pitch_kick, 0.0, clampf(10.5 * delta, 0.0, 1.0))
	var heavy_lunge_pitch := -heavy_factor * 0.020

	_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.2)
	var shake_mag := _shake_trauma * _shake_trauma * 0.020
	var shake_x := randf_range(-shake_mag, shake_mag)
	var shake_y := randf_range(-shake_mag, shake_mag)

	_cam_speed_smooth = lerpf(_cam_speed_smooth, horiz_speed, clampf(9.2 * delta, 0.0, 1.0))
	var rush := smoothstep(9.5, 26.0, _cam_speed_smooth)
	_cam_wind_phase += delta * (11.0 + rush * 18.0)
	var wind_x := sin(_cam_wind_phase) * 0.0042 * rush
	var wind_y := sin(_cam_wind_phase * 1.37 + 1.3) * 0.0036 * rush
	var lean_target := clampf(local_vel.x * 0.0052, -0.088, 0.088)
	_cam_lean_x = lerpf(_cam_lean_x, lean_target, clampf(8.8 * delta, 0.0, 1.0))

	head.position = Vector3(shake_x + wind_x + _cam_lean_x, _current_eye_height + _cam_land_dip + bob_y + shake_y + wind_y, 0.0)
	camera.rotation = Vector3(
		clampf(_pitch + _cam_pitch_kick + heavy_lunge_pitch, deg_to_rad(-89.0), deg_to_rad(89.0)),
		0.0,
		_cam_roll
	)

	var speed_fov_t := smoothstep(4.0, 19.0, _cam_speed_smooth) * 0.72 + smoothstep(17.0, 38.0, _cam_speed_smooth) * 0.28
	var target_fov := lerpf(base_fov, max_fov, speed_fov_t) + _fov_impulse * 0.90
	if _is_sliding:
		target_fov += 7.5
	elif _active_rail != null:
		target_fov += 5.5
	elif _is_slamming and not is_on_floor():
		target_fov += 9.0 + clampf(_slam_time * 9.0, 0.0, 6.5)
	elif velocity.y > 10.5:
		target_fov += clampf((velocity.y - 10.5) * 0.48, 0.0, 11.0)
	elif _is_wallrunning:
		target_fov += 5.5 - wall_cap_drag * 3.5
	camera.fov = lerpf(camera.fov, clampf(target_fov, 76.0, 125.0), clampf(10.5 * delta, 0.0, 1.0))
