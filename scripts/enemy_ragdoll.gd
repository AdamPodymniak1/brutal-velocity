class_name EnemyRagdoll
extends Node3D


const DISINTEGRATE_SHADER := preload("res://shaders/enemy_disintegrate.gdshader")

const RAGDOLL_HOLD_SEC := 2.15
const DISINTEGRATE_DUR := 1.25

var _elapsed: float = 0.0
var _ember_cd: float = 0.0
var _accent_col: Color = Color(1.0, 0.30, 0.18)
var _body_mat: ShaderMaterial
var _eye_mat: ShaderMaterial
var _ember_mat: StandardMaterial3D
var _bodies: Array[RigidBody3D] = []
var _embers: Array[Dictionary] = []


func setup(
	enemy_type: int,
	origin_xform: Transform3D,
	init_vel: Vector3,
	hit_pos: Vector3,
	knockback: Vector3,
	accent_col: Color
) -> void:
	add_to_group(&"enemy_ragdolls")
	_accent_col = accent_col

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = DISINTEGRATE_SHADER
	_body_mat.set_shader_parameter(&"albedo_color", Color(0.14, 0.15, 0.19, 1.0))
	_body_mat.set_shader_parameter(&"edge_color", accent_col)
	_body_mat.set_shader_parameter(&"base_emission_color", Color(0.0, 0.0, 0.0, 1.0))
	_body_mat.set_shader_parameter(&"base_emission_energy", 0.0)
	_body_mat.set_shader_parameter(&"roughness_val", 0.44)
	_body_mat.set_shader_parameter(&"metallic_val", 0.35)
	_body_mat.set_shader_parameter(&"dissolve", 0.0)
	_body_mat.set_shader_parameter(&"noise_scale", 4.8)

	_eye_mat = ShaderMaterial.new()
	_eye_mat.shader = DISINTEGRATE_SHADER
	_eye_mat.set_shader_parameter(&"albedo_color", accent_col)
	_eye_mat.set_shader_parameter(&"edge_color", Color(1.0, 0.96, 0.85, 1.0))
	_eye_mat.set_shader_parameter(&"base_emission_color", accent_col)
	_eye_mat.set_shader_parameter(&"base_emission_energy", 2.4)
	_eye_mat.set_shader_parameter(&"roughness_val", 0.20)
	_eye_mat.set_shader_parameter(&"metallic_val", 0.10)
	_eye_mat.set_shader_parameter(&"dissolve", 0.0)
	_eye_mat.set_shader_parameter(&"noise_scale", 6.5)

	_ember_mat = StandardMaterial3D.new()
	_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ember_mat.albedo_color = accent_col.lerp(Color(1.0, 0.96, 0.86), 0.45)

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = 0.28
	phys_mat.friction = 0.64

	var core_size := Vector3(1.25, 1.55, 1.15)
	var core_local := Vector3(0.0, 1.55, 0.0)
	var pelvis_size := Vector3(0.96, 0.55, 0.92)
	var pelvis_local := Vector3(0.0, 0.45, 0.0)
	var eye_size := Vector3(0.95, 0.34, 0.35)
	var eye_local := Vector3(0.0, 1.88, -0.60)
	var wing_size := Vector3(0.28, 1.35, 0.82)
	var wing_x := 0.95
	var wing_y := 1.58

	if enemy_type == 1:
		core_size = Vector3(1.15, 2.05, 1.15)
		core_local = Vector3(0.0, 1.85, 0.0)
		pelvis_size = Vector3(0.88, 0.72, 0.88)
		pelvis_local = Vector3(0.0, 0.46, 0.0)
		eye_size = Vector3(0.55, 0.72, 0.45)
		eye_local = Vector3(0.0, 2.38, -0.60)
		wing_size = Vector3(0.28, 1.35, 0.82)
		wing_x = 0.95
		wing_y = 1.65
	elif enemy_type == 2:
		core_size = Vector3(1.95, 1.05, 1.25)
		core_local = Vector3(0.0, 1.58, 0.0)
		pelvis_size = Vector3(1.25, 0.48, 0.95)
		pelvis_local = Vector3(0.0, 0.72, 0.0)
		eye_size = Vector3(0.95, 0.34, 0.35)
		eye_local = Vector3(0.0, 1.75, -0.64)
		wing_size = Vector3(0.75, 0.36, 1.15)
		wing_x = 1.25
		wing_y = 1.58

	var torso := _make_part(origin_xform * Transform3D(Basis.IDENTITY, core_local), core_size, _body_mat, 3.4, phys_mat)
	var pelvis := _make_part(origin_xform * Transform3D(Basis.IDENTITY, pelvis_local), pelvis_size, _body_mat, 1.9, phys_mat)
	var head := _make_part(origin_xform * Transform3D(Basis.IDENTITY, eye_local), eye_size, _eye_mat, 0.85, phys_mat)

	var left_basis := Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(14.0)))
	var right_basis := Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(-14.0)))
	var wing_l := _make_part(origin_xform * Transform3D(left_basis, Vector3(-wing_x, wing_y, 0.10)), wing_size, _body_mat, 1.15, phys_mat)
	var wing_r := _make_part(origin_xform * Transform3D(right_basis, Vector3(wing_x, wing_y, 0.10)), wing_size, _body_mat, 1.15, phys_mat)

	var heavy_kill := knockback.length() > 13.5
	_join_parts(torso, pelvis, origin_xform * ((core_local + pelvis_local) * 0.5), 48.0, 32.0)
	_join_parts(torso, head, origin_xform * ((core_local + eye_local) * 0.5), 55.0, 42.0)
	if not heavy_kill or randf() < 0.5:
		_join_parts(torso, wing_l, origin_xform * Vector3(-wing_x * 0.62, wing_y, 0.06), 68.0, 45.0)
	if not heavy_kill or randf() < 0.5:
		_join_parts(torso, wing_r, origin_xform * Vector3(wing_x * 0.62, wing_y, 0.06), 68.0, 45.0)

	var push := knockback
	if push.length_squared() < 1.0:
		var away := torso.position - hit_pos
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		push = away.normalized() * 10.5
	var push_spd := clampf(push.length(), 7.5, 28.0)
	push = push.normalized() * push_spd

	var launch_vel := init_vel * 0.45 + push * 0.72 + Vector3(0.0, randf_range(3.6, 6.2), 0.0)
	for rb in _bodies:
		var scatter := Vector3(randf_range(-2.4, 2.4), randf_range(-0.6, 2.4), randf_range(-2.4, 2.4))
		rb.linear_velocity = launch_vel + scatter
		rb.angular_velocity = Vector3(
			randf_range(-5.5, 5.5),
			randf_range(-5.5, 5.5),
			randf_range(-5.5, 5.5)
		)

	var hit_offset := (hit_pos - torso.position).limit_length(1.15)
	torso.apply_impulse(push * 1.45, hit_offset)


