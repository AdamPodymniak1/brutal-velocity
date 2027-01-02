class_name AuroraBody
extends Node3D


const SHADER: Shader = preload("res://shaders/aurora_ribbon.gdshader")
const POINTS := 24
const CELLS := Vector2i(96, 6)
const PRIORITY := 12
const BOX := 2400.0

static var _sheet: ArrayMesh

var power: float = 1.0
var hot: float = 0.0
var stir: float = 0.35
var stir_rate: float = 1.0

var _ribbons: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _at: Array[PackedVector3Array] = []
var _goal: Array[PackedVector3Array] = []
var _tall: Array[PackedFloat32Array] = []
var _tall_goal: Array[PackedFloat32Array] = []
var _rise: Array[PackedVector3Array] = []
var _rise_goal: Array[PackedVector3Array] = []
var _glow: PackedFloat32Array = PackedFloat32Array()
var _glow_goal: PackedFloat32Array = PackedFloat32Array()
var _pull: PackedFloat32Array = PackedFloat32Array()
var _heat: PackedFloat32Array = PackedFloat32Array()
var _heat_goal: PackedFloat32Array = PackedFloat32Array()
var _clock: float = 0.0


static func get_sheet() -> ArrayMesh:
	if _sheet != null:
		return _sheet
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in CELLS.y + 1:
		for i in CELLS.x + 1:
			st.set_uv(Vector2(float(i) / CELLS.x, float(k) / CELLS.y))
			st.add_vertex(Vector3(float(i), float(k), 0.0))
	for k in CELLS.y:
		for i in CELLS.x:
			var n := k * (CELLS.x + 1) + i
			var m := n + CELLS.x + 1
			for id: int in [n, m, n + 1, n + 1, m, m + 1]:
				st.add_index(id)
	_sheet = st.commit()
	return _sheet


func setup(count: int) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = get_sheet()
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.render_priority = PRIORITY
		mat.set_shader_parameter(&"seed", float(i) * 3.7)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3.ONE * -BOX, Vector3.ONE * BOX * 2.0)
		mi.visible = false
		add_child(mi)
		_ribbons.append(mi)
		_mats.append(mat)
		var line := PackedVector3Array()
		line.resize(POINTS)
		var tall := PackedFloat32Array()
		tall.resize(POINTS)
		var rise := PackedVector3Array()
		rise.resize(POINTS)
		rise.fill(Vector3.UP)
		_at.append(line)
		_goal.append(line.duplicate())
		_tall.append(tall)
		_tall_goal.append(tall.duplicate())
		_rise.append(rise)
		_rise_goal.append(rise.duplicate())
	_glow.resize(count)
	_glow_goal.resize(count)
	_heat.resize(count)
	_heat_goal.resize(count)
	_pull.resize(count)
	_pull.fill(4.0)


func get_count() -> int:
	return _ribbons.size()


func set_param(i: int, key: StringName, value: Variant) -> void:
	_mats[i].set_shader_parameter(key, value)


func paint(i: int, low: Color, mid: Color, high: Color) -> void:
	_mats[i].set_shader_parameter(&"low", low)
	_mats[i].set_shader_parameter(&"mid", mid)
	_mats[i].set_shader_parameter(&"high", high)


