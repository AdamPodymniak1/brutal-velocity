class_name TutorialDirector
extends Node


const SFX_BAHM_1 := "res://assets/audio/tutorial/tutorial_bahm_1.ogg"
const SFX_BAHM_2 := "res://assets/audio/tutorial/tutorial_bahm_2.ogg"
const SFX_ALARM_LOOP := "res://assets/audio/tutorial/tutorial_alarm_loop.ogg"
const SFX_NUMBERS := "res://assets/audio/tutorial/tutorial_numbers_eerie.ogg"
const SFX_PULSE := "res://assets/audio/tutorial/tutorial_weird_pulse.ogg"
const SFX_DRONE := "res://assets/audio/tutorial/tutorial_eerie_drone.ogg"

const COL_BONE := Color(0.92, 0.91, 0.87, 1.0)
const COL_CRIMSON := Color(0.86, 0.24, 0.20, 1.0)
const COL_AMBER := Color(0.88, 0.66, 0.30, 1.0)
const COL_MUTED := Color(0.68, 0.66, 0.64, 0.92)

@export var player_path: NodePath
@export var intro_rail_path: NodePath
@export var hud_layer_path: NodePath
@export var intro_glide_speed: float = 19.0
@export var total_course_length_z: float = 1120.0
@export var skip_intro_for_quick_test: bool = false

var _player: PlayerController
var _intro_rail: GrindRail
var _hud_layer: CanvasLayer

var _overlay_layer: CanvasLayer
var _curtain: ColorRect
var _intro_holder: Control
var _intro_title: Label
var _intro_rule: ColorRect
var _intro_sub: Label

var _prompt_root: Control
var _prompt_panel: PanelContainer
var _prompt_title: Label
var _prompt_key_badge: Label
var _prompt_body: Label
var _prompt_bar_fill: ColorRect
var _prompt_time_lbl: Label
var _prompt_hint_lbl: Label

var _finish_root: Control
var _finish_title: Label
var _finish_sub: Label
var _finish_stats: Label

var _intro_phase: int = 0
var _intro_t: float = 0.0
var _intro_active: bool = false
var _finish_active: bool = false
var _finish_t: float = 0.0
var _finish_shown: bool = false
var _finish_time_sec: float = 0.0
var _finish_peak_spd: float = 0.0

var _prompt_active: bool = false
var _prompt_toast_only: bool = false
var _prompt_start_ms: int = 0
var _prompt_dur_ms: int = 11000
var _prompt_slowmo_scale: float = 0.12
var _prompt_dismiss_action: String = ""
var _prompt_fade_t: float = 0.0
var _prompt_restoring: bool = false

var _bahm_player: AudioStreamPlayer
var _drone_player: AudioStreamPlayer
var _alarm_bed: AudioStreamPlayer
var _alarm_3d: AudioStreamPlayer3D
var _numbers_3d: AudioStreamPlayer3D
var _pulse_3d: AudioStreamPlayer3D
var _elapsed: float = 0.0
var _numbers_cd: float = 7.5
var _pulse_cd: float = 4.5
var _dread_level: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"tutorial_director")

	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController

	if intro_rail_path != NodePath():
		_intro_rail = get_node_or_null(intro_rail_path) as GrindRail
	if _intro_rail == null:
		_intro_rail = get_tree().root.find_child("IntroRail", true, false) as GrindRail

	if hud_layer_path != NodePath():
		_hud_layer = get_node_or_null(hud_layer_path) as CanvasLayer
	if _hud_layer == null:
		_hud_layer = get_tree().root.find_child("HUDLayer", true, false) as CanvasLayer

	_build_overlay_ui()
	_setup_eerie_audio()
	call_deferred("_begin_sequence")


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if _player != null and is_instance_valid(_player):
		_player.tutorial_slowmo_active = false
		_player.intro_locked = false
		_player.intro_rail_audio_mix = 1.0
		_player.tutorial_completed_lock = false
	for p in [_bahm_player, _drone_player, _alarm_bed]:
		if p != null and is_instance_valid(p):
			p.stop()
			p.stream = null
	for p3 in [_alarm_3d, _numbers_3d, _pulse_3d]:
		if p3 != null and is_instance_valid(p3):
			p3.stop()
			p3.stream = null


