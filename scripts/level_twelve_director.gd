class_name LevelTwelveDirector
extends LevelSevenDirector


const TWELFTH_ID := "level12"
const SKY: Shader = preload("res://shaders/aurora_storm.gdshader")
const SKY_SIZE := Vector2i(1600, 448)
const ARRIVE_SEC := 7.4
const AIR := Color(0.185, 0.275, 0.355)
const TOP := Color(0.022, 0.036, 0.074)
const DEEP := Color(0.150, 0.225, 0.300)
const AIR_RANGE := Vector2(26.0, 1250.0)
const ROOM_AIR := Color(0.190, 0.230, 0.255)
const ROOM_RANGE := Vector2(20.0, 260.0)
const LIT_AIR := Color(0.130, 0.285, 0.300)
const CLEAR_AIR := Color(0.290, 0.300, 0.370)
const CLEAR_TOP := Color(0.016, 0.026, 0.060)
const AMBIENT := Color(0.43, 0.54, 0.64)
const HUNT_AMBIENT := Color(0.40, 0.62, 0.62)
const CLEAR_AMBIENT := Color(0.52, 0.54, 0.64)
const MOON := Color(0.56, 0.80, 0.80)
const SEE_FAR := 2200.0
const FALL_BELOW := 46.0
const RIDE_TURN := Vector2(0.5, 2.2)
const RIDE_PITCH := -0.01
const RIDE_SPAN := Vector3(13.6, 16.6, 19.2)
const GREEN := Color(0.34, 1.0, 0.66)
const ROSE := Color(1.0, 0.38, 0.60)
const SAMPLE_FRAMES := 8

@export var shelter_from: PackedVector3Array = PackedVector3Array()
@export var shelter_to: PackedVector3Array = PackedVector3Array()
@export var floor_from: PackedFloat32Array = PackedFloat32Array()
@export var floor_to: PackedFloat32Array = PackedFloat32Array()
@export var floor_y: PackedFloat32Array = PackedFloat32Array()
@export var chasm_from: PackedVector3Array = PackedVector3Array()
@export var chasm_to: PackedVector3Array = PackedVector3Array()

var _gondola: ArrivalCar
var _chase: AuroraChase
var _boss: AuroraBoss
var _env: Environment
var _moon: DirectionalLight3D
var _sky: SubViewport
var _sky_mat: ShaderMaterial
var _sky_t: float = 0.0
var _power: float = 0.9
var _vortex: float = 0.0
var _unravel: float = 0.0
var _clear: float = 0.0
var _inside: float = 0.0
var _wind: AudioStreamPlayer
var _pad: AudioStreamPlayer
var _glow: OmniLight3D
var _motes: GPUParticles3D
var _samples: Node3D
var _sample_left: int = 0


