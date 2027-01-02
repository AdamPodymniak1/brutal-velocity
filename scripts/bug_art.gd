class_name BugArt
extends RefCounted


const IRON := Color(0.25, 0.24, 0.235)
const DARK := Color(0.085, 0.085, 0.09)
const CHROME := Color(0.62, 0.62, 0.60)
const RUBBER := Color(0.105, 0.10, 0.10)
const MEAT := Color(0.33, 0.085, 0.07)
const RAW := Color(0.45, 0.135, 0.105)
const FAT := Color(0.78, 0.62, 0.48)
const BONE := Color(0.84, 0.78, 0.64)
const RUST := Color(0.42, 0.23, 0.13)
const GLASS := Color(0.07, 0.085, 0.09)
const CAR := Color(0.46, 0.57, 0.60)
const CAR_DEEP := Color(0.32, 0.41, 0.44)
const OLIVE := Color(0.33, 0.36, 0.22)
const OLIVE_DEEP := Color(0.24, 0.265, 0.165)

static var _made: Dictionary = {}
static var _mat: StandardMaterial3D
static var _rng := RandomNumberGenerator.new()


static func get_paint() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.albedo_texture = load("res://assets/textures/interior/peeling_paint.png")
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_mat.roughness = 0.6
		_mat.metallic = 0.18
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.emission_enabled = true
		_mat.emission = Color(0.040, 0.034, 0.030)
	return _mat


static func get_part(key: String) -> ArrayMesh:
	if not _made.has(key):
		_rng.seed = hash(key)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match key:
			"car_head":
				_car_head(st)
			"car_body":
				_car_body(st)
			"car_tail":
				_car_tail(st)
			"car_door":
				_door(st, CAR, CAR_DEEP)
			"rack_head":
				_truck_head(st)
			"rack_body":
				_truck_body(st)
			"rack_tail":
				_truck_tail(st)
			"rack_door":
				_door(st, OLIVE, OLIVE_DEEP)
			"rack_rails":
				_rails(st)
			"rocket":
				_rocket(st)
			"jaw":
				_jaw(st)
			"tooth":
				tube(st, Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 0.16, 0.01, 4, BONE)
		var mesh := st.commit()
		mesh.surface_set_material(0, get_paint())
		_made[key] = mesh
	return _made[key]


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, mid: Vector3, col: Color) -> void:
	var n := (b - a).cross(d - a)
	if n.length_squared() < 0.0000001:
		n = (c - b).cross(d - b)
	n = n.normalized()
	var face := (a + b + c + d) * 0.25
	var flip := n.dot(face - mid) < 0.0
	if flip:
		n = -n
	var wide := maxf(a.distance_to(b), 0.05)
	var tall := maxf(a.distance_to(d), 0.05)
	var at := Vector2(_rng.randf(), _rng.randf())
	var uv := [at, at + Vector2(wide * 0.6, 0.0), at + Vector2(wide, tall) * 0.6, at + Vector2(0.0, tall * 0.6)]
	var p := [a, b, c, d]
	var shade := _rng.randf_range(0.90, 1.08)
	for k: int in ([0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]):
		var low := clampf(((p[k] as Vector3).y - mid.y) * 0.5 + 0.92, 0.72, 1.08)
		st.set_normal(n)
		st.set_color(Color(col.r * shade * low, col.g * shade * low, col.b * shade * low))
		st.set_uv(uv[k])
		st.add_vertex(p[k])


static func box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, turn: Vector3 = Vector3.ZERO, top: Vector2 = Vector2.ONE, shift: Vector2 = Vector2.ZERO) -> void:
	var basis := Basis.from_euler(turn * PI / 180.0)
	var h := size * 0.5
	var c: Array[Vector3] = []
	for y: float in [-1.0, 1.0]:
		var k := top if y > 0.0 else Vector2.ONE
		var s := shift if y > 0.0 else Vector2.ZERO
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			c.append(at + basis * Vector3(q.x * h.x * k.x + s.x, y * h.y, q.y * h.z * k.y + s.y))
	for f: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		_quad(st, c[f[0]], c[f[1]], c[f[2]], c[f[3]], at, col)


