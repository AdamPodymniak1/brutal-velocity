class_name CassettePlayer
extends CanvasLayer


const RES_TRACK_DIR := "res://assets/audio/cassette"
const USER_TRACK_DIR := "user://cassette_tracks"

const COL_BONE := Color(0.90, 0.91, 0.88, 0.98)
const COL_MUTED := Color(0.60, 0.63, 0.62, 0.90)
const COL_AMBER := Color(0.86, 0.66, 0.28, 1.0)
const COL_SLATE := Color(0.42, 0.66, 0.66, 1.0)
const COL_RUST := Color(0.84, 0.28, 0.24, 1.0)

var _player: PlayerController
var _is_open: bool = false
var _deck_blend: float = 0.0
var _play_click_dip: float = 0.0
var _clock: float = 0.0

var _tracks: Array[Dictionary] = []
var _mode: String = "none"
var _active_track_idx: int = -1
var _last_random_idx: int = -1
var _cursor_idx: int = 0

var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _s_open: AudioStream
var _s_play: AudioStream

var _tex_idle: Texture2D
var _tex_play: Texture2D
var _deck_sprite: Sprite2D

var _ui_root: Control
var _dim_rect: ColorRect
var _panel: PanelContainer
var _status_label: Label
var _scroll: ScrollContainer
var _track_list_box: VBoxContainer
var _row_panels: Array[PanelContainer] = []
var _row_labels: Array[Label] = []
var _row_base_titles: Array[String] = []
var _lock_toast_timer: float = 0.0
var _lock_toast_panel: PanelContainer
var _lock_toast_label: Label


func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tex_idle = Sprite25DAtlas.load_tex("res://assets/sprites/items/cassette_idle.png")
	_tex_play = Sprite25DAtlas.load_tex("res://assets/sprites/items/cassette_play.png")
	_setup_audio()
	_scan_tracks()
	_build_ui()
	_ui_root.visible = false
	_deck_sprite.visible = false
	_lock_toast_panel.visible = false


func bind_player(p: PlayerController) -> void:
	_player = p


func is_open() -> bool:
	return _is_open


func is_unlocked_for_current_level() -> bool:
	if _player == null:
		return false
	if _player.active_course_id >= 1 and _player.active_course_id <= 3:
		return GameSettings.get_best_time(_player.active_course_id) >= 0.0
	return GameSettings.has_any_course_record()


func _exit_tree() -> void:
	if _music_player != null and is_instance_valid(_music_player):
		_music_player.stop()
		_music_player.stream = null
	if _player != null and is_instance_valid(_player):
		_player.cassette_open = false


func _setup_audio() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = &"Music"
	_music_player.volume_db = -7.0
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player.finished.connect(_on_track_finished)
	add_child(_music_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"Master"
	_sfx_player.volume_db = -3.0
	_sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx_player)

	if ResourceLoader.exists("res://assets/audio/foley/cassette_open.ogg"):
		_s_open = ResourceLoader.load("res://assets/audio/foley/cassette_open.ogg") as AudioStream
	if ResourceLoader.exists("res://assets/audio/foley/cassette_play.ogg"):
		_s_play = ResourceLoader.load("res://assets/audio/foley/cassette_play.ogg") as AudioStream


func _play_deck_sfx(st: AudioStream, pitch: float = 1.0) -> void:
	if _sfx_player == null or st == null:
		return
	_sfx_player.stop()
	_sfx_player.stream = st
	_sfx_player.pitch_scale = pitch
	_sfx_player.play()


func _prettify_track_name(filename: String) -> String:
	var base := filename.get_basename()
	var parts := base.split("_", false)
	if parts.size() >= 2 and parts[0].is_valid_int():
		var num := parts[0]
		var rest := PackedStringArray()
		for i in range(1, parts.size()):
			rest.append(parts[i].to_upper())
		return "%s // %s" % [num, " ".join(rest)]
	return base.replace("_", " ").replace("-", " ").to_upper()


