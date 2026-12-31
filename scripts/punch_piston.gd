@tool
class_name PunchPiston
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const WARN_SEC := 0.25
const EDGE := 0.32
const RIBS := 4

@export var head: Vector3 = Vector3(7.0, 1.0, 6.0)
@export var stroke: float = 16.0
@export var side: float = 1.0
@export var wake: float = 24.0
@export var hold_sec: float = 0.65
@export var out_sec: float = 0.32
@export var back_sec: float = 0.7

var _player: PlayerController
var _body: AnimatableBody3D
var _k: float = 0.0
var _out: bool = false
var _touch_t: float = -1.0
var _light: OmniLight3D
var _rods: Array[MeshInstance3D] = []


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_rods.clear()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = head
	col.shape = box
	col.position.y = -head.y * 0.5
	_body.add_child(col)
	_build_head()
	for z: float in [-0.26, 0.26]:
		var rod := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.34
		cyl.height = 1.0
		cyl.radial_segments = 10
		rod.mesh = cyl
		rod.material_override = MovingPaint.of(STEEL)
		rod.rotation.z = PI * 0.5
		rod.position = Vector3(0.0, -head.y * 0.5, z * head.z)
		add_child(rod)
		_rods.append(rod)
		var collar := MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = 0.42
		ring.bottom_radius = 0.42
		ring.height = 0.34
		ring.radial_segments = 10
		collar.mesh = ring
		collar.material_override = MovingPaint.of(PLATE)
		collar.rotation.z = PI * 0.5
		collar.position = Vector3(side * (head.x * 0.5 + 0.16), -head.y * 0.5, z * head.z)
		_body.add_child(collar)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.30)
	_light.omni_range = 10.0
	_light.light_energy = 1.2
	_light.position = Vector3(0.0, 1.4, 0.0)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 60.0
	_light.distance_fade_length = 20.0
	_body.add_child(_light)
	_pose()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func _build_head() -> void:
	var mid := -head.y * 0.5
	_add_box(_body, Vector3(head.x - EDGE * 2.0, head.y - 0.2, head.z - EDGE * 2.0), Vector3(0.0, -(head.y - 0.2) * 0.5, 0.0), PLATE)
	for x: float in [-1.0, 1.0]:
		_add_box(_body, Vector3(EDGE, head.y, head.z), Vector3(x * (head.x - EDGE) * 0.5, mid + 0.02, 0.0), TRIM)
	for z: float in [-1.0, 1.0]:
		_add_box(_body, Vector3(head.x - EDGE * 2.0, head.y, EDGE), Vector3(0.0, mid + 0.02, z * (head.z - EDGE) * 0.5), TRIM)
	for i in RIBS:
		var x := ((float(i) + 0.5) / float(RIBS) - 0.5) * (head.x - EDGE * 2.0)
		_add_box(_body, Vector3(0.28, 0.24, head.z - EDGE * 2.0), Vector3(x, -head.y + 0.10, 0.0), STEEL)


func _add_box(to: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	to.add_child(mi)


func reset_set_piece() -> void:
	_k = 0.0
	_out = false
	_touch_t = -1.0
	_pose()


func _pose() -> void:
	_body.position = Vector3(side * stroke * (1.0 - _k), 0.0, 0.0)
	var out := maxf(stroke * _k, 0.05)
	for rod in _rods:
		rod.scale.y = out
		rod.position.x = side * (stroke + head.x * 0.5 - out * 0.5)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	var at := to_local(_player.global_position)
	if not _out:
		if _touch_t < 0.0 and not _player.is_dead and at.z < wake and at.z > 0.0 and absf(at.y) < 14.0 and absf(at.x) < stroke + head.x:
			_out = true
			KineticAudio.play_world_3d("tube_shot", global_position, 0.0, 0.7, 0.04, 14.0, 80.0, KineticAudio.BUS_WORLD)
	elif _touch_t < 0.0:
		if _player.is_on_floor() and absf(at.x) < head.x * 0.5 + 0.4 and absf(at.z) < head.z * 0.5 + 0.4 and absf(at.y) < 0.5 or at.z < -head.z:
			_touch_t = 0.0
	else:
		_touch_t += delta
		if _touch_t > hold_sec:
			_out = false
			KineticAudio.play_world_3d("blast_door_unlatch", global_position, -4.0, 1.1, 0.04, 14.0, 80.0, KineticAudio.BUS_WORLD)
	var was := _k
	_k = minf(1.0, _k + delta / out_sec) if _out else maxf(0.0, _k - delta / back_sec)
	if _k != was:
		_pose()
		if _out and _k >= 1.0:
			KineticAudio.play_world_3d("press_slam", global_position, 0.0, 1.05, 0.04, 13.0, 90.0, KineticAudio.BUS_WORLD)
			if at.length() < 26.0:
				_player._shake_trauma = maxf(_player._shake_trauma, 0.24)
	var late := _touch_t > hold_sec - WARN_SEC
	_light.light_color = Color(1.0, 0.22, 0.10) if late else Color(1.0, 0.62, 0.30)
