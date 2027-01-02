class_name AuroraStrikes
extends Node3D


enum Kind { WALL, RAY, RING, TIDE, SECTOR }

const LABEL := "AURORA"
const BUDGET := 20
const WARN_TALL := 0.34
const RISE_SEC := 0.14
const FADE_SEC := 0.45
const RAY_TALL := 44.0
const TIDE_RINGS := 5
const FAR_SOUND := 120.0

var harm: float = 24.0
var slope_from: float = INF
var slope: float = 0.0
var centre: Vector3 = Vector3.ZERO
var body: AuroraBody
var touched: int = 0

var _live: Array[Dictionary] = []
var _free: PackedInt32Array = PackedInt32Array()
var _said: float = 0.0


func _ready() -> void:
	body = AuroraBody.new()
	body.stir = 0.05
	add_child(body)
	body.setup(BUDGET)
	for i in BUDGET:
		_free.append(i)
		body.set_param(i, &"pleat", 0.14)
		body.set_param(i, &"near_fade", 0.7)


func clear() -> void:
	_live.clear()
	_free.clear()
	for i in BUDGET:
		_free.append(i)
	body.clear()


func is_idle() -> bool:
	return _live.is_empty()


func count() -> int:
	return _live.size()


func _add(kind: Kind, need: int, data: Dictionary) -> Dictionary:
	if _free.size() < need:
		return {}
	var took := PackedInt32Array()
	for i in need:
		took.append(_free[_free.size() - 1])
		_free.remove_at(_free.size() - 1)
	data["kind"] = kind
	data["ribbons"] = took
	data["t"] = 0.0
	data["new"] = true
	data["rang"] = false
	_live.append(data)
	return data


func wall(a: Vector3, b: Vector3, low: float, high: float, warn: float, hold: float, drift: Vector3 = Vector3.ZERO, sway: Vector3 = Vector3.ZERO) -> Dictionary:
	return _add(Kind.WALL, 1, {"a": a, "b": b, "low": low, "high": high, "warn": warn, "hold": hold, "drift": drift, "sway": sway, "thick": 0.42})


func spoke(at: Vector3, angle: float, from: float, to: float, low: float, high: float, warn: float, hold: float, rate: float) -> Dictionary:
	return _add(Kind.WALL, 1, {"pivot": at, "angle": angle, "from": from, "to": to, "a": at, "b": at, "low": low, "high": high, "warn": warn, "hold": hold, "drift": Vector3.ZERO, "sway": Vector3.ZERO, "rate": rate, "thick": 0.46})


func ray(at: Vector3, radius: float, warn: float, hold: float, drift: Vector3 = Vector3.ZERO) -> Dictionary:
	return _add(Kind.RAY, 1, {"at": at, "r": radius, "warn": warn, "hold": hold, "drift": drift})


func ring(at: Vector3, from: float, to: float, sec: float, high: float, warn: float, gap_at: float = 0.0, gap: float = 0.0, turn: float = 0.0) -> Dictionary:
	return _add(Kind.RING, 2, {"at": at, "from": from, "to": to, "sec": sec, "high": high, "warn": warn, "hold": sec, "gap_at": gap_at, "gap": gap, "turn": turn, "r": from})


func tide(inner: float, outer: float, high: float, warn: float, hold: float) -> Dictionary:
	return _add(Kind.TIDE, TIDE_RINGS, {"inner": inner, "outer": outer, "high": high, "warn": warn, "hold": hold})


func sector(angle: float, width: float, outer: float, high: float, warn: float, hold: float) -> Dictionary:
	return _add(Kind.SECTOR, 3, {"angle": angle, "width": width, "outer": outer, "high": high, "warn": warn, "hold": hold})


func stop(strike: Dictionary) -> void:
	if strike.is_empty():
		return
	strike["hold"] = minf(strike["hold"], maxf(0.0, float(strike["t"]) - float(strike["warn"])))


func get_ground(r: float) -> float:
	return maxf(0.0, r - slope_from) * slope if slope_from < INF else 0.0


func _get_way(angle: float) -> Vector3:
	return Vector3(sin(angle), 0.0, cos(angle))


func advance(delta: float, player: PlayerController) -> void:
	_said = maxf(0.0, _said - delta)
	for n in range(_live.size() - 1, -1, -1):
		var q := _live[n]
		q["t"] = float(q["t"]) + delta
		var t: float = q["t"]
		var left: float = float(q["warn"]) + float(q["hold"]) - t
		if left < -FADE_SEC:
			for i: int in q["ribbons"]:
				body.dim(i)
				_free.append(i)
			_live.remove_at(n)
			continue
		var on := t - float(q["warn"])
		var burns := on >= 0.0 and left > 0.0
		if on >= 0.0 and not q["rang"]:
			q["rang"] = true
			_ring_out(q, player)
		_move(q, on, delta)
		_draw(q, on, left)
		if burns and player != null and not player.is_dead and _is_touching(q, player):
			touched += 1
			player.take_damage(harm, _get_from(q, player), 0.0, LABEL)
	body.advance(delta)