func _load_audio(path: String, looping: bool = false) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st := ResourceLoader.load(path) as AudioStream
	if st != null and looping and st is AudioStreamOggVorbis:
		var dup := st.duplicate() as AudioStreamOggVorbis
		dup.loop = true
		return dup
	return st


func _setup_eerie_audio() -> void:
	_bahm_player = AudioStreamPlayer.new()
	_bahm_player.bus = &"Master"
	_bahm_player.volume_db = -1.5
	add_child(_bahm_player)

	_drone_player = AudioStreamPlayer.new()
	_drone_player.bus = &"Ambience"
	_drone_player.volume_db = -13.0
	_drone_player.stream = _load_audio(SFX_DRONE, true)
	add_child(_drone_player)
	if _drone_player.stream != null:
		_drone_player.play()

	_alarm_bed = AudioStreamPlayer.new()
	_alarm_bed.bus = &"Ambience"
	_alarm_bed.volume_db = -26.0
	_alarm_bed.pitch_scale = 0.85
	_alarm_bed.stream = _load_audio(SFX_ALARM_LOOP, true)
	add_child(_alarm_bed)
	if _alarm_bed.stream != null:
		_alarm_bed.play()

	_alarm_3d = AudioStreamPlayer3D.new()
	_alarm_3d.name = "PursuingAlarm3D"
	_alarm_3d.bus = &"SFX_World"
	_alarm_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_alarm_3d.unit_size = 54.0
	_alarm_3d.max_distance = 320.0
	_alarm_3d.max_db = 6.0
	_alarm_3d.volume_db = -12.0
	_alarm_3d.pitch_scale = 0.86
	_alarm_3d.stream = _load_audio(SFX_ALARM_LOOP, true)
	add_child(_alarm_3d)
	if _alarm_3d.stream != null:
		_alarm_3d.play()

	_numbers_3d = AudioStreamPlayer3D.new()
	_numbers_3d.name = "GhostNumbersStation3D"
	_numbers_3d.bus = &"Ambience"
	_numbers_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_numbers_3d.unit_size = 44.0
	_numbers_3d.max_distance = 240.0
	_numbers_3d.volume_db = -7.0
	_numbers_3d.stream = _load_audio(SFX_NUMBERS, false)
	add_child(_numbers_3d)

	_pulse_3d = AudioStreamPlayer3D.new()
	_pulse_3d.name = "StructureKlaxonPulse3D"
	_pulse_3d.bus = &"SFX_World"
	_pulse_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_pulse_3d.unit_size = 58.0
	_pulse_3d.max_distance = 320.0
	_pulse_3d.max_db = 5.0
	_pulse_3d.volume_db = -7.0
	_pulse_3d.stream = _load_audio(SFX_PULSE, false)
	add_child(_pulse_3d)


func _build_overlay_ui() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 25
	_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay_layer)

	_curtain = ColorRect.new()
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.015, 0.012, 0.014, 1.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_curtain)

	_intro_holder = Control.new()
	_intro_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_intro_holder)

	var intro_center := CenterContainer.new()
	intro_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_holder.add_child(intro_center)

	var intro_vb := VBoxContainer.new()
	intro_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_vb.add_theme_constant_override(&"separation", 16)
	intro_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_center.add_child(intro_vb)

	_intro_title = Label.new()
	_intro_title.text = "RESIDENTIAL AREA"
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_intro_title.add_theme_font_size_override(&"font_size", 74)
	_intro_title.add_theme_color_override(&"font_color", COL_BONE)
	_intro_title.modulate.a = 0.0
	intro_vb.add_child(_intro_title)

	_intro_rule = ColorRect.new()
	_intro_rule.custom_minimum_size = Vector2(680.0, 4.0)
	_intro_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_intro_rule.color = COL_CRIMSON
	_intro_rule.modulate.a = 0.0
	intro_vb.add_child(_intro_rule)

	_intro_sub = Label.new()
	_intro_sub.text = "2137 KM FROM THE CORE"
	_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_sub.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_intro_sub.add_theme_font_size_override(&"font_size", 34)
	_intro_sub.add_theme_color_override(&"font_color", COL_CRIMSON)
	_intro_sub.modulate.a = 0.0
	intro_vb.add_child(_intro_sub)

	_build_prompt_ui()
	_build_finish_ui()


