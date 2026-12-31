@tool
class_name FreightHoist
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const STONE: Material = preload("res://materials/bunker_concrete.tres")
const SPARE := 4.0
const START_SEC := 0.28
const BACK_SEC := 3.0
const BACK_PACE := 12.0

@export var floor_size: Vector2 = Vector2(8.0, 8.0)
@export var rise: float = 34.0
@export var pace: float = 25.0
@export var gain: float = 34.0
@export var fling: float = 17.0

var _player: PlayerController
var _body: AnimatableBody3D
var _weight: Node3D
var _loop: AudioStreamPlayer3D
var _y: float = 0.0
var _speed: float = 0.0
var _t: float = -1.0
var _up: bool = false


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(floor_size.x, 0.6, floor_size.y)
	col.shape = box
	col.position.y = -0.3
	_body.add_child(col)
	_add_box(_body, Vector3(floor_size.x, 0.6, floor_size.y), Vector3(0.0, -0.3, 0.0), PLATE)
	for s: float in [-1.0, 1.0]:
		_add_box(_body, Vector3(0.4, 0.66, floor_size.y + 0.04), Vector3(s * (floor_size.x * 0.5 - 0.18), -0.3, 0.0), TRIM)
		_add_box(_body, Vector3(floor_size.x + 0.04, 0.64, 0.4), Vector3(0.0, -0.3, s * (floor_size.y * 0.5 - 0.18)), TRIM)
		_add_box(_body, Vector3(0.5, 1.2, 1.4), Vector3(s * (floor_size.x * 0.5 + 0.1), -0.7, 0.0), STEEL)
		_add_box(self, Vector3(0.5, rise + SPARE + 6.0, 0.7), Vector3(s * (floor_size.x * 0.5 + 0.7), (rise + SPARE) * 0.5 - 3.0, 0.0), STEEL)
	_weight = Node3D.new()
	add_child(_weight)
	_add_box(_weight, Vector3(1.6, 4.0, 1.0), Vector3.ZERO, STONE)
	_add_box(_weight, Vector3(1.7, 0.4, 1.1), Vector3(0.0, 1.4, 0.0), TRIM)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.70, 0.40)
	lamp.omni_range = 14.0
	lamp.light_energy = 1.5
	lamp.position = Vector3(0.0, 2.4, 0.0)
	_body.add_child(lamp)
	_pose()
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = load("res://assets/audio/world/cable_tension_loop.ogg")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 10.0
	_loop.max_distance = 90.0
	_loop.volume_db = -10.0
	_loop.pitch_scale = 1.15
	_body.add_child(_loop)


func _add_box(to: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	to.add_child(mi)


func _pose() -> void:
	_body.position.y = _y
	_weight.position = Vector3(floor_size.x * 0.5 + 1.9, rise + SPARE - 1.0 - _y, 0.0)


func reset_set_piece() -> void:
	_y = 0.0
	_speed = 0.0
	_t = -1.0
	_up = false
	if _loop != null:
		_loop.stop()
	_pose()


func _is_aboard() -> bool:
	if _player.is_dead:
		return false
	var at := to_local(_player.global_position)
	return absf(at.x) < floor_size.x * 0.5 + 0.35 and absf(at.z) < floor_size.y * 0.5 + 0.35 and at.y > _y - 0.6 and at.y < _y + 0.55


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	var aboard := _is_aboard()
	if _t < 0.0:
		if aboard and _player.is_on_floor():
			_t = 0.0
			_loop.play()
			KineticAudio.play_world_3d("blast_door_unlatch", global_position, 2.0, 0.8, 0.03, 18.0, 110.0, KineticAudio.BUS_WORLD)
			_player._shake_trauma = maxf(_player._shake_trauma, 0.35)
		return
	_t += delta
	if _up:
		if _t > BACK_SEC and not aboard:
			_y = maxf(0.0, _y - BACK_PACE * delta)
			_pose()
			if _y <= 0.0:
				_up = false
				_t = -1.0
		return
	if _t < START_SEC:
		return
	_speed = minf(pace, _speed + gain * delta)
	_y = minf(rise, _y + _speed * delta)
	_pose()
	if aboard and _player.velocity.y < 6.0:
		_player.global_position.y = global_position.y + _y + 0.01
		_player.velocity.y = 0.0
	if _y < rise:
		return
	_up = true
	_t = 0.0
	_speed = 0.0
	_loop.stop()
	KineticAudio.play_world_3d("press_slam", global_position + Vector3(0.0, _y, 0.0), 3.0, 0.8, 0.03, 24.0, 140.0, KineticAudio.BUS_WORLD)
	_player._shake_trauma = maxf(_player._shake_trauma, 0.6)
	if aboard:
		_player.floor_snap_length = 0.0
		_player.global_position.y += 0.12
		_player.velocity.y = fling
		_player._air_time = 0.0
