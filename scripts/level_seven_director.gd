class_name LevelSevenDirector
extends LevelThreeDirector


const SEVENTH_ID := "level7"
const COL_MURK := Color(0.014, 0.015, 0.015)
const MURK_RANGE := Vector2(14.0, 118.0)
const PITCH_REACH := 80.0
const PITCH_OVER := 7.0
const PITCH_UNDER := 9.0
const PITCH_JUMP := 12.0
const VIEW_FAR := 460.0
const LIFT_PITCH := -0.20
const LIFT_LOOK_SEC := 2.4
const LOOK_BACK_SEC := 3.0
const TURN_SEC := 1.5
const GATE_AT := 3.5
const PASS_GAP := 2.3
const ECHO_AT := 0.5

@export var pit_from: PackedVector2Array = PackedVector2Array()
@export var pit_to: PackedVector2Array = PackedVector2Array()
@export var pit_y: PackedFloat32Array = PackedFloat32Array()
@export var haze_from: PackedVector2Array = PackedVector2Array()
@export var haze_to: PackedVector2Array = PackedVector2Array()
@export var glimpse_from: PackedVector3Array = PackedVector3Array()
@export var glimpse_at: PackedVector3Array = PackedVector3Array()
@export var speakers: PackedVector3Array = PackedVector3Array()

var _gate: DeepGate
var _echoed: bool = false
var _lamp: BunkerLamp
var _pitch_y: float = 0.0
var _pitch_from: Vector3 = Vector3.INF
var _dread: BunkerDread


func get_level_id() -> String:
	return SEVENTH_ID


func _enter_tree() -> void:
	KineticEnemy.gloom = true


func _exit_tree() -> void:
	super._exit_tree()
	KineticEnemy.gloom = false


func _build_overlay_ui() -> void:
	super._build_overlay_ui()
	_intro_title.text = "BUNKER"
	_intro_sub.text = "2131 KM FROM THE MINISTRY"
	_finish_sub.text = "BUNKER  //  2131 KM FROM THE MINISTRY"


func _setup_tutorial_enhancements() -> void:
	super._setup_tutorial_enhancements()
	_player.camera.far = VIEW_FAR
	_lamp = BunkerLamp.new()
	_player.camera.add_child(_lamp)
	_dread = BunkerDread.new()
	_dread.lamp = _lamp
	_dread.glimpse_from = glimpse_from
	_dread.glimpse_at = glimpse_at
	_dread.speakers = speakers
	_gate = get_tree().get_first_node_in_group(&"deep_gates") as DeepGate
	add_child(_dread)
	_dread.setup(_player)
	if _speedrun:
		_lamp.light()
	_rehearse()


func _rehearse() -> void:
	var rig := Node3D.new()
	_player.camera.add_child(rig)
	rig.position = Vector3(0.0, 0.0, -1.5)
	rig.scale = Vector3.ONE * 0.002
	for boards: bool in [false, true]:
		var w := BreakableWall.new()
		w.wall_size = Vector3(3.0, 3.0, 0.34)
		w.look = BreakableWall.Look.BOARDS if boards else BreakableWall.Look.DOOR
		w.fragile = not boards
		w.loose = boards
		rig.add_child(w)
		w.collision_layer = 0
		w.remove_from_group(&"breakable_walls")
		w.remove_from_group(&"resettable_set_pieces")
		w.rehearse()
	await get_tree().create_timer(0.8).timeout
	if is_instance_valid(rig):
		rig.queue_free()


func _thicken_fog() -> void:
	if _haze_mat == null:
		return
	_haze_base = COL_MURK
	_haze_top = COL_MURK * 0.7
	_haze_base_range = MURK_RANGE
	_haze_now = _haze_base
	_haze_range = _haze_base_range
	_haze_mat.set_shader_parameter(&"abyss", 1.0)
	_haze_mat.set_shader_parameter(&"beacon", 1.0)
	_haze_mat.set_shader_parameter(&"drift", 0.5)


static func _get_gap(at: Vector2, from: Vector2, to: Vector2) -> float:
	return at.distance_to(at.clamp(from, to))


func _get_void_y(_z: float) -> float:
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	var low := INF
	var near := INF
	var spare := -400.0
	for i in pit_y.size():
		var gap := _get_gap(at, pit_from[i], pit_to[i])
		if gap <= 0.0:
			low = minf(low, pit_y[i])
		elif gap < near:
			near = gap
			spare = pit_y[i]
	return low if low < INF else spare


func _find_haze(at: Vector3) -> int:
	var flat := Vector2(at.x, at.z)
	var best := -1
	var near := INF
	for i in haze_from.size():
		var gap := _get_gap(flat, haze_from[i], haze_to[i])
		if gap < near:
			near = gap
			best = i
	return best


