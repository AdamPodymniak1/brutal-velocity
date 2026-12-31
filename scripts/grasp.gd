class_name Grasp
extends Node3D


const CORE_SHADER: Shader = preload("res://shaders/grasp_core.gdshader")
const WALKERS := 10
const REACHERS := 6
const PELT := 104
const CORE := 1.35
const RIM := 1.62
const SLAPS: Array[String] = ["grasp_slap_01", "grasp_slap_02", "grasp_slap_03", "grasp_slap_04"]

var center: Vector3 = Vector3.ZERO
var forward: Vector3 = Vector3.FORWARD
var prey: Vector3 = Vector3.ZERO
var hunger: float = 0.0
var wide: float = 1.0
var squash: float = 1.0
var open: float = 1.0
var grip_far: float = 16.0
var limp: float = 0.0
var ahead: Callable
var still_arms: bool = false
var quiet: bool = false

var _limbs: GraspArms
var _core: MeshInstance3D
var _core_mat: ShaderMaterial
var _basis: Basis = Basis.IDENTITY
var _clock: float = 0.0
var _dir: PackedVector3Array = PackedVector3Array()
var _girth: PackedFloat32Array = PackedFloat32Array()
var _flip: PackedFloat32Array = PackedFloat32Array()
var _from: PackedVector3Array = PackedVector3Array()
var _spot: PackedVector3Array = PackedVector3Array()
var _face: PackedVector3Array = PackedVector3Array()
var _step: PackedFloat32Array = PackedFloat32Array()
var _held: PackedByteArray = PackedByteArray()
var _slap_cd: float = 0.0
var _rays: int = 0
var _turn: int = 0
var _noise: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	_noise.seed = 23
	_limbs = GraspArms.new()
	add_child(_limbs)
	_limbs.setup(WALKERS + REACHERS, PELT)
	_core = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = CORE
	ball.height = CORE * 2.0
	ball.radial_segments = 20
	ball.rings = 12
	_core.mesh = ball
	_core_mat = ShaderMaterial.new()
	_core_mat.shader = CORE_SHADER
	_core_mat.set_shader_parameter(&"skin", GraspArms.SKIN)
	_core.material_override = _core_mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	for list: Variant in [_from, _spot, _face, _step, _held]:
		list.resize(WALKERS + REACHERS)
	for k in PELT:
		var y := 1.0 - 2.0 * (float(k) + 0.5) / float(PELT)
		var a := float(k) * 2.39996
		_dir.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
		_girth.append(1.05 + pow(_noise.randf(), 2.2) * 1.7)
		_flip.append(_noise.randf() * 0.6)
	for i in WALKERS + REACHERS:
		_limbs.girth[i] = _noise.randf_range(0.095, 0.145) if i < WALKERS else _noise.randf_range(0.075, 0.105)
		_limbs.palm[i] = _noise.randf_range(1.35, 1.75) if i < WALKERS else _noise.randf_range(1.0, 1.4)
		_limbs.length[i] = 5.0


func place(at: Vector3, way: Vector3) -> void:
	center = at
	forward = way
	for i in WALKERS + REACHERS:
		_held[i] = 0
		_step[i] = 1.0
		_spot[i] = at + way * 1.5
		_from[i] = at
		_limbs.tip[i] = at + way * 1.5
	_core.global_position = at


func set_clear(near: float) -> void:
	_limbs.set_clear(near)


func set_glow(amount: float) -> void:
	_limbs.set_glow(amount)
	_core_mat.set_shader_parameter(&"glow", amount)


func get_tip(i: int) -> Vector3:
	return _limbs.tip[i]


func _seek(i: int) -> bool:
	if _rays >= 5:
		return false
	_rays += 1
	_turn += 1
	var far := _noise.randf_range(0.18, 1.0) * grip_far
	var from: Vector3 = center + forward * far
	var way := forward
	if ahead.is_valid():
		var ray: Array = ahead.call(far)
		from = ray[0]
		way = ray[1]
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	var up := side.cross(way).normalized()
	var a := TAU * (float(i) / float(WALKERS) + 0.07 * sin(float(_turn) * 1.7)) + _noise.randf_range(-0.22, 0.22)
	var out := (side * cos(a) + up * sin(a) + way * _noise.randf_range(-0.15, 0.35)).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + out * 11.0, 1)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit["collider"] is PlayerController:
		return false
	var n: Vector3 = hit["normal"]
	_from[i] = _limbs.tip[i]
	_spot[i] = (hit["position"] as Vector3) + n * 0.10
	var lay := way - n * way.dot(n)
	_face[i] = lay.normalized() if lay.length_squared() > 0.01 else up
	_step[i] = 0.0
	_held[i] = 1
	_limbs.pose[i] = [0, 1, 2, 5, 0, 1][_turn % 6]
	return true


func update(delta: float) -> void:
	_clock += delta
	_slap_cd -= delta
	_rays = 0
	var speed := (center - _core.global_position).length() / maxf(delta, 0.001)
	var roll_axis := Vector3.UP.cross(forward)
	if roll_axis.length_squared() > 0.01 and limp <= 0.0:
		_basis = Basis(roll_axis.normalized(), minf(speed, 30.0) * delta * 0.16) * _basis
		_basis = _basis.orthonormalized()
	_core.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(wide, wide * squash, wide)), center)
	_move_walkers(delta)
	_move_reachers(delta)
	_move_pelt(delta)
	_limbs.refresh(center)


