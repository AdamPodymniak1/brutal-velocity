class_name LevelNineDirector
extends LevelEightDirector


const NINTH_ID := "level9"
const STAND := Vector3(0.0, 0.03, -9.6)
const TURN_BACK := Vector2(0.0, 0.40)
const TURN_DOOR := Vector2(4.7, 6.2)
const CLAP_AT := 7.0
const LAMP_AT := 7.7
const BLACK := Vector2(7.9, 8.4)

var _chase: GraspChase
var _gallery: GraspGallery
var _press: GraspGate
var _stand_from: Vector3 = Vector3.ZERO
var _clapped: bool = false
var _snuffed: bool = false


func get_level_id() -> String:
	return NINTH_ID


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "DEEPEST BUNKER"
	_intro_sub.text = "2129 KM FROM THE MINISTRY"
	_finish_sub.text = "DEEPEST BUNKER  //  2129 KM FROM THE MINISTRY"


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	_gate = null
	_chase = get_tree().get_first_node_in_group(&"grasp_chase") as GraspChase
	_gallery = get_tree().current_scene.find_child("Gallery", true, false) as GraspGallery
	_press = get_tree().current_scene.find_child("Last_Gate", true, false) as GraspGate


func _is_stalked() -> bool:
	return super._is_stalked() and (_chase == null or not _chase.awake) and (_gallery == null or not is_instance_valid(_gallery) or _gallery.is_calm())


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _player == null or not is_instance_valid(_player) or _chase == null:
		return
	if _gallery != null and is_instance_valid(_gallery) and _chase.is_past_start() and not _gallery.is_revealed():
		_gallery.open_now()
	if _press != null and _press.is_closing() and not _finish_active and not _speedrun and not _player.is_dead:
		_close_in()


func _close_in() -> void:
	var record := GameSettings.get_story_record_id(NINTH_ID)
	_player.finished_run_valid = _player.course_active and _player.active_course_id == record and not _player.quick_test_active
	_open_finish(_player.course_timer, _player.course_peak_speed)
	_player.tutorial_completed_lock = true
	_player.cutscene_hold_player = true
	_player.course_active = false
	_player.velocity = Vector3.ZERO
	_player._detach_rail()
	_player._release_grapple()
	_rest_start_yaw = _player.rotation.y
	_rest_start_pitch = _player._pitch
	_stand_from = _player.global_position
	_clapped = false
	_snuffed = false
	if _hud_layer != null:
		_hud_layer.visible = false
	_curtain.visible = true
	_curtain.color = Color(COL_NIGHT, 0.0)
	_finish_root.visible = false


func _update_finish(real_dt: float) -> void:
	if _speedrun:
		super._update_finish(real_dt)
		return
	_finish_t += real_dt
	var t := _finish_t
	var base := _press.global_rotation.y
	var back := smoothstep(TURN_BACK.x, TURN_BACK.y, t)
	var door := smoothstep(TURN_DOOR.x, TURN_DOOR.y, t)
	_player.global_position = _stand_from.lerp(_press.to_global(STAND), smoothstep(0.0, 0.7, t))
	_player.rotation.y = lerp_angle(lerp_angle(_rest_start_yaw, base + PI, back), base, door)
	_player._pitch = lerpf(lerpf(_rest_start_pitch, -0.03 - 0.10 * smoothstep(1.4, 2.6, t), back), 0.02, door)
	if not _clapped and t >= CLAP_AT:
		_clapped = true
		KineticAudio.play_world_3d("grasp_clap", _press.to_global(Vector3(0.0, 2.0, -28.0)), 4.0, 0.86, 0.0, 30.0, 120.0, KineticAudio.BUS_WORLD)
	if not _snuffed and t >= LAMP_AT:
		_snuffed = true
		_lamp.put_out()
	_curtain.color = Color(COL_NIGHT, smoothstep(BLACK.x, BLACK.y, t))
	_numbers_3d.volume_db = lerpf(-11.0, -46.0, smoothstep(BLACK.x - 0.6, BLACK.y, t))
	_fade_scene_audio(smoothstep(BLACK.x, BLACK.y, t))
	if t >= BLACK.y and not _finish_shown:
		_finish_shown = true
		_chase.stop()
		_finish_stats.text = _get_finish_stats_text()
		_finish_root.visible = true
		_finish_root.modulate.a = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _finish_shown:
		_finish_root.modulate.a = clampf((t - BLACK.y) / 0.9, 0.0, 1.0)
