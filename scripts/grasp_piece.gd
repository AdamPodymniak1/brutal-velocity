@tool
class_name GraspPiece
extends Node3D


const LABEL := "THE GRASP"
const CHUNK: Material = preload("res://materials/bunker_concrete.tres")

@export var lead_sec: float = 1.2
@export var lead_least: float = 24.0
@export var lead_most: float = 52.0

var _player: PlayerController
var _t: float = -1.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	add_to_group(&"resettable_set_pieces")


func _build() -> void:
	pass


func reset_set_piece() -> void:
	_t = -1.0


func _find_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
	return _player != null


func _get_offset() -> Vector3:
	return to_local(_player.global_position)


func _get_lead(sec: float) -> float:
	return clampf(_player.horiz_speed * sec, lead_least, lead_most)


func _is_due(at: Vector3, sec: float, wide: float = 11.0, tall: float = 9.0) -> bool:
	return at.z > 0.0 and at.z < _get_lead(sec) and absf(at.x) < wide and absf(at.y) < tall and not _player.is_dead


func _add_box(size: Vector3, at: Vector3, skin: Material, to: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = skin
	mi.position = at
	(to if to != null else self).add_child(mi)
	return mi


func _add_wall(size: Vector3, at: Vector3, skin: Material) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.add_to_group(&"no_wallrun")
	wall.add_to_group(&"hollow")
	wall.position = at
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	wall.add_child(col)
	add_child(wall)
	_add_box(size, Vector3.ZERO, skin, wall)
	return wall


func _show_wall(wall: StaticBody3D, on: bool) -> void:
	wall.visible = on
	(wall.get_child(0) as CollisionShape3D).set_deferred(&"disabled", not on)


func _sound(key: String, at: Vector3, vol: float, pitch: float = 1.0, unit: float = 20.0, far: float = 120.0) -> void:
	KineticAudio.play_world_3d(key, to_global(at), vol, pitch, 0.05, unit, far, KineticAudio.BUS_WORLD)


func _break_noise(at: Vector3, big: bool) -> void:
	KineticAudio.play_break_stone(to_global(at))
	_sound("grasp_lunge", at, 3.0 if big else -1.0, 0.9 if big else 1.08)
	if big:
		KineticAudio.play_world_3d("slam_concrete_01", to_global(at), 2.0, 0.8, 0.05, 24.0, 140.0, KineticAudio.BUS_WORLD)


func _shake(at: Vector3, power: float) -> void:
	var far := _player.global_position.distance_to(to_global(at))
	_player._shake_trauma = maxf(_player._shake_trauma, power * smoothstep(60.0, 8.0, far))