func _root_of(i: int, toward: Vector3) -> Vector3:
	var way := (toward - center).normalized()
	return center + (way * 0.9 + _basis * _dir[i * 7 % PELT] * 0.35).normalized() * CORE * 0.86 * wide * Vector3(1, squash, 1)


func _move_walkers(delta: float) -> void:
	for i in WALKERS:
		_step[i] += delta / 0.13
		var past := (_spot[i] - center).dot(forward)
		var gap := center.distance_to(_spot[i])
		if limp <= 0.0 and not still_arms and (_held[i] == 0 or _step[i] > 1.0 and (past < -2.4 - 0.5 * float(i % 4) or gap > grip_far + 7.0)):
			if not _seek(i) and gap > grip_far + 7.0:
				_held[i] = 0
		var goal := _spot[i]
		if _held[i] == 0:
			var a := TAU * float(i) / float(WALKERS) + _clock * 0.6
			goal = center + (_basis * _dir[i * 9]) * (3.4 + sin(_clock * 2.3 + float(i)) * 0.7) + forward * (2.0 + sin(a))
			_limbs.tip[i] = _limbs.tip[i].lerp(goal, minf(1.0, delta * 9.0))
			_limbs.lay[i] = Vector3.ZERO
		else:
			var f := clampf(_step[i], 0.0, 1.0)
			if f < 1.0:
				_limbs.tip[i] = _from[i].lerp(goal, f * f * (3.0 - 2.0 * f)) + (center - goal).normalized() * sin(f * PI) * 0.8
				_limbs.lay[i] = Vector3.ZERO
			else:
				if _limbs.lay[i] == Vector3.ZERO and _slap_cd <= 0.0 and not quiet:
					_slap_cd = _noise.randf_range(0.05, 0.11)
					KineticAudio.play_world_3d(SLAPS[_noise.randi() % 4], goal, -9.0, 1.0, 0.16, 11.0, 60.0, KineticAudio.BUS_WORLD)
				_limbs.tip[i] = goal
				_limbs.lay[i] = _face[i]
		var root := _root_of(i, _limbs.tip[i])
		_limbs.root[i] = root
		_limbs.length[i] = maxf(5.0, root.distance_to(_limbs.tip[i]) * (1.14 + 0.05 * sin(float(i) * 3.0)))
		var side := forward.cross(Vector3.UP)
		_limbs.pole[i] = Vector3.UP * (1.0 if i % 3 != 0 else -0.6) + side * sin(float(i) * 2.2) + _bow(root, _limbs.tip[i])


func _bow(from: Vector3, to: Vector3) -> Vector3:
	if not ahead.is_valid():
		return Vector3.ZERO
	var gap := from.distance_to(to)
	if gap < 6.0:
		return Vector3.ZERO
	var ray: Array = ahead.call(gap * 0.5)
	return ((ray[0] as Vector3) - from.lerp(to, 0.5)).limit_length(4.0) * 0.8


func _move_reachers(delta: float) -> void:
	for n in REACHERS:
		var i := WALKERS + n
		var to := prey - center
		var gap := to.length()
		var way := to / maxf(gap, 0.01)
		var side := way.cross(Vector3.UP).normalized()
		var up := side.cross(way)
		var a := TAU * float(n) / float(REACHERS) + sin(_clock * 0.9 + float(n)) * 0.5
		var beat := 0.5 + 0.5 * sin(_clock * (3.2 + 0.4 * float(n)) + float(n) * 1.9)
		var far := minf(lerpf(2.6, 9.0, hunger) + beat * 1.4, maxf(gap - 1.1, 1.2))
		var goal := center + way * far + (side * cos(a) + up * sin(a)) * (0.5 + 0.13 * far * (1.0 - 0.5 * hunger))
		_limbs.tip[i] = _limbs.tip[i].lerp(goal, minf(1.0, delta * (7.0 + 7.0 * hunger)))
		_limbs.lay[i] = Vector3.ZERO
		var root := _root_of(i, _limbs.tip[i])
		_limbs.root[i] = root
		_limbs.length[i] = maxf(3.4, root.distance_to(_limbs.tip[i]) * 1.12)
		_limbs.pole[i] = side * cos(a) + up * (sin(a) + 0.4)
		_limbs.pose[i] = 1 if beat > 0.45 else 0


func _move_pelt(delta: float) -> void:
	var to := (prey - center).normalized()
	var calm := 1.0 - limp
	for k in PELT:
		var d := _basis * _dir[k]
		var facing := d.dot(to)
		var twitch := sin(_clock * (5.0 + float(k % 7)) + float(k) * 1.3) * 0.16 * calm
		var side := d.cross(Vector3(0.3, 0.8, 0.5)).normalized()
		var way := (d * (1.0 - 0.45 * maxf(0.0, facing)) + to * (0.65 * clampf(facing + 0.55, 0.0, 1.0)) * open + side * twitch).normalized()
		_flip[k] -= delta * calm
		if _flip[k] <= 0.0:
			_flip[k] = _noise.randf_range(0.10, 0.55)
			var n := _limbs.arms + k
			_limbs.pose[n] = 4 if open < 0.5 and _noise.randf() > open else [0, 1, 2, 3, 5, 6, 7, 0][_noise.randi() % 8]
		var deep := 0.62 if k % 4 == 0 else 1.0
		var spot := d * lerpf(CORE * 0.7, RIM * 0.80, deep) * wide
		spot.y *= squash
		_limbs.place_loose(k, center + spot, way, _girth[k] * wide * lerpf(0.55, 1.0, open) * lerpf(1.0, 0.75, limp))
