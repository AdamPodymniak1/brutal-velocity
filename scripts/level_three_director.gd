class_name LevelThreeDirector
extends LevelTwoDirector


const THIRD_ID := "level3"
const RIDE_HEIGHT := 46.0
const RIDE_SEC := 6.2
const COL_GUT := Color(0.085, 0.008, 0.010)
const GUT_RANGE := Vector2(12.0, 74.0)
const GUT_SPEED := 36.0
const GUT_FEET := 2.7
const GUT_SWAY := 1.7
const LEAP := Vector2(37.0, 17.5)
const LEAP_SEC := 1.0
const SLOW_FROM := 0.13
const SLOW_MS := 1700
const CHARGE_PACE := 5.0
const CHARGE_RISE := 0.6
const ROAR_GAPS := Vector2(150.0, 74.0)
const EATEN := "THE CATERPILLAR"
const PIPE_MOUTH := Vector3(0.0, -435.0, -2019.0)
const FALL_AT := 0.45
const GUT_LOOP := "res://assets/audio/flesh/gut_loop_01.wav"
const GUT_LOOP_DB := 6.0

enum Hunt { CALM, CHARGE, INSIDE, OVER }

@export var charge_z: float = -9999.0
@export var hit_s: float = 0.0
@export var past_z: float = -9999.0
@export var charge_stop_s: float = 99999.0

var hunt: int = Hunt.CALM

var _worm: Caterpillar
var _gut: GutTunnel
var _arrival: LiftCar
var _maw: MawAnchor
var _lens: ColorRect
var _lens_mat: ShaderMaterial
var _lens_now: float = 0.0
var _gut_d: float = 0.0
var _roared: int = 0
var _inside_mix: float = 0.0
var _over_t: float = 0.0
var _roar: AudioStreamWAV
var _drip_cd: float = 0.0
var _gut_loop: AudioStreamPlayer
var _splat: ShaderMaterial
var _slumped: bool = false
var _sunk: bool = false
var _wound_spots: Dictionary = {}
var _charge_s: float = 0.0
var _charge_t: float = 0.0
var allowed_prompts: Array[String] = []


func get_level_id() -> String:
	return THIRD_ID


func show_slowmo_prompt(id: String, title: String, body: String, key: String = "", dismiss: String = "", sec: float = 14.0, slow: float = 0.08, once: bool = true) -> void:
	if allowed_prompts.has(id):
		super.show_slowmo_prompt(id, title, body, key, dismiss, sec, slow, once)


func _show_music_tip() -> void:
	pass


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "YOUNG CATERPILLAR"
	_intro_sub.text = "2135 KM FROM THE MINISTRY"
	_intro_title.add_theme_color_override(&"font_color", COL_BONE)
	_finish_sub.text = "YOUNG CATERPILLAR  //  2135 KM FROM THE MINISTRY"
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = load("res://shaders/gore_lens.gdshader")
	_lens_mat.set_shader_parameter(&"skin_tex", load(Caterpillar.DIR + "skin.res"))
	_lens = ColorRect.new()
	_lens.material = _lens_mat
	_lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.visible = false
	_overlay_layer.add_child(_lens)
	_overlay_layer.move_child(_lens, 0)


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	_worm = get_tree().get_first_node_in_group(&"caterpillar") as Caterpillar
	_gut = get_tree().current_scene.find_child("Gut", true, false) as GutTunnel
	_arrival = get_tree().get_first_node_in_group(&"arrival_lift") as LiftCar
	_roar = _build_psx_roar_wav()
	_player.quiet_hints = true
	_player.flow_run = true
	_splat = load("res://materials/blood_splat.tres")
	for pickup in get_tree().current_scene.find_children("*", "", true, false):
		if pickup is PerkPickup:
			(pickup as PerkPickup).silent = true
	var wet := load(GUT_LOOP).duplicate() as AudioStreamWAV
	wet.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wet.loop_begin = 0
	wet.loop_end = int(wet.get_length() * wet.mix_rate)
	_gut_loop = AudioStreamPlayer.new()
	_gut_loop.stream = wet
	_gut_loop.bus = KineticAudio.BUS_WORLD
	_gut_loop.volume_db = -60.0
	add_child(_gut_loop)
	if _worm != null and _worm.get_head() != null:
		_maw = MawAnchor.new()
		_worm.get_head().add_child(_maw)
		_maw.position = Vector3(0.0, 0.0, -7.4)
	add_to_group(&"resettable_set_pieces")


