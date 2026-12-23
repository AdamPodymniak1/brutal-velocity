class_name SettingsPanel
extends Control


signal back_pressed

const COL_BONE := Color(0.88, 0.89, 0.86, 0.96)
const COL_MUTED := Color(0.58, 0.60, 0.59, 0.88)
const COL_AMBER := Color(0.84, 0.64, 0.28, 1.0)
const COL_SLATE := Color(0.42, 0.66, 0.66, 1.0)
const COL_RUST := Color(0.80, 0.28, 0.24, 1.0)

var _tab_audio_btn: Button
var _tab_display_btn: Button
var _tab_controls_btn: Button
var _audio_box: VBoxContainer
var _display_box: VBoxContainer
var _controls_box: VBoxContainer
var _active_tab: int = 0

var _sliders: Dictionary = {}
var _slider_labels: Dictionary = {}
var _mode_option: OptionButton
var _res_option: OptionButton
var _gfx_option: OptionButton
var _vsync_option: OptionButton
var _perf_hud_option: OptionButton
var _speed_fx_slider: HSlider
var _speed_fx_label: Label
var _sens_slider: HSlider
var _sens_label: Label

var _rebind_buttons: Dictionary = {}
var _listening_action: String = ""
var _status_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_sync_from_settings()
	_select_tab(0)
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if visible:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_sync_from_settings()


func is_capturing_key() -> bool:
	return not _listening_action.is_empty()


func cancel_capture() -> void:
	if _listening_action.is_empty():
		return
	var act := _listening_action
	_listening_action = ""
	if _rebind_buttons.has(act):
		var b := _rebind_buttons[act] as Button
		b.text = GameSettings.get_action_bind_label(act)
	_set_status("REBIND CANCELLED", COL_MUTED)


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720.0, 520.0)
	panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.055, 0.062, 0.068, 0.96), Color(0.56, 0.58, 0.56, 0.82), 20))
	center.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override(&"separation", 14)
	panel.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override(&"separation", 12)
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "SETTINGS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_font_size_override(&"font_size", 24)
	title.add_theme_color_override(&"font_color", COL_BONE)
	hdr.add_child(title)

	var back_btn := Button.new()
	back_btn.text = "< BACK"
	GameSettings.style_pixel_button(back_btn, 14, COL_AMBER)
	back_btn.pressed.connect(_on_back_pressed)
	hdr.add_child(back_btn)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.72)
	root_v.add_child(rule)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override(&"separation", 8)
	root_v.add_child(tab_row)

	_tab_audio_btn = Button.new()
	_tab_audio_btn.text = "AUDIO"
	_tab_audio_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameSettings.style_pixel_button(_tab_audio_btn, 14, COL_AMBER)
	_tab_audio_btn.pressed.connect(func() -> void: _select_tab(0))
	tab_row.add_child(_tab_audio_btn)

	_tab_display_btn = Button.new()
	_tab_display_btn.text = "DISPLAY"
	_tab_display_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameSettings.style_pixel_button(_tab_display_btn, 14, COL_AMBER)
	_tab_display_btn.pressed.connect(func() -> void: _select_tab(1))
	tab_row.add_child(_tab_display_btn)

	_tab_controls_btn = Button.new()
	_tab_controls_btn.text = "KEYBINDS"
	_tab_controls_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameSettings.style_pixel_button(_tab_controls_btn, 14, COL_AMBER)
	_tab_controls_btn.pressed.connect(func() -> void: _select_tab(2))
	tab_row.add_child(_tab_controls_btn)

	var content_holder := MarginContainer.new()
	content_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_holder.add_theme_constant_override(&"margin_top", 4)
	root_v.add_child(content_holder)

	_build_audio_tab(content_holder)
	_build_display_tab(content_holder)
	_build_controls_tab(content_holder)

	_status_label = Label.new()
	_status_label.text = "CHANGES ARE SAVED AUTOMATICALLY"
	_status_label.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_status_label.add_theme_font_size_override(&"font_size", 11)
	_status_label.add_theme_color_override(&"font_color", COL_MUTED)
	root_v.add_child(_status_label)


