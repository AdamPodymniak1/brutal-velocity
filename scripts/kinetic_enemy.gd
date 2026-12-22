@tool
class_name KineticEnemy
extends CharacterBody3D


const ENEMY_RAGDOLL_SCRIPT := preload("res://scripts/enemy_ragdoll.gd")
const SPAWN_FX_SHADER: Shader = preload("res://shaders/enemy_spawn_25d.gdshader")
const SHIELD_AURA_SHADER: Shader = preload("res://shaders/shield_aura_25d.gdshader")


enum EnemyType {
	STRIKER,
	LASER_MONOLITH,
	SWARM_HIVE,
	SEEKER_BOMB,
	AEGIS_PYLON,
	INTERCEPTOR,
	SWARM_MITE,
	HOLLOW_ORB,
	CINDER_SKULL,
}

enum AIState {
	IDLE,
	REPOSITION,
	AIMING,
	LOCKED,
	COOLDOWN,
	DEAD,
}

@export_enum("Shock Wraith (Skirmisher)", "Laser Monolith (Sweeping Beam)", "Swarm Hive (Mite Spawner)", "Seeker Bomb (Tracking Exploder)", "Aegis Pylon (Shield Relay)", "Phase Stalker (Blink Flanker)", "Swarm Mite (1-Tap Chaser)", "Hollow Orb (Bullet-Hell Fodder)", "Cinder Skull (Cross-Salvo Fodder)") var enemy_type: int = 0:
	set(v):
		enemy_type = clampi(v, 0, 8)
		if is_inside_tree():
			_rebuild_visuals()

@export var arena_id: String = ""
@export var wave_index: int = 0
@export var patrol_radius: float = 8.5
@export var vertical_range: float = 0.0
@export var respawn_on_death_sec: float = 0.0
@export var spawn_on_arena_enter: bool = false

var max_hp: float = 85.0
var hp: float = 85.0
var is_alive: bool = true
var is_spawned: bool = true
var parent_hive: KineticEnemy = null

var _state: AIState = AIState.IDLE
var _home_pos: Vector3 = Vector3.ZERO
var _move_target: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _aim_dir: Vector3 = Vector3.FORWARD
var _burst_left: int = 0
var _burst_cd: float = 0.0
var _burst_step: int = 0
var _hit_flash: float = 0.0
var _respawn_timer: float = 0.0
var _hover_t: float = 0.0
var _patrol_clock: float = 0.0
var _patrol_phase: float = 0.0
var _patrol_dir_sign: float = 1.0
var _perch_index: int = 0
var _spawn_order_slot: int = 0
var _spawn_delay: float = 0.0
var _spawn_anim_t: float = 0.0
var _spawn_snap_done: bool = false
var _spawn_audio_done: bool = false
var _spawn_fx_root: Node3D
var _spawn_rift_mat: ShaderMaterial
var _spawn_sigil_mat: ShaderMaterial

var _bomb_fuse_active: bool = false
var _bomb_fuse_t: float = 0.0
var _bomb_beep_cd: float = 0.0
var _bomb_stun_timer: float = 0.0
var _bomb_self_detonated: bool = false
var _bomb_ring_root: Node3D
var _bomb_outer_ring: MeshInstance3D
var _bomb_inner_ring: MeshInstance3D
var _bomb_outer_mat: StandardMaterial3D
var _bomb_inner_mat: StandardMaterial3D
var _bomb_sphere_mesh: MeshInstance3D
var _bomb_sphere_mat: StandardMaterial3D

var _hive_spawn_cd: float = 1.8
var _hive_telegraph_t: float = 0.0
var _spawned_mites: Array[KineticEnemy] = []

var _pylon_scan_cd: float = 0.0
var _pylon_ring_cd: float = 4.2
var _shielded_allies: Array[KineticEnemy] = []
var _shielded_by: Array[KineticEnemy] = []
var _shield_flash_t: float = 0.0
var _shield_aura_mesh: MeshInstance3D
var _shield_aura_mat: ShaderMaterial
var _tether_root: Node3D
var _tether_meshes: Array[MeshInstance3D] = []
var _tether_mats: Array[ShaderMaterial] = []

var _laser_sweep_hit_cd: float = 0.0
var _laser_spark_cd: float = 0.0
var _laser_warn_chirp_done: bool = false
var _laser_flare_mesh: MeshInstance3D
var _laser_flare_mat: StandardMaterial3D

var _interceptor_dash_timer: float = 0.0
var _interceptor_mine_cd: float = 0.0
var _interceptor_hit_this_dash: bool = false

var _charge_duration: float = 0.85
var _lock_duration: float = 0.18
var _track_rate_rad: float = 1.55
var _shot_damage: float = 22.0
var _aggro_range: float = 155.0
var _move_speed: float = 12.0
var _burst_count: int = 1
var _cooldown_duration: float = 1.15
var _base_color: Color = Color(0.86, 0.40, 0.22)

var _player: PlayerController
var _visual_root: Node3D
var _sprite: Sprite3D
var _enemy_sprites: Dictionary = {}
var _sprite_height_m: float = 2.95
var _sprite_ref_px: float = 104.0
var _anim_clock: float = 0.0
var _death_clock: float = 0.0
var _death_active: bool = false
var _corpse_vel_y: float = 0.0
var _corpse_grounded: bool = false
var _laser_root: Node3D
var _laser_mesh: MeshInstance3D
var _laser_mat: StandardMaterial3D
var _shot_fx_timer: float = 0.0
var _shot_fx_mesh: MeshInstance3D
var _shot_fx_mat: StandardMaterial3D

static var _tether_ribbon_mesh: ArrayMesh = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	_home_pos = global_position
	_apply_archetype_stats()
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		add_to_group(&"kinetic_enemies")
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		_reset_internal_state()


func is_minor_enemy() -> bool:
	return enemy_type == EnemyType.SWARM_MITE


func is_shielded() -> bool:
	var i := _shielded_by.size() - 1
	while i >= 0:
		var p := _shielded_by[i]
		if p == null or not is_instance_valid(p) or not p.is_alive or not p.is_spawned:
			_shielded_by.remove_at(i)
		i -= 1
	return not _shielded_by.is_empty()


func set_shielded_by(pylon: KineticEnemy) -> void:
	if pylon == null or enemy_type == EnemyType.AEGIS_PYLON or enemy_type == EnemyType.SWARM_MITE:
		return
	if not _shielded_by.has(pylon):
		_shielded_by.append(pylon)
	_update_shield_aura_visibility()


func clear_shield_from(pylon: KineticEnemy) -> void:
	var had := _shielded_by.has(pylon)
	_shielded_by.erase(pylon)
	_update_shield_aura_visibility()
	if had and not is_shielded() and is_alive and is_spawned and _player != null and is_instance_valid(_player):
		var cpos := get_aim_target_pos()
		_player._spawn_fx_ring(cpos, Vector3.UP, Color(0.28, 0.92, 1.0), 0.24, 3.8)
		_player._spawn_fx_spark_burst(cpos, Color(0.28, 0.92, 1.0), 8, 12.5, 0.10, 0.34, 0.65)
		KineticAudio.play_world_3d("metal_clank_02", cpos, -3.5, 1.35, 0.08, 18.0, 130.0, KineticAudio.BUS_WORLD)


func _update_shield_aura_visibility() -> void:
	if _shield_aura_mesh != null:
		_shield_aura_mesh.visible = is_alive and is_spawned and is_shielded()


func _apply_archetype_stats() -> void:
	match enemy_type:
		EnemyType.LASER_MONOLITH:
			max_hp = 140.0
			_charge_duration = 1.35
			_lock_duration = 0.85
			_track_rate_rad = 0.92
			_shot_damage = 32.0
			_aggro_range = 185.0
			_move_speed = 0.0
			_burst_count = 1
			_cooldown_duration = 3.60
			_base_color = Color(0.96, 0.72, 0.24)
		EnemyType.SWARM_HIVE:
			max_hp = 175.0
			_charge_duration = 0.55
			_lock_duration = 0.15
			_track_rate_rad = 1.2
			_shot_damage = 14.0
			_aggro_range = 175.0
			_move_speed = 0.0
			_burst_count = 3
			_cooldown_duration = 4.0
			_base_color = Color(0.72, 0.36, 0.90)
		EnemyType.SEEKER_BOMB:
			max_hp = 95.0
			_charge_duration = 0.78
			_lock_duration = 0.10
			_track_rate_rad = 5.2
			_shot_damage = 30.0
			_aggro_range = 190.0
			_move_speed = 14.2
			_burst_count = 1
			_cooldown_duration = 0.60
			_base_color = Color(0.96, 0.24, 0.18)
		EnemyType.AEGIS_PYLON:
			max_hp = 340.0
			_charge_duration = 0.90
			_lock_duration = 0.20
			_track_rate_rad = 1.0
			_shot_damage = 20.0
			_aggro_range = 190.0
			_move_speed = 0.0
			_burst_count = 1
			_cooldown_duration = 5.4
			_base_color = Color(0.28, 0.88, 0.96)
		EnemyType.INTERCEPTOR:
			max_hp = 110.0
			_charge_duration = 0.62
			_lock_duration = 0.46
			_track_rate_rad = 2.60
			_shot_damage = 22.0
			_aggro_range = 170.0
			_move_speed = 15.5
			_burst_count = 1
			_cooldown_duration = 1.15
			_base_color = Color(0.32, 0.74, 0.86)
		EnemyType.SWARM_MITE:
			max_hp = 18.0
			_charge_duration = 0.10
			_lock_duration = 0.05
			_track_rate_rad = 8.0
			_shot_damage = 9.0
			_aggro_range = 210.0
			_move_speed = 19.5
			_burst_count = 1
			_cooldown_duration = 0.20
			_base_color = Color(0.84, 0.34, 0.98)
		EnemyType.HOLLOW_ORB:
			max_hp = 38.0
			_charge_duration = 0.58
			_lock_duration = 0.14
			_track_rate_rad = 1.95
			_shot_damage = 12.0
			_aggro_range = 160.0
			_move_speed = 8.8
			_burst_count = 1
			_cooldown_duration = 1.55
			_base_color = Color(0.92, 0.72, 0.26)
		EnemyType.CINDER_SKULL:
			max_hp = 30.0
			_charge_duration = 0.48
			_lock_duration = 0.12
			_track_rate_rad = 2.25
			_shot_damage = 10.0
			_aggro_range = 155.0
			_move_speed = 11.2
			_burst_count = 2
			_cooldown_duration = 1.45
			_base_color = Color(0.94, 0.44, 0.26)
		_:
			max_hp = 85.0
			_charge_duration = 0.58
			_lock_duration = 0.13
			_track_rate_rad = 2.10
			_shot_damage = 20.0
			_aggro_range = 150.0
			_move_speed = 12.2
			_burst_count = 3
			_cooldown_duration = 0.95
			_base_color = Color(0.84, 0.40, 0.22)
	hp = max_hp


