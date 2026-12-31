class_name WeaponProjectile
extends Node3D


const PROJ_BILLBOARD_SHADER: Shader = preload("res://shaders/proj_25d_billboard.gdshader")
const RUBBLE_MATERIAL: Material = preload("res://materials/damaged_concrete.tres")
const SAW_RECUT_SEC := 0.18
const ENGINE_FREE_DB := 0.0
const ENGINE_RIDE_DB := -8.0

enum ProjKind {
	ROCKET,
	GRAV_ORB,
	DISC,
	SHRAPNEL_WAVE,
	RUBBLE,
	SAW,
}

var kind: ProjKind = ProjKind.ROCKET
var velocity: Vector3 = Vector3.ZERO
var damage: float = 120.0
var blast_radius: float = 9.5
var life: float = 5.5
var bounces_left: int = 0
var assist_cone_deg: float = 24.0
var assist_max_range: float = 50.0

var _owner_player: PlayerController
var _visual_root: Node3D
var _billboard_mats: Array[ShaderMaterial] = []
var _crossed_mat: StandardMaterial3D
var _base_scale: float = 1.0
var _is_targeted: bool = false
var _hit_enemies: Dictionary = {}
var _spin_t: float = 0.0
var is_ridden: bool = false
var _engine: AudioStreamPlayer3D
var is_encore: bool = false
var _returning: bool = false
var _leg_t: float = 0.0
var _saw_speed: float = 46.0


func _get_clear_start(start_pos: Vector3) -> Vector3:
	if kind == ProjKind.RUBBLE or _owner_player == null or _owner_player.camera == null:
		return start_pos
	var eye := _owner_player.camera.global_position
	if eye.distance_to(start_pos) > 2.2:
		return start_pos
	var q := PhysicsRayQueryParameters3D.create(eye, start_pos, 1)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return start_pos
	return (hit["position"] as Vector3).lerp(eye, 0.35)


func setup(p_kind: ProjKind, start_pos: Vector3, start_vel: Vector3, p_owner: PlayerController) -> void:
	kind = p_kind
	velocity = start_vel
	_owner_player = p_owner
	global_position = _get_clear_start(start_pos)
	add_to_group(&"weapon_projectiles")

	match kind:
		ProjKind.ROCKET:
			damage = 265.0
			blast_radius = 11.5
			life = 3.2
			assist_max_range = PlayerController.RIDE_REACH
			add_to_group(&"grapple_anchors")
		ProjKind.GRAV_ORB:
			damage = 250.0
			blast_radius = 12.5
			life = 7.5
			assist_cone_deg = 28.0
			assist_max_range = 54.0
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
		ProjKind.RUBBLE:
			damage = 24.0
			life = 0.85
		ProjKind.SAW:
			damage = 110.0
			blast_radius = 3.0
			life = 9.0
			_saw_speed = start_vel.length()

	if kind != ProjKind.RUBBLE and _owner_player != null and _owner_player.get_gun_power() > 1.0:
		damage *= _owner_player.get_gun_power()
		is_encore = true
		if kind == ProjKind.DISC:
			bounces_left = 7
			life = 5.0
	_build_visual()
	if velocity.length_squared() > 0.01 and kind != ProjKind.GRAV_ORB:
		var fwd := velocity.normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		look_at(global_position + fwd, up_ref)

	if kind == ProjKind.ROCKET:
		_engine = KineticAudio.attach_loop_3d(self, "rocket_thruster_loop", -5.0, 12.0, 110.0)
		if _engine != null:
			_engine.max_db = ENGINE_FREE_DB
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
		ProjKind.RUBBLE:
			var chunk := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(randf_range(0.22, 0.62), randf_range(0.18, 0.46), randf_range(0.22, 0.55))
			chunk.mesh = bm
			chunk.material_override = RUBBLE_MATERIAL
			_visual_root.add_child(chunk)
		ProjKind.SAW:
			_visual_root.add_child(_make_billboard_quad("saw", 2.3))
			KineticAudio.attach_loop_3d(self, "wallrun_scrape_loop", -7.0, 10.0, 70.0)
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
	if kind == ProjKind.SAW:
		_process_saw(delta)
		return
	if kind == ProjKind.RUBBLE:
		velocity.y -= 22.0 * delta
	life -= delta
	if life <= 0.0:
		if kind == ProjKind.ROCKET or kind == ProjKind.GRAV_ORB:
			_explode(global_position)
		else:
			queue_free()
		return

	if _engine != null:
		_engine.max_db = move_toward(_engine.max_db, ENGINE_RIDE_DB if is_ridden else ENGINE_FREE_DB, delta * 40.0)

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
	if kind != ProjKind.GRAV_ORB:
		var props := ImpactFx.of(self).hit_props(global_position, next_pos, damage if kind != ProjKind.ROCKET else 90.0, velocity.limit_length(17.0))
		if kind == ProjKind.ROCKET and props > 0:
			_explode(global_position)
			return
	if not wall_hit.is_empty():
		var hit_p: Vector3 = wall_hit["position"]
		var hit_n: Vector3 = wall_hit["normal"]
		if wall_hit["collider"] is BreakableWall and _owner_player != null and is_instance_valid(_owner_player) and kind != ProjKind.ROCKET and kind != ProjKind.GRAV_ORB:
			if _owner_player.hurt_wall(wall_hit["collider"] as BreakableWall, damage, hit_p, velocity.normalized()):
				global_position = hit_p + velocity.normalized() * 0.7
				return
		if not wall_hit["collider"] is BreakableWall and kind != ProjKind.ROCKET and kind != ProjKind.GRAV_ORB:
			ImpactFx.of(self).hit_wall(wall_hit, velocity.normalized(), 0.3)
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
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var diff := global_position - e.get_aim_target_pos()
		var dist := diff.length()
		if dist > 1.6 and dist < 20.0:
			var strength := lerpf(26.0, 11.0, dist / 20.0)
			e.drag_by(diff / dist * minf(strength * delta, dist - 1.5))


