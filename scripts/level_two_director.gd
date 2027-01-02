class_name LevelTwoDirector
extends TutorialDirector


const LEVEL_ID := "level2"
const PERK_PROMPTS: Dictionary = {
	1: {
		"title": "GLIDE",
		"body": "HOLD [{PERK}] IN THE AIR AND LOOK DOWN TO SPEED UP.",
		"key": "activate_perk",
	},
	3: {
		"title": "JUMP MINE",
		"body": "THROW A MINE WITH [{PERK}] AND RUN INTO IT.",
		"key": "activate_perk",
	},
	4: {
		"title": "WRECKING BALL",
		"body": "PRESS [{PERK}] AND RAM WALLS AND ROBOTS.",
		"key": "activate_perk",
	},
	5: {
		"title": "BLINK ORB",
		"body": "HOLD [{PERK}] TO SEND THE ORB, LET GO TO JUMP TO IT.",
		"key": "activate_perk",
	},
	6: {
		"title": "REWIND",
		"body": "HOLD [{PERK}] TO GO BACK IN TIME.",
		"key": "activate_perk",
	},
	7: {
		"title": "ENCORE",
		"body": "PRESS [{PERK}], THEN AGAIN WHEN THE RING CLOSES.",
		"key": "activate_perk",
	},
}
const CREAK_PATHS: Array[String] = [
	"res://assets/audio/world/cable_creak_01.ogg",
	"res://assets/audio/world/cable_creak_02.ogg",
	"res://assets/audio/world/struct_screech_02.ogg",
	"res://assets/audio/world/struct_screech_04.ogg",
]
const SFX_WIND := "res://assets/audio/world/wind_rush_loop.ogg"
const COL_NIGHT := Color(0.015, 0.014, 0.016)
const COL_ABYSS := Color(0.17, 0.20, 0.22)
const FOG_TINT := Color(0.86, 0.90, 0.91)
const FOG_SPAN := Vector2(0.30, 0.74)
const LIFT_HUSH := 2.0
const LIFT_FADE := 4.4
const LIFT_DARK := 5.8
const FALL_SEC := 2.7
const RISE_SEC := 1.05

@export var fall_start: Vector3 = Vector3(0.0, 190.0, -10.0)
@export var landing_point: Vector3 = Vector3(0.0, 0.0, -10.0)
@export var roof_y: float = 14.0
@export var fall_limit_y: float = -480.0
@export var speedrun_room_origin: Vector3 = Vector3(0.0, 0.0, 60.0)
@export var speedrun_spawn: Vector3 = Vector3(0.0, 0.0, -46.0)


var _wind_player: AudioStreamPlayer
var _creak_3d: AudioStreamPlayer3D
var _creaks: Array[AudioStream] = []
var _creak_cd: float = 9.0
var _roof_broken: bool = false
var _landed: bool = false
var _lift: LiftCar = null
var _rest_start_yaw: float = 0.0
var _rest_start_pitch: float = 0.0


func get_level_id() -> String:
	return LEVEL_ID


func _get_perk_prompts() -> Dictionary:
	return PERK_PROMPTS


func _get_speedrun_room_origin() -> Vector3:
	return speedrun_room_origin


func _get_speedrun_spawn() -> Vector3:
	return speedrun_spawn


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "SANATORIUM"
	_intro_sub.text = "2136 KM FROM THE MINISTRY"
	_intro_title.add_theme_color_override(&"font_color", Color(0.07, 0.07, 0.08))
	_finish_sub.text = "SANATORIUM  //  2136 KM FROM THE MINISTRY"


func _setup_eerie_audio() -> void:
	_bahm_player = AudioStreamPlayer.new()
	_bahm_player.bus = &"Master"
	add_child(_bahm_player)

	_drone_player = AudioStreamPlayer.new()
	_drone_player.bus = &"Ambience"
	_drone_player.volume_db = -40.0
	_drone_player.pitch_scale = 0.72
	_drone_player.stream = _load_audio(SFX_DRONE, true)
	add_child(_drone_player)
	if _drone_player.stream != null:
		_drone_player.play()

	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = &"Out_Air"
	_wind_player.volume_db = -40.0
	_wind_player.stream = _load_audio(SFX_WIND, true)
	add_child(_wind_player)
	if _wind_player.stream != null:
		_wind_player.play()

	_numbers_3d = AudioStreamPlayer3D.new()
	_numbers_3d.name = "OldTelevision3D"
	_numbers_3d.bus = &"Ambience"
	_numbers_3d.unit_size = 7.0
	_numbers_3d.max_distance = 46.0
	_numbers_3d.volume_db = -11.0
	_numbers_3d.pitch_scale = 0.84
	_numbers_3d.stream = _load_audio(SFX_NUMBERS, true)
	add_child(_numbers_3d)

	_creak_3d = AudioStreamPlayer3D.new()
	_creak_3d.name = "DistantCreak3D"
	_creak_3d.bus = &"Out_Air"
	_creak_3d.unit_size = 34.0
	_creak_3d.max_distance = 260.0
	_creak_3d.volume_db = -12.0
	add_child(_creak_3d)
	for path in CREAK_PATHS:
		var stream := _load_audio(path)
		if stream != null:
			_creaks.append(stream)


