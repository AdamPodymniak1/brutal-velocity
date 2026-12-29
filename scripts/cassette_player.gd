class_name CassettePlayer
extends CanvasLayer


const RES_TRACK_DIR := "res://assets/audio/cassette"
const USER_TRACK_DIR := "user://cassette_tracks"

const NOTICE := "CASSETTE PLAYER WORKS IN SPEEDRUN MODE ONLY"
const WIND_SEC := 0.24
const MUSIC_DB := -7.0
const KNOWN := {
	"01_gosprom_mehanica": ["GOSPROM", "MEHANICA"],
	"02_gosprom_molchanie": ["GOSPROM", "MOLCHANIE"],
	"03_allmyfaults_gesenktes_haupt": ["ALL:MY:FAULTS", "GESENKTES HAUPT"],
	"04_intouch_heaven_in_your_mouth": ["INTOUCH", "HEAVEN IN YOUR MOUTH"],
}

var _player: PlayerController
var _is_open: bool = false
var _tracks: Array[Dictionary] = []
var _mode: String = "none"
var _active_track_idx: int = -1
var _last_random_idx: int = -1
var _cursor_idx: int = 0

var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _s_open: AudioStream
var _s_play: AudioStream

var _view: CassetteDeckView
var _wind: float = 0.0
var _wind_way: float = 0.0


func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio()
	_view = CassetteDeckView.new()
	add_child(_view)
	_view.door_moved.connect(_on_door_moved)
	_view.tape_taken.connect(_on_tape_taken)
	_view.tape_ready.connect(_on_tape_ready)
	_scan_tracks()
	_refresh_view()
	_pick_up_tape()


func _pick_up_tape() -> void:
	var left := GameSettings.tape_left
	GameSettings.tape_left = {}
	GameSettings.is_restarting = false
	if left.is_empty() or not GameSettings.is_story_speedrun(GameSettings.current_map_id):
		_music_player.stop()
		return
	var idx := -1
	for i in _tracks.size():
		if String(_tracks[i]["id"]) == String(left["track"]):
			idx = i
	_mode = String(left["mode"])
	_active_track_idx = idx
	_last_random_idx = idx
	_cursor_idx = 1 if _mode == "random" else idx + 2
	if idx < 0:
		select_none()
		return
	_view.sit_in(_cursor_idx)
	_view.strip_text = _get_strip_text()
	if not _music_player.playing:
		if _mode == "random":
			_play_next_random_track()
		else:
			_start_track(idx, true)


func _leave_tape() -> void:
	if GameSettings.is_restarting and _mode != "none" and _active_track_idx >= 0 and _wind_way >= 0.0:
		GameSettings.tape_left = {"mode": _mode, "track": _tracks[_active_track_idx]["id"]}
		_music_player.pitch_scale = 1.0
		_music_player.volume_db = MUSIC_DB
		_music_player.finished.disconnect(_on_track_finished)
		return
	GameSettings.tape_left = {}
	_music_player.stop()
	_music_player.stream = null
	_music_player.finished.disconnect(_on_track_finished)


func bind_player(p: PlayerController) -> void:
	_player = p


func is_open() -> bool:
	return _is_open


func is_unlocked_for_current_level() -> bool:
	return _player != null and GameSettings.is_story_speedrun(GameSettings.current_map_id)


func _exit_tree() -> void:
	if _music_player != null and is_instance_valid(_music_player):
		_leave_tape()
	if _player != null and is_instance_valid(_player):
		_player.cassette_open = false


func _setup_audio() -> void:
	if GameSettings.tape_voice == null:
		GameSettings.tape_voice = AudioStreamPlayer.new()
		GameSettings.tape_voice.bus = &"Music"
		GameSettings.tape_voice.volume_db = MUSIC_DB
		GameSettings.tape_voice.process_mode = Node.PROCESS_MODE_ALWAYS
		GameSettings.add_child(GameSettings.tape_voice)
	_music_player = GameSettings.tape_voice
	_music_player.finished.connect(_on_track_finished)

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


func _make_track(path: String, filename: String, is_user: bool) -> Dictionary:
	var base := filename.get_basename()
	var by := ""
	var title := base.replace("_", " ").replace("-", " ").to_upper().strip_edges()
	if KNOWN.has(base):
		by = KNOWN[base][0]
		title = KNOWN[base][1]
	else:
		var halves := base.split(" - ", false, 1)
		if halves.size() == 2:
			by = halves[0].replace("_", " ").to_upper()
			title = halves[1].replace("_", " ").to_upper()
	return {"id": path, "by": by, "name": title, "is_user": is_user}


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
			_tracks.append(_make_track(full, fn, false))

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
			_tracks.append(_make_track(USER_TRACK_DIR + "/" + ufn2, ufn2, true))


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


