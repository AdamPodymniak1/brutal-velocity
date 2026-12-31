@tool
class_name StillWater
extends Node3D


const TIDE: Material = preload("res://materials/bunker_tide.tres")
const LINKED := &"linked_pools"

@export var size: Vector2 = Vector2(6.0, 12.0)
@export var deep: float = 6.0
@export var linked: bool = false

var _lift: float = 0.0
var _plates: Array[MeshInstance3D] = []


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_plates.clear()
	for flip: bool in [false, true]:
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = size
		plane.flip_faces = flip
		mi.mesh = plane
		mi.material_override = TIDE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_plates.append(mi)
	if Engine.is_editor_hint():
		return
	add_to_group(WaterDiver.GROUP)
	if linked:
		add_to_group(LINKED)
	WaterDiver.of.call_deferred(get_tree())


func get_surface(point: Vector3) -> float:
	var at := to_local(point)
	if absf(at.x) > size.x * 0.5 or absf(at.z) > size.y * 0.5 or at.y < -deep or at.y > _lift + 6.0:
		return -INF
	return global_position.y + _lift


func set_tide(level: float) -> void:
	_lift = maxf(level - global_position.y, 0.0)
	for plate in _plates:
		plate.position.y = _lift
