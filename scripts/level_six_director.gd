class_name LevelSixDirector
extends LevelThreeDirector


const SIXTH_ID := "level6"
const COL_FLASH := Color(0.86, 0.80, 0.70)
const COL_BLOOD := Color(0.30, 0.012, 0.010)
const BLAST_SEC := 1.6
const DIVE_SEC := 9.5
const SHATTER_SEC := 0.75
const STEPS_BACK_SEC := 2.7
const GUT_LOOP_LEVEL := 0.12
const BLAST_HUSH := 9.0
const DIVE_HUSH := 4.0
const DIVE_MUFFLE := 0.2
const DIVE_ROOM := 0.35
const HOOK_PROMPT := "l6_hook"
const WRECK_AT := Vector3(0.0, 0.0, 8.0)
const WRECK_HAZE := Vector2(150.0, 460.0)
const SHELTER_AMBIENT := 0.042
const SHELTER_DEEP := 14.0
const SHELTER_HALF := 0.55
const RIDE_FUEL := 9.0
const RIDE_SLACK := 26.0
const RIDE_PAST := 24.0
const RIDE_OVER := 42.0
const RIDE_UNDER := 22.0
const RIDE_COUGH := 0.55
const DEEP_LAYER := 1 << 10
const HULL_WIDE := 120.0
const THROAT_WIDE := 17.0
const MOUTH_AT := 38.0
const THROAT_DEEP := 24.0
const LAUNCH := Vector3(0.0, 5.5, -30.0)
const HOUSE_AWAY := Vector3(34.0, -150.0, -820.0)
const CITY_UNDER := 210.0
const VAULT_TURN := 2.6
const VAULT_REST := 1.5
const EYE_HUM := "res://assets/audio/flesh/wing_hum_loop.wav"
const ROARS: Array[String] = ["res://assets/audio/flesh/old_roar_01.wav", "res://assets/audio/flesh/old_roar_02.wav"]

enum Ending { NONE, BLAST, DIVE, LAUNCHED, WALK, VAULT }

@export var inside_z: float = -1650.0
@export var inside_y: float = -190.0
@export var throat: PackedVector3Array = PackedVector3Array()
@export var brain_z: float = -2620.0
@export var drift_z: float = -60.0
@export var drift_x: float = INF
@export var near_town_z: float = 60.0
@export var hall_spawn: Vector3 = Vector3(0.0, 0.0, -2800.0)
@export var eye_front: Vector3 = Vector3(0.0, 0.0, -2790.0)
@export var crash_head: Vector3 = Vector3(0.0, 0.0, -2790.0)
@export var roar_z: PackedFloat32Array = PackedFloat32Array()

var ending: int = Ending.NONE

var _giant: OldCaterpillar
var _wreck: BurstFace
var _sky: SkyDrift
var _brain: BrainCore
var _vault: VaultDoor
var _house: Node3D
var _house_home: Vector3 = Vector3.ZERO
var _deck_home: float = 0.0
var _panes: Array[EyePane] = []
var _lamps: Dictionary = {}
var _flash: ColorRect
var _end_t: float = 0.0
var _voices: Array[AudioStream] = []
var _next_roar: int = 0
var _rooms: Array[Node3D] = []
var _hull: Array[Node3D] = []
var _was_inside: bool = false
var _cry_cd: float = 14.0
var _last_z: float = INF
var _vault_yaw: float = 0.0
var _shelter_env: Environment
var _shelter_base: Vector3 = Vector3.ONE
var _shelter_now: float = 0.0
var _wound: WoundPlug
var _ride_start: Vector3 = Vector3.ZERO
var _fuel_used: float = 0.0
var _cough: float = 0.0