func _build_prompt_ui() -> void:
	_prompt_root = Control.new()
	_prompt_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_prompt_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_root.visible = false
	_overlay_layer.add_child(_prompt_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -238.0
	margin.offset_bottom = -38.0
	margin.add_theme_constant_override(&"margin_left", 40)
	margin.add_theme_constant_override(&"margin_right", 40)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_root.add_child(margin)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.custom_minimum_size = Vector2(580.0, 0.0)
	_prompt_panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.05, 0.048, 0.055, 0.94), COL_CRIMSON, 18))
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_prompt_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 9)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override(&"separation", 12)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)

	_prompt_title = Label.new()
	_prompt_title.text = "TUTORIAL"
	_prompt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_prompt_title.add_theme_font_size_override(&"font_size", 18)
	_prompt_title.add_theme_color_override(&"font_color", COL_AMBER)
	hdr.add_child(_prompt_title)

	_prompt_key_badge = Label.new()
	_prompt_key_badge.text = "[SPACE]"
	_prompt_key_badge.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_prompt_key_badge.add_theme_font_size_override(&"font_size", 15)
	_prompt_key_badge.add_theme_color_override(&"font_color", COL_BONE)
	hdr.add_child(_prompt_key_badge)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.78)
	vb.add_child(rule)

	_prompt_body = Label.new()
	_prompt_body.text = ""
	_prompt_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_body.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_prompt_body.add_theme_font_size_override(&"font_size", 16)
	_prompt_body.add_theme_color_override(&"font_color", COL_BONE)
	vb.add_child(_prompt_body)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0.0, 6.0)
	bar_bg.color = Color(0.18, 0.14, 0.15, 0.92)
	vb.add_child(bar_bg)

	_prompt_bar_fill = ColorRect.new()
	_prompt_bar_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_prompt_bar_fill.anchor_right = 1.0
	_prompt_bar_fill.color = COL_AMBER
	bar_bg.add_child(_prompt_bar_fill)

	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(foot)

	_prompt_time_lbl = Label.new()
	_prompt_time_lbl.text = "SLOW-MO 5.0S"
	_prompt_time_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_time_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_prompt_time_lbl.add_theme_font_size_override(&"font_size", 10)
	_prompt_time_lbl.add_theme_color_override(&"font_color", COL_CRIMSON)
	foot.add_child(_prompt_time_lbl)

	_prompt_hint_lbl = Label.new()
	_prompt_hint_lbl.text = "PERFORM ACTION TO RESUME"
	_prompt_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prompt_hint_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_prompt_hint_lbl.add_theme_font_size_override(&"font_size", 10)
	_prompt_hint_lbl.add_theme_color_override(&"font_color", COL_MUTED)
	foot.add_child(_prompt_hint_lbl)


