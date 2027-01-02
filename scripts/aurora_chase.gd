class_name AuroraChase
extends Node3D


enum State { CALM, CALLED, HUNT, GONE }

const LABEL := "AURORA"
const KILL := 2.5
const GAP := 12.5
const SURGE := 3.4
const PACE := 10.5
const CREEP := 0.30
const RUSH := 16.0
const EARLY := 1.25
const STIR := 1.6
const PRESS := Vector2(3.0, 13.5)
const TOP := 46.0
const START_GAP := 34.0
const LOST := 16.0
const LONG := 74.0
const WIDE := Vector2(1.5, 6.4)
const AIR := 0.85
const CURTAINS := 12
const HORN_AT := 0.25
const CRY_AT := 2.3
const POUR := Vector2(2.9, 7.4)
const OVER := Vector2(7.0, 11.8)
const LAND_AT := 11.8
const SKY_TOP := 330.0
const HOLDS := 5
const HOLD_TOP := 130.0

@export var track: GraspTrack
@export var call_at: Vector3 = Vector3.ZERO
@export var horn_at: Vector3 = Vector3.ZERO
@export var hunt_from: float = 0.0
@export var end_z: float = -INF
@export var events: Array[Dictionary] = []

var state: State = State.CALM
var body: AuroraBody
var strikes: AuroraStrikes
var holds: AuroraBody
var near: float = 0.0
var poured: float = 0.0
var gap: float = 99.0
var head: Vector3 = Vector3.ZERO
var head_way: Vector3 = Vector3.FORWARD

var _forms: AuroraForms
var _player: PlayerController
var _far: PackedFloat32Array = PackedFloat32Array()
var _call_s: float = 0.0
var _i: int = 0
var _s: float = 0.0
var _pace: float = 0.0
var _hunt_s: float = 0.0
var _called: float = 0.0
var _wait_s: float = INF
var _hold: float = 0.0
var _grace: float = 0.0
var _lost_t: float = 0.0
var _turn: float = 0.0
var _bite: float = 0.0
var _room: float = 3.0
var _fired: Dictionary = {}
var _late: Array[Dictionary] = []
var _held: Array[Node3D] = []
var _rush: AudioStreamPlayer3D
var _song: AudioStreamPlayer
var _cry_cd: float = 4.0
var _loud: float = 0.0
var _leave: float = 0.0
var _look_t: float = 0.0


static func of(node: Node) -> AuroraChase:
	return node.get_tree().get_first_node_in_group(&"aurora_chase") as AuroraChase


func _ready() -> void:
	add_to_group(&"aurora_chase")
	add_to_group(&"resettable_set_pieces")
	process_physics_priority = 10
	body = AuroraBody.new()
	body.stir = 0.22
	add_child(body)
	body.setup(AuroraForms.RIBBONS)
	_forms = AuroraForms.new(body)
	strikes = AuroraStrikes.new()
	strikes.harm = 30.0
	add_child(strikes)
	holds = AuroraBody.new()
	holds.stir = 0.5
	add_child(holds)
	holds.setup(HOLDS)
	_rush = AudioStreamPlayer3D.new()
	_rush.stream = KineticAudio.get_loop("res://assets/audio/aurora/aurora_rush.wav")
	_rush.bus = KineticAudio.BUS_WORLD
	_rush.unit_size = 15.0
	_rush.max_distance = 110.0
	_rush.volume_linear = 0.0
	add_child(_rush)
	_song = AudioStreamPlayer.new()
	_song.stream = KineticAudio.get_loop("res://assets/audio/aurora/aurora_song.wav")
	_song.bus = KineticAudio.BUS_AMBIENCE
	_song.volume_linear = 0.0
	add_child(_song)
	if track == null or track.run.size() < 2:
		set_physics_process(false)
		return
	var s := 0.0
	for i in track.run.size():
		if i > 0:
			s += track.run[i].distance_to(track.run[i - 1])
		_far.append(s)
	_call_s = _far[_nearest(call_at, 0, _far.size())]
	var placed: Array[Dictionary] = []
	for q in events:
		var own := q.duplicate()
		if own.has("p"):
			own["s"] = get_s(own["p"])
		placed.append(own)
	events = placed


