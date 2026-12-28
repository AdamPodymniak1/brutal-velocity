class_name EnemyProjectile
extends Node3D


const PROJ_BILLBOARD_SHADER: Shader = preload("res://shaders/proj_25d_billboard.gdshader")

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
var source_label: String = ""

var _player: PlayerController
var _spin_t: float = 0.0
var _prop_step := 0
var _visual_root: Node3D
var _billboard_mats: Array[ShaderMaterial] = []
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
var _wall_sphere_shape: SphereShape3D = null


func _get_wall_sphere() -> SphereShape3D:
	if _wall_sphere_shape == null:
		_wall_sphere_shape = SphereShape3D.new()
		_wall_sphere_shape.radius = 0.28
	return _wall_sphere_shape


func _has_clear_los(from_pos: Vector3, to_pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return true
	if from_pos.distance_squared_to(to_pos) < 0.0004:
		return true
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.hit_from_inside = true
	q.hit_back_faces = true
	return space.intersect_ray(q).is_empty()


func setup(start_pos: Vector3, start_vel: Vector3, col: Color, dmg: float, orb_scale: float, p_player: PlayerController, max_life: float = 6.0, p_mode: ProjMode = ProjMode.ORB, p_knockback: float = 5.5, p_source_label: String = "") -> void:
	mode = p_mode
	global_position = start_pos
	velocity = start_vel
	damage = dmg
	life = max_life
	knockback_force = p_knockback
	source_label = p_source_label
	_player = p_player
	add_to_group(&"enemy_projectiles")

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

	if mode == ProjMode.BLADE and velocity.length_squared() > 0.01:
		var fwd := velocity.normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		look_at(global_position + fwd, up_ref)


func _make_billboard_quad(tex_key: String, world_size: float) -> MeshInstance3D:
	var tex := Sprite25DAtlas.get_projectile_tex(tex_key)
	var aspect := 1.0
	if tex != null and tex.get_height() > 0:
		aspect = float(tex.get_width()) / float(tex.get_height())
	var qm := QuadMesh.new()
	qm.size = Vector2(world_size * aspect, world_size)
	var mat := ShaderMaterial.new()
	mat.shader = PROJ_BILLBOARD_SHADER
	mat.set_shader_parameter(&"tex_albedo", tex)
	mat.set_shader_parameter(&"tint_color", Color.WHITE)
	mat.set_shader_parameter(&"spin_angle", 0.0)
	mat.set_shader_parameter(&"alpha_cutoff", 0.45)
	_billboard_mats.append(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_orb_visual(_col: Color, orb_scale: float) -> void:
	_billboard_mats.clear()
	_visual_root = Node3D.new()
	add_child(_visual_root)
	_visual_root.add_child(_make_billboard_quad("enemy_orb", 1.38 * orb_scale))


func _build_seeker_visual(_col: Color, orb_scale: float) -> void:
	_billboard_mats.clear()
	_visual_root = Node3D.new()
	add_child(_visual_root)
	_visual_root.add_child(_make_billboard_quad("enemy_seeker", 1.50 * orb_scale))


func _build_blade_visual(_col: Color, orb_scale: float) -> void:
	_billboard_mats.clear()
	_visual_root = Node3D.new()
	add_child(_visual_root)
	_visual_root.add_child(_make_billboard_quad("enemy_blade", 1.45 * orb_scale))
	for sx: float in [-1.45 * orb_scale, 1.45 * orb_scale]:
		var s_mi := _make_billboard_quad("enemy_blade", 1.25 * orb_scale)
		s_mi.position = Vector3(sx, 0.0, 0.0)
		_visual_root.add_child(s_mi)


func _build_ring_visual(col: Color) -> void:
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.90)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_ring_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.88
	tm.outer_radius = 1.06
	tm.rings = 24
	tm.ring_segments = 4
	_ring_mesh.mesh = tm
	_ring_mesh.material_override = rmat
	_ring_mesh.scale = Vector3(_ring_radius, 0.55, _ring_radius)
	add_child(_ring_mesh)


func _build_mortar_visual(_col: Color, orb_scale: float) -> void:
	_billboard_mats.clear()
	_visual_root = Node3D.new()
	add_child(_visual_root)
	_visual_root.add_child(_make_billboard_quad("enemy_mortar", 1.90 * orb_scale))


func get_damage_source_label() -> String:
	if not source_label.is_empty():
		return source_label
	match mode:
		ProjMode.SEEKER:
			return "HOMING SHELL"
		ProjMode.BLADE:
			return "RIFLE VOLLEY"
		ProjMode.RING:
			return "SHOCKWAVE RING"
		ProjMode.MORTAR:
			return "MORTAR BLAST"
		_:
			return "RIFLE SHOT"


func _detonate_mortar(impact_pos: Vector3) -> void:
	if _hit_done:
		return
	_hit_done = true
	var fx := ImpactFx.of(self)
	fx.blast(impact_pos, 5.0)
	fx.hit_props_around(impact_pos, 4.6, 120.0, 13.0)
	KineticAudio.play_world_3d("explosion_3d", impact_pos, -0.5, 0.86, 0.06, 22.0, 175.0, KineticAudio.BUS_WEAPONS)
	KineticAudio.play_world_3d("rubble_scatter_02", impact_pos, -4.5, 0.94, 0.08, 18.0, 130.0, KineticAudio.BUS_WORLD)
	if _player != null and is_instance_valid(_player):
		var p_center := _player.global_position + Vector3(0.0, 0.92, 0.0)
		if impact_pos.distance_to(p_center) <= 4.6 and _has_clear_los(impact_pos, p_center):
			_player.take_damage(damage, impact_pos, knockback_force, get_damage_source_label())
	var parent_node := get_parent()
	if parent_node != null:
		var ring_p := EnemyProjectile.new()
		parent_node.add_child(ring_p)
		ring_p.setup(impact_pos, Vector3.ZERO, _mortar_color, damage * 0.72, 0.34, _player, 1.5, ProjMode.RING, knockback_force * 0.85, "MORTAR SHOCKWAVE")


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

	if _visual_root != null:
		var pulse := 1.0 + sin(_spin_t * 9.5) * 0.07
		_visual_root.scale = Vector3.ONE * pulse

	for bi in range(_billboard_mats.size()):
		var bmat := _billboard_mats[bi]
		if mode == ProjMode.ORB or mode == ProjMode.MORTAR:
			bmat.set_shader_parameter(&"spin_angle", _spin_t * 2.8)
		elif mode == ProjMode.BLADE:
			var dir_s := 1.0 if (bi % 2 == 0) else -1.0
			bmat.set_shader_parameter(&"spin_angle", _spin_t * 12.0 * dir_s)
		elif mode == ProjMode.SEEKER:
			bmat.set_shader_parameter(&"spin_angle", 0.0)

	if mode == ProjMode.BLADE and velocity.length_squared() > 0.1:
		var fwd := velocity.normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		look_at(global_position + fwd, up_ref)

	var next_pos := global_position + velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, next_pos, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.hit_from_inside = true
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	var wall_blocked := not hit.is_empty()
	var impact_pos := next_pos
	var impact_normal := -velocity.normalized() if velocity.length_squared() > 0.001 else Vector3.UP
	if wall_blocked:
		impact_pos = hit["position"]
		impact_normal = hit["normal"]
	else:
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = _get_wall_sphere()
		sq.transform = Transform3D(Basis.IDENTITY, global_position)
		sq.motion = next_pos - global_position
		sq.collision_mask = 1
		sq.collide_with_areas = false
		sq.collide_with_bodies = true
		var cast_res := space.cast_motion(sq)
		if cast_res.size() >= 2 and cast_res[0] < 1.0:
			wall_blocked = true
			impact_pos = global_position.lerp(next_pos, clampf(cast_res[0], 0.0, 1.0))
	if not wall_blocked and mode == ProjMode.BLADE:
		var wing := global_basis.x * (_blade_half_w * 0.55)
		for side_off: Vector3 in [-wing, wing]:
			var wq := PhysicsRayQueryParameters3D.create(global_position + side_off, next_pos + side_off, 1)
			wq.collide_with_areas = false
			wq.collide_with_bodies = true
			wq.hit_from_inside = true
			wq.hit_back_faces = true
			var whit := space.intersect_ray(wq)
			if not whit.is_empty():
				wall_blocked = true
				impact_pos = whit["position"]
				impact_normal = whit["normal"]
				break
	if wall_blocked:
		var w := hit.get("collider") as BreakableWall
		if w != null and w.is_solid():
			w.take_hit(damage * 1.5, impact_pos, velocity.normalized())
		elif not hit.is_empty() and mode != ProjMode.MORTAR:
			ImpactFx.of(self).hit_wall(hit, velocity.normalized(), 0.32)
		if mode == ProjMode.MORTAR:
			_detonate_mortar(impact_pos + impact_normal * 0.45)
		elif _player != null and is_instance_valid(_player):
			_player._spawn_fx_spark_burst(impact_pos + impact_normal * 0.08, Color(0.95, 0.72, 0.36), 4, 8.0, 0.07, 0.22, 0.7)
		queue_free()
		return

	_prop_step += 1
	if _prop_step >= 4:
		_prop_step = 0
		ImpactFx.of(self).hit_props(next_pos - velocity * delta * 4.0, next_pos, damage * 1.2, velocity.limit_length(9.0), 1)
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
		if absf(horiz_d - _ring_radius) <= 0.95 and _has_clear_los(global_position + Vector3(0.0, 0.35, 0.0), p_center):
			_hit_done = true
			_player.take_damage(damage, global_position, knockback_force, get_damage_source_label())


func _check_player_hit() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var p_center := _player.global_position + Vector3(0.0, 0.92, 0.0)
	if mode == ProjMode.BLADE:
		var local_p := global_transform.affine_inverse() * p_center
		if absf(local_p.x) <= _blade_half_w + 0.32 and absf(local_p.y) <= _blade_half_h + 0.40 and absf(local_p.z) <= 0.95:
			if _has_clear_los(global_position, p_center):
				_player.take_damage(damage, global_position, knockback_force, get_damage_source_label())
				queue_free()
	elif mode == ProjMode.MORTAR:
		if global_position.distance_to(p_center) <= hit_radius + 0.55 and _has_clear_los(global_position, p_center):
			_detonate_mortar(global_position)
			queue_free()
	else:
		if global_position.distance_to(p_center) <= hit_radius and _has_clear_los(global_position, p_center):
			_player.take_damage(damage, global_position, knockback_force, get_damage_source_label())
			queue_free()
