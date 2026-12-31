class_name LevelEightDirector
extends LevelSevenDirector


const EIGHTH_ID := "level8"
const SLOPE_RUN := 74.0


func get_level_id() -> String:
	return EIGHTH_ID


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "DEEP BUNKER"
	_intro_sub.text = "2130 KM FROM THE MINISTRY"
	_finish_sub.text = "DEEP BUNKER  //  2130 KM FROM THE MINISTRY"


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	_lamp.light()
	if _speedrun:
		for n in get_tree().get_nodes_in_group(&"bunker_scares"):
			n.queue_free()


func _has_opening() -> bool:
	return _arrival != null


func _start_opening() -> void:
	_player.rotation.y = 0.0
	_player._pitch = LIFT_PITCH
	_arrival.bring(_player, SLOPE_RUN, RIDE_SEC)


func _is_opening_over() -> bool:
	return _arrival.is_down()


func _update_intro(real_dt: float) -> void:
	super._update_intro(real_dt)
	if _intro_active:
		_player._pitch = lerpf(LIFT_PITCH, 0.0, smoothstep(RIDE_SEC - 1.6, RIDE_SEC, _intro_t))


func cancel_intro_for_teleport() -> void:
	super.cancel_intro_for_teleport()
	if _arrival != null:
		_arrival.drop_in()
