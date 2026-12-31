class_name SeraphLegs
extends Node3D


const COUNT := 8
const BONES := 3
const REACH := 7.6
const HIP_RING := 0.62
const STEPPING_MAX := 3
const STRETCH_MAX := 1.62
const STRETCH_MIN := 0.34
const KNEE_PULL := 210.0
const KNEE_DRAG := 9.0
const FOOT_PULL := 120.0
const FOOT_DRAG := 8.0
const LIMP_PULL := 26.0
const TIPS := 3
const WAYS: Array[Vector3] = [
	Vector3(-0.80, -0.75, -0.55),
	Vector3(0.80, -0.75, -0.55),
	Vector3(-1.0, 0.10, -0.12),
	Vector3(1.0, 0.10, -0.12),
	Vector3(-0.62, 0.85, 0.20),
	Vector3(0.62, 0.85, 0.20),
	Vector3(-0.70, -0.60, 0.75),
	Vector3(0.70, -0.60, 0.75),
]
const SPANS: Array[float] = [4.1, 3.7, 4.6, 4.9, 4.2, 4.5, 3.8, 4.3]

static var _bone_mesh: ArrayMesh
static var _tip_mesh: ArrayMesh
static var _bone_mat: StandardMaterial3D

var brace: float = 0.0
var limp: bool = false

var _hip: PackedVector3Array = PackedVector3Array()
var _hold: PackedVector3Array = PackedVector3Array()
var _face: PackedVector3Array = PackedVector3Array()
var _foot: PackedVector3Array = PackedVector3Array()
var _foot_vel: PackedVector3Array = PackedVector3Array()
var _knee_a: PackedVector3Array = PackedVector3Array()
var _knee_a_vel: PackedVector3Array = PackedVector3Array()
var _knee_b: PackedVector3Array = PackedVector3Array()
var _knee_b_vel: PackedVector3Array = PackedVector3Array()
var _from: PackedVector3Array = PackedVector3Array()
var _step_t: PackedFloat32Array = PackedFloat32Array()
var _step_sec: PackedFloat32Array = PackedFloat32Array()
var _grips: Array[bool] = []
var _steps: Array[bool] = []
var _wait: PackedFloat32Array = PackedFloat32Array()
var _bones: MultiMesh
var _tips: MultiMesh
var _t: float = 0.0
var _check: int = 0
var _sound_cd: float = 0.0
var _floor_y: float = 0.0
var _lash_leg: int = -1
var _lash_t: float = 0.0
var _lash_at: Vector3 = Vector3.ZERO
var _awake: bool = false


func _ready() -> void:
	top_level = true
	_make_art()
	_bones = _make_batch(_bone_mesh, COUNT * (BONES + 1))
	_tips = _make_batch(_tip_mesh, COUNT * TIPS)
	for a: PackedVector3Array in [_hip, _hold, _face, _foot, _foot_vel, _knee_a, _knee_a_vel, _knee_b, _knee_b_vel, _from]:
		a.resize(COUNT)
	_step_t.resize(COUNT)
	_step_sec.resize(COUNT)
	_wait.resize(COUNT)
	_grips.resize(COUNT)
	_steps.resize(COUNT)
	visible = false