func _ring_out(q: Dictionary, player: PlayerController) -> void:
	if _said > 0.0 or player == null or q.has("quiet"):
		return
	_said = 0.09
	var at := _get_from(q, player)
	if at.distance_to(player.global_position) < FAR_SOUND:
		KineticAudio.play_world_3d("aurora_lash_0%d" % (randi() % 3 + 1), at, -9.0, 1.0, 0.10, 16.0, FAR_SOUND, KineticAudio.BUS_WORLD)


func _get_from(q: Dictionary, player: PlayerController) -> Vector3:
	var feet := player.global_position
	match q["kind"] as Kind:
		Kind.WALL:
			return Geometry3D.get_closest_point_to_segment(feet, q["a"], q["b"])
		Kind.RAY:
			return q["at"]
		Kind.RING:
			return q["at"]
	return feet - Vector3(0.0, 0.5, 0.0)


func _move(q: Dictionary, on: float, delta: float) -> void:
	if on <= 0.0 and not q.has("pivot"):
		return
	match q["kind"] as Kind:
		Kind.WALL:
			if q.has("pivot"):
				if on > 0.0:
					q["angle"] = float(q["angle"]) + float(q["rate"]) * delta
				var way := _get_way(q["angle"])
				var r0: float = q["from"]
				var r1: float = q["to"]
				q["a"] = (q["pivot"] as Vector3) + way * r0 + Vector3(0.0, get_ground(r0), 0.0)
				q["b"] = (q["pivot"] as Vector3) + way * r1 + Vector3(0.0, get_ground(r1), 0.0)
			else:
				var step := (q["drift"] as Vector3) * delta
				if q["sway"] != Vector3.ZERO:
					step += (q["sway"] as Vector3) * cos(on * 2.4) * 2.4 * delta
				q["a"] = (q["a"] as Vector3) + step
				q["b"] = (q["b"] as Vector3) + step
		Kind.RAY:
			q["at"] = (q["at"] as Vector3) + (q["drift"] as Vector3) * delta
		Kind.RING:
			q["r"] = lerpf(q["from"], q["to"], clampf(on / float(q["sec"]), 0.0, 1.0))
			q["gap_at"] = float(q["gap_at"]) + float(q["turn"]) * delta


