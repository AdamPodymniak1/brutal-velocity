@tool
class_name LampGift
extends HookGift


func _get_art() -> String:
	return "res://assets/sprites/items/lamp/"


func _give() -> void:
	var director := get_tree().get_first_node_in_group(&"tutorial_director") as LevelSevenDirector
	if director != null:
		director.light_lamp(true)