func get_level_id() -> String:
	return SIXTH_ID


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "OLD CATERPILLAR"
	_intro_sub.text = "2132 KM FROM THE MINISTRY"
	_finish_sub.text = "OLD CATERPILLAR  //  2132 KM FROM THE MINISTRY"
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	_overlay_layer.add_child(_flash)


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	var home := get_tree().current_scene
	_giant = get_tree().get_first_node_in_group(&"old_caterpillar") as OldCaterpillar
	_sky = home.find_child("SkyDrift", true, false) as SkyDrift
	_brain = home.find_child("BrainCore", true, false) as BrainCore
	_vault = home.find_child("VaultDoor", true, false) as VaultDoor
	_house = home.find_child("CrashHouse", true, false) as Node3D
	_wound = home.find_child("Wound", true, false) as WoundPlug
	var pad := home.find_child("Mid_Rocket", true, false) as Node3D
	if pad != null:
		_ride_start = pad.global_position
	for n in get_tree().get_nodes_in_group(&"old_inside"):
		_rooms.append(n as Node3D)
	for n in get_tree().get_nodes_in_group(&"old_hull"):
		_hull.append(n as Node3D)
	_wreck = BurstFace.new()
	_wreck.watch = _player
	_wreck.visible = false
	add_child(_wreck)
	_wreck.global_position = hall_spawn + WRECK_AT
	for n in get_tree().get_nodes_in_group(&"eye_panes"):
		_panes.append(n as EyePane)
	_sort_light()
	for path in ROARS:
		_voices.append(load(path))
	if _giant != null:
		_giant.wing_beat.connect(_on_wing_beat)
		_giant.hum(_make_loop(EYE_HUM))
	for n in get_tree().get_nodes_in_group(&"old_breach"):
		(n as Node3D).visible = false
	if _house != null:
		_house_home = _house.position
	if _brain != null:
		_brain.blown.connect(_on_brain_blown)
	if _vault != null:
		_vault.pressed.connect(_on_vault_pressed)
		_vault.shut.connect(_on_vault_shut)
		_vault.armed = false
	_update_rooms(true)


func _sort_light() -> void:
	if _sun_light != null:
		_sun_light.light_cull_mask &= (0xFFFFF ^ DEEP_LAYER)
	for room in _rooms:
		for n in [room] + room.find_children("*", "", true, false):
			if n is VisualInstance3D and not n is Light3D:
				(n as VisualInstance3D).layers = DEEP_LAYER
			elif n is OmniLight3D and (n as Node3D).global_position.z < brain_z + 60.0:
				_lamps[n] = (n as OmniLight3D).light_energy


func _make_loop(path: String) -> AudioStreamWAV:
	var wav := load(path).duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav


func _begin_sequence() -> void:
	super._begin_sequence()
	if _giant != null and _intro_active:
		_giant.driven = true
		_giant.snap_to(_giant.path.get_lead(landing_point.z) - 340.0)


func _begin_speedrun() -> void:
	for n in get_tree().get_nodes_in_group(&"hook_gifts"):
		n.queue_free()
	GameSettings.set_upgrade_owned(GameSettings.UPGRADE_GRAPPLE, true)
	_player.refresh_upgrades()
	_player.grapple_unlocked = true
	_drop_first_checkpoint()
	super._begin_speedrun()
	if _giant != null:
		_giant.driven = false
		_giant.snap_to(_giant.path.get_lead(speedrun_spawn.z))


func _drop_first_checkpoint() -> void:
	_player.total_checkpoints -= 1
	for n in get_tree().current_scene.find_children("*", "Area3D", true, false):
		var gate := n as CheckpointGate
		if gate == null or gate.is_start_gate:
			continue
		if gate.global_position.z > speedrun_spawn.z:
			gate.queue_free()
			continue
		gate.checkpoint_index -= 1
		gate.total_checkpoints = _player.total_checkpoints


func _update_intro(real_dt: float) -> void:
	super._update_intro(real_dt)
	if _giant == null:
		return
	var goal := _giant.path.get_lead(landing_point.z)
	_giant.head_s = minf(_giant.head_s + 26.0 * real_dt, goal)
	if not _intro_active:
		_giant.driven = false


func cancel_intro_for_teleport() -> void:
	for n in get_tree().get_nodes_in_group(&"hook_gifts"):
		(n as HookGift).skip()
	if _giant != null and ending == Ending.NONE:
		_giant.driven = false
	super.cancel_intro_for_teleport()


func teach_hook() -> void:
	allowed_prompts = [HOOK_PROMPT]
	show_slowmo_prompt(HOOK_PROMPT, "THE HOOK", "HOLD [{GRAPPLE}] ON A HOOK TO SWING.", "grapple_tether")


func _call_out(vol_db: float, pitch: float) -> void:
	if _giant != null and not _voices.is_empty():
		_giant.cry(_voices[0], vol_db + 6.0, pitch * 1.5)


func _on_wing_beat(strength: float) -> void:
	if _player == null or _player.is_dead or ending != Ending.NONE:
		return
	var deep := 0.4 if _is_inside() else 1.0
	_player._shake_trauma = maxf(_player._shake_trauma, 0.30 * strength * deep)


