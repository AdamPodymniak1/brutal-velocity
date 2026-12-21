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
@export var shutter_open_y: float = 8.4
@export var shutter_closed_y: float = 2.75

var _retrigger_cd: float = 0.0
var _start_triggered: bool = false
var _shutter_slamming: bool = false
var _shutter_t: float = 0.0
var _shutter_node: Node3D = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_shutter_node = get_node_or_null("BlastShutter") as Node3D
	if _shutter_node != null:
		_shutter_node.position.y = shutter_open_y


func _physics_process(delta: float) -> void:
	if _retrigger_cd > 0.0:
		_retrigger_cd = maxf(0.0, _retrigger_cd - delta)
	if _shutter_slamming and _shutter_node != null:
		_shutter_t = minf(1.0, _shutter_t + delta / 0.16)
		var ease_t := _shutter_t * _shutter_t * _shutter_t
		_shutter_node.position.y = lerpf(shutter_open_y, shutter_closed_y, ease_t)
		if _shutter_t >= 1.0:
			_shutter_slamming = false
			_shutter_node.position.y = shutter_closed_y


func _on_body_entered(body: Node3D) -> void:
	if _retrigger_cd > 0.0:
		return
	if is_start_gate and _start_triggered:
		return
	if body is PlayerController:
		_retrigger_cd = 0.65
		if is_start_gate:
			_start_triggered = true
			if _shutter_node == null:
				_shutter_node = get_node_or_null("BlastShutter") as Node3D
			if _shutter_node != null:
				_shutter_slamming = true
				_shutter_t = 0.0
			KineticAudio.play_gate_slam(global_position)
		var spawn_basis := Basis(Vector3.UP, deg_to_rad(respawn_yaw_deg))
		var spawn_xform := Transform3D(spawn_basis, global_position + spawn_basis * respawn_offset)
		body.notify_checkpoint(checkpoint_index, total_checkpoints, spawn_xform, is_start_gate, is_finish_gate, course_id, course_title)
