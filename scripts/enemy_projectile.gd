class_name EnemyProjectile
extends Node3D


enum ProjMode {
	ORB,
	SEEKER,
	BLADE,
	RING,
	MORTAR,
}

var mode: ProjMode = ProjMode.ORB
var velocity: Vector3 = Vector3.ZERO
var damage: float = 18.0
var hit_radius: float = 0.88
var knockback_force: float = 3.5
var life: float = 6.0

var _player: PlayerController
var _spin_t: float = 0.0
var _halo_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _ring_radius: float = 1.4
var _ring_expand_speed: float = 20.0
var _ring_max_radius: float = 40.0
var _blade_half_w: float = 2.5
var _blade_half_h: float = 0.44
var _seeker_accel: float = 9.5
var _seeker_max_speed: float = 30.0
var _seeker_turn_rad: float = 1.15
var _mortar_color: Color = Color(0.45, 1.0, 0.18)
var _mortar_gravity: float = 24.0
var _hit_done: bool = false
var _whiz_played: bool = false

static var _core_mesh_cache: SphereMesh = null
static var _halo_mesh_cache: SphereMesh = null
static var _core_mat_cache: StandardMaterial3D = null


func setup(start_pos: Vector3, start_vel: Vector3, col: Color, dmg: float, orb_scale: float, p_player: PlayerController, max_life: float = 6.0, p_mode: ProjMode = ProjMode.ORB, p_knockback: float = 5.5) -> void:
	mode = p_mode
	global_position = start_pos
	velocity = start_vel
	damage = dmg
	life = max_life
	knockback_force = p_knockback
	_player = p_player
	add_to_group(&"enemy_projectiles")

	if _core_mesh_cache == null:
		_core_mesh_cache = SphereMesh.new()
		_core_mesh_cache.radius = 0.34
		_core_mesh_cache.height = 0.68
		_core_mesh_cache.radial_segments = 10
		_core_mesh_cache.rings = 6
	if _halo_mesh_cache == null:
		_halo_mesh_cache = SphereMesh.new()
		_halo_mesh_cache.radius = 0.62
		_halo_mesh_cache.height = 1.24
		_halo_mesh_cache.radial_segments = 10
		_halo_mesh_cache.rings = 6
	if _core_mat_cache == null:
		_core_mat_cache = StandardMaterial3D.new()
		_core_mat_cache.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat_cache.albedo_color = Color(1.0, 0.96, 0.92)

	match mode:
		ProjMode.ORB:
			hit_radius = 0.88 * orb_scale
			_build_orb_visual(col, orb_scale)
		ProjMode.SEEKER:
			hit_radius = 0.92 * orb_scale
			_build_seeker_visual(col, orb_scale)
		ProjMode.BLADE:
			_blade_half_w = 2.35 * orb_scale
			_blade_half_h = 0.44
			_build_blade_visual(col, orb_scale)
		ProjMode.RING:
			_ring_radius = 1.5
			_ring_expand_speed = 20.0
			_ring_max_radius = 40.0 * orb_scale
			_build_ring_visual(col)
		ProjMode.MORTAR:
			hit_radius = 1.15 * orb_scale
			_mortar_color = col
			_build_mortar_visual(col, orb_scale)


func _build_orb_visual(col: Color, orb_scale: float) -> void:
	var core := MeshInstance3D.new()
	core.mesh = _core_mesh_cache
	core.material_override = _core_mat_cache
	core.scale = Vector3.ONE * orb_scale
	add_child(core)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(col.r, col.g, col.b, 0.62)
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_halo_mesh = MeshInstance3D.new()
	_halo_mesh.mesh = _halo_mesh_cache
	_halo_mesh.material_override = halo_mat
	_halo_mesh.scale = Vector3.ONE * orb_scale
	add_child(_halo_mesh)


func _build_seeker_visual(col: Color, orb_scale: float) -> void:
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.46, 1.35) * orb_scale
	core.mesh = bm
	core.material_override = _core_mat_cache
	add_child(core)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(col.r, col.g, col.b, 0.78)
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_halo_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.50 * orb_scale
	tm.outer_radius = 0.72 * orb_scale
	tm.rings = 14
	tm.ring_segments = 6
	_halo_mesh.mesh = tm
	_halo_mesh.material_override = halo_mat
	_halo_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(_halo_mesh)


func _build_blade_visual(col: Color, orb_scale: float) -> void:
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4.7 * orb_scale, 0.30, 0.78)
	core.mesh = bm
	core.material_override = _core_mat_cache
	add_child(core)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(col.r, col.g, col.b, 0.64)
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_halo_mesh = MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(5.1 * orb_scale, 0.58, 1.15)
	_halo_mesh.mesh = hm
	_halo_mesh.material_override = halo_mat
	add_child(_halo_mesh)


func _build_ring_visual(col: Color) -> void:
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.86)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_ring_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.90
	tm.outer_radius = 1.04
	tm.rings = 32
	tm.ring_segments = 8
	_ring_mesh.mesh = tm
	_ring_mesh.material_override = rmat
	_ring_mesh.scale = Vector3(_ring_radius, 0.55, _ring_radius)
	add_child(_ring_mesh)


func _build_mortar_visual(col: Color, orb_scale: float) -> void:
	var core := MeshInstance3D.new()
	core.mesh = _core_mesh_cache
	core.material_override = _core_mat_cache
	core.scale = Vector3.ONE * (1.28 * orb_scale)
	add_child(core)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_halo_mesh = MeshInstance3D.new()
	_halo_mesh.mesh = _halo_mesh_cache
	_halo_mesh.material_override = halo_mat
	_halo_mesh.scale = Vector3.ONE * (1.35 * orb_scale)
	add_child(_halo_mesh)

	var ring_m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.65 * orb_scale
	tm.outer_radius = 0.85 * orb_scale
	tm.rings = 16
	tm.ring_segments = 6
	ring_m.mesh = tm
	ring_m.material_override = halo_mat
	add_child(ring_m)


