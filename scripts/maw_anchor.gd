class_name MawAnchor
extends Node3D


var awake: bool = true:
	set(v):
		awake = v
		if awake:
			add_to_group(&"grapple_anchors")
		else:
			remove_from_group(&"grapple_anchors")

var assist_cone_deg: float = 26.0
var assist_max_range: float = 125.0


func _ready() -> void:
	add_to_group(&"grapple_anchors")


func get_anchor_point() -> Vector3:
	return global_position


func set_targeted(_on: bool) -> void:
	pass
