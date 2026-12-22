class_name WeaponProjectile
extends Node3D


const PROJ_BILLBOARD_SHADER: Shader = preload("res://shaders/proj_25d_billboard.gdshader")

enum ProjKind {
	ROCKET,
	GRAV_ORB,
	DISC,
	SHRAPNEL_WAVE,
}

var kind: ProjKind = ProjKind.ROCKET
var velocity: Vector3 = Vector3.ZERO
var damage: float = 120.0
var blast_radius: float = 9.5
var life: float = 5.5
var bounces_left: int = 0
var assist_cone_deg: float = 24.0
var assist_max_range: float = 78.0

var _owner_player: PlayerController
var _visual_root: Node3D
var _billboard_mats: Array[ShaderMaterial] = []
var _crossed_mat: StandardMaterial3D
var _base_scale: float = 1.0
var _is_targeted: bool = false
var _hit_enemies: Dictionary = {}
var _spin_t: float = 0.0


func setup(p_kind: ProjKind, start_pos: Vector3, start_vel: Vector3, p_owner: PlayerController) -> void:
	kind = p_kind
	global_position = start_pos
	velocity = start_vel
	_owner_player = p_owner
	add_to_group(&"weapon_projectiles")

	match kind:
		ProjKind.ROCKET:
			damage = 185.0
			blast_radius = 11.5
			life = 6.5
			add_to_group(&"grapple_anchors")
		ProjKind.GRAV_ORB:
			damage = 170.0
			blast_radius = 12.5
			life = 7.5
			assist_cone_deg = 28.0
			assist_max_range = 84.0
			add_to_group(&"grapple_anchors")
		ProjKind.DISC:
			damage = 38.0
			blast_radius = 2.4
			life = 3.0
			bounces_left = 2
		ProjKind.SHRAPNEL_WAVE:
			damage = 125.0
			blast_radius = 3.5
			life = 2.6

	_build_visual()
	if velocity.length_squared() > 0.01 and kind != ProjKind.GRAV_ORB:
		var fwd := velocity.normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		look_at(global_position + fwd, up_ref)

	if kind == ProjKind.ROCKET:
		KineticAudio.attach_loop_3d(self, "rocket_thruster_loop", -3.5, 12.0, 110.0)
	elif kind == ProjKind.GRAV_ORB:
		var loop_p := KineticAudio.attach_loop_3d(self, "cable_tension_loop", -6.5, 10.0, 85.0)
		if loop_p != null:
			loop_p.pitch_scale = 0.72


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


