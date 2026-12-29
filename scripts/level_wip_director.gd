class_name LevelWipDirector
extends LevelThreeDirector


@export var level_id: String = "level4"


func get_level_id() -> String:
	return level_id


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	var place := String(GameSettings.get_map_info(level_id)["sector_tag"])
	_intro_title.text = "WIP"
	_intro_sub.text = place
	_finish_sub.text = "WIP  //  " + place


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	_player.flow_run = false
	_player.quiet_hints = false
