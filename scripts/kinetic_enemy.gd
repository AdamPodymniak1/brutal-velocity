@tool
class_name KineticEnemy
extends CharacterBody3D


const ENEMY_RAGDOLL_SCRIPT := preload("res://scripts/enemy_ragdoll.gd")
const SPAWN_FX_SHADER: Shader = preload("res://shaders/enemy_spawn_25d.gdshader")


enum EnemyType {
	STRIKER,
	RAIL_SNIPER,
	SWEEPER,
	RUSHER,
	BOMBARDIER,
	INTERCEPTOR,
}

enum AIState {
	IDLE,
	REPOSITION,
	AIMING,
	LOCKED,
	COOLDOWN,
	DEAD,
}

@export_enum("Striker (Fast Shot)", "Rail Sniper (Slow Laser)", "Sweeper (Burst Flanker)", "Rusher (Melee Chaser)", "Bombardier (Mortar Siege)", "Interceptor (Blink Dash)") var enemy_type: int = 0:
	set(v):
		enemy_type = clampi(v, 0, 5)
		if is_inside_tree():
			_rebuild_visuals()

@export var arena_id: String = ""
@export var patrol_radius: float = 8.5
@export var vertical_range: float = 0.0
@export var respawn_on_death_sec: float = 0.0
@export var spawn_on_arena_enter: bool = false

var max_hp: float = 65.0
var hp: float = 65.0
var is_alive: bool = true
var is_spawned: bool = true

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
var _rusher_leap_cd: float = 0.0
var _rusher_stun_timer: float = 0.0
var _rusher_contact_cd: float = 0.0
var _rusher_hit_this_lunge: bool = false
var _interceptor_dash_timer: float = 0.0
var _interceptor_mine_cd: float = 0.0
var _interceptor_hit_this_dash: bool = false

var _charge_duration: float = 0.85
var _lock_duration: float = 0.18
var _track_rate_rad: float = 1.55
var _shot_damage: float = 22.0
var _aggro_range: float = 68.0
var _move_speed: float = 7.5
var _burst_count: int = 1
var _cooldown_duration: float = 1.15
var _base_color: Color = Color(1.0, 0.28, 0.24)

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
var _hp_bar_bg: MeshInstance3D
var _hp_bar_fill: MeshInstance3D
var _laser_root: Node3D
var _laser_mesh: MeshInstance3D
var _laser_mat: StandardMaterial3D
var _shot_fx_timer: float = 0.0
var _shot_fx_mesh: MeshInstance3D
var _shot_fx_mat: StandardMaterial3D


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


func _apply_archetype_stats() -> void:
	match enemy_type:
		EnemyType.RAIL_SNIPER:
			max_hp = 115.0
			_charge_duration = 0.98
			_lock_duration = 0.20
			_track_rate_rad = 1.48
			_shot_damage = 34.0
			_aggro_range = 165.0
			_move_speed = 7.5
			_burst_count = 2
			_cooldown_duration = 0.95
			_base_color = Color(0.86, 0.66, 0.26)
		EnemyType.SWEEPER:
			max_hp = 95.0
			_charge_duration = 0.45
			_lock_duration = 0.12
			_track_rate_rad = 1.72
			_shot_damage = 20.0
			_aggro_range = 145.0
			_move_speed = 14.5
			_burst_count = 5
			_cooldown_duration = 0.80
			_base_color = Color(0.66, 0.42, 0.78)
		EnemyType.RUSHER:
			max_hp = 75.0
			_charge_duration = 0.30
			_lock_duration = 0.38
			_track_rate_rad = 5.5
			_shot_damage = 22.0
			_aggro_range = 175.0
			_move_speed = 15.5
			_burst_count = 1
			_cooldown_duration = 0.82
			_base_color = Color(0.86, 0.22, 0.24)
		EnemyType.BOMBARDIER:
			max_hp = 125.0
			_charge_duration = 0.86
			_lock_duration = 0.16
			_track_rate_rad = 1.40
			_shot_damage = 24.0
			_aggro_range = 175.0
			_move_speed = 6.2
			_burst_count = 2
			_cooldown_duration = 1.25
			_base_color = Color(0.46, 0.76, 0.30)
		EnemyType.INTERCEPTOR:
			max_hp = 90.0
			_charge_duration = 0.62
			_lock_duration = 0.48
			_track_rate_rad = 2.60
			_shot_damage = 24.0
			_aggro_range = 170.0
			_move_speed = 15.0
			_burst_count = 1
			_cooldown_duration = 1.05
			_base_color = Color(0.28, 0.72, 0.78)
		_:
			max_hp = 85.0
			_charge_duration = 0.56
			_lock_duration = 0.13
			_track_rate_rad = 2.10
			_shot_damage = 22.0
			_aggro_range = 145.0
			_move_speed = 12.2
			_burst_count = 3
			_cooldown_duration = 0.78
			_base_color = Color(0.84, 0.40, 0.22)
	hp = max_hp