func _nearest(at: Vector3, from: int, to: int) -> int:
	var best := clampi(from, 0, track.run.size() - 1)
	var close := INF
	for i in range(maxi(from, 0), mini(to, track.run.size())):
		var d := track.run[i].distance_squared_to(at)
		if d < close:
			close = d
			best = i
	return best


func get_s(at: Vector3) -> float:
	return _far[_nearest(at, 0, _far.size())]


func get_player_s() -> float:
	return _s


func is_hunting() -> bool:
	return state == State.HUNT


func _index(s: float) -> int:
	return clampi(_far.bsearch(s) - 1, 0, _far.size() - 2)


func get_mid(s: float) -> Vector3:
	if s <= 0.0:
		return track.mid[0] + (track.mid[0] - track.mid[1]).normalized() * -s
	if s >= _far[-1]:
		return track.mid[-1]
	var i := _index(s)
	return track.mid[i].lerp(track.mid[i + 1], (s - _far[i]) / maxf(_far[i + 1] - _far[i], 0.001))


func get_way(s: float) -> Vector3:
	var way := get_mid(s + 3.0) - get_mid(s - 3.0)
	return way.normalized() if way.length_squared() > 0.01 else Vector3.FORWARD


func get_room(s: float) -> float:
	return track.room[_index(clampf(s, 0.0, _far[-1]))]


func _get_wide(z: float) -> float:
	return clampf(lerpf(get_room(_hunt_s - z), get_room(_hunt_s - z + 7.0), 0.5) * AIR, WIDE.x, WIDE.y)


func _get_seat(z: float) -> Transform3D:
	var s := _hunt_s - z
	var way := get_way(s)
	var up := Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK
	return Transform3D(Basis.looking_at(way, up), get_mid(s))


func reset_set_piece() -> void:
	strikes.clear()
	holds.clear()
	_held.clear()
	_late.clear()
	_fired.clear()
	near = 0.0
	_bite = 0.0
	if state == State.GONE:
		return
	body.clear()
	_restart.call_deferred()


func _restart() -> void:
	if _far.is_empty() or _player == null or state == State.GONE:
		return
	_i = _nearest(_player.global_position + Vector3.UP * 0.9, 0, _far.size())
	_s = _far[_i]
	_pace = 0.0
	_lost_t = 0.0
	if _s < _call_s:
		state = State.CALM
		poured = 0.0
		return
	_begin_hunt(_s - START_GAP)
	_wait_s = _s
	_hold = 0.35
	_grace = 0.4


func _begin_hunt(from: float) -> void:
	state = State.HUNT
	poured = 1.0
	_hunt_s = from
	_wait_s = INF
	_hold = 0.0
	gap = _s - _hunt_s


func skip_call() -> void:
	if state == State.CALM:
		_begin_hunt(_s - START_GAP)


func leave() -> void:
	if state == State.GONE:
		return
	state = State.GONE
	strikes.clear()
	near = 0.0
	_leave = 1.0


func come_back() -> void:
	if state != State.GONE:
		return
	state = State.HUNT
	_restart()


func _look_back(delta: float) -> void:
	_look_t += delta
	if _look_t < 0.5 or _leave > 0.0 or _player.is_dead:
		return
	_look_t = 0.0
	if _player.global_position.z < end_z + 20.0:
		return
	var at := _player.global_position + Vector3.UP * 0.9
	if track.run[_nearest(at, 0, _far.size())].distance_to(at) < 50.0:
		come_back()


func hold_up(piece: Node3D) -> void:
	_held.append(piece)
	if _held.size() > HOLDS:
		_held.remove_at(0)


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
			strikes.clear()
			_late.clear()
			_fired.clear()
			_restart()
			return
	_i = i
	var way := (track.run[mini(i + 1, _far.size() - 1)] - track.run[maxi(i - 1, 0)]).normalized()
	var s := _far[i] + clampf((at - track.run[i]).dot(way), -2.0, 2.0)
	_pace = lerpf(_pace, clampf((s - _s) / maxf(delta, 0.0001), -5.0, 60.0), clampf(delta * (5.0 if s - _s > _pace * delta else 11.0), 0.0, 1.0))
	_s = s


