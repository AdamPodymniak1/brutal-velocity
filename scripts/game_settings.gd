extends Node


const SETTINGS_PATH := "user://settings.cfg"
const RECORDS_PATH := "user://records.cfg"
const GHOST_PATH_FMT := "user://ghost_course_%d.bin"
const CUSTOM_LEVELS_PATH := "res://levels/custom_levels.json"

const MAP_LIST: Array[Dictionary] = [
	{
		"id": "tutorial",
		"course_id": -1,
		"name": "TUTORIAL",
		"location_title": "RESIDENTIAL AREA",
		"sector_tag": "2137 KM FROM THE CORE",
		"subtitle": "TRAINING",
		"scene": "res://scenes/maps/tutorial.tscn",
		"is_course": false,
	},
	{
		"id": "course1",
		"course_id": 1,
		"name": "COURSE 1",
		"location_title": "COURSE 1",
		"sector_tag": "",
		"subtitle": "",
		"scene": "res://scenes/maps/course_1.tscn",
		"is_course": true,
	},
	{
		"id": "course2",
		"course_id": 2,
		"name": "COURSE 2",
		"location_title": "COURSE 2",
		"sector_tag": "",
		"subtitle": "",
		"scene": "res://scenes/maps/course_2.tscn",
		"is_course": true,
	},
	{
		"id": "course3",
		"course_id": 3,
		"name": "COURSE 3",
		"location_title": "COURSE 3",
		"sector_tag": "",
		"subtitle": "",
		"scene": "res://scenes/maps/course_3.tscn",
		"is_course": true,
	},
	{
		"id": "sandbox",
		"course_id": 0,
		"name": "SANDBOX",
		"location_title": "SANDBOX",
		"sector_tag": "",
		"subtitle": "",
		"scene": "res://scenes/maps/sandbox.tscn",
		"is_course": false,
	},
]

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const REBIND_ACTIONS: Array[Dictionary] = [
	{"action": "move_forward", "label": "MOVE FORWARD"},
	{"action": "move_backward", "label": "MOVE BACKWARD"},
	{"action": "move_left", "label": "STRAFE LEFT"},
	{"action": "move_right", "label": "STRAFE RIGHT"},
	{"action": "jump", "label": "JUMP / DOUBLE JUMP"},
	{"action": "slide", "label": "SLIDE / SLAM"},
	{"action": "grapple_tether", "label": "GRAPPLE TETHER"},
	{"action": "use_perk", "label": "FIRE / DRAW GUN"},
	{"action": "activate_perk", "label": "USE PERK"},
	{"action": "throw_weapon", "label": "THROW WEAPON"},
	{"action": "melee_kick", "label": "WALL / MELEE KICK"},
	{"action": "perk_next", "label": "NEXT PERK"},
	{"action": "restart", "label": "RESPAWN CHECKPOINT"},
	{"action": "toggle_hud", "label": "TOGGLE HUD"},
	{"action": "toggle_audio", "label": "MUTE AUDIO"},
	{"action": "open_cassette", "label": "CASSETTE PLAYER"},
]

const BASE_BUS_DB: Dictionary = {
	"Master": 0.0,
	"SFX_Weapons": 3.5,
	"SFX_Foley": -5.5,
	"SFX_World": -4.5,
	"Ambience": -6.5,
}

var master_volume: float = 1.0
var weapons_volume: float = 1.0
var foley_volume: float = 1.0
var world_volume: float = 1.0
var ambience_volume: float = 1.0

var window_mode: int = 0
var screen_resolution: Vector2i = Vector2i(1600, 900)
var mouse_sensitivity: float = 0.0022

var ghost_enabled: bool = false
var current_map_id: String = "sandbox"
var best_times: Dictionary = {1: -1.0, 2: -1.0, 3: -1.0}
var custom_maps: Array[Dictionary] = []

var _default_keybinds: Dictionary = {}
var _ui_click_player: AudioStreamPlayer
var _ui_pause_player: AudioStreamPlayer
var _pixel_font_reg: Font
var _pixel_font_bold: Font