func _make_batch(mesh: Mesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	batch.custom_aabb = AABB(Vector3.ONE * -10.0, Vector3.ONE * 20.0)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = batch
	mi.material_override = _bone_mat
	add_child(mi)
	return batch


static func _make_art() -> void:
	if _bone_mesh != null:
		return
	_bone_mat = StandardMaterial3D.new()
	_bone_mat.vertex_color_use_as_albedo = true
	_bone_mat.vertex_color_is_srgb = true
	_bone_mat.albedo_texture = load("res://assets/textures/interior/peeling_paint.png")
	_bone_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bone_mat.roughness = 0.62
	_bone_mat.metallic = 0.25
	_bone_mat.emission_enabled = true
	_bone_mat.emission = Color(0.05, 0.034, 0.024)
	var iron := Color(0.30, 0.27, 0.25)
	var gilt := Color(0.86, 0.60, 0.26)
	var bone := Color(0.88, 0.80, 0.64)
	var meat := Color(0.50, 0.17, 0.13)
	_bone_mesh = _lathe([
		[0.00, 0.95, gilt], [0.05, 1.30, gilt], [0.10, 1.05, iron], [0.15, 0.62, meat],
		[0.32, 0.50, bone], [0.55, 0.42, bone], [0.78, 0.50, bone], [0.86, 0.66, meat],
		[0.92, 1.00, iron], [0.97, 1.15, gilt], [1.00, 0.80, gilt],
	], 6)
	_tip_mesh = _lathe([
		[0.00, 1.0, gilt], [0.12, 1.25, iron], [0.34, 0.72, bone], [0.62, 0.62, bone], [0.68, 0.80, iron], [1.00, 0.05, bone],
	], 5)


static func _lathe(rings: Array, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in rings.size() - 1:
		for j in sides:
			var corners := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
			for c: Array in corners:
				var ring: Array = rings[c[0]]
				var a := TAU * float(c[1]) / float(sides)
				st.set_color(ring[2] as Color)
				st.set_uv(Vector2(float(c[1]) / float(sides), float(ring[0]) * 1.4))
				st.add_vertex(Vector3(cos(a) * float(ring[1]), float(ring[0]), sin(a) * float(ring[1])))
	st.generate_normals()
	return st.commit()


func wake(center: Vector3, facing: Basis) -> void:
	_awake = true
	limp = false
	brace = 0.0
	visible = true
	global_position = center
	for i in COUNT:
		_hip[i] = center + facing * (WAYS[i].normalized() * HIP_RING)
		_foot[i] = _hip[i] + facing * WAYS[i].normalized() * 0.6
		_knee_a[i] = _hip[i]
		_knee_b[i] = _foot[i]
		_foot_vel[i] = Vector3.ZERO
		_knee_a_vel[i] = Vector3.ZERO
		_knee_b_vel[i] = Vector3.ZERO
		_grips[i] = false
		_steps[i] = false
		_wait[i] = 0.05 * float(i)


func rest() -> void:
	_awake = false
	limp = false
	visible = false


func flinch(push: Vector3) -> void:
	if limp:
		return
	for i in COUNT:
		var kick := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 1.0), randf_range(-1.0, 1.0)) * 13.0 + push * 0.4
		_knee_a_vel[i] += kick
		_knee_b_vel[i] -= kick * 0.7
		if i % 3 == randi() % 3:
			_let_go(i, randf_range(0.02, 0.16))


func lash(at: Vector3) -> void:
	var best := -1
	var near := INF
	for i in COUNT:
		var gap := _hip[i].distance_to(at)
		if gap < near:
			near = gap
			best = i
	_lash_leg = best
	_lash_t = 0.34
	_lash_at = at
	_steps[best] = false
	_grips[best] = false


func go_limp(push: Vector3) -> void:
	limp = true
	for i in COUNT:
		_grips[i] = false
		_steps[i] = false
		_foot_vel[i] = push * 0.3 + Vector3(randf_range(-3.0, 3.0), randf_range(1.0, 5.0), randf_range(-3.0, 3.0))
		_knee_a_vel[i] += push * 0.4
		_knee_b_vel[i] += push * 0.2


func _let_go(i: int, pause: float) -> void:
	_grips[i] = false
	_steps[i] = false
	_wait[i] = pause


func _count_steps() -> int:
	var busy := 0
	for on in _steps:
		if on:
			busy += 1
	return busy


func _cast(from: Vector3, way: Vector3, far: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + way * far, 1)
	q.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(q)


func _find_hold(i: int, center: Vector3, facing: Basis, drift: Vector3) -> bool:
	var way := (facing * WAYS[i]).normalized()
	for k in 3:
		var loose := 0.16 + 0.24 * float(k)
		var aim := (way + drift * 0.075 + Vector3(randf_range(-loose, loose), randf_range(-loose, loose), randf_range(-loose, loose))).normalized()
		var hit := _cast(center, aim, REACH)
		if hit.is_empty():
			continue
		var at: Vector3 = hit["position"]
		var gap := _hip[i].distance_to(at)
		if gap > SPANS[i] * 1.42 or gap < 0.8:
			continue
		_hold[i] = at
		_face[i] = hit["normal"]
		return true
	return false


func _start_step(i: int) -> void:
	_steps[i] = true
	_from[i] = _foot[i]
	_step_t[i] = 0.0
	_step_sec[i] = clampf(_foot[i].distance_to(_hold[i]) / 26.0, 0.09, 0.24)


func update(delta: float, center: Vector3, facing: Basis, drift: Vector3) -> void:
	if not _awake:
		return
	_t += delta
	_sound_cd = maxf(0.0, _sound_cd - delta)
	global_position = center
	if limp:
		_fall(delta, center, facing)
		_draw(center)
		return
	_lash_t = maxf(0.0, _lash_t - delta)
	_check = (_check + 1) % COUNT
	for i in COUNT:
		var way := (facing * WAYS[i]).normalized()
		_hip[i] = center + way * HIP_RING
		_move_foot(i, delta, center, facing, way, drift)
		_move_knees(i, delta, way)
	_draw(center)


