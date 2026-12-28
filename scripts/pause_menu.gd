class_name PauseMenu
extends CanvasLayer


const PAUSE_SHADER: Shader = preload("res://shaders/pause_blur.gdshader")
const SETTINGS_SCRIPT: Script = preload("res://scripts/settings_panel.gd")
const DEATH_SCREEN_SCRIPT: Script = preload("res://scripts/death_screen.gd")
const LAYER_ON_TOP := 30
const LAYER_IN_GAME := 8
const CASSETTE_SCRIPT: Script = preload("res://scripts/cassette_player.gd")

@export var player_path: NodePath

var _player: PlayerController
var _death_screen: DeathScreen
var _cassette_player: CassettePlayer
var _is_paused: bool = false
var _pause_blend: float = 0.0
var _backdrop: ColorRect
var _backdrop_mat: ShaderMaterial
var _menu_root: Control
var _panel: RationCard
var _settings_panel: SettingsPanel
var _map_label: Label
var _timer_label: Label
var _tween: Tween


func _ready() -> void:
	layer = LAYER_IN_GAME
	add_to_group(&"pause_menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
	_build_ui()
	_backdrop.visible = false
	_menu_root.visible = false
	_settings_panel.visible = false
	_death_screen = DEATH_SCREEN_SCRIPT.new() as DeathScreen
	add_child(_death_screen)
	_death_screen.bind_player(_player)
	_cassette_player = CASSETTE_SCRIPT.new() as CassettePlayer
	add_child(_cassette_player)
	_cassette_player.bind_player(_player)


func _exit_tree() -> void:
	if _is_paused:
		get_tree().paused = false
		KineticAudio.set_pause_muffle(false)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = PAUSE_SHADER
	_backdrop_mat.set_shader_parameter(&"pause_amount", 0.0)
	_backdrop.material = _backdrop_mat
	add_child(_backdrop)

	_menu_root = Control.new()
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_menu_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_root.add_child(center)

	_panel = RationCard.make(RationCard.OCHRE, "0042137", 22.0, 6, 3, 1)
	_panel.custom_minimum_size = Vector2(500.0, 0.0)
	_panel.pen_goods = {0: &"cross", 1: &"ring", 3: &"tick"}
	_panel.set_stamps([{"tex": RationCard.STAMP_ROUND, "spot": Vector2(0.64, 0.17), "turn": -0.3, "tint": Color(RationCard.BLUE, 0.55)}])
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 10)
	_panel.add_child(vbox)

	vbox.add_child(RationCard.make_text("PAUSED", 40))
	_map_label = RationCard.make_text("", 16, RationCard.BLUE)
	vbox.add_child(_map_label)
	_timer_label = RationCard.make_text("", 12, RationCard.FADED)
	vbox.add_child(_timer_label)
	vbox.add_child(RationCard.make_rule())

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 26.0)
	vbox.add_child(spacer)
	var note := RationCard.make_pen("zaraz wracam!  J.K.", 24)
	note.position = Vector2(10.0, -9.0)
	note.rotation = -0.02
	spacer.add_child(note)

	var btn_resume := Button.new()
	btn_resume.text = "RESUME"
	GameSettings.style_pixel_button(btn_resume, 16, RationCard.GREEN)
	btn_resume.pressed.connect(_on_resume)
	vbox.add_child(btn_resume)

	var btn_restart := Button.new()
	btn_restart.text = "RESTART LEVEL"
	GameSettings.style_pixel_button(btn_restart, 16, RationCard.OCHRE)
	btn_restart.pressed.connect(_on_restart_level)
	vbox.add_child(btn_restart)

	var btn_settings := Button.new()
	btn_settings.text = "SETTINGS"
	GameSettings.style_pixel_button(btn_settings, 16, RationCard.BLUE)
	btn_settings.pressed.connect(_on_open_settings)
	vbox.add_child(btn_settings)

	var btn_main := Button.new()
	btn_main.text = "MAIN MENU"
	GameSettings.style_pixel_button(btn_main, 16, RationCard.INK)
	btn_main.pressed.connect(_on_main_menu)
	vbox.add_child(btn_main)

	var btn_quit := Button.new()
	btn_quit.text = "QUIT GAME"
	GameSettings.style_pixel_button(btn_quit, 16, RationCard.RED)
	btn_quit.pressed.connect(_on_quit)
	vbox.add_child(btn_quit)

	_settings_panel = SETTINGS_SCRIPT.new() as SettingsPanel
	_settings_panel.back_pressed.connect(_on_close_settings)
	add_child(_settings_panel)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo or ke.keycode != KEY_ESCAPE:
		return
	if (_player != null and _player.console_open) or _is_level_over():
		return
	if _death_screen != null and _death_screen.is_open():
		return
	if _cassette_player != null and _cassette_player.is_open():
		_cassette_player.set_open(false)
		get_viewport().set_input_as_handled()
		return
	if not _is_paused and _player != null and _player.reload_active:
		return
	if _settings_panel.visible:
		if _settings_panel.is_capturing_key():
			return
		_on_close_settings()
		get_viewport().set_input_as_handled()
		return
	set_paused(not _is_paused)
	get_viewport().set_input_as_handled()