func _physics_process(delta: float) -> void:
	if not _find_player() or _player.console_open:
		return
	if state == State.GONE:
		_fade_out(delta)
		_look_back(delta)
		return
	if not _player.is_dead:
		_note_player(delta)
		if _player.global_position.z < end_z:
			KineticAudio.play_world_3d("aurora_cry_03", head, 0.0, 0.8, 0.0, 30.0, 220.0, KineticAudio.BUS_WORLD)
			leave()
			return
	match state:
		State.CALM:
			if _s > _call_s and not _player.intro_locked and not _player.is_dead:
				state = State.CALLED
				_called = 0.0
				_fired.clear()
				KineticAudio.play_world_3d("yard_horn", horn_at, 6.0, 1.0, 0.0, 60.0, 900.0, KineticAudio.BUS_WORLD)
		State.CALLED:
			_answer(delta)
		State.HUNT:
			if not _player.is_dead:
				_hunt(delta)
	_run_events(delta)
	strikes.advance(delta, _player)
	_hold_pieces(delta)
	_forms.clock += delta
	if state == State.HUNT:
		_dress(delta)
	body.advance(delta)
	_sound(delta)


func _answer(delta: float) -> void:
	var before := _called
	_called += delta
	var t := _called
	if before < CRY_AT and t >= CRY_AT:
		KineticAudio.play_flat("aurora_cry_01", -7.0, 0.86)
	if before < POUR.x and t >= POUR.x:
		KineticAudio.play_flat("aurora_burst", -9.0, 0.8)
	if before < OVER.x + 1.6 and t >= OVER.x + 1.6:
		KineticAudio.play_flat("aurora_cry_02", -6.0, 1.0)
	poured = smoothstep(POUR.x - 0.6, POUR.y, t)
	if t < POUR.x:
		return
	if t < OVER.x:
		_pour(smoothstep(POUR.x, POUR.y, t))
		return
	if before < OVER.x:
		_hunt_s = _s + 270.0
	var f := clampf((t - OVER.x) / (OVER.y - OVER.x), 0.0, 1.0)
	_fly_over(f)
	_player._shake_trauma = maxf(_player._shake_trauma, 0.42 * smoothstep(0.45, 0.72, f) * (1.0 - smoothstep(0.80, 1.0, f)))
	if t >= LAND_AT:
		_begin_hunt(maxf(_s - START_GAP, 0.0))
		KineticAudio.play_world_3d("deck_lift_01", get_mid(_hunt_s), 2.0, 0.8, 0.0, 30.0, 160.0, KineticAudio.BUS_WORLD)


func _pour(f: float) -> void:
	var ahead := get_mid(_s + 150.0)
	var way := get_way(_s)
	way.y = 0.0
	way = way.normalized()
	var side := way.cross(Vector3.UP)
	var deep := f * f * (3.0 - 2.0 * f)
	for n in CURTAINS:
		var k := float(n) / float(CURTAINS - 1) * 2.0 - 1.0
		var late := clampf(deep * 1.5 - 0.5 * absf(k), 0.0, 1.0)
		var line := PackedVector3Array()
		for i in 9:
			var q := float(i) / 8.0 * 2.0 - 1.0
			var spread := lerpf(430.0, 64.0 + 15.0 * float(n % 4), late)
			var at := ahead + side * (k * spread * 0.8 + q * lerpf(150.0, 46.0, late)) + way * (lerpf(260.0, 24.0, late) + 60.0 * sin(q * 2.0 + n) * (1.0 - late * 0.6))
			at.y = ahead.y + lerpf(SKY_TOP + 40.0 * sin(q * 3.0 + n * 1.3), -14.0 + 30.0 * absf(k) + 9.0 * sin(q * 4.0 + n + _called * 1.6), late)
			line.append(at)
		body.aim(n, line, PackedFloat32Array([lerpf(150.0, 110.0, late), lerpf(190.0, 165.0, late), lerpf(150.0, 100.0, late)]), PackedVector3Array([(Vector3.UP + side * 0.14 * k).normalized()]), smoothstep(0.0, 0.25, f) * lerpf(0.65, 1.1, late), 2.6)
		body.set_param(n, &"pleat", lerpf(9.0, 2.0, late))
		body.set_param(n, &"pleat_rate", lerpf(0.035, 0.16, late))
		body.set_param(n, &"near_fade", 6.0)