func _make_crossed_directional(tex_key: String, world_len: float, add_rear_flare: bool = false) -> Node3D:
	var root := Node3D.new()
	var tex := Sprite25DAtlas.get_projectile_tex(tex_key)
	var aspect := 2.4
	if tex != null and tex.get_height() > 0:
		aspect = float(tex.get_width()) / float(tex.get_height())
	var world_h := world_len / maxf(aspect, 0.5)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_crossed_mat = mat

	var qm := QuadMesh.new()
	qm.size = Vector2(world_len, world_h)

	var v_plane := MeshInstance3D.new()
	v_plane.mesh = qm
	v_plane.material_override = mat
	v_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v_plane.basis = Basis(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0))
	root.add_child(v_plane)

	var h_plane := MeshInstance3D.new()
	h_plane.mesh = qm
	h_plane.material_override = mat
	h_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h_plane.basis = Basis(Vector3(0.0, 0.0, -1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
	root.add_child(h_plane)

	if add_rear_flare:
		var flare := _make_billboard_quad("enemy_orb", world_h * 0.85)
		flare.position = Vector3(0.0, 0.0, world_len * 0.34)
		root.add_child(flare)

	return root


func _build_visual() -> void:
	_billboard_mats.clear()
	_crossed_mat = null
	_visual_root = Node3D.new()
	add_child(_visual_root)

	match kind:
		ProjKind.ROCKET:
			_visual_root.add_child(_make_crossed_directional("rocket", 2.35, true))
		ProjKind.GRAV_ORB:
			_visual_root.add_child(_make_billboard_quad("gravorb", 2.15))
		ProjKind.DISC:
			_visual_root.add_child(_make_crossed_directional("needler", 1.55, false))
		ProjKind.SHRAPNEL_WAVE:
			_visual_root.add_child(_make_billboard_quad("enemy_blade", 1.25))
			for sx: float in [-1.15, 1.15]:
				var side_mi := _make_billboard_quad("enemy_blade", 1.05)
				side_mi.position = Vector3(sx, 0.0, 0.0)
				_visual_root.add_child(side_mi)


func get_anchor_point() -> Vector3:
	return global_position


func set_targeted(targeted: bool) -> void:
	_is_targeted = targeted


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		if kind == ProjKind.ROCKET or kind == ProjKind.GRAV_ORB:
			_explode(global_position)
		else:
			queue_free()
		return

	_spin_t += delta
	var tgt_boost := 1.28 if _is_targeted else 1.0
	var tint := Color(1.35, 1.24, 0.96, 1.0) if _is_targeted else Color.WHITE

	if _visual_root != null:
		if kind == ProjKind.ROCKET:
			var flicker := 1.0 + sin(_spin_t * 22.0) * 0.04
			_visual_root.scale = Vector3(tgt_boost, tgt_boost * flicker, tgt_boost) * _base_scale
		elif kind == ProjKind.DISC:
			_visual_root.rotation.z = _spin_t * 9.0
			_visual_root.scale = Vector3.ONE * (_base_scale * tgt_boost)
		else:
			var pulse := 1.0 + sin(_spin_t * 7.5) * 0.06
			_visual_root.scale = Vector3.ONE * (_base_scale * pulse * tgt_boost)

	if _crossed_mat != null:
		_crossed_mat.albedo_color = tint

	for bi in range(_billboard_mats.size()):
		var bmat := _billboard_mats[bi]
		bmat.set_shader_parameter(&"tint_color", tint)
		if kind == ProjKind.GRAV_ORB:
			bmat.set_shader_parameter(&"spin_angle", _spin_t * 2.6)
		elif kind == ProjKind.SHRAPNEL_WAVE:
			var dir_s := 1.0 if (bi % 2 == 0) else -1.0
			bmat.set_shader_parameter(&"spin_angle", _spin_t * 11.5 * dir_s)
		elif kind == ProjKind.ROCKET:
			bmat.set_shader_parameter(&"spin_angle", _spin_t * 7.5)

	if kind == ProjKind.GRAV_ORB:
		_pull_nearby_enemies(delta)
	elif kind == ProjKind.DISC:
		_steer_disc_toward_enemy(delta)

	if velocity.length_squared() > 0.1 and kind != ProjKind.GRAV_ORB:
		var fwd := velocity.normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		look_at(global_position + fwd, up_ref)

	var step := velocity * delta
	var next_pos := global_position + step
	var space := get_world_3d().direct_space_state

	var q := PhysicsRayQueryParameters3D.create(global_position, next_pos, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var wall_hit := space.intersect_ray(q)
	if not wall_hit.is_empty():
		var hit_p: Vector3 = wall_hit["position"]
		var hit_n: Vector3 = wall_hit["normal"]
		if kind == ProjKind.DISC and bounces_left > 0:
			bounces_left -= 1
			velocity = velocity.bounce(hit_n)
			global_position = hit_p + hit_n * 0.25
			KineticAudio.play_world_3d("metal_clank_01" if (randi() % 2 == 0) else "metal_clank_02", hit_p, -4.5, 1.24, 0.09, 14.0, 100.0, KineticAudio.BUS_WORLD)
		elif kind == ProjKind.ROCKET or kind == ProjKind.GRAV_ORB:
			_explode(hit_p)
			return
		else:
			queue_free()
			return
	else:
		global_position = next_pos

	_check_enemy_hits()


func _pull_nearby_enemies(delta: float) -> void:
	var enemies := get_tree().get_nodes_in_group(&"kinetic_enemies")
	for n in enemies:
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var diff := global_position - e.get_aim_target_pos()
		var dist := diff.length()
		if dist > 2.0 and dist < 15.5:
			var pull_dir := diff / dist
			e.global_position += pull_dir * (7.2 * delta)


func _steer_disc_toward_enemy(delta: float) -> void:
	var enemies := get_tree().get_nodes_in_group(&"kinetic_enemies")
	var best_e: KineticEnemy = null
	var best_d := 28.0
	for n in enemies:
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		if _hit_enemies.has(e.get_instance_id()):
			continue
		var d := global_position.distance_to(e.get_aim_target_pos())
		if d < best_d:
			best_d = d
			best_e = e
	if best_e != null:
		var spd := velocity.length()
		var want := (best_e.get_aim_target_pos() - global_position).normalized()
		var cur := velocity.normalized()
		velocity = cur.slerp(want, clampf(8.2 * delta, 0.0, 1.0)).normalized() * spd


func _check_enemy_hits() -> void:
	var enemies := get_tree().get_nodes_in_group(&"kinetic_enemies")
	for n in enemies:
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var d := global_position.distance_to(e.get_aim_target_pos())
		if kind == ProjKind.ROCKET and d < 2.3:
			_explode(global_position)
			return
		elif kind == ProjKind.GRAV_ORB and d < 2.8:
			_explode(global_position)
			return
		elif kind == ProjKind.DISC and d < 1.85:
			var eid := e.get_instance_id()
			if not _hit_enemies.has(eid):
				_hit_enemies[eid] = true
				var killed := e.take_damage(damage, global_position, velocity.normalized() * 11.0)
				if _owner_player != null and is_instance_valid(_owner_player):
					_owner_player.notify_enemy_hit(killed, e.is_minor_enemy())
				if bounces_left <= 0:
					queue_free()
					return
				bounces_left -= 1
		elif kind == ProjKind.SHRAPNEL_WAVE and d < 2.9:
			var eid := e.get_instance_id()
			if not _hit_enemies.has(eid):
				_hit_enemies[eid] = true
				var killed := e.take_damage(damage, global_position, velocity.normalized() * 16.0)
				if _owner_player != null and is_instance_valid(_owner_player):
					_owner_player.notify_enemy_hit(killed, e.is_minor_enemy())


func _explode(pos: Vector3) -> void:
	var enemies := get_tree().get_nodes_in_group(&"kinetic_enemies")
	for n in enemies:
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var d := pos.distance_to(e.get_aim_target_pos())
		if d <= blast_radius:
			var falloff := lerpf(1.0, 0.45, clampf(d / blast_radius, 0.0, 1.0))
			var dir := (e.get_aim_target_pos() - pos).normalized()
			var kb := 18.0 if kind == ProjKind.ROCKET else 12.0
			var killed := e.take_damage(damage * falloff, pos, dir * kb)
			if _owner_player != null and is_instance_valid(_owner_player):
				_owner_player.notify_enemy_hit(killed, e.is_minor_enemy())

	if _owner_player != null and is_instance_valid(_owner_player):
		_owner_player.notify_projectile_explosion(pos, blast_radius, self)

	queue_free()