func get_level_id() -> String:
	return TWELFTH_ID


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "NORTHERN LIGHTS"
	_intro_sub.text = "2126 KM FROM THE MINISTRY"
	_finish_sub.text = "NORTHERN LIGHTS  //  2126 KM FROM THE MINISTRY"


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	allowed_prompts = []
	var scene := get_tree().current_scene
	_gondola = scene.find_child("Arrival", true, false) as ArrivalCar
	_chase = scene.find_child("Aurora_Chase", true, false) as AuroraChase
	_boss = scene.find_child("Aurora_Boss", true, false) as AuroraBoss
	_env = (scene.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	_moon = scene.find_child("SunLight", true, false) as DirectionalLight3D
	_moon.visible = true
	_moon.light_color = MOON
	_moon.light_energy = 0.8
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = 90.0
	_moon.rotation_degrees = Vector3(-48.0, 34.0, 0.0)
	_build_sky()
	_dread.speakers = PackedVector3Array()
	_wind = _make_loop("res://assets/audio/bunker/cold_wind.wav")
	_pad = _make_loop("res://assets/audio/bunker/aurora_pad.wav")
	_glow = OmniLight3D.new()
	_glow.omni_range = 30.0
	_glow.omni_attenuation = 0.8
	_glow.shadow_enabled = false
	_glow.light_energy = 0.0
	add_child(_glow)
	_build_motes()
	_show_samples.call_deferred()


func _build_sky() -> void:
	_sky = SubViewport.new()
	_sky.size = SKY_SIZE
	_sky.disable_3d = true
	_sky.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := ColorRect.new()
	sheet.size = Vector2(SKY_SIZE)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY
	sheet.material = _sky_mat
	_sky.add_child(sheet)
	add_child(_sky)
	_haze_mat.set_shader_parameter(&"aurora_map", _sky.get_texture())
	_haze_mat.set_shader_parameter(&"aurora_turn", PI)


func _build_motes() -> void:
	_motes = GPUParticles3D.new()
	_motes.amount = 420
	_motes.lifetime = 11.0
	_motes.preprocess = 0.0
	_motes.emitting = false
	_motes.local_coords = false
	_motes.visibility_aabb = AABB(Vector3(-60.0, -60.0, -60.0), Vector3(120.0, 120.0, 120.0))
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(38.0, 9.0, 38.0)
	way.direction = Vector3.DOWN
	way.spread = 16.0
	way.initial_velocity_min = 1.3
	way.initial_velocity_max = 2.8
	way.gravity = Vector3.ZERO
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 0.55
	way.turbulence_noise_scale = 3.0
	way.scale_min = 0.5
	way.scale_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(0.0, 0.0, 0.0), Color(0.40, 1.0, 0.72), Color(0.45, 0.70, 0.95), Color(0.0, 0.0, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	way.color_ramp = ramp
	_motes.process_material = way
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	skin.vertex_color_use_as_albedo = true
	skin.render_priority = 10
	quad.material = skin
	_motes.draw_pass_1 = quad
	add_child(_motes)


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


func is_sheltered(at: Vector3) -> bool:
	for i in shelter_from.size():
		var lo := shelter_from[i]
		var hi := shelter_to[i]
		if at.z < hi.z and at.z > lo.z and at.x > lo.x and at.x < hi.x and at.y > lo.y and at.y < hi.y:
			return true
	return false


func _process(delta: float) -> void:
	super._process(delta)
	if _player == null or not is_instance_valid(_player) or _sky_mat == null or get_tree().paused:
		return
	_drop_samples()
	_sky_t += delta
	_inside = move_toward(_inside, 1.0 if is_sheltered(_player.global_position + Vector3.UP) else 0.0, delta * 2.4)
	_move_sky(delta)
	_light_up(delta)
	_player.camera.far = SEE_FAR
	_update_air(delta)


func _move_sky(delta: float) -> void:
	var calm := 0.84 + 0.16 * sin(_sky_t * 0.31) * sin(_sky_t * 0.17 + 1.0)
	var power := calm
	var poured := 0.0
	var spin := 0.0
	if _chase != null:
		poured = _chase.poured
		if _chase.state == AuroraChase.State.CALLED:
			power = lerpf(calm + 0.7 * smoothstep(1.6, 3.2, _chase._called), 0.20, poured)
		elif _chase.state != AuroraChase.State.CALM:
			power = 0.20 + 0.04 * sin(_sky_t * 0.5)
	var passing := -1.0
	if _boss != null:
		if _boss.is_fighting():
			power = 0.55 + 0.16 * sin(_sky_t * 0.9)
			spin = 1.0
		passing = _boss.get_passing()
	if passing >= 0.0:
		power = lerpf(0.55, 1.75, smoothstep(0.0, 2.0, passing))
		spin = 1.0 - smoothstep(0.4, 4.0, passing)
		_unravel = clampf((passing - 2.4) / 14.5, 0.0, 1.0)
	else:
		_unravel = 0.0
	_clear = smoothstep(0.35, 1.0, _unravel)
	_power = move_toward(_power, power, delta * 1.1)
	_vortex = move_toward(_vortex, spin, delta * 0.4)
	_motes.visible = _inside < 0.5
	_motes.emitting = passing > 2.4 and passing < 40.0
	_motes.global_position = _player.global_position + Vector3(0.0, 15.0, 0.0) + Vector3(_player.velocity.x, 0.0, _player.velocity.z) * 1.2
	_sky.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _unravel < 1.0 or _sky_t < 1.0 else SubViewport.UPDATE_DISABLED
	_sky_mat.set_shader_parameter(&"clock", _sky_t)
	_sky_mat.set_shader_parameter(&"power", _power)
	_sky_mat.set_shader_parameter(&"sink", poured * (1.0 - _vortex))
	_sky_mat.set_shader_parameter(&"vortex", _vortex)
	_sky_mat.set_shader_parameter(&"unravel", _unravel)
	_sky_mat.set_shader_parameter(&"dawn", _clear)


func _light_up(delta: float) -> void:
	var at := Vector3.ZERO
	var power := 0.0
	var heat := 0.0
	if _boss != null and _boss.is_shown():
		at = _boss.get_light_at()
		power = 5.5
		heat = _boss.get_heat()
	elif _chase != null and _chase.is_hunting():
		at = _chase.head + Vector3.UP * 1.5
		power = 4.2
		heat = _chase.near
	if power > 0.0:
		_glow.global_position = at
	_glow.light_energy = move_toward(_glow.light_energy, power, delta * 6.0)
	_glow.light_color = GREEN.lerp(ROSE, heat)
	var hunted := 1.0 if power > 0.0 else 0.0
	_env.ambient_light_color = AMBIENT.lerp(HUNT_AMBIENT, hunted * 0.7).lerp(CLEAR_AMBIENT, _clear)
	_env.ambient_light_energy = lerpf(1.12, 1.0, _inside)
	_moon.light_energy = lerpf(0.8, 0.55, _clear)


func _update_air(delta: float) -> void:
	for node: AudioStreamPlayer in [_pad, _wind]:
		if not node.playing:
			node.play()
	var calm := _chase == null or _chase.state == AuroraChase.State.CALM
	var gone := _boss != null and _boss.get_passing() >= 0.0
	_pad.volume_linear = move_toward(_pad.volume_linear, 0.26 if calm else 0.0, delta * 0.2)
	_wind.volume_linear = move_toward(_wind.volume_linear, (0.24 if calm or gone else 0.15) * (1.0 - 0.6 * _inside), delta * 0.2)


func _update_haze(real_dt: float) -> void:
	super._update_haze(real_dt)
	if _haze_mat == null or _sky_mat == null:
		return
	var hunted := 0.0 if _chase == null else _chase.poured * (1.0 - _clear)
	var air := AIR.lerp(LIT_AIR, hunted * 0.55).lerp(CLEAR_AIR, _clear)
	_haze_mat.set_shader_parameter(&"fog_color", air.lerp(ROOM_AIR, _inside * 0.7))
	_haze_mat.set_shader_parameter(&"sky_top_color", TOP.lerp(CLEAR_TOP, _clear))
	_haze_mat.set_shader_parameter(&"abyss_color", DEEP.lerp(CLEAR_AIR * 0.7, _clear))
	var span := AIR_RANGE.lerp(ROOM_RANGE, _inside)
	_haze_mat.set_shader_parameter(&"fog_start", span.x)
	_haze_mat.set_shader_parameter(&"fog_end", span.y)
	_haze_mat.set_shader_parameter(&"abyss_near", 190.0)
	_haze_mat.set_shader_parameter(&"abyss_deep", 520.0)
	_haze_mat.set_shader_parameter(&"aurora", 1.0)
	_haze_mat.set_shader_parameter(&"pitch", 0.0)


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


func can_start_lift() -> bool:
	return super.can_start_lift() and (_boss == null or _boss.get_passing() >= 0.0 or not _boss.is_fighting())


func start_lift(lift: LiftCar) -> bool:
	if can_start_lift():
		_player.finished_run_valid = _player.course_active and _player.active_course_id == GameSettings.get_story_record_id(TWELFTH_ID) and not _player.quick_test_active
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
	var thread := MeshInstance3D.new()
	thread.mesh = AuroraBody.get_sheet()
	var mat := ShaderMaterial.new()
	mat.shader = AuroraBody.SHADER
	thread.material_override = mat
	_samples.add_child(thread)


func _drop_samples() -> void:
	if _samples == null:
		return
	_sample_left -= 1
	if _sample_left <= 0:
		_samples.queue_free()
		_samples = null
