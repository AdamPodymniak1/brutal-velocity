class_name AuroraForms
extends RefCounted


const RIBBONS := 14

var body: AuroraBody
var hearts: PackedVector3Array = PackedVector3Array()
var clock: float = 0.0
var pull: float = 5.0
var glow: float = 1.0
var heat: float = 0.0

var _at: Transform3D = Transform3D.IDENTITY
var _path: Callable = Callable()
var _size: float = 1.0
var _next: int = 0


func _init(to: AuroraBody) -> void:
	body = to


func begin(at: Transform3D, size: float, path: Callable = Callable()) -> void:
	_at = at
	_size = size
	_path = path
	_next = 0
	hearts.clear()


func finish() -> void:
	for i in range(_next, RIBBONS):
		body.dim(i)


func put(p: Vector3) -> Vector3:
	if _path.is_valid():
		var seat: Transform3D = _path.call(p.z * _size)
		return seat * Vector3(p.x * _size, p.y * _size, 0.0)
	return _at * (p * _size)


func turn(way: Vector3, z: float = 0.0) -> Vector3:
	if _path.is_valid():
		return ((_path.call(z * _size) as Transform3D).basis * way).normalized()
	return (_at.basis * way).normalized()


func lay(points: Array, tall: Array, rise: Array, lit: float = 1.0) -> void:
	if _next >= RIBBONS:
		return
	var line := PackedVector3Array()
	for p: Vector3 in points:
		line.append(put(p))
	var high := PackedFloat32Array()
	for h: float in tall:
		high.append(h * _size)
	var way := PackedVector3Array()
	for i in rise.size():
		var z := (points[mini(roundi(float(i) * float(points.size() - 1) / maxf(float(rise.size() - 1), 1.0)), points.size() - 1)] as Vector3).z
		way.append(turn(rise[i], z))
	body.aim(_next, line, high, way, lit * glow, pull, heat)
	_next += 1


static func arc(from: Vector3, mid: Vector3, to: Vector3, count: int = 9) -> Array:
	var out := []
	for i in count:
		var f := float(i) / float(count - 1)
		out.append(from.lerp(mid, f).lerp(mid.lerp(to, f), f))
	return out


func knot(turn_now: float, parts: int = 9, wind: Vector2 = Vector2(2.0, 3.0), fat: float = 2.1) -> void:
	for n in parts:
		var line := []
		var rise := []
		for i in 12:
			var a := TAU * (float(n) + float(i) / 11.0 * 1.16) / float(parts)
			var ring := 4.6 + fat * cos(wind.y * a + turn_now)
			var p := Vector3(sin(wind.x * a + turn_now * 0.4) * ring, fat * 1.25 * sin(wind.y * a + turn_now), cos(wind.x * a + turn_now * 0.4) * ring)
			line.append(p)
			rise.append((p - Vector3(p.x, 0.0, p.z).normalized() * 4.6).normalized())
		lay(line, [1.1, 1.9, 1.3], rise, 1.05)
	for k in 3:
		var line := []
		for i in 9:
			var a := TAU * (float(i) / 8.0 * 0.8 + float(k) / 3.0) - turn_now * 1.3
			line.append(Vector3(sin(a) * 1.7, 0.7 * sin(a * 2.0 + turn_now), cos(a) * 1.7))
		lay(line, [0.7, 1.1, 0.4], [Vector3.UP], 1.3)
	hearts.append(put(Vector3.ZERO))


func wheel(spin: float, arms: int = 6, lean: float = 0.0, reach: float = 9.0) -> void:
	for n in arms:
		for deep: float in [0.0, 1.0]:
			var line := []
			for i in 10:
				var f := float(i) / 9.0
				var a := spin + TAU * float(n) / float(arms) + f * 2.1 + deep * 0.34
				var r := 0.9 + (reach - deep * 1.6) * f
				line.append(Vector3(sin(a) * r, lean * r * sin(a - spin) + 0.9 * sin(f * 5.0 - spin * 2.0) * f + deep * 0.9, cos(a) * r))
			lay(line, [2.6, 2.1 - deep * 0.7, 1.3, 0.3], [Vector3(0.0, 1.0, 0.0), Vector3(sin(spin), 1.0, cos(spin))], 1.05 - 0.35 * deep)
	hearts.append(put(Vector3(0.0, 1.2, 0.0)))