func _scan_tracks() -> void:
	_tracks.clear()
	var known_res: Array[String] = [
		"01_gosprom_mehanica.ogg",
		"02_gosprom_molchanie.ogg",
		"03_allmyfaults_gesenktes_haupt.ogg",
		"04_intouch_heaven_in_your_mouth.ogg",
	]
	var found_res: Array[String] = []
	var d := DirAccess.open(RES_TRACK_DIR)
	if d != null:
		d.list_dir_begin()
		var fn := d.get_next()
		while not fn.is_empty():
			if not d.current_is_dir():
				var clean := fn.replace(".import", "")
				var ext := clean.get_extension().to_lower()
				if ext == "ogg" or ext == "mp3" or ext == "wav":
					if not found_res.has(clean):
						found_res.append(clean)
			fn = d.get_next()
		d.list_dir_end()
	for kf in known_res:
		if not found_res.has(kf) and ResourceLoader.exists(RES_TRACK_DIR + "/" + kf):
			found_res.append(kf)
	found_res.sort()
	for fn in found_res:
		var full := RES_TRACK_DIR + "/" + fn
		if ResourceLoader.exists(full):
			_tracks.append({
				"id": full,
				"title": _prettify_track_name(fn),
				"is_user": false,
			})

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_TRACK_DIR))
	var ud := DirAccess.open(USER_TRACK_DIR)
	if ud != null:
		var user_files: Array[String] = []
		ud.list_dir_begin()
		var ufn := ud.get_next()
		while not ufn.is_empty():
			if not ud.current_is_dir():
				var uext := ufn.get_extension().to_lower()
				if uext == "ogg" or uext == "mp3" or uext == "wav":
					user_files.append(ufn)
			ufn = ud.get_next()
		ud.list_dir_end()
		user_files.sort()
		for ufn2 in user_files:
			_tracks.append({
				"id": USER_TRACK_DIR + "/" + ufn2,
				"title": _prettify_track_name(ufn2),
				"is_user": true,
			})


func _load_track_stream(entry: Dictionary, want_loop: bool) -> AudioStream:
	var path: String = String(entry["id"])
	var st: AudioStream = null
	if bool(entry["is_user"]):
		var ext := path.get_extension().to_lower()
		var abs_p := ProjectSettings.globalize_path(path)
		if ext == "ogg":
			st = AudioStreamOggVorbis.load_from_file(abs_p)
		elif ext == "mp3":
			var f := FileAccess.open(abs_p, FileAccess.READ)
			if f != null:
				var mp3 := AudioStreamMP3.new()
				mp3.data = f.get_buffer(f.get_length())
				f.close()
				st = mp3
		elif ext == "wav":
			st = AudioStreamWAV.load_from_file(abs_p)
	else:
		if ResourceLoader.exists(path):
			st = ResourceLoader.load(path) as AudioStream
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = want_loop
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = want_loop
	return st