func _detonate_mortar(impact_pos: Vector3) -> void:
	if _hit_done:
		return
	_hit_done = true
	KineticAudio.play_world_3d("explosion_3d", impact_pos, -0.5, 0.86, 0.06, 22.0, 175.0, KineticAudio.BUS_WEAPONS)
	KineticAudio.play_world_3d("rubble_scatter_02", impact_pos, -4.5, 0.94, 0.08, 18.0, 130.0, KineticAudio.BUS_WORLD)
	if _player != null and is_instance_valid(_player):
		var p_center := _player.global_position + Vector3(0.0, 0.92, 0.0)
		if impact_pos.distance_to(p_center) <= 4.6:
			_player.take_damage(damage, impact_pos, knockback_force)
	var parent_node := get_parent()
	if parent_node != null:
		var ring_p := EnemyProjectile.new()
		parent_node.add_child(ring_p)
		ring_p.setup(impact_pos, Vector3.ZERO, _mortar_color, damage * 0.72, 0.34, _player, 1.5, ProjMode.RING, knockback_force * 0.85)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	if _player != null and is_instance_valid(_player) and _player.console_open:
		return

	_spin_t += delta

	if mode == ProjMode.RING:
		_process_ring(delta)
		return

	if mode == ProjMode.SEEKER and _player != null and is_instance_valid(_player):
		var target := _player.global_position + Vector3(0.0, 0.95, 0.0)
		var to_t := target - global_position
		var dist := to_t.length()
		if dist > 1.2:
			var cur_spd := velocity.length()
			var new_spd := minf(_seeker_max_speed, cur_spd + _seeker_accel * delta)
			var cur_dir := velocity / maxf(cur_spd, 0.01)
			var want_dir := to_t / dist
			var dot_v := clampf(cur_dir.dot(want_dir), -1.0, 1.0)
			var ang := acos(dot_v)
			var max_step := _seeker_turn_rad * delta
			var next_dir := want_dir if ang <= max_step or ang < 0.0001 else cur_dir.slerp(want_dir, max_step / ang).normalized()
			velocity = next_dir * new_spd

	if mode == ProjMode.MORTAR:
		velocity.y -= _mortar_gravity * delta

	if not _whiz_played and (mode == ProjMode.ORB or mode == ProjMode.SEEKER or mode == ProjMode.BLADE) and _player != null and is_instance_valid(_player):
		var p_eye := _player.global_position + Vector3(0.0, 1.4, 0.0)
		if global_position.distance_squared_to(p_eye) < 30.25:
			_whiz_played = true
			KineticAudio.play_bullet_whiz_3d(global_position, velocity.length() / 24.0)

	if _halo_mesh != null:
		if mode == ProjMode.ORB or mode == ProjMode.MORTAR:
			var base_sc := 1.35 if mode == ProjMode.MORTAR else 1.0
			var pulse := base_sc * (1.0 + sin(_spin_t * 14.0) * 0.16)
			_halo_mesh.scale = Vector3.ONE * pulse
		elif mode == ProjMode.SEEKER:
			_halo_mesh.rotation.z = _spin_t * 8.0

	if velocity.length_squared() > 0.1:
		var fwd := velocity.normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		look_at(global_position + fwd, up_ref)

	var next_pos := global_position + velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, next_pos, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		if mode == ProjMode.MORTAR:
			var h_pos: Vector3 = hit["position"]
			var h_n: Vector3 = hit["normal"]
			_detonate_mortar(h_pos + h_n * 0.45)
		queue_free()
		return

	global_position = next_pos
	_check_player_hit()


func _process_ring(delta: float) -> void:
	global_position += velocity * delta
	_ring_radius += _ring_expand_speed * delta
	if _ring_radius >= _ring_max_radius:
		queue_free()
		return
	if _ring_mesh != null:
		_ring_mesh.scale = Vector3(_ring_radius, 0.65, _ring_radius)
		var mat := _ring_mesh.material_override as StandardMaterial3D
		if mat != null:
			var fade := clampf(1.0 - (_ring_radius / _ring_max_radius), 0.0, 1.0)
			mat.albedo_color.a = clampf(fade * 1.4, 0.0, 0.88)

	if _hit_done or _player == null or not is_instance_valid(_player):
		return
	var p_center := _player.global_position + Vector3(0.0, 0.92, 0.0)
	var dy := absf(p_center.y - global_position.y)
	if dy <= 0.82:
		var horiz_d := Vector2(p_center.x - global_position.x, p_center.z - global_position.z).length()
		if absf(horiz_d - _ring_radius) <= 0.95:
			_hit_done = true
			_player.take_damage(damage, global_position, knockback_force)


func _check_player_hit() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var p_center := _player.global_position + Vector3(0.0, 0.92, 0.0)
	if mode == ProjMode.BLADE:
		var local_p := global_transform.affine_inverse() * p_center
		if absf(local_p.x) <= _blade_half_w + 0.32 and absf(local_p.y) <= _blade_half_h + 0.40 and absf(local_p.z) <= 0.95:
			_player.take_damage(damage, global_position, knockback_force)
			queue_free()
	elif mode == ProjMode.MORTAR:
		if global_position.distance_to(p_center) <= hit_radius + 0.55:
			_detonate_mortar(global_position)
			queue_free()
	else:
		if global_position.distance_to(p_center) <= hit_radius:
			_player.take_damage(damage, global_position, knockback_force)
			queue_free()
