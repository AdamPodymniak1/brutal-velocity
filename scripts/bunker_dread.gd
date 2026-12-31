class_name BunkerDread
extends Node


const ICON_TEX: Texture2D = preload("res://assets/sprites/abstract_enemies/9_icon/idle_a.png")
const GLOOM: Shader = preload("res://shaders/gloom_sprite.gdshader")
const FAR := 46.0
const NEAR := 2.4
const TRAIL_STEP := 1.6
const TRAIL_MAX := 60
const SCARE_REST := 38.0
const GLIMPSE: Array[Vector2] = [Vector2(0.0, 0.10), Vector2(0.22, 0.05), Vector2(0.62, 0.16), Vector2(0.92, 0.07)]
const CALLS: Array[String] = ["pa_jingle_01", "pa_jingle_02", "pa_jingle_03", "pa_jingle_04", "pa_open_01", "pa_open_02", "pa_open_03"]
const CALL_DB := 1.0
const CALL_FAR := 150.0
const SCARE: Array[Vector2] = [Vector2(0.0, 0.07), Vector2(0.16, 0.30), Vector2(0.60, 0.08)]

var lamp: BunkerLamp
var glimpse_from: PackedVector3Array = PackedVector3Array()
var glimpse_at: PackedVector3Array = PackedVector3Array()
var speakers: PackedVector3Array = PackedVector3Array()
var hush: float = 0.0

var _player: PlayerController
var _vent: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _trail: Array[Vector3] = []
var _gap: float = FAR
var _step_cd: float = 0.0
var _extra: int = 0
var _was_moving: float = 0.0
var _bang_cd: float = 7.0
var _knock_cd: float = 11.0
var _moan_cd: float = 16.0
var _door_cd: float = 14.0
var _walk_cd: float = 9.0
var _pack_cd: float = 2.0
var _call_cd: float = 30.0
var _last_call: int = 0
var _horns: Array[AudioStreamPlayer3D] = []
var _horn_at: PackedInt32Array = PackedInt32Array([-1, -1])
var _scrape_cd: float = 6.0
var _scare_cd: float = 20.0
var _arenas: Array[WaveArena] = []
var _fight: float = 0.0
var _shade: Sprite3D
var _shade_t: float = -1.0
var _next_glimpse: int = 0


func setup(player: PlayerController) -> void:
	_player = player
	_vent = _make_loop("vent_loop", -24.0)
	_hum = _make_loop("hum_loop", -44.0)
	for n in get_tree().get_nodes_in_group(&"wave_arenas"):
		_arenas.append(n as WaveArena)
	for i in 2:
		var horn := AudioStreamPlayer3D.new()
		horn.bus = KineticAudio.BUS_WORLD
		horn.unit_size = 15.0
		horn.max_distance = CALL_FAR
		horn.attenuation_filter_cutoff_hz = 6500.0
		add_child(horn)
		_horns.append(horn)


func _make_loop(file: String, vol: float) -> AudioStreamPlayer:
	var loop := AudioStreamPlayer.new()
	loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/%s.wav" % file)
	loop.bus = &"Ambience"
	loop.volume_db = vol
	add_child(loop)
	loop.play()
	return loop


func forget() -> void:
	_trail.clear()
	_gap = FAR
	_extra = 0


func _is_fighting() -> bool:
	for arena in _arenas:
		if is_instance_valid(arena) and arena.is_running():
			return true
	return false


func tick(delta: float, awake: bool) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_fight = move_toward(_fight, 1.0 if _is_fighting() else 0.0, delta * 0.7)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var rush := smoothstep(12.0, 30.0, speed)
	var open := 1.0 - hush
	_vent.volume_linear = move_toward(_vent.volume_linear, db_to_linear(lerpf(-17.0, -25.0, _fight) + 3.0 * rush) * open, delta * 0.25)
	_vent.pitch_scale = lerpf(0.92, 1.12, rush)
	_hum.volume_linear = move_toward(_hum.volume_linear, db_to_linear(-33.0) * (1.0 - rush) * open, delta * 0.06)
	_run_shade(delta)
	_run_calls(delta, open)
	if not awake or _player.is_dead:
		_gap = FAR
		return
	_note_trail()
	_check_glimpse()
	_scare_cd -= delta
	if _fight > 0.0:
		_gap = FAR
		_hear_pack(delta)
		return
	_play_far_noises(delta, speed)
	_stalk(delta, speed)


