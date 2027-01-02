@tool
class_name RopeLine
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const STONE: Material = preload("res://materials/dark_concrete.tres")
const DEEP := 260.0
const WARM := Color(1.0, 0.68, 0.36)
const RED := Color(1.0, 0.14, 0.05)

@export var goal: Vector3 = Vector3(0.0, 90.0, -760.0)
@export var start_deep: float = 30.0
@export var has_station: bool = true

var _bars: Array[Transform3D] = []
var _blocks: Array[Transform3D] = []
var _glows: Dictionary = {}


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bars.clear()
	_blocks.clear()
	_glows = {WARM: [] as Array[Transform3D], RED: [] as Array[Transform3D]}
	_string_up()
	if has_station:
		_raise_station()
	_flush(_bars, STEEL)
	_flush(_blocks, STONE)
	for tint: Color in _glows:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 2.4
		_flush(_glows[tint], mat)


func _bar(from: Vector3, to: Vector3, thick: float) -> void:
	var way := to - from
	var long := way.length()
	var up := Vector3.RIGHT if absf(way.normalized().y) > 0.98 else Vector3.UP
	_bars.append(Transform3D(Basis.looking_at(way / long, up).scaled_local(Vector3(thick, thick, long)), (from + to) * 0.5))


func _block(size: Vector3, at: Vector3, turn: float = 0.0) -> void:
	_blocks.append(Transform3D(Basis(Vector3.UP, turn).scaled_local(size), at))


func _glow(size: Vector3, at: Vector3, tint: Color = WARM) -> void:
	(_glows[tint] as Array[Transform3D]).append(Transform3D(Basis.from_scale(size), at))


func _string_up() -> void:
	var last := Vector3.ZERO
	for i in range(1, CableCar.SPANS + 1):
		var at := goal * (float(i) / float(CableCar.SPANS))
		if i < CableCar.SPANS:
			_raise_mast(at)
		for s: float in [-Foodhouse.ROPE, Foodhouse.ROPE]:
			var prior := last + Vector3(s, 0.0, 0.0)
			for k in range(1, 13):
				var q := float(k) / 12.0
				var next := last.lerp(at, q) + Vector3(s, -sin(q * PI) * CableCar.SAG, 0.0)
				_bar(prior, next, 0.10)
				prior = next
		last = at


func _raise_mast(at: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.6, 1.6]:
			_bar(Vector3(at.x + s * 13.0, at.y - DEEP, at.z + z * 3.0), at + Vector3(s * 4.8, 5.0, z), 0.9)
		_bar(at + Vector3(s * Foodhouse.ROPE, 5.4, 0.0), at + Vector3(s * Foodhouse.ROPE, 0.1, 0.0), 0.28)
		for k in 10:
			var a := float(k) / 10.0
			var b := float(k + 1) / 10.0
			var from := Vector3(at.x + s * lerpf(4.8, 13.0, a), at.y + 5.0 - (DEEP + 5.0) * a, at.z)
			var to := Vector3(at.x - s * lerpf(4.8, 13.0, b), at.y + 5.0 - (DEEP + 5.0) * b, at.z)
			if k > 0:
				_bar(from, to, 0.45)
	_bar(at + Vector3(-6.4, 5.6, 0.0), at + Vector3(6.4, 5.6, 0.0), 1.3)
	_glow(Vector3(0.7, 0.7, 0.7), at + Vector3(0.0, 7.0, 0.0), RED)


func _raise_station() -> void:
	var at := goal + Vector3(0.0, -6.0, -18.0)
	_block(Vector3(46.0, 220.0, 34.0), at + Vector3(0.0, -110.0, -10.0))
	_block(Vector3(20.0, 12.0, 16.0), at + Vector3(-11.0, 6.0, -14.0))
	_block(Vector3(140.0, 180.0, 90.0), at + Vector3(-70.0, -112.0, -70.0), 0.2)
	_block(Vector3(150.0, 190.0, 90.0), at + Vector3(78.0, -120.0, -84.0), -0.25)
	for k in 7:
		_glow(Vector3(1.6, 1.0, 0.2), at + Vector3(-18.0 + 6.0 * k, -5.0, 7.1))
		_glow(Vector3(1.6, 1.0, 0.2), at + Vector3(-18.0 + 6.0 * k, -14.0, 7.1))
	var dome := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 11.0
	ball.height = 22.0
	ball.radial_segments = 18
	ball.rings = 9
	dome.mesh = ball
	dome.material_override = STONE
	dome.position = at + Vector3(12.0, 3.0, -14.0)
	add_child(dome)
	for k in 9:
		var x := (k - 4.0) * 30.0
		var foot := at + Vector3(x, -40.0, -150.0 - absf(x) * 0.12)
		var high := 190.0
		for s: float in [-1.0, 1.0]:
			_bar(foot + Vector3(s * 5.0, 0.0, 0.0), foot + Vector3(s * 1.6, high, 0.0), 1.5)
		for j in 12:
			var y := high * float(j) / 12.0
			_bar(foot + Vector3(-4.6 + y * 0.016, y, 0.0), foot + Vector3(4.6 - y * 0.016, y + high / 12.0, 0.0), 0.7)
		_glow(Vector3(2.2, 2.2, 2.2), foot + Vector3(0.0, high + 2.0, 0.0), RED)
		if k < 8:
			for j in 11:
				var y := 20.0 + 16.0 * j
				_bar(foot + Vector3(0.0, y, 0.0), foot + Vector3(30.0, y, -0.12 * (absf(x + 30.0) - absf(x))), 0.55)


func _flush(spots: Array[Transform3D], mat: Material) -> void:
	if spots.is_empty():
		return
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
