extends Node3D


const SETTINGS_SCRIPT: Script = preload("res://scripts/settings_panel.gd")
const GRID_SHADER: Shader = preload("res://shaders/brutalist_grid.gdshader")
const PSX_SHADER: Shader = preload("res://shaders/psx_camera.gdshader")

const COL_BONE := Color(0.90, 0.91, 0.88, 0.98)
const COL_MUTED := Color(0.60, 0.63, 0.62, 0.90)
const COL_AMBER := Color(0.84, 0.64, 0.28, 1.0)
const COL_SLATE := Color(0.42, 0.66, 0.66, 1.0)
const COL_RUST := Color(0.80, 0.28, 0.24, 1.0)

const NO_PENDING_CLEAR := -99
const TUTORIAL_CID := -1

var _cam: Camera3D
var _cam_time: float = 0.0
var _main_view: Control
var _courses_view: Control
var _settings_panel: SettingsPanel
var _ghost_check: CheckBox
var _speedrun_check: CheckBox
var _limit_check: CheckBox
var _ghost_hint: Label
var _best_labels: Dictionary = {}
var _launch_buttons: Dictionary = {}
var _clear_buttons: Dictionary = {}
var _clear_all_btn: Button
var _ghost_popup: Control
var _ghost_popup_body: Label
var _clear_popup: Control
var _clear_popup_title: Label
var _clear_popup_body: Label
var _clear_confirm_btn: Button
var _pending_clear_cid: int = NO_PENDING_CLEAR
var _amb_player: AudioStreamPlayer


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameSettings.load_records()
	GameSettings.apply_audio_volumes()

	_build_3d_backdrop()
	_setup_menu_ambience()
	_build_ui()
	_show_main_view()


func _exit_tree() -> void:
	if _amb_player != null and is_instance_valid(_amb_player):
		_amb_player.stop()
		_amb_player.stream = null


