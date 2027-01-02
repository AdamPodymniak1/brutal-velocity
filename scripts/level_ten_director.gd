class_name LevelTenDirector
extends LevelSevenDirector


const TENTH_ID := "level10"
const SPIKE_PROMPT := "l10_spikes"
const LAMP_ON_AT := 1.0
const DOOR_AT := 2.0
const COL_AIR := Color(0.215, 0.310, 0.385)
const COL_ZENITH := Color(0.030, 0.046, 0.086)
const COL_MIST := Color(0.190, 0.275, 0.345)
const AIR_RANGE := Vector2(22.0, 1240.0)
const MIST_RANGE := Vector2(190.0, 520.0)
const CAVE_RANGE := Vector2(18.0, 105.0)
const OUT_FAR := 2600.0
const AMBIENT_OUT := Color(0.44, 0.54, 0.63)
const AMBIENT_POWER := 1.15
const MOON := Color(0.56, 0.80, 0.80)
const MOON_POWER := 0.85
const TITLE_FROM := 0.35
const TITLE_HOLD := 3.2
const RUN_HASTE := 2.6
const COL_COLD := Color(0.135, 0.185, 0.215)
const COLD_RANGE := Vector2(26.0, 210.0)
const COLD_FAR := 420.0
const AMBIENT_COLD := Color(0.56, 0.63, 0.68)
const COLD_POWER := 1.9
const RIDE_TURN := Vector2(0.6, 3.0)
const RIDE_PITCH := 0.05
const RIDE_YAW := 0.0
const RIDE_SPAN := Vector3(9.5, 12.5, 14.5)
const CAVE_SEEN := 13
const SAMPLE_FRAMES := 8
const INDOOR_WIND := 0.10

enum Zone { CAVE, OUT, COLD, HIGH }

@export var exit_z: float = 0.0
@export var zone_from: PackedVector3Array = PackedVector3Array()
@export var zone_to: PackedVector3Array = PackedVector3Array()
@export var zone_kind: PackedInt32Array = PackedInt32Array()
@export var zone_show: PackedInt32Array = PackedInt32Array()
@export var zone_void: PackedFloat32Array = PackedFloat32Array()

var _exit: ExitGate
var _city: Foodhouse
var _far_city: Foodhouse
var _zone: int = -1
var _cold: float = 0.0
var _parts: Dictionary = {}
var _seen: int = -1
var _snow: SnowFall
var _samples: Node3D
var _sample_left: int = 0
var _env: Environment
var _moon: DirectionalLight3D
var _cave_ambient: Color = Color.BLACK
var _cave_power: float = 0.0
var _open: float = 0.0
var _out: float = 0.0
var _lit: bool = false
var _title_t: float = -1.0
var _revealed: bool = false
var _aurora_pad: AudioStreamPlayer
var _gale: AudioStreamPlayer