static func tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, capped: bool = true) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3(0.31, 0.12, 0.94) if absf(up.z) < 0.9 else Vector3.UP).normalized()
	var other := up.cross(side)
	var mid := (a + b) * 0.5
	for i in sides:
		var p := side * cos(TAU * i / sides) + other * sin(TAU * i / sides)
		var q := side * cos(TAU * (i + 1) / sides) + other * sin(TAU * (i + 1) / sides)
		_quad(st, a + p * r0, a + q * r0, b + q * r1, b + p * r1, mid, col)
		if capped:
			for cap: Array in [[a, r0], [b, r1]]:
				if float(cap[1]) > 0.02:
					_quad(st, cap[0], cap[0] + p * float(cap[1]), cap[0] + q * float(cap[1]), cap[0], mid, col)


static func pipe(st: SurfaceTool, pts: Array, r0: float, r1: float, sides: int, col: Color) -> void:
	for i in pts.size() - 1:
		var f := float(i) / float(pts.size() - 1)
		var g := float(i + 1) / float(pts.size() - 1)
		tube(st, pts[i], pts[i + 1], lerpf(r0, r1, f), lerpf(r0, r1, g), sides, col, i == 0 or i == pts.size() - 2)


static func lump(st: SurfaceTool, at: Vector3, size: Vector3, col: Color) -> void:
	var rows := 4
	var cols := 6
	var wob: Array[float] = []
	for i in (rows + 1) * cols:
		wob.append(_rng.randf_range(0.82, 1.14))
	var put := func(i: int, j: int) -> Vector3:
		var a := PI * float(i) / float(rows)
		var b := TAU * float(j % cols) / float(cols)
		var w: float = wob[i * cols + j % cols] if i > 0 and i < rows else 1.0
		return at + Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * size * w
	for i in rows:
		for j in cols:
			_quad(st, put.call(i, j), put.call(i, j + 1), put.call(i + 1, j + 1), put.call(i + 1, j), at, col.lerp(FAT, 0.35 if _rng.randf() < 0.14 else 0.0))


static func wheel(st: SurfaceTool, at: Vector3, axis: Vector3, r: float, w: float) -> void:
	var half := axis.normalized() * w * 0.5
	tube(st, at - half, at + half, r, r, 10, RUBBER)
	tube(st, at - half * 1.12, at + half * 1.12, r * 0.60, r * 0.60, 8, CHROME.darkened(0.25))
	tube(st, at - half * 1.3, at + half * 1.3, r * 0.20, r * 0.20, 6, RUST)


static func _car_head(st: SurfaceTool) -> void:
	box(st, Vector3(0.0, 0.14, 0.05), Vector3(1.30, 0.26, 1.24), CAR, Vector3(7.0, 0.0, 0.0), Vector2(0.86, 0.92))
	box(st, Vector3(0.0, 0.30, 0.10), Vector3(0.42, 0.08, 1.0), CAR_DEEP, Vector3(7.0, 0.0, 0.0), Vector2(0.7, 0.9))
	for s: float in [-1.0, 1.0]:
		box(st, Vector3(s * 0.66, -0.06, 0.02), Vector3(0.28, 0.44, 1.30), CAR_DEEP if s > 0.0 else CAR, Vector3(3.0, 0.0, s * -5.0), Vector2(0.72, 0.95))
		tube(st, Vector3(s * 0.50, -0.02, -0.56), Vector3(s * 0.50, -0.02, -0.74), 0.235, 0.215, 10, CHROME)
	box(st, Vector3(0.0, -0.06, -0.62), Vector3(0.66, 0.34, 0.12), DARK)
	for i in 5:
		box(st, Vector3(0.0, -0.20 + 0.075 * i, -0.695), Vector3(0.64, 0.024, 0.05), CHROME)
	box(st, Vector3(0.0, -0.34, 0.06), Vector3(0.82, 0.36, 0.98), IRON, Vector3.ZERO, Vector2(1.2, 1.0))
	tube(st, Vector3(-0.2, -0.50, -0.42), Vector3(-0.2, -0.50, 0.5), 0.13, 0.13, 7, RUST)
	tube(st, Vector3(0.24, -0.46, -0.30), Vector3(0.24, -0.46, 0.4), 0.09, 0.11, 6, CHROME.darkened(0.4))
	wheel(st, Vector3(-0.86, -0.34, 0.16), Vector3(1.0, 0.12, 0.05), 0.35, 0.22)
	lump(st, Vector3(0.84, -0.30, 0.16), Vector3(0.20, 0.24, 0.26), RAW)
	lump(st, Vector3(0.0, 0.02, 0.62), Vector3(0.50, 0.34, 0.24), MEAT)
	lump(st, Vector3(-0.3, -0.36, 0.60), Vector3(0.24, 0.20, 0.22), RAW)
	lump(st, Vector3(0.0, -0.44, -0.56), Vector3(0.30, 0.16, 0.22), RAW)
	for s: float in [-1.0, 1.0]:
		pipe(st, [Vector3(s * 0.44, 0.24, 0.20), Vector3(s * 0.62, 0.78, 0.02), Vector3(s * 0.84, 1.10, -0.44), Vector3(s * 0.98, 1.12, -0.96)], 0.022, 0.008, 4, CHROME)
	for i in 4:
		tube(st, Vector3(-0.27 + 0.18 * i, -0.30, -0.64), Vector3(-0.25 + 0.17 * i, -0.50, -0.78), 0.045, 0.004, 4, BONE)


