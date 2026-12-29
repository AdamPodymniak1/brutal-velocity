class_name CaterpillarFall
extends RefCounted

const GAP := 6.0
const NODES := 36
const HELD_FROM := 31
const TICK := 1.0 / 60.0
const ROUNDS := 7
const PULL := 34.0
const DRAG := 0.9985
const LIVE_SEC := 8.0
const PIPE_ROOM := 8.4
const BODY := 7.4
const LIP_DROP := 15.0
const WELL_NEAR := 7.6
const WELL_FAR := 30.0
const WELL_DEEP := 43.0
const WELL_SIDE := 18.0
const LET_GO_AT := 102.0
const LET_GO_PACE := 120.0
const BEND := 9.6
const ROLL := 1.25

var head_drop: float = 0.0
var pace: float = 0.0
var is_over: bool = false

var _path: CaterpillarPath
var _head_s: float = 0.0
var _mouth: Vector3
var _at: PackedVector3Array = PackedVector3Array()
var _was: PackedVector3Array = PackedVector3Array()
var _up: PackedVector3Array = PackedVector3Array()
var _free: PackedByteArray = PackedByteArray()
var _time: float = 0.0
var _owed: float = 0.0
var _start_y: float = 0.0


func _init(own_path: CaterpillarPath, head_s: float, mouth: Vector3) -> void:
	_path = own_path
	_head_s = head_s
	_mouth = mouth
	for i in NODES:
		var frame := own_path.get_frame(head_s - float(i) * GAP)
		_at.append(frame.origin)
		_up.append(frame.basis.y)
	_was = _at.duplicate()
	_free.resize(NODES)
	_start_y = _at[0].y


func step(delta: float) -> bool:
	if is_over:
		return false
	_owed = minf(_owed + delta, TICK * 4.0)
	var moved := false
	while _owed >= TICK:
		_owed -= TICK
		_tick()
		moved = true
	if moved:
		_write()
	is_over = _time > LIVE_SEC
	if is_over:
		pace = 0.0
	return moved


func _tick() -> void:
	_time += TICK
	var fastest := 0.0
	for i in HELD_FROM:
		if _free[i] == 0:
			if absf(float(i) * GAP - LET_GO_AT) / LET_GO_PACE >= _time:
				continue
			_free[i] = 1
		var go := (_at[i] - _was[i]) * DRAG
		_was[i] = _at[i]
		_at[i] += go + Vector3(0.0, -PULL * TICK * TICK, 0.0)
		fastest = maxf(fastest, go.length() / TICK)
	for round_ in ROUNDS:
		for i in range(HELD_FROM - 1, -1, -1):
			_keep_gap(i, i + 1, GAP, false)
		for i in HELD_FROM:
			_keep_gap(i, i + 2, BEND, true)
		for i in HELD_FROM:
			if _free[i] == 1:
				_at[i] = _keep_inside(_at[i])
	pace = fastest
	head_drop = _start_y - _at[0].y


func _keep_gap(a: int, b: int, want: float, only_near: bool) -> void:
	var wa := float(_free[a])
	var wb := float(_free[b])
	if wa + wb <= 0.0:
		return
	var way := _at[b] - _at[a]
	var far := way.length()
	if far < 0.001 or only_near and far >= want:
		return
	var fix := way * ((far - want) / far / (wa + wb))
	_at[a] += fix * wa
	_at[b] -= fix * wb


func _keep_inside(at: Vector3) -> Vector3:
	var p := at - _mouth
	if p.z > 0.0:
		var flat := Vector2(p.x, p.y).limit_length(PIPE_ROOM)
		return _mouth + Vector3(flat.x, flat.y, p.z)
	var off_lip := Vector2(p.z, p.y + LIP_DROP)
	if off_lip.length() < BODY and off_lip.length() > 0.01:
		off_lip = off_lip.normalized() * BODY
		p.z = minf(off_lip.x, 0.0)
		p.y = off_lip.y - LIP_DROP
	elif p.y < -LIP_DROP:
		p.z = minf(p.z, -WELL_NEAR)
	p.x = clampf(p.x, -WELL_SIDE, WELL_SIDE)
	p.z = maxf(p.z, -WELL_DEEP if p.y < -LIP_DROP - 9.0 else -WELL_FAR)
	return _mouth + p


func _write() -> void:
	var turn := ROLL * smoothstep(0.3, 3.4, _time)
	var last := Vector3.ZERO
	var ups := PackedVector3Array()
	for i in NODES:
		var ahead := (_at[maxi(i - 1, 0)] - _at[mini(i + 1, NODES - 1)]).normalized()
		var up := _up[i] - ahead * _up[i].dot(ahead)
		up = up.normalized() if up.length_squared() > 0.0001 else last
		_up[i] = up
		last = up
		ups.append(up.rotated(ahead, turn * smoothstep(float(HELD_FROM), 14.0, float(i)) * sin(float(i) * 0.16 + 0.7)))
	var top := int(_head_s) + 4
	for k in range(int(_head_s) - (HELD_FROM + 1) * int(GAP), top + 1):
		if k < 0 or k >= _path.points.size():
			continue
		var x := (_head_s - float(k)) / GAP
		if x < 0.0:
			_path.points[k] = _at[0] + (_at[0] - _at[1]) * -x
			_path.ups[k] = ups[0]
			continue
		var i := int(x)
		var f := x - float(i)
		var a := _at[maxi(i - 1, 0)] if i > 0 else _at[0] * 2.0 - _at[1]
		_path.points[k] = _at[i].cubic_interpolate(_at[i + 1], a, _at[i + 2], f)
		_path.ups[k] = ups[i].lerp(ups[i + 1], f).normalized()


func get_range() -> Vector2i:
	return Vector2i(maxi(int(_head_s) - (HELD_FROM + 1) * int(GAP), 0), mini(int(_head_s) + 4, _path.points.size() - 1))