func _build_ui() -> void:
	_dim_rect = ColorRect.new()
	_dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_rect.color = Color(0.02, 0.025, 0.03, 0.0)
	_dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim_rect)

	_deck_sprite = Sprite2D.new()
	_deck_sprite.name = "CassetteSprite25D"
	_deck_sprite.centered = true
	_deck_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_deck_sprite.texture = _tex_idle
	_deck_sprite.visible = false
	add_child(_deck_sprite)

	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_right", 56)
	margin.add_theme_constant_override(&"margin_top", 56)
	margin.add_theme_constant_override(&"margin_bottom", 56)
	margin.add_theme_constant_override(&"margin_left", 56)
	_ui_root.add_child(margin)

	var align := HBoxContainer.new()
	align.alignment = BoxContainer.ALIGNMENT_END
	align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(align)

	var vcenter := VBoxContainer.new()
	vcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	vcenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	align.add_child(vcenter)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(460.0, 0.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.055, 0.062, 0.068, 0.94), COL_AMBER, 20))
	vcenter.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override(&"separation", 10)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "ELEKTRONIKA // CASSETTE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	title.add_theme_font_size_override(&"font_size", 17)
	title.add_theme_color_override(&"font_color", COL_BONE)
	hdr.add_child(title)

	var key_badge := Label.new()
	key_badge.text = "[W/S / ARROWS]"
	key_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_badge.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	key_badge.add_theme_font_size_override(&"font_size", 10)
	key_badge.add_theme_color_override(&"font_color", COL_SLATE)
	hdr.add_child(key_badge)

	_status_label = Label.new()
	_status_label.text = "STOPPED // NONE"
	_status_label.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	_status_label.add_theme_font_size_override(&"font_size", 11)
	_status_label.add_theme_color_override(&"font_color", COL_AMBER)
	vbox.add_child(_status_label)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.72)
	vbox.add_child(rule)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0.0, 290.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_scroll)

	_track_list_box = VBoxContainer.new()
	_track_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_track_list_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_list_box.add_theme_constant_override(&"separation", 8)
	_scroll.add_child(_track_list_box)

	var hint := Label.new()
	hint.text = "[W/S / ARROWS] SWITCH TAPE   |   [G / ESC / SPACE] CLOSE"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_override(&"font", GameSettings.get_pixel_font(false))
	hint.add_theme_font_size_override(&"font_size", 9)
	hint.add_theme_color_override(&"font_color", COL_MUTED)
	vbox.add_child(hint)

	_rebuild_track_rows()

	_lock_toast_panel = PanelContainer.new()
	_lock_toast_panel.anchor_left = 0.5
	_lock_toast_panel.anchor_right = 0.5
	_lock_toast_panel.anchor_top = 0.20
	_lock_toast_panel.anchor_bottom = 0.20
	_lock_toast_panel.offset_left = -220.0
	_lock_toast_panel.offset_right = 220.0
	_lock_toast_panel.offset_top = 0.0
	_lock_toast_panel.offset_bottom = 44.0
	_lock_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_toast_panel.add_theme_stylebox_override(&"panel", GameSettings.make_pixel_panel_style(Color(0.07, 0.04, 0.04, 0.92), COL_RUST, 10))
	add_child(_lock_toast_panel)

	_lock_toast_label = Label.new()
	_lock_toast_label.text = "CASSETTE LOCKED — BEAT THIS LEVEL FIRST"
	_lock_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lock_toast_label.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	_lock_toast_label.add_theme_font_size_override(&"font_size", 11)
	_lock_toast_label.add_theme_color_override(&"font_color", COL_BONE)
	_lock_toast_panel.add_child(_lock_toast_label)


func _make_row(title_txt: String) -> void:
	var row_p := PanelContainer.new()
	row_p.custom_minimum_size = Vector2(0.0, 38.0)
	row_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_list_box.add_child(row_p)

	var lbl := Label.new()
	lbl.text = title_txt
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	lbl.add_theme_font_size_override(&"font_size", 11)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_p.add_child(lbl)

	_row_panels.append(row_p)
	_row_labels.append(lbl)
	_row_base_titles.append(title_txt)


func _rebuild_track_rows() -> void:
	for c in _track_list_box.get_children():
		c.queue_free()
	_row_panels.clear()
	_row_labels.clear()
	_row_base_titles.clear()

	_make_row("NONE  (SILENCE)")
	_make_row("RANDOM MIX  (SHUFFLE ALL)")
	for i in range(_tracks.size()):
		_make_row(String(_tracks[i]["title"]))

	var max_idx := maxi(0, _row_panels.size() - 1)
	if _mode == "none":
		_cursor_idx = 0
	elif _mode == "random":
		_cursor_idx = 1
	elif _mode == "track" and _active_track_idx >= 0:
		_cursor_idx = clampi(2 + _active_track_idx, 0, max_idx)
	else:
		_cursor_idx = clampi(_cursor_idx, 0, max_idx)

	_refresh_selection_ui()