func _configure_sprite_profile() -> void:
	_enemy_sprites = Sprite25DAtlas.get_abstract_enemy_textures(enemy_type)
	match enemy_type:
		EnemyType.LASER_MONOLITH:
			_sprite_height_m = 4.05
			_sprite_ref_px = 116.0
		EnemyType.SWARM_HIVE:
			_sprite_height_m = 3.65
			_sprite_ref_px = 100.0
		EnemyType.SEEKER_BOMB:
			_sprite_height_m = 2.65
			_sprite_ref_px = 92.0
		EnemyType.AEGIS_PYLON:
			_sprite_height_m = 4.35
			_sprite_ref_px = 112.0
		EnemyType.INTERCEPTOR:
			_sprite_height_m = 2.95
			_sprite_ref_px = 104.0
		EnemyType.SWARM_MITE:
			_sprite_height_m = 1.18
			_sprite_ref_px = 56.0
		EnemyType.HOLLOW_ORB:
			_sprite_height_m = 2.40
			_sprite_ref_px = 68.0
		EnemyType.CINDER_SKULL:
			_sprite_height_m = 1.80
			_sprite_ref_px = 52.0
		_:
			_sprite_height_m = 3.15
			_sprite_ref_px = 104.0


func _apply_sprite_state(state_key: String, flip_x: bool = false) -> void:
	if _sprite == null:
		return
	var tex := _enemy_sprites.get(state_key, null) as Texture2D
	if tex == null:
		tex = _enemy_sprites.get("idle_a", null) as Texture2D
	if tex == null:
		return
	_sprite.texture = tex
	_sprite.flip_h = flip_x
	var h_px := maxf(float(tex.get_height()), 16.0)
	_sprite.pixel_size = _sprite_height_m / maxf(_sprite_ref_px, 16.0)
	_sprite.offset = Vector2(0.0, h_px * 0.5)


func _update_25d_sprite(delta: float) -> void:
	if _sprite == null:
		return
	if _death_active:
		_death_clock += delta
		_apply_sprite_state("death", false)
		if _death_clock > 8.0:
			var fade := clampf(1.0 - (_death_clock - 8.0) / 2.5, 0.0, 1.0)
			_sprite.modulate = Color(0.85, 0.85, 0.85, fade)
			if fade <= 0.01:
				_death_active = false
				if _visual_root != null:
					_visual_root.visible = false
		else:
			_sprite.modulate = Color(0.90, 0.90, 0.90, 1.0)
		return

	_anim_clock += delta
	if _hit_flash > 0.0:
		_apply_sprite_state("pain", false)
		_sprite.modulate = Color(1.55, 1.45, 1.40, 1.0)
		return

	if enemy_type == EnemyType.SEEKER_BOMB:
		if _bomb_fuse_active:
			_apply_sprite_state("attack", false)
			var strobe := 0.5 + 0.5 * sin(_anim_clock * 52.0)
			_sprite.modulate = Color(1.0, 0.25, 0.14, 1.0).lerp(Color(2.2, 1.8, 1.4, 1.0), strobe)
			return
		var dist_p := global_position.distance_to(_player.global_position) if (_player != null and is_instance_valid(_player)) else 50.0
		if dist_p < 14.0:
			_apply_sprite_state("attack", false)
			var hot := clampf(1.0 - (dist_p - 4.0) / 10.0, 0.0, 1.0)
			var flash_w := 0.5 + 0.5 * sin(_anim_clock * lerpf(12.0, 32.0, hot))
			_sprite.modulate = Color.WHITE.lerp(Color(1.75, 0.52, 0.30, 1.0), hot * flash_w)
			return
	elif enemy_type == EnemyType.SWARM_HIVE and _hive_telegraph_t > 0.0:
		_apply_sprite_state("attack", false)
		var pulse_h := 1.12 + 0.30 * sin(_anim_clock * 28.0)
		_sprite.modulate = Color(pulse_h * 1.12, pulse_h * 0.86, pulse_h * 1.28, 1.0)
		return
	elif enemy_type == EnemyType.AEGIS_PYLON:
		_apply_sprite_state("attack" if not _shielded_allies.is_empty() else "idle_a", false)
		var glow_p := 1.02 + 0.12 * sin(_anim_clock * 6.5)
		_sprite.modulate = Color(glow_p * 0.92, glow_p * 1.08, glow_p * 1.18, 1.0)
		return
	elif enemy_type == EnemyType.SWARM_MITE:
		_apply_sprite_state("idle_a", false)
		var pulse_m := 0.96 + 0.22 * sin(_anim_clock * 18.0 + _patrol_phase)
		_sprite.modulate = Color(pulse_m * 1.15, pulse_m * 0.85, pulse_m * 1.25, 1.0)
		return

	if _state == AIState.AIMING or _state == AIState.LOCKED:
		_apply_sprite_state("attack", false)
		var pulse := 1.14 + 0.18 * sin(_anim_clock * 26.0) if _state == AIState.LOCKED else 1.06
		_sprite.modulate = Color(pulse, pulse, pulse, 1.0)
		return

	var fps := 5.2 if enemy_type == EnemyType.SEEKER_BOMB else 3.4
	var tick := int(_anim_clock * fps)
	var key := "idle_a" if (tick % 2 == 0) else "idle_b"
	_apply_sprite_state(key, false)
	_sprite.modulate = Color.WHITE


func _get_hover_y() -> float:
	if enemy_type == EnemyType.SWARM_MITE:
		return 0.35
	if enemy_type == EnemyType.SEEKER_BOMB:
		return 0.42
	if enemy_type == EnemyType.STRIKER:
		return 0.44
	return 0.52


static func _ensure_tether_ribbon_mesh() -> ArrayMesh:
	if _tether_ribbon_mesh != null:
		return _tether_ribbon_mesh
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
	_tether_ribbon_mesh = st.commit()
	return _tether_ribbon_mesh