func _move_foot(i: int, delta: float, center: Vector3, facing: Basis, way: Vector3, drift: Vector3) -> void:
	if i == _lash_leg and _lash_t > 0.0:
		var hit_beat := 1.0 - _lash_t / 0.34
		var goal := _lash_at if hit_beat < 0.55 else _hip[i] + way * 1.4
		_foot[i] = _foot[i].lerp(goal, clampf(delta * 26.0, 0.0, 1.0))
		_foot_vel[i] = Vector3.ZERO
		return
	if _steps[i]:
		_step_t[i] += delta / _step_sec[i]
		var f := minf(_step_t[i], 1.0)
		var ease_f := 1.0 - pow(1.0 - f, 3.0)
		var bulge := (_face[i] * 0.8 + (center - _hold[i]).normalized() * 0.5 + Vector3(0.0, 0.25, 0.0)) * sin(PI * f) * 1.1
		_foot[i] = _from[i].lerp(_hold[i], ease_f) + bulge
		if f >= 1.0:
			_steps[i] = false
			_grips[i] = true
			_foot[i] = _hold[i]
			_foot_vel[i] = Vector3.ZERO
			_knee_b_vel[i] += (_face[i] + Vector3(randf_range(-0.6, 0.6), 0.6, randf_range(-0.6, 0.6))) * 7.0
			_step_sound(_hold[i])
		return
	if _grips[i]:
		var span := _hip[i].distance_to(_hold[i])
		var stretch := span / SPANS[i]
		var out := (_hold[i] - center).normalized().dot(way)
		var lost := stretch > STRETCH_MAX or stretch < STRETCH_MIN or out < 0.12
		if not lost and i == _check and brace < 0.5:
			var hit := _cast(center, (_hold[i] - center).normalized(), center.distance_to(_hold[i]) - 0.25)
			lost = not hit.is_empty()
		if lost and (stretch > STRETCH_MAX * 1.35 or _count_steps() < STEPPING_MAX):
			_let_go(i, 0.0)
		return
	_wait[i] -= delta
	if _wait[i] <= 0.0 and _count_steps() < STEPPING_MAX + 1:
		if _find_hold(i, center, facing, drift):
			_start_step(i)
			return
		_wait[i] = randf_range(0.06, 0.18)
	var grope := way * SPANS[i] * 0.72 + Vector3(sin(_t * 9.0 + float(i) * 2.1), sin(_t * 7.0 + float(i)), cos(_t * 8.0 + float(i) * 1.3)) * 0.55
	_foot_vel[i] += ((_hip[i] + grope - _foot[i]) * FOOT_PULL - _foot_vel[i] * FOOT_DRAG) * delta
	_foot[i] += _foot_vel[i].limit_length(40.0) * delta


func _move_knees(i: int, delta: float, way: Vector3) -> void:
	var line := _foot[i] - _hip[i]
	var span := maxf(line.length(), 0.01)
	var along := line / span
	var whole := SPANS[i] * 1.16
	var slack := sqrt(maxf(whole * whole - span * span, 0.0)) * 0.5
	var up := (Vector3(0.0, 1.0, 0.0) if WAYS[i].y < 0.5 else Vector3(0.0, -0.35, 0.0)) + way * 0.85
	up += Vector3(sin(float(i) * 2.4), 0.0, cos(float(i) * 1.7)) * 0.5
	var bow := up - along * up.dot(along)
	bow = bow.normalized() if bow.length_squared() > 0.001 else Vector3.UP
	var shake := Vector3(sin(_t * 61.0 + float(i) * 3.0), sin(_t * 53.0 + float(i) * 5.0), sin(_t * 67.0 + float(i))) * 0.05 * brace
	var goal_a := _hip[i] + line * 0.30 + bow * slack * 1.05 + shake
	var goal_b := _hip[i] + line * 0.72 + bow * slack * 0.72 - way * slack * 0.22 - shake
	_knee_a_vel[i] += ((goal_a - _knee_a[i]) * KNEE_PULL - _knee_a_vel[i] * KNEE_DRAG) * delta
	_knee_b_vel[i] += ((goal_b - _knee_b[i]) * KNEE_PULL * 0.8 - _knee_b_vel[i] * KNEE_DRAG * 0.8) * delta
	_knee_a[i] += _knee_a_vel[i].limit_length(46.0) * delta
	_knee_b[i] += _knee_b_vel[i].limit_length(46.0) * delta
	if _knee_a[i].distance_to(goal_a) > 3.0:
		_knee_a[i] = goal_a
	if _knee_b[i].distance_to(goal_b) > 3.0:
		_knee_b[i] = goal_b