func _build_finish_ui() -> void:
	_finish_root = Control.new()
	_finish_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_finish_root.visible = false
	_overlay_layer.add_child(_finish_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finish_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override(&"separation", 18)
	center.add_child(vb)

	_finish_title = Label.new()
	_finish_title.text = "LEVEL COMPLETED"
	_finish_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_finish_title.add_theme_font_size_override(&"font_size", 46)
	_finish_title.add_theme_color_override(&"font_color", COL_BONE)
	vb.add_child(_finish_title)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(480.0, 3.0)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.color = COL_AMBER
	vb.add_child(rule)

	_finish_sub = Label.new()
	_finish_sub.text = "RESIDENTIAL AREA  //  2137 KM FROM THE CORE"
	_finish_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_sub.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_finish_sub.add_theme_font_size_override(&"font_size", 14)
	_finish_sub.add_theme_color_override(&"font_color", COL_CRIMSON)
	vb.add_child(_finish_sub)

	_finish_stats = Label.new()
	_finish_stats.text = ""
	_finish_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finish_stats.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_finish_stats.add_theme_font_size_override(&"font_size", 16)
	_finish_stats.add_theme_color_override(&"font_color", COL_AMBER)
	vb.add_child(_finish_stats)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0.0, 14.0)
	vb.add_child(sp)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override(&"separation", 16)
	vb.add_child(btn_row)

	var btn_replay := Button.new()
	btn_replay.text = "REPLAY"
	btn_replay.custom_minimum_size = Vector2(180.0, 44.0)
	GameSettings.style_pixel_button(btn_replay, 15, COL_AMBER)
	btn_replay.pressed.connect(func() -> void: GameSettings.restart_current_map())
	btn_row.add_child(btn_replay)

	var btn_menu := Button.new()
	btn_menu.text = "MAIN MENU"
	btn_menu.custom_minimum_size = Vector2(200.0, 44.0)
	GameSettings.style_pixel_button(btn_menu, 15, COL_CRIMSON)
	btn_menu.pressed.connect(func() -> void: GameSettings.return_to_main_menu())
	btn_row.add_child(btn_menu)


func _begin_sequence() -> void:
	if _player == null:
		return
	if _player.quick_test_active or skip_intro_for_quick_test:
		_curtain.color.a = 0.0
		_curtain.visible = false
		_intro_holder.visible = false
		_player.intro_locked = false
		if _hud_layer != null:
			_hud_layer.visible = true
		return

	_intro_active = true
	_intro_phase = 0
	_intro_t = 0.0
	_curtain.visible = true
	_curtain.color.a = 1.0
	_intro_holder.visible = true
	_intro_title.modulate.a = 0.0
	_intro_rule.modulate.a = 0.0
	_intro_sub.modulate.a = 0.0

	_player.intro_locked = true
	_player.intro_rail_audio_mix = 0.0
	_player.single_map_mode = true
	_player.active_course_id = 0
	_player.current_checkpoint = 0
	_player.course_active = false
	_player.course_timer = 0.0
	_player.current_zone = "RESIDENTIAL AREA"
	if _hud_layer != null:
		_hud_layer.visible = false

	if _intro_rail != null:
		_player.start_intro_rail_glide(_intro_rail, 10.5, 2.0)
		var deck_respawn := Transform3D(Basis.IDENTITY, _intro_rail.sample_world_pos(_intro_rail.get_rail_length()) + Vector3(0.0, 1.2, -3.5))
		_player.active_respawn = deck_respawn


func _play_bahm(path: String, vol_db: float) -> void:
	if _bahm_player == null:
		return
	var st := _load_audio(path, false)
	if st != null:
		_bahm_player.stream = st
		_bahm_player.volume_db = vol_db
		_bahm_player.pitch_scale = 1.0
		_bahm_player.play()


func _format_key_badge(action_spec: String) -> String:
	var s := action_spec.strip_edges()
	if s.is_empty():
		return ""
	if s.begins_with("RAW:"):
		return "[%s]" % s.substr(4).strip_edges()
	if s.contains("+"):
		var parts := s.split("+")
		var out_p: PackedStringArray = PackedStringArray()
		for pt in parts:
			var tr := pt.strip_edges()
			if tr.begins_with("RAW:"):
				out_p.append(tr.substr(4).strip_edges())
			else:
				out_p.append(GameSettings.get_action_bind_label(tr))
		return "[%s]" % " + ".join(out_p)
	return "[%s]" % GameSettings.get_action_bind_label(s)