func bell(pulse: float, drift: Vector3 = Vector3.ZERO) -> void:
	var tight := 0.5 + 0.5 * sin(pulse)
	var rim := lerpf(5.6, 4.1, tight)
	for n in 5:
		var line := []
		for i in 9:
			var a := TAU * (float(n) + float(i) / 8.0 * 1.12) / 5.0 + clock * 0.13
			line.append(Vector3(sin(a) * rim, 0.45 * sin(a * 5.0 + clock * 1.6), cos(a) * rim))
		var fan := []
		for i in 5:
			var a := TAU * (float(n) + float(i) / 4.0 * 1.12) / 5.0 + clock * 0.13
			fan.append(Vector3(-sin(a) * 0.82, lerpf(0.62, 1.05, tight), -cos(a) * 0.82))
		lay(line, [lerpf(6.0, 6.6, tight)], fan, 0.95)
	for n in 8:
		var a := TAU * float(n) / 8.0 + clock * 0.13
		var line := []
		for i in 9:
			var f := float(i) / 8.0
			var r := rim * lerpf(0.94, 0.45, f)
			var sway := Vector3(sin(clock * 1.3 - f * 4.2 + n), 0.0, cos(clock * 1.1 - f * 3.6 + n * 1.7)) * 1.5 * f - drift * 2.4 * f * f
			line.append(Vector3(sin(a) * r, -9.5 * f - 0.6 * tight * f, cos(a) * r) + sway)
		lay(line, [0.9, 1.6, 1.0, 0.2], [Vector3(cos(a), 0.0, -sin(a))], 0.85)
	hearts.append(put(Vector3(0.0, 1.9 + 0.6 * tight, 0.0)))


func shell(grow: float, turn_now: float) -> void:
	for n in 7:
		for deep in 2:
			var line := []
			var rise := []
			for i in 10:
				var q := (float(n) + float(i) / 9.0 * 1.14) / 7.0
				var a := turn_now + q * TAU * 2.35
				var r := 0.7 * exp(q * 2.35) * grow
				line.append(Vector3(sin(a) * r, cos(a) * r, (-1.2 - 1.6 * q) if deep == 0 else (1.2 + 1.6 * q)))
				rise.append(Vector3(sin(a) * 0.35, cos(a) * 0.35, 1.0 if deep == 0 else -1.0))
			lay(line, [0.9 + 1.5 * float(n) / 6.0, 1.3 + 1.7 * float(n) / 6.0], rise, 1.0 - 0.25 * deep)
	hearts.append(put(Vector3.ZERO))


func rings(turn_now: float, open: float = 1.0) -> void:
	for n in 7:
		var tilt := Basis(Vector3(1.0, 0.0, 0.0), turn_now * (0.5 + 0.17 * n) + float(n) * 0.9) * Basis(Vector3(0.0, 0.0, 1.0), turn_now * (0.31 - 0.09 * n) + float(n) * 1.7)
		var r := (1.9 + 0.95 * float(n)) * open
		for half in 2:
			var line := []
			var rise := []
			for i in 13:
				var a := PI * (float(i) / 12.0 * 1.06 + float(half))
				var out := tilt * Vector3(sin(a), 0.0, cos(a))
				line.append(out * r)
				rise.append(out)
			lay(line, [0.55 + 0.16 * n], rise, 1.15 - 0.05 * n)
	hearts.append(put(Vector3.ZERO))


func spire(turn_now: float, tall: float = 26.0, lift: float = 0.5) -> void:
	for n in 2:
		for part in 4:
			var line := []
			var rise := []
			for i in 12:
				var f := (float(part) + float(i) / 11.0 * 1.1) / 4.0
				var a := turn_now + f * TAU * 2.2 + PI * float(n)
				var r := 2.0 + 1.5 * sin(f * 5.2 + turn_now * 0.6) * f + 1.8 * (1.0 - f) * (1.0 - f)
				line.append(Vector3(sin(a) * r, f * tall, cos(a) * r))
				rise.append(Vector3(sin(a), 0.35, cos(a)))
			lay(line, [1.6, 2.3, 1.7], rise, 1.0)
	for n in 6:
		var a := TAU * float(n) / 6.0 - turn_now * 0.5
		var line := []
		for i in 7:
			var f := float(i) / 6.0
			line.append(Vector3(sin(a + f * 1.1) * (3.4 + 7.5 * f * f), tall * (0.25 + 0.95 * f), cos(a + f * 1.1) * (3.4 + 7.5 * f * f)))
		lay(line, [0.8, 2.6, 4.6], [Vector3(cos(a), 0.15, -sin(a))], 0.55)
	hearts.append(put(Vector3(0.0, lerpf(1.6, tall * 0.42, lift), 0.0)))