func _rebuild_visuals() -> void:
	_apply_archetype_stats()
	_configure_sprite_profile()
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_tether_meshes.clear()
	_tether_mats.clear()
	_bomb_ring_root = null
	_bomb_outer_ring = null
	_bomb_inner_ring = null
	_bomb_outer_mat = null
	_bomb_inner_mat = null
	_bomb_sphere_mesh = null
	_bomb_sphere_mat = null
	_laser_flare_mesh = null
	_laser_flare_mat = null

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_sprite = Sprite3D.new()
	_sprite.name = "CreatureSprite25D"
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.alpha_scissor_threshold = 0.48
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.visibility_range_end = 245.0
	_sprite.position = Vector3(0.0, _get_hover_y(), 0.0)
	_visual_root.add_child(_sprite)
	_apply_sprite_state("idle_a", false)

	_shield_aura_mat = ShaderMaterial.new()
	_shield_aura_mat.shader = SHIELD_AURA_SHADER
	_shield_aura_mat.set_shader_parameter(&"is_beam", 0.0)
	_shield_aura_mat.set_shader_parameter(&"flash_amt", 0.0)
	_shield_aura_mesh = MeshInstance3D.new()
	var aura_q := QuadMesh.new()
	var aura_sz := _sprite_height_m * 1.28
	aura_q.size = Vector2(aura_sz, aura_sz)
	_shield_aura_mesh.mesh = aura_q
	_shield_aura_mesh.material_override = _shield_aura_mat
	_shield_aura_mesh.position = Vector3(0.0, _get_hover_y() + _sprite_height_m * 0.48, 0.0)
	_shield_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_aura_mesh.visible = false
	_visual_root.add_child(_shield_aura_mesh)

	var col := CollisionShape3D.new()
	col.name = "EnemyCollider"
	var cap := CapsuleShape3D.new()
	if enemy_type == EnemyType.SWARM_MITE:
		cap.radius = 0.55
		cap.height = 1.20
		col.position = Vector3(0.0, 0.85, 0.0)
	elif enemy_type == EnemyType.AEGIS_PYLON:
		cap.radius = 1.35
		cap.height = 3.60
		col.position = Vector3(0.0, 2.0, 0.0)
	else:
		cap.radius = 0.95
		cap.height = 2.75
		col.position = Vector3(0.0, 1.50, 0.0)
	col.shape = cap
	add_child(col)

	_laser_root = Node3D.new()
	_laser_root.name = "AimLaser"
	_laser_root.top_level = true
	_laser_root.visible = false
	add_child(_laser_root)

	_laser_mat = StandardMaterial3D.new()
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_mat.albedo_color = Color(0.96, 0.72, 0.24, 0.72)

	_laser_mesh = MeshInstance3D.new()
	var l_cyl := CylinderMesh.new()
	l_cyl.top_radius = 0.055
	l_cyl.bottom_radius = 0.055
	l_cyl.height = 1.0
	l_cyl.radial_segments = 6
	_laser_mesh.mesh = l_cyl
	_laser_mesh.material_override = _laser_mat
	_laser_root.add_child(_laser_mesh)

	_shot_fx_mat = StandardMaterial3D.new()
	_shot_fx_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shot_fx_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shot_fx_mat.albedo_color = Color(1.0, 0.90, 0.45, 0.95)
	_shot_fx_mesh = MeshInstance3D.new()
	_shot_fx_mesh.top_level = true
	_shot_fx_mesh.visible = false
	var s_cyl := CylinderMesh.new()
	s_cyl.top_radius = 0.16
	s_cyl.bottom_radius = 0.16
	s_cyl.height = 1.0
	s_cyl.radial_segments = 8
	_shot_fx_mesh.mesh = s_cyl
	_shot_fx_mesh.material_override = _shot_fx_mat
	add_child(_shot_fx_mesh)

	if enemy_type == EnemyType.LASER_MONOLITH:
		_laser_flare_mat = StandardMaterial3D.new()
		_laser_flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_laser_flare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_laser_flare_mat.albedo_color = Color(1.0, 0.78, 0.26, 0.90)
		_laser_flare_mesh = MeshInstance3D.new()
		var fl_sph := SphereMesh.new()
		fl_sph.radius = 0.50
		fl_sph.height = 1.00
		fl_sph.radial_segments = 10
		fl_sph.rings = 6
		_laser_flare_mesh.mesh = fl_sph
		_laser_flare_mesh.material_override = _laser_flare_mat
		_laser_flare_mesh.position = Vector3(0.0, 2.55, 0.0)
		_laser_flare_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_laser_flare_mesh.visible = false
		_visual_root.add_child(_laser_flare_mesh)

	if enemy_type == EnemyType.SEEKER_BOMB:
		_bomb_ring_root = Node3D.new()
		_bomb_ring_root.name = "BombBlastTelegraph"
		_bomb_ring_root.top_level = true
		_bomb_ring_root.visible = false
		add_child(_bomb_ring_root)

		_bomb_outer_mat = StandardMaterial3D.new()
		_bomb_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bomb_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bomb_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bomb_outer_mat.no_depth_test = true
		_bomb_outer_mat.albedo_color = Color(1.0, 0.24, 0.14, 0.88)

		_bomb_outer_ring = MeshInstance3D.new()
		var ot := TorusMesh.new()
		ot.inner_radius = 0.94
		ot.outer_radius = 1.02
		ot.rings = 28
		ot.ring_segments = 4
		_bomb_outer_ring.mesh = ot
		_bomb_outer_ring.material_override = _bomb_outer_mat
		_bomb_outer_ring.scale = Vector3(6.8, 0.35, 6.8)
		_bomb_outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bomb_ring_root.add_child(_bomb_outer_ring)

		_bomb_inner_mat = StandardMaterial3D.new()
		_bomb_inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bomb_inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bomb_inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bomb_inner_mat.no_depth_test = true
		_bomb_inner_mat.albedo_color = Color(1.0, 0.72, 0.22, 0.72)

		_bomb_inner_ring = MeshInstance3D.new()
		var it := TorusMesh.new()
		it.inner_radius = 0.82
		it.outer_radius = 1.00
		it.rings = 24
		it.ring_segments = 4
		_bomb_inner_ring.mesh = it
		_bomb_inner_ring.material_override = _bomb_inner_mat
		_bomb_inner_ring.scale = Vector3(0.8, 0.45, 0.8)
		_bomb_inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bomb_ring_root.add_child(_bomb_inner_ring)

		_bomb_sphere_mat = StandardMaterial3D.new()
		_bomb_sphere_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bomb_sphere_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bomb_sphere_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bomb_sphere_mat.albedo_color = Color(1.0, 0.24, 0.14, 0.14)
		_bomb_sphere_mesh = MeshInstance3D.new()
		var b_sph := SphereMesh.new()
		b_sph.radius = 1.0
		b_sph.height = 2.0
		b_sph.radial_segments = 16
		b_sph.rings = 10
		_bomb_sphere_mesh.mesh = b_sph
		_bomb_sphere_mesh.material_override = _bomb_sphere_mat
		_bomb_sphere_mesh.scale = Vector3.ONE * 1.2
		_bomb_sphere_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bomb_ring_root.add_child(_bomb_sphere_mesh)

	if enemy_type == EnemyType.AEGIS_PYLON:
		_tether_root = Node3D.new()
		_tether_root.name = "ShieldTethers"
		_tether_root.top_level = true
		add_child(_tether_root)
		for _ti in range(2):
			var tm := ShaderMaterial.new()
			tm.shader = SHIELD_AURA_SHADER
			tm.set_shader_parameter(&"is_beam", 1.0)
			tm.set_shader_parameter(&"beam_len", 16.0)
			tm.set_shader_parameter(&"flash_amt", 0.0)
			var t_mi := MeshInstance3D.new()
			t_mi.mesh = _ensure_tether_ribbon_mesh()
			t_mi.material_override = tm
			t_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			t_mi.visible = false
			_tether_root.add_child(t_mi)
			_tether_meshes.append(t_mi)
			_tether_mats.append(tm)

	_spawn_fx_root = Node3D.new()
	_spawn_fx_root.name = "SpawnRiftFX"
	_spawn_fx_root.visible = false
	add_child(_spawn_fx_root)

	_spawn_rift_mat = ShaderMaterial.new()
	_spawn_rift_mat.shader = SPAWN_FX_SHADER
	_spawn_rift_mat.set_shader_parameter(&"progress", 0.0)
	_spawn_rift_mat.set_shader_parameter(&"is_sigil", 0.0)
	_spawn_rift_mat.set_shader_parameter(&"seed_val", randf() * 41.0)

	var rift_scale := 0.55 if enemy_type == EnemyType.SWARM_MITE else 1.0
	var rift_q := QuadMesh.new()
	rift_q.size = Vector2(2.75, 4.55) * rift_scale
	for ri in range(2):
		var r_mi := MeshInstance3D.new()
		r_mi.mesh = rift_q
		r_mi.material_override = _spawn_rift_mat
		r_mi.position = Vector3(0.0, 2.05 * rift_scale, 0.0)
		r_mi.rotation.y = float(ri) * (PI * 0.5)
		r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spawn_fx_root.add_child(r_mi)

	_spawn_sigil_mat = ShaderMaterial.new()
	_spawn_sigil_mat.shader = SPAWN_FX_SHADER
	_spawn_sigil_mat.set_shader_parameter(&"progress", 0.0)
	_spawn_sigil_mat.set_shader_parameter(&"is_sigil", 1.0)
	_spawn_sigil_mat.set_shader_parameter(&"seed_val", randf() * 41.0)

	var sigil_q := QuadMesh.new()
	sigil_q.size = Vector2(3.35, 3.35) * rift_scale
	var s_mi := MeshInstance3D.new()
	s_mi.mesh = sigil_q
	s_mi.material_override = _spawn_sigil_mat
	s_mi.position = Vector3(0.0, 0.06, 0.0)
	s_mi.rotation.x = -PI * 0.5
	s_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spawn_fx_root.add_child(s_mi)


func _compute_deterministic_seed() -> void:
	var hash_v: int = int(abs(round(_home_pos.x * 3.0 + _home_pos.z * 7.0 + _home_pos.y * 5.0)))
	_spawn_order_slot = hash_v % 6
	_patrol_dir_sign = 1.0 if (_home_pos.x >= 780.0) else -1.0
	_patrol_phase = float(_spawn_order_slot) * (TAU / 6.0)
	_perch_index = _spawn_order_slot % 2


func _release_all_pylon_shields() -> void:
	for ally in _shielded_allies:
		if ally != null and is_instance_valid(ally):
			ally.clear_shield_from(self)
	_shielded_allies.clear()
	for t_mi in _tether_meshes:
		if t_mi != null and is_instance_valid(t_mi):
			t_mi.visible = false


func _pop_all_spawned_mites() -> void:
	for m in _spawned_mites:
		if m != null and is_instance_valid(m) and m.is_alive:
			m._die_mite_pop()
	_spawned_mites.clear()


func _reset_internal_state() -> void:
	_release_all_pylon_shields()
	_pop_all_spawned_mites()
	_shielded_by.clear()
	_shield_flash_t = 0.0
	_compute_deterministic_seed()
	is_alive = true
	hp = max_hp
	_state = AIState.IDLE
	_state_timer = 0.28 + float(_spawn_order_slot % 3) * 0.16
	_patrol_clock = 0.0
	_hover_t = 0.0
	_burst_left = 0
	_burst_cd = 0.0
	_hit_flash = 0.0
	_respawn_timer = 0.0
	_shot_fx_timer = 0.0
	_bomb_fuse_active = false
	_bomb_fuse_t = 0.0
	_bomb_beep_cd = 0.0
	_bomb_stun_timer = 0.0
	_bomb_self_detonated = false
	_hive_spawn_cd = 1.35 + float(_spawn_order_slot % 3) * 0.35
	_hive_telegraph_t = 0.0
	_pylon_scan_cd = 0.05
	_pylon_ring_cd = 4.2
	_laser_sweep_hit_cd = 0.0
	_laser_spark_cd = 0.0
	_laser_warn_chirp_done = false
	if _laser_flare_mesh != null:
		_laser_flare_mesh.visible = false
	if _bomb_ring_root != null:
		_bomb_ring_root.visible = false
	_interceptor_dash_timer = 0.0
	_interceptor_mine_cd = 0.0
	_interceptor_hit_this_dash = false
	_spawn_delay = 0.0
	_spawn_anim_t = 0.0
	_spawn_snap_done = false
	_spawn_audio_done = false
	if _spawn_fx_root != null:
		_spawn_fx_root.visible = false
	_anim_clock = float(_spawn_order_slot) * 0.23
	_death_clock = 0.0
	_death_active = false
	_corpse_vel_y = 0.0
	_corpse_grounded = false
	if _sprite != null:
		_sprite.position = Vector3(0.0, _get_hover_y(), 0.0)
		_sprite.modulate = Color.WHITE
		_apply_sprite_state("idle_a", false)
	if spawn_on_arena_enter:
		is_spawned = false
		collision_layer = 0
		if _visual_root != null:
			_visual_root.visible = false
			_visual_root.scale = Vector3.ONE
	else:
		is_spawned = true
		collision_layer = 4
		if _visual_root != null:
			_visual_root.visible = true
			_visual_root.scale = Vector3.ONE
	if _laser_root != null:
		_laser_root.visible = false
	if _laser_flare_mesh != null:
		_laser_flare_mesh.visible = false
	if _bomb_ring_root != null:
		_bomb_ring_root.visible = false
	if _shot_fx_mesh != null:
		_shot_fx_mesh.visible = false
	_update_shield_aura_visibility()