static func _truck_head(st: SurfaceTool) -> void:
	box(st, Vector3(0.0, 0.10, 0.06), Vector3(0.78, 0.62, 1.34), OLIVE, Vector3(4.0, 0.0, 0.0), Vector2(0.72, 0.96))
	for s: float in [-1.0, 1.0]:
		pipe(st, [Vector3(s * 0.66, -0.50, -0.70), Vector3(s * 0.68, -0.16, -0.50), Vector3(s * 0.70, -0.04, -0.06), Vector3(s * 0.70, -0.16, 0.42), Vector3(s * 0.70, -0.44, 0.66)], 0.17, 0.17, 6, OLIVE_DEEP)
		tube(st, Vector3(s * 0.52, 0.16, -0.44), Vector3(s * 0.52, 0.14, -0.72), 0.16, 0.22, 10, OLIVE_DEEP)
		for i in 4:
			box(st, Vector3(s * 0.40, 0.12, -0.28 + 0.20 * i), Vector3(0.03, 0.30, 0.07), DARK, Vector3(0.0, 0.0, s * 6.0))
	box(st, Vector3(0.0, 0.06, -0.63), Vector3(0.66, 0.66, 0.10), DARK, Vector3.ZERO, Vector2(0.72, 1.0))
	for i in 6:
		box(st, Vector3(-0.25 + 0.10 * i, 0.06, -0.69), Vector3(0.036, 0.60, 0.05), OLIVE_DEEP)
	tube(st, Vector3(0.0, 0.42, -0.62), Vector3(0.0, 0.54, -0.62), 0.05, 0.03, 6, CHROME)
	box(st, Vector3(0.0, -0.32, 0.02), Vector3(0.72, 0.30, 1.04), IRON)
	wheel(st, Vector3(0.90, -0.40, 0.12), Vector3(1.0, -0.10, -0.05), 0.40, 0.24)
	lump(st, Vector3(-0.86, -0.34, 0.12), Vector3(0.20, 0.28, 0.28), RAW)
	lump(st, Vector3(0.0, 0.06, 0.68), Vector3(0.44, 0.38, 0.24), MEAT)
	lump(st, Vector3(0.0, -0.46, -0.52), Vector3(0.32, 0.16, 0.24), RAW)
	for i in 4:
		tube(st, Vector3(-0.27 + 0.18 * i, -0.32, -0.62), Vector3(-0.25 + 0.17 * i, -0.54, -0.76), 0.05, 0.004, 4, BONE)


static func _jaw(st: SurfaceTool) -> void:
	var pts := [Vector3(0.0, 0.0, 0.0), Vector3(0.10, 0.0, -0.36), Vector3(0.05, -0.02, -0.68), Vector3(-0.16, -0.05, -0.92), Vector3(-0.42, -0.08, -1.0)]
	pipe(st, pts, 0.115, 0.05, 6, CHROME)
	for i in 3:
		var at: Vector3 = (pts[i + 1] as Vector3).lerp(pts[i + 2], 0.3)
		tube(st, at, at + Vector3(-0.20, -0.04, 0.05), 0.05, 0.004, 4, BONE)
	tube(st, pts[4], pts[4] + Vector3(-0.22, -0.04, 0.08), 0.05, 0.004, 4, RUST)
	lump(st, Vector3(0.0, 0.0, 0.06), Vector3(0.16, 0.16, 0.18), RAW)