func _exit_tree() -> void:
	super._exit_tree()
	if _wind_player != null:
		_wind_player.stop()
		_wind_player.stream = null
	if _creak_3d != null:
		_creak_3d.stop()
		_creak_3d.stream = null


func _setup_tutorial_enhancements() -> void:
	if _player != null:
		_player.fall_limit_y = fall_limit_y
	if _player != null and _player.camera != null:
		_player.camera.far = 2600.0
	_setup_haze()
	_thicken_fog()
	_place_television_voice(landing_point)


func _thicken_fog() -> void:
	if _haze_mat == null:
		return
	_haze_base = _haze_base * FOG_TINT
	_haze_top = _haze_top * FOG_TINT
	_haze_base_range = _haze_base_range * FOG_SPAN
	_haze_now = _haze_base
	_haze_range = _haze_base_range
	_haze_mat.set_shader_parameter(&"abyss", 1.0)
	_haze_mat.set_shader_parameter(&"abyss_color", COL_ABYSS)
	_haze_mat.set_shader_parameter(&"beacon", 1.0)
	_haze_mat.set_shader_parameter(&"drift", 1.0)


func _place_television_voice(near: Vector3) -> void:
	var best: Node3D = null
	for n in get_tree().get_nodes_in_group(&"old_television"):
		var tv := n as Node3D
		if tv != null and (best == null or tv.global_position.distance_to(near) < best.global_position.distance_to(near)):
			best = tv
	if best == null or _numbers_3d.stream == null:
		return
	_numbers_3d.global_position = best.global_position + Vector3(0.0, 0.9, 0.0)
	_numbers_3d.play()


func _begin_sequence() -> void:
	if _player == null:
		return
	if _player.quick_test_active or skip_intro_for_quick_test or GameSettings.is_story_speedrun(get_level_id()):
		super._begin_sequence()
		return

	if not get_tree().get_nodes_in_group(&"spring_boots").is_empty():
		_player.double_jump_unlocked = false
	_intro_active = true
	_intro_t = 0.0
	_curtain.visible = true
	_curtain.color = Color(COL_NIGHT, 1.0)
	_intro_holder.visible = true
	_intro_title.modulate.a = 0.0
	_intro_rule.modulate.a = 0.0
	_intro_sub.modulate.a = 0.0
	if _hud_layer != null:
		_hud_layer.visible = false

	_player.single_map_mode = true
	_player.run_untimed = true
	_assign_record_id(GameSettings.get_story_record_id(get_level_id()))
	_player.current_checkpoint = 0
	_player.course_active = false
	_player.course_timer = 0.0
	_player.current_zone = "SANATORIUM"
	_player.active_respawn = Transform3D(Basis.IDENTITY, landing_point + Vector3(0.0, 0.05, 0.0))
	_player.intro_locked = true
	_player.cutscene_hold_player = true
	_player.global_transform = Transform3D(Basis.IDENTITY, fall_start)
	_player.velocity = Vector3.ZERO
	_player._pitch = deg_to_rad(-26.0)


func _begin_speedrun() -> void:
	for n in get_tree().get_nodes_in_group(&"story_opening"):
		n.queue_free()
	_numbers_3d.stop()
	super._begin_speedrun()


func cancel_intro_for_teleport() -> void:
	for n in get_tree().get_nodes_in_group(&"spring_boots"):
		(n as SpringBoots).skip()
	_player.refresh_upgrades()
	if not _intro_active:
		return
	super.cancel_intro_for_teleport()
	if not _roof_broken:
		_break_roof(false)
	_player.cutscene_hold_player = false
	_player.course_active = true


func _break_roof(loud: bool) -> void:
	_roof_broken = true
	for n in get_tree().get_nodes_in_group(&"roof_plug"):
		var tile := n as CollapsingDeck
		if tile == null:
			continue
		tile.remove_from_group(&"resettable_set_pieces")
		tile.collapse()
	if not loud:
		return
	_intro_title.add_theme_color_override(&"font_color", COL_BONE)
	_player._shake_trauma = 1.0
	_play_ending_sfx("res://assets/audio/world/gate_slam_shut.ogg", 1.0, 0.70, &"Master")
	_play_ending_sfx("res://assets/audio/foley/rubble_scatter_01.ogg", 1.5, 0.74, &"Master")
	_play_ending_sfx("res://assets/audio/foley/slam_concrete_02.ogg", 1.0, 0.68, &"Master")