signal settings_changed
signal records_changed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_extra_actions()
	_capture_default_keybinds()
	_setup_ui_audio()
	load_custom_levels()
	load_settings()
	load_records()
	apply_display_settings()
	apply_audio_volumes()


func _exit_tree() -> void:
	if _ui_click_player != null and is_instance_valid(_ui_click_player):
		_ui_click_player.stop()
		_ui_click_player.stream = null
	if _ui_pause_player != null and is_instance_valid(_ui_pause_player):
		_ui_pause_player.stop()
		_ui_pause_player.stream = null


func _setup_ui_audio() -> void:
	_ui_click_player = AudioStreamPlayer.new()
	_ui_click_player.bus = &"Master"
	_ui_click_player.volume_db = -8.0
	if ResourceLoader.exists("res://assets/audio/world/ui_click.ogg"):
		_ui_click_player.stream = ResourceLoader.load("res://assets/audio/world/ui_click.ogg") as AudioStream
	add_child(_ui_click_player)

	_ui_pause_player = AudioStreamPlayer.new()
	_ui_pause_player.bus = &"Master"
	_ui_pause_player.volume_db = -6.0
	if ResourceLoader.exists("res://assets/audio/world/ui_pause.ogg"):
		_ui_pause_player.stream = ResourceLoader.load("res://assets/audio/world/ui_pause.ogg") as AudioStream
	add_child(_ui_pause_player)


func play_ui_click(pitch: float = 1.0) -> void:
	if _ui_click_player != null and _ui_click_player.stream != null:
		_ui_click_player.pitch_scale = pitch
		_ui_click_player.play()


func play_ui_pause(opening: bool) -> void:
	if _ui_pause_player != null and _ui_pause_player.stream != null:
		_ui_pause_player.pitch_scale = 0.92 if opening else 1.12
		_ui_pause_player.play()


func get_pixel_font(bold: bool = false) -> Font:
	if bold:
		if _pixel_font_bold == null:
			_pixel_font_bold = _load_crisp_font("res://assets/fonts/Silkscreen-Bold.ttf")
		return _pixel_font_bold
	if _pixel_font_reg == null:
		_pixel_font_reg = _load_crisp_font("res://assets/fonts/Silkscreen-Regular.ttf")
	return _pixel_font_reg


func _load_crisp_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var src := ResourceLoader.load(path) as FontFile
		if src != null:
			var dup := src.duplicate() as FontFile
			dup.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			dup.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			dup.hinting = TextServer.HINTING_NONE
			dup.multichannel_signed_distance_field = false
			return dup
	return ThemeDB.fallback_font


func _ensure_extra_actions() -> void:
	if not InputMap.has_action("open_cassette"):
		InputMap.add_action("open_cassette")
		var ev := InputEventKey.new()
		ev.keycode = KEY_G
		ev.physical_keycode = KEY_G
		InputMap.action_add_event("open_cassette", ev)


func _capture_default_keybinds() -> void:
	_default_keybinds.clear()
	for entry in REBIND_ACTIONS:
		var act: String = entry["action"]
		var list: Array[InputEvent] = []
		if InputMap.has_action(act):
			for ev in InputMap.action_get_events(act):
				list.append(ev.duplicate())
		_default_keybinds[act] = list


func load_custom_levels() -> void:
	custom_maps.clear()
	if not FileAccess.file_exists(CUSTOM_LEVELS_PATH):
		return
	var f := FileAccess.open(CUSTOM_LEVELS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		for item in (parsed as Array):
			if item is Dictionary:
				var d := item as Dictionary
				var scene_p := String(d.get("scene", ""))
				if not scene_p.is_empty() and ResourceLoader.exists(scene_p):
					custom_maps.append(d)


func save_custom_levels() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_LEVELS_PATH.get_base_dir()))
	var f := FileAccess.open(CUSTOM_LEVELS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(custom_maps, "\t"))
	f.close()


func register_custom_level(info: Dictionary) -> void:
	load_custom_levels()
	var mid := String(info.get("id", ""))
	var replaced := false
	for i in range(custom_maps.size()):
		if String(custom_maps[i].get("id", "")) == mid:
			custom_maps[i] = info
			replaced = true
			break
	if not replaced:
		custom_maps.append(info)
	save_custom_levels()
	var cid := int(info.get("course_id", 0))
	if cid >= 1 and not best_times.has(cid):
		best_times[cid] = -1.0
	records_changed.emit()


