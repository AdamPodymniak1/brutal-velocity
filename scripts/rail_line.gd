@tool
class_name RailLine
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const STONE: Material = preload("res://materials/concrete.tres")
const DARK: Material = preload("res://materials/dark_concrete.tres")
const SNOW: Material = preload("res://materials/frost_dark.tres")
const WOOD: Material = preload("res://materials/bunker_planks.tres")
const BED := -1.44
const GAUGE := 0.80
const SLEEPER := 0.9
const SPAN := 26.0
const POLE := 30.0
const DEEP := 180.0
const WARM := Color(1.0, 0.70, 0.38)
const RED := Color(1.0, 0.16, 0.06)

@export var back: float = 70.0
@export var ahead: float = 1500.0
@export var bare_to: float = 0.0
@export var seed_by: int = 12

var _sets: Dictionary = {}


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sets.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_by
	_lay_track()
	_raise_bridge()
	_raise_poles()
	_raise_sheds(rng)
	for mat: Material in _sets:
		_flush(_sets[mat], mat)


func _put(mat: Material, size: Vector3, at: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	if not _sets.has(mat):
		_sets[mat] = [] as Array[Transform3D]
	(_sets[mat] as Array[Transform3D]).append(Transform3D(turn.scaled_local(size), at))


func _rod(mat: Material, from: Vector3, to: Vector3, thick: float) -> void:
	var way := to - from
	_put(mat, Vector3(thick, thick, way.length()), (from + to) * 0.5, Basis.looking_at(way.normalized(), Vector3.RIGHT if absf(way.normalized().y) > 0.98 else Vector3.UP))


func _glow(tint: Color) -> StandardMaterial3D:
	for mat: Material in _sets:
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).emission == tint:
			return mat
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = tint
	lamp.emission_enabled = true
	lamp.emission = tint
	lamp.emission_energy_multiplier = 2.6
	return lamp


func _lay_track() -> void:
	var long := back + ahead
	var mid := (back - ahead) * 0.5
	var parts := int(long / 60.0)
	for k in parts:
		var z := back - long * (float(k) + 0.5) / float(parts)
		for s: float in [-1.0, 1.0]:
			_put(STEEL, Vector3(0.11, 0.18, long / float(parts)), Vector3(s * GAUGE, BED - 0.09, z))
			_put(SNOW, Vector3(1.1, 0.5, long / float(parts)), Vector3(s * 2.55, BED - 0.34, z))
			_put(STONE, Vector3(0.45, 1.15, long / float(parts)), Vector3(s * 3.30, BED - 0.12, z))
		_put(DARK, Vector3(6.9, 1.1, long / float(parts)), Vector3(0.0, BED - 1.05, z))
	for k in int(long / SLEEPER):
		_put(WOOD, Vector3(2.5, 0.16, 0.24), Vector3(0.0, BED - 0.26, back - float(k) * SLEEPER))
	_put(SNOW, Vector3(4.6, 0.10, long), Vector3(0.0, BED - 0.46, mid))


func _raise_bridge() -> void:
	var n := int((back + ahead) / SPAN)
	for k in n:
		var z := back - SPAN * (float(k) + 0.5)
		_put(STONE, Vector3(5.4, 1.5, 2.6), Vector3(0.0, BED - 2.3, z))
		for s: float in [-1.0, 1.0]:
			_put(STONE, Vector3(1.5, DEEP, 1.7), Vector3(s * 1.8, BED - 2.9 - DEEP * 0.5, z))
			_rod(STEEL, Vector3(s * 2.9, BED - 1.5, z), Vector3(s * 2.9, BED - 4.2, z - SPAN * 0.25), 0.24)
			_rod(STEEL, Vector3(s * 2.9, BED - 4.2, z - SPAN * 0.25), Vector3(s * 2.9, BED - 4.2, z - SPAN * 0.75), 0.24)
			_rod(STEEL, Vector3(s * 2.9, BED - 4.2, z - SPAN * 0.75), Vector3(s * 2.9, BED - 1.5, z - SPAN), 0.24)
			_rod(STEEL, Vector3(s * 2.9, BED - 1.5, z - SPAN * 0.5), Vector3(s * 2.9, BED - 4.2, z - SPAN * 0.25), 0.16)
			_rod(STEEL, Vector3(s * 2.9, BED - 1.5, z - SPAN * 0.5), Vector3(s * 2.9, BED - 4.2, z - SPAN * 0.75), 0.16)
		for j in 3:
			_put(STONE, Vector3(5.2, 0.8, 1.0), Vector3(0.0, BED - 24.0 - 40.0 * float(j), z))