func _begin_sequence() -> void:
	if _player == null:
		return
	if not _has_opening() or _player.quick_test_active or skip_intro_for_quick_test or GameSettings.is_story_speedrun(get_level_id()):
		super._begin_sequence()
		return
	for n in get_tree().get_nodes_in_group(&"speedrun_only"):
		n.queue_free()
	_intro_active = true
	_intro_t = 0.0
	_curtain.visible = true
	_curtain.color = Color(COL_NIGHT, 1.0)
	_intro_holder.visible = true
	_intro_title.modulate.a = 0.0
	_intro_rule.modulate.a = 0.0
	_intro_sub.modulate.a = 0.0
	if _hud_layer != null:
		_hud_layer.visible = false
	_player.single_map_mode = true
	_player.run_untimed = true
	_assign_record_id(GameSettings.get_story_record_id(get_level_id()))
	_player.current_checkpoint = 0
	_player.course_active = false
	_player.course_timer = 0.0
	_player.current_zone = _intro_title.text
	_player.active_respawn = Transform3D(Basis.IDENTITY, landing_point + Vector3(0.0, 0.05, 0.0))
	_player.intro_locked = true
	_player.cutscene_hold_player = true
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player._pitch = 0.0
	_start_opening()
	if _worm != null:
		_worm.driven = true
		_worm.snap_to(_worm.head_s - 120.0)


func _has_opening() -> bool:
	return _arrival != null


func _start_opening() -> void:
	_arrival.bring(_player, RIDE_HEIGHT, RIDE_SEC)


func _is_opening_over() -> bool:
	return _arrival.is_down()


func _begin_speedrun() -> void:
	if _arrival != null:
		_arrival.queue_free()
		_arrival = null
	super._begin_speedrun()


func cancel_intro_for_teleport() -> void:
	_player.refresh_upgrades()
	if _worm != null:
		_worm.driven = false
	if not _intro_active:
		return
	_roof_broken = true
	super.cancel_intro_for_teleport()
	if _arrival != null:
		_arrival.drop_in()
	_player.cutscene_hold_player = false
	_player.course_active = true


func _update_intro(real_dt: float) -> void:
	_intro_t += real_dt
	var t := _intro_t
	_curtain.color.a = 1.0 - smoothstep(1.5, 3.4, t)
	_intro_title.modulate.a = smoothstep(0.35, 0.85, t)
	_intro_rule.modulate.a = _intro_title.modulate.a * 0.88
	_intro_sub.modulate.a = smoothstep(1.1, 1.6, t)
	if _intro_phase == 0 and t >= 0.35:
		_intro_phase = 1
		_play_bahm(SFX_BAHM_1, -12.0)
	if _worm != null:
		var goal := _worm.path.get_lead(_worm.get_progress(landing_point))
		_worm.speed = 0.0 if goal - _worm.head_s < 0.3 else clampf((goal - _worm.head_s) * 1.4, 3.0, 17.0)
		_worm.head_s = minf(_worm.head_s + _worm.speed * real_dt, goal)
	if _intro_phase == 1 and t >= RIDE_SEC - 1.4:
		_intro_phase = 2
		_call_out(-9.0, 0.62)
	if not _is_opening_over():
		return
	_landed = true
	_intro_active = false
	_curtain.visible = false
	var fade := create_tween().set_parallel()
	for part: Control in [_intro_title, _intro_rule, _intro_sub]:
		fade.tween_property(part, "modulate:a", 0.0, 0.8).set_delay(0.9)
	fade.chain().tween_callback(_intro_holder.hide)
	_player.cutscene_hold_player = false
	_player.intro_locked = false
	_player.course_active = true
	_player.course_timer = 0.0
	_player.course_peak_speed = 0.0
	if _worm != null:
		_worm.driven = false
	if _hud_layer != null:
		_hud_layer.visible = true


func _play_flesh(key: String, vol_db: float, pitch: float) -> void:
	if KineticAudio.instance != null and is_instance_valid(KineticAudio.instance):
		KineticAudio.instance.play_2d(key, vol_db, pitch, 0.02, KineticAudio.BUS_WORLD)


