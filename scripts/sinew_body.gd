class_name SinewBody
extends Node3D


const JOINTS := 8
const RINGS := 22
const SIDES := 5
const SKIN := "res://assets/models/caterpillar/skin.res"

static var _rope: ArrayMesh
static var _shader: Shader

var strands: int = 64
var wires: int = 10
var stiff: float = 1.0
var drag: float = 1.0
var flow: float = 1.0
var hurt: float = 0.0
var limp: float = 0.0
var floor_y: float = 0.0
var limbs: Array[PackedVector3Array] = []
var widths: Array[PackedFloat32Array] = []
var fray: float = 0.0
var follow: float = 0.88
var elastic: float = 0.0
var slim: float = 1.0
var mean: PackedVector3Array = PackedVector3Array()

var _at: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _limb: PackedInt32Array = PackedInt32Array()
var _spin: PackedFloat32Array = PackedFloat32Array()
var _ring: PackedFloat32Array = PackedFloat32Array()
var _girth: PackedFloat32Array = PackedFloat32Array()
var _late: PackedFloat32Array = PackedFloat32Array()
var _data: PackedFloat32Array = PackedFloat32Array()
var _image: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _t: float = 0.0
var _origin: Vector3 = Vector3.ZERO
var _count: PackedFloat32Array = PackedFloat32Array()
var _last: PackedVector3Array = PackedVector3Array()
var _drift: PackedVector3Array = PackedVector3Array()
var _fresh: bool = true


static func get_rope() -> ArrayMesh:
	if _rope != null:
		return _rope
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row := 0
	for s in 3:
		for i in RINGS + 1:
			var t := float(i) / float(RINGS)
			for j in SIDES + 1:
				var a := TAU * float(j) / float(SIDES)
				st.set_uv(Vector2(float(j) / float(SIDES), t))
				st.set_uv2(Vector2(float(s), 0.0))
				st.set_normal(Vector3(cos(a), 0.0, sin(a)))
				st.add_vertex(Vector3(cos(a), t, sin(a)))
				if i > 0 and j > 0:
					var n := row + i * (SIDES + 1) + j
					for q: int in [n - SIDES - 2, n - 1, n, n - SIDES - 2, n, n - SIDES - 1]:
						st.add_index(q)
		row += (RINGS + 1) * (SIDES + 1)
	_rope = st.commit()
	return _rope


static func make_material() -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://shaders/sinew.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter(&"skin_tex", load(SKIN))
	mat.set_shader_parameter(&"joint_count", JOINTS)
	return mat


static func make_batch(rows: int, wire_from: int, span: float) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = get_rope()
	batch.instance_count = rows
	batch.custom_aabb = AABB(Vector3.ONE * -span, Vector3.ONE * span * 2.0)
	for i in rows:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, Color(fposmod(float(i) * 0.61803, 1.0), 1.0 if i >= wire_from else 0.0, 0.0, 0.0))
	return batch


