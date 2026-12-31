class_name GraspChase
extends Node3D


const LABEL := "THE GRASP"
const KILL := 2.35
const GAP := 12.5
const SURGE := 3.6
const PACE := 10.0
const CREEP := 0.30
const RUSH := 16.0
const STIR := 1.6
const PRESS := Vector2(3.0, 13.5)
const DIP := Vector2(6.0, 2.2)
const TOP := 46.0
const START_GAP := 34.0
const LOST := 16.0
const DRIFT_SEC := 0.55

@export var track: GraspTrack
@export var wake_at: Vector3 = Vector3.ZERO
@export var calm_from: PackedVector3Array = PackedVector3Array()
@export var calm_to: PackedVector3Array = PackedVector3Array()
@export var calm_pace: PackedFloat32Array = PackedFloat32Array()

var awake: bool = false
var body: Grasp
var veil: GraspVeil
var gap: float = 99.0

var _player: PlayerController
var _far: PackedFloat32Array = PackedFloat32Array()
var _calm: Array[Vector3] = []
var _wake_s: float = 0.0
var _i: int = 0
var _s: float = 0.0
var _pace: float = 0.0
var _hunt_s: float = 0.0
var _keeper: Node3D
var _hold: float = 0.0
var _grace: float = 0.0
var _wait_s: float = INF
var _drift: Vector3 = Vector3.ZERO
var _lost_t: float = 0.0
var _stopped: bool = false
var _run_loop: AudioStreamPlayer3D
var _rub_loop: AudioStreamPlayer3D
var _voice: Vector3 = Vector3.ZERO
var _voice_vol: float = 0.0
var _stutter_cd: float = 3.0
var _crack_cd: float = 2.0
var _lamp: BunkerLamp


static func of(node: Node) -> GraspChase:
	return node.get_tree().get_first_node_in_group(&"grasp_chase") as GraspChase


func _ready() -> void:
	add_to_group(&"grasp_chase")
	add_to_group(&"resettable_set_pieces")
	process_physics_priority = 10
	body = Grasp.new()
	add_child(body)
	body.visible = false
	veil = GraspVeil.new()
	add_child(veil)
	_run_loop = _make_loop("grasp_run", 15.0)
	_rub_loop = _make_loop("grasp_rub", 8.0)
	if track == null or track.run.size() < 2:
		set_physics_process(false)
		return
	var s := 0.0
	for i in track.run.size():
		if i > 0:
			s += track.run[i].distance_to(track.run[i - 1])
		_far.append(s)
	_wake_s = _far[_nearest(wake_at, 0, _far.size())]
	for i in calm_pace.size():
		_calm.append(Vector3(_far[_nearest(calm_from[i], 0, _far.size())], _far[_nearest(calm_to[i], 0, _far.size())], calm_pace[i]))


func _make_loop(file: String, unit: float) -> AudioStreamPlayer3D:
	var loop := AudioStreamPlayer3D.new()
	loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/%s.wav" % file)
	loop.bus = KineticAudio.BUS_WORLD
	loop.unit_size = unit
	loop.max_distance = 95.0
	loop.attenuation_filter_cutoff_hz = 9000.0
	loop.volume_linear = 0.0
	add_child(loop)
	return loop


func _nearest(at: Vector3, from: int, to: int) -> int:
	var best := from
	var near := INF
	for i in range(maxi(from, 0), mini(to, track.run.size())):
		var d := track.run[i].distance_squared_to(at)
		if d < near:
			near = d
			best = i
	return best


func get_s(at: Vector3) -> float:
	return _far[_nearest(at, 0, _far.size())]


func is_past_start() -> bool:
	return _player != null and not _far.is_empty() and _s > _wake_s


func get_player_s() -> float:
	return _s


func _index(s: float) -> int:
	return clampi(_far.bsearch(s) - 1, 0, _far.size() - 2)


func _sample(list: PackedVector3Array, s: float) -> Vector3:
	var i := _index(s)
	var span := maxf(_far[i + 1] - _far[i], 0.001)
	return list[i].lerp(list[i + 1], (s - _far[i]) / span) if s < _far[-1] else list[-1]


func get_mid(s: float) -> Vector3:
	return _sample(track.mid, s)


func get_way(s: float) -> Vector3:
	var way := get_mid(s + 2.2) - get_mid(s - 1.2)
	return way.normalized() if way.length_squared() > 0.01 else Vector3.FORWARD


