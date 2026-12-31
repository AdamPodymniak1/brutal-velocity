@tool
class_name MovingPiece
extends Node3D


const TRIM_MATERIAL: Material = preload("res://materials/slide_hazard.tres")

@export var piece_size: Vector3 = Vector3(10.0, 8.0, 1.0):
	set(v):
		piece_size = v
		if is_inside_tree():
			_rebuild()
@export var piece_material: Material:
	set(v):
		piece_material = v
		if is_inside_tree():
			_rebuild()
@export var hinge: Vector3 = Vector3.ZERO
@export var start_offset: Vector3 = Vector3(0.0, 8.0, 0.0)
@export var start_turn: Vector3 = Vector3.ZERO
@export var move_sec: float = 1.2
@export var falls: bool = false
@export var chase_distance: float = 0.0
@export var chase_closed: float = 0.7
@export var slowest_pace: float = 13.0
@export var reopen_after_sec: float = 0.0
@export var trimmed: bool = false
@export var trigger_center: Vector3 = Vector3(0.0, 0.0, 30.0)
@export var trigger_size: Vector3 = Vector3(16.0, 10.0, 3.0)

var _body: AnimatableBody3D
var _k: float = 0.0
var _rate: float = 0.0
var _rest_t: float = 0.0
var _player: PlayerController


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	_body.add_child(_make_box(piece_size, piece_material, Vector3.ZERO))
	if trimmed:
		_body.add_child(_make_box(Vector3(piece_size.x + 0.04, 0.9, piece_size.z + 0.16), TRIM_MATERIAL, Vector3(0.0, -piece_size.y * 0.5 + 0.42, 0.0)))
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = piece_size
	col.shape = box
	_body.add_child(col)
	_pose()
	if Engine.is_editor_hint():
		return
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = trigger_center
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = trigger_size
	acol.shape = abox
	area.add_child(acol)
	area.body_entered.connect(_on_body_entered)
	add_child(area)


func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = pos
	return mi


func _pose() -> void:
	var left := 1.0 - (_k * _k if falls else _k)
	var turn := Basis.from_euler(start_turn * (PI / 180.0) * left)
	_body.transform = Transform3D(turn, hinge + start_offset * left - turn * hinge)


func reset_set_piece() -> void:
	_k = 0.0
	_rate = 0.0
	_rest_t = 0.0
	_pose()


func _on_body_entered(body: Node3D) -> void:
	var p := body as PlayerController
	if p == null or _rate != 0.0 or _k > 0.0:
		return
	_player = p
	var sec := move_sec
	if chase_distance > 0.0:
		var pace := maxf(Vector2(p.velocity.x, p.velocity.z).length(), slowest_pace) * p.movement_time_scale
		sec = chase_distance / pace / maxf(chase_closed, 0.1)
	_rate = 1.0 / maxf(sec, 0.05)
	KineticAudio.play_world_3d("struct_screech_02" if falls else "blast_door_unlatch", global_position, 2.0, 0.9, 0.04, 34.0, 240.0, KineticAudio.BUS_WORLD)


func _is_player_under(next_k: float) -> bool:
	if start_offset.y <= 0.0 or falls or _player == null:
		return false
	var q := to_local(_player.global_position)
	if absf(q.x) > piece_size.x * 0.5 + 0.4 or absf(q.z) > piece_size.z * 0.5 + 0.7:
		return false
	var edge := start_offset.y * (1.0 - next_k) - piece_size.y * 0.5
	return q.y < edge + 0.5 and edge < q.y + _player.slide_collider_height + 0.25


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _rate > 0.0:
		var next := minf(1.0, _k + _rate * delta)
		if _is_player_under(next):
			_rest_t += delta
			if reopen_after_sec > 0.0 and _rest_t > 1.0:
				_rate = -0.8
			return
		_k = next
		_pose()
		if _k >= 1.0:
			_rate = 0.0
			_rest_t = 0.0
			_land()
	elif _rate < 0.0:
		_k = maxf(0.0, _k + _rate * delta)
		_pose()
		if _k <= 0.0:
			_rate = 0.0
	elif _k >= 1.0 and reopen_after_sec > 0.0:
		_rest_t += delta
		if _rest_t >= reopen_after_sec:
			_rate = -0.8


func _land() -> void:
	KineticAudio.play_world_3d("slam_concrete_01" if falls else "gate_slam_shut", global_position, 2.0, 0.82, 0.05, 36.0, 260.0, KineticAudio.BUS_WORLD)
	if _player == null:
		return
	var near := clampf(1.0 - _player.global_position.distance_to(global_position) / 70.0, 0.0, 1.0)
	_player._shake_trauma = clampf(_player._shake_trauma + (0.65 if falls else 0.3) * near, 0.0, 1.0)
	if falls:
		for i in 3:
			_player._spawn_dust_burst(to_global(Vector3((float(i) - 1.0) * piece_size.x * 0.4, piece_size.y * 0.5, -piece_size.z * 0.45)), Vector3.UP, 8, 1.7)
