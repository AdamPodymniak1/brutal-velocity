@tool
class_name SignalArray
extends Node3D


const RED := Color(1.0, 0.16, 0.06)

@export var long: float = 300.0
@export var high: float = 90.0
@export var deep: float = 120.0
@export var step: float = 24.0
@export var rows: int = 9
@export var face: float = 1.0
@export var steel: Material

var _bars: Array[Transform3D] = []


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bars.clear()
	var n := int(long / step) + 1
	for k in n:
		_raise_mast(-step * float(k), k)
	for j in rows:
		var y := high * (float(j) + 0.6) / float(rows)
		for k in n - 1:
			var z := -step * (float(k) + 0.5)
			for s: float in [-1.0, 1.0]:
				_cage(Vector3(face * 3.4, y, z + s * step * 0.24), step * 0.19)
			_bar(Vector3(face * 1.0, y, z), Vector3(face * 3.4, y, z), 0.16)
	for j in 4:
		var y := high * (float(j) + 1.0) / 4.0 - 1.0
		_bar(Vector3(0.0, y, 0.0), Vector3(0.0, y, -step * float(n - 1)), 0.42)
	var cube := BoxMesh.new()
	cube.material = steel
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = cube
	many.instance_count = _bars.size()
	for i in _bars.size():
		many.set_instance_transform(i, _bars[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = many
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _raise_mast(z: float, k: int) -> void:
	for q: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
		_bar(Vector3(q.x * 1.3, -deep, z + q.y * 1.3), Vector3(q.x * 0.9, high, z + q.y * 0.9), 0.42)
	var y := -36.0
	var i := 0
	while y < high - 4.0:
		var s := 1.0 if i % 2 == 0 else -1.0
		for q: float in [-1.0, 1.0]:
			_bar(Vector3(-s * 1.1, y, z + q * 1.1), Vector3(s * 1.1, y + 4.6, z + q * 1.1), 0.18)
			_bar(Vector3(q * 1.1, y, z - s * 1.1), Vector3(q * 1.1, y + 4.6, z + s * 1.1), 0.18)
		y += 4.6
		i += 1
	if k % 2 == 1:
		return
	var lamp := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.9, 0.9)
	lamp.mesh = box
	var glow := StandardMaterial3D.new()
	glow.albedo_color = RED
	glow.emission_enabled = true
	glow.emission = RED
	glow.emission_energy_multiplier = 2.4
	lamp.material_override = glow
	lamp.position = Vector3(0.0, high + 0.7, z)
	add_child(lamp)


func _cage(at: Vector3, half: float) -> void:
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		var o := Vector3(cos(a), sin(a), 0.0) * 0.95
		_bar(at + o + Vector3(0.0, 0.0, half * 0.72), at + o - Vector3(0.0, 0.0, half * 0.72), 0.13)
		_bar(at + o + Vector3(0.0, 0.0, half * 0.72), at + Vector3(0.0, 0.0, half), 0.13)
		_bar(at + o - Vector3(0.0, 0.0, half * 0.72), at - Vector3(0.0, 0.0, half), 0.13)


func _bar(from: Vector3, to: Vector3, thick: float) -> void:
	var way := to - from
	var size := way.length()
	way /= size
	_bars.append(Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.98 else Vector3.UP).scaled_local(Vector3(thick, thick, size)), (from + to) * 0.5))