func _fall(delta: float, center: Vector3, facing: Basis) -> void:
	var hit := _cast(center + Vector3(0.0, 0.4, 0.0), Vector3.DOWN, 14.0)
	_floor_y = (hit["position"] as Vector3).y + 0.07 if not hit.is_empty() else center.y - 14.0
	for i in COUNT:
		var way := (facing * WAYS[i]).normalized()
		_hip[i] = center + Vector3(way.x, way.y * 0.4, way.z) * HIP_RING * 0.8
		var part := SPANS[i] * 0.36
		_drop_joint(_knee_a, _knee_a_vel, i, _hip[i], part, delta)
		_drop_joint(_knee_b, _knee_b_vel, i, _knee_a[i], part, delta)
		_drop_joint(_foot, _foot_vel, i, _knee_b[i], part, delta)


func _drop_joint(at: PackedVector3Array, vel: PackedVector3Array, i: int, root: Vector3, far: float, delta: float) -> void:
	vel[i] += Vector3(0.0, -24.0, 0.0) * delta
	var gap := at[i] - root
	var long := gap.length()
	if long > far:
		vel[i] -= gap / long * (long - far) * LIMP_PULL * delta * 8.0
	vel[i] *= 1.0 - clampf(2.4 * delta, 0.0, 1.0)
	at[i] += vel[i].limit_length(34.0) * delta
	if at[i].y < _floor_y:
		at[i].y = _floor_y
		vel[i] = Vector3(vel[i].x * 0.72, absf(vel[i].y) * 0.18, vel[i].z * 0.72)


func _step_sound(at: Vector3) -> void:
	if _sound_cd > 0.0:
		return
	_sound_cd = 0.085
	KineticAudio.play_world_3d("seraph_grip", at, -3.0, randf_range(0.84, 1.22), 0.05, 8.0, 46.0, KineticAudio.BUS_WORLD)


func _put_bone(n: int, a: Vector3, b: Vector3, thick: float, normal_long: float, origin: Vector3) -> void:
	var line := b - a
	var span := maxf(line.length(), 0.02)
	var up := line / span
	var side := up.cross(Vector3(0.31, 0.12, 0.94)).normalized()
	var thin := thick * clampf(sqrt(normal_long / span), 0.55, 1.5)
	_bones.set_instance_transform(n, Transform3D(Basis(side * thin, up * span, side.cross(up) * thin), a - origin))


func _draw(origin: Vector3) -> void:
	for i in COUNT:
		var part := SPANS[i] * 0.36
		var n := i * (BONES + 1)
		_put_bone(n, _hip[i], _knee_a[i], 0.125, part, origin)
		_put_bone(n + 1, _knee_a[i], _knee_b[i], 0.100, part, origin)
		_put_bone(n + 2, _knee_b[i], _foot[i], 0.072, part, origin)
		_put_bone(n + 3, _hip[i].lerp(_knee_a[i], 0.25), _knee_b[i].lerp(_foot[i], 0.35), 0.026, SPANS[i] * 0.7, origin)
		var face := _face[i] if _grips[i] else (_knee_b[i] - _foot[i]).normalized()
		var out := (_foot[i] - _knee_b[i]).normalized()
		out = (out - face * out.dot(face))
		out = out.normalized() if out.length_squared() > 0.01 else face.cross(Vector3(0.4, 0.2, 0.9)).normalized()
		var across := face.cross(out)
		for k in TIPS:
			var spread := (float(k) - 1.0) * 0.95
			var toe := (out * cos(spread) + across * sin(spread) - face * 0.12 if _grips[i] else -face + (out * cos(spread * 2.2) + across * sin(spread * 2.2)) * (0.45 + 0.2 * sin(_t * 11.0 + float(i)))).normalized()
			var side := toe.cross(face + Vector3(0.05, 0.02, 0.03)).normalized()
			var long := 0.46 + 0.08 * float((i + k) % 3)
			_tips.set_instance_transform(i * TIPS + k, Transform3D(Basis(side * 0.045, toe * long, side.cross(toe) * 0.045), _foot[i] + face * 0.05 - origin))
