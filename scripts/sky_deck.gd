@tool
class_name SkyDeck
extends AnimatableBody3D


const GRAVITY := 7.5
const TOP := 21.0
const SOLID_TO := 9.0
const GONE_AT := 190.0

@export var size: Vector3 = Vector3(8.0, 0.9, 10.0)
@export var skin: Material
@export var trim: Material
@export var wait: float = 0.42
@export var lean: Vector3 = Vector3(0.10, 0.06, 0.16)
@export var legs: float = 5.0

var _home: Transform3D
var _col: CollisionShape3D
var _t: float = -1.0
var _speed: float = 0.0
var _high: float = 0.0
var _player: PlayerController


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	_col.shape = box
	add_child(_col)
	_add(size, Vector3.ZERO, skin)
	_add(Vector3(size.x + 0.12, 0.34, 0.18), Vector3(0.0, -0.1, size.z * 0.5), trim)
	_add(Vector3(size.x + 0.12, 0.34, 0.18), Vector3(0.0, -0.1, -size.z * 0.5), trim)
	for s: float in [-1.0, 1.0]:
		_add(Vector3(0.34, 0.5, size.z - 0.4), Vector3(s * size.x * 0.34, -size.y * 0.5 - 0.2, 0.0), trim)
		for z: float in [-0.32, 0.32]:
			_add(Vector3(0.3, legs, 0.3), Vector3(s * size.x * 0.34, -size.y * 0.5 - legs * 0.5, size.z * z), trim)
	_home = transform
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")


func _add(box: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box
	mi.mesh = bm
	if mat != null:
		mi.material_override = MovingPaint.of(mat)
	mi.position = at
	add_child(mi)


func reset_set_piece() -> void:
	_t = -1.0
	_speed = 0.0
	_high = 0.0
	transform = _home
	_col.disabled = false
	visible = true


func is_lifted() -> bool:
	return _t >= 0.0


func _is_stepped_on() -> bool:
	if not _player.is_on_floor() or _player.is_dead:
		return false
	var at := to_local(_player.global_position)
	return absf(at.x) < size.x * 0.5 + 0.3 and absf(at.z) < size.z * 0.5 + 0.3 and at.y > 0.0 and at.y < size.y * 0.5 + 0.7


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	if _t < 0.0:
		var chase := AuroraChase.of(self)
		if _is_stepped_on() and chase != null and chase.is_hunting():
			_t = 0.0
		return
	var before := _t
	_t += delta
	if _t < wait:
		return
	if before < wait:
		KineticAudio.play_world_3d("deck_lift_0%d" % (randi() % 2 + 1), global_position, -3.0, 1.0, 0.07, 18.0, 90.0, KineticAudio.BUS_WORLD)
		var chase := AuroraChase.of(self)
		if chase != null:
			chase.hold_up(self)
	if _high > GONE_AT:
		visible = false
		return
	_speed = move_toward(_speed, TOP, GRAVITY * delta)
	_high += _speed * delta
	var f := _t - wait
	transform = Transform3D(_home.basis * Basis.from_euler(lean * minf(f * f * 0.9, f * 1.6)), _home.origin + Vector3(0.0, _high, 0.0))
	if _high > SOLID_TO and not _col.disabled:
		_col.disabled = true
