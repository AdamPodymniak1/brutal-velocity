@tool
class_name AirJet
extends Area3D


@export var tube_size: Vector3 = Vector3(4.0, 4.0, 30.0)
@export var blow: Vector3 = Vector3(0.0, 0.0, -36.0)
@export var centering: float = 7.0

var _player: PlayerController
var _inside: bool = false
var _axis: Vector3 = Vector3.FORWARD


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = tube_size
	col.shape = box
	add_child(col)
	if Engine.is_editor_hint():
		return
	_axis = (global_basis * blow).normalized()
	body_entered.connect(_on_enter)
	body_exited.connect(_on_leave)


func _on_enter(body: Node3D) -> void:
	var p := body as PlayerController
	if p == null or p.is_dead:
		return
	_player = p
	_inside = true
	p._release_grapple()
	p.moves.cancel_move()
	p._shake_trauma = maxf(p._shake_trauma, 0.4)
	KineticAudio.play_world_3d("tube_shot", p.global_position + _axis * 3.0, 3.0, 1.0, 0.04, 16.0, 90.0, KineticAudio.BUS_WORLD)


func _on_leave(body: Node3D) -> void:
	if body == _player:
		_inside = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not _inside or _player == null or not is_instance_valid(_player):
		return
	if _player.is_dead or _player.console_open:
		_inside = false
		return
	var pace := blow.length()
	var chest := _player.global_position + Vector3(0.0, 0.9, 0.0)
	var off := chest - global_position
	var stray := off - _axis * off.dot(_axis)
	var along := maxf(_player.velocity.dot(_axis), pace)
	var side := _player.velocity - _axis * _player.velocity.dot(_axis)
	side = side.lerp(-stray * centering, clampf(delta * 10.0, 0.0, 1.0))
	_player.velocity = _axis * minf(along, 42.0) + side
	_player._air_time = 0.0