func _fly_over(f: float) -> void:
	var s0 := _s + 190.0
	var s1 := _s - 46.0
	var e := f * f * (3.0 - 2.0 * f)
	_hunt_s = lerpf(s0, s1, e)
	_forms.pull = lerpf(2.4, 12.0, smoothstep(0.0, 0.5, f))
	_forms.glow = 1.0
	_forms.heat = 0.0
	_turn += 0.022
	var low := smoothstep(0.72, 1.0, f)
	var tall := func(z: float) -> Transform3D:
		var s := _hunt_s + z
		var over := lerpf(lerpf(46.0, 30.0, e) + 26.0 * sin(clampf(z / 190.0, 0.0, 1.0) * PI), 3.0, low * (1.0 - clampf(z / 110.0, 0.0, 1.0)))
		var at := get_mid(maxf(s, 0.0)) * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, get_mid(_s).y + over, 0.0)
		return Transform3D(Basis.looking_at(-get_way(s), Vector3.UP), at)
	_forms.begin(Transform3D.IDENTITY, 1.0, tall)
	_forms.funnel(190.0, func(_z: float) -> float: return lerpf(lerpf(38.0, 14.0, smoothstep(0.0, 0.6, f)), 6.0, low), _turn, 0.2, 12)
	_forms.finish()
	for n in CURTAINS:
		body.set_param(n, &"pleat", 0.9)
		body.set_param(n, &"pleat_rate", 0.4)
	head = _forms.hearts[0]


func _hunt(delta: float) -> void:
	if _wait_s < INF:
		if absf(_s - _wait_s) < STIR:
			gap = START_GAP
			return
		_wait_s = INF
	if _hold > 0.0:
		_hold -= delta
		return
	gap = _s - _hunt_s
	var want := GAP + SURGE * sin(_s * 0.043) + maxf(0.0, _pace - RUSH) * 0.4
	var push := lerpf(PACE * CREEP, PACE, smoothstep(PRESS.x, PRESS.y, gap))
	var pace := clampf(_pace + (gap - want) * 1.5, push, TOP)
	if gap > 52.0:
		_hunt_s = _s - 40.0
	_hunt_s += pace * delta
	_grace = maxf(0.0, _grace - delta)
	var at := _player.global_position + Vector3.UP * 0.9
	head = get_mid(_hunt_s)
	var far := minf(head.distance_to(at), head.lerp(at, 0.5).distance_to(at) + maxf(gap, 0.0) * 0.5)
	near = smoothstep(11.5, 4.0, far)
	_bite = move_toward(_bite, smoothstep(13.0, 5.0, far), delta * 2.5)
	if far < 11.0:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.18 * smoothstep(11.0, 4.0, far))
	if far < KILL * (0.75 if _grace > 0.0 else 1.0) or gap < 0.4:
		seize()


func seize() -> void:
	if _player.is_dead or _player.god_mode or _player.noclip_mode:
		return
	KineticAudio.play_world_3d("aurora_burst", _player.global_position, -2.0, 1.15, 0.0, 18.0, 60.0, KineticAudio.BUS_WORLD)
	_player._trigger_player_death(LABEL, _player.player_hp, head)


func _dress(delta: float) -> void:
	_turn += delta * lerpf(1.5, 3.2, _bite)
	_forms.pull = 15.0
	_forms.glow = lerpf(0.9, 1.2, _bite)
	_forms.heat = 0.55 * _bite
	_forms.begin(Transform3D.IDENTITY, 1.0, _get_seat)
	_forms.funnel(LONG, _get_wide, _turn, _bite, 12)
	_forms.finish()
	head_way = get_way(_hunt_s)
	for n in CURTAINS:
		body.set_param(n, &"pleat", 0.35)
		body.set_param(n, &"pleat_rate", 0.8)
		body.set_param(n, &"near_fade", 2.4)