func _is_inside() -> bool:
	var at := _player.global_position
	if ending != Ending.NONE or at.z > inside_z or at.z < hall_spawn.z or at.y > inside_y or absf(at.x) > HULL_WIDE:
		return false
	if at.z < inside_z - 90.0:
		return true
	return absf(at.x) < (THROAT_DEEP if _wound.is_solid() else MOUTH_AT) and _is_in_throat(at)


func _is_in_throat(at: Vector3) -> bool:
	for i in range(1, throat.size()):
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at, throat[i - 1], throat[i])) < THROAT_WIDE:
			return true
	return false


func reset_set_piece() -> void:
	if _giant == null:
		return
	if ending == Ending.NONE:
		_giant.forget_progress()


func _physics_process(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	super._process(delta)
	if _player == null or not is_instance_valid(_player) or _giant == null or get_tree().paused or _player.console_open:
		return
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.05), 0.08)
	if ending != Ending.NONE:
		_run_ending(real_dt)
	else:
		_update_sky(real_dt)
		_update_voice(real_dt)
		_update_fuel(delta)
	_update_rooms(false)


func _update_sky(real_dt: float) -> void:
	if _sky == null:
		return
	var z := _player.global_position.z
	var up := z < drift_z and absf(_player.global_position.x) < drift_x and _giant.is_settled()
	_sky.goal = 1.0 if up else 0.0
	_sky.wisp_only = 0.0 if _is_inside() else lerpf(0.0, 0.55, smoothstep(near_town_z + 160.0, near_town_z - 60.0, z))
	_sky.visible = not _is_inside()
	_giant.calm = _sky.amount
	_sky.tint(_haze_now)
	if _last_z < INF and absf(z - _last_z) > 300.0:
		_sky.amount = _sky.goal
	_last_z = z
	var rush := _sky.amount if not _is_inside() else 0.0
	if _wind_player != null and rush > 0.0:
		_wind_player.volume_db = maxf(_wind_player.volume_db, lerpf(-34.0, -13.0, rush))
		_wind_player.pitch_scale = lerpf(_wind_player.pitch_scale, 0.95, clampf(real_dt * 2.0, 0.0, 1.0))


func _update_fuel(delta: float) -> void:
	if _wound == null or _ride_start == Vector3.ZERO:
		return
	if _player.is_dead or _player.is_on_floor() or _is_inside():
		_fuel_used = 0.0
		_cough = 0.0
		return
	if not is_instance_valid(_player._ridden_rocket):
		return
	_fuel_used += delta
	if _cough <= 0.0 and _fuel_used < RIDE_FUEL and _is_on_way(_player.global_position):
		return
	if _cough <= 0.0:
		KineticAudio.play_world_3d("metal_clank_03", _player.global_position, 0.0, 0.7, 0.05, 14.0, 90.0, KineticAudio.BUS_WORLD)
	_cough += delta
	_player._shake_trauma = maxf(_player._shake_trauma, 0.45)
	if _cough < RIDE_COUGH:
		return
	var rocket := _player._ridden_rocket
	_player._dismount_rocket()
	_player.clear_perks()
	_player._spawn_dust_burst(rocket.global_position, Vector3.UP, 14, 1.4)
	rocket.queue_free()


func _is_on_way(at: Vector3) -> bool:
	var goal := _wound.global_position
	if at.distance_to(goal) > _ride_start.distance_to(goal) + RIDE_SLACK:
		return false
	return at.z > goal.z - RIDE_PAST and at.x > goal.x - RIDE_PAST and at.y < goal.y + RIDE_OVER and at.y > _ride_start.y - RIDE_UNDER


func _update_voice(real_dt: float) -> void:
	if _speedrun and not _player.course_active:
		return
	var z := _player.global_position.z
	if _next_roar < roar_z.size() and z < roar_z[_next_roar]:
		while _next_roar < roar_z.size() and z < roar_z[_next_roar]:
			_next_roar += 1
		_giant.cry(_voices[_next_roar % 2], 7.0, randf_range(0.94, 1.04))
		_player._shake_trauma = maxf(_player._shake_trauma, 0.6)
		_cry_cd = randf_range(24.0, 38.0)
	_cry_cd -= real_dt
	if _cry_cd <= 0.0:
		_cry_cd = randf_range(24.0, 40.0)
		_giant.cry(_voices[1], 0.0, randf_range(0.62, 0.80))


