@tool
class_name TutorialPromptZone
extends Area3D


@export var prompt_id: String = "tut_prompt_1"
@export var title: String = "MOVEMENT"
@export_multiline var body: String = ""
@export var key_action: String = ""
@export var dismiss_action: String = ""
@export var trigger_size: Vector3 = Vector3(14.0, 12.0, 6.0):
	set(v):
		trigger_size = v
		if is_inside_tree():
			_rebuild_shape()
@export var slowmo_duration: float = 11.0
@export var slowmo_scale: float = 0.12
@export var one_shot: bool = true

var _triggered: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_rebuild_shape()
	if not Engine.is_editor_hint():
		add_to_group(&"tutorial_prompts")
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


func reset_prompt() -> void:
	_triggered = false


func _on_body_entered(entered_body: Node3D) -> void:
	if one_shot and _triggered:
		return
	var player := entered_body as PlayerController
	if player == null:
		return
	if player.intro_locked or player.tutorial_completed_lock:
		return
	_triggered = true
	var directors := get_tree().get_nodes_in_group(&"tutorial_director")
	for d in directors:
		if d != null and d.has_method(&"show_slowmo_prompt"):
			d.call(&"show_slowmo_prompt", prompt_id, title, self.body, key_action, dismiss_action, slowmo_duration, slowmo_scale, one_shot)
			break
