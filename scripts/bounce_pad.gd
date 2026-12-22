@tool
class_name BouncePad
extends Area3D


@export var launch_direction: Vector3 = Vector3(0.0, 0.82, -0.57):
	set(v):
		launch_direction = v.normalized() if v.length_squared() > 0.0001 else Vector3.UP
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var base_impulse: float = 20.0:
	set(v):
		base_impulse = maxf(2.0, v)
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var preserve_momentum_ratio: float = 0.72:
	set(v):
		preserve_momentum_ratio = clampf(v, 0.0, 1.5)
		if Engine.is_editor_hint() and is_inside_tree():
			update_gizmos()
@export var cooldown_time: float = 0.25

var _cooldown: float = 0.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _cooldown > 0.0:
		_cooldown = max(0.0, _cooldown - delta)


func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	if body is PlayerController:
		_cooldown = cooldown_time
		body.apply_bounce_pad(launch_direction, base_impulse, preserve_momentum_ratio, global_position)
