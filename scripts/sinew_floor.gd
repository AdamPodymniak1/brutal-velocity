class_name SinewFloor
extends Node3D


const STEP := 2.0
const STALKS := 9
const HIGH := 0.92

static var _clump: ArrayMesh
static var _mat: ShaderMaterial

var hall: float = 26.0
var tier: float = 21.0
var well: float = 5.0
var tier_y: float = 3.0
var gaps: Array[Rect2] = []

var _spot: PackedVector3Array = PackedVector3Array()
var _from: PackedFloat32Array = PackedFloat32Array()
var _up: PackedFloat32Array = PackedFloat32Array()
var _down: PackedFloat32Array = PackedFloat32Array()
var _ground: Dictionary = {}
var _ledge: Dictionary = {}
var _now: float = 0.0
var _batch: MultiMesh
var _data: PackedFloat32Array = PackedFloat32Array()
var _said: float = -9.0


static func oct(p: Vector3) -> float:
	var x := absf(p.x)
	var z := absf(p.z)
	return maxf(maxf(x, z), (x + z) * 0.70711)


static func get_clump() -> ArrayMesh:
	if _clump != null:
		return _clump
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row := 0
	var rings := 5
	var sides := 3
	for s in STALKS:
		var own := fposmod(float(s) * 0.61803 + 0.13, 1.0)
		var a := float(s) * 2.39996
		var r := 0.92 * sqrt((float(s) + 0.5) / float(STALKS))
		var foot := Color(cos(a) * r * 0.5 + 0.5, sin(a) * r * 0.5 + 0.5, 0.0)
		for i in rings + 1:
			for j in sides + 1:
				var b := TAU * float(j) / float(sides)
				var way := Vector3(cos(b), 0.0, sin(b))
				st.set_color(foot)
				st.set_uv(Vector2(float(j) / float(sides), float(i) / float(rings)))
				st.set_uv2(Vector2(own, 0.0))
				st.set_normal(way)
				st.add_vertex(way * (0.085 + 0.05 * own))
				if i > 0 and j > 0:
					var n := row + i * (sides + 1) + j
					for q: int in [n - sides - 2, n - 1, n, n - sides - 2, n, n - sides - 1]:
						st.add_index(q)
		row += (rings + 1) * (sides + 1)
	st.set_color(Color.WHITE)
	st.set_uv2(Vector2(0.0, 1.0))
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.5, 0.5))
	st.add_vertex(Vector3.ZERO)
	for j in 9:
		var b := TAU * float(j) / 8.0
		st.add_vertex(Vector3(cos(b), 0.0, sin(b)) * 1.62)
		if j > 0:
			for q: int in [row, row + j, row + j + 1]:
				st.add_index(q)
	_clump = st.commit()
	return _clump


func build() -> void:
	top_level = true
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/sinew_floor.gdshader")
		_mat.set_shader_parameter(&"skin_tex", load("res://assets/models/caterpillar/skin.res"))
	var n := int(ceil(hall / STEP))
	for ix in range(-n, n):
		for iz in range(-n, n):
			var p := Vector3((float(ix) + 0.5) * STEP, 0.0, (float(iz) + 0.5) * STEP)
			var r := oct(p)
			if r < well + 0.7 or r > hall - 0.6:
				continue
			var low := r < tier - 0.4
			var cut := false
			for g in gaps:
				cut = cut or g.has_point(Vector2(p.x, p.z))
			if not low and (cut or r < tier + 0.6):
				continue
			if not low:
				p.y = tier_y
			(_ground if low else _ledge)[Vector2i(ix, iz)] = _spot.size()
			_spot.append(p)
	var total := _spot.size()
	_from.resize(total)
	_up.resize(total)
	_down.resize(total)
	_batch = MultiMesh.new()
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.use_custom_data = true
	_batch.mesh = get_clump()
	_batch.instance_count = total
	_batch.visible_instance_count = 0
	_batch.custom_aabb = AABB(Vector3(-hall, -1.0, -hall), Vector3(hall * 2.0, tier_y + 4.0, hall * 2.0))
	_data.resize(total * 16)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _batch
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	clear()


