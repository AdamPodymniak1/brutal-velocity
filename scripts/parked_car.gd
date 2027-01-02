@tool
class_name ParkedCar
extends StaticBody3D


const SNOW: Material = preload("res://materials/snow_cover.tres")
const BULK := Vector3(1.86, 1.50, 4.6)

@export var truck: bool = false
@export var loaded: bool = false
@export var snowed: bool = true


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var kind := "rack" if truck else "car"
	_add(kind + "_body", Vector3.ZERO)
	_add(kind + "_head", BugBody.HEAD_AT + Vector3(0.0, 0.0, 0.26))
	_add(kind + "_tail", BugBody.TAIL_AT + Vector3(0.0, -0.06, -0.26))
	_add("wheels", Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		var door := _add(kind + "_door", Vector3(s * 0.82, 0.02, -0.52) if not truck else Vector3(s * 0.80, 0.10, -0.98))
		door.scale = Vector3(s, 1.0, 1.0 if not truck else 0.72)
	if loaded:
		_add("rack_rails", BugBody.RACK_AT + Vector3(0.0, 0.45, 0.0))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BULK
	col.shape = shape
	col.position = Vector3(0.0, BULK.y * 0.5, 0.0)
	add_child(col)
	if snowed:
		for q: Array in [[Vector3(1.16, 0.07, 1.25), Vector3(0.0, 1.40, 0.14)], [Vector3(1.30, 0.06, 0.95), Vector3(0.0, 0.93, -1.50)], [Vector3(1.24, 0.06, 0.55), Vector3(0.0, 0.98, 1.62)]]:
			var mi := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = q[0]
			mi.mesh = box
			mi.position = q[1]
			mi.material_override = SNOW
			add_child(mi)
	add_to_group(&"no_wallrun")


func _add(key: String, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BugArt.get_plain(key)
	mi.position = at + Vector3(0.0, 0.62, 0.0)
	add_child(mi)
	return mi