func get_all_maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in MAP_LIST:
		out.append(m)
	for cm in custom_maps:
		out.append(cm)
	return out


func get_all_course_ids() -> Array[int]:
	var out: Array[int] = [1, 2, 3]
	for cm in custom_maps:
		var cid := int(cm.get("course_id", 0))
		if cid >= 1 and not out.has(cid):
			out.append(cid)
	return out


func get_next_custom_course_id() -> int:
	load_custom_levels()
	var mx := 3
	for cm in custom_maps:
		mx = maxi(mx, int(cm.get("course_id", 0)))
	return mx + 1


func get_map_info(map_id: String) -> Dictionary:
	for m in get_all_maps():
		if String(m["id"]) == map_id:
			return m
	return MAP_LIST[0]


func get_map_info_by_course_id(course_id: int) -> Dictionary:
	for m in get_all_maps():
		if int(m["course_id"]) == course_id:
			return m
	return MAP_LIST[0]


func load_map(map_id: String) -> void:
	var info := get_map_info(map_id)
	current_map_id = String(info["id"])
	get_tree().paused = false
	Engine.time_scale = 1.0
	var scene_path: String = String(info["scene"])
	get_tree().change_scene_to_file(scene_path)


func restart_current_map() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func return_to_main_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func quit_game() -> void:
	save_settings()
	save_records()
	get_tree().quit()


func get_safe_windowed_resolution(desired: Vector2i) -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return desired
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	var max_w := maxi(800, usable.size.x - 24)
	var max_h := maxi(600, usable.size.y - 54)
	if desired.x <= max_w and desired.y <= max_h:
		return desired
	var fallback := Vector2i(1280, 720)
	for res in RESOLUTIONS:
		if res.x <= max_w and res.y <= max_h:
			fallback = res
	return Vector2i(mini(fallback.x, max_w), mini(fallback.y, max_h))


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var win := get_window()
	if win == null:
		return
	if window_mode == 0:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif window_mode == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		var scr := DisplayServer.window_get_current_screen()
		var scr_size := DisplayServer.screen_get_size(scr)
		var scr_pos := DisplayServer.screen_get_position(scr)
		DisplayServer.window_set_size(scr_size)
		DisplayServer.window_set_position(scr_pos)
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_apply_windowed_geometry()
		call_deferred("_apply_windowed_geometry")


func _apply_windowed_geometry() -> void:
	if DisplayServer.get_name() == "headless" or window_mode != 2:
		return
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	var target := get_safe_windowed_resolution(screen_resolution)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, false)
	DisplayServer.window_set_size(target)
	var px := usable.position.x + maxi(8, (usable.size.x - target.x) / 2)
	var py := usable.position.y + maxi(34, (usable.size.y - target.y) / 2)
	DisplayServer.window_set_position(Vector2i(px, py))


func _set_bus_linear(bus_name: String, lin: float) -> void:
	var idx := AudioServer.get_bus_index(StringName(bus_name))
	if idx == -1:
		return
	var clamped := clampf(lin, 0.0, 1.5)
	if clamped <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		var base_db: float = float(BASE_BUS_DB.get(bus_name, 0.0))
		AudioServer.set_bus_volume_db(idx, base_db + linear_to_db(clamped))


func apply_audio_volumes() -> void:
	_set_bus_linear("Master", master_volume)
	_set_bus_linear("SFX_Weapons", weapons_volume)
	_set_bus_linear("SFX_Foley", foley_volume)
	_set_bus_linear("SFX_World", world_volume)
	_set_bus_linear("Ambience", ambience_volume)


func apply_player_settings() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var player := tree.root.find_child("Player", true, false) as PlayerController
	if player != null:
		player.mouse_sensitivity = mouse_sensitivity


func set_action_bind(action_name: String, event: InputEvent) -> void:
	if not InputMap.has_action(action_name):
		return
	InputMap.action_erase_events(action_name)
	InputMap.action_add_event(action_name, event.duplicate())
	save_settings()
	settings_changed.emit()