func _fade_out(delta: float) -> void:
	if _leave <= 0.0:
		return
	_leave = maxf(0.0, _leave - delta * 0.8)
	for n in AuroraForms.RIBBONS:
		body.dim(n)
	body.advance(delta)
	strikes.advance(delta, null)
	_hold_pieces(delta)
	_sound(delta)
	if _leave <= 0.0:
		body.clear()
		holds.clear()
		_rush.stop()
		_song.stop()


func _run_events(delta: float) -> void:
	for i in range(_late.size() - 1, -1, -1):
		_late[i]["left"] = float(_late[i]["left"]) - delta
		if float(_late[i]["left"]) <= 0.0:
			_strike(_late[i]["q"])
			_late.remove_at(i)
	if state == State.CALM or _player.is_dead:
		return
	var early := maxf(0.0, _pace - RUSH) * EARLY
	for n in events.size():
		var q := events[n]
		var at: float = q["s"]
		if _fired.has(n) or _s + early < at or _s > at + float(q.get("span", 62.0)):
			continue
		_fired[n] = true
		if float(q.get("wait", 0.0)) > 0.0:
			_late.append({"left": q["wait"], "q": q})
		else:
			_strike(q)


func _strike(q: Dictionary) -> void:
	match String(q["k"]):
		"wall":
			strikes.wall(q["a"], q["b"], q["low"], q["high"], q.get("warn", 0.5), q.get("hold", 7.0), q.get("drift", Vector3.ZERO), q.get("sway", Vector3.ZERO))
		"ray":
			strikes.ray(q["at"], q.get("r", 1.7), q.get("warn", 0.75), q.get("hold", 0.8), q.get("drift", Vector3.ZERO))
		"cry":
			KineticAudio.play_flat("aurora_cry_0%d" % int(q.get("n", 1)), q.get("vol", -9.0), q.get("pitch", 1.0))


func _hold_pieces(delta: float) -> void:
	for n in HOLDS:
		if n >= _held.size() or not is_instance_valid(_held[n]):
			holds.dim(n)
			continue
		var at := _held[n].global_position
		var line := PackedVector3Array()
		for i in 12:
			var f := float(i) / 11.0
			var a := f * 7.0 + _turn * 0.8 + float(n)
			line.append(at + Vector3(sin(a) * 4.2 * (1.0 - 0.55 * f), HOLD_TOP * f * f - 2.4 * (1.0 - f), cos(a) * 4.2 * (1.0 - 0.55 * f)))
		holds.aim(n, line, PackedFloat32Array([1.2, 3.2, 7.0, 12.0]), PackedVector3Array([Vector3.UP]), 0.85, 16.0)
	holds.advance(delta)


func _sound(delta: float) -> void:
	var on := state == State.HUNT and not _player.is_dead
	_loud = move_toward(_loud, 1.0 if on else 0.0, delta * 1.6)
	_rush.global_position = head
	if _loud > 0.0 and not _rush.playing:
		_rush.play()
	_rush.volume_linear = _loud * db_to_linear(-2.0)
	_rush.pitch_scale = lerpf(0.88, 1.2, clampf(_pace / 32.0, 0.0, 1.0))
	if state != State.CALM and not _song.playing:
		_song.play()
	var tune := 0.0 if state == State.CALM else (0.30 if on else 0.20)
	if state == State.GONE:
		tune = 0.0
	_song.volume_linear = move_toward(_song.volume_linear, tune, delta * 0.25)
	if not on:
		return
	_cry_cd -= delta
	if _cry_cd <= 0.0:
		_cry_cd = randf_range(6.5, 11.0)
		KineticAudio.play_world_3d("aurora_cry_0%d" % (randi() % 3 + 1), head, -3.0, randf_range(0.92, 1.1), 0.0, 24.0, 170.0, KineticAudio.BUS_WORLD)
