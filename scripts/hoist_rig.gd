class_name HoistRig
extends Node3D

const REACH := 160.0
const SWAY := 0.13
const LOOSE_SWAY := 0.85
const BLOCK_UP := 1.75
const BEAM_UP := 0.75
const SHOULDER_X := 0.92
const SHOULDER_UP := -0.95

static var _steel: Material = null

var _enemy: KineticEnemy = null
var _yoke: Node3D = null
var _length: float = 10.0
var _time: float = 0.0
var _loose_t: float = -1.0
var _kick: Vector2 = Vector2.ZERO


func _ready() -> void:
	top_level = true
	_enemy = get_parent() as KineticEnemy
	visible = false


func hang(foot: Vector3, height: float) -> void:
	for child in get_children():
		child.queue_free()
	var top := foot + Vector3(0.0, height, 0.0)
	var q := PhysicsRayQueryParameters3D.create(top, top + Vector3(0.0, REACH, 0.0), 1)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var pivot := Vector3(top.x, SupportLines.CABLE_TOP_Y, top.z)
	if not hit.is_empty():
		pivot = hit["position"]
		_add_bar(self, Vector3(0.0, -0.12, 0.0), Vector3(1.7, 0.24, 1.1), _get_steel())
	global_transform = Transform3D(Basis.IDENTITY, pivot)
	_length = maxf(pivot.y - top.y, BLOCK_UP + 0.5)
	_loose_t = -1.0
	_time = randf() * 20.0
	var rope := _length - BLOCK_UP
	for side: float in [-0.24, 0.24]:
		_add_bar(self, Vector3(side, -rope * 0.5, 0.0), Vector3(0.09, rope, 0.09), SupportLines.get_cable_material())
	_yoke = Node3D.new()
	_yoke.position = Vector3(0.0, -_length, 0.0)
	add_child(_yoke)
	_add_bar(_yoke, Vector3(0.0, BLOCK_UP, 0.0), Vector3(0.74, 0.5, 0.36), _get_steel())
	_add_bar(_yoke, Vector3(0.0, BEAM_UP, 0.0), Vector3(SHOULDER_X * 2.0 + 0.3, 0.2, 0.22), _get_steel())
	for side: float in [-1.0, 1.0]:
		_add_rope(Vector3(side * 0.12, BLOCK_UP - 0.2, 0.0), Vector3(side * SHOULDER_X, BEAM_UP + 0.08, 0.0))
		_add_rope(Vector3(side * SHOULDER_X, BEAM_UP, 0.0), Vector3(side * SHOULDER_X, SHOULDER_UP, 0.0))


func snap() -> void:
	if _yoke == null or _loose_t >= 0.0 or not visible:
		return
	_loose_t = 0.0
	_kick = Vector2.from_angle(randf() * TAU)
	KineticAudio.play_world_3d("metal_clank_02", _yoke.global_position, -1.0, 0.72, 0.08, 20.0, 130.0, KineticAudio.BUS_WORLD)
	_move_robot(Vector3.ZERO)


func clear() -> void:
	visible = false
	_loose_t = -1.0
	_yoke = null
	_move_robot(Vector3.ZERO)
	for child in get_children():
		child.queue_free()


func _process(delta: float) -> void:
	if _yoke == null or _enemy == null:
		return
	var loose := _loose_t >= 0.0
	visible = loose or _enemy.is_spawned and _enemy._visual_root != null and _enemy._visual_root.visible
	if not visible:
		return
	_time += delta
	var off := Vector2(sin(_time * 0.83), sin(_time * 0.61 + 1.3)) * SWAY
	if loose:
		_loose_t += delta
		off = off * 0.4 + _kick * sin(_loose_t * 2.6) * exp(-_loose_t * 0.45) * LOOSE_SWAY
	rotation = Vector3(-off.y / _length, 0.0, off.x / _length)
	var cam := get_viewport().get_camera_3d()
	if cam != null and not loose:
		_yoke.rotation.y = atan2(cam.global_position.x - _yoke.global_position.x, cam.global_position.z - _yoke.global_position.z)
	if not loose:
		_move_robot(Vector3(off.x, 0.0, off.y))


func _move_robot(off: Vector3) -> void:
	if _enemy == null or _enemy._visual_root == null:
		return
	var local := _enemy.global_basis.inverse() * off
	_enemy._visual_root.position.x = local.x
	_enemy._visual_root.position.z = local.z


func _add_rope(from: Vector3, to: Vector3) -> void:
	var way := to - from
	var bar := _add_bar(_yoke, (from + to) * 0.5, Vector3(0.07, way.length(), 0.07), SupportLines.get_cable_material())
	bar.rotation.z = -atan2(way.x, way.y)


func _add_bar(root: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var bar := MeshInstance3D.new()
	bar.mesh = SupportLines.get_unit_box_mesh()
	bar.scale = size
	bar.position = at
	bar.material_override = mat
	root.add_child(bar)
	return bar


static func _get_steel() -> Material:
	if _steel == null:
		_steel = load("res://materials/rust_steel.tres") as Material
	return _steel