func is_paused() -> bool:
	return _is_paused


func _is_level_over() -> bool:
	var director := get_tree().get_first_node_in_group(&"tutorial_director") as TutorialDirector
	return director != null and director.is_finish_shown()


func set_paused(paused: bool) -> void:
	if _is_paused == paused:
		return
	_is_paused = paused
	get_tree().paused = paused
	KineticAudio.set_pause_muffle(paused)
	GameSettings.play_ui_pause(paused)
	get_tree().call_group(&"tutorial_director", &"set_texts_hidden", paused)

	if _tween != null and _tween.is_valid():
		_tween.kill()

	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh_header_info()
		layer = LAYER_ON_TOP
		_backdrop.visible = true
		_menu_root.visible = true
		_settings_panel.visible = false
		_menu_root.modulate.a = 0.0
		_panel.deal()
		_tween = create_tween()
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.set_ignore_time_scale(true)
		_tween.set_parallel(true)
		_tween.tween_method(_set_blur_amount, _pause_blend, 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_menu_root, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_settings_panel.cancel_capture()
		_settings_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if _player != null:
			_player.notify_mouse_recaptured()
		_tween = create_tween()
		_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.set_ignore_time_scale(true)
		_tween.set_parallel(true)
		_tween.tween_method(_set_blur_amount, _pause_blend, 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_menu_root, "modulate:a", 0.0, 0.12)
		_tween.chain().tween_callback(func() -> void:
			if not _is_paused:
				layer = LAYER_IN_GAME
				_backdrop.visible = false
				_menu_root.visible = false
		)


func _set_blur_amount(v: float) -> void:
	_pause_blend = v
	if _backdrop_mat != null:
		_backdrop_mat.set_shader_parameter(&"pause_amount", v)


func _refresh_header_info() -> void:
	var cid := _player.active_course_id if _player != null else 0
	var info := GameSettings.get_map_info(GameSettings.current_map_id) if GameSettings.is_story_level(GameSettings.current_map_id) else GameSettings.get_map_info_by_course_id(cid)
	_map_label.text = String(info.get("location_title", info["name"]))
	if _player != null and cid >= 1 and not _player.run_untimed:
		var best := GameSettings.get_best_time(cid)
		var cur_str := GameSettings.format_time(_player.course_timer) if (_player.course_active or _player.course_timer > 0.01) else "00:00.00"
		_timer_label.text = "RUN %s   BEST %s" % [cur_str, GameSettings.format_time(best)]
		_timer_label.visible = true
	else:
		_timer_label.visible = false


func _on_resume() -> void:
	set_paused(false)


func _on_restart_level() -> void:
	_is_paused = false
	KineticAudio.set_pause_muffle(false)
	GameSettings.restart_current_map()


func _on_open_settings() -> void:
	_menu_root.visible = false
	_settings_panel.visible = true


func _on_close_settings() -> void:
	_settings_panel.visible = false
	_menu_root.visible = true


func _on_main_menu() -> void:
	_is_paused = false
	KineticAudio.set_pause_muffle(false)
	GameSettings.return_to_main_menu()


func _on_quit() -> void:
	GameSettings.quit_game()