func _update_rooms(force: bool) -> void:
	var inside := _player != null and (_is_inside() or ending == Ending.BLAST or ending == Ending.DIVE)
	if inside == _was_inside and not force:
		return
	_was_inside = inside
	for n in _rooms:
		n.visible = inside
	for n in _hull:
		n.visible = not inside
	_giant.visible = not inside and not _wreck.visible
	if _sun_light != null:
		_sun_light.visible = not inside
	if inside and not force:
		_lens_now = 1.0
		_haze_now = _haze_now.lerp(COL_BLOOD, 0.8)


func _update_gut_sound(delta: float) -> void:
	var deep := _is_inside() and not _player.is_dead
	var falling := ending == Ending.BLAST or ending == Ending.DIVE
	KineticAudio.room_override = DIVE_ROOM if falling else -1.0
	KineticAudio.inside_flesh = move_toward(KineticAudio.inside_flesh, 1.0 if deep else (DIVE_MUFFLE if falling else 0.0), delta * (4.0 if deep else 1.2))
	if deep and not _gut_loop.playing:
		_gut_loop.volume_linear = 0.0
		_gut_loop.play()
	_gut_loop.volume_linear = move_toward(_gut_loop.volume_linear, GUT_LOOP_LEVEL if deep else 0.0, delta * 0.8)
	_gut_loop.pitch_scale = 0.72
	if not deep and _gut_loop.playing and _gut_loop.volume_linear < 0.002:
		_gut_loop.stop()


func _on_brain_blown() -> void:
	if ending != Ending.NONE or _finish_active:
		return
	var at := _brain.global_position
	for k in 5:
		GoreFx.of(self).burst(at + Vector3(randf_range(-8, 8), randf_range(-6, 6), 8.0), Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.7), 1.0).normalized(), 1.8)
	GoreFx.of(self).shower(at, Vector3(0.0, 0.3, 1.0).normalized())
	KineticAudio.hush_db = BLAST_HUSH
	_giant.hold_breath()
	_play_flesh("flesh_burst_01", 0.0, 0.92)
	_lens_now = 1.0
	_player._shake_trauma = 1.0
	if _speedrun:
		_close_run()
		trigger_finish_sequence(_player.course_timer, _player.course_peak_speed)
		return
	ending = Ending.BLAST
	_end_t = 0.0
	_player.course_active = false
	_player._detach_rail()
	_player._release_grapple()
	_player.moves.cancel_move()
	if is_instance_valid(_player._ridden_rocket):
		_player._dismount_rocket()
	_player.clear_perks()
	_player.active_respawn = Transform3D(Basis.IDENTITY, Vector3(0.0, _player.global_position.y, brain_z + 26.0))
	_player.start_slow_moment(0.25, 900)
	if _hud_layer != null:
		_hud_layer.visible = false
	_giant.driven = true
	_flash.visible = true
	_flash.color = Color(COL_FLASH, 0.8)
	_play_ending_sfx(ROARS[1], -10.0, 0.86, &"Out_World")
	if _house != null:
		_house.position = eye_front + HOUSE_AWAY
		_house.visible = true
	if _sky != null:
		_sky.visible = true
		_sky.goal = 1.0
		_sky.amount = 1.0
		_sky.wisp_only = 0.35
		_deck_home = _sky.deck_y
		_sky.deck_y = eye_front.y - CITY_UNDER
	_player.fall_limit_y = -9999.0
	if _sun_light != null:
		_sun_light.visible = true


func _run_ending(real_dt: float) -> void:
	_end_t += real_dt
	_giant.limp = move_toward(_giant.limp, 1.0, real_dt * 0.9)
	_giant.jaw_goal = 0.35
	match ending:
		Ending.BLAST:
			_run_blast()
		Ending.DIVE:
			_run_dive(real_dt)
		Ending.LAUNCHED:
			_run_launched()
		Ending.WALK:
			KineticAudio.mute_steps = _end_t < STEPS_BACK_SEC


func _run_blast() -> void:
	var k := clampf(_end_t / BLAST_SEC, 0.0, 1.0)
	_flash.color = Color(COL_FLASH.lerp(COL_BLOOD, smoothstep(0.0, 0.35, k)), 0.8 * (1.0 - smoothstep(0.0, 0.5, k)))
	_dim_nerves(k)
	for pane in _panes:
		pane.clear = smoothstep(0.35, 1.0, k)
	if k < 1.0:
		return
	_flash.visible = false
	KineticAudio.hush_db = DIVE_HUSH
	ending = Ending.DIVE
	_end_t = 0.0