func show_slowmo_prompt(
	_prompt_id: String,
	title: String,
	body: String,
	key_action: String = "",
	dismiss_action: String = "",
	duration_sec: float = 14.0,
	slowmo_scale: float = 0.08,
	_one_shot: bool = true
) -> void:
	if _finish_active or _intro_active or _player == null or _player.is_dead:
		return
	if _player.dash_slowmo_active:
		return

	_prompt_dismiss_action = dismiss_action.strip_edges()
	_prompt_active = true
	_prompt_toast_only = false
	_prompt_restoring = false
	_prompt_fade_t = 0.0
	_prompt_start_ms = Time.get_ticks_msec()
	_prompt_dur_ms = maxi(8000, int(round(duration_sec * 1000.0)))
	_prompt_slowmo_scale = clampf(slowmo_scale, 0.05, 0.22)

	_prompt_title.text = title
	_prompt_body.text = body
	var badge := _format_key_badge(key_action)
	_prompt_key_badge.text = badge
	_prompt_key_badge.visible = not badge.is_empty()
	_prompt_hint_lbl.text = "[CLICK] OR [ENTER] TO CONTINUE"

	_prompt_bar_fill.anchor_right = 1.0
	_prompt_root.visible = true
	_prompt_root.modulate.a = 1.0

	_player.tutorial_slowmo_active = true
	Engine.time_scale = _prompt_slowmo_scale
	GameSettings.play_ui_click(0.76)


func _input(event: InputEvent) -> void:
	if not _prompt_active or get_tree().paused:
		return
	var elapsed_ms := Time.get_ticks_msec() - _prompt_start_ms
	var accept_press := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_press = true
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER):
			accept_press = true
	if accept_press:
		get_viewport().set_input_as_handled()
		if elapsed_ms >= 200:
			_begin_prompt_resume()


func _begin_prompt_resume() -> void:
	if not _prompt_active:
		return
	_prompt_active = false
	_prompt_restoring = true
	_prompt_fade_t = 0.0
	if _player != null and is_instance_valid(_player):
		_player.notify_prompt_dismissed()
	GameSettings.play_ui_click(1.08)


func cancel_active_prompt() -> void:
	_prompt_active = false
	_prompt_toast_only = false
	_prompt_restoring = false
	if _prompt_root != null:
		_prompt_root.visible = false
	if _player != null and is_instance_valid(_player):
		_player.tutorial_slowmo_active = false
	if not _finish_active and (_player == null or not _player.dash_slowmo_active):
		Engine.time_scale = 1.0


func trigger_finish_sequence(run_time: float, peak_spd: float) -> void:
	if _finish_active:
		return
	cancel_active_prompt()
	_finish_active = true
	_finish_t = 0.0
	_finish_shown = false
	_finish_time_sec = run_time
	_finish_peak_spd = peak_spd

	if _player != null and is_instance_valid(_player):
		_player.tutorial_completed_lock = true
		_player.course_active = false
	if _hud_layer != null:
		_hud_layer.visible = false

	_curtain.visible = true
	_curtain.color.a = 0.0
	_finish_root.visible = false
	_finish_root.modulate.a = 0.0


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.05), 0.08)
	_elapsed += real_dt

	_update_eerie_soundscape(real_dt)

	if _intro_active:
		_update_intro(real_dt)
		return

	if _finish_active:
		_update_finish(real_dt)
		return

	if _player != null and is_instance_valid(_player) and not _player.is_dead and _player.global_position.y < -52.0:
		_player.respawn_at_active()
		return

	if _prompt_active or _prompt_restoring:
		_update_prompt(real_dt)


