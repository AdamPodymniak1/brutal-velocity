class_name BouncePad
extends Area3D


@export var launch_direction: Vector3 = Vector3(0.0, 0.82, -0.57)
@export var base_impulse: float = 20.0
@export var preserve_momentum_ratio: float = 0.72
@export var cooldown_time: float = 0.25

var _cooldown: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = max(0.0, _cooldown - delta)


func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	if body is PlayerController:
		_cooldown = cooldown_time
		body.apply_bounce_pad(launch_direction, base_impulse, preserve_momentum_ratio, global_position)