static func spread(line: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(POINTS)
	if line.size() < 2:
		out.fill(line[0] if line.size() == 1 else Vector3.ZERO)
		return out
	var far := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		far.append(far[i - 1] + line[i].distance_to(line[i - 1]))
	var total := maxf(far[-1], 0.001)
	var k := 0
	for i in POINTS:
		var s := total * float(i) / float(POINTS - 1)
		while k < line.size() - 2 and far[k + 1] < s:
			k += 1
		out[i] = line[k].lerp(line[k + 1], clampf((s - far[k]) / maxf(far[k + 1] - far[k], 0.0001), 0.0, 1.0))
	return out


static func _get_level(list: PackedFloat32Array, f: float) -> float:
	if list.size() == 1:
		return list[0]
	var at := f * float(list.size() - 1)
	var i := mini(int(at), list.size() - 2)
	return lerpf(list[i], list[i + 1], at - float(i))


static func _get_turn(list: PackedVector3Array, f: float) -> Vector3:
	if list.size() == 1:
		return list[0]
	var at := f * float(list.size() - 1)
	var i := mini(int(at), list.size() - 2)
	return list[i].lerp(list[i + 1], at - float(i)).normalized()


func aim(i: int, line: PackedVector3Array, tall: PackedFloat32Array, rise: PackedVector3Array, glow: float, pull: float = 4.0, heat: float = 0.0) -> void:
	_goal[i] = line if line.size() == POINTS else spread(line)
	for k in POINTS:
		var f := float(k) / float(POINTS - 1)
		_tall_goal[i][k] = _get_level(tall, f)
		_rise_goal[i][k] = _get_turn(rise, f)
	_glow_goal[i] = glow
	_pull[i] = pull
	_heat_goal[i] = heat


func dim(i: int) -> void:
	_glow_goal[i] = 0.0


func snap(i: int = -1) -> void:
	for n in _ribbons.size():
		if i >= 0 and n != i:
			continue
		_at[n] = _goal[n].duplicate()
		_tall[n] = _tall_goal[n].duplicate()
		_rise[n] = _rise_goal[n].duplicate()
		_glow[n] = _glow_goal[n]
		_heat[n] = _heat_goal[n]


func gather(at: Vector3) -> void:
	for n in _ribbons.size():
		_at[n].fill(at)
		_tall[n].fill(0.0)
		_glow[n] = 0.0


func clear() -> void:
	_glow.fill(0.0)
	_glow_goal.fill(0.0)
	for mi in _ribbons:
		mi.visible = false


func get_point(i: int, k: int) -> Vector3:
	return _at[i][clampi(k, 0, POINTS - 1)]


func is_lit(i: int) -> bool:
	return _glow[i] > 0.02


func advance(delta: float) -> void:
	_clock += delta * stir_rate
	for n in _ribbons.size():
		_glow[n] = move_toward(lerpf(_glow[n], _glow_goal[n], minf(1.0, delta * 4.0)), _glow_goal[n], delta * 0.25)
		var shown := _glow[n] > 0.005
		_ribbons[n].visible = shown
		if not shown and _glow_goal[n] <= 0.0:
			_at[n] = _goal[n].duplicate()
			continue
		var k := 1.0 - exp(-delta * _pull[n])
		_heat[n] = move_toward(_heat[n], _heat_goal[n], delta * 5.0)
		var spine := PackedVector4Array()
		spine.resize(POINTS)
		var rise := PackedVector4Array()
		rise.resize(POINTS)
		var long := 0.0
		for i in POINTS:
			var p := _at[n][i].lerp(_goal[n][i], k)
			_at[n][i] = p
			_tall[n][i] = lerpf(_tall[n][i], _tall_goal[n][i], k)
			_rise[n][i] = _rise[n][i].lerp(_rise_goal[n][i], k)
			if i > 0:
				long += p.distance_to(_at[n][i - 1])
			var a := _clock * 1.3 + float(i) * 0.55 + float(n) * 2.1
			p += Vector3(sin(a), 0.6 * sin(a * 0.83 + 1.7), cos(a * 0.91 + 0.6)) * stir
			spine[i] = Vector4(p.x, p.y, p.z, _tall[n][i])
			var r := _rise[n][i]
			rise[i] = Vector4(r.x, r.y, r.z, _glow[n])
		var mat := _mats[n]
		mat.set_shader_parameter(&"spine", spine)
		mat.set_shader_parameter(&"rise", rise)
		mat.set_shader_parameter(&"clock", _clock)
		mat.set_shader_parameter(&"long", clampf(long, 2.0, 400.0))
		mat.set_shader_parameter(&"power", power)
		mat.set_shader_parameter(&"hot", clampf(_heat[n] + hot, 0.0, 1.0))