func reset_keybinds_to_default() -> void:
	for act in _default_keybinds.keys():
		if not InputMap.has_action(act):
			continue
		InputMap.action_erase_events(act)
		var events: Array = _default_keybinds[act]
		for ev in events:
			if ev is InputEvent:
				InputMap.action_add_event(act, (ev as InputEvent).duplicate())
	save_settings()
	settings_changed.emit()


func get_action_bind_label(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "UNBOUND"
	var evs := InputMap.action_get_events(action_name)
	if evs.is_empty():
		return "UNBOUND"
	var ev := evs[0]
	if ev is InputEventKey:
		var ke := ev as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		var txt := OS.get_keycode_string(code).to_upper()
		if txt == "CONTROL":
			return "CTRL"
		if txt == "ESCAPE":
			return "ESC"
		if txt.is_empty():
			return "KEY %d" % code
		return txt
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			MOUSE_BUTTON_XBUTTON1:
				return "MOUSE 4"
			MOUSE_BUTTON_XBUTTON2:
				return "MOUSE 5"
			_:
				return "MOUSE %d" % mb.button_index
	return ev.as_text().to_upper()


func _serialize_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var ke := ev as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		return {"type": "key", "code": code}
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		return {"type": "mouse", "button": mb.button_index}
	return {}


func _deserialize_event(d: Dictionary) -> InputEvent:
	var t: String = String(d.get("type", ""))
	if t == "key":
		var ke := InputEventKey.new()
		ke.physical_keycode = int(d.get("code", 0)) as Key
		return ke
	if t == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = int(d.get("button", 1)) as MouseButton
		return mb
	return null


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "weapons", weapons_volume)
	cfg.set_value("audio", "foley", foley_volume)
	cfg.set_value("audio", "world", world_volume)
	cfg.set_value("audio", "ambience", ambience_volume)

	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "res_w", screen_resolution.x)
	cfg.set_value("display", "res_h", screen_resolution.y)

	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	for entry in REBIND_ACTIONS:
		var act: String = entry["action"]
		if InputMap.has_action(act):
			var arr: Array = []
			for ev in InputMap.action_get_events(act):
				var ser := _serialize_event(ev)
				if not ser.is_empty():
					arr.append(ser)
			cfg.set_value("keybinds", act, arr)

	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		window_mode = 0
		return
	master_volume = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.5)
	weapons_volume = clampf(float(cfg.get_value("audio", "weapons", 1.0)), 0.0, 1.5)
	foley_volume = clampf(float(cfg.get_value("audio", "foley", 1.0)), 0.0, 1.5)
	world_volume = clampf(float(cfg.get_value("audio", "world", 1.0)), 0.0, 1.5)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience", 1.0)), 0.0, 1.5)

	window_mode = clampi(int(cfg.get_value("display", "window_mode", 0)), 0, 2)
	var rw := clampi(int(cfg.get_value("display", "res_w", 1600)), 800, 7680)
	var rh := clampi(int(cfg.get_value("display", "res_h", 900)), 600, 4320)
	screen_resolution = Vector2i(rw, rh)

	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 0.0022)), 0.0004, 0.008)

	if cfg.has_section("keybinds"):
		for entry in REBIND_ACTIONS:
			var act: String = entry["action"]
			if cfg.has_section_key("keybinds", act) and InputMap.has_action(act):
				var arr: Array = cfg.get_value("keybinds", act, [])
				if not arr.is_empty():
					InputMap.action_erase_events(act)
					for item in arr:
						if item is Dictionary:
							var ev := _deserialize_event(item as Dictionary)
							if ev != null:
								InputMap.action_add_event(act, ev)


func load_records() -> void:
	best_times = {}
	for cid in get_all_course_ids():
		best_times[cid] = -1.0
	var cfg := ConfigFile.new()
	if cfg.load(RECORDS_PATH) != OK:
		return
	for cid in get_all_course_ids():
		best_times[cid] = float(cfg.get_value("best_times", "course_%d" % cid, -1.0))