func _update_intro(real_dt: float) -> void:
	_intro_t += real_dt
	if _intro_phase < 3 and _player != null and is_instance_valid(_player):
		_player.intro_rail_audio_mix = 0.0
		_player.set_intro_rail_speed(10.5)
	if _intro_phase == 0 and _intro_t >= 0.45:
		_intro_phase = 1
		_play_bahm(SFX_BAHM_1, -1.5)
	if _intro_phase == 1:
		var a1 := clampf((_intro_t - 0.45) / 0.30, 0.0, 1.0)
		_intro_title.modulate.a = a1
		_intro_rule.modulate.a = a1 * 0.88
		if _intro_t >= 3.15:
			_intro_phase = 2
			_play_bahm(SFX_BAHM_2, -1.0)
	if _intro_phase == 2:
		var a2 := clampf((_intro_t - 3.15) / 0.34, 0.0, 1.0)
		_intro_sub.modulate.a = a2
		if _intro_t >= 6.50:
			_intro_phase = 3
	if _intro_phase == 3:
		var fade_p := clampf((_intro_t - 6.50) / 3.30, 0.0, 1.0)
		var smooth_p := fade_p * fade_p * (3.0 - 2.0 * fade_p)
		_curtain.color.a = 1.0 - smooth_p
		var txt_a := clampf(1.0 - maxf(0.0, fade_p - 0.12) * 1.38, 0.0, 1.0)
		_intro_title.modulate.a = txt_a
		_intro_rule.modulate.a = txt_a * 0.88
		_intro_sub.modulate.a = txt_a
		if _player != null and is_instance_valid(_player):
			_player.intro_rail_audio_mix = smooth_p
			_player.set_intro_rail_speed(lerpf(10.5, intro_glide_speed, smooth_p))
		if fade_p >= 1.0:
			_intro_active = false
			_curtain.visible = false
			_intro_holder.visible = false
			if _player != null and is_instance_valid(_player):
				_player.intro_locked = false
				_player.intro_rail_audio_mix = 1.0
				_player.course_active = true
				_player.course_timer = 0.0
				_player.course_peak_speed = _player.horiz_speed
			if _hud_layer != null:
				_hud_layer.visible = true