func trigger_spawn_effect(delay_sec: float = 0.0) -> void:
	_compute_deterministic_seed()
	is_alive = true
	is_spawned = true
	hp = max_hp
	_death_active = false
	_death_clock = 0.0
	_corpse_grounded = false
	_corpse_vel_y = 0.0
	_bomb_fuse_active = false
	_bomb_fuse_t = 0.0
	_bomb_self_detonated = false
	_patrol_clock = 0.0
	_hover_t = 0.0
	_spawn_delay = maxf(delay_sec, 0.0)
	_spawn_anim_t = 0.001
	_spawn_snap_done = false
	_spawn_audio_done = false
	_state = AIState.IDLE
	_state_timer = 0.34 + float(_spawn_order_slot % 3) * 0.14
	collision_layer = 4
	if _sprite != null:
		_sprite.position = Vector3(0.0, _get_hover_y(), 0.0)
		_sprite.modulate = Color.WHITE
		_apply_sprite_state("idle_a", false)
	if _visual_root != null:
		_visual_root.visible = false
		_visual_root.scale = Vector3(0.10, 1.72, 0.10)
		_visual_root.position.y = 0.0
	if _spawn_fx_root != null:
		_spawn_fx_root.visible = false
	if _spawn_rift_mat != null:
		_spawn_rift_mat.set_shader_parameter(&"progress", 0.0)
	if _spawn_sigil_mat != null:
		_spawn_sigil_mat.set_shader_parameter(&"progress", 0.0)
	_update_shield_aura_visibility()


func activate_arena_spawn(aid: String) -> void:
	if not spawn_on_arena_enter or aid != arena_id or is_spawned or not is_alive:
		return
	var base_delay := 0.02 if enemy_type == EnemyType.AEGIS_PYLON else (0.08 + float(_spawn_order_slot) * 0.045)
	trigger_spawn_effect(base_delay)


func activate_arena_wave(aid: String, target_wave: int) -> void:
	if not spawn_on_arena_enter or aid != arena_id or wave_index != target_wave or is_spawned or not is_alive:
		return
	var base_delay := 0.02 if enemy_type == EnemyType.AEGIS_PYLON else (0.08 + float(_spawn_order_slot) * 0.045)
	trigger_spawn_effect(base_delay)


func reset_enemy() -> void:
	if enemy_type == EnemyType.SWARM_MITE and parent_hive != null:
		queue_free()
		return
	global_position = _home_pos
	velocity = Vector3.ZERO
	_reset_internal_state()


func get_aim_target_pos() -> Vector3:
	if enemy_type == EnemyType.SWARM_MITE:
		return global_position + Vector3(0.0, 0.90, 0.0)
	if enemy_type == EnemyType.AEGIS_PYLON:
		return global_position + Vector3(0.0, 2.25, 0.0)
	return global_position + Vector3(0.0, 1.65, 0.0)


func get_archetype_color() -> Color:
	return _base_color


func is_bomb_fusing() -> bool:
	return enemy_type == EnemyType.SEEKER_BOMB and is_alive and is_spawned and _bomb_fuse_active


func get_bomb_fuse_progress() -> float:
	if not is_bomb_fusing():
		return 0.0
	return clampf(_bomb_fuse_t / maxf(_charge_duration, 0.05), 0.0, 1.0)


func is_laser_firing() -> bool:
	return enemy_type == EnemyType.LASER_MONOLITH and is_alive and is_spawned and _state == AIState.LOCKED


func is_laser_charging() -> bool:
	return enemy_type == EnemyType.LASER_MONOLITH and is_alive and is_spawned and _state == AIState.AIMING


func get_laser_charge_progress() -> float:
	if not is_laser_charging():
		return 0.0
	return clampf(_state_timer / maxf(_charge_duration, 0.05), 0.0, 1.0)


func get_short_danger_name() -> String:
	match enemy_type:
		EnemyType.LASER_MONOLITH:
			return "LASER"
		EnemyType.SEEKER_BOMB:
			return "BOMB"
		EnemyType.SWARM_MITE:
			return "MITE"
		EnemyType.INTERCEPTOR:
			return "STALKER"
		EnemyType.SWARM_HIVE:
			return "HIVE"
		EnemyType.AEGIS_PYLON:
			return "PYLON"
		EnemyType.HOLLOW_ORB:
			return "ORB"
		EnemyType.CINDER_SKULL:
			return "SKULL"
		_:
			return "WRAITH"


func get_threat_lock_level() -> float:
	if not is_alive or not is_spawned or _player == null or not is_instance_valid(_player):
		return 0.0
	if enemy_type == EnemyType.LASER_MONOLITH:
		if _state == AIState.LOCKED:
			return 1.0
		if _state == AIState.AIMING:
			var prog := clampf(_state_timer / maxf(_charge_duration, 0.1), 0.0, 1.0)
			if prog >= 0.35:
				return lerpf(0.45, 0.98, clampf((prog - 0.35) / 0.65, 0.0, 1.0))
		return 0.0
	if enemy_type == EnemyType.SEEKER_BOMB:
		if _bomb_fuse_active:
			return 1.0
		var d := global_position.distance_to(_player.global_position)
		if d < 12.0:
			return clampf(1.0 - (d - 4.0) / 8.0, 0.35, 0.92)
		return 0.0
	if _state == AIState.LOCKED:
		return 0.90
	if _state == AIState.AIMING:
		var prog := clampf(_state_timer / maxf(_charge_duration, 0.1), 0.0, 1.0)
		if prog >= 0.50:
			var to_p := (_player.global_position + Vector3(0.0, 1.0, 0.0) - _get_eye_pos()).normalized()
			if _aim_dir.dot(to_p) > 0.86:
				return lerpf(0.35, 0.80, clampf((prog - 0.50) / 0.50, 0.0, 1.0))
	return 0.0


func _get_eye_pos() -> Vector3:
	if enemy_type == EnemyType.LASER_MONOLITH:
		return global_position + Vector3(0.0, 2.55, 0.0)
	if enemy_type == EnemyType.AEGIS_PYLON:
		return global_position + Vector3(0.0, 2.35, 0.0)
	if enemy_type == EnemyType.SWARM_HIVE:
		return global_position + Vector3(0.0, 2.15, 0.0)
	if enemy_type == EnemyType.SWARM_MITE:
		return global_position + Vector3(0.0, 0.90, 0.0)
	return global_position + Vector3(0.0, 1.72, 0.0)


func take_damage(amount: float, hit_pos: Vector3, knockback: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive or not is_spawned:
		return false
	if is_shielded():
		_shield_flash_t = 0.28
		KineticAudio.play_world_3d("metal_clank_01", hit_pos, -1.0, 1.48, 0.08, 22.0, 150.0, KineticAudio.BUS_WORLD)
		if _player != null and is_instance_valid(_player):
			_player.notify_shielded_hit(hit_pos)
		return false

	hp -= amount
	_hit_flash = 0.14
	if knockback.length_squared() > 0.01:
		if enemy_type == EnemyType.SEEKER_BOMB:
			velocity += knockback * 1.15
			_bomb_stun_timer = 0.28
		elif enemy_type == EnemyType.SWARM_MITE:
			velocity += knockback * 1.5
		elif enemy_type != EnemyType.AEGIS_PYLON and enemy_type != EnemyType.SWARM_HIVE and enemy_type != EnemyType.LASER_MONOLITH:
			var kb_y := knockback.y * 0.55 if vertical_range > 0.1 else 0.0
			velocity += Vector3(knockback.x * 0.92, kb_y, knockback.z * 0.92)
	if hp <= 0.0:
		_die(hit_pos, knockback)
		return true
	var armor_k := "armor_hit_0%d" % ((randi() % 3) + 1)
	KineticAudio.play_world_3d(armor_k, hit_pos, -3.5, 0.78 if enemy_type == EnemyType.AEGIS_PYLON else 1.02, 0.10, 18.0, 130.0, KineticAudio.BUS_WORLD)
	return false


func _die_mite_pop() -> void:
	if not is_alive:
		return
	is_alive = false
	_state = AIState.DEAD
	collision_layer = 0
	var pop_p := get_aim_target_pos()
	if _player != null and is_instance_valid(_player):
		_player._spawn_fx_spark_burst(pop_p, _base_color, 5, 11.0, 0.08, 0.28, 0.65)
	KineticAudio.play_world_3d("armor_hit_02", pop_p, -7.0, 1.45, 0.14, 14.0, 95.0, KineticAudio.BUS_WORLD)
	queue_free()


func _die(hit_pos: Vector3, _knockback: Vector3) -> void:
	if not is_alive:
		return
	is_alive = false
	_state = AIState.DEAD
	collision_layer = 0

	if enemy_type == EnemyType.AEGIS_PYLON:
		_release_all_pylon_shields()
	elif enemy_type == EnemyType.SWARM_HIVE:
		_pop_all_spawned_mites()

	_shielded_by.clear()
	_update_shield_aura_visibility()

	if enemy_type == EnemyType.SWARM_MITE:
		var pop_p := get_aim_target_pos()
		if _player != null and is_instance_valid(_player):
			_player._spawn_fx_spark_burst(pop_p, _base_color, 6, 12.5, 0.09, 0.30, 0.65)
		KineticAudio.play_world_3d("armor_hit_03", pop_p, -6.0, 1.38, 0.12, 16.0, 100.0, KineticAudio.BUS_WORLD)
		if parent_hive != null:
			queue_free()
			return
		_death_active = false
		if _visual_root != null:
			_visual_root.visible = false
		if respawn_on_death_sec > 0.0:
			_respawn_timer = respawn_on_death_sec
		return

	if enemy_type == EnemyType.SEEKER_BOMB:
		var blast_pos := get_aim_target_pos()
		KineticAudio.play_world_3d("explosion_3d", blast_pos, 2.5, 1.05 if _bomb_self_detonated else 0.92, 0.06, 26.0, 195.0, KineticAudio.BUS_WEAPONS)
		if _player != null and is_instance_valid(_player):
			_player._spawn_fx_ring(blast_pos, Vector3.UP, Color(1.0, 0.42, 0.14), 0.38, 8.2)
			_player._spawn_fx_spark_burst(blast_pos, Color(1.0, 0.56, 0.18), 16, 19.0, 0.14, 0.52, 0.65)
			if not _bomb_self_detonated:
				for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
					var other := n as KineticEnemy
					if other == null or other == self or not other.is_alive or not other.is_spawned:
						continue
					var d_ch := blast_pos.distance_to(other.get_aim_target_pos())
					if d_ch <= 8.8:
						var f_ch := lerpf(1.0, 0.48, clampf(d_ch / 8.8, 0.0, 1.0))
						var k_dir := (other.get_aim_target_pos() - blast_pos).normalized()
						other.take_damage(120.0 * f_ch, blast_pos, k_dir * 16.0)
	else:
		var collapse_k := "enemy_collapse_0%d" % ((randi() % 3) + 1)
		KineticAudio.play_world_3d(collapse_k, global_position + Vector3(0.0, 1.2, 0.0), 0.8 if enemy_type == EnemyType.AEGIS_PYLON else 0.5, 0.78 if enemy_type == EnemyType.AEGIS_PYLON else 0.92, 0.08, 22.0, 160.0, KineticAudio.BUS_WORLD)

	_death_active = true
	_death_clock = 0.0
	_corpse_grounded = false
	_corpse_vel_y = -2.5
	var start_drop_y := _get_hover_y()
	if _visual_root != null:
		start_drop_y += _visual_root.position.y
		_visual_root.visible = true
		_visual_root.scale = Vector3.ONE
		_visual_root.position.y = 0.0
	if _sprite != null:
		_sprite.position.y = 0.0
	global_position.y += start_drop_y
	if _player != null and is_instance_valid(_player):
		var burst_pos := hit_pos if hit_pos.length_squared() > 0.1 else (global_position + Vector3(0.0, 1.45, 0.0))
		_player._spawn_fx_ring(burst_pos, Vector3.UP, _base_color, 0.44, 6.8 if enemy_type == EnemyType.AEGIS_PYLON else 6.0)
		_player._spawn_fx_ring(burst_pos, Vector3.RIGHT, Color(1.0, 0.94, 0.78), 0.30, 4.4)
		_player._spawn_fx_spark_burst(burst_pos, _base_color, 12, 16.5, 0.13, 0.55, 0.70)
		_player._spawn_fx_spark_burst(burst_pos, Color(1.0, 0.96, 0.85), 6, 12.0, 0.09, 0.42, 0.50)
	if _laser_root != null:
		_laser_root.visible = false
	if _laser_flare_mesh != null:
		_laser_flare_mesh.visible = false
	if _bomb_ring_root != null:
		_bomb_ring_root.visible = false
	if _shot_fx_mesh != null:
		_shot_fx_mesh.visible = false
	if respawn_on_death_sec > 0.0:
		_respawn_timer = respawn_on_death_sec
	if not arena_id.is_empty():
		get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)