func save_records() -> void:
	var cfg := ConfigFile.new()
	for cid in get_all_course_ids():
		cfg.set_value("best_times", "course_%d" % cid, float(best_times.get(cid, -1.0)))
	cfg.save(RECORDS_PATH)


func get_best_time(course_id: int) -> float:
	return float(best_times.get(course_id, -1.0))


func format_time(sec: float) -> String:
	if sec < 0.0:
		return "--:--.--"
	var mins := int(sec / 60.0)
	var rem := fmod(sec, 60.0)
	return "%02d:%05.2f" % [mins, rem]


func submit_course_time(course_id: int, finish_time: float, ghost_samples: PackedFloat32Array) -> bool:
	if course_id < 1:
		return false
	var prev := get_best_time(course_id)
	var is_new_best := (prev < 0.0 or finish_time < prev)
	if is_new_best:
		best_times[course_id] = finish_time
		save_records()
		if ghost_samples.size() >= 10:
			save_ghost_run(course_id, ghost_samples)
		records_changed.emit()
	return is_new_best


func save_ghost_run(course_id: int, samples: PackedFloat32Array) -> void:
	var path := GHOST_PATH_FMT % course_id
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_var(samples)
	f.close()


func has_ghost_run(course_id: int) -> bool:
	var path := GHOST_PATH_FMT % course_id
	return FileAccess.file_exists(path)


func _delete_ghost_file(course_id: int) -> void:
	var path := GHOST_PATH_FMT % course_id
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func has_any_course_record() -> bool:
	for cid in get_all_course_ids():
		if get_best_time(cid) >= 0.0 or has_ghost_run(cid):
			return true
	return false


func clear_course_record(course_id: int) -> void:
	if course_id < 1:
		return
	best_times[course_id] = -1.0
	_delete_ghost_file(course_id)
	save_records()
	if not has_any_course_record():
		ghost_enabled = false
	records_changed.emit()


func clear_all_course_records() -> void:
	for cid in get_all_course_ids():
		best_times[cid] = -1.0
		_delete_ghost_file(cid)
	ghost_enabled = false
	save_records()
	records_changed.emit()


func load_ghost_run(course_id: int) -> PackedFloat32Array:
	var path := GHOST_PATH_FMT % course_id
	if not FileAccess.file_exists(path):
		return PackedFloat32Array()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedFloat32Array()
	var v: Variant = f.get_var()
	f.close()
	if v is PackedFloat32Array:
		return v as PackedFloat32Array
	return PackedFloat32Array()


func make_pixel_panel_style(bg: Color = Color(0.055, 0.062, 0.068, 0.94), border: Color = Color(0.56, 0.58, 0.56, 0.72), pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


func style_pixel_button(btn: Button, font_size: int = 16, accent: Color = Color(0.84, 0.64, 0.28, 1.0)) -> void:
	btn.add_theme_font_override(&"font", get_pixel_font(true))
	btn.add_theme_font_size_override(&"font_size", font_size)
	btn.add_theme_color_override(&"font_color", Color(0.88, 0.89, 0.86, 0.96))
	btn.add_theme_color_override(&"font_hover_color", Color(0.06, 0.07, 0.07, 1.0))
	btn.add_theme_color_override(&"font_pressed_color", Color(0.06, 0.07, 0.07, 1.0))
	btn.add_theme_color_override(&"font_focus_color", accent)
	btn.add_theme_color_override(&"font_disabled_color", Color(0.42, 0.44, 0.44, 0.65))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.09, 0.095, 0.92)
	normal.border_color = Color(0.46, 0.48, 0.47, 0.75)
	normal.set_border_width_all(2)
	normal.border_width_left = 4
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	normal.anti_aliasing = false

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent
	hover.border_color = Color(0.95, 0.94, 0.90, 1.0)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.18)
	pressed.border_color = Color(0.95, 0.94, 0.90, 1.0)

	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = accent

	btn.add_theme_stylebox_override(&"normal", normal)
	btn.add_theme_stylebox_override(&"hover", hover)
	btn.add_theme_stylebox_override(&"pressed", pressed)
	btn.add_theme_stylebox_override(&"focus", focus)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(func() -> void: play_ui_click(randf_range(0.96, 1.04)))