static func _car_body(st: SurfaceTool) -> void:
	box(st, Vector3(0.0, -0.46, 0.0), Vector3(1.50, 0.16, 1.80), IRON)
	box(st, Vector3(0.0, -0.16, 0.0), Vector3(1.52, 0.46, 1.84), CAR_DEEP, Vector3.ZERO, Vector2(1.04, 1.0))
	box(st, Vector3(0.0, 0.34, 0.06), Vector3(1.28, 0.58, 1.36), MEAT.darkened(0.45), Vector3.ZERO, Vector2(0.84, 0.72))
	box(st, Vector3(0.0, 0.68, 0.08), Vector3(1.30, 0.09, 1.12), CAR, Vector3.ZERO, Vector2(0.92, 0.9))
	for s: float in [-1.0, 1.0]:
		for z: Array in [[-0.76, -0.44], [0.08, 0.08], [0.82, 0.58]]:
			tube(st, Vector3(s * 0.72, 0.06, z[0]), Vector3(s * 0.58, 0.66, z[1]), 0.05, 0.045, 4, CAR)
		box(st, Vector3(s * 0.69, 0.34, 0.34), Vector3(0.03, 0.36, 0.42), GLASS, Vector3(0.0, 0.0, s * 13.0), Vector2(1.0, 0.8))
	box(st, Vector3(0.0, 0.36, -0.60), Vector3(1.18, 0.56, 0.03), GLASS, Vector3(-30.0, 0.0, 0.0), Vector2(0.88, 1.0))
	tube(st, Vector3(-0.34, 0.10, -0.45), Vector3(0.26, 0.58, -0.40), 0.016, 0.012, 4, DARK)
	for i in 6:
		var s := -1.0 if i % 2 == 0 else 1.0
		lump(st, Vector3(s * 0.74, -0.34, -0.78 + 0.80 * float(i / 2)), Vector3(0.22, 0.22, 0.24), RAW if i % 3 > 0 else MEAT)
	lump(st, Vector3(0.0, -0.10, -0.92), Vector3(0.46, 0.34, 0.20), MEAT)
	lump(st, Vector3(0.0, -0.06, 0.94), Vector3(0.44, 0.32, 0.22), MEAT)
	lump(st, Vector3(0.38, 0.72, 0.22), Vector3(0.26, 0.10, 0.34), RAW)
	pipe(st, [Vector3(-0.5, 0.72, -0.4), Vector3(-0.2, 0.82, 0.0), Vector3(0.1, 0.78, 0.34), Vector3(0.38, 0.72, 0.5)], 0.05, 0.07, 5, RAW)


static func _truck_body(st: SurfaceTool) -> void:
	for s: float in [-1.0, 1.0]:
		box(st, Vector3(s * 0.42, -0.34, 0.10), Vector3(0.16, 0.24, 2.3), IRON)
		for z: float in [-0.5, 0.35, 1.05]:
			lump(st, Vector3(s * 0.70, -0.36, z - 0.24), Vector3(0.22, 0.22, 0.24), RAW if z > 0.0 else MEAT)
	box(st, Vector3(0.0, 0.14, -0.66), Vector3(1.50, 0.86, 0.66), OLIVE, Vector3.ZERO, Vector2(0.90, 0.84))
	box(st, Vector3(0.0, 0.62, -0.64), Vector3(1.44, 0.10, 0.70), OLIVE_DEEP, Vector3.ZERO, Vector2(0.9, 0.9))
	for s: float in [-1.0, 1.0]:
		box(st, Vector3(s * 0.34, 0.32, -0.995), Vector3(0.54, 0.26, 0.04), GLASS, Vector3(-4.0, 0.0, 0.0))
	box(st, Vector3(0.0, -0.14, 0.52), Vector3(1.62, 0.12, 1.66), OLIVE_DEEP)
	for i in 5:
		box(st, Vector3(0.0, -0.06, -0.10 + 0.32 * i), Vector3(1.60, 0.05, 0.07), IRON)
	tube(st, Vector3(0.0, -0.10, 0.48), Vector3(0.0, 0.34, 0.48), 0.34, 0.26, 9, IRON)
	for s: float in [-1.0, 1.0]:
		tube(st, Vector3(s * 0.46, -0.08, 1.10), Vector3(s * 0.40, 0.34, 0.66), 0.05, 0.035, 5, CHROME)
	lump(st, Vector3(0.0, -0.14, -1.02), Vector3(0.44, 0.34, 0.20), MEAT)
	lump(st, Vector3(0.0, -0.14, 1.32), Vector3(0.44, 0.28, 0.20), MEAT)
	pipe(st, [Vector3(-0.72, -0.2, -0.3), Vector3(-0.5, 0.10, 0.1), Vector3(-0.2, 0.24, 0.4), Vector3(0.2, 0.24, 0.6), Vector3(0.6, 0.0, 0.9)], 0.08, 0.06, 5, RAW)


