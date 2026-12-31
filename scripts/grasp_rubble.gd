class_name GraspRubble
extends MultiMeshInstance3D


const FALL := 24.0
const LIFE := 7.0

var _at: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _rot: PackedVector3Array = PackedVector3Array()
var _spin: PackedVector3Array = PackedVector3Array()
var _size: PackedVector3Array = PackedVector3Array()
var _floor: float = 0.0
var _age: float = 99.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(count: int, skin: Material, big: float = 1.0) -> void:
	top_level = true
	_rng.seed = 5 + count
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	multimesh.mesh = box
	multimesh.instance_count = count
	multimesh.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	material_override = skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in count:
		_size.append(Vector3(_rng.randf_range(0.18, 0.95), _rng.randf_range(0.12, 0.4), _rng.randf_range(0.18, 0.8)) * big)
	for list: Variant in [_at, _vel, _rot, _spin]:
		list.resize(count)
	hush()


func hush() -> void:
	visible = false
	_age = 99.0
	set_physics_process(false)


func burst(center: Vector3, spread: Vector3, push: Vector3, floor_y: float) -> void:
	global_transform = Transform3D(Basis.IDENTITY, center)
	_floor = floor_y - center.y
	_age = 0.0
	visible = true
	set_physics_process(true)
	for i in _at.size():
		var p := Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5))
		_at[i] = p * spread
		_vel[i] = push * _rng.randf_range(0.35, 1.15) + p * 9.0 + Vector3(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-1.0, 3.0), _rng.randf_range(-2.0, 2.0))
		_rot[i] = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
		_spin[i] = Vector3(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0))
	_pose()


func _pose() -> void:
	for i in _at.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(_rot[i]).scaled(_size[i]), _at[i]))


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFE:
		hush()
		return
	for i in _at.size():
		_vel[i].y -= FALL * delta
		_at[i] += _vel[i] * delta
		_rot[i] += _spin[i] * delta
		var low := _floor + _size[i].y * 0.4
		if _at[i].y < low and _vel[i].y < 0.0:
			_at[i].y = low
			_vel[i] = Vector3(_vel[i].x * 0.55, -_vel[i].y * 0.24 if _vel[i].y < -2.0 else 0.0, _vel[i].z * 0.55)
			_spin[i] *= 0.4
	_pose()