func _refresh_view() -> void:
	_view.set_tapes(_tracks)
	_view.hint = "[%s/%s] CHANGE TAPE  [%s] CLOSE" % [GameSettings.get_action_bind_label("move_forward"), GameSettings.get_action_bind_label("move_backward"), GameSettings.get_action_bind_label("open_cassette")]
	_view.strip_text = _get_strip_text()


func _get_strip_text() -> String:
	if _mode == "none" or _active_track_idx < 0 or _active_track_idx >= _tracks.size():
		return "MIX TAPE" if _mode == "random" else ""
	var track := _tracks[_active_track_idx]
	return String(track["name"]) if String(track["by"]).is_empty() else "%s - %s" % [track["by"], track["name"]]


func _apply_cursor_selection() -> void:
	if _cursor_idx == 0:
		select_none()
	elif _cursor_idx == 1:
		select_random_mix()
	else:
		select_track(_cursor_idx - 2)


func step_selection(delta_idx: int) -> void:
	var count := _tracks.size() + 2
	_cursor_idx = (_cursor_idx + delta_idx + count) % count
	_apply_cursor_selection()


func select_none() -> void:
	_mode = "none"
	_active_track_idx = -1
	_cursor_idx = 0
	_change_tape()


func select_random_mix() -> void:
	if _tracks.is_empty():
		select_none()
		return
	_mode = "random"
	_active_track_idx = -1
	_cursor_idx = 1
	_change_tape()


func select_track(idx: int) -> void:
	if idx < 0 or idx >= _tracks.size():
		return
	_mode = "track"
	_active_track_idx = idx
	_cursor_idx = 2 + idx
	_change_tape()


func _change_tape() -> void:
	_wind_way = -1.0
	_view.put_in(_cursor_idx)
	_view.strip_text = _get_strip_text()


func _on_door_moved(opening: bool) -> void:
	_play_deck_sfx(_s_open, 1.0 if opening else 0.84)


func _on_tape_taken(_item: int) -> void:
	_music_player.stop()


func _on_tape_ready(item: int) -> void:
	_play_deck_sfx(_s_play, 0.98)
	_wind = 0.0
	_wind_way = 1.0
	if item == CassetteDeckView.MIX:
		_play_next_random_track()
	else:
		_start_track(item - 2, true)


func _start_track(idx: int, looped: bool) -> void:
	if idx < 0 or idx >= _tracks.size():
		return
	_active_track_idx = idx
	_view.strip_text = _get_strip_text()
	var st := _load_track_stream(_tracks[idx], looped)
	if st == null:
		return
	_music_player.stop()
	_music_player.stream = st
	_music_player.play()


func _play_next_random_track() -> void:
	if _tracks.is_empty():
		return
	var pick := randi() % _tracks.size()
	if _tracks.size() > 1 and pick == _last_random_idx:
		pick = (pick + 1 + (randi() % (_tracks.size() - 1))) % _tracks.size()
	_last_random_idx = pick
	_start_track(pick, false)


func _on_track_finished() -> void:
	if _mode == "random" and not _tracks.is_empty() and _view.is_settled():
		_play_next_random_track()


func show_locked_notice() -> void:
	_view.show_notice(NOTICE)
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
		_view.hide_notice()
		_scan_tracks()
		_refresh_view()
		_play_deck_sfx(_s_open, 1.12)
	else:
		_play_deck_sfx(_s_open, 0.86)
	_view.show_deck(_is_open)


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
	var dt := delta / maxf(Engine.time_scale, 0.05)
	_update_wind(dt)
	_view.is_playing = _music_player.playing and _wind_way >= 0.0
	_view.level = _get_level()
	_view.progress = _get_progress()
	_view.advance(dt)


func _update_wind(dt: float) -> void:
	if _wind_way == 0.0:
		return
	_wind = clampf(_wind + _wind_way * dt / WIND_SEC, 0.0, 1.0)
	_music_player.pitch_scale = lerpf(0.35, 1.0, _wind)
	_music_player.volume_db = MUSIC_DB + lerpf(-22.0, 0.0, sqrt(_wind))
	if _wind <= 0.0 and _wind_way < 0.0:
		_music_player.stop()
		_wind_way = 0.0
	elif _wind >= 1.0 and _wind_way > 0.0:
		_music_player.pitch_scale = 1.0
		_music_player.volume_db = MUSIC_DB
		_wind_way = 0.0


func _get_level() -> float:
	if not _music_player.playing:
		return 0.0
	var bus := AudioServer.get_bus_index(&"Music")
	return clampf(db_to_linear(AudioServer.get_bus_peak_volume_left_db(bus, 0)) * 1.6, 0.0, 1.0) if bus >= 0 else 0.0


func _get_progress() -> float:
	if not _music_player.playing or _music_player.stream == null:
		return 0.0
	return clampf(_music_player.get_playback_position() / maxf(_music_player.stream.get_length(), 1.0), 0.0, 1.0)