func _update_intro(real_dt: float) -> void:
	_intro_t += real_dt
	var t := _intro_t
	_curtain.color.a = 1.0 - smoothstep(0.15, 1.0, t)
	_intro_title.modulate.a = smoothstep(0.45, 0.95, t)
	_intro_rule.modulate.a = _intro_title.modulate.a * 0.88
	_intro_sub.modulate.a = smoothstep(1.25, 1.75, t)
	if _intro_phase == 0 and t >= 0.45:
		_intro_phase = 1
		_play_bahm(SFX_BAHM_1, -12.0)

	var pace := (fall_start.y - roof_y) / (FALL_SEC * FALL_SEC)
	if t < FALL_SEC:
		_player.global_position = fall_start - Vector3(0.0, pace * t * t, 0.0)
		_player._pitch = deg_to_rad(lerpf(-26.0, -58.0, smoothstep(0.3, FALL_SEC, t)))
		return
	if not _roof_broken:
		_break_roof(true)
	var drop_sec := (roof_y - landing_point.y) / (2.0 * pace * FALL_SEC)
	if t < FALL_SEC + drop_sec:
		var k := (t - FALL_SEC) / drop_sec
		_player.global_position = Vector3(landing_point.x, lerpf(roof_y, landing_point.y, k), landing_point.z)
		return
	if not _landed:
		_landed = true
		_player.global_position = landing_point + Vector3(0.0, 0.03, 0.0)
		_player.rotation.y = 0.0
		_player._cam_land_vel = -8.5
		_player._shake_trauma = maxf(_player._shake_trauma, 0.7)
		_player._spawn_dust_burst(landing_point + Vector3(0.0, 0.1, 0.0), Vector3.UP, 14, 1.6)
		_play_ending_sfx("res://assets/audio/foley/land_heavy_01.ogg", 2.0, 0.82, &"Master")
	var rest := t - FALL_SEC - drop_sec
	_player._pitch = deg_to_rad(lerpf(-58.0, -2.0, smoothstep(0.12, RISE_SEC, rest)))
	if rest < RISE_SEC:
		return
	_intro_active = false
	_curtain.visible = false
	var fade := create_tween().set_parallel()
	for part: Control in [_intro_title, _intro_rule, _intro_sub]:
		fade.tween_property(part, "modulate:a", 0.0, 0.8).set_delay(0.5)
	fade.chain().tween_callback(_intro_holder.hide)
	_player.cutscene_hold_player = false
	_player.intro_locked = false
	_player.course_active = true
	_player.course_timer = 0.0
	_player.course_peak_speed = 0.0
	if _hud_layer != null:
		_hud_layer.visible = true


func _on_perk_collected(perk_type: int, _perk_name: String, _perk_sub: String, _perk_color: Color, slot_index: int) -> void:
	if _player == null or _intro_active or _finish_active:
		return
	if _player.taking_arena_gun or _is_in_sealed_arena():
		_teach_gun(slot_index)
		return
	if _perk_prompts_shown.has(perk_type) or not PERK_PROMPTS.has(perk_type) or _player.is_rocket_ride_slot(_player.perks[clampi(slot_index, 0, _player.perks.size() - 1)]):
		return
	_perk_prompts_shown[perk_type] = true
	var d: Dictionary = PERK_PROMPTS[perk_type]
	show_slowmo_prompt("l2_perk_%d" % perk_type, String(d["title"]), String(d["body"]), String(d["key"]))


func _ration_final_wave() -> void:
	pass


func _check_reload_prompt() -> void:
	pass


func _check_empty_prompt() -> void:
	pass


func _update_red_sprite_lightning(_real_dt: float) -> void:
	pass


func _find_haze(at: Vector3) -> int:
	for i in haze_z.size():
		if at.z >= haze_z[i]:
			return i
	return -1


