extends Node3D


const SETTINGS_SCRIPT: Script = preload("res://scripts/settings_panel.gd")
const GRID_SHADER: Shader = preload("res://shaders/brutalist_grid.gdshader")
const PSX_SHADER: Shader = preload("res://shaders/psx_camera.gdshader")

const COL_BONE := RationCard.INK
const COL_MUTED := RationCard.FADED
const COL_AMBER := RationCard.RED
const COL_SLATE := RationCard.BLUE
const COL_RUST := RationCard.RED

const NO_PENDING_CLEAR := -99
const STORY_CIDS: Dictionary = {-1: "tutorial", -2: "level2", -3: "level3", -4: "level4", -5: "level5", -6: "level6", -7: "level7", -8: "level8", -9: "level9", -10: "level10", -11: "level11", -12: "level12"}

var _cam: Camera3D
var _cam_time: float = 0.0
var _main_view: Control
var _courses_view: Control
var _main_card: RationCard
var _levels_card: RationCard
var _done_marks: Dictionary = {}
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

	_main_card = RationCard.make(RationCard.GREEN, "0021370", 26.0, 8, 0, 2)
	_main_card.pen_goods = {0: &"tick", 1: &"cross", 3: &"cross", 4: &"ring"}
	_main_card.add_note("wyd. 02.01.83", Vector2(0.60, 0.548), 18, -0.03, RationCard.PENCIL)
	_main_card.add_sign(Vector2(0.62, 0.36), 34)
	_main_card.custom_minimum_size = Vector2(610.0, 0.0)
	_main_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_main_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_main_card.set_stamps([{"tex": RationCard.STAMP_ROUND, "spot": Vector2(0.66, 0.25), "turn": -0.32, "tint": Color(RationCard.RED, 0.72)}])
	margin.add_child(_main_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 12)
	_main_card.add_child(vbox)

	var title := RationCard.make_text("BRUTAL\nVELOCITY", 56)
	title.add_theme_constant_override(&"line_spacing", -8)
	vbox.add_child(title)
	vbox.add_child(RationCard.make_text("MEGASTRUCTURE KINETIC PROTOCOL", 14, RationCard.GREEN, false))
	vbox.add_child(RationCard.make_rule())
	vbox.add_child(RationCard.make_form_line("OKAZICIEL", RationCard.OWNER))
	vbox.add_child(RationCard.make_form_line("ADRES", RationCard.ADDRESS))

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0.0, 2.0)
	vbox.add_child(sp)

	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override(&"separation", 10)
	vbox.add_child(btn_box)

	var btn_courses := Button.new()
	btn_courses.text = "LEVELS"
	btn_courses.custom_minimum_size = Vector2(0.0, 60.0)
	GameSettings.style_pixel_button(btn_courses, 24, RationCard.GREEN)
	btn_courses.pressed.connect(_show_courses_view)
	btn_box.add_child(btn_courses)

	var btn_settings := Button.new()
	btn_settings.text = "SETTINGS"
	btn_settings.custom_minimum_size = Vector2(0.0, 60.0)
	GameSettings.style_pixel_button(btn_settings, 24, RationCard.BLUE)
	btn_settings.pressed.connect(_show_settings_view)
	btn_box.add_child(btn_settings)

	var btn_quit := Button.new()
	btn_quit.text = "QUIT"
	btn_quit.custom_minimum_size = Vector2(0.0, 60.0)
	GameSettings.style_pixel_button(btn_quit, 24, RationCard.RED)
	btn_quit.pressed.connect(func() -> void: GameSettings.quit_game())
	btn_box.add_child(btn_quit)


func _make_done_mark() -> Control:
	var spot := Control.new()
	spot.custom_minimum_size = Vector2(116.0, 28.0)
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.draw.connect(func() -> void:
		spot.draw_set_transform(spot.size * 0.5, -0.10)
		spot.draw_texture(RationCard.STAMP_DONE, -RationCard.STAMP_DONE.get_size() * 0.5, Color(RationCard.RED, 0.85))
	)
	return spot