func _note_trail() -> void:
	var at := _player.global_position + Vector3(0.0, 0.3, 0.0)
	if not _trail.is_empty() and _trail[-1].distance_to(at) > 30.0:
		_trail.clear()
	if _trail.is_empty() or _trail[-1].distance_to(at) > TRAIL_STEP:
		_trail.append(at)
		if _trail.size() > TRAIL_MAX:
			_trail.pop_front()


func _get_behind(back: float) -> Vector3:
	var left := back
	var last := _player.global_position + Vector3(0.0, 0.3, 0.0)
	for i in range(_trail.size() - 1, -1, -1):
		var span := last.distance_to(_trail[i])
		if span >= left:
			return last.move_toward(_trail[i], left)
		left -= span
		last = _trail[i]
	return last + _player.global_basis.z * minf(left, 14.0)


func _say(key: String, at: Vector3, vol: float, pitch: float, far: float = 90.0) -> void:
	KineticAudio.play_world_3d(key, at, vol, pitch, 0.05, 9.0, far, KineticAudio.BUS_WORLD)


func _stalk(delta: float, speed: float) -> void:
	_gap = clampf(_gap + (speed * 0.62 - 6.2) * delta, NEAR, FAR)
	if speed > 14.0:
		_bang_cd -= delta
		if _bang_cd <= 0.0:
			_bang_cd = randf_range(2.6, 6.0)
			var side := _player.global_basis.x * (7.0 if randf() < 0.5 else -7.0)
			_say("duct_bang_%02d" % randi_range(1, 3), _get_behind(randf_range(9.0, 20.0)) + side + Vector3(0.0, randf_range(1.0, 5.0), 0.0), 3.0, randf_range(0.8, 1.1))
		_was_moving = 0.0
		_extra = 0
		return
	_step_cd -= delta
	if speed > 3.0:
		_was_moving = minf(_was_moving + delta, 3.0)
		_extra = 3 if _was_moving > 1.6 else 0
	elif _was_moving > 0.0:
		_was_moving = 0.0
		_step_cd = maxf(_step_cd, 0.30)
	if _step_cd <= 0.0 and (speed > 3.0 or _extra > 0):
		if speed <= 3.0:
			_extra -= 1
		_step_cd = 0.44 + 0.10 * float(3 - _extra) + randf() * 0.05
		_say("stalker_step_%02d" % randi_range(1, 4), _get_behind(_gap), lerpf(-2.5, -6.0, _gap / FAR), randf_range(0.9, 1.05), 70.0)
	_scrape_cd -= delta
	if _scrape_cd <= 0.0:
		_scrape_cd = randf_range(7.0, 15.0)
		_say("duct_scratch_%02d" % randi_range(1, 2), _get_behind(maxf(_gap * 0.7, 6.0)) + Vector3(randf_range(-4.0, 4.0), 3.2, 0.0), 0.0, randf_range(0.8, 1.05))
	if _gap < NEAR + 1.6 and _scare_cd <= 0.0:
		_scare_cd = SCARE_REST
		_say("stalker_breath_%02d" % randi_range(1, 2), _get_behind(1.7) + Vector3(0.0, 1.2, 0.0), 2.0, randf_range(0.84, 0.98), 40.0)
		if lamp != null:
			lamp.stutter(SCARE)
		_gap = 24.0


func announce(which: int) -> void:
	if _horns.is_empty() or speakers.is_empty():
		return
	_last_call = which
	_horn_at = PackedInt32Array([-1, -1])
	for horn in _horns:
		horn.stream = load("res://assets/audio/bunker/%s.wav" % CALLS[which])
		horn.volume_linear = 0.0
		horn.play()
	_place_horns(10.0, 1.0)


func _place_horns(delta: float, open: float) -> void:
	var at := _player.global_position
	var best := [-1, -1]
	for i in speakers.size():
		var gap := speakers[i].distance_squared_to(at)
		if best[0] < 0 or gap < speakers[best[0]].distance_squared_to(at):
			best[1] = best[0]
			best[0] = i
		elif best[1] < 0 or gap < speakers[best[1]].distance_squared_to(at):
			best[1] = i
	for i in 2:
		var kept := _horn_at[i] >= 0 and best.has(_horn_at[i])
		if not kept:
			_horns[i].volume_linear = move_toward(_horns[i].volume_linear, 0.0, delta * 7.0)
			if _horns[i].volume_linear > 0.001:
				continue
			_horn_at[i] = best[0] if _horn_at[1 - i] != best[0] else best[1]
			if _horn_at[i] >= 0:
				_horns[i].global_position = speakers[_horn_at[i]]
		_horns[i].volume_linear = move_toward(_horns[i].volume_linear, db_to_linear(CALL_DB - 4.0 * _fight) * open, delta * 7.0)


