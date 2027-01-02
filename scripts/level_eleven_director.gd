class_name LevelElevenDirector
extends LevelSevenDirector


const ELEVENTH_ID := "level11"
const AURORA: Shader = preload("res://shaders/aurora.gdshader")
const SKY_SIZE := Vector2i(1600, 448)
const ARRIVE_SEC := 7.4
const CALM_AIR := Color(0.215, 0.310, 0.385)
const CALM_TOP := Color(0.030, 0.046, 0.086)
const CALM_DEEP := Color(0.190, 0.275, 0.345)
const CALM_RANGE := Vector2(26.0, 1150.0)
const STORM_AIR := Color(0.335, 0.405, 0.455)
const STORM_TOP := Color(0.260, 0.325, 0.375)
const STORM_DEEP := Color(0.210, 0.265, 0.310)
const STORM_RANGE := Vector2(5.0, 122.0)
const GUST_RANGE := Vector2(2.0, 84.0)
const ROOM_AIR := Color(0.205, 0.245, 0.270)
const ROOM_RANGE := Vector2(20.0, 150.0)
const CALM_AMBIENT := Color(0.44, 0.54, 0.63)
const STORM_AMBIENT := Color(0.58, 0.66, 0.72)
const ROOM_AMBIENT := Color(0.56, 0.58, 0.58)
const MOON := Color(0.56, 0.80, 0.80)
const FAR_CALM := 2200.0
const FAR_STORM := 190.0
const FRONT_HUSH := 0.5
const FRONT_ROLL := 1.0
const FRONT_DARK := Vector2(4.4, 10.0)
const FRONT_LAMPS := Vector2(6.8, 10.8)
const FRONT_HITS := 11.6
const FRONT_WAIT := 0.42
const DARK_SPAN := 900.0
const SWALLOW_SEC := 1.3
const BLIND_SEC := 2.4
const BLIND_END := 7.0
const BLIND_AIR := Color(0.46, 0.53, 0.58)
const SAMPLE_FRAMES := 8
const RIDE_TURN := Vector2(0.6, 3.0)
const RIDE_PITCH := 0.10
const RIDE_SPAN := Vector3(12.0, 15.0, 17.0)
const FALL_BELOW := 46.0

@export var shelter_from: PackedVector3Array = PackedVector3Array()
@export var shelter_to: PackedVector3Array = PackedVector3Array()
@export var push_from: PackedVector3Array = PackedVector3Array()
@export var push_to: PackedVector3Array = PackedVector3Array()
@export var push_way: PackedVector3Array = PackedVector3Array()
@export var push_at: PackedFloat32Array = PackedFloat32Array()
@export var floor_from: PackedFloat32Array = PackedFloat32Array()
@export var floor_to: PackedFloat32Array = PackedFloat32Array()
@export var floor_y: PackedFloat32Array = PackedFloat32Array()
@export var chasm_from: PackedVector3Array = PackedVector3Array()
@export var chasm_to: PackedVector3Array = PackedVector3Array()
@export var front_z: float = 0.0
@export var storm_z: float = 0.0

var blizzard: Blizzard
var frost: FrostBite
var clearing: float = 0.0

var _gondola: ArrivalCar
var _estate: Estate
var _wall: StormFront
var _front_t: float = -1.0
var _front_roll: AudioStreamPlayer
var _rolled: bool = false
var _hit: bool = false
var _storm: float = 0.0
var _blind: float = 0.0
var _inside: float = 0.0
var _sheltered: bool = true
var _env: Environment
var _moon: DirectionalLight3D
var _sky: SubViewport
var _sky_mat: ShaderMaterial
var _sky_t: float = 0.0
var _storm_loop: AudioStreamPlayer
var _calm_loop: AudioStreamPlayer
var _aurora_pad: AudioStreamPlayer
var _samples: Node3D
var _sample_left: int = 0
var _flash_seen: int = 0