func _build_3d_backdrop() -> void:
	_cam = get_node_or_null("MenuCamera") as Camera3D
	if _cam != null:
		var psx_quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.0, 2.0)
		psx_quad.mesh = qm
		psx_quad.extra_cull_margin = 16384.0
		var pmat := ShaderMaterial.new()
		pmat.shader = PSX_SHADER
		pmat.render_priority = -128
		psx_quad.material_override = pmat
		psx_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cam.add_child(psx_quad)

	var concrete_mat := ShaderMaterial.new()
	concrete_mat.shader = GRID_SHADER
	concrete_mat.set_shader_parameter(&"base_color", Color(0.42, 0.43, 0.44, 1.0))
	concrete_mat.set_shader_parameter(&"roughness_val", 0.92)
	if ResourceLoader.exists("res://assets/textures/brutalist/concrete_wall_008_diff_1k.jpg"):
		concrete_mat.set_shader_parameter(&"albedo_tex", ResourceLoader.load("res://assets/textures/brutalist/concrete_wall_008_diff_1k.jpg"))

	var dark_mat := ShaderMaterial.new()
	dark_mat.shader = GRID_SHADER
	dark_mat.set_shader_parameter(&"base_color", Color(0.26, 0.28, 0.30, 1.0))
	dark_mat.set_shader_parameter(&"roughness_val", 0.95)
	if ResourceLoader.exists("res://assets/textures/brutalist/concrete_floor_worn_001_diff_1k.jpg"):
		dark_mat.set_shader_parameter(&"albedo_tex", ResourceLoader.load("res://assets/textures/brutalist/concrete_floor_worn_001_diff_1k.jpg"))

	var slit_mat := StandardMaterial3D.new()
	slit_mat.albedo_color = Color(0.95, 0.78, 0.46)
	slit_mat.emission_enabled = true
	slit_mat.emission = Color(0.95, 0.74, 0.38)
	slit_mat.emission_energy_multiplier = 2.2

	var stage := Node3D.new()
	stage.name = "BackdropStage"
	add_child(stage)

	var towers: Array = [
		[Vector3(-34.0, -40.0, -48.0), Vector3(18.0, 260.0, 20.0), concrete_mat],
		[Vector3(36.0, -30.0, -56.0), Vector3(22.0, 280.0, 22.0), dark_mat],
		[Vector3(-12.0, -55.0, -92.0), Vector3(28.0, 320.0, 28.0), dark_mat],
		[Vector3(18.0, -45.0, -112.0), Vector3(30.0, 340.0, 26.0), concrete_mat],
		[Vector3(-68.0, -25.0, -86.0), Vector3(26.0, 300.0, 32.0), dark_mat],
		[Vector3(72.0, -20.0, -94.0), Vector3(26.0, 310.0, 30.0), concrete_mat],
		[Vector3(0.0, -12.0, -34.0), Vector3(14.0, 4.0, 62.0), concrete_mat],
		[Vector3(0.0, 36.0, -64.0), Vector3(160.0, 7.0, 8.0), dark_mat],
		[Vector3(-18.0, 14.0, -40.0), Vector3(38.0, 2.8, 3.4), concrete_mat],
		[Vector3(24.0, 22.0, -52.0), Vector3(44.0, 3.2, 3.8), concrete_mat],
	]
	for t in towers:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = t[1]
		mi.mesh = bm
		mi.material_override = t[2]
		mi.position = t[0]
		stage.add_child(mi)

	for s_pos: Vector3 in [
		Vector3(-34.0, 12.0, -37.8),
		Vector3(36.0, 4.0, -44.8),
		Vector3(-12.0, 20.0, -77.8),
		Vector3(18.0, -4.0, -98.8),
	]:
		var smi := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(5.2, 0.85, 0.4)
		smi.mesh = sbm
		smi.material_override = slit_mat
		smi.position = s_pos
		stage.add_child(smi)

	for cx: float in [-26.0, -8.0, 9.0, 28.0]:
		var cmi := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.22, 180.0, 0.22)
		cmi.mesh = cbm
		cmi.material_override = dark_mat
		cmi.position = Vector3(cx, 50.0, -42.0 + absf(cx) * 0.25)
		stage.add_child(cmi)


func _setup_menu_ambience() -> void:
	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = &"Master"
	_amb_player.volume_db = -18.0
	if ResourceLoader.exists("res://assets/audio/world/ambience_megastructure.ogg"):
		var st := ResourceLoader.load("res://assets/audio/world/ambience_megastructure.ogg") as AudioStream
		if st != null:
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = true
			_amb_player.stream = st
	add_child(_amb_player)
	if _amb_player.stream != null:
		_amb_player.play()


func _process(delta: float) -> void:
	_cam_time += delta
	if _cam != null:
		_cam.position = Vector3(sin(_cam_time * 0.14) * 5.2, 8.5 + sin(_cam_time * 0.22) * 1.4, 8.0 + cos(_cam_time * 0.11) * 2.5)
		_cam.look_at(Vector3(sin(_cam_time * 0.08) * 3.0, 5.0, -68.0), Vector3.UP)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)

	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.03, 0.035, 0.04, 0.42)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vignette)

	_build_main_view(layer)
	_build_courses_view(layer)

	_settings_panel = SETTINGS_SCRIPT.new() as SettingsPanel
	_settings_panel.visible = false
	_settings_panel.back_pressed.connect(_show_main_view)
	layer.add_child(_settings_panel)

	_build_ghost_popup(layer)
	_build_clear_popup(layer)