static func _rails(st: SurfaceTool) -> void:
	for i in 8:
		var x := -0.77 + 0.22 * i
		box(st, Vector3(x, 0.0, -0.1), Vector3(0.05, 0.16, 2.7), IRON)
		box(st, Vector3(x, 0.085, -0.1), Vector3(0.11, 0.03, 2.7), OLIVE_DEEP)
		box(st, Vector3(x, -0.085, -0.1), Vector3(0.11, 0.03, 2.7), OLIVE_DEEP)
	for z: float in [-1.0, 0.0, 1.0]:
		box(st, Vector3(0.0, -0.14, z), Vector3(1.72, 0.07, 0.09), RUST)
	tube(st, Vector3(-0.9, -0.16, 0.2), Vector3(0.9, -0.16, 0.2), 0.09, 0.09, 7, IRON)
	for s: float in [-1.0, 1.0]:
		lump(st, Vector3(s * 0.84, -0.14, 0.22), Vector3(0.18, 0.20, 0.24), RAW)


static func _rocket(st: SurfaceTool) -> void:
	tube(st, Vector3(0.0, 0.0, 0.62), Vector3(0.0, 0.0, 0.50), 0.086, 0.062, 5, IRON)
	tube(st, Vector3(0.0, 0.0, 0.50), Vector3(0.0, 0.0, -0.06), 0.066, 0.066, 5, Color(0.42, 0.45, 0.29))
	tube(st, Vector3(0.0, 0.0, -0.06), Vector3(0.0, 0.0, -0.16), 0.072, 0.072, 5, Color(0.78, 0.75, 0.64))
	tube(st, Vector3(0.0, 0.0, -0.16), Vector3(0.0, 0.0, -0.32), 0.066, 0.066, 5, Color(0.42, 0.45, 0.29))
	tube(st, Vector3(0.0, 0.0, -0.32), Vector3(0.0, 0.0, -0.44), 0.066, 0.108, 5, RUST)
	tube(st, Vector3(0.0, 0.0, -0.44), Vector3(0.0, 0.0, -0.60), 0.108, 0.092, 5, Color(0.62, 0.16, 0.12))
	tube(st, Vector3(0.0, 0.0, -0.60), Vector3(0.0, 0.0, -0.80), 0.092, 0.014, 5, Color(0.62, 0.16, 0.12))
	for i in 4:
		var way := Vector3(cos(PI * 0.5 * i + 0.785), sin(PI * 0.5 * i + 0.785), 0.0)
		_quad(st, way * 0.05 + Vector3(0.0, 0.0, 0.30), way * 0.215 + Vector3(0.0, 0.0, 0.48), way * 0.215 + Vector3(0.0, 0.0, 0.66), way * 0.05 + Vector3(0.0, 0.0, 0.60), Vector3(0.001, 0.002, 0.5), OLIVE)


static func _car_tail(st: SurfaceTool) -> void:
	box(st, Vector3(0.0, 0.02, 0.06), Vector3(1.46, 0.50, 1.20), CAR, Vector3(-5.0, 0.0, 0.0), Vector2(0.86, 0.9))
	box(st, Vector3(0.0, 0.30, 0.06), Vector3(1.10, 0.06, 1.0), CAR_DEEP, Vector3(-12.0, 0.0, 0.0))
	box(st, Vector3(0.0, -0.28, 0.02), Vector3(1.20, 0.22, 1.1), IRON)
	box(st, Vector3(0.0, -0.10, 0.68), Vector3(1.40, 0.09, 0.10), CHROME)
	box(st, Vector3(0.0, 0.08, 0.66), Vector3(0.46, 0.13, 0.03), Color(0.80, 0.78, 0.70))
	wheel(st, Vector3(0.10, 0.42, -0.04), Vector3(0.10, 1.0, 0.18), 0.37, 0.20)
	tube(st, Vector3(-0.44, -0.44, -0.5), Vector3(-0.44, -0.44, 0.5), 0.15, 0.15, 7, RUST)
	for s: float in [-1.0, 1.0]:
		pipe(st, [Vector3(s * 0.30, -0.36, 0.44), Vector3(s * 0.34, -0.20, 0.94), Vector3(s * 0.36, 0.36, 1.18), Vector3(s * 0.30, 0.92, 1.04), Vector3(s * 0.22, 1.22, 0.72)], 0.085, 0.05, 6, RUST)
	lump(st, Vector3(0.0, -0.02, -0.62), Vector3(0.52, 0.36, 0.22), MEAT)
	lump(st, Vector3(0.0, -0.30, 0.66), Vector3(0.40, 0.22, 0.24), RAW)
	lump(st, Vector3(0.66, 0.0, 0.10), Vector3(0.18, 0.26, 0.40), RAW)


