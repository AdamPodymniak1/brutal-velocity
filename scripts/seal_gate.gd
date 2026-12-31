@tool
class_name SealGate
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const SHUT_SEC := 0.62
const BEHIND := 2.6

@export var size: Vector3 = Vector3(6.0, 4.6, 0.7)
@export var wet: bool = true

var _player: PlayerController
var _body: AnimatableBody3D
var _lamp: OmniLight3D
var _bulb: StandardMaterial3D
var _sprays: Array[GPUParticles3D] = []
var _k: float = 0.0
var _set: bool = false


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sprays.clear()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	_body.add_child(col)
	_add_box(_body, size, Vector3.ZERO, PLATE)
	_add_box(_body, Vector3(size.x + 0.02, 0.64, size.z + 0.10), Vector3(0.0, 0.3 - size.y * 0.5, 0.0), TRIM)
	for y: float in [-0.12, 0.14, 0.40]:
		_add_box(_body, Vector3(size.x + 0.01, 0.30, size.z + 0.18), Vector3(0.0, size.y * y, 0.0), STEEL)
	for x: float in [-0.36, -0.12, 0.12, 0.36]:
		_add_box(_body, Vector3(0.26, size.y - 0.8, size.z + 0.12), Vector3(size.x * x, 0.3, 0.0), STEEL)
	_bulb = StandardMaterial3D.new()
	_bulb.emission_enabled = true
	_add_box(self, Vector3(0.5, 0.3, 0.3), Vector3(0.0, size.y - 0.35, -size.z * 0.5 - 0.42), STEEL)
	var lens := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.18, 0.1)
	lens.mesh = bm
	lens.material_override = _bulb
	lens.position = Vector3(0.0, size.y - 0.35, -size.z * 0.5 - 0.62)
	add_child(lens)
	_lamp = OmniLight3D.new()
	_lamp.omni_range = 10.0
	_lamp.light_energy = 1.5
	_lamp.position = Vector3(0.0, size.y - 0.6, -size.z * 0.5 - 1.4)
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 50.0
	_lamp.distance_fade_length = 15.0
	add_child(_lamp)
	if wet:
		for q: Vector3 in [Vector3(-size.x * 0.42, 0.10, 1.0), Vector3(size.x * 0.30, 0.10, 1.0), Vector3(size.x * 0.49, size.y * 0.55, 0.7), Vector3(-size.x * 0.49, size.y * 0.36, 0.7)]:
			var spray := WaterDiver.make_spray(46, 0.6, 5.5 * q.z, 16.0, Vector3(0.24, 0.02, 0.02))
			(spray.process_material as ParticleProcessMaterial).direction = Vector3(-signf(q.x) * 0.25, 0.25, -1.0)
			spray.position = Vector3(q.x, q.y, -size.z * 0.5 - 0.1)
			add_child(spray)
			_sprays.append(spray)
	_pose()


func _add_box(to: Node3D, box_size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	to.add_child(mi)


func is_shut() -> bool:
	return _k >= 1.0


func _pose() -> void:
	_body.position = Vector3(0.0, size.y * (0.5 + 0.985 * (1.0 - _k * _k)), 0.0)
	var col := Color(1.0, 0.24, 0.11) if _k > 0.0 else Color(1.0, 0.70, 0.38)
	_bulb.albedo_color = col * 0.5
	_bulb.emission = col
	_bulb.emission_energy_multiplier = 2.6
	_lamp.light_color = col
	for spray in _sprays:
		spray.emitting = _k >= 1.0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	var at := to_local(_player.global_position)
	var past := at.z < -BEHIND if not _set else at.z < 0.0
	if past != _set:
		_set = past
		if _set and at.length() < 30.0:
			KineticAudio.play_world_3d("blast_door_unlatch", global_position, 2.0, 0.7, 0.0, 26.0, 140.0, KineticAudio.BUS_WORLD)
	var goal := 1.0 if _set else 0.0
	if _k == goal:
		return
	_k = move_toward(_k, goal, delta / SHUT_SEC)
	if not _set:
		_k = 0.0
	_pose()
	if _k >= 1.0 and at.length() < 40.0:
		KineticAudio.play_world_3d("gate_slam_shut", global_position, 1.0, 0.72, 0.0, 34.0, 200.0, KineticAudio.BUS_WORLD)
		if wet:
			KineticAudio.play_world_3d("splash_big", global_position, -8.0, 0.7, 0.0, 16.0, 80.0, KineticAudio.BUS_WORLD)
		_player._shake_trauma = maxf(_player._shake_trauma, 0.5)
