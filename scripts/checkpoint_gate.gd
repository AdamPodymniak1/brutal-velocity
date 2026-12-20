class_name CheckpointGate
extends Area3D

@export var checkpoint_index: int = 0
@export var total_checkpoints: int = 9
@export var course_id: int = 1
@export var course_title: String = "COURSE 1"
@export var is_start_gate: bool = false
@export var is_finish_gate: bool = false
@export var respawn_offset: Vector3 = Vector3(0.0, 1.4, 0.0)
@export var respawn_yaw_deg: float = 0.0

var _retrigger_cd: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _retrigger_cd > 0.0:
		_retrigger_cd = maxf(0.0, _retrigger_cd - delta)


func _on_body_entered(body: Node3D) -> void:
	if _retrigger_cd > 0.0:
		return
	if body is PlayerController:
		_retrigger_cd = 0.65
		var spawn_basis := Basis(Vector3.UP, deg_to_rad(respawn_yaw_deg))
		var spawn_xform := Transform3D(spawn_basis, global_position + spawn_basis * respawn_offset)
		body.notify_checkpoint(checkpoint_index, total_checkpoints, spawn_xform, is_start_gate, is_finish_gate, course_id, course_title)