func _raise_poles() -> void:
	var warm := _glow(WARM)
	for k in int(ahead / POLE):
		var z := -bare_to - POLE * float(k)
		if z < -ahead:
			break
		var s := 1.0 if k % 2 == 0 else -1.0
		_put(STEEL, Vector3(0.24, 9.4, 0.24), Vector3(s * 3.25, BED + 4.6, z))
		_rod(STEEL, Vector3(s * 3.25, BED + 8.9, z), Vector3(s * 0.6, BED + 8.9, z), 0.14)
		_rod(STEEL, Vector3(s * 3.25, BED + 7.4, z), Vector3(s * 1.5, BED + 8.9, z), 0.09)
		_put(STEEL, Vector3(0.5, 0.14, 0.9), Vector3(s * 2.1, BED + 7.1, z))
		_rod(STEEL, Vector3(s * 3.25, BED + 7.2, z), Vector3(s * 2.1, BED + 7.2, z), 0.09)
		_put(warm, Vector3(0.34, 0.10, 0.6), Vector3(s * 2.1, BED + 6.99, z))
		for q: float in [-1.0, 1.0]:
			_rod(STEEL, Vector3(q * 2.9, BED + 9.4, z), Vector3(q * 2.9, BED + 8.9 - 0.25, z - POLE * 0.5), 0.035)
			_rod(STEEL, Vector3(q * 2.9, BED + 8.9 - 0.25, z - POLE * 0.5), Vector3(q * 2.9, BED + 9.4, z - POLE), 0.035)
		_put(STEEL, Vector3(6.3, 0.10, 0.10), Vector3(0.0, BED + 9.3, z))


func _raise_sheds(rng: RandomNumberGenerator) -> void:
	var warm := _glow(WARM)
	var red := _glow(RED)
	var z := -bare_to - 150.0
	while z > -ahead + 120.0:
		var wide := rng.randf_range(5.4, 6.4)
		var tall := rng.randf_range(8.0, 9.2)
		var n := rng.randi_range(5, 9)
		for k in n:
			var at := z - 6.5 * float(k)
			for s: float in [-1.0, 1.0]:
				_put(STONE, Vector3(1.0, tall + 7.0, 1.2), Vector3(s * wide, BED + (tall - 7.0) * 0.5, at))
				_rod(STEEL, Vector3(s * (wide - 0.5), BED - 2.6, at), Vector3(s * 2.9, BED - 1.3, at), 0.5)
			_put(STONE, Vector3(wide * 2.0 + 1.0, 1.0, 1.2), Vector3(0.0, BED + tall, at))
			_put(SNOW, Vector3(wide * 2.0 + 1.2, 0.3, 1.4), Vector3(0.0, BED + tall + 0.6, at))
			_put(warm, Vector3(1.4, 0.10, 0.24), Vector3(0.0, BED + tall - 0.56, at))
		_put(red, Vector3(0.4, 0.4, 0.2), Vector3(3.6, BED + 4.2, z + 9.0))
		_put(STEEL, Vector3(0.16, 4.2, 0.16), Vector3(3.6, BED + 2.1, z + 9.0))
		z -= 6.5 * float(n) + rng.randf_range(190.0, 260.0)


func _flush(spots: Array[Transform3D], mat: Material) -> void:
	var cube := BoxMesh.new()
	cube.material = mat
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = cube
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = many
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