static func _truck_tail(st: SurfaceTool) -> void:
	tube(st, Vector3(0.0, 0.04, -0.52), Vector3(0.0, 0.04, 0.72), 0.48, 0.48, 11, OLIVE)
	for z: float in [-0.36, 0.10, 0.56]:
		tube(st, Vector3(0.0, 0.04, z - 0.04), Vector3(0.0, 0.04, z + 0.04), 0.515, 0.515, 11, OLIVE_DEEP)
	box(st, Vector3(-0.60, -0.18, 0.06), Vector3(0.34, 0.40, 0.92), Color(0.36, 0.28, 0.18))
	box(st, Vector3(0.60, -0.18, 0.06), Vector3(0.34, 0.40, 0.92), Color(0.36, 0.28, 0.18))
	wheel(st, Vector3(0.0, 0.10, 0.86), Vector3(0.05, 0.20, 1.0), 0.42, 0.22)
	for i in 5:
		var a := -1.1 + 0.55 * i
		tube(st, Vector3(sin(a) * 0.42, 0.04 + cos(a) * 0.46, -0.1 + 0.1 * i), Vector3(sin(a) * 0.62, 0.04 + cos(a) * 0.90, 0.10 + 0.1 * i), 0.05, 0.008, 4, RUST)
	lump(st, Vector3(0.0, 0.0, -0.60), Vector3(0.50, 0.40, 0.22), MEAT)
	lump(st, Vector3(0.34, -0.36, 0.40), Vector3(0.28, 0.20, 0.34), RAW)


static func _door(st: SurfaceTool, col: Color, deep: Color) -> void:
	box(st, Vector3(0.0, -0.18, 0.50), Vector3(0.07, 0.50, 1.0), col)
	box(st, Vector3(0.045, -0.14, 0.50), Vector3(0.03, 0.06, 0.92), CHROME)
	box(st, Vector3(-0.03, 0.34, 0.50), Vector3(0.025, 0.40, 0.72), GLASS, Vector3(0.0, 0.0, 9.0))
	tube(st, Vector3(0.0, 0.06, 0.03), Vector3(-0.10, 0.60, 0.24), 0.035, 0.03, 4, deep)
	tube(st, Vector3(-0.10, 0.60, 0.24), Vector3(-0.10, 0.60, 0.82), 0.03, 0.03, 4, deep)
	tube(st, Vector3(-0.10, 0.60, 0.82), Vector3(0.0, 0.06, 0.98), 0.03, 0.035, 4, deep)
	box(st, Vector3(0.06, 0.0, 0.84), Vector3(0.04, 0.05, 0.16), CHROME)
	lump(st, Vector3(-0.02, -0.16, 0.04), Vector3(0.12, 0.24, 0.14), RAW)


static func get_plain(key: String) -> ArrayMesh:
	var name := key + "_plain"
	if _made.has(name):
		return _made[name]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if key == "wheels":
		for s: float in [-1.0, 1.0]:
			for z: float in [-1.42, 1.40]:
				wheel(st, Vector3(s * 0.74, -0.30, z), Vector3(s, 0.0, 0.0), 0.33, 0.24)
	else:
		var from := get_part(key).surface_get_arrays(0)
		var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
		var tones: PackedColorArray = from[Mesh.ARRAY_COLOR]
		var order := PackedInt32Array(range(points.size()))
		if from[Mesh.ARRAY_INDEX] != null:
			order = from[Mesh.ARRAY_INDEX]
		for i in range(0, order.size(), 3):
			if _is_flesh(tones[order[i]]):
				continue
			for k in 3:
				var n := order[i + k]
				st.set_color(tones[n])
				st.set_normal(normals[n])
				st.add_vertex(points[n])
	var mesh := st.commit()
	mesh.surface_set_material(0, get_paint())
	_made[name] = mesh
	return mesh


static func _is_flesh(tone: Color) -> bool:
	if tone.r > tone.g * 2.0:
		return true
	return tone.r > 0.30 and tone.b < tone.r * 0.84 and tone.g > tone.r * 0.70 and tone.g < tone.r