func _update_gut_sound(delta: float) -> void:
	var deep := hunt == Hunt.INSIDE and not _player.is_dead
	KineticAudio.inside_flesh = move_toward(KineticAudio.inside_flesh, 1.0 if deep else 0.0, delta * (6.0 if deep else 0.8))
	KineticAudio.mute_steps = KineticAudio.inside_flesh > 0.5
	if not _gut_loop.playing:
		return
	_gut_loop.volume_linear = move_toward(_gut_loop.volume_linear, db_to_linear(GUT_LOOP_DB) if deep else 0.0, delta * (4.0 if deep else 2.6))
	_gut_loop.pitch_scale = lerpf(0.88, 1.16, clampf((_player.velocity.length() - 30.0) / 14.0, 0.0, 1.0))
	if not deep and _gut_loop.volume_linear < 0.002:
		_gut_loop.stop()


func _exit_tree() -> void:
	super._exit_tree()
	KineticAudio.inside_flesh = 0.0
	KineticAudio.mute_steps = false


func _call_out(vol_db: float, pitch: float) -> void:
	if _worm != null:
		_worm.cry(_roar, vol_db, pitch)


func reset_set_piece() -> void:
	if _worm == null or hunt == Hunt.CALM or hunt == Hunt.OVER and _player.active_respawn.origin.z < past_z:
		return
	hunt = Hunt.CALM
	_slumped = false
	_sunk = false
	_let_wound_go()
	_roared = 0
	_over_t = 0.0
	_inside_mix = 0.0
	_worm.driven = false
	_worm.set_body_shown(true)
	_worm.writhe = 0.0
	_worm.curl = 0.0
	_worm.dead = 0.0
	_worm.jaw_goal = 0.0
	_worm.look_at_player = 0.0
	_worm.forget_progress()
	_worm.snap_to(_worm.path.get_lead(_worm.get_progress(_player.active_respawn.origin)))
	_maw.awake = true
	_gut.close()
	for n in get_tree().get_nodes_in_group(&"caterpillar_wound"):
		(n as Node3D).visible = false


func _physics_process(delta: float) -> void:
	if _worm == null or _gut == null or _player == null or not is_instance_valid(_player) or _intro_active:
		return
	match hunt:
		Hunt.CALM:
			if not _player.is_dead and _player.global_position.z < charge_z and _player.global_position.z > past_z:
				hunt = Hunt.CHARGE
				_roared = 0
				_charge_t = 0.0
				_charge_s = maxf(_worm.path.get_lead(_worm.get_progress(_player.global_position)), _worm.head_s)
		Hunt.CHARGE:
			_run_charge(delta)
		Hunt.INSIDE:
			_run_inside(delta)
		Hunt.OVER:
			_run_over(delta)


func _run_charge(delta: float) -> void:
	_worm.driven = true
	if not _player.is_dead:
		_charge_t += delta
		_charge_s = maxf(minf(_charge_s + (CHARGE_PACE + CHARGE_RISE * _charge_t) * delta, charge_stop_s), _worm.path.get_lead(_worm.get_progress(_player.global_position)))
	var step := minf(_charge_s - _worm.head_s, _worm.top_speed * delta)
	_worm.head_s += step
	_worm.speed = step / maxf(delta, 0.0001)
	var head := _worm.get_head().global_transform
	var chest := _player.global_position + Vector3(0.0, 0.9, 0.0)
	var gap := head.origin.distance_to(chest)
	_worm.look_at_player = 0.30
	_worm.jaw_goal = smoothstep(130.0, 58.0, gap)
	if _roared < 2 and gap < ROAR_GAPS[_roared]:
		_roared += 1
		_call_out(4.0, 0.86 if _roared == 1 else 1.05)
		_player._shake_trauma = maxf(_player._shake_trauma, 0.75)
	if _player.is_dead:
		_worm.jaw_goal = 0.0
		return
	if _player.pull_stuck:
		_player.grapple_point = _maw.global_position
	var at := head.affine_inverse() * chest
	if at.z < -13.2 or at.z > 5.0 or Vector2(at.x, at.y).length() > 8.2:
		return
	if _player.wrecking_timer > 0.0:
		_enter_mouth()
	else:
		_worm.jaw = 0.1
		_worm.jaw_goal = 0.0
		_play_flesh("flesh_bite_01", 3.0, 1.12)
		GoreFx.of(self).burst(chest, head.basis.z, 0.7)
		_player._trigger_player_death(EATEN, _player.player_hp, head.origin)


