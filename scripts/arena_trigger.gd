@tool
class_name ArenaTrigger
extends Area3D


@export var arena_id: String = "c3_arena_1"
@export var arena_title: String = "ARENA"
@export var trigger_size: Vector3 = Vector3(24.0, 18.0, 8.0):
	set(v):
		trigger_size = v
		if is_inside_tree():
			_rebuild_shape()

var _triggered: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_rebuild_shape()
	if not Engine.is_editor_hint():
		add_to_group(&"arena_triggers")
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)


func _rebuild_shape() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = trigger_size
	col.shape = bs
	col.position = Vector3(0.0, trigger_size.y * 0.5, 0.0)
	add_child(col)


func reset_trigger() -> void:
	_triggered = false


func _on_body_entered(body: Node3D) -> void:
	if _triggered:
		return
	var player := body as PlayerController
	if player == null:
		return
	_triggered = true
	get_tree().call_group(&"kinetic_enemies", &"activate_arena_spawn", arena_id)
	get_tree().call_group(&"arena_barriers", &"activate_arena_containment", arena_id)
	get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)
	player.kinetic_event.emit("ARENA SEALED - " + arena_title, 0.0, 0.85, global_position)
