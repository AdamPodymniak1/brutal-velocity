class_name BurstFace
extends Node3D


const EYE_SHADER: Shader = preload("res://shaders/burst_eye.gdshader")
const DEAD_EYE: Shader = preload("res://shaders/old_eye.gdshader")
const EYE_X := 4.55
const EYE_Y := 6.9
const EYE_SIZE := Vector3(3.8, 4.6, 4.0)
const EYE_Z := -0.7
const SKIN_SCALE := 3.0
const SPAN := Rect2(-17.0, -5.0, 34.0, 25.0)
const STEP := 0.55
const GUARD_AT := 5.5

var watch: Node3D

var _guard: CollisionShape3D
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_rng.seed = 77
	_noise.seed = 12
	_noise.frequency = 0.16
	var skin := load(OldCaterpillar.YOUNG_DIR + "skin.res") as Texture2D
	var hide_mat := ShaderMaterial.new()
	hide_mat.shader = OldCaterpillar.HEAD_SHADER
	hide_mat.set_shader_parameter(&"skin_tex", skin)
	hide_mat.set_shader_parameter(&"skin_color", Color(0.190, 0.176, 0.160))
	hide_mat.set_shader_parameter(&"crease_color", Color(0.24, 0.075, 0.060))
	hide_mat.set_shader_parameter(&"glint_color", Color(0.34, 0.32, 0.29))
	var meat := ShaderMaterial.new()
	meat.shader = OldCaterpillar.FLESH_SHADER
	meat.set_shader_parameter(&"skin_tex", skin)
	meat.set_shader_parameter(&"tile", Vector2.ONE)
	_add_sheet(hide_mat, false)
	_add_sheet(meat, true)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 36
	ball.rings = 22
	for side: float in [-1.0, 1.0]:
		var mat := ShaderMaterial.new()
		mat.shader = EYE_SHADER
		mat.set_shader_parameter(&"skin_tex", skin)
		mat.set_shader_parameter(&"seed_at", 3.0 + side * 1.3)
		mat.set_shader_parameter(&"torn", 0.40 + side * 0.06)
		_add_ball(ball, mat, Vector3(EYE_X * side, EYE_Y, EYE_Z), EYE_SIZE)
	var dull := ShaderMaterial.new()
	dull.shader = DEAD_EYE
	dull.set_shader_parameter(&"dead", 1.0)
	dull.set_shader_parameter(&"cells", 16.0)
	for q: Vector4 in [Vector4(0.0, 12.3, 0.0, 0.95), Vector4(1.9, 13.0, 0.2, 0.6), Vector4(-1.8, 12.9, 0.2, 0.55), Vector4(0.3, 1.7, -0.1, 0.55)]:
		_add_ball(ball, dull, Vector3(q.x, q.y, _get_depth(Vector2(q.x, q.y)) + q.z), Vector3.ONE * q.w)
	_add_strands(meat)
	_add_floor_mess()
	_add_guard()
	_add_shade()
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.92, 0.94, 1.0)
	lamp.light_energy = 3.4
	lamp.omni_range = 24.0
	lamp.position = Vector3(0.0, 10.0, -12.0)
	add_child(lamp)


func _physics_process(_delta: float) -> void:
	if visible and _guard.disabled and watch != null and watch.global_position.z < global_position.z - GUARD_AT:
		_guard.disabled = false


func _get_eye_gap(p: Vector2) -> float:
	return Vector2((absf(p.x) - EYE_X) / EYE_SIZE.x, (p.y - EYE_Y) / EYE_SIZE.y).length()


func _get_depth(p: Vector2) -> float:
	var gap := _get_eye_gap(p)
	var swell := 2.8 * exp(-(p.x * p.x / 150.0 + (p.y - 7.0) * (p.y - 7.0) / 90.0))
	var lid := 1.25 * exp(-pow((gap - 1.13) / 0.15, 2.0)) * (1.25 if p.y > EYE_Y else 0.95)
	return 1.6 - swell - lid + _noise.get_noise_2d(p.x * 2.0, p.y * 2.0) * 0.9