func _enter_mouth() -> void:
	hunt = Hunt.INSIDE
	_maw.awake = false
	_worm.driven = true
	_worm.speed = 0.0
	_worm.look_at_player = 0.0
	var spot := _worm.path.get_frame(_worm.head_s).affine_inverse() * _player.global_position
	_worm.head_s = hit_s
	_player.global_position = _worm.path.get_frame(hit_s) * Vector3(clampf(spot.x, -1.2, 1.2), clampf(spot.y, -GUT_FEET - 0.6, -GUT_FEET + 0.6), spot.z)
	_player.reset_physics_interpolation()
	_worm.writhe = 0.25
	_gut.open()
	_gut_d = 0.0
	_player._release_grapple()
	_player.moves.cancel_move()
	var first := _gut.get_frame_at(0.0)
	_player.velocity = first.basis.z * maxf(_player.velocity.length(), GUT_SPEED + 3.0)
	GoreFx.of(self).burst(_player.global_position + first.basis.z * 5.0, -first.basis.z, 1.2)
	GoreFx.of(self).burst(_player.global_position + first.basis.z * 9.0, first.basis.z, 1.4)
	_lens_now = 1.0
	_player._shake_trauma = 1.0
	_player._hitstop_end_ms = Time.get_ticks_msec() + 90
	_play_flesh("flesh_bite_01", 6.0, 1.0)
	_gut_loop.volume_db = -14.0
	_gut_loop.play()
	_call_out(6.0, 1.35)


func _run_inside(delta: float) -> void:
	if _player.is_dead:
		return
	var feet := _player.global_position
	_gut_d = maxf(_gut_d, _gut.get_depth(feet + Vector3(0.0, 0.9, 0.0)))
	var here := _gut.get_frame_at(_gut_d)
	var ahead := _gut.get_frame_at(_gut_d + 5.0)
	_worm.set_body_shown(_gut_d > _gut.length - 14.0, _gut_d < 0.6)
	_gut.light_at(ahead.origin + ahead.basis.y * 2.4 if _gut_d > 0.6 else feet + here.basis.z * 5.0 + here.basis.y * 3.0)
	_player.wrecking_timer = maxf(_player.wrecking_timer, 1.4)
	var way := here.basis.z
	var off := feet - (here.origin - here.basis.y * GUT_FEET)
	var drift := off.dot(here.basis.x)
	var steer := clampf(_player.velocity.dot(here.basis.x), -9.0, 9.0)
	if absf(drift) > GUT_SWAY:
		steer = -signf(drift) * maxf(-steer * signf(drift), minf((absf(drift) - GUT_SWAY) * 10.0, 14.0))
	var lift := clampf(off.dot(here.basis.y) * -10.0, -14.0, 14.0)
	_player.velocity = way * clampf(_player.velocity.dot(way), GUT_SPEED, 42.0) + here.basis.x * steer + here.basis.y * lift
	_drip_cd -= delta
	if _drip_cd <= 0.0:
		_drip_cd = randf_range(0.2, 0.34)
		var side := randf() * TAU
		var wall := ahead.origin + (ahead.basis.x * cos(side) + ahead.basis.y * sin(side)) * 4.0
		GoreFx.of(self).burst(wall, (ahead.origin - wall).normalized(), 0.34)
	if _gut.smash_organs(feet + Vector3(0.0, 0.9, 0.0), _player.velocity) > 0:
		_play_flesh("organ_pop_%02d" % (randi() % 4 + 1), 4.0, randf_range(0.92, 1.12))
		_player._shake_trauma = maxf(_player._shake_trauma, 0.42)
		_lens_now = minf(_lens_now + 0.08, 1.0)
	_worm.writhe = move_toward(_worm.writhe, 0.8, delta * 0.4)
	_worm.jaw_goal = 0.6 + 0.4 * sin(_elapsed * 17.0)
	if _gut_d > _gut.length - 1.4:
		_burst_out(way)


func _burst_out(way: Vector3) -> void:
	hunt = Hunt.OVER
	_over_t = 0.0
	_gut.let_go()
	_worm.set_body_shown(true)
	var at := _player.global_position + Vector3(0.0, 1.0, 0.0)
	_player.velocity = way * maxf(_player.velocity.dot(way), LEAP.x) + Vector3(0.0, LEAP.y, 0.0)
	for k in 3:
		GoreFx.of(self).burst(at + way * (2.0 + 5.0 * k), way, 1.3 + 0.35 * k)
	GoreFx.of(self).shower(at - way * 1.5, (way + Vector3(0.0, 0.36, 0.0)).normalized())
	_player.start_slow_moment(SLOW_FROM, SLOW_MS)
	_splat.set_shader_parameter(&"amount", 0.0)
	_lens_now = 1.0
	_player._shake_trauma = 1.0
	_play_flesh("flesh_burst_01", 6.0, 1.0)
	_call_out(4.0, 0.72)
	for n in get_tree().get_nodes_in_group(&"caterpillar_wound"):
		(n as Node3D).visible = true