func _run_calls(delta: float, open: float) -> void:
	if _horns[0].playing:
		_place_horns(delta, open)
		return
	_call_cd -= delta
	if _call_cd > 0.0 or open < 0.9 or _player.is_dead:
		return
	_call_cd = randf_range(20.0, 40.0)
	announce((_last_call + randi_range(1, CALLS.size() - 1)) % CALLS.size())


func _hear_pack(delta: float) -> void:
	_pack_cd -= delta
	if _pack_cd > 0.0:
		return
	_pack_cd = randf_range(1.8, 3.6)
	var near: Array[KineticEnemy] = []
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or e.is_asleep() or not e.is_walker():
			continue
		var gap := e.global_position.distance_to(_player.global_position)
		if gap > 6.0 and gap < 34.0 and not e.can_see_target():
			near.append(e)
	if near.is_empty():
		return
	var foe: KineticEnemy = near.pick_random()
	for i in 3:
		get_tree().create_timer(0.36 * float(i)).timeout.connect(_step_at.bind(foe))


func _step_at(foe: Variant) -> void:
	if is_instance_valid(foe) and (foe as KineticEnemy).is_alive:
		_say("stalker_step_%02d" % randi_range(1, 4), (foe as KineticEnemy).global_position, -1.0, randf_range(0.88, 1.04), 60.0)


func _play_far_noises(delta: float, speed: float) -> void:
	_knock_cd -= delta
	if _knock_cd <= 0.0:
		_knock_cd = randf_range(16.0, 32.0)
		_say("pipe_knock_%02d" % randi_range(1, 2), _around(22.0), 1.0, randf_range(0.8, 1.05))
	_moan_cd -= delta
	if _moan_cd <= 0.0:
		_moan_cd = randf_range(45.0, 80.0)
		_say("metal_moan_%02d" % randi_range(1, 2), _around(38.0), 1.0, randf_range(0.9, 1.04), 130.0)
	_door_cd -= delta
	if _door_cd <= 0.0:
		_door_cd = randf_range(22.0, 48.0)
		_say("far_door_%02d" % randi_range(1, 3), _around(34.0), 3.0, randf_range(0.9, 1.06), 130.0)
	_walk_cd -= delta * (2.0 if speed < 3.0 else 1.0)
	if _walk_cd <= 0.0:
		_walk_cd = randf_range(24.0, 44.0)
		_say("far_steps_%02d" % randi_range(1, 2), _around(17.0) + Vector3(0.0, 4.5, 0.0), 2.0, randf_range(0.94, 1.04), 90.0)


func _around(far: float) -> Vector3:
	var angle := randf() * TAU
	return _player.global_position + Vector3(cos(angle) * far, randf_range(-2.0, far * 0.4), sin(angle) * far)


func _check_glimpse() -> void:
	if _next_glimpse >= glimpse_from.size() or _player.global_position.distance_to(glimpse_from[_next_glimpse]) > 5.0:
		return
	_next_glimpse += 1
	var spot := glimpse_at[_next_glimpse - 1]
	if spot.distance_to(_player.global_position) > 60.0 or lamp == null or not lamp.on:
		return
	if _shade == null:
		_shade = Sprite3D.new()
		_shade.texture = ICON_TEX
		_shade.pixel_size = 3.45 / 146.0
		_shade.offset = Vector2(0.0, ICON_TEX.get_height() * 0.5)
		var mat := ShaderMaterial.new()
		mat.shader = GLOOM
		mat.set_shader_parameter(&"tex", ICON_TEX)
		_shade.material_override = mat
		add_child(_shade)
	_shade.global_position = spot
	_shade.visible = false
	_shade_t = 0.0
	lamp.stutter(GLIMPSE)
	_say("dread_hit", spot, 5.0, 1.0, 120.0)


func _run_shade(delta: float) -> void:
	if _shade_t < 0.0:
		return
	_shade_t += delta
	_shade.visible = _shade_t > 0.08 and _shade_t < 0.66
	if _shade_t > 1.0:
		_shade_t = -1.0