func _dim_nerves(k: float) -> void:
	for lamp: OmniLight3D in _lamps:
		if not is_instance_valid(lamp):
			continue
		var stutter := 1.0 if k >= 1.0 else float(sin(_end_t * 47.0 + lamp.global_position.x) > -0.3)
		lamp.light_energy = float(_lamps[lamp]) * lerpf(1.0, 0.42, k) * stutter


func _run_dive(real_dt: float) -> void:
	var k := clampf(_end_t / DIVE_SEC, 0.0, 1.0)
	var fall := smoothstep(0.0, 0.6, k)
	var sway := sin(_end_t * 0.9) * (1.0 - smoothstep(0.7, 1.0, k))
	_player.world_lean = 0.13 * sway
	_player._shake_trauma = maxf(_player._shake_trauma, 0.16 + 0.42 * k * k)
	if _player.is_on_floor():
		_player.velocity.z -= 9.0 * fall * real_dt
	_sky.pace = 1.0 + 1.6 * k
	_sky.deck_y = eye_front.y - CITY_UNDER + 120.0 * fall
	_sky.dive = -0.24 * fall
	_sky.roll = 0.18 * sway
	if _house != null:
		_house.position = eye_front + HOUSE_AWAY * pow(1.0 - k, 1.35)
	if _wind_player != null:
		_wind_player.volume_db = lerpf(-20.0, -9.0, k)
		_wind_player.pitch_scale = lerpf(0.8, 1.3, k)
	if k >= 1.0:
		_crash()


func _crash() -> void:
	ending = Ending.LAUNCHED
	_end_t = 0.0
	_house.position = _house_home
	_sky.deck_y = _deck_home
	_sky.goal = 0.0
	_sky.amount = 0.0
	_sky.wisp_only = 0.0
	_sky.visible = false
	_giant.visible = false
	_giant.dead = 1.0
	_giant.limp = 1.0
	_giant.swim = 0.0
	_wreck.visible = true
	_giant.snap_to(_giant.path.get_nearest(crash_head))
	for n in get_tree().get_nodes_in_group(&"old_breach"):
		(n as Node3D).visible = not n.is_in_group(&"old_whole")
	_flash.visible = true
	_flash.color = Color(COL_FLASH, 0.9)
	KineticAudio.mute_steps = true
	if _wind_player != null:
		_wind_player.volume_db = -50.0
	_play_ending_sfx("res://assets/audio/flesh/old_crash_01.wav", 0.0, 1.0, &"Master")
	_player.global_position = hall_spawn + Vector3(0.0, 5.0, 4.6)
	_player.reset_physics_interpolation()
	_player.active_respawn = Transform3D(Basis.IDENTITY, hall_spawn + Vector3(0.0, 0.1, -14.0))
	_player.fall_limit_y = fall_limit_y - 400.0
	_player.world_lean = 0.0
	_player._cam_roll = 0.0
	_player._pitch = 0.0
	_player.rotation.y = 0.0
	_player._release_grapple()
	_player.velocity = LAUNCH
	_player.flow_run = false
	_player.clear_perks()
	_player._shake_trauma = 1.0
	_player.start_slow_moment(0.16, 1500)
	for k in 4:
		_player._spawn_dust_burst(hall_spawn + Vector3(randf_range(-7, 7), randf_range(1, 9), 2.0), Vector3(0.0, 0.4, -1.0).normalized(), 18, 2.6)
	GoreFx.of(self).shower(hall_spawn + Vector3(0.0, 5.0, 6.0), Vector3(0.0, 0.25, -1.0).normalized())
	_lens_now = 0.9
	if _vault != null:
		_vault.armed = true


func _run_launched() -> void:
	var k := clampf(_end_t / SHATTER_SEC, 0.0, 1.0)
	_flash.color = Color(COL_FLASH, 0.9 * (1.0 - smoothstep(0.0, 0.7, k)))
	if k >= 1.0:
		_flash.visible = false
	if _end_t > 2.0:
		ending = Ending.WALK
		KineticAudio.hush_db = 0.0
		_player.course_active = true
		if _hud_layer != null:
			_hud_layer.visible = true


func _close_run() -> void:
	var record := GameSettings.get_speedrun_record_id(SIXTH_ID) if _speedrun else GameSettings.get_story_record_id(SIXTH_ID)
	_player.finished_run_valid = _player.course_active and _player.active_course_id == record and not _player.quick_test_active
	_player._append_ghost_sample()


