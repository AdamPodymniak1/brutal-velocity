@tool
class_name LoomShuttle
extends AnimatableBody3D


const TRIM_MATERIAL: Material = preload("res://materials/slide_hazard.tres")

@export var block: Vector3 = Vector3(12.0, 10.0, 3.0)
@export var travel: Vector3 = Vector3(12.0, 0.0, 0.0)
@export var period: float = 3.0
@export var phase: float = 0.0
@export var block_material: Material

var _home: Vector3 = Vector3.ZERO
var _t: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = false
	add_to_group(&"no_wallrun")
	_home = position
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_add_box(block, block_material, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		_add_box(Vector3(block.x + 0.1, 0.9, block.z + 0.1), TRIM_MATERIAL, Vector3(0.0, s * (block.y * 0.5 - 0.7), 0.0))
	var shape := BoxShape3D.new()
	shape.size = block
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	_pose()


func _add_box(size: Vector3, mat: Material, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MovingPaint.of(mat) if mat != null else null
	mi.position = at
	add_child(mi)


func _pose() -> void:
	position = _home + travel * sin(TAU * _t / maxf(period, 0.1) + phase)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	_pose()