func setup(meat: int, cables: int) -> void:
	strands = meat
	wires = cables
	top_level = true
	var rows := strands + wires
	var total := rows * JOINTS
	_at.resize(total)
	_vel.resize(total)
	_limb.resize(rows)
	_spin.resize(rows)
	_ring.resize(rows)
	_girth.resize(rows)
	_late.resize(total)
	_data.resize(total * 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in rows:
		_spin[i] = rng.randf() * TAU
		_ring[i] = sqrt(rng.randf_range(0.04, 1.0)) if i < strands else rng.randf_range(1.05, 1.5)
		_girth[i] = rng.randf_range(0.085, 0.19) if i < strands else rng.randf_range(0.055, 0.085)
		for k in JOINTS:
			_late[i * JOINTS + k] = rng.randf_range(0.65, 1.35)
	_image = Image.create_empty(JOINTS, rows, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_image)
	_mat = make_material()
	_mat.set_shader_parameter(&"joints", _tex)
	_mat.set_shader_parameter(&"clear_near", 1.1)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = make_batch(rows, strands, 60.0)
	mi.material_override = _mat
	add_child(mi)


func set_limbs(lines: Array[PackedVector3Array], wide: Array[PackedFloat32Array], share: PackedInt32Array) -> void:
	limbs = lines
	widths = wide
	if share.is_empty():
		return
	_fresh = true
	var whole := 0
	for s in share:
		whole += s
	var i := 0
	for part in share.size():
		var count := int(round(float(strands) * float(share[part]) / float(whole)))
		for c in count:
			if i < strands:
				_limb[i] = part
				i += 1
	while i < strands:
		_limb[i] = i % share.size()
		i += 1
	for w in wires:
		_limb[strands + w] = w % share.size()


func gather(at: Vector3) -> void:
	_origin = at
	global_transform = Transform3D(Basis.IDENTITY, at)
	reset_physics_interpolation()
	for i in _at.size():
		_at[i] = at
		_vel[i] = Vector3.ZERO


func jolt(at: Vector3, push: Vector3, radius: float) -> void:
	for i in _at.size():
		var gap := _at[i].distance_to(at)
		if gap < radius:
			var way := (_at[i] - at).normalized()
			_vel[i] += (push + way * push.length() * 0.8) * (1.0 - gap / radius) * _late[i]


func get_joint(strand: int, k: int) -> Vector3:
	return _at[strand * JOINTS + k]


func update(delta: float) -> void:
	_t += delta * flow
	var step := minf(delta, 0.034)
	var sides: Array[PackedVector3Array] = []
	var ups: Array[PackedVector3Array] = []
	for line in limbs:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		a.resize(JOINTS)
		b.resize(JOINTS)
		for k in JOINTS:
			var way := line[mini(k + 1, JOINTS - 1)] - line[maxi(k - 1, 0)]
			way = way.normalized() if way.length_squared() > 0.0001 else Vector3.UP
			var side := way.cross(Vector3(0.23, 0.31, 0.92)).normalized()
			a[k] = side
			b[k] = way.cross(side)
		sides.append(a)
		ups.append(b)
	var rows := strands + wires
	var pull := 150.0 * stiff
	var brake := maxf(0.0, 1.0 - 11.0 * drag * step)
	var fall := limp > 0.5
	var soft := PackedFloat32Array()
	for k in JOINTS:
		soft.append(1.0 - 0.62 * elastic * sin(PI * float(k) / float(JOINTS - 1)))
	var total := limbs.size() * JOINTS
	if mean.size() != total:
		mean.resize(total)
		_count.resize(limbs.size())
	mean.fill(Vector3.ZERO)
	if _last.size() != total:
		_last.resize(total)
		_drift.resize(total)
		_fresh = true
	for l in limbs.size():
		for k in JOINTS:
			var here := limbs[l][k]
			_drift[l * JOINTS + k] = Vector3.ZERO if _fresh else ((here - _last[l * JOINTS + k]) * follow * (soft[k] if l > 0 else 1.0)).limit_length(1.6)
			_last[l * JOINTS + k] = here
	_fresh = false
	_count.fill(0.0)
	var torn := int(fray * float(strands))
	for i in rows:
		var l := _limb[i]
		var line := limbs[l]
		var wide := widths[l]
		var side_row := sides[l]
		var up_row := ups[l]
		var base := i * JOINTS
		var girth := _girth[i]
		var loose := (i * 37) % strands < torn and i < strands
		if i < strands:
			_count[l] += 1.0
		for k in JOINTS:
			var n := base + k
			var p := _at[n]
			var v := _vel[n]
			if fall:
				v.y -= 22.0 * step
				if k > 0:
					var gap := _at[n - 1] - p
					var far := gap.length()
					if far > 0.9:
						v += gap / far * (far - 0.9) * 60.0 * step
				v *= 1.0 - 1.6 * step
				p += v * step
				if p.y < floor_y + girth * 0.8:
					p.y = floor_y + girth * 0.8
					v = Vector3(v.x * 0.7, 0.0, v.z * 0.7)
			else:
				var turn := _spin[i] + float(k) * 0.55 + _t * 0.9
				var wave := _late[n]
				var r := wide[k] * _ring[i] * (1.0 + 0.18 * sin(_t * 5.0 * wave + float(i)))
				var goal := line[k] + (side_row[k] * cos(turn) + up_row[k] * sin(turn)) * r
				if loose and k > 3:
					var hang := float(k - 3)
					goal = _at[base + 3] + Vector3(sin(_t * 2.1 + float(i)) * 0.18 * hang, -0.42 * hang, cos(_t * 1.7 + float(i)) * 0.18 * hang)
				if goal.y < floor_y + girth * 0.7:
					goal.y = floor_y + girth * 0.7
				if l > 0 and elastic > 0.0:
					v = (v + (goal - p) * pull * wave * soft[k] * step) * lerpf(1.0, brake, soft[k])
				else:
					v = (v + (goal - p) * pull * wave * step) * brake
				p += v * step + _drift[l * JOINTS + k]
			_at[n] = p
			_vel[n] = v
			if i < strands:
				mean[l * JOINTS + k] += p
			var d := n * 4
			_data[d] = p.x - _origin.x
			_data[d + 1] = p.y - _origin.y
			_data[d + 2] = p.z - _origin.z
			_data[d + 3] = girth * (1.0 if k < JOINTS - 1 else 0.35) * (slim if l > 0 else 1.0)
	for l in limbs.size():
		var part := 1.0 / maxf(_count[l], 1.0)
		for k in JOINTS:
			mean[l * JOINTS + k] *= part
	_image.set_data(JOINTS, rows, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	_tex.update(_image)
	_mat.set_shader_parameter(&"flow", flow)
	_mat.set_shader_parameter(&"hurt", hurt)


func reach(l: int, a: Vector3, b: Vector3, from: int = 0) -> float:
	var best := INF
	var base := l * JOINTS
	if base + JOINTS > mean.size():
		return best
	for k in range(from, JOINTS - 1):
		var pair := Geometry3D.get_closest_points_between_segments(a, b, mean[base + k], mean[base + k + 1])
		best = minf(best, pair[0].distance_to(pair[1]))
	return best


static func bend(from: Vector3, to: Vector3, pole: Vector3, long: float) -> PackedVector3Array:
	var way := to - from
	var span := minf(way.length(), long * 0.999)
	var dir := way.normalized() if way.length_squared() > 0.0001 else Vector3.DOWN
	var out := pole - dir * pole.dot(dir)
	out = out.normalized() if out.length_squared() > 0.0001 else Vector3.UP
	var high := sqrt(maxf(long * long - span * span, 0.0)) * 0.5
	var knee := from + dir * span * 0.5 + out * high
	return PackedVector3Array([from, knee, from + dir * way.length()])


static func spread(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(JOINTS)
	var last := points.size() - 1
	for k in JOINTS:
		var s := float(k) / float(JOINTS - 1) * float(last)
		var i := mini(int(s), last - 1)
		out[k] = points[i].lerp(points[i + 1], s - float(i))
	return out


static func swell(points: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(JOINTS)
	var last := points.size() - 1
	for k in JOINTS:
		var s := float(k) / float(JOINTS - 1) * float(last)
		var i := mini(int(s), last - 1)
		out[k] = lerpf(points[i], points[i + 1], s - float(i))
	return out