func _on_vault_pressed() -> void:
	ending = Ending.VAULT
	_close_run()
	_open_finish(_player.course_timer, _player.course_peak_speed)
	_player.tutorial_completed_lock = true
	_player.cutscene_hold_player = true
	_player.course_active = false
	_player.velocity = Vector3.ZERO
	_player._release_grapple()
	_rest_start_yaw = _player.rotation.y
	_rest_start_pitch = _player._pitch
	if _hud_layer != null:
		_hud_layer.visible = false
	_curtain.visible = true
	_curtain.color = Color(Color.BLACK, 0.0)
	_finish_root.visible = false
	_vault_yaw = -1.0


func _on_vault_shut() -> void:
	_vault_yaw = 0.0


func _update_finish(real_dt: float) -> void:
	if _speedrun:
		super._update_finish(real_dt)
		return
	_finish_t += real_dt
	var turn := smoothstep(0.3, VAULT_TURN, _finish_t)
	var way := _vault.global_position - _player.global_position
	_player.rotation.y = lerp_angle(_rest_start_yaw, atan2(-way.x, -way.z), turn)
	_player._pitch = lerpf(_rest_start_pitch, 0.07, turn)
	_curtain.color = Color(Color.BLACK, 0.0 if _vault_yaw < 0.0 else 1.0)
	if _vault_yaw < 0.0:
		return
	_vault_yaw += real_dt
	_fade_scene_audio(smoothstep(0.5, VAULT_REST, _vault_yaw))
	if _vault_yaw >= VAULT_REST + 0.3 and not _finish_shown:
		_finish_shown = true
		_finish_stats.text = _get_finish_stats_text()
		_finish_root.visible = true
		_finish_root.modulate.a = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _finish_shown:
		_finish_root.modulate.a = clampf((_vault_yaw - VAULT_REST - 0.3) / 0.9, 0.0, 1.0)


func _dim_shelter(real_dt: float) -> void:
	if _vault == null or ending == Ending.LAUNCHED:
		return
	if _shelter_env == null:
		var world := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if world == null:
			return
		_shelter_env = world.environment.duplicate() as Environment
		world.environment = _shelter_env
		_shelter_base = Vector3(_shelter_env.ambient_light_energy, _shelter_env.background_energy_multiplier, _shelter_env.fog_light_energy)
	var deep := smoothstep(0.0, SHELTER_DEEP, -_vault.to_local(_player.global_position).z) * SHELTER_HALF
	var goal := maxf(deep, _vault.get_closed())
	_shelter_now = lerpf(_shelter_now, goal, clampf(real_dt * 6.0, 0.0, 1.0))
	var left := pow(SHELTER_AMBIENT, _shelter_now)
	_shelter_env.ambient_light_energy = _shelter_base.x * left
	_shelter_env.background_energy_multiplier = _shelter_base.y * lerpf(1.0, left, _shelter_now)
	_shelter_env.fog_light_energy = _shelter_base.z * left


func _update_haze(real_dt: float) -> void:
	super._update_haze(real_dt)
	if _haze_mat == null or _player == null or not is_instance_valid(_player):
		return
	if ending == Ending.DIVE or ending == Ending.BLAST:
		_haze_mat.set_shader_parameter(&"fog_color", _haze_base)
		_haze_mat.set_shader_parameter(&"sky_top_color", _haze_top)
		_haze_mat.set_shader_parameter(&"abyss_color", COL_ABYSS)
		_haze_mat.set_shader_parameter(&"fog_start", 130.0)
		_haze_mat.set_shader_parameter(&"fog_end", 950.0)
		_haze_mat.set_shader_parameter(&"abyss", 0.0)
		return
	if ending != Ending.NONE:
		_haze_now = _haze_now.lerp(_haze_base, clampf(real_dt * 3.0, 0.0, 1.0))
		_haze_range = _haze_range.lerp(_haze_base_range, clampf(real_dt * 3.0, 0.0, 1.0))
		_haze_mat.set_shader_parameter(&"fog_start", WRECK_HAZE.x)
		_haze_mat.set_shader_parameter(&"fog_end", WRECK_HAZE.y)
		_dim_shelter(real_dt)
		return
	if _is_inside():
		_haze_mat.set_shader_parameter(&"abyss", 0.0)
	else:
		_haze_mat.set_shader_parameter(&"abyss", 1.0)
	if _sky != null:
		_haze_mat.set_shader_parameter(&"stream", _sky.slide if not _is_inside() else 0.0)