func _add_sheet(mat: Material, raw: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iy in int(SPAN.size.y / STEP):
		for ix in int(SPAN.size.x / STEP):
			var a := SPAN.position + Vector2(ix, iy) * STEP
			var gap := _get_eye_gap(a + Vector2.ONE * STEP * 0.5)
			var torn := 1.05 + 0.14 * _noise.get_noise_2d(a.x * 7.0, a.y * 7.0)
			if gap < 0.86 or (gap < torn) != raw:
				continue
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p := a + k * STEP
				st.set_color(Color.BLACK)
				st.set_uv(p * 0.11)
				st.add_vertex(Vector3(p.x, p.y, _get_depth(p)) / SKIN_SCALE)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.scale = Vector3.ONE * SKIN_SCALE
	add_child(mi)


func _add_ball(ball: Mesh, mat: Material, at: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	add_child(mi)


func _add_strands(mat: Material) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := EYE_X * side + (float(i) - 1.5) * 0.85 + _rng.randf_range(-0.25, 0.25)
			var drop := _rng.randf_range(0.6, 2.9)
			var from := Vector3(x, EYE_Y - 1.3, EYE_Z + 0.8)
			var lip := Vector3(x + _rng.randf_range(-0.2, 0.2), EYE_Y - 2.6, EYE_Z - 3.35)
			var low := Vector3(lip.x + _rng.randf_range(-0.15, 0.15), lip.y - drop * 0.6, EYE_Z - 3.75)
			var tip := Vector3(low.x, lip.y - drop, EYE_Z - 3.7)
			_add_tube([from, lip, low, tip], _rng.randf_range(0.10, 0.24), mat)


func _add_tube(knots: Array[Vector3], wide: float, mat: Material) -> void:
	var curve := Curve3D.new()
	for i in knots.size():
		var way := (knots[mini(i + 1, knots.size() - 1)] - knots[maxi(i - 1, 0)]) * 0.18
		curve.add_point(knots[i], -way, way)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 14
	for i in rings:
		for j in 6:
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var t := float(i + k.x) / float(rings)
				var turn := TAU * float(j + k.y) / 6.0
				var r := wide * (1.0 - 0.55 * t) * (1.0 + 0.35 * sin(t * 23.0 + wide * 40.0))
				st.set_color(Color.BLACK)
				st.set_uv(Vector2(float(j + k.y) / 6.0, t * 2.0))
				st.add_vertex(curve.sample_baked(curve.get_baked_length() * t) + Vector3(cos(turn), 0.0, sin(turn)) * r)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


func _add_floor_mess() -> void:
	var gore := StandardMaterial3D.new()
	gore.albedo_color = Color(0.20, 0.014, 0.014)
	gore.roughness = 1.0
	gore.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for q: Vector4 in [Vector4(-5.0, -5.4, 3.0, 0.085), Vector4(5.4, -5.8, 2.6, 0.085), Vector4(0.6, -8.6, 1.5, 0.095)]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 22:
			for j: int in [-1, i, i + 1]:
				var turn := TAU * float(j % 22) / 22.0
				var r := 0.0 if j < 0 else q.z * (1.0 + 0.8 * _noise.get_noise_2d(cos(turn) * 4.0 + q.x * 5.0, sin(turn) * 4.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x + cos(turn) * r * 1.2, q.w, q.y + sin(turn) * r))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = gore
		add_child(mi)
	var plate := CylinderMesh.new()
	plate.top_radius = 0.5
	plate.bottom_radius = 0.5
	plate.height = 0.07
	plate.radial_segments = 6
	plate.rings = 0
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.46, 0.38, 0.24)
	glass.roughness = 1.0
	for i in 26:
		var shard := MeshInstance3D.new()
		shard.mesh = plate
		shard.material_override = glass if i % 4 != 0 else gore
		shard.position = Vector3(_rng.randf_range(-9.5, 9.5), 0.14, -4.0 - 13.0 * pow(_rng.randf(), 1.5))
		shard.rotation = Vector3(_rng.randf_range(-0.22, 0.22), _rng.randf() * TAU, _rng.randf_range(-0.22, 0.22))
		shard.scale = Vector3.ONE * _rng.randf_range(0.5, 1.25)
		add_child(shard)


func _add_shade() -> void:
	var slab := BoxMesh.new()
	slab.size = Vector3(40.0, 34.0, 1.6)
	var mi := MeshInstance3D.new()
	mi.mesh = slab
	mi.position = Vector3(0.0, 7.0, 1.75)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(mi)


func _add_guard() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(27.0, 22.0, 4.2)
	_guard = CollisionShape3D.new()
	_guard.shape = box
	_guard.position = Vector3(0.0, 8.0, -1.3)
	_guard.disabled = true
	body.add_child(_guard)