func _run_over(delta: float) -> void:
	_over_t += delta
	if _over_t < LEAP_SEC and not _player.is_on_floor() and not _player.is_dead:
		_player.velocity.z = minf(_player.velocity.z, -LEAP.x)
	_worm.writhe = 1.0 - smoothstep(0.2, 1.8, _over_t)
	_worm.curl = smoothstep(0.35, 1.5, _over_t)
	_worm.dead = smoothstep(0.2, 1.6, _over_t)
	_worm.jaw_goal = lerpf(1.0, 0.45, smoothstep(1.0, 3.0, _over_t))
	_splat.set_shader_parameter(&"amount", smoothstep(0.05, 0.8, _over_t))
	if _over_t > FALL_AT and _worm.fall == null:
		_gut.close()
		_pin_wound()
		_worm.collapse(PIPE_MOUTH)
		_call_out(0.0, 0.46)
	if _worm.fall == null:
		return
	_carry_wound()
	if _over_t > FALL_AT + 0.95 and not _slumped:
		_slumped = true
		_thud(PIPE_MOUTH + Vector3(0.0, -8.0, 14.0), 6.0, 0.52, 0.6)
	if _worm.fall.head_drop > 62.0 and not _sunk:
		_sunk = true
		_thud(PIPE_MOUTH + Vector3(0.0, -40.0, -20.0), 7.0, 0.34, 0.75)


func _thud(at: Vector3, vol_db: float, pitch: float, shake: float) -> void:
	if _finish_active:
		return
	_player._shake_trauma = maxf(_player._shake_trauma, shake)
	KineticAudio.play_world_3d("slam_concrete_02", at, vol_db, pitch, 0.02, 40.0, 220.0, KineticAudio.BUS_WORLD)
	KineticAudio.play_world_3d("flesh_smash_02", at, vol_db, pitch * 1.15, 0.02, 40.0, 220.0, KineticAudio.BUS_WORLD)


func _pin_wound() -> void:
	for n in get_tree().get_nodes_in_group(&"caterpillar_wound"):
		var hole := n as MeshInstance3D
		if hole == null or hole.name != &"Wound":
			continue
		var behind := _worm.get_nearest_behind(hole.global_position, 1.0)
		_wound_spots[hole] = [behind, _worm.get_body_frame(behind).affine_inverse() * hole.global_transform, hole.global_transform]


func _carry_wound() -> void:
	for hole: MeshInstance3D in _wound_spots:
		hole.global_transform = _worm.get_body_frame(_wound_spots[hole][0]) * (_wound_spots[hole][1] as Transform3D)


func _let_wound_go() -> void:
	for hole: MeshInstance3D in _wound_spots:
		hole.global_transform = _wound_spots[hole][2]
	_wound_spots.clear()


func _process(delta: float) -> void:
	super._process(delta)
	if _gut_loop != null and _player != null and is_instance_valid(_player):
		_update_gut_sound(delta)
	_lens_now = maxf(_lens_now - delta * (0.10 if hunt == Hunt.INSIDE else 0.26), 0.55 if hunt == Hunt.INSIDE else 0.0)
	if _finish_active:
		_lens_now = minf(_lens_now, 0.2)
	_lens.visible = _lens_now > 0.01
	if _lens.visible:
		_lens_mat.set_shader_parameter(&"amount", _lens_now)
		_lens_mat.set_shader_parameter(&"slide", _elapsed)


func _update_haze(real_dt: float) -> void:
	super._update_haze(real_dt)
	_inside_mix = move_toward(_inside_mix, 1.0 if hunt == Hunt.INSIDE else 0.0, real_dt * (7.0 if hunt == Hunt.INSIDE else 3.0))
	if _haze_mat == null or _inside_mix <= 0.0:
		return
	_haze_mat.set_shader_parameter(&"fog_color", _haze_now.lerp(COL_GUT, _inside_mix))
	_haze_mat.set_shader_parameter(&"sky_top_color", _haze_now.lerp(COL_GUT, _inside_mix))
	_haze_mat.set_shader_parameter(&"abyss_color", _haze_now.lerp(COL_GUT, _inside_mix))
	_haze_mat.set_shader_parameter(&"fog_start", lerpf(_haze_range.x, GUT_RANGE.x, _inside_mix))
	_haze_mat.set_shader_parameter(&"fog_end", lerpf(_haze_range.y, GUT_RANGE.y, _inside_mix))
