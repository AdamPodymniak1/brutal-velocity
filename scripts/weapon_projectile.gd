class_name WeaponProjectile
extends Node3D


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
var _mesh: MeshInstance3D
var _ring: MeshInstance3D
var _ring_outer: MeshInstance3D
var _mat: StandardMaterial3D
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
	if kind == ProjKind.ROCKET:
		KineticAudio.attach_loop_3d(self, "rocket_thruster_loop", -3.5, 12.0, 110.0)
	elif kind == ProjKind.GRAV_ORB:
		var loop_p := KineticAudio.attach_loop_3d(self, "cable_tension_loop", -6.5, 10.0, 85.0)
		if loop_p != null:
			loop_p.pitch_scale = 0.72


func _build_visual() -> void:
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match kind:
		ProjKind.ROCKET:
			_mat.albedo_color = Color(0.84, 0.80, 0.70)
			_mesh = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.45, 0.45, 1.25)
			_mesh.mesh = bm
			_mesh.material_override = _mat
			add_child(_mesh)

			_ring = MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.55
			tm.outer_radius = 0.72
			tm.rings = 16
			tm.ring_segments = 8
			_ring.mesh = tm
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.albedo_color = Color(0.74, 0.76, 0.78)
			_ring.material_override = rmat
			_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			add_child(_ring)
		ProjKind.GRAV_ORB:
			_mat.albedo_color = Color(0.82, 0.78, 0.68)
			_mesh = MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.56
			sm.height = 1.12
			_mesh.mesh = sm
			_mesh.material_override = _mat
			add_child(_mesh)

			_ring = MeshInstance3D.new()
			var tm_g := TorusMesh.new()
			tm_g.inner_radius = 0.78
			tm_g.outer_radius = 0.96
			tm_g.rings = 20
			tm_g.ring_segments = 8
			_ring.mesh = tm_g
			var rmat_g := StandardMaterial3D.new()
			rmat_g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat_g.albedo_color = Color(0.76, 0.78, 0.80)
			_ring.material_override = rmat_g
			add_child(_ring)

			_ring_outer = MeshInstance3D.new()
			var tm_o := TorusMesh.new()
			tm_o.inner_radius = 1.06
			tm_o.outer_radius = 1.18
			tm_o.rings = 20
			tm_o.ring_segments = 8
			_ring_outer.mesh = tm_o
			var rmat_o := StandardMaterial3D.new()
			rmat_o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat_o.albedo_color = Color(0.68, 0.64, 0.54)
			_ring_outer.material_override = rmat_o
			_ring_outer.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			add_child(_ring_outer)
		ProjKind.DISC:
			_mat.albedo_color = Color(0.82, 0.84, 0.84)
			_mesh = MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.24, 0.16, 1.05)
			_mesh.mesh = cm
			_mesh.material_override = _mat
			add_child(_mesh)
		ProjKind.SHRAPNEL_WAVE:
			_mat.albedo_color = Color(0.84, 0.86, 0.86)
			_mesh = MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(3.4, 0.45, 1.4)
			_mesh.mesh = wm
			_mesh.material_override = _mat
			add_child(_mesh)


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
	if _ring != null:
		_ring.scale = Vector3.ONE * (1.45 if _is_targeted else 1.0)
		_ring.rotation.z = _spin_t * 4.5
		if kind == ProjKind.GRAV_ORB:
			_ring.rotation.x = _spin_t * 3.1
	if _ring_outer != null:
		_ring_outer.scale = Vector3.ONE * (1.35 if _is_targeted else 1.0)
		_ring_outer.rotation.y = -_spin_t * 3.8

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
					_owner_player.notify_enemy_hit(killed)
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
					_owner_player.notify_enemy_hit(killed)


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
				_owner_player.notify_enemy_hit(killed)

	if _owner_player != null and is_instance_valid(_owner_player):
		_owner_player.notify_projectile_explosion(pos, blast_radius, self)

	queue_free()