func _update_prompt(real_dt: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead:
		cancel_active_prompt()
		return
	if _player.dash_slowmo_active:
		_prompt_active = false
		_prompt_toast_only = false
		_prompt_restoring = false
		_prompt_root.visible = false
		_player.tutorial_slowmo_active = false
		return
	if _prompt_active:
		var elapsed_ms := Time.get_ticks_msec() - _prompt_start_ms
		var rem_ratio := clampf(1.0 - float(elapsed_ms) / float(_prompt_dur_ms), 0.0, 1.0)
		_prompt_bar_fill.anchor_right = rem_ratio
		var rem_s := maxf(0.0, float(_prompt_dur_ms - elapsed_ms) / 1000.0)
		_prompt_time_lbl.text = "SLOW-MO %.1fS" % rem_s

		if elapsed_ms >= _prompt_dur_ms:
			_begin_prompt_resume()
	elif _prompt_restoring:
		_prompt_fade_t += real_dt
		var t := clampf(_prompt_fade_t / 0.18, 0.0, 1.0)
		Engine.time_scale = lerpf(_prompt_slowmo_scale, 1.0, t)
		_prompt_root.modulate.a = 1.0 - t
		if t >= 1.0:
			_prompt_restoring = false
			_prompt_toast_only = false
			_prompt_root.visible = false
			Engine.time_scale = 1.0
			_player.tutorial_slowmo_active = false


func _update_finish(real_dt: float) -> void:
	_finish_t += real_dt
	var fade_p := clampf(_finish_t / 2.60, 0.0, 1.0)
	var smooth_p := fade_p * fade_p * (3.0 - 2.0 * fade_p)
	_curtain.color.a = smooth_p
	if _alarm_3d != null:
		_alarm_3d.volume_db = lerpf(2.5, -44.0, smooth_p)
	if _alarm_bed != null:
		_alarm_bed.volume_db = lerpf(-11.0, -48.0, smooth_p)
	if fade_p >= 1.0 and not _finish_shown:
		_finish_shown = true
		_play_bahm(SFX_BAHM_1, -3.5)
		_finish_stats.text = "TIME %s   |   PEAK %.1f M/S" % [GameSettings.format_time(_finish_time_sec), _finish_peak_spd]
		_finish_root.visible = true
		_finish_root.modulate.a = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _finish_shown:
		var rev := clampf((_finish_t - 2.60) / 0.75, 0.0, 1.0)
		_finish_root.modulate.a = rev


func _update_eerie_soundscape(real_dt: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var p_pos := _player.global_position
	var prog := clampf((-p_pos.z) / maxf(total_course_length_z, 120.0), 0.0, 1.0)
	var time_creep := clampf(_elapsed / 320.0, 0.0, 0.34)
	_dread_level = clampf(prog * 0.78 + time_creep, 0.0, 1.0)

	var alarm_dist := lerpf(108.0, 16.0, _dread_level)
	var intro_amb_scale := 0.35 if _intro_active else 1.0
	if _intro_active and _intro_phase == 3:
		intro_amb_scale = lerpf(0.35, 1.0, clampf((_intro_t - 6.50) / 3.30, 0.0, 1.0))

	if _alarm_3d != null and _alarm_3d.is_inside_tree() and not _finish_active:
		var sway_x := sin(_elapsed * 0.28) * 14.0
		_alarm_3d.global_position = p_pos + Vector3(sway_x, 9.5, alarm_dist)
		var base_vol := lerpf(-10.0, 3.5, _dread_level) - (1.0 - intro_amb_scale) * 14.0
		_alarm_3d.volume_db = base_vol
		_alarm_3d.pitch_scale = lerpf(0.86, 1.07, _dread_level) + sin(_elapsed * 0.68) * 0.022

	if _alarm_bed != null and not _finish_active:
		_alarm_bed.volume_db = lerpf(-23.0, -10.5, _dread_level) - (1.0 - intro_amb_scale) * 16.0
		_alarm_bed.pitch_scale = lerpf(0.83, 1.04, _dread_level) + cos(_elapsed * 0.45) * 0.016

	if _drone_player != null:
		_drone_player.volume_db = lerpf(-12.5, -6.5, _dread_level) - (1.0 - intro_amb_scale) * 7.0

	if _intro_active or _finish_active:
		return

	_numbers_cd -= real_dt
	if _numbers_cd <= 0.0 and _numbers_3d != null and _numbers_3d.is_inside_tree() and _numbers_3d.stream != null:
		_numbers_cd = randf_range(16.0, 26.0)
		var side := -1.0 if randf() < 0.5 else 1.0
		_numbers_3d.global_position = p_pos + Vector3(side * randf_range(28.0, 44.0), randf_range(10.0, 22.0), randf_range(-14.0, 18.0))
		_numbers_3d.pitch_scale = randf_range(0.88, 1.04)
		_numbers_3d.volume_db = lerpf(-7.5, -1.5, _dread_level)
		_numbers_3d.play()

	_pulse_cd -= real_dt
	if _pulse_cd <= 0.0 and _pulse_3d != null and _pulse_3d.is_inside_tree() and _pulse_3d.stream != null:
		_pulse_cd = lerpf(15.5, 8.5, _dread_level) + randf_range(-1.8, 2.2)
		_pulse_3d.global_position = p_pos + Vector3(randf_range(-16.0, 16.0), 13.0, alarm_dist * 0.80)
		_pulse_3d.pitch_scale = lerpf(0.84, 1.02, _dread_level) + randf_range(-0.04, 0.04)
		_pulse_3d.volume_db = lerpf(-7.0, 2.5, _dread_level)
		_pulse_3d.play()
		if _dread_level > 0.18 and not _prompt_active:
			_player._shake_trauma = maxf(_player._shake_trauma, lerpf(0.06, 0.18, _dread_level))