func _configure_sprite_profile() -> void:
	_enemy_sprites = Sprite25DAtlas.get_abstract_enemy_textures(enemy_type)
	match enemy_type:
		EnemyType.RAIL_SNIPER:
			_sprite_height_m = 3.75
			_sprite_ref_px = 116.0
		EnemyType.SWEEPER:
			_sprite_height_m = 2.95
			_sprite_ref_px = 100.0
		EnemyType.RUSHER:
			_sprite_height_m = 2.55
			_sprite_ref_px = 92.0
		EnemyType.BOMBARDIER:
			_sprite_height_m = 3.45
			_sprite_ref_px = 112.0
		EnemyType.INTERCEPTOR:
			_sprite_height_m = 2.95
			_sprite_ref_px = 104.0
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

	if _state == AIState.AIMING or _state == AIState.LOCKED:
		_apply_sprite_state("attack", false)
		var pulse := 1.08 + 0.14 * sin(_anim_clock * 24.0) if _state == AIState.LOCKED else 1.04
		_sprite.modulate = Color(pulse, pulse, pulse, 1.0)
		return

	var fps := 5.2 if enemy_type == EnemyType.RUSHER else 3.4
	var tick := int(_anim_clock * fps)
	var key := "idle_a" if (tick % 2 == 0) else "idle_b"
	_apply_sprite_state(key, false)
	_sprite.modulate = Color.WHITE


func _get_hover_y() -> float:
	if enemy_type == EnemyType.RUSHER:
		return 0.38
	if enemy_type == EnemyType.STRIKER:
		return 0.44
	return 0.48


func _rebuild_visuals() -> void:
	_apply_archetype_stats()
	_configure_sprite_profile()
	for child in get_children():
		remove_child(child)
		child.queue_free()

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

	var hp_bg_mat := StandardMaterial3D.new()
	hp_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hp_bg_mat.albedo_color = Color(0.06, 0.07, 0.09, 0.85)
	hp_bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_bg = MeshInstance3D.new()
	var bg_m := QuadMesh.new()
	bg_m.size = Vector2(1.9, 0.22)
	_hp_bar_bg.mesh = bg_m
	_hp_bar_bg.material_override = hp_bg_mat
	_hp_bar_bg.position = Vector3(0.0, 3.35, 0.0)
	_hp_bar_bg.visible = false
	_visual_root.add_child(_hp_bar_bg)

	var hp_fill_mat := StandardMaterial3D.new()
	hp_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hp_fill_mat.albedo_color = _base_color
	hp_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_fill = MeshInstance3D.new()
	var fl_m := QuadMesh.new()
	fl_m.size = Vector2(1.82, 0.14)
	_hp_bar_fill.mesh = fl_m
	_hp_bar_fill.material_override = hp_fill_mat
	_hp_bar_fill.position = Vector3(0.0, 3.35, 0.0)
	_hp_bar_fill.visible = false
	_visual_root.add_child(_hp_bar_fill)

	var col := CollisionShape3D.new()
	col.name = "EnemyCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.92
	cap.height = 2.65
	col.shape = cap
	col.position = Vector3(0.0, 1.45, 0.0)
	add_child(col)

	_laser_root = Node3D.new()
	_laser_root.name = "AimLaser"
	_laser_root.top_level = true
	_laser_root.visible = false
	add_child(_laser_root)

	_laser_mat = StandardMaterial3D.new()
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_mat.albedo_color = Color(0.20, 0.92, 1.0, 0.72)

	_laser_mesh = MeshInstance3D.new()
	var l_cyl := CylinderMesh.new()
	l_cyl.top_radius = 0.045
	l_cyl.bottom_radius = 0.045
	l_cyl.height = 1.0
	l_cyl.radial_segments = 6
	_laser_mesh.mesh = l_cyl
	_laser_mesh.material_override = _laser_mat
	_laser_root.add_child(_laser_mesh)

	_shot_fx_mat = StandardMaterial3D.new()
	_shot_fx_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shot_fx_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shot_fx_mat.albedo_color = Color(1.0, 0.90, 0.55, 0.95)
	_shot_fx_mesh = MeshInstance3D.new()
	_shot_fx_mesh.top_level = true
	_shot_fx_mesh.visible = false
	var s_cyl := CylinderMesh.new()
	s_cyl.top_radius = 0.12
	s_cyl.bottom_radius = 0.12
	s_cyl.height = 1.0
	s_cyl.radial_segments = 6
	_shot_fx_mesh.mesh = s_cyl
	_shot_fx_mesh.material_override = _shot_fx_mat
	add_child(_shot_fx_mesh)

	_spawn_fx_root = Node3D.new()
	_spawn_fx_root.name = "SpawnRiftFX"
	_spawn_fx_root.visible = false
	add_child(_spawn_fx_root)

	_spawn_rift_mat = ShaderMaterial.new()
	_spawn_rift_mat.shader = SPAWN_FX_SHADER
	_spawn_rift_mat.set_shader_parameter(&"progress", 0.0)
	_spawn_rift_mat.set_shader_parameter(&"is_sigil", 0.0)
	_spawn_rift_mat.set_shader_parameter(&"seed_val", randf() * 41.0)

	var rift_q := QuadMesh.new()
	rift_q.size = Vector2(2.75, 4.55)
	for ri in range(2):
		var r_mi := MeshInstance3D.new()
		r_mi.mesh = rift_q
		r_mi.material_override = _spawn_rift_mat
		r_mi.position = Vector3(0.0, 2.05, 0.0)
		r_mi.rotation.y = float(ri) * (PI * 0.5)
		r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spawn_fx_root.add_child(r_mi)

	_spawn_sigil_mat = ShaderMaterial.new()
	_spawn_sigil_mat.shader = SPAWN_FX_SHADER
	_spawn_sigil_mat.set_shader_parameter(&"progress", 0.0)
	_spawn_sigil_mat.set_shader_parameter(&"is_sigil", 1.0)
	_spawn_sigil_mat.set_shader_parameter(&"seed_val", randf() * 41.0)

	var sigil_q := QuadMesh.new()
	sigil_q.size = Vector2(3.35, 3.35)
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