func clear() -> void:
	_from.fill(1e9)
	_up.fill(1e9)
	_down.fill(-1.0)
	if _batch != null:
		_batch.visible_instance_count = 0


func wither() -> void:
	for i in _spot.size():
		if _down[i] > _now:
			if _up[i] > _now:
				_from[i] = 1e9
				_down[i] = -1.0
			else:
				_down[i] = _now


func sow(pick: Callable, warn: float, hold: float, loud: bool = true) -> void:
	var sum := Vector3.ZERO
	var many := 0
	var first := INF
	for i in _spot.size():
		var late: float = pick.call(_spot[i])
		if late < 0.0:
			continue
		var from := _now + late
		var up := from + warn
		var down := up + hold
		if _now >= _up[i] and _now < _down[i] and from <= _down[i] + 0.3:
			_down[i] = maxf(_down[i], down)
		elif _now >= _from[i] and _now < _up[i]:
			_down[i] = maxf(_down[i], _up[i] + hold)
		else:
			_from[i] = from
			_up[i] = up
			_down[i] = down
		sum += _spot[i]
		many += 1
		first = minf(first, late)
	if many == 0 or not loud or _now - _said < 0.35:
		return
	_said = _now
	var at := global_position + sum / float(many)
	if warn > 0.3:
		KineticAudio.play_world_3d("sinew_warn", at, -7.0, clampf(1.0 / warn, 0.75, 1.5), 0.05, 26.0, 160.0, KineticAudio.BUS_WORLD)
	var tree := get_tree()
	tree.create_timer(first + warn, false).timeout.connect(_say_up.bind(at, many))


func _say_up(at: Vector3, many: int) -> void:
	if not is_inside_tree() or not visible:
		return
	KineticAudio.play_world_3d("sinew_rise", at, -9.0 + minf(float(many) * 0.03, 4.0), 1.0, 0.09, 24.0, 150.0, KineticAudio.BUS_WORLD)


func advance(delta: float) -> void:
	_now += delta


func is_up(i: int) -> bool:
	return _now >= _up[i] + 0.06 and _now < _down[i]


func get_cell(p: Vector3) -> int:
	var at := p - global_position
	var key := Vector2i(int(floor(at.x / STEP)), int(floor(at.z / STEP)))
	if at.y > tier_y - 0.7:
		return int(_ledge.get(key, -1))
	return int(_ground.get(key, -1))


func is_harmful(p: Vector3) -> bool:
	var i := get_cell(p)
	return i >= 0 and is_up(i) and p.y - global_position.y - _spot[i].y < HIGH


func is_marked(p: Vector3, ahead: float) -> bool:
	var i := get_cell(p)
	return i >= 0 and _now + ahead >= _up[i] and _now < _down[i]


func draw() -> void:
	var n := 0
	for i in _spot.size():
		var from := _from[i]
		if _now < from or _now > _down[i] + 0.35:
			continue
		var grow := 0.0
		if _now < _up[i]:
			grow = (_now - from) / maxf(_up[i] - from, 0.001)
		elif _now < _down[i]:
			grow = minf(1.0 + (_now - _up[i]) * 3.2, 2.0)
		else:
			grow = 1.3 * (1.0 - (_now - _down[i]) / 0.35)
		var p := _spot[i]
		var d := n * 16
		var a := float(i % 7) * 0.9
		var c := cos(a)
		var s := sin(a)
		_data[d] = c
		_data[d + 1] = 0.0
		_data[d + 2] = s
		_data[d + 3] = p.x
		_data[d + 4] = 0.0
		_data[d + 5] = 1.0
		_data[d + 6] = 0.0
		_data[d + 7] = p.y
		_data[d + 8] = -s
		_data[d + 9] = 0.0
		_data[d + 10] = c
		_data[d + 11] = p.z
		_data[d + 12] = grow
		_data[d + 13] = fposmod(float(i) * 0.61803, 1.0)
		n += 1
	if n > 0:
		_batch.buffer = _data
	_batch.visible_instance_count = n