func _get_ahead(far: float) -> Array:
	return [get_mid(_hunt_s + far), get_way(_hunt_s + far)]


func reset_set_piece() -> void:
	_keeper = null
	_stopped = false
	_drift = Vector3.ZERO
	veil.forget()
	body.visible = false
	body.limp = 0.0
	body.squash = 1.0
	body.open = 1.0
	body.still_arms = false
	_restart.call_deferred()


func _restart() -> void:
	if _far.is_empty() or _player == null:
		return
	_i = _nearest(_player.global_position + Vector3.UP * 0.9, 0, _far.size())
	_s = _far[_i]
	_pace = 0.0
	_lost_t = 0.0
	_hunt_s = _s - START_GAP
	_wait_s = _s
	_hold = 0.35
	_grace = 0.4
	gap = START_GAP


func start(from: Vector3) -> void:
	if awake or _stopped:
		return
	awake = true
	_restart()
	if from != Vector3.INF:
		_hunt_s = get_s(from)
		_wait_s = INF
		gap = _s - _hunt_s
	_hold = 0.0
	if body.visible:
		body.ahead = _get_ahead
		body.still_arms = false
		body.quiet = false
		_drift = body.center - get_mid(_hunt_s)
	else:
		_show_body()


func release(from: Node3D) -> void:
	if _keeper != from:
		return
	_keeper = null
	start(body.center)


func stop() -> void:
	_stopped = true
	_keeper = null
	awake = false
	body.visible = false
	veil.near = 0.0


func lend(to: Node3D) -> bool:
	if _stopped or _keeper != null and _keeper != to:
		return false
	_keeper = to
	return true


func has_lent(to: Node3D) -> bool:
	return _keeper == to


func give_back(behind: float) -> void:
	_keeper = null
	_hunt_s = _s - behind
	_drift = body.center - get_mid(_hunt_s) if body.visible else Vector3.ZERO
	if _drift.length() > 30.0:
		_drift = Vector3.DOWN * 12.0
	_grace = 0.9
	awake = true
	body.ahead = _get_ahead


func _show_body() -> void:
	body.visible = true
	body.ahead = _get_ahead
	body.place(get_mid(_hunt_s), get_way(_hunt_s))


func hush_to(at: Vector3) -> void:
	_voice = at


func _find_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		if _player != null:
			_restart()
	return _player != null


func _note_player(delta: float) -> void:
	var at := _player.global_position + Vector3.UP * 0.9
	var i := _nearest(at, _i - 16, _i + 46)
	var off := track.run[i].distance_to(at)
	_lost_t = _lost_t + delta if off > LOST else 0.0
	if _lost_t > 0.7 or off > 60.0:
		i = _nearest(at, 0, _far.size())
		_lost_t = 0.0
		if absf(_far[i] - _s) > 60.0:
			_i = i
			_s = _far[i]
			_pace = 0.0
			_keeper = null
			_restart()
			return
	_i = i
	var way := (track.run[mini(i + 1, _far.size() - 1)] - track.run[maxi(i - 1, 0)]).normalized()
	var s := _far[i] + clampf((at - track.run[i]).dot(way), -2.0, 2.0)
	_pace = lerpf(_pace, clampf((s - _s) / maxf(delta, 0.0001), -5.0, 60.0), clampf(delta * (5.0 if s - _s > _pace * delta else 11.0), 0.0, 1.0))
	_s = s


func _get_least() -> float:
	for zone in _calm:
		if _s > zone.x and _s < zone.y:
			return zone.z
	return PACE