func _draw(q: Dictionary, on: float, left: float) -> void:
	var up := smoothstep(0.0, RISE_SEC, on)
	var fade := clampf(1.0 + minf(left, 0.0) / FADE_SEC, 0.0, 1.0)
	var beat := 0.55 + 0.30 * sin(float(q["t"]) * 17.0)
	var lit := lerpf(beat * smoothstep(0.0, 0.2, float(q["t"])), 1.25, up) * fade
	var heat := lerpf(0.55, 1.0, up)
	var pull := 46.0
	var took: PackedInt32Array = q["ribbons"]
	var lines: Array[PackedVector3Array] = []
	var tall := 0.0
	var rise := PackedVector3Array([Vector3.UP])
	match q["kind"] as Kind:
		Kind.WALL:
			var low: float = q["low"]
			tall = lerpf(WARN_TALL, float(q["high"]) - low, up)
			var lift := Vector3(0.0, low, 0.0)
			if float(q["high"]) > 8.0 and low <= 0.01:
				tall = lerpf(WARN_TALL, 11.0, up)
			if low > 0.5:
				tall = lerpf(WARN_TALL, maxf(float(q["high"]) - low, 1.2), up)
			lines.append(AuroraBody.spread(PackedVector3Array([(q["a"] as Vector3) + lift, (q["b"] as Vector3) + lift])))
		Kind.RAY:
			var at: Vector3 = q["at"]
			var loop := PackedVector3Array()
			var r: float = float(q["r"]) * lerpf(1.0 - 0.55 * clampf(float(q["t"]) / maxf(float(q["warn"]), 0.01), 0.0, 1.0), 0.86, up)
			for i in AuroraBody.POINTS:
				var a := TAU * 1.06 * float(i) / float(AuroraBody.POINTS - 1) + float(q["t"]) * 2.0
				loop.append(at + _get_way(a) * r)
			lines.append(loop)
			tall = lerpf(WARN_TALL * 1.4, RAY_TALL, up)
		Kind.RING:
			var r: float = q["r"]
			var gap: float = q["gap"]
			var start: float = float(q["gap_at"]) + gap * 0.5
			var sweep := (TAU - gap) * 0.5
			for half in 2:
				var line := PackedVector3Array()
				for i in AuroraBody.POINTS:
					var a := start + sweep * (float(half) + float(i) / float(AuroraBody.POINTS - 1) * (1.0 if gap > 0.0 else 1.05))
					line.append(_on_ground(q["at"], _get_way(a) * r))
				lines.append(line)
			tall = lerpf(WARN_TALL, q["high"], up)
		Kind.TIDE:
			for k in TIDE_RINGS:
				var r := lerpf(q["inner"], q["outer"], (float(k) + 0.5) / float(TIDE_RINGS))
				var line := PackedVector3Array()
				for i in AuroraBody.POINTS:
					var a := TAU * 1.05 * float(i) / float(AuroraBody.POINTS - 1) + float(q["t"]) * (0.5 if k % 2 == 0 else -0.4)
					line.append(_on_ground(centre, _get_way(a) * (r + 0.5 * sin(a * 6.0 + float(q["t"]) * 3.0))))
				lines.append(line)
			tall = lerpf(WARN_TALL, float(q["high"]) * 1.5, up)
		Kind.SECTOR:
			for k in 3:
				var a := float(q["angle"]) + float(q["width"]) * (float(k) - 1.0) * 0.46
				var line := PackedVector3Array()
				for i in AuroraBody.POINTS:
					var f := float(i) / float(AuroraBody.POINTS - 1)
					line.append(_on_ground(centre, _get_way(a + 0.07 * sin(f * 9.0 + float(q["t"]) * 5.0)) * lerpf(1.2, q["outer"], f)))
				lines.append(line)
			tall = lerpf(WARN_TALL, float(q["high"]) * 1.3, up)
	if q["new"]:
		for i in lines.size():
			body.set_param(took[i], &"near_fade", 3.4 if q["kind"] == Kind.RAY else 1.1)
	for i in lines.size():
		body.aim(took[i], lines[i], PackedFloat32Array([tall]), rise, lit, pull, heat)
		if q["new"]:
			body.snap(took[i])
			body._glow[took[i]] = 0.0
	q["new"] = false


func _on_ground(at: Vector3, off: Vector3) -> Vector3:
	var p := at + off
	var r := Vector2(p.x - centre.x, p.z - centre.z).length()
	if slope_from < INF:
		p.y = centre.y + get_ground(r)
	p.y += 0.04
	return p


func _is_touching(q: Dictionary, player: PlayerController) -> bool:
	var feet := player.global_position
	var head := feet.y + (0.86 if player._is_sliding else 1.66)
	match q["kind"] as Kind:
		Kind.WALL:
			var a: Vector3 = q["a"]
			var b: Vector3 = q["b"]
			var near := Geometry2D.get_closest_point_to_segment(Vector2(feet.x, feet.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
			if near.distance_to(Vector2(feet.x, feet.z)) > float(q["thick"]):
				return false
			var along := Vector2(b.x - a.x, b.z - a.z)
			var f := clampf((near - Vector2(a.x, a.z)).dot(along) / maxf(along.length_squared(), 0.001), 0.0, 1.0)
			var base := lerpf(a.y, b.y, f)
			return feet.y < base + float(q["high"]) - 0.06 and head > base + float(q["low"]) + 0.04
		Kind.RAY:
			var at: Vector3 = q["at"]
			return Vector2(feet.x - at.x, feet.z - at.z).length() < float(q["r"]) * 0.86 + 0.12 and feet.y > at.y - 3.0
		Kind.RING:
			var at: Vector3 = q["at"]
			var off := Vector2(feet.x - at.x, feet.z - at.z)
			if absf(off.length() - float(q["r"])) > 0.52:
				return false
			if float(q["gap"]) > 0.0 and absf(angle_difference(atan2(off.x, off.y), q["gap_at"])) < float(q["gap"]) * 0.5:
				return false
			return feet.y < _on_ground(at, Vector3(off.x, 0.0, off.y)).y + float(q["high"]) - 0.1
		Kind.TIDE:
			var off := Vector2(feet.x - centre.x, feet.z - centre.z).length()
			return off > float(q["inner"]) and off < float(q["outer"]) and feet.y < centre.y + get_ground(off) + float(q["high"])
		Kind.SECTOR:
			var off := Vector2(feet.x - centre.x, feet.z - centre.z)
			return off.length() < float(q["outer"]) and absf(angle_difference(atan2(off.x, off.y), q["angle"])) < float(q["width"]) * 0.5 and feet.y < centre.y + get_ground(off.length()) + float(q["high"])
	return false