func _update_corpse_gravity(delta: float) -> void:
	if _corpse_grounded:
		return
	var prev_y := global_position.y
	_corpse_vel_y = maxf(_corpse_vel_y - 30.0 * delta, -42.0)
	var next_y := prev_y + _corpse_vel_y * delta
	var space := get_world_3d().direct_space_state
	if space != null:
		var ray_from := Vector3(global_position.x, prev_y + 0.55, global_position.z)
		var ray_to := Vector3(global_position.x, next_y - 0.10, global_position.z)
		var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp_v: Vector3 = hit["position"]
			global_position.y = hp_v.y + 0.02
			if _corpse_vel_y < -8.0:
				KineticAudio.play_world_3d("rubble_scatter_01", global_position, -9.0, 0.96, 0.10, 14.0, 90.0, KineticAudio.BUS_WORLD)
			_corpse_vel_y = 0.0
			_corpse_grounded = true
			return
	global_position.y = next_y
	if global_position.y < _home_pos.y - 65.0:
		_death_active = false
		if _visual_root != null:
			_visual_root.visible = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _shot_fx_timer > 0.0:
		_shot_fx_timer = maxf(0.0, _shot_fx_timer - delta)
		if _shot_fx_mesh != null:
			_shot_fx_mesh.visible = _shot_fx_timer > 0.0
			if _shot_fx_mat != null:
				_shot_fx_mat.albedo_color.a = clampf(_shot_fx_timer / 0.34, 0.0, 1.0)

	if not is_alive:
		if _death_active:
			_update_corpse_gravity(delta)
			_update_25d_sprite(delta)
		if respawn_on_death_sec > 0.0:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				reset_enemy()
				if not spawn_on_arena_enter:
					trigger_spawn_effect(0.0)
		return

	if not is_spawned:
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return

	if _player.console_open:
		return

	if _spawn_delay > 0.0:
		_spawn_delay -= delta
		return

	if _spawn_anim_t > 0.0:
		_spawn_anim_t += delta
		var dur := 0.42 if enemy_type == EnemyType.SWARM_MITE else 0.62
		var p := clampf(_spawn_anim_t / dur, 0.0, 1.0)
		if not _spawn_audio_done:
			_spawn_audio_done = true
			if _spawn_fx_root != null:
				_spawn_fx_root.visible = true
			if enemy_type != EnemyType.SWARM_MITE:
				KineticAudio.play_world_3d("enemy_charge", global_position + Vector3(0.0, 1.6, 0.0), -2.5, 0.72, 0.05, 22.0, 165.0, KineticAudio.BUS_WORLD)
		if _spawn_rift_mat != null:
			_spawn_rift_mat.set_shader_parameter(&"progress", p)
		if _spawn_sigil_mat != null:
			_spawn_sigil_mat.set_shader_parameter(&"progress", p)
		if p >= 0.36:
			if not _spawn_snap_done:
				_spawn_snap_done = true
				if enemy_type != EnemyType.SWARM_MITE:
					KineticAudio.play_world_3d("metal_slam_01", global_position + Vector3(0.0, 1.4, 0.0), -3.5, 0.68, 0.06, 20.0, 150.0, KineticAudio.BUS_WORLD)
					var burst_p := global_position + Vector3(0.0, 1.55, 0.0)
					_player._spawn_fx_spark_burst(burst_p, Color(0.96, 0.93, 0.84), 8, 12.0, 0.09, 0.36, 0.55)
					_player._spawn_fx_spark_burst(burst_p, Color(0.86, 0.22, 0.16), 8, 14.5, 0.11, 0.42, 0.65)
			var body_t := clampf((p - 0.36) / 0.44, 0.0, 1.0)
			var ease_b := 1.0 - pow(1.0 - body_t, 3.0)
			if _visual_root != null:
				_visual_root.visible = true
				_visual_root.scale = Vector3(lerpf(0.10, 1.0, ease_b), lerpf(1.72, 1.0, ease_b), lerpf(0.10, 1.0, ease_b))
			if _sprite != null:
				var strobe := int(_spawn_anim_t * 28.0) % 2
				var flash_c := Color(1.95, 1.88, 1.72, 1.0) if strobe == 0 else Color(0.24, 0.14, 0.14, 1.0)
				_sprite.modulate = flash_c.lerp(Color.WHITE, ease_b)
		if p >= 1.0:
			_spawn_anim_t = 0.0
			if _spawn_fx_root != null:
				_spawn_fx_root.visible = false
			if _visual_root != null:
				_visual_root.visible = true
				_visual_root.scale = Vector3.ONE
			if _sprite != null:
				_sprite.modulate = Color.WHITE
			_update_shield_aura_visibility()
		return

	_hover_t += delta
	if _shield_flash_t > 0.0:
		_shield_flash_t = maxf(0.0, _shield_flash_t - delta)
	if _shield_aura_mat != null:
		_shield_aura_mat.set_shader_parameter(&"flash_amt", clampf(_shield_flash_t / 0.28, 0.0, 1.0))
	_update_shield_aura_visibility()

	if _visual_root != null:
		if enemy_type == EnemyType.SEEKER_BOMB:
			_visual_root.position.y = sin(_hover_t * 7.5 + _patrol_phase) * 0.16
		elif enemy_type == EnemyType.SWARM_MITE:
			_visual_root.position.y = sin(_hover_t * 11.0 + _patrol_phase) * 0.22
		elif enemy_type == EnemyType.LASER_MONOLITH or enemy_type == EnemyType.AEGIS_PYLON or enemy_type == EnemyType.SWARM_HIVE:
			_visual_root.position.y = sin(_hover_t * 1.9 + _patrol_phase) * 0.14
		else:
			_visual_root.position.y = sin(_hover_t * 3.1 + _patrol_phase) * 0.18

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)

	_update_25d_sprite(delta)

	match enemy_type:
		EnemyType.AEGIS_PYLON:
			_process_aegis_pylon(delta)
			return
		EnemyType.SWARM_HIVE:
			_process_swarm_hive(delta)
			return
		EnemyType.LASER_MONOLITH:
			_process_laser_monolith(delta)
			return
		EnemyType.SEEKER_BOMB:
			_process_seeker_bomb(delta)
			return
		EnemyType.SWARM_MITE:
			_process_swarm_mite(delta)
			return

	_process_skirmisher(delta)


func _ally_shield_priority(ally: KineticEnemy) -> int:
	match ally.enemy_type:
		EnemyType.SWARM_HIVE:
			return 100
		EnemyType.LASER_MONOLITH:
			return 80
		EnemyType.INTERCEPTOR:
			return 50
		EnemyType.STRIKER:
			return 35
		EnemyType.SEEKER_BOMB:
			return 20
		_:
			return 0


func _process_aegis_pylon(delta: float) -> void:
	velocity = Vector3.ZERO
	_pylon_scan_cd -= delta
	if _pylon_scan_cd <= 0.0:
		_pylon_scan_cd = 0.20
		_refresh_pylon_targets()

	_update_pylon_tethers()

	var dist := global_position.distance_to(_player.global_position)
	if dist <= 28.0:
		_pylon_ring_cd -= delta
		if _pylon_ring_cd <= 0.0:
			_pylon_ring_cd = _cooldown_duration
			KineticAudio.play_world_3d("enemy_shot_heavy", _get_eye_pos(), -2.0, 0.72, 0.06, 20.0, 140.0, KineticAudio.BUS_WORLD)
			_spawn_enemy_orb(global_position + Vector3(0.0, 0.9, 0.0), Vector3.ZERO, _base_color, _shot_damage, 0.52, 2.2, EnemyProjectile.ProjMode.RING, 7.5, "PYLON SHOCKWAVE")


