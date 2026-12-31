@tool
class_name CheckpointGate
extends Area3D

@export var checkpoint_index: int = 0:
	set(v):
		checkpoint_index = v
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var total_checkpoints: int = 9
@export var course_id: int = 1
@export var course_title: String = "CUSTOM LEVEL"
@export var is_start_gate: bool = false:
	set(v):
		is_start_gate = v
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var is_finish_gate: bool = false:
	set(v):
		is_finish_gate = v
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var respawn_offset: Vector3 = Vector3(0.0, 1.4, 0.0):
	set(v):
		respawn_offset = v
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var respawn_yaw_deg: float = 0.0:
	set(v):
		respawn_yaw_deg = v
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var shutter_open_y: float = 8.4
@export var shutter_closed_y: float = 2.75

var _retrigger_cd: float = 0.0
var _start_triggered: bool = false
var _pending_start_player: PlayerController = null
var _shutter_slamming: bool = false
var _shutter_t: float = 0.0
var _shutter_node: Node3D = null


func _ready() -> void:
	_shutter_node = get_node_or_null("BlastShutter") as Node3D
	if _shutter_node != null:
		_shutter_node.position.y = shutter_open_y
	if not Engine.is_editor_hint():
		add_to_group(&"checkpoint_gates")
		if is_start_gate:
			add_to_group(&"start_gates")
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)
		if not body_exited.is_connected(_on_body_exited):
			body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _retrigger_cd > 0.0:
		_retrigger_cd = maxf(0.0, _retrigger_cd - delta)
	if is_start_gate and not _start_triggered and _pending_start_player != null:
		if not is_instance_valid(_pending_start_player):
			_pending_start_player = null
		else:
			var local_p := to_local(_pending_start_player.global_position)
			if local_p.z <= -0.85:
				var p := _pending_start_player
				_pending_start_player = null
				_trigger_start_gate(p)
	if _shutter_slamming and _shutter_node != null:
		_shutter_t = minf(1.0, _shutter_t + delta / 0.16)
		var ease_t := _shutter_t * _shutter_t * _shutter_t
		_shutter_node.position.y = lerpf(shutter_open_y, shutter_closed_y, ease_t)
		if _shutter_t >= 1.0:
			_shutter_slamming = false
			_shutter_node.position.y = shutter_closed_y


func is_point_in_start_room(world_pos: Vector3) -> bool:
	if not is_start_gate or _start_triggered:
		return false
	var lp := to_local(world_pos)
	return lp.z > -0.85 and lp.z < 20.0 and absf(lp.x) < 9.0 and lp.y > -3.0 and lp.y < 9.0


func _trigger_start_gate(player: PlayerController) -> void:
	if _start_triggered or player == null:
		return
	_start_triggered = true
	_retrigger_cd = 0.65
	if _shutter_node == null:
		_shutter_node = get_node_or_null("BlastShutter") as Node3D
	if _shutter_node != null:
		_shutter_slamming = true
		_shutter_t = 0.0
	KineticAudio.play_gate_slam(global_position)
	var spawn_basis := Basis(Vector3.UP, deg_to_rad(respawn_yaw_deg))
	var spawn_xform := Transform3D(spawn_basis, global_position + spawn_basis * respawn_offset)
	player.notify_checkpoint(checkpoint_index, total_checkpoints, spawn_xform, true, false, course_id, course_title)


func _on_body_entered(body: Node3D) -> void:
	if _retrigger_cd > 0.0:
		return
	if not (body is PlayerController):
		return
	var player := body as PlayerController
	if is_start_gate:
		if _start_triggered:
			return
		var local_p := to_local(player.global_position)
		if local_p.z <= -0.85:
			_trigger_start_gate(player)
		else:
			_pending_start_player = player
		return
	_retrigger_cd = 0.65
	var spawn_basis := Basis(Vector3.UP, deg_to_rad(respawn_yaw_deg))
	var spawn_xform := Transform3D(spawn_basis, global_position + spawn_basis * respawn_offset)
	player.notify_checkpoint(checkpoint_index, total_checkpoints, spawn_xform, false, is_finish_gate, course_id, course_title)


func _on_body_exited(body: Node3D) -> void:
	if not is_start_gate or _start_triggered or body != _pending_start_player:
		return
	var player := body as PlayerController
	if player != null:
		var local_p := to_local(player.global_position)
		if local_p.z <= -0.65:
			_pending_start_player = null
			_trigger_start_gate(player)
			return
	_pending_start_player = null