func funnel(reach: float, wide: Callable, turn_now: float, bite: float = 0.0, strands: int = 10) -> void:
	for n in strands:
		var inner := n % 3 == 2
		var line := []
		var tall := []
		var rise := []
		for i in 24:
			var f := float(i) / 23.0
			var room: float = wide.call(f * reach * _size)
			var mouth := 1.0 + (0.55 - 1.0 * bite) * pow(1.0 - f, 6.0)
			var r := room * (0.50 if inner else 1.0) * lerpf(1.0, 0.45, f * f) * mouth / _size
			var a := TAU * float(n) / float(strands) + f * (4.4 if inner else 2.9) - turn_now * (1.6 if inner else 1.0)
			var out := Vector3(sin(a), cos(a), 0.0)
			line.append(out * r + Vector3(0.0, 0.0, f * reach - (1.5 + 2.5 * bite) * pow(1.0 - f, 5.0) * (1.0 + 0.5 * sin(turn_now * 3.0 + n))))
			tall.append(room / _size * (0.55 if inner else 0.75) * sin(PI * pow(clampf(f + 0.03, 0.0, 1.0), 0.55)))
			rise.append(Vector3(cos(a) * 0.9 + sin(a) * 0.25, -sin(a) * 0.9 + cos(a) * 0.25, 0.0))
		lay(line, tall, rise, 1.1 if inner else 0.85)
	hearts.append(put(Vector3.ZERO))


func loom(wide: float, deep: float, swing: float, rows: int = 10) -> void:
	for n in rows:
		var z := lerpf(-deep, deep, float(n) / float(rows - 1)) * 0.5
		var line := []
		for i in 13:
			var f := float(i) / 12.0 * 2.0 - 1.0
			line.append(Vector3(f * wide * 0.5, 1.6 * sin(f * 3.2 + swing + n * 0.7) + 0.7 * sin(f * 7.0 - swing * 1.4), z + 0.9 * sin(f * 4.0 + swing * 0.8 + n)))
		lay(line, [1.2, 3.0, 4.4, 3.2, 1.0], [Vector3(0.0, 1.0, 0.25 * sin(swing + n))], 0.9)
	hearts.append(put(Vector3(0.0, 1.5, 0.0)))


func nave(wide: float, tall: float, deep: float, sway: float, arches: int = 7) -> void:
	for n in arches:
		var z := -deep * float(n) / float(arches - 1)
		for s: float in [-1.0, 1.0]:
			var tip := Vector3(sin(sway + n * 0.8) * 0.9, tall, z)
			lay([Vector3(s * wide * 0.5, 0.0, z), Vector3(s * wide * 0.54, tall * 0.34, z), Vector3(s * wide * 0.40, tall * 0.70, z), tip, tip + Vector3(-s * wide * 0.10, -tall * 0.06, 0.0)], [tall * 0.10, tall * 0.16, tall * 0.22, tall * 0.30, tall * 0.12], [Vector3(s * 0.9, 0.35, -0.3), Vector3(s * 0.5, 0.9, -0.3), Vector3(0.0, 1.0, -0.2)], 0.9)


func bloom(open: float, petals: int = 9, spin: float = 0.0) -> void:
	for i in petals:
		var a := TAU * float(i) / float(petals) + spin
		var out := Vector3(sin(a), 0.0, cos(a))
		var wide := Vector3(cos(a), 0.0, -sin(a))
		var far := lerpf(1.2, 7.5, open)
		var top := lerpf(8.5, 2.4, open)
		lay([out * 0.3, out * (far * 0.45) + Vector3(0.0, top * 0.5, 0.0) + wide * 0.8, out * far * 0.85 + Vector3(0.0, top, 0.0) + wide * 0.5, out * far * 1.2 + Vector3(0.0, top * lerpf(1.3, 0.55, open), 0.0)], [0.5, 2.6, 3.0, 0.4], [(wide + Vector3(0.0, 0.3, 0.0)).normalized()], 1.0)
	var ring := []
	for i in 13:
		var a := TAU * float(i) / 12.0 - spin
		ring.append(Vector3(sin(a) * 1.3, 0.4, cos(a) * 1.3))
	lay(ring, [3.4 - 1.4 * open], [Vector3.UP], 1.3)
	hearts.append(put(Vector3(0.0, 1.9, 0.0)))


func crown(radius: float, tall: float, spin: float, parts: int = 6, gap: float = 0.10) -> void:
	for i in parts:
		var line := []
		for k in 12:
			var a := spin + TAU * (float(i) + lerpf(gap, 1.0 - gap, float(k) / 11.0)) / float(parts)
			line.append(Vector3(sin(a) * radius, 0.0, cos(a) * radius))
		lay(line, [tall * 0.8, tall, tall * 1.15, tall * 0.9], [Vector3.UP], 1.0)
	hearts.append(put(Vector3(0.0, 2.0, 0.0)))