func _build_main_view(parent: Node) -> void:
	_main_view = Control.new()
	_main_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(_main_view)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override(&"margin_left", 72)
	margin.add_theme_constant_override(&"margin_top", 64)
	margin.add_theme_constant_override(&"margin_right", 72)
	margin.add_theme_constant_override(&"margin_bottom", 56)
	_main_view.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override(&"separation", 18)
	margin.add_child(vbox)

	var tag := Label.new()
	tag.text = "MEGASTRUCTURE KINETIC PROTOCOL"
	tag.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	tag.add_theme_font_size_override(&"font_size", 12)
	tag.add_theme_color_override(&"font_color", COL_AMBER)
	vbox.add_child(tag)

	var title := Label.new()
	title.text = "BRUTAL\nVELOCITY"
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_font_size_override(&"font_size", 54)
	title.add_theme_color_override(&"font_color", COL_BONE)
	title.add_theme_constant_override(&"line_spacing", -6)
	vbox.add_child(title)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(360.0, 4.0)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.color = COL_AMBER
	vbox.add_child(rule)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0.0, 14.0)
	vbox.add_child(sp)

	var btn_box := VBoxContainer.new()
	btn_box.custom_minimum_size = Vector2(320.0, 0.0)
	btn_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn_box.add_theme_constant_override(&"separation", 12)
	vbox.add_child(btn_box)

	var btn_courses := Button.new()
	btn_courses.text = "COURSES"
	btn_courses.custom_minimum_size = Vector2(320.0, 48.0)
	GameSettings.style_pixel_button(btn_courses, 18, COL_AMBER)
	btn_courses.pressed.connect(_show_courses_view)
	btn_box.add_child(btn_courses)

	var btn_settings := Button.new()
	btn_settings.text = "SETTINGS"
	btn_settings.custom_minimum_size = Vector2(320.0, 48.0)
	GameSettings.style_pixel_button(btn_settings, 18, COL_SLATE)
	btn_settings.pressed.connect(_show_settings_view)
	btn_box.add_child(btn_settings)

	var btn_quit := Button.new()
	btn_quit.text = "QUIT"
	btn_quit.custom_minimum_size = Vector2(320.0, 48.0)
	GameSettings.style_pixel_button(btn_quit, 18, COL_RUST)
	btn_quit.pressed.connect(func() -> void: GameSettings.quit_game())
	btn_box.add_child(btn_quit)