func get_level_id() -> String:
	return ELEVENTH_ID


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "FROZEN ESTATE"
	_intro_sub.text = "2127 KM FROM THE MINISTRY"
	_finish_sub.text = "FROZEN ESTATE  //  2127 KM FROM THE MINISTRY"


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	allowed_prompts = []
	var scene := get_tree().current_scene
	_gondola = scene.find_child("Arrival", true, false) as ArrivalCar
	_estate = scene.find_child("Estate", true, false) as Estate
	_env = (scene.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	_moon = scene.find_child("SunLight", true, false) as DirectionalLight3D
	_moon.light_color = MOON
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = 90.0
	_moon.rotation_degrees = Vector3(-48.0, 34.0, 0.0)
	blizzard = Blizzard.new()
	blizzard.process_mode = Node.PROCESS_MODE_PAUSABLE
	blizzard.rooms_from = shelter_from
	blizzard.rooms_to = shelter_to
	blizzard.push_from = push_from
	blizzard.push_to = push_to
	blizzard.push_way = push_way
	blizzard.push_at = push_at
	add_child(blizzard)
	blizzard.setup(_player)
	frost = FrostBite.new()
	frost.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(frost)
	frost.setup(_player)
	_player.foe_felled.connect(_on_foe_felled)
	_wall = StormFront.new()
	add_child(_wall)
	_build_sky()
	_dread.speakers = PackedVector3Array()
	_calm_loop = _make_loop("res://assets/audio/bunker/cold_wind.wav")
	_aurora_pad = _make_loop("res://assets/audio/bunker/aurora_pad.wav")
	_storm_loop = _make_loop("res://assets/audio/storm/storm_loop.wav")
	_front_roll = AudioStreamPlayer.new()
	_front_roll.stream = load("res://assets/audio/storm/front_roll.wav")
	_front_roll.bus = &"Ambience"
	_front_roll.volume_db = -4.0
	add_child(_front_roll)
	add_to_group(&"resettable_set_pieces")
	_show_samples.call_deferred()


func _build_sky() -> void:
	_sky = SubViewport.new()
	_sky.size = SKY_SIZE
	_sky.disable_3d = true
	_sky.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := ColorRect.new()
	sheet.size = Vector2(SKY_SIZE)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = AURORA
	sheet.material = _sky_mat
	_sky.add_child(sheet)
	add_child(_sky)
	_haze_mat.set_shader_parameter(&"aurora_map", _sky.get_texture())
	_haze_mat.set_shader_parameter(&"aurora_turn", PI)


func _make_loop(path: String) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.stream = KineticAudio.get_loop(path)
	node.bus = &"Ambience"
	node.volume_db = -80.0
	add_child(node)
	return node


func _begin_sequence() -> void:
	super._begin_sequence()
	if not _speedrun:
		for gate in get_tree().get_nodes_in_group(&"run_finish"):
			gate.queue_free()


func _begin_speedrun() -> void:
	GameSettings.set_upgrade_owned(GameSettings.UPGRADE_SPIKES, true)
	super._begin_speedrun()
	_player.spikes_unlocked = true
	if _gondola != null:
		_gondola.drop_in()


func cancel_intro_for_teleport() -> void:
	GameSettings.set_upgrade_owned(GameSettings.UPGRADE_SPIKES, true)
	super.cancel_intro_for_teleport()
	if _gondola != null:
		_gondola.drop_in()


func light_lamp(_loud: bool = false) -> void:
	pass


func _has_opening() -> bool:
	return _gondola != null


func _start_opening() -> void:
	_player.rotation.y = 0.0
	_player._pitch = 0.05
	_gondola.bring(_player, 1.0, ARRIVE_SEC)


func _is_opening_over() -> bool:
	return _gondola.is_down()


func _update_intro(real_dt: float) -> void:
	_intro_t += real_dt
	var t := _intro_t
	_curtain.color.a = 1.0 - smoothstep(0.3, 1.9, t)
	var shown := smoothstep(1.2, 2.4, t) * (1.0 - smoothstep(ARRIVE_SEC - 1.9, ARRIVE_SEC - 0.5, t))
	_intro_title.modulate.a = shown
	_intro_rule.modulate.a = shown * 0.88
	_intro_sub.modulate.a = shown * smoothstep(1.9, 3.0, t)
	if t < ARRIVE_SEC - 0.3:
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


func _on_foe_felled(is_minor: bool) -> void:
	if not _sheltered and not is_minor:
		frost.warm(FrostBite.KILL_WARMTH)


func reset_set_piece() -> void:
	if _player == null or _front_t < 0.0 or _player.active_respawn.origin.z < front_z:
		return
	_front_t = -1.0
	_rolled = false
	_hit = false
	_storm = 0.0
	_blind = 0.0
	_wall.visible = false
	_front_roll.stop()
	_estate.put_out(-99999.0)
	for lamp: StreetLamp in get_tree().get_nodes_in_group(&"street_lamps"):
		lamp.light_up()


func is_storming() -> bool:
	return _hit


func _skip_front() -> void:
	_front_t = FRONT_HITS + 5.0
	_rolled = true
	_hit = true
	_storm = 1.0
	_wall.visible = false
	_estate.put_out(99999.0)
	for lamp: StreetLamp in get_tree().get_nodes_in_group(&"street_lamps"):
		lamp.burst(false)


func _update_front(delta: float) -> void:
	var at := _player.global_position
	if not _hit and at.z < storm_z:
		_skip_front()
		return
	if _front_t < 0.0:
		if at.z < front_z and not _intro_active:
			_front_t = 0.0
		return
	if _front_t > FRONT_HITS + 4.0:
		return
	_front_t += delta
	var t := _front_t
	if not _rolled and t >= FRONT_ROLL:
		_rolled = true
		_front_roll.play()
	if _hit:
		return
	var left := 1.0 - clampf((t - FRONT_HUSH) / (FRONT_HITS - FRONT_HUSH), 0.0, 1.0)
	_wall.place(Vector3(at.x, at.y, at.z + 20.0), _get_front_gap(left), 1.0 - left)
	var dark := smoothstep(FRONT_DARK.x, FRONT_DARK.y, t)
	_estate.put_out(lerpf(at.z - DARK_SPAN, at.z + 260.0, dark * dark))
	var order := get_tree().get_nodes_in_group(&"street_lamps")
	var low := INF
	var high := -INF
	for lamp: StreetLamp in order:
		low = minf(low, lamp.global_position.z)
		high = maxf(high, lamp.global_position.z)
	var reach := lerpf(low - 1.0, high + 1.0, clampf((t - FRONT_LAMPS.x) / (FRONT_LAMPS.y - FRONT_LAMPS.x), 0.0, 1.0))
	for lamp: StreetLamp in order:
		if t > FRONT_LAMPS.x and lamp.global_position.z <= reach:
			lamp.burst(true)
	_player._shake_trauma = maxf(_player._shake_trauma, 0.20 * smoothstep(5.0, FRONT_HITS, t))
	_blind = smoothstep(FRONT_HITS - SWALLOW_SEC, FRONT_HITS - 0.1, t)
	if t >= FRONT_HITS:
		_hit = true
		_storm = 1.0
		_wall.visible = false
		_player._shake_trauma = maxf(_player._shake_trauma, 0.75)
		KineticAudio.play_flat("gust_01", -8.0, 1.0)
		KineticAudio.play_flat("dread_hit", -12.0, 0.8)


func _get_front_gap(left: float) -> float:
	var f := 1.0 - left
	return 1.0 - smoothstep(0.0, 1.0, maxf(0.0, f - FRONT_WAIT) / (1.0 - FRONT_WAIT)) * 0.999 if f > FRONT_WAIT else 1.0


func is_sheltered(at: Vector3) -> bool:
	for i in shelter_from.size():
		var lo := shelter_from[i]
		var hi := shelter_to[i]
		if at.z < hi.z and at.z > lo.z and at.x > lo.x and at.x < hi.x and at.y > lo.y and at.y < hi.y:
			return true
	return false


func _get_fire(at: Vector3) -> float:
	var best := 0.0
	for fire: CokeBrazier in get_tree().get_nodes_in_group(&"braziers"):
		best = maxf(best, fire.get_warmth(at))
	return best


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	super(delta)
	if _player == null or not is_instance_valid(_player) or frost == null or _player.console_open or _finish_active or _intro_active:
		return
	var at := _player.global_position + Vector3(0.0, 1.0, 0.0)
	_sheltered = is_sheltered(at)
	var bite := lerpf(1.0, 1.5, blizzard.gust)
	if blizzard.in_lee:
		bite = 0.6
	frost.step(delta, _hit and not _sheltered and clearing < 0.5, bite, _get_fire(at) if _hit else 0.0)
	if _hit and blizzard.gust > 0.6:
		for fire: CokeBrazier in get_tree().get_nodes_in_group(&"braziers"):
			if fire.can_go_out and fire.lit and not is_sheltered(fire.global_position + Vector3(0.0, 1.0, 0.0)):
				fire.put_out()


func _process(delta: float) -> void:
	super._process(delta)
	if _player == null or not is_instance_valid(_player) or blizzard == null or get_tree().paused:
		return
	_drop_samples()
	if not _finish_active:
		_update_front(delta)
	_sky_t += delta
	_sky_mat.set_shader_parameter(&"clock", _sky_t)
	_sky_mat.set_shader_parameter(&"power", 0.84 + 0.16 * sin(_sky_t * 0.31) * sin(_sky_t * 0.17 + 1.0))
	_storm = move_toward(_storm, (1.0 - clearing) if _hit else 0.0, delta * (1.5 if _hit and clearing <= 0.0 else 0.6))
	if _hit:
		_blind = move_toward(_blind, 0.0, delta / BLIND_SEC)
	_inside = move_toward(_inside, 1.0 if _sheltered and _hit else 0.0, delta * 2.6)
	blizzard.power = _storm
	blizzard.dread = _inside
	var clear := _storm < 0.97
	_sky.render_target_update_mode = SubViewport.UPDATE_ALWAYS if clear else SubViewport.UPDATE_DISABLED
	_moon.visible = clear
	_moon.light_energy = 0.85 * (1.0 - _storm)
	_player.camera.far = FAR_CALM if clear else FAR_STORM
	_env.ambient_light_color = CALM_AMBIENT.lerp(STORM_AMBIENT, _storm).lerp(ROOM_AMBIENT, _inside)
	_env.ambient_light_energy = lerpf(lerpf(1.15, 1.30, _storm), 1.02, _inside)
	_update_air(delta)


func _update_air(delta: float) -> void:
	for node: AudioStreamPlayer in [_aurora_pad, _calm_loop, _storm_loop]:
		if not node.playing:
			node.play()
	var hush := 1.0 if _front_t < 0.0 or _hit else 0.0
	var quick := 2.0 if hush <= 0.0 else 0.5
	_aurora_pad.volume_linear = move_toward(_aurora_pad.volume_linear, 0.28 * hush * (1.0 - _storm), delta * quick * 0.5)
	_calm_loop.volume_linear = move_toward(_calm_loop.volume_linear, 0.26 * hush * (1.0 - _storm), delta * quick * 0.5)
	var loud := _storm * lerpf(0.30 + 0.16 * blizzard.gust, 0.085 + 0.05 * blizzard.gust, _inside)
	_storm_loop.volume_linear = move_toward(_storm_loop.volume_linear, loud, delta * 0.9)
	_storm_loop.pitch_scale = lerpf(1.0 + 0.10 * blizzard.gust, 0.76, _inside)


func _update_haze(real_dt: float) -> void:
	super._update_haze(real_dt)
	if _haze_mat == null or blizzard == null:
		return
	var s := smoothstep(0.0, 1.0, _storm)
	var g := blizzard.gust * s * (1.0 - _inside)
	var range_now := CALM_RANGE.lerp(STORM_RANGE.lerp(GUST_RANGE, g), sqrt(s)).lerp(ROOM_RANGE, _inside)
	var blind := smoothstep(0.0, 1.0, _blind)
	if blind > 0.0:
		range_now = Vector2(range_now.x * pow(1.0 - blind, 3.0), exp(lerpf(log(range_now.y), log(BLIND_END), blind)))
	_haze_mat.set_shader_parameter(&"fog_color", CALM_AIR.lerp(STORM_AIR, s).lerp(ROOM_AIR, _inside).lerp(BLIND_AIR, blind))
	_haze_mat.set_shader_parameter(&"sky_top_color", CALM_TOP.lerp(STORM_TOP, s).lerp(ROOM_AIR, _inside))
	_haze_mat.set_shader_parameter(&"abyss_color", CALM_DEEP.lerp(STORM_DEEP, s).lerp(ROOM_AIR * 0.5, _inside))
	_haze_mat.set_shader_parameter(&"fog_start", range_now.x)
	_haze_mat.set_shader_parameter(&"fog_end", range_now.y)
	_haze_mat.set_shader_parameter(&"abyss_near", lerpf(190.0, 20.0, s))
	_haze_mat.set_shader_parameter(&"abyss_deep", lerpf(520.0, 84.0, s))
	_haze_mat.set_shader_parameter(&"aurora", (1.0 - s) * (1.0 - blind))
	_haze_mat.set_shader_parameter(&"pitch", 0.0)
	_haze_mat.set_shader_parameter(&"pale", frost.cold * 0.72 if frost != null else 0.0)


func _update_eerie_soundscape(_real_dt: float) -> void:
	if _drone_player == null:
		return
	_drone_player.volume_db = -60.0
	_wind_player.volume_db = -60.0
	if _dread != null:
		_dread.hush = 1.0


func _is_stalked() -> bool:
	return false


func _get_void_y(z: float) -> float:
	var at := _player.global_position.z if _player != null else z
	var x := _player.global_position.x if _player != null else 0.0
	for i in chasm_from.size():
		if x >= chasm_from[i].x and x <= chasm_to[i].x and at >= chasm_from[i].z and at <= chasm_to[i].z:
			return chasm_from[i].y - FALL_BELOW
	var best := -INF
	for i in floor_y.size():
		if at <= floor_from[i] and at >= floor_to[i]:
			best = floor_y[i] if best == -INF else minf(best, floor_y[i])
	return best - FALL_BELOW if best > -INF else -400.0


func start_lift(lift: LiftCar) -> bool:
	if can_start_lift():
		_player.finished_run_valid = _player.course_active and _player.active_course_id == GameSettings.get_story_record_id(ELEVENTH_ID) and not _player.quick_test_active
		_player.grip.reset()
	return super.start_lift(lift)


func _get_ride_span() -> Vector3:
	return RIDE_SPAN


func _unhandled_input(event: InputEvent) -> void:
	if not _finish_active or _speedrun or _finish_shown or _finish_t < RIDE_TURN.y:
		return
	var drag := event as InputEventMouseMotion
	if drag == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_player.rotation.y -= drag.relative.x * _player.mouse_sensitivity
	_player._pitch = clampf(_player._pitch - drag.relative.y * _player.mouse_sensitivity, -1.2, 1.2)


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
	_player.rotation.y = lerp_angle(_rest_start_yaw, 0.0, turn)
	_player._pitch = lerpf(_rest_start_pitch, RIDE_PITCH, turn)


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