func detonate() -> void:
	_explode(global_position)


func _process_saw(delta: float) -> void:
	_spin_t += delta
	_leg_t += delta
	life -= delta
	for mat in _billboard_mats:
		mat.set_shader_parameter(&"spin_angle", _spin_t * 26.0)
	if _owner_player == null or not is_instance_valid(_owner_player) or life <= 0.0:
		queue_free()
		return
	var home := _owner_player.global_position + Vector3(0.0, 1.1, 0.0)
	if _returning:
		var spd := minf(34.0 + _leg_t * 90.0, 80.0) + _owner_player.velocity.length() * 0.8
		var to_home := home - global_position
		if to_home.length() <= spd * delta + 1.6:
			_owner_player.on_saw_returned(self)
			queue_free()
			return
		velocity = to_home.normalized() * spd
		ImpactFx.of(self).hit_props(global_position, global_position + velocity * delta, damage, velocity.limit_length(12.0))
		global_position += velocity * delta
	else:
		velocity = velocity.normalized() * _saw_speed * clampf(1.15 - _leg_t * 1.1, 0.12, 1.0)
		var next_pos := global_position + velocity * delta
		ImpactFx.of(self).hit_props(global_position, next_pos, damage, velocity.limit_length(15.0))
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, next_pos, 1))
		if not wall.is_empty() and wall["collider"] is BreakableWall and _owner_player.hurt_wall(wall["collider"] as BreakableWall, damage * 2.0, wall["position"], velocity.normalized()):
			global_position = next_pos
		elif not wall.is_empty():
			var hit_p: Vector3 = wall["position"]
			global_position = hit_p + (wall["normal"] as Vector3) * 0.4
			if not wall["collider"] is BreakableWall:
				ImpactFx.of(self).hit_wall(wall, velocity.normalized(), 0.8)
			KineticAudio.play_world_3d("metal_clank_01", hit_p, -2.0, 1.35, 0.08, 16.0, 110.0, KineticAudio.BUS_WORLD)
			_begin_saw_return()
		else:
			global_position = next_pos
			if _leg_t >= 0.85:
				_begin_saw_return()
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		if _leg_t < float(_hit_enemies.get(e.get_instance_id(), -1.0)) + SAW_RECUT_SEC:
			continue
		if global_position.distance_to(e.get_aim_target_pos()) < blast_radius:
			_hit_enemies[e.get_instance_id()] = _leg_t
			var killed := e.take_damage(damage * (1.6 if _returning else 1.0), global_position, velocity.normalized() * 24.0)
			_owner_player.notify_enemy_hit(killed, e.is_minor_enemy())


func _begin_saw_return() -> void:
	_returning = true
	_leg_t = 0.0
	_hit_enemies.clear()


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
		elif kind == ProjKind.RUBBLE and d < 1.9:
			var killed := e.take_damage(damage, global_position, velocity.normalized() * 6.0)
			if _owner_player != null and is_instance_valid(_owner_player):
				_owner_player.notify_enemy_hit(killed, e.is_minor_enemy())
			queue_free()
			return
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
			var falloff := lerpf(1.0, 0.60 if kind == ProjKind.ROCKET or kind == ProjKind.GRAV_ORB else 0.45, clampf(d / blast_radius, 0.0, 1.0))
			var dir := (e.get_aim_target_pos() - pos).normalized()
			var kb := 30.0 * falloff if kind == ProjKind.ROCKET else 12.0
			var killed := e.take_damage(damage * falloff, pos, dir * kb * (2.3 if kind == ProjKind.ROCKET else 3.4) + Vector3(0.0, 7.0, 0.0))
			if kind == ProjKind.ROCKET and not killed:
				e.shove(dir * kb + Vector3(0.0, 7.0, 0.0))
			if _owner_player != null and is_instance_valid(_owner_player):
				_owner_player.notify_enemy_hit(killed, e.is_minor_enemy())

	if _owner_player != null and is_instance_valid(_owner_player):
		if kind == ProjKind.ROCKET:
			_break_walls(pos)
		_owner_player.notify_projectile_explosion(pos, blast_radius, self)
		if kind == ProjKind.GRAV_ORB and is_encore:
			_burst_into_orbs(pos)

	queue_free()


func _burst_into_orbs(pos: Vector3) -> void:
	for k in 4:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (float(k) + 0.5) / 4.0) * 15.0 + Vector3(0.0, 7.0, 0.0)
		var mini_orb := WeaponProjectile.new()
		get_parent().add_child(mini_orb)
		mini_orb.setup(ProjKind.GRAV_ORB, pos + out * 0.08 + Vector3(0.0, 0.6, 0.0), out, _owner_player)
		mini_orb.is_encore = false
		mini_orb.damage = 110.0
		mini_orb.blast_radius = 8.0
		mini_orb.life = 0.55 + 0.12 * float(k)


func _break_walls(pos: Vector3) -> void:
	var dir := velocity.normalized()
	for n in get_tree().get_nodes_in_group(&"breakable_walls"):
		var w := n as BreakableWall
		if w != null and w.is_solid() and w.is_swept(pos - dir * 1.5, pos + dir * 1.5):
			_owner_player.notify_wall_smashed(w, pos - dir * 1.5, dir, velocity.length())