func _refresh_selection_ui() -> void:
	if _mode == "random":
		var cur_t := String(_tracks[_active_track_idx]["title"]) if (_active_track_idx >= 0 and _active_track_idx < _tracks.size()) else "---"
		_status_label.text = "RANDOM MIX // " + cur_t
	elif _mode == "track" and _active_track_idx >= 0 and _active_track_idx < _tracks.size():
		_status_label.text = "PLAYING // " + String(_tracks[_active_track_idx]["title"])
	else:
		_status_label.text = "STOPPED // NONE"

	for i in range(_row_panels.size()):
		var selected := (i == _cursor_idx)
		var rp := _row_panels[i]
		var rl := _row_labels[i]
		var accent := COL_RUST if i == 0 else (COL_SLATE if i == 1 else COL_AMBER)
		if selected:
			var sb := GameSettings.make_pixel_panel_style(Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.24, 0.96), accent, 10)
			sb.border_width_left = 6
			rp.add_theme_stylebox_override(&"panel", sb)
			rl.text = "> " + _row_base_titles[i]
			rl.add_theme_color_override(&"font_color", COL_BONE)
		else:
			var sb_u := GameSettings.make_pixel_panel_style(Color(0.08, 0.09, 0.095, 0.88), Color(0.42, 0.44, 0.44, 0.60), 10)
			sb_u.border_width_left = 4
			rp.add_theme_stylebox_override(&"panel", sb_u)
			rl.text = "  " + _row_base_titles[i]
			rl.add_theme_color_override(&"font_color", COL_MUTED)

	if _scroll != null and _cursor_idx >= 0 and _cursor_idx < _row_panels.size():
		var target_y := maxi(0, _cursor_idx * 46 - 92)
		_scroll.scroll_vertical = target_y


func _apply_cursor_selection() -> void:
	if _cursor_idx == 0:
		select_none()
	elif _cursor_idx == 1:
		select_random_mix()
	else:
		select_track(_cursor_idx - 2)


func step_selection(delta_idx: int) -> void:
	var count := _row_panels.size()
	if count <= 0:
		return
	_cursor_idx = (_cursor_idx + delta_idx + count) % count
	_apply_cursor_selection()


func select_none() -> void:
	_mode = "none"
	_active_track_idx = -1
	_cursor_idx = 0
	_play_click_dip = 1.0
	_music_player.stop()
	_play_deck_sfx(_s_open, 0.88)
	_refresh_selection_ui()


func select_random_mix() -> void:
	if _tracks.is_empty():
		select_none()
		return
	_mode = "random"
	_cursor_idx = 1
	_play_click_dip = 1.0
	_play_next_random_track()
	_play_deck_sfx(_s_play, 1.02)
	_refresh_selection_ui()


func select_track(idx: int) -> void:
	if idx < 0 or idx >= _tracks.size():
		return
	_mode = "track"
	_active_track_idx = idx
	_cursor_idx = 2 + idx
	_play_click_dip = 1.0
	var st := _load_track_stream(_tracks[idx], true)
	if st != null:
		_music_player.stop()
		_music_player.stream = st
		_music_player.play()
	_play_deck_sfx(_s_play, 0.98)
	_refresh_selection_ui()


func _play_next_random_track() -> void:
	if _tracks.is_empty():
		return
	var pick := randi() % _tracks.size()
	if _tracks.size() > 1 and pick == _last_random_idx:
		pick = (pick + 1 + (randi() % (_tracks.size() - 1))) % _tracks.size()
	_last_random_idx = pick
	_active_track_idx = pick
	var st := _load_track_stream(_tracks[pick], false)
	if st != null:
		_music_player.stop()
		_music_player.stream = st
		_music_player.play()
	_refresh_selection_ui()


func _on_track_finished() -> void:
	if _mode == "random" and not _tracks.is_empty():
		_play_next_random_track()


func show_locked_notice() -> void:
	_lock_toast_timer = 2.4
	if _player != null and _player.active_course_id >= 1 and _player.active_course_id <= 3:
		_lock_toast_label.text = "CASSETTE LOCKED — BEAT COURSE %d FIRST" % _player.active_course_id
	else:
		_lock_toast_label.text = "CASSETTE LOCKED — BEAT ANY COURSE FIRST"
	_lock_toast_panel.visible = true
	GameSettings.play_ui_click(0.68)