func _reset_internal_state() -> void:
	_compute_deterministic_seed()
	is_alive = true
	hp = max_hp
	_state = AIState.IDLE
	_state_timer = 0.24 + float(_spawn_order_slot % 3) * 0.16
	_patrol_clock = 0.0
	_hover_t = 0.0
	_burst_left = 0
	_burst_cd = 0.0
	_hit_flash = 0.0
	_respawn_timer = 0.0
	_shot_fx_timer = 0.0
	_rusher_leap_cd = 0.0
	_rusher_stun_timer = 0.0
	_rusher_contact_cd = 0.0
	_rusher_hit_this_lunge = false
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
	if _shot_fx_mesh != null:
		_shot_fx_mesh.visible = false
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false
	if _hp_bar_fill != null:
		_hp_bar_fill.visible = false


func trigger_spawn_effect(delay_sec: float = 0.0) -> void:
	_compute_deterministic_seed()
	is_alive = true
	is_spawned = true
	hp = max_hp
	_death_active = false
	_death_clock = 0.0
	_corpse_grounded = false
	_corpse_vel_y = 0.0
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


func activate_arena_spawn(aid: String) -> void:
	if not spawn_on_arena_enter or aid != arena_id or is_spawned or not is_alive:
		return
	trigger_spawn_effect(0.06 + float(_spawn_order_slot) * 0.045)


func reset_enemy() -> void:
	global_position = _home_pos
	velocity = Vector3.ZERO
	_reset_internal_state()


func get_aim_target_pos() -> Vector3:
	return global_position + Vector3(0.0, 1.55, 0.0)


func get_archetype_color() -> Color:
	return _base_color


func get_threat_lock_level() -> float:
	if not is_alive or not is_spawned or _player == null or not is_instance_valid(_player):
		return 0.0
	if _state == AIState.LOCKED:
		return 1.0
	if _state == AIState.AIMING:
		var prog := clampf(_state_timer / maxf(_charge_duration, 0.1), 0.0, 1.0)
		if prog >= 0.45:
			var to_p := (_player.global_position + Vector3(0.0, 1.0, 0.0) - _get_eye_pos()).normalized()
			if _aim_dir.dot(to_p) > 0.86:
				return lerpf(0.35, 0.85, clampf((prog - 0.45) / 0.55, 0.0, 1.0))
	return 0.0


func _get_eye_pos() -> Vector3:
	return global_position + Vector3(0.0, 2.15 if enemy_type == EnemyType.RAIL_SNIPER else 1.72, 0.0)


