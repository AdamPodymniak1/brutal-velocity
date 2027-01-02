@tool
class_name Estate
extends Node3D


const CONCRETE: Texture2D = preload("res://assets/textures/megastructure/concrete_slab_wall_diff.jpg")
const LOOK: Shader = preload("res://shaders/estate.gdshader")
const DEEP := 300.0

@export var route: PackedVector3Array = PackedVector3Array()
@export var near_gap: float = 44.0
@export var rows: int = 3
@export var wide: PackedVector3Array = PackedVector3Array()

var _mat: ShaderMaterial
var _spots: Array[Transform3D] = []
var _looks: PackedColorArray = PackedColorArray()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_mat = ShaderMaterial.new()
	_mat.shader = LOOK
	_mat.set_shader_parameter(&"grain", CONCRETE)
	_mat.set_shader_parameter(&"dark_from", -40.0)
	_mat.set_shader_parameter(&"dark_to", -330.0)
	_spots.clear()
	_looks = PackedColorArray()
	_rng.seed = 2127
	_raise()
	_flush()


func put_out(front: float) -> void:
	_mat.set_shader_parameter(&"front_z", front)


func _box(size: Vector3, at: Vector3, bright: float = 1.0, lit: float = 0.0, rusty: float = 0.0, turn: float = 0.0) -> void:
	_spots.append(Transform3D(Basis(Vector3.UP, turn).scaled_local(size), at))
	_looks.append(Color(bright, lit, rusty, 1.0))


func _get_mid(z: float) -> Vector3:
	if route.is_empty():
		return Vector3(0.0, 0.0, z)
	for i in route.size() - 1:
		if z <= route[i].z and z >= route[i + 1].z:
			return route[i].lerp(route[i + 1], (route[i].z - z) / maxf(route[i].z - route[i + 1].z, 0.01))
	return Vector3(route[0].x, route[0].y, z) if z > route[0].z else Vector3(route[route.size() - 1].x, route[route.size() - 1].y, z)


func _get_gap(z: float) -> float:
	for span in wide:
		if z < span.x and z > span.y:
			return span.z
	return near_gap


func _raise() -> void:
	if route.is_empty():
		return
	var from := route[0].z + 260.0
	var to := route[route.size() - 1].z - 620.0
	var z := from
	while z > to:
		var mid := _get_mid(z)
		for s: float in [-1.0, 1.0]:
			for k in rows:
				if _rng.randf() < 0.16:
					continue
				var w := _rng.randf_range(16.0, 30.0)
				var d := _rng.randf_range(24.0, 46.0)
				var x := mid.x + s * (_get_gap(z) + w * 0.5 + 52.0 * k + _rng.randf_range(0.0, 20.0))
				var top := mid.y + _rng.randf_range(-16.0, 26.0) + 24.0 * k * _rng.randf()
				_tower(Vector3(x, top, z + _rng.randf_range(-9.0, 9.0)), w, d, s)
		z -= _rng.randf_range(42.0, 58.0)
	for i in 26:
		var f := float(i) / 25.0
		var w := _rng.randf_range(40.0, 90.0)
		if absf(lerpf(-620.0, 620.0, f) - _get_mid(route[0].z - 1030.0).x) < 130.0 + w * 0.5:
			continue
		_tower(Vector3(lerpf(-620.0, 620.0, f), route[0].y + _rng.randf_range(20.0, 130.0), route[0].z - 900.0 - _rng.randf_range(0.0, 260.0)), w, 50.0, -1.0, true)


func _tower(at: Vector3, w: float, d: float, side: float, plain: bool = false) -> void:
	var foot := at.y - DEEP
	var bright := _rng.randf_range(0.72, 1.12)
	_box(Vector3(w, DEEP, d), Vector3(at.x, (at.y + foot) * 0.5, at.z), bright, _rng.randf_range(0.10, 0.30), 0.12)
	_box(Vector3(w + 1.2, 1.5, d + 1.2), Vector3(at.x, at.y + 0.5, at.z), bright * 0.9)
	if plain:
		return
	var shaft := _rng.randf_range(5.0, 8.0)
	_box(Vector3(shaft, 5.0, shaft), Vector3(at.x + _rng.randf_range(-0.25, 0.25) * w, at.y + 3.4, at.z + _rng.randf_range(-0.3, 0.3) * d), bright * 0.82, 0.05)
	_box(Vector3(0.5, 11.0, 0.5), Vector3(at.x - w * 0.3, at.y + 6.0, at.z - d * 0.3), 0.5, 0.0, 0.9)
	_box(Vector3(3.0, 0.3, 0.3), Vector3(at.x - w * 0.3, at.y + 10.0, at.z - d * 0.3), 0.5, 0.0, 0.9)
	var face := at.x - side * (w * 0.5 + 0.7)
	var n := int(d / 9.0)
	for i in n:
		var z := at.z + d * 0.5 - (i + 0.5) * d / n
		for f in 7:
			_box(Vector3(1.5, 1.1, 3.4), Vector3(face, at.y - 3.4 - f * 5.8, z), bright * 0.92, 0.0, 0.3 if _rng.randf() < 0.3 else 0.0)


func _flush() -> void:
	var cube := BoxMesh.new()
	cube.material = _mat
	var i := 0
	while i < _spots.size():
		var n := mini(700, _spots.size() - i)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = cube
		many.instance_count = n
		for k in n:
			many.set_instance_transform(k, _spots[i + k])
			many.set_instance_color(k, _looks[i + k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = many
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		i += n