func set_open(open_state: bool) -> void:
	if open_state and not is_unlocked_for_current_level():
		show_locked_notice()
		return
	if _is_open == open_state:
		return
	_is_open = open_state
	if _player != null:
		_player.cassette_open = _is_open
	if _is_open:
		_lock_toast_timer = 0.0
		_lock_toast_panel.visible = false
		_scan_tracks()
		_rebuild_track_rows()
		_ui_root.visible = true
		_play_deck_sfx(_s_open, 1.0)
	else:
		_ui_root.visible = false
		_play_deck_sfx(_s_open, 0.86)


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _player.console_open or _player.is_dead:
		return
	if get_tree().paused:
		return
	if _is_open and (event is InputEventMouseMotion or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var is_g := InputMap.has_action("open_cassette") and event.is_action_pressed("open_cassette")
		if not is_g and not InputMap.has_action("open_cassette"):
			is_g = (ke.keycode == KEY_G)
		if is_g:
			set_open(not _is_open)
			get_viewport().set_input_as_handled()
			return
		if not _is_open:
			return
		if ke.keycode == KEY_ESCAPE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
			set_open(false)
			get_viewport().set_input_as_handled()
			return
		if ke.keycode == KEY_UP or ke.keycode == KEY_W or ke.keycode == KEY_LEFT or ke.keycode == KEY_A or event.is_action_pressed("move_forward") or event.is_action_pressed("move_left"):
			step_selection(-1)
			get_viewport().set_input_as_handled()
			return
		if ke.keycode == KEY_DOWN or ke.keycode == KEY_S or ke.keycode == KEY_RIGHT or ke.keycode == KEY_D or event.is_action_pressed("move_backward") or event.is_action_pressed("move_right"):
			step_selection(1)
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	_clock += real_dt

	if _lock_toast_timer > 0.0:
		_lock_toast_timer = maxf(0.0, _lock_toast_timer - real_dt)
		_lock_toast_panel.modulate.a = clampf(_lock_toast_timer / 0.45, 0.0, 1.0)
		if _lock_toast_timer <= 0.0:
			_lock_toast_panel.visible = false

	var target_b := 1.0 if _is_open else 0.0
	_deck_blend = move_toward(_deck_blend, target_b, real_dt * 4.8)
	if _play_click_dip > 0.0:
		_play_click_dip = maxf(0.0, _play_click_dip - real_dt * 6.0)

	if _dim_rect != null:
		_dim_rect.color.a = 0.44 * _deck_blend

	if _deck_sprite != null:
		if _deck_blend <= 0.005:
			_deck_sprite.visible = false
		else:
			var vp_sz := get_viewport().get_visible_rect().size
			if vp_sz.x > 10.0 and vp_sz.y > 10.0:
				_deck_sprite.visible = true
				var playing_now := (_mode != "none" and _music_player.playing)
				if playing_now:
					_deck_sprite.texture = _tex_play if _tex_play != null else _tex_idle
				else:
					_deck_sprite.texture = _tex_idle
				var e := _deck_blend * _deck_blend * (3.0 - 2.0 * _deck_blend)
				var base_sc := (vp_sz.y / 540.0) * 1.48
				var low_p := Vector2(vp_sz.x * 0.30, vp_sz.y * 1.28)
				var up_p := Vector2(vp_sz.x * 0.32, vp_sz.y * 0.83)
				var sway := Vector2(sin(_clock * 1.9) * 5.0, cos(_clock * 1.4) * 4.0) * e
				var dip := Vector2(0.0, _play_click_dip * 14.0)
				var hum := Vector2(0.0, sin(_clock * 28.0) * 1.2) if playing_now else Vector2.ZERO
				_deck_sprite.position = low_p.lerp(up_p, e) + sway + dip + hum
				_deck_sprite.scale = Vector2.ONE * base_sc
				_deck_sprite.rotation = lerpf(-0.18, 0.0, e) + sin(_clock * 1.3) * 0.015 * e
				_deck_sprite.modulate = Color(1.04, 1.0, 0.94) if playing_now else Color(0.92, 0.94, 0.94)