func _refresh_pylon_targets() -> void:
	var kept: Array[KineticEnemy] = []
	for a in _shielded_allies:
		if a != null and is_instance_valid(a) and a.is_alive and a.is_spawned:
			kept.append(a)
	_shielded_allies = kept

	var candidates: Array[Dictionary] = []
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or e == self or not e.is_alive or not e.is_spawned:
			continue
		if e.enemy_type == EnemyType.AEGIS_PYLON or e.enemy_type == EnemyType.SWARM_MITE:
			continue
		if not arena_id.is_empty():
			if e.arena_id != arena_id:
				continue
		else:
			if global_position.distance_to(e.global_position) > 95.0:
				continue
		var prio := _ally_shield_priority(e)
		if prio <= 0:
			continue
		var already_other := e.is_shielded() and not _shielded_allies.has(e)
		var score := float(prio) * 100.0 - (4500.0 if already_other else 0.0) - global_position.distance_to(e.global_position)
		candidates.append({"enemy": e, "score": score})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	var desired: Array[KineticEnemy] = []
	for ci in range(mini(2, candidates.size())):
		desired.append(candidates[ci]["enemy"] as KineticEnemy)

	for old_a in _shielded_allies:
		if not desired.has(old_a):
			old_a.clear_shield_from(self)

	_shielded_allies = desired
	for new_a in _shielded_allies:
		new_a.set_shielded_by(self)


func _update_pylon_tethers() -> void:
	var p0 := _get_eye_pos()
	for i in range(_tether_meshes.size()):
		var mi := _tether_meshes[i]
		var mat := _tether_mats[i]
		if i < _shielded_allies.size():
			var ally := _shielded_allies[i]
			if ally != null and is_instance_valid(ally) and ally.is_alive and ally.is_spawned:
				var p1 := ally.get_aim_target_pos()
				var diff := p1 - p0
				var dist := diff.length()
				if dist > 0.25:
					var dir := diff / dist
					var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
					var side := dir.cross(up_ref).normalized()
					var up_v := side.cross(dir).normalized()
					mi.global_transform = Transform3D(Basis(dir * dist, up_v * 0.72, side * 0.72), (p0 + p1) * 0.5)
					mi.visible = true
					mat.set_shader_parameter(&"beam_len", dist)
					mat.set_shader_parameter(&"flash_amt", clampf(ally._shield_flash_t / 0.28, 0.0, 1.0))
					continue
		mi.visible = false


func _process_swarm_hive(delta: float) -> void:
	velocity = Vector3.ZERO
	var live_mites: Array[KineticEnemy] = []
	for m in _spawned_mites:
		if m != null and is_instance_valid(m) and m.is_alive:
			live_mites.append(m)
	_spawned_mites = live_mites

	var dist := global_position.distance_to(_player.global_position)
	if dist > _aggro_range:
		_hive_telegraph_t = 0.0
		return

	if _hive_telegraph_t > 0.0:
		_hive_telegraph_t -= delta
		if _hive_telegraph_t <= 0.0:
			_spawn_mite_wave()
			_hive_spawn_cd = _cooldown_duration
		return

	if _spawned_mites.size() >= 6:
		return

	_hive_spawn_cd -= delta
	if _hive_spawn_cd <= 0.0:
		_hive_telegraph_t = _charge_duration
		KineticAudio.play_world_3d("enemy_charge", _get_eye_pos(), -5.5, 1.32, 0.08, 18.0, 130.0, KineticAudio.BUS_WORLD)


func _spawn_mite_wave() -> void:
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node == null:
		return
	var slots_left := maxi(0, 6 - _spawned_mites.size())
	var count := mini(3, slots_left)
	if count <= 0:
		return
	var to_p := (_player.global_position - global_position)
	to_p.y = 0.0
	var fwd := to_p.normalized() if to_p.length_squared() > 0.01 else Vector3.FORWARD
	var right_v := fwd.cross(Vector3.UP).normalized()
	var origin := _get_eye_pos()
	KineticAudio.play_world_3d("enemy_shot_burst", origin, -2.5, 1.28, 0.08, 18.0, 140.0, KineticAudio.BUS_WORLD)
	for i in range(count):
		var frac := float(i) - float(count - 1) * 0.5
		var spawn_p := origin + fwd * 2.0 + right_v * (frac * 1.9) + Vector3(0.0, 0.4 + absf(frac) * 0.5, 0.0)
		var mite := KineticEnemy.new()
		mite.enemy_type = EnemyType.SWARM_MITE
		mite.arena_id = arena_id
		mite.parent_hive = self
		mite.spawn_on_arena_enter = false
		mite.position = spawn_p
		parent_node.add_child(mite)
		mite.trigger_spawn_effect(float(i) * 0.06)
		_spawned_mites.append(mite)


func _process_laser_monolith(delta: float) -> void:
	velocity = Vector3.ZERO
	if _laser_sweep_hit_cd > 0.0:
		_laser_sweep_hit_cd = maxf(0.0, _laser_sweep_hit_cd - delta)
	if _laser_spark_cd > 0.0:
		_laser_spark_cd = maxf(0.0, _laser_spark_cd - delta)

	var p_target := _player.global_position + Vector3(0.0, 0.98, 0.0)
	var to_player := p_target - _get_eye_pos()
	var dist := to_player.length()
	if dist > _aggro_range:
		_state = AIState.IDLE
		if _laser_root != null:
			_laser_root.visible = false
		if _laser_flare_mesh != null:
			_laser_flare_mesh.visible = false
		return

	var desired_dir := to_player / maxf(dist, 0.001)
	var flat_to_p := Vector3(to_player.x, 0.0, to_player.z)
	if flat_to_p.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-flat_to_p.x, -flat_to_p.z), clampf(6.0 * delta, 0.0, 1.0))

	match _state:
		AIState.IDLE, AIState.COOLDOWN:
			if _laser_root != null:
				_laser_root.visible = false
			if _laser_flare_mesh != null:
				_laser_flare_mesh.visible = false
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AIState.AIMING
				_state_timer = 0.0
				_laser_warn_chirp_done = false
				var right_v := desired_dir.cross(Vector3.UP).normalized()
				var lead_off := right_v * (0.28 * _patrol_dir_sign)
				_aim_dir = (desired_dir + lead_off).normalized()
				KineticAudio.play_world_3d("enemy_charge", _get_eye_pos(), -1.5, 0.78, 0.05, 32.0, 210.0, KineticAudio.BUS_WORLD)
		AIState.AIMING:
			_state_timer += delta
			var prog := clampf(_state_timer / maxf(_charge_duration, 0.1), 0.0, 1.0)
			if prog < 0.50:
				_aim_dir = _rotate_dir_toward(_aim_dir, desired_dir, _track_rate_rad * delta)
			else:
				_aim_dir = _rotate_dir_toward(_aim_dir, desired_dir, 0.10 * delta)
				if not _laser_warn_chirp_done and prog >= 0.66:
					_laser_warn_chirp_done = true
					KineticAudio.play_world_3d("enemy_charge", _get_eye_pos(), 1.2, 1.48, 0.04, 34.0, 215.0, KineticAudio.BUS_WORLD)
			_update_laser_visual(prog, false)
			if _laser_flare_mesh != null and _laser_flare_mat != null:
				_laser_flare_mesh.visible = true
				var f_pulse := 0.5 + 0.5 * sin(_hover_t * (54.0 if prog >= 0.65 else 20.0))
				var f_scale := lerpf(0.45, 1.85, prog) * (0.85 + 0.35 * f_pulse)
				_laser_flare_mesh.scale = Vector3.ONE * f_scale
				_laser_flare_mat.albedo_color = Color(1.0, 0.76, 0.24, 0.78).lerp(Color(1.0, 0.24, 0.16, 0.98), smoothstep(0.55, 1.0, prog) * (0.45 + 0.55 * f_pulse))
			if _state_timer >= _charge_duration:
				_state = AIState.LOCKED
				_state_timer = 0.0
				_laser_sweep_hit_cd = 0.0
				KineticAudio.play_world_3d("enemy_shot_heavy", _get_eye_pos(), 2.2, 0.72, 0.05, 34.0, 220.0, KineticAudio.BUS_WEAPONS)
		AIState.LOCKED:
			_state_timer += delta
			_aim_dir = _rotate_dir_toward(_aim_dir, desired_dir, 0.34 * delta)
			_update_sweeping_beam_active()
			if _laser_flare_mesh != null and _laser_flare_mat != null:
				_laser_flare_mesh.visible = true
				var f_pulse2 := 0.5 + 0.5 * sin(_hover_t * 64.0)
				_laser_flare_mesh.scale = Vector3.ONE * (1.75 + 0.45 * f_pulse2)
				_laser_flare_mat.albedo_color = Color(1.0, 0.22, 0.14, 0.98).lerp(Color(1.0, 0.98, 0.78, 0.98), 0.35 + 0.55 * f_pulse2)
			if _state_timer >= _lock_duration:
				_state = AIState.COOLDOWN
				_state_timer = _cooldown_duration + float(_spawn_order_slot % 3) * 0.45
				if _laser_root != null:
					_laser_root.visible = false
				if _laser_flare_mesh != null:
					_laser_flare_mesh.visible = false