func _build_courses_view(parent: Node) -> void:
	_courses_view = Control.new()
	_courses_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_courses_view.visible = false
	parent.add_child(_courses_view)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_courses_view.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780.0, 610.0)
	panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.055, 0.062, 0.068, 0.96), Color(0.56, 0.58, 0.56, 0.85), 22))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override(&"separation", 12)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "COURSE SELECTION"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_font_size_override(&"font_size", 24)
	title.add_theme_color_override(&"font_color", COL_BONE)
	hdr.add_child(title)

	var back_btn := Button.new()
	back_btn.text = "< BACK"
	GameSettings.style_pixel_button(back_btn, 14, COL_AMBER)
	back_btn.pressed.connect(_show_main_view)
	hdr.add_child(back_btn)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.72)
	vbox.add_child(rule)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(list_scroll)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override(&"separation", 10)
	list_scroll.add_child(list_v)

	GameSettings.load_custom_levels()
	for m in GameSettings.get_all_maps():
		var mid: String = String(m["id"])
		var cid: int = int(m["course_id"])
		var is_c: bool = bool(m["is_course"])

		var card := PanelContainer.new()
		card.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.08, 0.09, 0.095, 0.92), Color(0.42, 0.44, 0.44, 0.72), 14))
		list_v.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 16)
		card.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = String(m["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
		name_lbl.add_theme_font_size_override(&"font_size", 18)
		var is_tut := (mid == "tutorial")
		name_lbl.add_theme_color_override(&"font_color", COL_BONE if is_c else (COL_RUST if is_tut else COL_SLATE))
		row.add_child(name_lbl)

		var best_lbl := Label.new()
		best_lbl.custom_minimum_size = Vector2(168.0, 0.0)
		best_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		best_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		best_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
		best_lbl.add_theme_font_size_override(&"font_size", 13)
		if is_c or is_tut:
			best_lbl.add_theme_color_override(&"font_color", COL_AMBER)
			_best_labels[cid] = best_lbl
		else:
			best_lbl.text = "FREE ROAM"
			best_lbl.add_theme_color_override(&"font_color", COL_MUTED)
		row.add_child(best_lbl)

		var play_btn := Button.new()
		play_btn.text = "LAUNCH >"
		play_btn.custom_minimum_size = Vector2(132.0, 40.0)
		GameSettings.style_pixel_button(play_btn, 14, COL_AMBER if is_c else (COL_RUST if is_tut else COL_SLATE))
		play_btn.pressed.connect(_on_launch_map_pressed.bind(mid, cid, is_c, String(m["name"])))
		row.add_child(play_btn)
		if is_c:
			_launch_buttons[cid] = play_btn
		if is_c or is_tut:
			var clr_btn := Button.new()
			clr_btn.text = "CLEAR"
			clr_btn.custom_minimum_size = Vector2(82.0, 40.0)
			GameSettings.style_pixel_button(clr_btn, 12, COL_RUST)
			clr_btn.pressed.connect(_on_clear_course_pressed.bind(cid))
			row.add_child(clr_btn)
			_clear_buttons[cid] = clr_btn

	var foot_rule := ColorRect.new()
	foot_rule.custom_minimum_size = Vector2(0.0, 2.0)
	foot_rule.color = Color(0.45, 0.48, 0.47, 0.60)
	vbox.add_child(foot_rule)

	var ghost_row := HBoxContainer.new()
	ghost_row.add_theme_constant_override(&"separation", 12)
	vbox.add_child(ghost_row)

	_ghost_check = _make_option_check("GHOST PLAYER")
	_ghost_check.toggled.connect(_on_ghost_toggled)
	ghost_row.add_child(_ghost_check)

	_speedrun_check = _make_option_check("SPEEDRUN MODE")
	_speedrun_check.toggled.connect(_on_speedrun_toggled)
	ghost_row.add_child(_speedrun_check)

	_limit_check = _make_option_check("LEVEL UPGRADES ONLY")
	_limit_check.toggled.connect(_on_limit_upgrades_toggled)
	ghost_row.add_child(_limit_check)

	var row_spacer := Control.new()
	row_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ghost_row.add_child(row_spacer)

	_ghost_hint = Label.new()
	_ghost_hint.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_ghost_hint.add_theme_font_size_override(&"font_size", 10)
	_ghost_hint.add_theme_color_override(&"font_color", COL_MUTED)
	vbox.add_child(_ghost_hint)

	_clear_all_btn = Button.new()
	_clear_all_btn.text = "CLEAR ALL"
	_clear_all_btn.custom_minimum_size = Vector2(116.0, 34.0)
	GameSettings.style_pixel_button(_clear_all_btn, 11, COL_RUST)
	_clear_all_btn.pressed.connect(_on_clear_all_pressed)
	ghost_row.add_child(_clear_all_btn)

	_refresh_course_records()


func _make_check_icon(border: Color, fill: Color) -> ImageTexture:
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	img.fill(border)
	img.fill_rect(Rect2i(2, 2, 18, 18), Color(0.03, 0.035, 0.04, 1.0))
	if fill.a > 0.0:
		img.fill_rect(Rect2i(6, 6, 10, 10), fill)
	return ImageTexture.create_from_image(img)


func _make_option_check(label: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = label
	cb.custom_minimum_size = Vector2(0.0, 34.0)
	cb.add_theme_constant_override(&"h_separation", 10)
	cb.add_theme_icon_override(&"checked", _make_check_icon(COL_AMBER, COL_AMBER))
	cb.add_theme_icon_override(&"unchecked", _make_check_icon(COL_BONE, Color.TRANSPARENT))
	var dim := Color(0.40, 0.42, 0.42, 1.0)
	cb.add_theme_icon_override(&"checked_disabled", _make_check_icon(dim, dim))
	cb.add_theme_icon_override(&"unchecked_disabled", _make_check_icon(dim, Color.TRANSPARENT))
	cb.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	cb.add_theme_font_size_override(&"font_size", 13)
	cb.add_theme_color_override(&"font_color", COL_BONE)
	cb.add_theme_color_override(&"font_hover_color", COL_AMBER)
	cb.add_theme_color_override(&"font_pressed_color", COL_AMBER)
	cb.add_theme_color_override(&"font_hover_pressed_color", COL_AMBER)
	cb.add_theme_color_override(&"font_disabled_color", dim)
	return cb


func _build_ghost_popup(parent: Node) -> void:
	_ghost_popup = Control.new()
	_ghost_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ghost_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_ghost_popup.visible = false
	parent.add_child(_ghost_popup)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.03, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_ghost_popup.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ghost_popup.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520.0, 0.0)
	panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.06, 0.068, 0.074, 0.98), COL_RUST, 24))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "GHOST UNAVAILABLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_font_size_override(&"font_size", 20)
	title.add_theme_color_override(&"font_color", COL_RUST)
	vbox.add_child(title)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(COL_RUST.r, COL_RUST.g, COL_RUST.b, 0.72)
	vbox.add_child(rule)

	_ghost_popup_body = Label.new()
	_ghost_popup_body.text = ""
	_ghost_popup_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ghost_popup_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ghost_popup_body.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_ghost_popup_body.add_theme_font_size_override(&"font_size", 13)
	_ghost_popup_body.add_theme_color_override(&"font_color", COL_BONE)
	vbox.add_child(_ghost_popup_body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override(&"separation", 12)
	vbox.add_child(btn_row)

	var disable_btn := Button.new()
	disable_btn.text = "DISABLE GHOST"
	disable_btn.custom_minimum_size = Vector2(180.0, 40.0)
	GameSettings.style_pixel_button(disable_btn, 13, COL_AMBER)
	disable_btn.pressed.connect(func() -> void:
		GameSettings.ghost_enabled = false
		_ghost_popup.visible = false
		_refresh_course_records()
	)
	btn_row.add_child(disable_btn)

	var ok_btn := Button.new()
	ok_btn.text = "OK"
	ok_btn.custom_minimum_size = Vector2(120.0, 40.0)
	GameSettings.style_pixel_button(ok_btn, 13, COL_SLATE)
	ok_btn.pressed.connect(func() -> void:
		_ghost_popup.visible = false
	)
	btn_row.add_child(ok_btn)


func _course_has_finished_ghost(course_id: int) -> bool:
	return GameSettings.get_best_time(course_id) >= 0.0 and GameSettings.has_ghost_run(course_id)


func _on_launch_map_pressed(map_id: String, course_id: int, is_course: bool, display_name: String) -> void:
	if is_course and GameSettings.ghost_enabled and not _course_has_finished_ghost(course_id):
		_ghost_popup_body.text = "YOU HAVE NOT FINISHED %s YET.\nCOMPLETE THIS COURSE ONCE TO RECORD A BEST-ATTEMPT GHOST, OR UNCHECK GHOST PLAYER." % display_name
		_ghost_popup.visible = true
		GameSettings.play_ui_click(0.76)
		return
	GameSettings.load_map(map_id)


func _build_clear_popup(parent: Node) -> void:
	_clear_popup = Control.new()
	_clear_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clear_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_clear_popup.visible = false
	parent.add_child(_clear_popup)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.03, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_clear_popup.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clear_popup.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520.0, 0.0)
	panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.06, 0.064, 0.070, 0.98), COL_RUST, 24))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(vbox)

	_clear_popup_title = Label.new()
	_clear_popup_title.text = "CLEAR BEST TIME?"
	_clear_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear_popup_title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_clear_popup_title.add_theme_font_size_override(&"font_size", 20)
	_clear_popup_title.add_theme_color_override(&"font_color", COL_RUST)
	vbox.add_child(_clear_popup_title)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(COL_RUST.r, COL_RUST.g, COL_RUST.b, 0.72)
	vbox.add_child(rule)

	_clear_popup_body = Label.new()
	_clear_popup_body.text = ""
	_clear_popup_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear_popup_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clear_popup_body.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_clear_popup_body.add_theme_font_size_override(&"font_size", 12)
	_clear_popup_body.add_theme_color_override(&"font_color", COL_BONE)
	vbox.add_child(_clear_popup_body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override(&"separation", 14)
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.custom_minimum_size = Vector2(148.0, 42.0)
	GameSettings.style_pixel_button(cancel_btn, 13, COL_SLATE)
	cancel_btn.pressed.connect(func() -> void:
		_pending_clear_cid = NO_PENDING_CLEAR
		_clear_popup.visible = false
	)
	btn_row.add_child(cancel_btn)

	_clear_confirm_btn = Button.new()
	_clear_confirm_btn.text = "CLEAR RECORD"
	_clear_confirm_btn.custom_minimum_size = Vector2(184.0, 42.0)
	GameSettings.style_pixel_button(_clear_confirm_btn, 13, COL_RUST)
	_clear_confirm_btn.pressed.connect(_on_confirm_clear_pressed)
	btn_row.add_child(_clear_confirm_btn)


func _on_clear_course_pressed(course_id: int) -> void:
	_pending_clear_cid = course_id
	if course_id == TUTORIAL_CID:
		var t_speed := GameSettings.format_time(GameSettings.get_best_time(GameSettings.TUTORIAL_SPEEDRUN_ID))
		_clear_popup_title.text = "CLEAR TUTORIAL RECORDS?"
		_clear_popup_body.text = "DELETE SAVED SPEEDRUN TIME (%s) AND GHOST PLAYER FOR THE TUTORIAL?\nTHIS CANNOT BE UNDONE." % t_speed
		_clear_confirm_btn.text = "DELETE RECORD"
		_clear_popup.visible = true
		return
	var best_str := GameSettings.format_time(GameSettings.get_best_time(course_id))
	_clear_popup_title.text = "CLEAR COURSE %d RECORD?" % course_id
	_clear_popup_body.text = "DELETE SAVED BEST TIME (%s) AND GHOST PLAYER FOR COURSE %d?\nTHIS CANNOT BE UNDONE." % [best_str, course_id]
	_clear_confirm_btn.text = "DELETE RECORD"
	_clear_popup.visible = true


func _on_clear_all_pressed() -> void:
	_pending_clear_cid = 0
	_clear_popup_title.text = "CLEAR ALL RECORDS?"
	_clear_popup_body.text = "DELETE ALL SAVED BEST TIMES AND GHOST PLAYERS FOR THE TUTORIAL AND ALL COURSES?\nTHIS CANNOT BE UNDONE."
	_clear_confirm_btn.text = "DELETE ALL"
	_clear_popup.visible = true


func _on_confirm_clear_pressed() -> void:
	if _pending_clear_cid == 0:
		GameSettings.clear_all_course_records()
	elif _pending_clear_cid == TUTORIAL_CID:
		GameSettings.clear_tutorial_records()
	elif _pending_clear_cid >= 1 and _pending_clear_cid <= 3:
		GameSettings.clear_course_record(_pending_clear_cid)
	_pending_clear_cid = NO_PENDING_CLEAR
	_clear_popup.visible = false
	_refresh_course_records()


func _refresh_course_records() -> void:
	for cid: int in [1, 2, 3]:
		var finished := _course_has_finished_ghost(cid)
		var best := GameSettings.get_best_time(cid)
		var has_data := (best >= 0.0 or GameSettings.has_ghost_run(cid))
		if _best_labels.has(cid):
			var lbl := _best_labels[cid] as Label
			if GameSettings.ghost_enabled and not finished:
				lbl.text = "NOT FINISHED"
				lbl.add_theme_color_override(&"font_color", COL_RUST)
			else:
				lbl.text = "BEST " + GameSettings.format_time(best)
				lbl.add_theme_color_override(&"font_color", COL_AMBER)
		if _launch_buttons.has(cid):
			var lbtn := _launch_buttons[cid] as Button
			if GameSettings.ghost_enabled and not finished:
				lbtn.modulate = Color(0.62, 0.60, 0.60, 0.82)
			else:
				lbtn.modulate = Color.WHITE
		if _clear_buttons.has(cid):
			var cbtn := _clear_buttons[cid] as Button
			cbtn.disabled = not has_data
			cbtn.modulate = Color.WHITE if has_data else Color(0.55, 0.55, 0.55, 0.50)
	if _best_labels.has(TUTORIAL_CID):
		var tut_best := GameSettings.format_time(GameSettings.get_best_time(GameSettings.TUTORIAL_SPEEDRUN_ID))
		(_best_labels[TUTORIAL_CID] as Label).text = "SPEEDRUN " + tut_best
	if _clear_buttons.has(TUTORIAL_CID):
		var tut_has := GameSettings.has_tutorial_record()
		var tbtn := _clear_buttons[TUTORIAL_CID] as Button
		tbtn.disabled = not tut_has
		tbtn.modulate = Color.WHITE if tut_has else Color(0.55, 0.55, 0.55, 0.50)
	if _clear_all_btn != null:
		var any_rec := GameSettings.has_any_course_record() or GameSettings.has_tutorial_record()
		_clear_all_btn.disabled = not any_rec
		_clear_all_btn.modulate = Color.WHITE if any_rec else Color(0.55, 0.55, 0.55, 0.50)
	_ghost_check.set_pressed_no_signal(GameSettings.ghost_enabled)
	_speedrun_check.disabled = not GameSettings.tutorial_beaten
	_speedrun_check.set_pressed_no_signal(GameSettings.is_tutorial_speedrun())
	var ghost_txt := "GHOST: RACE YOUR BEST ATTEMPT (REQUIRES A FINISHED COURSE)."
	var speed_txt := "SPEEDRUN: SKIPS THE TUTORIAL STORY AND PROMPTS." if GameSettings.tutorial_beaten else "SPEEDRUN: BEAT THE TUTORIAL ONCE TO UNLOCK."
	_limit_check.set_pressed_no_signal(GameSettings.limit_upgrades)
	var limit_txt := "LEVEL UPGRADES ONLY: NO DOUBLE JUMP OR HOOK WHERE THE LEVEL IS NOT BUILT FOR THEM."
	_ghost_hint.text = ghost_txt + "  " + speed_txt + "\n" + limit_txt


func _on_ghost_toggled(enabled: bool) -> void:
	GameSettings.ghost_enabled = enabled
	GameSettings.play_ui_click(1.08 if enabled else 0.90)
	_refresh_course_records()


func _on_speedrun_toggled(enabled: bool) -> void:
	GameSettings.speedrun_mode = enabled
	GameSettings.save_settings()
	GameSettings.play_ui_click(1.08 if enabled else 0.90)
	_refresh_course_records()


func _on_limit_upgrades_toggled(enabled: bool) -> void:
	GameSettings.limit_upgrades = enabled
	GameSettings.save_settings()
	GameSettings.play_ui_click(1.08 if enabled else 0.90)


func _show_main_view() -> void:
	_main_view.visible = true
	_courses_view.visible = false
	_settings_panel.visible = false


func _show_courses_view() -> void:
	_refresh_course_records()
	_main_view.visible = false
	_courses_view.visible = true
	_settings_panel.visible = false


func _show_settings_view() -> void:
	_main_view.visible = false
	_courses_view.visible = false
	_settings_panel.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			if _clear_popup != null and _clear_popup.visible:
				_pending_clear_cid = NO_PENDING_CLEAR
				_clear_popup.visible = false
				get_viewport().set_input_as_handled()
			elif _ghost_popup != null and _ghost_popup.visible:
				_ghost_popup.visible = false
				get_viewport().set_input_as_handled()
			elif _settings_panel.visible:
				if _settings_panel.is_capturing_key():
					return
				_show_main_view()
				get_viewport().set_input_as_handled()
			elif _courses_view.visible:
				_show_main_view()
				get_viewport().set_input_as_handled()