func get_level_id() -> String:
	return TENTH_ID


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "EMPTIED FOODHOUSE"
	_intro_sub.text = "2128 KM FROM THE MINISTRY"
	_finish_sub.text = "EMPTIED FOODHOUSE  //  2128 KM FROM THE MINISTRY"


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	var scene := get_tree().current_scene
	_exit = scene.find_child("Exit_Gate", true, false) as ExitGate
	_city = scene.find_child("Foodhouse", true, false) as Foodhouse
	_far_city = scene.find_child("Far_City", true, false) as Foodhouse
	_sort_parts(scene.find_child("CustomLevel", true, false))
	_env = (scene.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	_cave_ambient = _env.ambient_light_color
	_cave_power = _env.ambient_light_energy
	_moon = scene.find_child("SunLight", true, false) as DirectionalLight3D
	_moon.visible = false
	_moon.light_color = MOON
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = 90.0
	_moon.rotation_degrees = Vector3(-48.0, 34.0, 0.0)
	_snow = SnowFall.new()
	add_child(_snow)
	_haze_mat.set_shader_parameter(&"aurora_map", _city.get_sky())
	_haze_mat.set_shader_parameter(&"aurora_turn", PI)
	_city.set_awake(false)
	if _far_city != null:
		_far_city.set_awake(false)
	_aurora_pad = _make_loop("aurora_pad")
	_gale = _make_loop("cold_wind")
	_dread.speakers = PackedVector3Array()
	_show_samples.call_deferred()


func _make_loop(key: String) -> AudioStreamPlayer:
	var wav := (load("res://assets/audio/bunker/%s.wav" % key) as AudioStreamWAV).duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	var node := AudioStreamPlayer.new()
	node.stream = wav
	node.bus = &"Ambience"
	node.volume_db = -80.0
	add_child(node)
	return node


func _begin_sequence() -> void:
	super._begin_sequence()
	if not _speedrun and _intro_active:
		for gate in get_tree().get_nodes_in_group(&"run_finish"):
			gate.queue_free()
	if _intro_active and not get_tree().get_nodes_in_group(&"spike_gifts").is_empty():
		_player.spikes_unlocked = false


func _begin_speedrun() -> void:
	GameSettings.set_upgrade_owned(GameSettings.UPGRADE_SPIKES, true)
	super._begin_speedrun()
	_player.spikes_unlocked = true
	_exit.haste = RUN_HASTE


func cancel_intro_for_teleport() -> void:
	GameSettings.set_upgrade_owned(GameSettings.UPGRADE_SPIKES, true)
	super.cancel_intro_for_teleport()


func teach_hook() -> void:
	allowed_prompts = [SPIKE_PROMPT]
	show_slowmo_prompt(SPIKE_PROMPT, "SPIKED BOOTS", "RUN ONTO CLIMBING MESH TO WALK UP IT, PRESS [{JUMP}] TO LET GO.", "jump")


func _start_opening() -> void:
	_player.global_position = landing_point + Vector3(0.0, 0.03, 0.0)
	_player.rotation.y = 0.0
	_player._pitch = 0.02


func _update_intro(real_dt: float) -> void:
	_intro_t += real_dt
	var t := _intro_t
	_intro_title.modulate.a = 0.0
	_intro_rule.modulate.a = 0.0
	_intro_sub.modulate.a = 0.0
	_curtain.color.a = 1.0 - smoothstep(0.7, 1.9, t)
	_player.global_position = landing_point + Vector3(0.0, 0.03, 0.0)
	if not _lit and t >= LAMP_ON_AT:
		_lit = true
		_lamp.light(true)
	if t >= DOOR_AT:
		_gate.open()
	if not _is_opening_over():
		return
	_landed = true
	_intro_active = false
	_curtain.visible = false
	_intro_holder.hide()
	_player.cutscene_hold_player = false
	_player.intro_locked = false
	_player.course_active = true
	_player.course_timer = 0.0
	_player.course_peak_speed = 0.0
	if _hud_layer != null:
		_hud_layer.visible = true


func _sort_parts(root: Node) -> void:
	for node in root.get_children():
		if not node.has_meta(&"part") or not node is Node3D:
			continue
		if node is KineticEnemy or node is WaveArena or node is Area3D or node is Light3D or node is Foodhouse:
			continue
		var part: int = node.get_meta(&"part")
		if not _parts.has(part):
			_parts[part] = []
		_parts[part].append(node)


func _show_parts() -> void:
	var now := zone_show[_zone] if _zone >= 0 else CAVE_SEEN
	if now == _seen:
		return
	for part: int in _parts:
		var bit := 1 << part
		if _seen >= 0 and (now & bit) == (_seen & bit):
			continue
		for node in _parts[part]:
			if is_instance_valid(node):
				(node as Node3D).visible = (now & bit) != 0
	_seen = now


func _find_zone() -> void:
	var at := _player.global_position
	if _zone >= 0 and _has_point(_zone, at, 0.6):
		return
	_zone = -1
	for i in zone_kind.size():
		if _has_point(i, at, 0.0):
			_zone = i
			return


func _has_point(i: int, at: Vector3, spare: float) -> bool:
	return AABB(zone_from[i], zone_to[i] - zone_from[i]).grow(spare).has_point(at)


func _get_zone() -> Zone:
	if _zone >= 0:
		return zone_kind[_zone] as Zone
	return Zone.CAVE


func _is_outside() -> bool:
	return _get_zone() in [Zone.OUT, Zone.HIGH]


func _process(delta: float) -> void:
	super._process(delta)
	if _player == null or not is_instance_valid(_player) or _exit == null or get_tree().paused:
		return
	_drop_samples()
	_find_zone()
	_show_parts()
	var kind := _get_zone()
	var goal := 1.0 if kind != Zone.CAVE or _exit.is_opening() else 0.0
	if goal > 0.0 and not _exit.is_opening():
		_exit.open_now()
	_open = move_toward(_open, goal, delta * 0.55)
	_cold = move_toward(_cold, 1.0 if kind == Zone.COLD else 0.0, delta * 2.2)
	_out = move_toward(_out, 1.0 if _is_outside() else 0.0, delta * (0.9 if _cold <= 0.0 else 2.2))
	var sky := goal > 0.0 and kind != Zone.COLD
	_wake(_city, sky and kind != Zone.HIGH)
	_wake(_far_city, kind == Zone.HIGH)
	_moon.visible = sky
	_player.camera.far = OUT_FAR if sky else COLD_FAR if kind == Zone.COLD else VIEW_FAR
	_snow.visible = sky
	_snow.follow(_player.global_position if _is_outside() else Vector3(0.0, _player.global_position.y, exit_z - 26.0), sky)
	_env.ambient_light_color = _cave_ambient.lerp(AMBIENT_OUT, _out).lerp(AMBIENT_COLD, _cold)
	_env.ambient_light_energy = lerpf(lerpf(_cave_power, AMBIENT_POWER, _out), COLD_POWER, _cold)
	_moon.light_energy = MOON_POWER * _open * (1.0 - _cold)
	_update_lamp()
	_update_title(delta)
	_update_air(delta)


func _show_samples() -> void:
	if DisplayServer.get_name() == "headless" or _player == null or _samples != null:
		return
	ImpactFx.of(_player)
	_samples = Node3D.new()
	_samples.position = Vector3(0.0, 0.0, -2.5)
	_samples.scale = Vector3.ONE * 0.001
	_player.camera.add_child(_samples)
	_sample_left = SAMPLE_FRAMES
	var met := {}
	for node in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var foe := node as KineticEnemy
		if foe == null or met.has(foe.enemy_type):
			continue
		met[foe.enemy_type] = true
		for part in foe.find_children("*", "GeometryInstance3D", true, false):
			var copy := part.duplicate(0) as GeometryInstance3D
			for child in copy.get_children():
				copy.remove_child(child)
				child.free()
			copy.visible = true
			copy.transform = Transform3D.IDENTITY
			_samples.add_child(copy)
	var flame := MeshInstance3D.new()
	flame.mesh = CurvyMissile.get_flame()
	_samples.add_child(flame)
	var smoke := RocketSmoke.of(_player)
	for kind: RocketSmoke.Kind in [RocketSmoke.Kind.TRAIL, RocketSmoke.Kind.BLAST, RocketSmoke.Kind.PLAIN]:
		smoke.puff(_samples.global_position, 0.001, kind)


func _drop_samples() -> void:
	if _samples == null:
		return
	_sample_left -= 1
	if _sample_left <= 0:
		_samples.queue_free()
		_samples = null


func _wake(city: Foodhouse, on: bool) -> void:
	if city == null or city.visible == on:
		return
	city.set_awake(on)
	if on:
		_haze_mat.set_shader_parameter(&"aurora_map", city.get_sky())


func _update_lamp() -> void:
	if _lamp == null or _intro_active:
		return
	if (_get_zone() != Zone.CAVE) == _lamp.on:
		if _lamp.on:
			_lamp.put_out()
		else:
			_lamp.light()


func _get_void_y(z: float) -> float:
	if _player == null:
		return super._get_void_y(z)
	_find_zone()
	return zone_void[_zone] if _is_outside() else super._get_void_y(z)


func _update_title(delta: float) -> void:
	if not _revealed and _is_outside() and not _finish_active and not _player.is_dead:
		_revealed = true
		if not _speedrun:
			_title_t = 0.0
			_intro_holder.visible = true
			_intro_holder.modulate.a = 1.0
	if _title_t < 0.0:
		return
	_title_t += delta
	var shown := smoothstep(TITLE_FROM, TITLE_FROM + 1.3, _title_t) * (1.0 - smoothstep(TITLE_FROM + TITLE_HOLD, TITLE_FROM + TITLE_HOLD + 1.4, _title_t))
	if _finish_active:
		shown = minf(shown, 1.0 - smoothstep(0.0, 0.6, _finish_t))
	_intro_title.modulate.a = shown
	_intro_rule.modulate.a = shown * 0.88
	_intro_sub.modulate.a = shown * smoothstep(TITLE_FROM + 0.8, TITLE_FROM + 1.9, _title_t)
	if _title_t > TITLE_FROM + TITLE_HOLD + 1.5:
		_title_t = -1.0
		_intro_holder.hide()


func _update_air(delta: float) -> void:
	for node: AudioStreamPlayer in [_aurora_pad, _gale]:
		if _open > 0.0 and not node.playing:
			node.play()
		elif _open <= 0.0 and node.playing:
			node.stop()
	var near := clampf(1.0 - (_player.global_position.z - exit_z) / 26.0, 0.0, 1.0)
	var full := _open * lerpf(0.30, 1.0, maxf(near * 0.5, _out)) * (1.0 - 0.78 * _cold)
	_aurora_pad.volume_linear = move_toward(_aurora_pad.volume_linear, 0.30 * full * lerpf(0.4, 1.0, _out), delta * 0.22)
	_gale.volume_linear = move_toward(_gale.volume_linear, lerpf(0.34 * full, INDOOR_WIND, _cold), delta * 0.40)
	_gale.pitch_scale = lerpf(1.0, 0.72, _cold)


func _update_haze(real_dt: float) -> void:
	super._update_haze(real_dt)
	if _haze_mat == null or _open <= 0.0:
		return
	var k := smoothstep(0.0, 1.0, _open)
	if _cold > 0.0:
		_chill(k)
		return
	_haze_mat.set_shader_parameter(&"fog_color", _haze_now.lerp(COL_AIR, k))
	_haze_mat.set_shader_parameter(&"sky_top_color", (_haze_now * 0.7).lerp(COL_ZENITH, k))
	_haze_mat.set_shader_parameter(&"abyss_color", (_haze_now * 0.35).lerp(COL_MIST, k))
	_haze_mat.set_shader_parameter(&"fog_start", lerpf(_haze_range.x, AIR_RANGE.x, k))
	_haze_mat.set_shader_parameter(&"fog_end", lerpf(_haze_range.y, AIR_RANGE.y, k * k))
	_haze_mat.set_shader_parameter(&"abyss_near", lerpf(CAVE_RANGE.x, MIST_RANGE.x, k))
	_haze_mat.set_shader_parameter(&"abyss_deep", lerpf(CAVE_RANGE.y, MIST_RANGE.y, k))
	_haze_mat.set_shader_parameter(&"aurora", k)
	_haze_mat.set_shader_parameter(&"pitch", 1.0 - _out)


func _chill(k: float) -> void:
	var c := smoothstep(0.0, 1.0, _cold)
	var near := _haze_now.lerp(COL_AIR, k).lerp(COL_COLD, c)
	_haze_mat.set_shader_parameter(&"fog_color", near)
	_haze_mat.set_shader_parameter(&"sky_top_color", COL_ZENITH.lerp(COL_COLD * 0.7, c))
	_haze_mat.set_shader_parameter(&"abyss_color", COL_MIST.lerp(COL_COLD * 0.35, c))
	_haze_mat.set_shader_parameter(&"fog_start", lerpf(AIR_RANGE.x, COLD_RANGE.x, c))
	_haze_mat.set_shader_parameter(&"fog_end", lerpf(AIR_RANGE.y, COLD_RANGE.y, sqrt(c)))
	_haze_mat.set_shader_parameter(&"abyss_near", lerpf(MIST_RANGE.x, CAVE_RANGE.x, c))
	_haze_mat.set_shader_parameter(&"abyss_deep", lerpf(MIST_RANGE.y, CAVE_RANGE.y, c))
	_haze_mat.set_shader_parameter(&"aurora", 1.0 - c)
	_haze_mat.set_shader_parameter(&"pitch", 1.0 - _out)


func _update_eerie_soundscape(real_dt: float) -> void:
	if _open <= 0.0 or _drone_player == null:
		super._update_eerie_soundscape(real_dt)
		return
	_drone_player.volume_db = lerpf(_drone_player.volume_db, -60.0, clampf(real_dt * 1.4, 0.0, 1.0))
	_wind_player.volume_db = -60.0
	if _dread != null:
		_dread.hush = _open
		_dread.tick(real_dt, false)


func start_lift(lift: LiftCar) -> bool:
	if can_start_lift():
		_player.finished_run_valid = _player.course_active and _player.active_course_id == GameSettings.get_story_record_id(TENTH_ID) and not _player.quick_test_active
	return super.start_lift(lift)


func _is_stalked() -> bool:
	return super._is_stalked() and _open <= 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _finish_active or _speedrun or _finish_shown or _finish_t < RIDE_TURN.y:
		return
	var drag := event as InputEventMouseMotion
	if drag == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_player.rotation.y -= drag.relative.x * _player.mouse_sensitivity
	_player._pitch = clampf(_player._pitch - drag.relative.y * _player.mouse_sensitivity, -1.2, 1.2)


func _get_ride_span() -> Vector3:
	return RIDE_SPAN


func _update_finish(real_dt: float) -> void:
	var look := Vector2(_player.rotation.y, _player._pitch)
	super._update_finish(real_dt)
	if _speedrun:
		return
	if _finish_t > RIDE_TURN.y:
		_player.rotation.y = look.x
		_player._pitch = look.y
		return
	var turn := smoothstep(RIDE_TURN.x, RIDE_TURN.y, _finish_t)
	_player.rotation.y = lerp_angle(_rest_start_yaw, RIDE_YAW, turn)
	_player._pitch = lerpf(_rest_start_pitch, RIDE_PITCH, turn)