func _update_sweeping_beam_active() -> void:
	if _laser_root == null or _laser_mesh == null:
		return
	var origin := _get_eye_pos()
	var end_pt := origin + _aim_dir * (_aggro_range + 15.0)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.hit_from_inside = true
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		end_pt = hit["position"]
		if _laser_spark_cd <= 0.0 and _player != null and is_instance_valid(_player):
			_laser_spark_cd = 0.07
			_player._spawn_fx_spark_burst(end_pt, Color(1.0, 0.76, 0.28), 3, 9.0, 0.08, 0.20, 0.85)

	var diff := end_pt - origin
	var dist := diff.length()
	if dist < 0.1:
		_laser_root.visible = false
		return

	_laser_root.visible = true
	var dir := diff / dist
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := up_ref.cross(dir).normalized()
	var fwd := dir.cross(right).normalized()
	_laser_mesh.global_position = (origin + end_pt) * 0.5
	_laser_mesh.global_basis = Basis(right, dir, fwd)
	var pulse := 0.5 + 0.5 * sin(_hover_t * 58.0)
	var thick := 5.8 + 1.4 * pulse
	_laser_mesh.scale = Vector3(thick, dist, thick)
	_laser_mat.albedo_color = Color(1.0, 0.22, 0.14, 0.96).lerp(Color(1.0, 0.96, 0.72, 0.98), 0.35 + pulse * 0.45)

	if _laser_sweep_hit_cd <= 0.0 and _player != null and is_instance_valid(_player):
		var p_center := _player.global_position + Vector3(0.0, 0.95, 0.0)
		var proj := (p_center - origin).dot(dir)
		if proj > 0.5 and proj < dist + 0.4:
			var closest := origin + dir * proj
			if closest.distance_to(p_center) <= 1.15:
				_laser_sweep_hit_cd = 0.42
				_player.take_damage(_shot_damage, origin, 7.5, "LASER BEAM")


func _process_seeker_bomb(delta: float) -> void:
	if _bomb_stun_timer > 0.0:
		_bomb_stun_timer = maxf(0.0, _bomb_stun_timer - delta)
	if _bomb_beep_cd > 0.0:
		_bomb_beep_cd = maxf(0.0, _bomb_beep_cd - delta)

	var p_target := _player.global_position + Vector3(0.0, 1.05, 0.0)
	var to_p := p_target - get_aim_target_pos()
	var dist := to_p.length()
	var dir := to_p / maxf(dist, 0.001)

	var flat_d := Vector3(to_p.x, 0.0, to_p.z)
	if flat_d.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-flat_d.x, -flat_d.z), clampf(12.0 * delta, 0.0, 1.0))

	if _bomb_fuse_active:
		_bomb_fuse_t += delta
		var fuse_prog := clampf(_bomb_fuse_t / maxf(_charge_duration, 0.05), 0.0, 1.0)
		velocity = velocity.lerp(dir * (_move_speed * 0.22), clampf(10.0 * delta, 0.0, 1.0))
		move_and_slide()
		if _bomb_ring_root != null:
			_bomb_ring_root.visible = true
			_bomb_ring_root.global_position = get_aim_target_pos()
			var strobe := 0.5 + 0.5 * sin(_hover_t * (28.0 + fuse_prog * 44.0))
			if _bomb_outer_ring != null and _bomb_outer_mat != null:
				_bomb_outer_ring.scale = Vector3(6.8, 0.38 + strobe * 0.24, 6.8)
				_bomb_outer_mat.albedo_color = Color(1.0, 0.20, 0.14, 0.72 + strobe * 0.26)
			if _bomb_inner_ring != null and _bomb_inner_mat != null:
				var ir := lerpf(0.9, 6.8, fuse_prog)
				_bomb_inner_ring.scale = Vector3(ir, 0.55, ir)
				_bomb_inner_mat.albedo_color = Color(1.0, 0.78, 0.22, 0.85).lerp(Color(1.0, 0.18, 0.12, 0.98), fuse_prog)
			if _bomb_sphere_mesh != null and _bomb_sphere_mat != null:
				var sr := lerpf(1.2, 6.8, fuse_prog)
				_bomb_sphere_mesh.scale = Vector3.ONE * sr
				_bomb_sphere_mat.albedo_color = Color(1.0, 0.26, 0.14, 0.08 + 0.14 * fuse_prog + 0.06 * strobe)
		if _bomb_beep_cd <= 0.0:
			_bomb_beep_cd = lerpf(0.20, 0.08, fuse_prog)
			KineticAudio.play_world_3d("enemy_charge", get_aim_target_pos(), 0.5, lerpf(1.65, 2.25, fuse_prog), 0.03, 24.0, 150.0, KineticAudio.BUS_WORLD)
		if _bomb_fuse_t >= _charge_duration:
			_detonate_seeker_bomb()
		return

	if _bomb_ring_root != null:
		_bomb_ring_root.visible = false

	if dist > _aggro_range:
		velocity = velocity.move_toward(Vector3.ZERO, 12.0 * delta)
		move_and_slide()
		return

	var want_spd := _move_speed * (1.15 if dist > 22.0 else 1.0)
	var steer := 2.4 if _bomb_stun_timer > 0.0 else 5.8
	velocity = velocity.lerp(dir * want_spd, clampf(steer * delta, 0.0, 1.0))
	move_and_slide()

	if dist < 14.5 and _bomb_beep_cd <= 0.0:
		_bomb_beep_cd = clampf(dist / 24.0, 0.16, 0.48)
		KineticAudio.play_world_3d("enemy_charge", get_aim_target_pos(), -4.0, 1.48, 0.05, 18.0, 125.0, KineticAudio.BUS_WORLD)

	if dist <= 5.2 and _bomb_stun_timer <= 0.0:
		_bomb_fuse_active = true
		_bomb_fuse_t = 0.0
		_bomb_beep_cd = 0.0
		KineticAudio.play_world_3d("enemy_charge", get_aim_target_pos(), 1.5, 1.72, 0.03, 24.0, 155.0, KineticAudio.BUS_WORLD)
		if _player != null and is_instance_valid(_player):
			_player._spawn_fx_ring(get_aim_target_pos(), Vector3.UP, Color(1.0, 0.28, 0.14), 0.42, 6.8)


func _detonate_seeker_bomb() -> void:
	_bomb_self_detonated = true
	if _bomb_ring_root != null:
		_bomb_ring_root.visible = false
	var blast_pos := get_aim_target_pos()
	if _player != null and is_instance_valid(_player):
		var p_center := _player.global_position + Vector3(0.0, 0.95, 0.0)
		if blast_pos.distance_to(p_center) <= 6.8:
			var space := get_world_3d().direct_space_state if is_inside_tree() else null
			var blocked := false
			if space != null:
				var bq := PhysicsRayQueryParameters3D.create(blast_pos, p_center, 1)
				bq.collide_with_areas = false
				bq.collide_with_bodies = true
				bq.hit_from_inside = true
				bq.hit_back_faces = true
				blocked = not space.intersect_ray(bq).is_empty()
			if not blocked:
				_player.take_damage(_shot_damage, blast_pos, 12.0, "SEEKER BLAST")
	_die(blast_pos, Vector3.ZERO)


func _process_swarm_mite(delta: float) -> void:
	var p_target := _player.global_position + Vector3(0.0, 1.02, 0.0)
	var to_p := p_target - get_aim_target_pos()
	var dist := to_p.length()
	var dir := to_p / maxf(dist, 0.001)
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	var weave := side * sin(_hover_t * 5.2 + _patrol_phase) * 0.28 + Vector3.UP * cos(_hover_t * 4.4 + _patrol_phase) * 0.18
	var want_dir := (dir + weave).normalized()
	velocity = velocity.lerp(want_dir * _move_speed, clampf(6.8 * delta, 0.0, 1.0))
	move_and_slide()

	if dist <= 1.75:
		_player.take_damage(_shot_damage, get_aim_target_pos(), 3.2, "SWARM MITE")
		_die_mite_pop()