func take_damage(amount: float, hit_pos: Vector3, knockback: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive or not is_spawned:
		return false
	hp -= amount
	_hit_flash = 0.14
	if knockback.length_squared() > 0.01:
		if enemy_type == EnemyType.RUSHER:
			velocity += Vector3(knockback.x * 1.15, maxf(knockback.y * 0.65, 0.0) + 5.0, knockback.z * 1.15)
			_rusher_stun_timer = 0.36
		else:
			var kb_y := knockback.y * 0.55 if vertical_range > 0.1 else 0.0
			velocity += Vector3(knockback.x * 0.92, kb_y, knockback.z * 0.92)
	if _hp_bar_bg != null and _hp_bar_fill != null:
		_hp_bar_bg.visible = true
		_hp_bar_fill.visible = true
		_hp_bar_fill.scale.x = clampf(hp / maxf(max_hp, 1.0), 0.02, 1.0)
	if hp <= 0.0:
		_die(hit_pos, knockback)
		return true
	var armor_k := "armor_hit_0%d" % ((randi() % 3) + 1)
	KineticAudio.play_world_3d(armor_k, hit_pos, -3.5, 1.02, 0.10, 18.0, 130.0, KineticAudio.BUS_WORLD)
	return false


func _die(_hit_pos: Vector3, _knockback: Vector3) -> void:
	is_alive = false
	_state = AIState.DEAD
	collision_layer = 0
	var collapse_k := "enemy_collapse_0%d" % ((randi() % 3) + 1)
	KineticAudio.play_world_3d(collapse_k, global_position + Vector3(0.0, 1.2, 0.0), 0.5, 0.92, 0.08, 22.0, 160.0, KineticAudio.BUS_WORLD)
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
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = false
	if _hp_bar_fill != null:
		_hp_bar_fill.visible = false
	if _player != null and is_instance_valid(_player):
		var burst_pos := global_position + Vector3(0.0, 1.45, 0.0)
		_player._spawn_fx_ring(burst_pos, Vector3.UP, _base_color, 0.42, 6.2)
		_player._spawn_fx_ring(burst_pos, Vector3.RIGHT, Color(1.0, 0.94, 0.78), 0.30, 4.4)
		_player._spawn_fx_spark_burst(burst_pos, _base_color, 12, 16.5, 0.13, 0.55, 0.70)
		_player._spawn_fx_spark_burst(burst_pos, Color(1.0, 0.96, 0.85), 6, 12.0, 0.09, 0.42, 0.50)
	if _laser_root != null:
		_laser_root.visible = false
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
		var dur := 0.62
		var p := clampf(_spawn_anim_t / dur, 0.0, 1.0)
		if not _spawn_audio_done:
			_spawn_audio_done = true
			if _spawn_fx_root != null:
				_spawn_fx_root.visible = true
			KineticAudio.play_world_3d("enemy_charge", global_position + Vector3(0.0, 1.6, 0.0), -2.5, 0.72, 0.05, 22.0, 165.0, KineticAudio.BUS_WORLD)
		if _spawn_rift_mat != null:
			_spawn_rift_mat.set_shader_parameter(&"progress", p)
		if _spawn_sigil_mat != null:
			_spawn_sigil_mat.set_shader_parameter(&"progress", p)
		if p >= 0.36:
			if not _spawn_snap_done:
				_spawn_snap_done = true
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
		return

	_hover_t += delta
	if _visual_root != null:
		if enemy_type == EnemyType.RUSHER:
			_visual_root.position.y = sin(_hover_t * 6.5 + _patrol_phase) * 0.16
		elif enemy_type == EnemyType.RAIL_SNIPER or enemy_type == EnemyType.BOMBARDIER:
			_visual_root.position.y = sin(_hover_t * 1.9 + _patrol_phase) * 0.14
		else:
			_visual_root.position.y = sin(_hover_t * 3.1 + _patrol_phase) * 0.18

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)

	_update_25d_sprite(delta)

	if enemy_type == EnemyType.RUSHER:
		_process_rusher(delta)
		return

	var to_player := (_player.global_position + Vector3(0.0, 1.05, 0.0)) - _get_eye_pos()
	var dist := to_player.length()
	if dist > _aggro_range:
		_state = AIState.IDLE
		if _laser_root != null:
			_laser_root.visible = false
		return

	var proj_ref_spd := 25.0
	if enemy_type == EnemyType.SWEEPER:
		proj_ref_spd = 23.5
	elif enemy_type == EnemyType.RAIL_SNIPER:
		proj_ref_spd = 130.0
	elif enemy_type == EnemyType.BOMBARDIER:
		proj_ref_spd = 24.0
	elif enemy_type == EnemyType.INTERCEPTOR:
		proj_ref_spd = 36.0
	var lead_t := clampf(dist / proj_ref_spd, 0.0, 0.44)
	if enemy_type == EnemyType.RAIL_SNIPER:
		lead_t = clampf(dist / 160.0, 0.0, 0.12)
	elif enemy_type == EnemyType.BOMBARDIER:
		lead_t = clampf(dist / 24.0, 0.0, 0.68)
	elif enemy_type == EnemyType.INTERCEPTOR:
		lead_t = clampf(dist / 36.0, 0.0, 0.30)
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
			if enemy_type == EnemyType.RAIL_SNIPER:
				var diff := _move_target - global_position
				if vertical_range <= 0.1:
					diff.y = 0.0
				if diff.length() < 0.85 or _state_timer <= 0.0:
					velocity = Vector3.ZERO
					_begin_aiming(to_player_lead.normalized())
				else:
					var desired := diff.normalized() * _move_speed
					velocity.x = lerpf(velocity.x, desired.x, clampf(9.0 * delta, 0.0, 1.0))
					velocity.z = lerpf(velocity.z, desired.z, clampf(9.0 * delta, 0.0, 1.0))
					velocity.y = lerpf(velocity.y, desired.y, clampf(9.0 * delta, 0.0, 1.0)) if vertical_range > 0.1 else 0.0
					move_and_slide()
			else:
				_steer_deterministic_patrol(delta, 1.0)
				if _state_timer <= 0.0:
					_begin_aiming(to_player_lead.normalized())
		AIState.AIMING:
			if enemy_type == EnemyType.RAIL_SNIPER:
				velocity = velocity.move_toward(Vector3.ZERO, 22.0 * delta)
				move_and_slide()
			else:
				_steer_deterministic_patrol(delta, 0.65)
			_state_timer += delta
			var desired_dir := to_player_lead.normalized()
			var progress := clampf(_state_timer / maxf(_charge_duration, 0.1), 0.0, 1.0)
			var track_scale := lerpf(1.0, 0.56 if enemy_type != EnemyType.RAIL_SNIPER else 0.34, smoothstep(0.60, 1.0, progress))
			_aim_dir = _rotate_dir_toward(_aim_dir, desired_dir, _track_rate_rad * track_scale * delta)
			_update_laser_visual(progress, false)
			if _state_timer >= _charge_duration:
				_state = AIState.LOCKED
				_state_timer = 0.0
				_burst_left = _burst_count
				_burst_step = 0
				_burst_cd = 0.0
				_interceptor_dash_timer = _lock_duration
				_interceptor_mine_cd = 0.04
				_interceptor_hit_this_dash = false
		AIState.LOCKED:
			if enemy_type == EnemyType.INTERCEPTOR:
				_process_interceptor_dash(delta)
			else:
				velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
				move_and_slide()
				_state_timer += delta
				if enemy_type != EnemyType.RAIL_SNIPER and _burst_step > 0:
					_aim_dir = _rotate_dir_toward(_aim_dir, to_player_lead.normalized(), 1.45 * delta)
				_update_laser_visual(1.0, true)
				if _state_timer >= _lock_duration:
					_burst_cd -= delta
					if _burst_cd <= 0.0:
						_fire_bullet_hell_wave(_burst_step)
						_burst_step += 1
						_burst_left -= 1
						if _burst_left <= 0:
							_state = AIState.COOLDOWN
							_state_timer = _get_coordinated_cooldown()
							if _laser_root != null:
								_laser_root.visible = false
						else:
							if enemy_type == EnemyType.STRIKER:
								_burst_cd = 0.16
							elif enemy_type == EnemyType.RAIL_SNIPER:
								_burst_cd = 0.22
							elif enemy_type == EnemyType.BOMBARDIER:
								_burst_cd = 0.24
							else:
								_burst_cd = 0.10
		AIState.COOLDOWN:
			if enemy_type == EnemyType.RAIL_SNIPER:
				velocity = velocity.move_toward(Vector3.ZERO, 18.0 * delta)
				move_and_slide()
			else:
				_steer_deterministic_patrol(delta, 1.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				if patrol_radius > 1.5 or vertical_range > 1.0:
					_begin_reposition()
				else:
					_begin_aiming(to_player_lead.normalized())


func _process_rusher(delta: float) -> void:
	if global_position.y < _home_pos.y - 38.0:
		_die(global_position, velocity)
		return

	if _rusher_leap_cd > 0.0:
		_rusher_leap_cd = maxf(0.0, _rusher_leap_cd - delta)
	if _rusher_stun_timer > 0.0:
		_rusher_stun_timer = maxf(0.0, _rusher_stun_timer - delta)
	if _rusher_contact_cd > 0.0:
		_rusher_contact_cd = maxf(0.0, _rusher_contact_cd - delta)

	var p_target := _player.global_position + Vector3(0.0, 0.95, 0.0)
	var to_p := p_target - _get_eye_pos()
	var dist := to_p.length()
	var flat_to_p := Vector3(to_p.x, 0.0, to_p.z)
	var flat_dist := flat_to_p.length()
	var flat_dir := flat_to_p / maxf(flat_dist, 0.001)

	if flat_dist > 0.08 and _state != AIState.LOCKED:
		var target_yaw := atan2(-flat_dir.x, -flat_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(12.0 * delta, 0.0, 1.0))

	if dist > _aggro_range:
		if _laser_root != null:
			_laser_root.visible = false
		velocity.y -= 28.0 * delta
		velocity.x = lerpf(velocity.x, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		move_and_slide()
		return

	match _state:
		AIState.AIMING:
			velocity.y -= 28.0 * delta
			velocity.x = lerpf(velocity.x, flat_dir.x * 5.0, clampf(10.0 * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, flat_dir.z * 5.0, clampf(10.0 * delta, 0.0, 1.0))
			move_and_slide()
			_state_timer += delta
			_aim_dir = to_p.normalized()
			_update_laser_visual(clampf(_state_timer / maxf(_charge_duration, 0.05), 0.0, 1.0), false)
			if _state_timer >= _charge_duration:
				_state = AIState.LOCKED
				_state_timer = 0.0
				_rusher_hit_this_lunge = false
				if _laser_root != null:
					_laser_root.visible = false
				var lunge_v := _aim_dir * 25.5
				lunge_v.y = clampf(lunge_v.y + 4.4, 3.2, 15.0)
				velocity = lunge_v
		AIState.LOCKED:
			velocity.y -= 22.0 * delta
			move_and_slide()
			_state_timer += delta
			if not _rusher_hit_this_lunge and global_position.distance_to(_player.global_position) <= 2.35:
				_rusher_hit_this_lunge = true
				_player.take_damage(_shot_damage, global_position, 9.0)
				_state = AIState.COOLDOWN
				_state_timer = _cooldown_duration
				return
			if _state_timer >= _lock_duration or (is_on_wall() and _state_timer > 0.12):
				_state = AIState.COOLDOWN
				_state_timer = _cooldown_duration
		AIState.COOLDOWN:
			if _laser_root != null:
				_laser_root.visible = false
			velocity.y -= 28.0 * delta
			velocity.x = lerpf(velocity.x, 0.0, clampf(8.0 * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(8.0 * delta, 0.0, 1.0))
			move_and_slide()
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AIState.IDLE
		_:
			if _laser_root != null:
				_laser_root.visible = false
			velocity.y -= 28.0 * delta
			var steer_rate := 2.4 if _rusher_stun_timer > 0.0 else (11.5 if is_on_floor() else 4.2)
			var want_spd := _move_speed * (1.12 if flat_dist > 20.0 else 1.0)
			velocity.x = lerpf(velocity.x, flat_dir.x * want_spd, clampf(steer_rate * delta, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, flat_dir.z * want_spd, clampf(steer_rate * delta, 0.0, 1.0))
			if is_on_floor() and _rusher_leap_cd <= 0.0 and _rusher_stun_timer <= 0.0:
				var probe_start := global_position + flat_dir * 2.2 + Vector3(0.0, 0.65, 0.0)
				var probe_end := probe_start + Vector3(0.0, -4.0, 0.0)
				var space := get_world_3d().direct_space_state
				var pq := PhysicsRayQueryParameters3D.create(probe_start, probe_end, 1)
				pq.collide_with_areas = false
				pq.collide_with_bodies = true
				var ground_ahead := not space.intersect_ray(pq).is_empty()
				var dy_p := _player.global_position.y - global_position.y
				if (not ground_ahead and flat_dist > 3.5) or is_on_wall() or (dy_p > 2.4 and flat_dist < 28.0):
					var jump_y := clampf(14.5 + maxf(dy_p, 0.0) * 0.95, 14.5, 22.0)
					velocity.y = jump_y
					velocity.x = flat_dir.x * maxf(Vector2(velocity.x, velocity.z).length(), 18.0)
					velocity.z = flat_dir.z * maxf(Vector2(velocity.x, velocity.z).length(), 18.0)
					_rusher_leap_cd = 0.76
			move_and_slide()
			if _rusher_contact_cd <= 0.0 and global_position.distance_to(_player.global_position) <= 1.85:
				_rusher_contact_cd = 0.95
				_player.take_damage(_shot_damage * 0.75, global_position, 7.2)
			if dist <= 11.5 and _rusher_stun_timer <= 0.0:
				_state = AIState.AIMING
				_state_timer = 0.0
				_aim_dir = to_p.normalized()


func _process_interceptor_dash(delta: float) -> void:
	if _laser_root != null:
		_laser_root.visible = false
	_interceptor_dash_timer -= delta
	_interceptor_mine_cd -= delta
	velocity = _aim_dir * 36.0
	var flat_d := Vector3(_aim_dir.x, 0.0, _aim_dir.z)
	if flat_d.length_squared() > 0.01:
		rotation.y = atan2(-flat_d.x, -flat_d.z)
	move_and_slide()

	if _interceptor_mine_cd <= 0.0:
		_interceptor_mine_cd = 0.11
		var up_ref := Vector3.UP if absf(_aim_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var side_v := _aim_dir.cross(up_ref).normalized()
		var drift := side_v * (4.2 if (int(round(_hover_t * 20.0)) % 2 == 0) else -4.2)
		_spawn_enemy_orb(global_position + Vector3(0.0, 1.2, 0.0), drift, _base_color, 18.0, 1.0, 3.8, EnemyProjectile.ProjMode.ORB, 4.5)

	if not _interceptor_hit_this_dash and global_position.distance_to(_player.global_position) <= 2.45:
		_interceptor_hit_this_dash = true
		_player.take_damage(_shot_damage, global_position, 9.5)

	if _interceptor_dash_timer <= 0.0 or is_on_wall():
		velocity = velocity * 0.25
		_state = AIState.COOLDOWN
		_state_timer = _get_coordinated_cooldown()


func _sample_deterministic_orbit_pos(t: float) -> Vector3:
	var r := maxf(patrol_radius * 0.78, 3.0)
	var vr := vertical_range * 0.72
	if enemy_type == EnemyType.SWEEPER:
		var ang := _patrol_phase + t * 0.78 * _patrol_dir_sign
		var ox := cos(ang) * r
		var oz := sin(ang) * r * 0.72
		var oy := sin(ang * 1.5) * vr
		return _home_pos + Vector3(ox, oy, oz)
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
	var pressure_scale := 0.82 if active_shooters == 0 else (1.02 if active_shooters <= 2 else 1.24)
	return clampf(_cooldown_duration * pressure_scale + stagger, 0.58, 1.55)


func _begin_reposition() -> void:
	_state = AIState.REPOSITION
	if enemy_type == EnemyType.RAIL_SNIPER:
		_perch_index = (_perch_index + 1) % 2
		var side_sign := -1.0 if _perch_index == 0 else 1.0
		var shift_r := minf(patrol_radius * 0.85, 5.5)
		var shift_y := vertical_range * 0.35 * side_sign if vertical_range > 0.5 else 0.0
		_move_target = _home_pos + Vector3(shift_r * side_sign * _patrol_dir_sign, shift_y, 0.0)
		_state_timer = 0.95
	else:
		_state_timer = 0.65


func _begin_aiming(initial_dir: Vector3) -> void:
	_state = AIState.AIMING
	_state_timer = 0.0
	_aim_dir = initial_dir.normalized()
	if enemy_type != EnemyType.RUSHER:
		KineticAudio.play_world_3d("enemy_charge", _get_eye_pos(), -6.5, 0.85 if enemy_type == EnemyType.RAIL_SNIPER else 1.05, 0.06, 16.0, 115.0, KineticAudio.BUS_WORLD)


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
	var max_len := 14.0 if enemy_type == EnemyType.RUSHER else (_aggro_range + 10.0)
	var end_pt := origin + _aim_dir * max_len

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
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

	var thick := 0.9 if not is_locked else (1.8 + 0.6 * sin(_hover_t * 48.0))
	_laser_mesh.scale = Vector3(thick, dist, thick)

	if is_locked:
		var pulse := 0.5 + 0.5 * sin(_hover_t * 54.0)
		_laser_mat.albedo_color = Color(1.0, 0.14, 0.20, 0.95).lerp(Color(1.0, 0.96, 0.96, 0.98), pulse * 0.65)
	elif charge_t < 0.55:
		var col_a := Color(0.76, 0.78, 0.80, 0.48) if enemy_type != EnemyType.RAIL_SNIPER else Color(0.84, 0.76, 0.52, 0.55)
		_laser_mat.albedo_color = col_a
	else:
		var warn_t := clampf((charge_t - 0.55) / 0.45, 0.0, 1.0)
		_laser_mat.albedo_color = Color(0.84, 0.56, 0.34, 0.72).lerp(Color(0.88, 0.22, 0.20, 0.90), warn_t)


func _spawn_enemy_orb(origin: Vector3, vel: Vector3, col: Color, dmg: float, orb_scale: float, max_life: float = 6.5, p_mode: EnemyProjectile.ProjMode = EnemyProjectile.ProjMode.ORB, knock: float = 5.5) -> void:
	var parent_node := get_tree().current_scene if get_tree() != null and get_tree().current_scene != null else get_parent()
	if parent_node == null:
		return
	var orb := EnemyProjectile.new()
	parent_node.add_child(orb)
	orb.setup(origin, vel, col, dmg, orb_scale, _player, max_life, p_mode, knock)


func _fire_sniper_scorch_beam(origin: Vector3, dir: Vector3) -> void:
	var max_len := _aggro_range + 18.0
	var end_pt := origin + dir * max_len
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var wall_hit := space.intersect_ray(q)
	if not wall_hit.is_empty():
		end_pt = wall_hit["position"]

	var seg_len := origin.distance_to(end_pt)
	KineticAudio.play_world_3d("enemy_shot_heavy", origin, 1.5, 0.82, 0.05, 28.0, 195.0, KineticAudio.BUS_WEAPONS)
	if not wall_hit.is_empty():
		KineticAudio.play_world_3d("concrete_chip_01", end_pt, -4.0, 0.88, 0.08, 16.0, 120.0, KineticAudio.BUS_WORLD)
	if _shot_fx_mesh != null and seg_len > 0.2:
		var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var right := up_ref.cross(dir).normalized()
		var fwd := dir.cross(right).normalized()
		_shot_fx_mesh.global_position = (origin + end_pt) * 0.5
		_shot_fx_mesh.global_basis = Basis(right, dir, fwd)
		_shot_fx_mesh.scale = Vector3(2.8, seg_len, 2.8)
		_shot_fx_mesh.visible = true
		_shot_fx_timer = 0.36
		if _shot_fx_mat != null:
			_shot_fx_mat.albedo_color = Color(1.0, 0.88, 0.38, 0.98)

	if _player != null and is_instance_valid(_player):
		var p_center := _player.global_position + Vector3(0.0, 0.95, 0.0)
		var proj := (p_center - origin).dot(dir)
		if proj > 0.5 and proj < seg_len + 0.6:
			var closest := origin + dir * proj
			if closest.distance_to(p_center) <= 1.20:
				_player.take_damage(_shot_damage, origin, 6.8)


func _fire_bullet_hell_wave(step_idx: int) -> void:
	var origin := _get_eye_pos()
	var fwd := _aim_dir.normalized()
	var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := fwd.cross(up_ref).normalized()
	var local_up := right.cross(fwd).normalized()

	if enemy_type == EnemyType.STRIKER:
		KineticAudio.play_world_3d("enemy_shot_burst", origin, -2.5, 1.02 + float(step_idx) * 0.04, 0.06, 22.0, 165.0, KineticAudio.BUS_WEAPONS)
	elif enemy_type == EnemyType.BOMBARDIER:
		KineticAudio.play_world_3d("enemy_shot_heavy", origin, 0.0, 0.72, 0.05, 24.0, 180.0, KineticAudio.BUS_WEAPONS)
	elif enemy_type == EnemyType.RAIL_SNIPER and step_idx > 0:
		KineticAudio.play_world_3d("enemy_shot_burst", origin, -1.5, 0.90, 0.05, 22.0, 170.0, KineticAudio.BUS_WEAPONS)

	match enemy_type:
		EnemyType.STRIKER:
			if step_idx == 0:
				_spawn_enemy_orb(origin + fwd * 1.1, fwd * 24.5, Color(0.82, 0.34, 0.26), _shot_damage, 1.0, 6.2, EnemyProjectile.ProjMode.BLADE, 5.0)
				for deg_off: float in [-20.0, 20.0]:
					var d := fwd.rotated(local_up, deg_to_rad(deg_off)).normalized()
					_spawn_enemy_orb(origin + d * 0.9, d * 23.0, _base_color, _shot_damage * 0.88, 1.0, 6.2, EnemyProjectile.ProjMode.ORB, 3.8)
			elif step_idx == 1:
				for deg_off: float in [-18.0, -6.0, 6.0, 18.0]:
					var d := fwd.rotated(right, deg_to_rad(deg_off)).normalized()
					_spawn_enemy_orb(origin + d * 0.9, d * 23.5, Color(0.82, 0.48, 0.32), _shot_damage * 0.88, 1.0, 6.2, EnemyProjectile.ProjMode.ORB, 3.8)
			else:
				_spawn_enemy_orb(origin + fwd * 1.1, fwd * 26.0, Color(0.84, 0.28, 0.26), _shot_damage, 1.05, 6.2, EnemyProjectile.ProjMode.BLADE, 5.4)
		EnemyType.RAIL_SNIPER:
			if step_idx == 0:
				_fire_sniper_scorch_beam(origin, fwd)
				var ring_y := _player.global_position.y + 0.9 if (_player != null and is_instance_valid(_player)) else origin.y
				var ring_spawn := Vector3(origin.x, lerpf(origin.y, ring_y, 0.55), origin.z)
				_spawn_enemy_orb(ring_spawn, Vector3.ZERO, Color(0.84, 0.72, 0.44), 22.0, 1.0, 4.2, EnemyProjectile.ProjMode.RING, 5.4)
			else:
				_spawn_enemy_orb(origin + fwd * 1.1, fwd * 28.5, _base_color, 24.0, 1.15, 6.2, EnemyProjectile.ProjMode.BLADE, 5.8)
		EnemyType.BOMBARDIER:
			var target_pt := (_player.global_position + Vector3(0.0, 0.6, 0.0)) if (_player != null and is_instance_valid(_player)) else (origin + fwd * 30.0)
			if _player != null and is_instance_valid(_player):
				var lead_m := clampf(origin.distance_to(target_pt) / 24.0, 0.2, 0.72)
				target_pt += (_player.velocity * _player.movement_time_scale) * lead_m
			if step_idx > 0:
				target_pt += right * (5.5 if (_spawn_order_slot % 2 == 0) else -5.5)
			var dxz := Vector3(target_pt.x - origin.x, 0.0, target_pt.z - origin.z)
			var h_dist := dxz.length()
			var flight_t := clampf(h_dist / 24.0, 0.80, 2.30)
			var g_m := 24.0
			var vy := ((target_pt.y - origin.y) + 0.5 * g_m * flight_t * flight_t) / flight_t
			var vxz := dxz / flight_t
			var launch_v := Vector3(vxz.x, clampf(vy, 11.0, 34.0), vxz.z)
			var muzzle := origin + Vector3(0.0, 1.15, 0.0) + right * (0.9 if step_idx == 0 else -0.9)
			_spawn_enemy_orb(muzzle, launch_v, _base_color, _shot_damage, 1.15, 5.5, EnemyProjectile.ProjMode.MORTAR, 6.8)
		EnemyType.SWEEPER:
			if step_idx == 0 or step_idx == 3:
				for side: float in [-1.0, 1.0]:
					var d := (fwd + right * (side * 0.34) + local_up * 0.16).normalized()
					_spawn_enemy_orb(origin + d * 1.0, d * 13.0, Color(0.76, 0.68, 0.76), _shot_damage, 1.0, 6.5, EnemyProjectile.ProjMode.SEEKER, 4.5)
			else:
				var t := (float(step_idx) / maxf(float(_burst_count - 1), 1.0)) * 2.0 - 1.0
				var sweep_rad := deg_to_rad(t * 28.0)
				var base_d := fwd.rotated(local_up, sweep_rad).normalized()
				var d_hi := (base_d + local_up * 0.12).normalized()
				var d_lo := (base_d - local_up * 0.08).normalized()
				_spawn_enemy_orb(origin + d_hi * 0.9, d_hi * 23.0, _base_color, _shot_damage, 1.0, 6.0, EnemyProjectile.ProjMode.ORB, 3.6)
				_spawn_enemy_orb(origin + d_lo * 0.9, d_lo * 23.5, Color(0.68, 0.66, 0.72), _shot_damage, 1.0, 6.0, EnemyProjectile.ProjMode.ORB, 3.6)