func _update_haze(real_dt: float) -> void:
	super._update_haze(real_dt)
	if _haze_mat == null:
		return
	_haze_mat.set_shader_parameter(&"abyss_color", _haze_now * 0.35)
	var goal := _get_pitch_y()
	var at := _player.global_position
	var jumped := at.distance_to(_pitch_from) > PITCH_JUMP
	_pitch_from = at
	_pitch_y = goal if jumped or at.y < _pitch_y + PITCH_OVER * 2.0 else lerpf(_pitch_y, goal, 1.0 - exp(-3.0 * real_dt))
	_haze_mat.set_shader_parameter(&"pitch", 1.0)
	_haze_mat.set_shader_parameter(&"pitch_top", _pitch_y + PITCH_OVER)
	_haze_mat.set_shader_parameter(&"pitch_bottom", _pitch_y - PITCH_UNDER)


func _get_pitch_y() -> float:
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	var low := INF
	for i in pit_y.size():
		if _get_gap(at, pit_from[i], pit_to[i]) < PITCH_REACH:
			low = minf(low, pit_y[i])
	return low if low < INF else _get_void_y(at.y)


func _place_television_voice(_near: Vector3) -> void:
	pass


func _has_opening() -> bool:
	return _gate != null


func _start_opening() -> void:
	_player.global_transform = Transform3D(Basis(Vector3.UP, PI), landing_point)
	_player._pitch = 0.05


func _is_opening_over() -> bool:
	return _gate.get_gap() > PASS_GAP


func _update_intro(real_dt: float) -> void:
	super._update_intro(real_dt)
	if _gate == null:
		if not _intro_active:
			_dread.announce(0)
		return
	var t := _intro_t
	if not _echoed and t >= ECHO_AT:
		_echoed = true
		var back := landing_point + Vector3(0.0, 2.0, 17.0)
		KineticAudio.play_world_3d("gate_slam_shut", back, 3.0, 0.62, 0.0, 26.0, 160.0, KineticAudio.BUS_WORLD)
		KineticAudio.play_world_3d("far_door_01", back, 2.0, 0.9, 0.0, 26.0, 160.0, KineticAudio.BUS_WORLD)
	if not _intro_active:
		_dread.announce(0)
		return
	if t >= GATE_AT:
		_gate.open()
	var turn := smoothstep(LOOK_BACK_SEC, LOOK_BACK_SEC + TURN_SEC, t)
	_player.global_position = landing_point + Vector3(0.0, 0.03, 0.0)
	_player.rotation.y = PI * (1.0 - turn)
	_player._pitch = lerpf(0.05, -0.02, turn)


func light_lamp(loud: bool = false) -> void:
	if _lamp != null:
		_lamp.light(loud)


func _begin_speedrun() -> void:
	for n in get_tree().get_nodes_in_group(&"hook_gifts"):
		n.queue_free()
	GameSettings.set_upgrade_owned(GameSettings.UPGRADE_GRAPPLE, true)
	_player.refresh_upgrades()
	light_lamp()
	super._begin_speedrun()


func cancel_intro_for_teleport() -> void:
	for n in get_tree().get_nodes_in_group(&"hook_gifts"):
		(n as HookGift).skip()
	light_lamp()
	if _dread != null:
		_dread.forget()
	super.cancel_intro_for_teleport()
	if _gate != null and is_instance_valid(_gate):
		_gate.open_now()


func _update_eerie_soundscape(real_dt: float) -> void:
	if _player == null or not is_instance_valid(_player) or _drone_player == null:
		return
	var quiet := clampf(1.0 - _finish_t / 6.0, 0.0, 1.0) if _finish_active else 1.0
	_drone_player.volume_db = lerpf(_drone_player.volume_db, -23.0 + sin(_elapsed * 0.11) * 2.2 - (1.0 - quiet) * 20.0, clampf(real_dt * 0.8, 0.0, 1.0))
	_drone_player.pitch_scale = 0.62
	_wind_player.volume_db = -60.0
	if _dread != null:
		_dread.hush = 1.0 - quiet
		_dread.tick(real_dt, _is_stalked())


func _is_stalked() -> bool:
	return not _intro_active and not _finish_active


func _update_finish(real_dt: float) -> void:
	super._update_finish(real_dt)
	if _speedrun:
		return
	var turn := smoothstep(0.5, LIFT_LOOK_SEC, _finish_t)
	_player.rotation.y = lerp_angle(_rest_start_yaw, 0.0, turn)
	_player._pitch = lerpf(_rest_start_pitch, LIFT_PITCH, turn)