func _run(delta: float) -> void:
	if _wait_s < INF:
		if absf(_s - _wait_s) < STIR:
			return
		_wait_s = INF
	if _hold > 0.0:
		_hold -= delta
		if _hold > 0.0:
			return
		_show_body()
	gap = _s - _hunt_s
	var least := _get_least()
	var want := GAP + SURGE * sin(_s * 0.043) + maxf(0.0, _pace - RUSH) * 0.4
	var push := lerpf(least * CREEP, least, smoothstep(PRESS.x, PRESS.y, gap))
	var pace := clampf(_pace + (gap - want) * 1.5, push, TOP)
	if gap > 52.0:
		_hunt_s = _s - 40.0
	_hunt_s += pace * delta
	_drift = _drift.move_toward(Vector3.ZERO, delta * maxf(_drift.length(), 4.0) / DRIFT_SEC)
	var i := _index(_hunt_s)
	var room := track.room[i]
	var way := get_way(_hunt_s)
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	var free := clampf(room - 1.9, 0.0, 2.4)
	var sway := side * sin(_hunt_s * 0.23) * free + Vector3.UP * sin(_hunt_s * 0.31 + 1.0) * free * 0.6
	body.wide = move_toward(body.wide, clampf(room / 2.0, 0.5, 1.12), delta * 3.0)
	body.squash = move_toward(body.squash, clampf(room / 1.4, 0.45, 1.0), delta * 4.0)
	body.forward = way
	body.center = (get_mid(_hunt_s) + sway + _drift).lerp(_player.global_position + Vector3.UP * 0.9, smoothstep(DIP.x, DIP.y, gap) * 0.75)


func _feel(delta: float) -> void:
	var at := _player.global_position + Vector3.UP * 0.9
	var far := body.center.distance_to(at) if body.visible else 99.0
	var close := far if _keeper == null else maxf(far - 1.0, 0.0)
	body.prey = _player.camera.global_position if _player.camera != null else at
	body.hunger = move_toward(body.hunger, smoothstep(24.0, 7.0, far), delta * 3.0)
	var hunting := awake and not _player.is_dead and not _stopped
	veil.near = smoothstep(10.5, 4.0, close) if hunting and _keeper == null else 0.0
	if body.visible and _keeper == null:
		_voice = body.center
	var loud := 1.0 if hunting and (body.visible or _keeper != null) else 0.0
	_voice_vol = move_toward(_voice_vol, loud, delta * 2.4)
	_run_loop.global_position = _voice
	_rub_loop.global_position = _voice
	for loop: AudioStreamPlayer3D in [_run_loop, _rub_loop]:
		if _voice_vol > 0.0 and not loop.playing:
			loop.play()
		elif _voice_vol <= 0.0 and loop.playing:
			loop.stop()
	_run_loop.volume_linear = _voice_vol * db_to_linear(-1.0)
	_run_loop.pitch_scale = lerpf(0.86, 1.22, clampf(_pace / 32.0, 0.0, 1.0))
	_rub_loop.volume_linear = _voice_vol * smoothstep(22.0, 5.0, close) * db_to_linear(-6.0)
	if not hunting:
		return
	_crack_cd -= delta
	if _crack_cd <= 0.0 and body.visible:
		_crack_cd = randf_range(0.7, 1.9)
		KineticAudio.play_world_3d("grasp_crack_0%d" % (randi() % 3 + 1), body.center, -4.0, 1.0, 0.12, 13.0, 70.0, KineticAudio.BUS_WORLD)
	_stutter_cd -= delta
	if _stutter_cd <= 0.0 and far < 9.0:
		_stutter_cd = randf_range(2.6, 4.4)
		var lamp := get_lamp()
		if lamp != null:
			lamp.stutter([Vector2(0.0, 0.05), Vector2(0.11, 0.09)] as Array[Vector2])
	if far < 11.0:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.20 * smoothstep(11.0, 4.0, far))
	_grace = maxf(0.0, _grace - delta)
	if body.visible and far < KILL * (0.75 if _grace > 0.0 else 1.0):
		seize()


func get_lamp() -> BunkerLamp:
	if _lamp == null and _player != null and _player.camera != null:
		for child in _player.camera.get_children():
			if child is BunkerLamp:
				_lamp = child as BunkerLamp
	return _lamp


func seize() -> void:
	if _player.is_dead or _player.god_mode or _player.noclip_mode:
		return
	veil.grab()
	KineticAudio.play_world_3d("grasp_grab", _player.global_position, 3.0, 1.0, 0.0, 18.0, 60.0, KineticAudio.BUS_WORLD)
	_player._trigger_player_death(LABEL, _player.player_hp, body.center)


func _physics_process(delta: float) -> void:
	if not _find_player() or _stopped and not body.visible:
		return
	if not _player.is_dead:
		_note_player(delta)
	if not awake and not _stopped and not _player.intro_locked and _s > _wake_s:
		start(Vector3.INF)
		_hunt_s = _s - START_GAP
	if awake and _keeper == null and not _player.is_dead and not _stopped:
		_run(delta)
	_feel(delta)
	if body.visible:
		body.update(delta)