func _build_courses_view(parent: Node) -> void:
	_courses_view = Control.new()
	_courses_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_courses_view.visible = false
	parent.add_child(_courses_view)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_courses_view.add_child(center)

	_levels_card = RationCard.make(RationCard.OCHRE, "0042042", 20.0)
	_levels_card.custom_minimum_size = Vector2(920.0, 600.0)
	center.add_child(_levels_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	_levels_card.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override(&"separation", 12)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "LEVEL SELECTION"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_font_size_override(&"font_size", 32)
	title.add_theme_color_override(&"font_color", COL_BONE)
	hdr.add_child(title)

	var back_btn := Button.new()
	back_btn.text = "< BACK"
	GameSettings.style_pixel_button(back_btn, 14, COL_AMBER)
	back_btn.pressed.connect(_show_main_view)
	hdr.add_child(back_btn)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = COL_BONE
	vbox.add_child(rule)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	RationCard.style_scroll(list_scroll)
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
		card.add_theme_stylebox_override(&"panel", CouponStyle.make(Color(1.0, 0.98, 0.90, 0.30), RationCard.INK, Vector2(18.0, 16.0)))
		list_v.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 16)
		card.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = String(m["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
		name_lbl.add_theme_font_size_override(&"font_size", 24)
		var is_tut := GameSettings.is_story_level(mid)
		name_lbl.add_theme_color_override(&"font_color", COL_BONE)
		row.add_child(name_lbl)
		if is_tut:
			_done_marks[mid] = _make_done_mark()
			row.add_child(_done_marks[mid])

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
		GameSettings.style_pixel_button(play_btn, 14, RationCard.GREEN)
		play_btn.pressed.connect(_on_launch_map_pressed.bind(mid, cid, is_c, String(m["name"])))
		row.add_child(play_btn)
		if is_c:
			_launch_buttons[cid] = play_btn
		if is_c or is_tut:
			var clr_btn := Button.new()
			clr_btn.text = "CLEAR"
			clr_btn.custom_minimum_size = Vector2(82.0, 40.0)
			GameSettings.style_pixel_button(clr_btn, 12, RationCard.RED)
			clr_btn.pressed.connect(_on_clear_course_pressed.bind(cid))
			row.add_child(clr_btn)
			_clear_buttons[cid] = clr_btn

	var foot_rule := ColorRect.new()
	foot_rule.custom_minimum_size = Vector2(0.0, 2.0)
	foot_rule.color = Color(RationCard.INK, 0.5)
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
	GameSettings.style_pixel_button(_clear_all_btn, 11, RationCard.RED)
	_clear_all_btn.pressed.connect(_on_clear_all_pressed)
	ghost_row.add_child(_clear_all_btn)

	_refresh_course_records()


func _make_option_check(label: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = label
	cb.custom_minimum_size = Vector2(0.0, 34.0)
	RationCard.style_check(cb, 13)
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

	var panel := RationCard.make(RationCard.RED, "0000404", 24.0)
	panel.custom_minimum_size = Vector2(560.0, 0.0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "GHOST UNAVAILABLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_font_size_override(&"font_size", 20)
	title.add_theme_color_override(&"font_color", COL_BONE)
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
		_ghost_popup_body.text = "YOU HAVE NOT FINISHED %s YET.\nCOMPLETE THIS LEVEL ONCE TO RECORD A BEST-ATTEMPT GHOST, OR UNCHECK GHOST PLAYER." % display_name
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

	var panel := RationCard.make(RationCard.RED, "0000013", 24.0)
	panel.custom_minimum_size = Vector2(560.0, 0.0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 14)
	panel.add_child(vbox)

	_clear_popup_title = Label.new()
	_clear_popup_title.text = "CLEAR BEST TIME?"
	_clear_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear_popup_title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_clear_popup_title.add_theme_font_size_override(&"font_size", 20)
	_clear_popup_title.add_theme_color_override(&"font_color", COL_BONE)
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
	GameSettings.style_pixel_button(_clear_confirm_btn, 13, RationCard.RED)
	_clear_confirm_btn.pressed.connect(_on_confirm_clear_pressed)
	btn_row.add_child(_clear_confirm_btn)


func _on_clear_course_pressed(course_id: int) -> void:
	_pending_clear_cid = course_id
	if STORY_CIDS.has(course_id):
		var map_id: String = STORY_CIDS[course_id]
		var level_name := String(GameSettings.get_map_info(map_id)["name"])
		var t_speed := GameSettings.format_time(GameSettings.get_best_time(GameSettings.get_speedrun_record_id(map_id)))
		_clear_popup_title.text = "CLEAR %s RECORDS?" % level_name
		_clear_popup_body.text = "DELETE SAVED SPEEDRUN TIME (%s) AND GHOST PLAYER FOR %s?\nTHIS CANNOT BE UNDONE." % [t_speed, level_name]
		_clear_confirm_btn.text = "DELETE RECORD"
		_clear_popup.visible = true
		return
	var best_str := GameSettings.format_time(GameSettings.get_best_time(course_id))
	var map_name := String(GameSettings.get_map_info_by_course_id(course_id)["name"])
	_clear_popup_title.text = "CLEAR %s RECORD?" % map_name
	_clear_popup_body.text = "DELETE SAVED BEST TIME (%s) AND GHOST PLAYER FOR %s?\nTHIS CANNOT BE UNDONE." % [best_str, map_name]
	_clear_confirm_btn.text = "DELETE RECORD"
	_clear_popup.visible = true


func _on_clear_all_pressed() -> void:
	_pending_clear_cid = 0
	_clear_popup_title.text = "CLEAR ALL RECORDS?"
	_clear_popup_body.text = "DELETE ALL SAVED BEST TIMES AND GHOST PLAYERS FOR ALL LEVELS?\nTHIS CANNOT BE UNDONE."
	_clear_confirm_btn.text = "DELETE ALL"
	_clear_popup.visible = true


func _on_confirm_clear_pressed() -> void:
	if _pending_clear_cid == 0:
		GameSettings.clear_all_course_records()
	elif STORY_CIDS.has(_pending_clear_cid):
		GameSettings.clear_story_records(STORY_CIDS[_pending_clear_cid])
	elif _pending_clear_cid >= 1:
		GameSettings.clear_course_record(_pending_clear_cid)
	_pending_clear_cid = NO_PENDING_CLEAR
	_clear_popup.visible = false
	_refresh_course_records()


func _refresh_course_records() -> void:
	for cid: int in GameSettings.get_all_course_ids():
		var finished := _course_has_finished_ghost(cid)
		var best := GameSettings.get_best_time(cid)
		var has_data := (best >= 0.0 or GameSettings.has_ghost_run(cid))
		if _best_labels.has(cid):
			var lbl := _best_labels[cid] as Label
			if GameSettings.ghost_enabled and not finished:
				lbl.text = "NOT FINISHED"
				lbl.add_theme_color_override(&"font_color", COL_BONE)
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
	var any_story := false
	for scid: int in STORY_CIDS:
		var map_id: String = STORY_CIDS[scid]
		var has_rec := GameSettings.has_story_record(map_id)
		any_story = any_story or has_rec
		if _done_marks.has(map_id):
			(_done_marks[map_id] as Control).modulate.a = 1.0 if GameSettings.is_level_beaten(map_id) else 0.0
		if _best_labels.has(scid):
			(_best_labels[scid] as Label).text = "SPEEDRUN " + GameSettings.format_time(GameSettings.get_best_time(GameSettings.get_speedrun_record_id(map_id)))
		if _clear_buttons.has(scid):
			var tbtn := _clear_buttons[scid] as Button
			tbtn.disabled = not has_rec
			tbtn.modulate = Color.WHITE if has_rec else Color(0.55, 0.55, 0.55, 0.50)
	if _clear_all_btn != null:
		var any_rec := GameSettings.has_any_course_record() or any_story
		_clear_all_btn.disabled = not any_rec
		_clear_all_btn.modulate = Color.WHITE if any_rec else Color(0.55, 0.55, 0.55, 0.50)
	_ghost_check.set_pressed_no_signal(GameSettings.ghost_enabled)
	_speedrun_check.disabled = not GameSettings.is_any_level_beaten()
	_speedrun_check.set_pressed_no_signal(GameSettings.speedrun_mode and GameSettings.is_any_level_beaten())
	var ghost_txt := "GHOST: RACE YOUR BEST ATTEMPT (REQUIRES A FINISHED LEVEL)."
	var speed_txt := "SPEEDRUN: SKIPS STORY AND PROMPTS IN LEVELS YOU HAVE BEATEN." if GameSettings.is_any_level_beaten() else "SPEEDRUN: BEAT A LEVEL ONCE TO UNLOCK."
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
	_main_card.deal()


func _show_courses_view() -> void:
	_refresh_course_records()
	_main_view.visible = false
	_courses_view.visible = true
	_settings_panel.visible = false
	_levels_card.deal()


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