func _update_haze(real_dt: float) -> void:
	if _haze_mat == null or _player == null or not is_instance_valid(_player):
		return
	var found := _find_haze(_player.global_position)
	var tint := haze_colors[found] if found >= 0 else Color.WHITE
	var span := haze_ranges[found] if found >= 0 else Vector2.ONE
	var k := clampf(real_dt * 0.9, 0.0, 1.0)
	_haze_now = _haze_now.lerp(_haze_base * tint, k)
	_haze_range = _haze_range.lerp(_haze_base_range * span, k)
	var dim := Color(_haze_now.r / _haze_base.r, _haze_now.g / _haze_base.g, _haze_now.b / _haze_base.b)
	_haze_mat.set_shader_parameter(&"fog_color", _haze_now)
	_haze_mat.set_shader_parameter(&"sky_top_color", _haze_top * dim)
	_haze_mat.set_shader_parameter(&"abyss_color", COL_ABYSS * dim)
	_haze_mat.set_shader_parameter(&"fog_start", _haze_range.x)
	_haze_mat.set_shader_parameter(&"fog_end", _haze_range.y)


func _update_eerie_soundscape(real_dt: float) -> void:
	if _player == null or not is_instance_valid(_player) or _drone_player == null:
		return
	var quiet := clampf(1.0 - _finish_t / 6.0, 0.0, 1.0) if _finish_active else 1.0
	var falling := _intro_active and not _landed
	var drone_goal := -19.0 + sin(_elapsed * 0.11) * 2.6 - (1.0 - quiet) * 18.0
	_drone_player.volume_db = lerpf(_drone_player.volume_db, drone_goal, clampf(real_dt * 0.8, 0.0, 1.0))
	var wind_goal := -7.0 if falling else (-25.0 + sin(_elapsed * 0.23) * 3.0 - (1.0 - quiet) * 14.0)
	_wind_player.volume_db = lerpf(_wind_player.volume_db, wind_goal, clampf(real_dt * (2.2 if falling else 5.0), 0.0, 1.0))
	_wind_player.pitch_scale = 0.86 if falling else 0.62

	if _intro_active or _finish_active or _creaks.is_empty():
		return
	_creak_cd -= real_dt
	if _creak_cd > 0.0:
		return
	_creak_cd = randf_range(15.0, 31.0)
	var angle := randf() * TAU
	_creak_3d.global_position = _player.global_position + Vector3(cos(angle) * 62.0, randf_range(8.0, 34.0), sin(angle) * 62.0)
	_creak_3d.stream = _creaks[randi() % _creaks.size()]
	_creak_3d.pitch_scale = randf_range(0.42, 0.62)
	_creak_3d.play()


func trigger_finish_sequence(run_time: float, peak_spd: float) -> void:
	if _finish_active or not _speedrun:
		return
	_open_finish(run_time, peak_spd)
	_finish_speedrun()


func _open_finish(run_time: float, peak_spd: float) -> void:
	cancel_active_prompt()
	_record_result(run_time)
	_finish_active = true
	_finish_t = 0.0
	_finish_shown = false
	_finish_time_sec = run_time
	_finish_peak_spd = peak_spd


func can_start_lift() -> bool:
	return not _finish_active and not _speedrun


func start_lift(lift: LiftCar) -> bool:
	if not can_start_lift():
		return false
	_lift = lift
	_open_finish(_player.course_timer, _player.course_peak_speed)
	_player.tutorial_completed_lock = true
	_player.cutscene_hold_player = true
	_player.course_active = false
	_player.velocity = Vector3.ZERO
	_player._detach_rail()
	_player._release_grapple()
	_rest_start_yaw = _player.rotation.y
	_rest_start_pitch = _player._pitch
	if _hud_layer != null:
		_hud_layer.visible = false
	_curtain.visible = true
	_curtain.color = Color(COL_NIGHT, 0.0)
	_finish_root.visible = false
	return true


func _get_ride_span() -> Vector3:
	return Vector3(LIFT_HUSH, LIFT_FADE, LIFT_DARK)


func _update_finish(real_dt: float) -> void:
	if _speedrun:
		super._update_finish(real_dt)
		return
	_finish_t += real_dt
	var turn := smoothstep(1.4, 4.4, _finish_t)
	_player.rotation.y = lerp_angle(_rest_start_yaw, PI, turn)
	_player._pitch = lerpf(_rest_start_pitch, 0.02, turn)

	var span := _get_ride_span()
	_curtain.color = Color(COL_NIGHT, smoothstep(span.y, span.z, _finish_t))
	_numbers_3d.volume_db = lerpf(-11.0, -46.0, smoothstep(span.x, span.z, _finish_t))
	_lift.fade_hum(1.0 - smoothstep(span.y, span.z, _finish_t))
	_fade_scene_audio(smoothstep(span.x, span.z, _finish_t))
	if _finish_t >= span.z and not _finish_shown:
		_finish_shown = true
		_finish_stats.text = _get_finish_stats_text()
		_finish_root.visible = true
		_finish_root.modulate.a = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _finish_shown:
		_finish_root.modulate.a = clampf((_finish_t - span.z) / 0.9, 0.0, 1.0)