func _make_part(world_xform: Transform3D, box_size: Vector3, mat: Material, part_mass: float, phys_mat: PhysicsMaterial) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = part_mass
	rb.gravity_scale = 1.65
	rb.linear_damp = 0.14
	rb.angular_damp = 0.24
	rb.physics_material_override = phys_mat
	rb.transform = world_xform
	add_child(rb)

	var mesh_inst := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mesh_inst.mesh = bm
	mesh_inst.material_override = mat
	rb.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	col.shape = bs
	rb.add_child(col)

	_bodies.append(rb)
	return rb


func _join_parts(body_a: RigidBody3D, body_b: RigidBody3D, anchor_world: Vector3, swing_deg: float, twist_deg: float) -> void:
	var j := ConeTwistJoint3D.new()
	j.position = anchor_world
	add_child(j)
	j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(swing_deg))
	j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(twist_deg))
	j.set_param(ConeTwistJoint3D.PARAM_SOFTNESS, 0.8)
	j.set_param(ConeTwistJoint3D.PARAM_RELAXATION, 1.0)
	j.node_a = j.get_path_to(body_a)
	j.node_b = j.get_path_to(body_b)


func _spawn_ember(pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var s := randf_range(0.09, 0.22)
	bm.size = Vector3(s, s, s)
	m.mesh = bm
	m.material_override = _ember_mat
	add_child(m)
	m.global_position = pos + Vector3(randf_range(-0.55, 0.55), randf_range(-0.45, 0.45), randf_range(-0.55, 0.55))
	var vel := Vector3(randf_range(-1.6, 1.6), randf_range(2.6, 6.2), randf_range(-1.6, 1.6))
	var spin := Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
	_embers.append({
		"node": m,
		"vel": vel,
		"spin": spin,
		"life": randf_range(0.45, 0.85),
		"max_life": 0.85,
	})


func _physics_process(delta: float) -> void:
	_elapsed += delta

	if _elapsed < RAGDOLL_HOLD_SEC:
		var flicker := 0.35 + 0.65 * clampf(1.0 - _elapsed / RAGDOLL_HOLD_SEC, 0.0, 1.0)
		var spark := 0.65 + 0.35 * sin(_elapsed * 38.0)
		if _eye_mat != null:
			_eye_mat.set_shader_parameter(&"base_emission_energy", 2.4 * flicker * spark)
	else:
		var dis_t := clampf((_elapsed - RAGDOLL_HOLD_SEC) / DISINTEGRATE_DUR, 0.0, 1.0)
		if _body_mat != null:
			_body_mat.set_shader_parameter(&"dissolve", dis_t)
		if _eye_mat != null:
			_eye_mat.set_shader_parameter(&"dissolve", dis_t)
			_eye_mat.set_shader_parameter(&"base_emission_energy", lerpf(1.2, 4.5, dis_t))

		var float_grav := lerpf(1.65, -0.22, smoothstep(0.0, 0.75, dis_t))
		for rb in _bodies:
			if is_instance_valid(rb):
				if dis_t >= 1.0:
					rb.visible = false
					rb.freeze = true
				else:
					rb.gravity_scale = float_grav
					rb.linear_damp = lerpf(0.14, 1.8, dis_t)

		_ember_cd -= delta
		if _ember_cd <= 0.0 and dis_t < 0.92 and not _bodies.is_empty():
			_ember_cd = 0.038
			var pick := _bodies[randi() % _bodies.size()]
			if is_instance_valid(pick):
				_spawn_ember(pick.global_position)

	var keep: Array[Dictionary] = []
	for em in _embers:
		var n := em["node"] as MeshInstance3D
		if n == null or not is_instance_valid(n):
			continue
		var life_left: float = float(em["life"]) - delta
		if life_left <= 0.0:
			n.queue_free()
			continue
		em["life"] = life_left
		var v: Vector3 = em["vel"]
		var sp: Vector3 = em["spin"]
		n.global_position += v * delta
		n.rotation += sp * delta
		var sc := clampf(life_left / float(em["max_life"]), 0.0, 1.0)
		n.scale = Vector3.ONE * sc
		keep.append(em)
	_embers = keep

	if _elapsed >= RAGDOLL_HOLD_SEC + DISINTEGRATE_DUR + 0.55:
		queue_free()