func _build_audio_tab(parent: Control) -> void:
	_audio_box = VBoxContainer.new()
	_audio_box.add_theme_constant_override(&"separation", 16)
	parent.add_child(_audio_box)

	var defs := [
		["master", "MASTER VOLUME"],
		["music", "MUSIC"],
		["weapons", "WEAPONS"],
		["foley", "MOVEMENT & FOLEY"],
		["world", "WORLD & IMPACTS"],
		["ambience", "AMBIENCE & WIND"],
	]
	for d in defs:
		var key: String = d[0]
		var lbl_txt: String = d[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		_audio_box.add_child(row)

		var lbl := Label.new()
		lbl.text = lbl_txt
		lbl.custom_minimum_size = Vector2(220.0, 0.0)
		lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
		lbl.add_theme_font_size_override(&"font_size", 13)
		lbl.add_theme_color_override(&"font_color", COL_BONE)
		row.add_child(lbl)

		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.5
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_pixel_slider(slider)
		slider.value_changed.connect(_on_volume_changed.bind(key))
		row.add_child(slider)

		var val_lbl := Label.new()
		val_lbl.custom_minimum_size = Vector2(68.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
		val_lbl.add_theme_font_size_override(&"font_size", 13)
		val_lbl.add_theme_color_override(&"font_color", COL_AMBER)
		row.add_child(val_lbl)

		_sliders[key] = slider
		_slider_labels[key] = val_lbl


func _build_display_tab(parent: Control) -> void:
	_display_box = VBoxContainer.new()
	_display_box.add_theme_constant_override(&"separation", 16)
	parent.add_child(_display_box)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override(&"separation", 14)
	_display_box.add_child(mode_row)

	var m_lbl := Label.new()
	m_lbl.text = "WINDOW MODE"
	m_lbl.custom_minimum_size = Vector2(220.0, 0.0)
	m_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	m_lbl.add_theme_font_size_override(&"font_size", 13)
	m_lbl.add_theme_color_override(&"font_color", COL_BONE)
	mode_row.add_child(m_lbl)

	_mode_option = OptionButton.new()
	_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_option.add_item("FULLSCREEN", 0)
	_mode_option.add_item("BORDERLESS", 1)
	_mode_option.add_item("WINDOWED", 2)
	GameSettings.style_pixel_button(_mode_option, 13, COL_SLATE)
	_mode_option.item_selected.connect(_on_display_option_changed)
	mode_row.add_child(_mode_option)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override(&"separation", 14)
	_display_box.add_child(res_row)

	var r_lbl := Label.new()
	r_lbl.text = "SCREEN SIZE"
	r_lbl.custom_minimum_size = Vector2(220.0, 0.0)
	r_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	r_lbl.add_theme_font_size_override(&"font_size", 13)
	r_lbl.add_theme_color_override(&"font_color", COL_BONE)
	res_row.add_child(r_lbl)

	_res_option = OptionButton.new()
	_res_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(GameSettings.RESOLUTIONS.size()):
		var res := GameSettings.RESOLUTIONS[i]
		_res_option.add_item("%d x %d" % [res.x, res.y], i)
	GameSettings.style_pixel_button(_res_option, 13, COL_SLATE)
	_res_option.item_selected.connect(_on_display_option_changed)
	res_row.add_child(_res_option)

	var sens_row := HBoxContainer.new()
	sens_row.add_theme_constant_override(&"separation", 14)
	_display_box.add_child(sens_row)

	var s_lbl := Label.new()
	s_lbl.text = "MOUSE SENSITIVITY"
	s_lbl.custom_minimum_size = Vector2(220.0, 0.0)
	s_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	s_lbl.add_theme_font_size_override(&"font_size", 13)
	s_lbl.add_theme_color_override(&"font_color", COL_BONE)
	sens_row.add_child(s_lbl)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0005
	_sens_slider.max_value = 0.0060
	_sens_slider.step = 0.0001
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pixel_slider(_sens_slider)
	_sens_slider.value_changed.connect(_on_sens_changed)
	sens_row.add_child(_sens_slider)

	_sens_label = Label.new()
	_sens_label.custom_minimum_size = Vector2(68.0, 0.0)
	_sens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sens_label.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_sens_label.add_theme_font_size_override(&"font_size", 13)
	_sens_label.add_theme_color_override(&"font_color", COL_AMBER)
	sens_row.add_child(_sens_label)

	var gfx_row := HBoxContainer.new()
	gfx_row.add_theme_constant_override(&"separation", 14)
	_display_box.add_child(gfx_row)

	var g_lbl := Label.new()
	g_lbl.text = "GRAPHICS MODE"
	g_lbl.custom_minimum_size = Vector2(220.0, 0.0)
	g_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	g_lbl.add_theme_font_size_override(&"font_size", 13)
	g_lbl.add_theme_color_override(&"font_color", COL_BONE)
	gfx_row.add_child(g_lbl)

	_gfx_option = OptionButton.new()
	_gfx_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_option.add_item("ULTRA PERF (60+ FPS)", 0)
	_gfx_option.add_item("OPTIMIZED (BALANCED)", 1)
	_gfx_option.add_item("ORIGINAL (LEGACY)", 2)
	GameSettings.style_pixel_button(_gfx_option, 13, COL_AMBER)
	_gfx_option.item_selected.connect(_on_graphics_option_changed)
	gfx_row.add_child(_gfx_option)

	var vsync_row := HBoxContainer.new()
	vsync_row.add_theme_constant_override(&"separation", 14)
	_display_box.add_child(vsync_row)

	var v_lbl := Label.new()
	v_lbl.text = "VSYNC"
	v_lbl.custom_minimum_size = Vector2(220.0, 0.0)
	v_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	v_lbl.add_theme_font_size_override(&"font_size", 13)
	v_lbl.add_theme_color_override(&"font_color", COL_BONE)
	vsync_row.add_child(v_lbl)

	_vsync_option = OptionButton.new()
	_vsync_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vsync_option.add_item("ON (60 HZ CAP)", 0)
	_vsync_option.add_item("OFF (UNCAPPED FPS)", 1)
	GameSettings.style_pixel_button(_vsync_option, 13, COL_SLATE)
	_vsync_option.item_selected.connect(_on_vsync_option_changed)
	vsync_row.add_child(_vsync_option)

	var perf_row := HBoxContainer.new()
	perf_row.add_theme_constant_override(&"separation", 14)
	_display_box.add_child(perf_row)

	var p_lbl := Label.new()
	p_lbl.text = "FPS COUNTER"
	p_lbl.custom_minimum_size = Vector2(220.0, 0.0)
	p_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	p_lbl.add_theme_font_size_override(&"font_size", 13)
	p_lbl.add_theme_color_override(&"font_color", COL_BONE)
	perf_row.add_child(p_lbl)

	_perf_hud_option = OptionButton.new()
	_perf_hud_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_perf_hud_option.add_item("OFF", 0)
	_perf_hud_option.add_item("ON", 1)
	GameSettings.style_pixel_button(_perf_hud_option, 13, COL_SLATE)
	_perf_hud_option.item_selected.connect(_on_perf_hud_option_changed)
	perf_row.add_child(_perf_hud_option)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override(&"separation", 14)
	_display_box.add_child(sfx_row)

	var sfx_lbl := Label.new()
	sfx_lbl.text = "SPEED EDGE FX"
	sfx_lbl.custom_minimum_size = Vector2(220.0, 0.0)
	sfx_lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	sfx_lbl.add_theme_font_size_override(&"font_size", 13)
	sfx_lbl.add_theme_color_override(&"font_color", COL_BONE)
	sfx_row.add_child(sfx_lbl)

	_speed_fx_slider = HSlider.new()
	_speed_fx_slider.min_value = 0.0
	_speed_fx_slider.max_value = 1.0
	_speed_fx_slider.step = 0.1
	_speed_fx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_fx_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pixel_slider(_speed_fx_slider)
	_speed_fx_slider.value_changed.connect(_on_speed_fx_changed)
	sfx_row.add_child(_speed_fx_slider)

	_speed_fx_label = Label.new()
	_speed_fx_label.custom_minimum_size = Vector2(68.0, 0.0)
	_speed_fx_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_fx_label.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_speed_fx_label.add_theme_font_size_override(&"font_size", 13)
	_speed_fx_label.add_theme_color_override(&"font_color", COL_AMBER)
	sfx_row.add_child(_speed_fx_label)

	var note := Label.new()
	note.text = "SCREEN SIZE APPLIES IN WINDOWED MODE. GRAPHICS & FPS APPLY IMMEDIATELY."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	note.add_theme_font_size_override(&"font_size", 11)
	note.add_theme_color_override(&"font_color", COL_MUTED)
	_display_box.add_child(note)


func _build_controls_tab(parent: Control) -> void:
	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override(&"separation", 10)
	parent.add_child(_controls_box)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_controls_box.add_child(scroll)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override(&"separation", 6)
	scroll.add_child(list_v)

	for entry in GameSettings.REBIND_ACTIONS:
		var act: String = entry["action"]
		var lbl_txt: String = entry["label"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		list_v.add_child(row)

		var lbl := Label.new()
		lbl.text = lbl_txt
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
		lbl.add_theme_font_size_override(&"font_size", 12)
		lbl.add_theme_color_override(&"font_color", COL_BONE)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(170.0, 32.0)
		GameSettings.style_pixel_button(btn, 12, COL_AMBER)
		btn.pressed.connect(_on_rebind_clicked.bind(act))
		row.add_child(btn)
		_rebind_buttons[act] = btn

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	_controls_box.add_child(foot)

	var reset_btn := Button.new()
	reset_btn.text = "RESET KEYBINDS"
	GameSettings.style_pixel_button(reset_btn, 12, COL_RUST)
	reset_btn.pressed.connect(_on_reset_keybinds)
	foot.add_child(reset_btn)


func _style_pixel_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.14, 0.16, 0.17, 0.95)
	track.border_color = Color(0.45, 0.48, 0.47, 0.72)
	track.set_border_width_all(2)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	track.anti_aliasing = false

	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_AMBER
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	fill.anti_aliasing = false

	slider.add_theme_stylebox_override(&"slider", track)
	slider.add_theme_stylebox_override(&"grabber_area", fill)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", fill)


func _select_tab(idx: int) -> void:
	cancel_capture()
	_active_tab = idx
	_audio_box.visible = (idx == 0)
	_display_box.visible = (idx == 1)
	_controls_box.visible = (idx == 2)
	var btns: Array[Button] = [_tab_audio_btn, _tab_display_btn, _tab_controls_btn]
	for i in range(btns.size()):
		var b := btns[i]
		if i == idx:
			b.modulate = Color(1.0, 0.96, 0.85, 1.0)
		else:
			b.modulate = Color(0.68, 0.70, 0.70, 0.88)


func _sync_from_settings() -> void:
	_set_slider_silent("master", GameSettings.master_volume)
	_set_slider_silent("music", GameSettings.music_volume)
	_set_slider_silent("weapons", GameSettings.weapons_volume)
	_set_slider_silent("foley", GameSettings.foley_volume)
	_set_slider_silent("world", GameSettings.world_volume)
	_set_slider_silent("ambience", GameSettings.ambience_volume)

	_mode_option.selected = clampi(GameSettings.window_mode, 0, 2)
	var best_res_idx := 2
	for i in range(GameSettings.RESOLUTIONS.size()):
		if GameSettings.RESOLUTIONS[i] == GameSettings.screen_resolution:
			best_res_idx = i
			break
	_res_option.selected = best_res_idx
	_res_option.disabled = (GameSettings.window_mode != 2)
	if _gfx_option != null:
		_gfx_option.selected = clampi(GameSettings.graphics_mode, 0, 2)
	if _vsync_option != null:
		_vsync_option.selected = 0 if GameSettings.vsync_enabled else 1
	if _perf_hud_option != null:
		_perf_hud_option.selected = 1 if GameSettings.show_perf_overlay else 0
	if _speed_fx_slider != null:
		_speed_fx_slider.set_value_no_signal(GameSettings.speed_fx_scale)
	if _speed_fx_label != null:
		_speed_fx_label.text = "%d%%" % int(roundf(GameSettings.speed_fx_scale * 100.0))

	_sens_slider.set_value_no_signal(GameSettings.mouse_sensitivity)
	_sens_label.text = "%.2f" % (GameSettings.mouse_sensitivity * 1000.0)

	for act in _rebind_buttons.keys():
		var b := _rebind_buttons[act] as Button
		b.text = GameSettings.get_action_bind_label(act)


func _set_slider_silent(key: String, val: float) -> void:
	if _sliders.has(key):
		var s := _sliders[key] as HSlider
		s.set_value_no_signal(val)
	if _slider_labels.has(key):
		var l := _slider_labels[key] as Label
		l.text = "%d%%" % int(roundf(val * 100.0))


func _on_volume_changed(val: float, key: String) -> void:
	match key:
		"master":
			GameSettings.master_volume = val
		"music":
			GameSettings.music_volume = val
		"weapons":
			GameSettings.weapons_volume = val
		"foley":
			GameSettings.foley_volume = val
		"world":
			GameSettings.world_volume = val
		"ambience":
			GameSettings.ambience_volume = val
	if _slider_labels.has(key):
		(_slider_labels[key] as Label).text = "%d%%" % int(roundf(val * 100.0))
	GameSettings.apply_audio_volumes()
	GameSettings.save_settings()
	_set_status("AUDIO UPDATED", COL_SLATE)


func _on_display_option_changed(_idx: int) -> void:
	var prev_mode := GameSettings.window_mode
	GameSettings.window_mode = _mode_option.selected
	var r_idx := clampi(_res_option.selected, 0, GameSettings.RESOLUTIONS.size() - 1)
	GameSettings.screen_resolution = GameSettings.RESOLUTIONS[r_idx]
	if GameSettings.window_mode == 2 and prev_mode != 2:
		var safe := GameSettings.get_safe_windowed_resolution(GameSettings.screen_resolution)
		if safe != GameSettings.screen_resolution:
			GameSettings.screen_resolution = safe
			for i in range(GameSettings.RESOLUTIONS.size()):
				if GameSettings.RESOLUTIONS[i] == safe:
					_res_option.selected = i
					break
	_res_option.disabled = (GameSettings.window_mode != 2)
	GameSettings.apply_display_settings()
	GameSettings.save_settings()
	_set_status("DISPLAY APPLIED & SAVED", COL_SLATE)


func _on_sens_changed(val: float) -> void:
	GameSettings.mouse_sensitivity = val
	_sens_label.text = "%.2f" % (val * 1000.0)
	GameSettings.apply_player_settings()
	GameSettings.save_settings()
	_set_status("SENSITIVITY SAVED", COL_SLATE)


func _on_graphics_option_changed(idx: int) -> void:
	GameSettings.set_graphics_mode(idx, false)
	_set_status("GRAPHICS: %s" % GameSettings.get_graphics_mode_label(idx), COL_AMBER)


func _on_vsync_option_changed(idx: int) -> void:
	GameSettings.vsync_enabled = (idx == 0)
	GameSettings.apply_display_settings()
	GameSettings.save_settings()
	_set_status("VSYNC: %s" % ("ON" if GameSettings.vsync_enabled else "OFF (UNCAPPED)"), COL_SLATE)


func _on_perf_hud_option_changed(idx: int) -> void:
	GameSettings.show_perf_overlay = (idx == 1)
	GameSettings.save_settings()
	GameSettings.apply_graphics_settings()
	_set_status("FPS COUNTER: %s" % ("ON" if idx == 1 else "OFF"), COL_SLATE)


func _on_speed_fx_changed(val: float) -> void:
	GameSettings.speed_fx_scale = clampf(val, 0.0, 1.0)
	if _speed_fx_label != null:
		_speed_fx_label.text = "%d%%" % int(roundf(GameSettings.speed_fx_scale * 100.0))
	GameSettings.save_settings()
	_set_status("SPEED EDGE FX: %d%%" % int(roundf(GameSettings.speed_fx_scale * 100.0)), COL_SLATE)


func _on_rebind_clicked(act: String) -> void:
	if not _listening_action.is_empty():
		cancel_capture()
	_listening_action = act
	var b := _rebind_buttons[act] as Button
	b.text = "[ PRESS KEY ]"
	_set_status("PRESS ANY KEY OR MOUSE BUTTON (ESC TO CANCEL)", COL_AMBER)


func _on_reset_keybinds() -> void:
	cancel_capture()
	GameSettings.reset_keybinds_to_default()
	_sync_from_settings()
	_set_status("KEYBINDS RESET TO DEFAULT", COL_AMBER)


func _input(event: InputEvent) -> void:
	if not visible or _listening_action.is_empty():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_ESCAPE:
			cancel_capture()
			return
		var new_ev := InputEventKey.new()
		new_ev.physical_keycode = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		_commit_rebind(new_ev)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return
		get_viewport().set_input_as_handled()
		var new_mb := InputEventMouseButton.new()
		new_mb.button_index = mb.button_index
		_commit_rebind(new_mb)


func _commit_rebind(ev: InputEvent) -> void:
	var act := _listening_action
	_listening_action = ""
	GameSettings.set_action_bind(act, ev)
	if _rebind_buttons.has(act):
		(_rebind_buttons[act] as Button).text = GameSettings.get_action_bind_label(act)
	GameSettings.play_ui_click(1.12)
	_set_status("REBOUND %s -> %s" % [act.to_upper(), GameSettings.get_action_bind_label(act)], COL_SLATE)


func _set_status(msg: String, col: Color) -> void:
	if _status_label != null:
		_status_label.text = msg
		_status_label.add_theme_color_override(&"font_color", col)


func _on_back_pressed() -> void:
	cancel_capture()
	GameSettings.save_settings()
	back_pressed.emit()