func _process_skirmisher(delta: float) -> void:
	var to_player := (_player.global_position + Vector3(0.0, 1.05, 0.0)) - _get_eye_pos()
	var dist := to_player.length()
	if dist > _aggro_range:
		_state = AIState.IDLE
		if _laser_root != null:
			_laser_root.visible = false
		return

	var proj_ref_spd := 36.0 if enemy_type == EnemyType.INTERCEPTOR else 25.0
	var lead_t := clampf(dist / proj_ref_spd, 0.0, 0.36)
	var true_p_vel := _player.velocity * _player.movement_time_scale
	var predicted_p := _player.global_position + Vector3(0.0, 1.02, 0.0) + true_p_vel * lead_t
	var to_player_lead := predicted_p - _get_eye_pos()

	var flat_to_p := Vector3(to_player.x, 0.0, to_player.z)
	if flat_to_p.length_squared() > 0.01 and _state != AIState.LOCKED:
		var target_yaw := atan2(-flat_to_p.x, -flat_to_p.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(7.5 * delta, 0.0, 1.0))

	match _state:
		AIState.IDLE:
			_steer_deterministic_patrol(delta, 0.85)
			if _laser_root != null:
				_laser_root.visible = false
			_state_timer -= delta
			if _state_timer <= 0.0:
				_begin_aiming(to_player_lead.normalized())
		AIState.REPOSITION:
			if _laser_root != null:
				_laser_root.visible = false
			_state_timer -= delta
			_steer_deterministic_patrol(delta, 1.0)
			if _state_timer <= 0.0:
				_begin_aiming(to_player_lead.normalized())
		AIState.AIMING:
			_steer_deterministic_patrol(delta, 0.65)
			_state_timer += delta
			var desired_dir := to_player_lead.normalized()
			var progress := clampf(_state_timer / maxf(_charge_duration, 0.1), 0.0, 1.0)
			var track_scale := lerpf(1.0, 0.56, smoothstep(0.60, 1.0, progress))
			_aim_dir = _rotate_dir_toward(_aim_dir, desired_dir, _track_rate_rad * track_scale * delta)
			_update_laser_visual(progress, false)
			if _state_timer >= _charge_duration:
				_state = AIState.LOCKED
				_state_timer = 0.0
				_burst_left = _burst_count
				_burst_step = 0
				_burst_cd = 0.0
				_interceptor_dash_timer = _lock_duration
				_interceptor_mine_cd = 0.05
				_interceptor_hit_this_dash = false
		AIState.LOCKED:
			if enemy_type == EnemyType.INTERCEPTOR:
				_process_interceptor_dash(delta)
			else:
				velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
				move_and_slide()
				_state_timer += delta
				if _burst_step > 0:
					_aim_dir = _rotate_dir_toward(_aim_dir, to_player_lead.normalized(), 1.45 * delta)
				_update_laser_visual(1.0, true)
				if _state_timer >= _lock_duration:
					_burst_cd -= delta
					if _burst_cd <= 0.0:
						_fire_skirmisher_wave(_burst_step)
						_burst_step += 1
						_burst_left -= 1
						if _burst_left <= 0:
							_state = AIState.COOLDOWN
							_state_timer = _get_coordinated_cooldown()
							if _laser_root != null:
								_laser_root.visible = false
						else:
							_burst_cd = 0.16
		AIState.COOLDOWN:
			_steer_deterministic_patrol(delta, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				if patrol_radius > 1.5 or vertical_range > 1.0:
					_state = AIState.REPOSITION
					_state_timer = 0.65
				else:
					_begin_aiming(to_player_lead.normalized())


func _process_interceptor_dash(delta: float) -> void:
	if _laser_root != null:
		_laser_root.visible = false
	_interceptor_dash_timer -= delta
	_interceptor_mine_cd -= delta
	velocity = _aim_dir * 34.0
	var flat_d := Vector3(_aim_dir.x, 0.0, _aim_dir.z)
	if flat_d.length_squared() > 0.01:
		rotation.y = atan2(-flat_d.x, -flat_d.z)
	move_and_slide()

	if _interceptor_mine_cd <= 0.0:
		_interceptor_mine_cd = 0.18
		_spawn_enemy_orb(global_position + Vector3(0.0, 1.25, 0.0), _aim_dir * 14.0, _base_color, 18.0, 1.0, 4.5, EnemyProjectile.ProjMode.SEEKER, 5.0)

	if not _interceptor_hit_this_dash and global_position.distance_to(_player.global_position) <= 2.45:
		_interceptor_hit_this_dash = true
		_player.take_damage(_shot_damage, global_position, 9.5, "STALKER DASH")

	if _interceptor_dash_timer <= 0.0 or is_on_wall():
		velocity = velocity * 0.25
		_state = AIState.COOLDOWN
		_state_timer = _get_coordinated_cooldown()


func _sample_deterministic_orbit_pos(t: float) -> Vector3:
	var r := maxf(patrol_radius * 0.78, 3.0)
	var vr := vertical_range * 0.72
	var ang_s := _patrol_phase + t * 0.92 * _patrol_dir_sign
	var sx := sin(ang_s) * r
	var sz := sin(ang_s * 2.0) * (r * 0.48)
	var sy := sin(ang_s * 0.85) * vr
	return _home_pos + Vector3(sx, sy, sz)


func _steer_deterministic_patrol(delta: float, speed_scale: float) -> void:
	if patrol_radius <= 1.5 and vertical_range <= 0.5:
		velocity = velocity.move_toward(Vector3.ZERO, 20.0 * delta)
		move_and_slide()
		return
	_patrol_clock += delta * speed_scale
	var target_pt := _sample_deterministic_orbit_pos(_patrol_clock)
	var diff := target_pt - global_position
	var dist_d := diff.length()
	if dist_d > 0.05:
		var desired := diff.normalized() * minf(_move_speed * speed_scale * 1.25, dist_d * 6.5)
		velocity = velocity.lerp(desired, clampf(10.0 * delta, 0.0, 1.0))
	else:
		velocity = velocity.move_toward(Vector3.ZERO, 18.0 * delta)
	move_and_slide()


func _get_coordinated_cooldown() -> float:
	var active_shooters := 0
	if not arena_id.is_empty():
		for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
			var peer := n as KineticEnemy
			if peer == null or peer == self or not peer.is_alive or not peer.is_spawned or peer.arena_id != arena_id:
				continue
			if peer._state == AIState.AIMING or peer._state == AIState.LOCKED:
				active_shooters += 1
	var stagger := float(_spawn_order_slot % 3) * 0.18
	var pressure_scale := 0.85 if active_shooters == 0 else (1.05 if active_shooters <= 2 else 1.26)
	return clampf(_cooldown_duration * pressure_scale + stagger, 0.65, 1.65)


func _begin_aiming(initial_dir: Vector3) -> void:
	_state = AIState.AIMING
	_state_timer = 0.0
	_aim_dir = initial_dir.normalized()
	KineticAudio.play_world_3d("enemy_charge", _get_eye_pos(), -6.5, 1.05, 0.06, 16.0, 115.0, KineticAudio.BUS_WORLD)


func _rotate_dir_toward(cur_dir: Vector3, target_dir: Vector3, max_angle: float) -> Vector3:
	var c := cur_dir.normalized()
	var t := target_dir.normalized()
	var d := clampf(c.dot(t), -1.0, 1.0)
	var ang := acos(d)
	if ang <= max_angle or ang < 0.0001:
		return t
	var frac := max_angle / ang
	return c.slerp(t, clampf(frac, 0.0, 1.0)).normalized()


func _update_laser_visual(charge_t: float, is_locked: bool) -> void:
	if _laser_root == null or _laser_mesh == null:
		return
	var origin := _get_eye_pos()
	var end_pt := origin + _aim_dir * (_aggro_range + 10.0)

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.hit_from_inside = true
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		end_pt = hit["position"]

	var diff := end_pt - origin
	var dist := diff.length()
	if dist < 0.1:
		_laser_root.visible = false
		return

	_laser_root.visible = true
	var dir := diff / dist
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := up_ref.cross(dir).normalized()
	var fwd := dir.cross(right).normalized()
	_laser_mesh.global_position = (origin + end_pt) * 0.5
	_laser_mesh.global_basis = Basis(right, dir, fwd)

	var is_monolith := (enemy_type == EnemyType.LASER_MONOLITH)
	var pulse := 0.5 + 0.5 * sin(_hover_t * (54.0 if (is_locked or charge_t > 0.62) else 18.0))
	var thick := (1.4 + 1.2 * pulse) if (is_monolith and charge_t > 0.62) else (1.8 if is_locked else 0.95)
	_laser_mesh.scale = Vector3(thick, dist, thick)

	if is_locked:
		_laser_mat.albedo_color = Color(1.0, 0.18, 0.18, 0.95).lerp(Color(1.0, 0.96, 0.90, 0.98), pulse * 0.6)
	elif is_monolith and charge_t > 0.62:
		_laser_mat.albedo_color = Color(1.0, 0.24, 0.16, 0.85).lerp(Color(1.0, 0.92, 0.42, 0.95), pulse)
	elif charge_t < 0.55:
		var col_a := Color(0.96, 0.76, 0.34, 0.58) if is_monolith else Color(0.76, 0.78, 0.80, 0.46)
		_laser_mat.albedo_color = col_a
	else:
		var warn_t := clampf((charge_t - 0.55) / 0.45, 0.0, 1.0)
		_laser_mat.albedo_color = Color(0.88, 0.56, 0.28, 0.72).lerp(Color(0.96, 0.22, 0.18, 0.92), warn_t)


func _spawn_enemy_orb(origin: Vector3, vel: Vector3, col: Color, dmg: float, orb_scale: float, max_life: float = 6.5, p_mode: EnemyProjectile.ProjMode = EnemyProjectile.ProjMode.ORB, knock: float = 5.5, src_label: String = "") -> void:
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node == null:
		return
	if p_mode != EnemyProjectile.ProjMode.RING and is_inside_tree():
		var space := get_world_3d().direct_space_state
		var eye_p := _get_eye_pos()
		if eye_p.distance_squared_to(origin) > 0.0004:
			var sq := PhysicsRayQueryParameters3D.create(eye_p, origin, 1)
			sq.collide_with_areas = false
			sq.collide_with_bodies = true
			sq.hit_from_inside = true
			sq.hit_back_faces = true
			if not space.intersect_ray(sq).is_empty():
				return
	var orb := EnemyProjectile.new()
	parent_node.add_child(orb)
	orb.setup(origin, vel, col, dmg, orb_scale, _player, max_life, p_mode, knock, src_label)


func _fire_skirmisher_wave(step_idx: int) -> void:
	var origin := _get_eye_pos()
	var fwd := _aim_dir.normalized()
	var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := fwd.cross(up_ref).normalized()
	var up_v := right.cross(fwd).normalized()

	if enemy_type == EnemyType.HOLLOW_ORB:
		KineticAudio.play_world_3d("enemy_shot_burst", origin, -2.5, 0.88, 0.08, 18.0, 140.0, KineticAudio.BUS_WEAPONS)
		var fan := [-0.30, -0.15, 0.0, 0.15, 0.30]
		for ang_off: float in fan:
			var d := (fwd + right * ang_off).normalized()
			_spawn_enemy_orb(origin + d * 1.1, d * 18.5, _base_color, _shot_damage, 0.88, 5.5, EnemyProjectile.ProjMode.ORB, 3.5, "HOLLOW ORB")
		return

	if enemy_type == EnemyType.CINDER_SKULL:
		KineticAudio.play_world_3d("enemy_shot_burst", origin, -3.0, 1.18 + float(step_idx) * 0.08, 0.08, 18.0, 135.0, KineticAudio.BUS_WEAPONS)
		var offsets: Array[Vector2] = [Vector2(-0.16, 0.0), Vector2(0.16, 0.0), Vector2(0.0, 0.14), Vector2(0.0, -0.14)]
		if step_idx % 2 != 0:
			offsets = [Vector2(-0.13, 0.11), Vector2(0.13, 0.11), Vector2(-0.13, -0.11), Vector2(0.13, -0.11)]
		for off: Vector2 in offsets:
			var d := (fwd + right * off.x + up_v * off.y).normalized()
			_spawn_enemy_orb(origin + d * 1.0, d * 19.5, _base_color, _shot_damage, 0.80, 5.2, EnemyProjectile.ProjMode.ORB, 3.0, "CINDER BOLT")
		return

	KineticAudio.play_world_3d("enemy_shot_burst", origin, -1.5, 1.02 + float(step_idx) * 0.06, 0.06, 20.0, 150.0, KineticAudio.BUS_WEAPONS)
	if step_idx == 1:
		_spawn_enemy_orb(origin + fwd * 1.1, fwd * 25.0, _base_color, _shot_damage, 1.05, 5.5, EnemyProjectile.ProjMode.BLADE, 6.2, "WRAITH BLADE")
	else:
		var spread := [-0.09, 0.0, 0.09]
		for s: float in spread:
			var d := (fwd + right * s).normalized()
			_spawn_enemy_orb(origin + d * 1.1, d * 26.5, _base_color, _shot_damage * 0.85, 0.95, 5.5, EnemyProjectile.ProjMode.ORB, 5.0, "WRAITH BOLT")
