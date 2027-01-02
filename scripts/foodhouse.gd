@tool
class_name Foodhouse
extends Node3D


const CONCRETE: Texture2D = preload("res://assets/textures/megastructure/concrete_slab_wall_diff.jpg")
const HOUSE: Shader = preload("res://shaders/foodhouse.gdshader")
const AURORA: Shader = preload("res://shaders/aurora.gdshader")
const FLOOR := -470.0
const BAY := Vector2(18.0, 14.0)
const DEEP := 36.0
const SKY_SIZE := Vector2i(1600, 448)
const DRUM := 0.0
const BLOCK := 1.0
const GLOW := Color(0.10, 0.34, 0.26)
const LETTERS := "ŻYWNOŚĆ"

const ROPE := 1.02
const KITCHEN := "STOŁÓWKA"
const END := -2260.0

enum Kind { BOX, DRUM, CONE, SPIKE }
enum View { VALLEY, CANYON }

@export var hole: Rect2 = Rect2()
@export var view: View = View.VALLEY
@export var ride_from: Vector3 = Vector3.ZERO

var _mat: ShaderMaterial
var _bank: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _hooks: Array[Node3D] = []
var _sky: SubViewport
var _sky_mat: ShaderMaterial
var _t: float = 0.0
var _frame: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_hooks.clear()
	_bank.clear()
	_rng.seed = 2128
	_mat = ShaderMaterial.new()
	_mat.shader = HOUSE
	_mat.set_shader_parameter(&"grain", CONCRETE)
	_mat.set_shader_parameter(&"dark_from", global_position.y - 60.0)
	_mat.set_shader_parameter(&"dark_to", global_position.y - 420.0)
	for kind: int in Kind.values():
		_bank[kind] = [[], []]
	if view == View.CANYON:
		_build_shore()
		_build_canyon()
		_build_town(43)
		_build_kitchen()
		_build_ropeway()
	else:
		_build_shore()
		_build_pantry()
		_build_silos()
		_build_galleries()
		_build_hooks()
		_build_town(21)
		_build_far()
	_flush()
	if Engine.is_editor_hint():
		return
	_build_sky()


func _put(kind: Kind, xf: Transform3D, look: Color) -> void:
	_bank[kind][0].append(_frame * xf)
	_bank[kind][1].append(look)


func _box(size: Vector3, at: Vector3, bright: float = 1.0, lit: float = 0.0, rusty: float = 0.0, turn: Vector3 = Vector3.ZERO) -> void:
	_put(Kind.BOX, Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at), Color(bright, lit, rusty, BLOCK))


func _drum(radius: float, high: float, at: Vector3, bright: float = 1.0, rusty: float = 0.0, kind: Kind = Kind.DRUM) -> void:
	_put(kind, Transform3D(Basis.from_scale(Vector3(radius, high, radius)), at), Color(bright, 0.0, rusty, DRUM))


func _bar(a: Vector3, b: Vector3, thick: float, bright: float = 0.8, rusty: float = 0.6) -> void:
	var way := b - a
	var long := way.length()
	if long < 0.01:
		return
	var side := Vector3.UP if absf(way.normalized().y) < 0.99 else Vector3.RIGHT
	var turned := Basis.looking_at(way / long, side)
	_put(Kind.BOX, Transform3D(turned * Basis.from_scale(Vector3(thick, thick, long)), (a + b) * 0.5), Color(bright, 0.0, rusty, BLOCK))


func _flush() -> void:
	for kind: int in _bank:
		var spots: Array = _bank[kind][0]
		if spots.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _make_mesh(kind)
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
			mm.set_instance_color(i, _bank[kind][1][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		_finish(mi)
	_bank.clear()


func _make_mesh(kind: int) -> Mesh:
	if kind == Kind.BOX:
		return BoxMesh.new()
	var round_mesh := CylinderMesh.new()
	round_mesh.height = 1.0
	round_mesh.bottom_radius = 1.0
	round_mesh.top_radius = 1.0
	round_mesh.radial_segments = 28
	round_mesh.rings = 0
	if kind == Kind.CONE:
		round_mesh.top_radius = 0.16
	elif kind == Kind.SPIKE:
		round_mesh.bottom_radius = 0.0
		round_mesh.radial_segments = 5
	return round_mesh


func _finish(mi: GeometryInstance3D, skin: Material = null) -> void:
	mi.material_override = skin if skin != null else _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)


func _lathe(profile: PackedVector2Array, from: float, to: float, segs: int, look: Color, inner: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in segs + 1:
		var a := lerpf(from, to, float(j) / float(segs))
		var out := Vector3(sin(a), 0.0, cos(a))
		for i in profile.size():
			var along := profile[mini(i + 1, profile.size() - 1)] - profile[maxi(i - 1, 0)]
			st.set_normal((out * along.y - Vector3.UP * along.x).normalized())
			st.set_color(look if i < 2 or inner >= 1.0 else Color(look.r * inner, look.g, look.b, look.a))
			st.add_vertex(out * profile[i].x + Vector3.UP * profile[i].y)
	var row := profile.size()
	for j in segs:
		for i in row - 1:
			var k := j * row + i
			for n: int in [k, k + 1, k + row, k + 1, k + row + 1, k + row]:
				st.add_index(n)
	return st.commit()


func _tube(points: PackedVector3Array, radii: PackedFloat32Array, look: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 9
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var flat := Vector3.BACK
		var over := flat.cross(along).normalized()
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var out := over * cos(a) + flat * sin(a)
			st.set_normal(out)
			st.set_color(look)
			st.add_vertex(points[i] + out * radii[i])
	for i in points.size() - 1:
		for s in sides:
			var k := i * (sides + 1) + s
			for n: int in [k, k + sides + 1, k + 1, k + 1, k + sides + 1, k + sides + 2]:
				st.add_index(n)
	return st.commit()


func _build_shore() -> void:
	var deep := 60.0 if view == View.VALLEY else 24.0
	var mid := 4.0 + deep * 0.5
	for s: float in [-1.0, 1.0]:
		_box(Vector3(330.0, 780.0, deep), Vector3(s * 175.0, -90.0, mid), 0.62)
		for k in 6:
			var x := s * (24.0 + float(k) * 48.0)
			_box(Vector3(11.0, 760.0, 26.0), Vector3(x, -96.0 - float(k % 2) * 14.0, 0.5), 0.70)
			_box(Vector3(14.0, 9.0, 31.0), Vector3(x, 118.0 + float(k % 3) * 34.0, 0.0), 0.66)
	_box(Vector3(26.0, 330.0, deep), Vector3(0.0, 180.0, mid), 0.62)
	_box(Vector3(26.0, 460.0, deep), Vector3(0.0, -234.0, mid), 0.62)
	for k in 5:
		_box(Vector3(620.0, 5.0, 8.0), Vector3(0.0, 42.0 + float(k) * 62.0, 0.6), 0.74)
		_box(Vector3(620.0, 5.0, 8.0), Vector3(0.0, -40.0 - float(k) * 70.0, 0.6), 0.60)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			_drum(3.4 - float(k) * 0.7, 700.0, Vector3(s * (44.0 + float(k) * 9.0), -90.0, 0.0), 1.25, 0.32)
	for k in 90:
		var long := _rng.randf_range(1.6, 7.5)
		_put(Kind.SPIKE, Transform3D(Basis.from_scale(Vector3(long * 0.05, long, long * 0.05)), Vector3(_rng.randf_range(-60.0, 60.0), 39.5 - long * 0.5, -3.0 + _rng.randf_range(-0.3, 0.3))), Color(1.9, 0.0, 0.0, BLOCK))


func _build_pantry() -> void:
	_rack(Vector3(-20.0, FLOOR, -640.0), 11, 62)
	_rack(Vector3(-214.0, FLOOR, -668.0), 9, 46)
	_rack(Vector3(182.0, FLOOR, -676.0), 10, 53)
	_rack(Vector3(344.0, FLOOR, -712.0), 7, 38)
	for x: float in [-126.0, 86.0, 278.0]:
		var high := 440.0 if x < 0.0 else 482.0 if x < 100.0 else 330.0
		_box(Vector3(19.0, high - FLOOR, 46.0), Vector3(x, (high + FLOOR) * 0.5, -652.0), 0.86, 0.010)
		_box(Vector3(24.0, 16.0, 52.0), Vector3(x, high + 8.0, -652.0), 0.80)
	_build_sign(Vector3(-20.0, FLOOR + 62.0 * BAY.y + 3.0, -624.0))


func _rack(foot: Vector3, wide: int, tall: int) -> void:
	var span := float(wide) * BAY.x
	var high := float(tall) * BAY.y
	_add_back(foot, span, high)
	for i in wide + 1:
		var x := -span * 0.5 + float(i) * BAY.x
		_box(Vector3(2.0 if i % 4 != 0 else 4.2, high, DEEP + (0.0 if i % 4 != 0 else 5.0)), foot + Vector3(x, high * 0.5, -DEEP * 0.5 + (0.0 if i % 4 != 0 else 2.5)), 0.92)
	for j in tall + 1:
		var y := float(j) * BAY.y
		if j % 9 != 4:
			_box(Vector3(span, 1.3, DEEP - 1.0), foot + Vector3(0.0, y, -DEEP * 0.5), 0.96, 0.0, 0.10)
			continue
		for i in wide:
			if _rng.randf() < 0.24:
				_box(Vector3(BAY.x - 2.4, 1.1, DEEP - 8.0), foot + Vector3((float(i) + 0.5) * BAY.x - span * 0.5, y - 4.4, -DEEP * 0.5), 0.80, 0.0, 0.45, Vector3(0.0, 0.0, _rng.randf_range(0.42, 0.62) * (1.0 if _rng.randf() < 0.5 else -1.0)))
			else:
				_box(Vector3(BAY.x, 1.3, DEEP - 1.0), foot + Vector3((float(i) + 0.5) * BAY.x - span * 0.5, y, -DEEP * 0.5), 0.96, 0.0, 0.10)
	for j in range(4, tall):
		for i in wide:
			var bay := foot + Vector3((float(i) + 0.5) * BAY.x - span * 0.5, float(j) * BAY.y + 0.7, 0.0)
			var dice := _rng.randf()
			if dice < 0.050:
				var size := Vector3(_rng.randf_range(2.5, 5.0), _rng.randf_range(2.0, 4.5), 4.0)
				_box(size, bay + Vector3(_rng.randf_range(-4.5, 4.5), size.y * 0.5, -_rng.randf_range(5.0, 14.0)), 0.74, 0.0, 0.9, Vector3(0.0, _rng.randf_range(-0.5, 0.5), 0.0))
			elif dice < 0.066:
				_lamp(bay + Vector3(0.0, BAY.y - 3.4, -3.0), 1.7)
			elif dice < 0.11:
				_box(Vector3(0.7, BAY.y - 1.3, 0.7), bay + Vector3(_rng.randf_range(-6.0, 6.0), (BAY.y - 1.3) * 0.5, -2.0), 0.7, 0.0, 0.7, Vector3(0.0, 0.0, _rng.randf_range(-0.2, 0.2)))
	_box(Vector3(span + 7.0, 6.0, DEEP + 9.0), foot + Vector3(0.0, high + 2.4, -DEEP * 0.5), 0.92)


func _add_back(foot: Vector3, span: float, high: float) -> void:
	var at := Vector3(foot.x, foot.y + high * 0.5, foot.z - DEEP)
	var x0 := at.x - span * 0.5
	var x1 := at.x + span * 0.5
	if hole.size.x <= 0.0 or hole.position.x < x0 or hole.end.x > x1:
		_box(Vector3(span, high, 4.0), at, 0.34)
		return
	var y0 := foot.y
	var y1 := foot.y + high
	for q: Array in [[x0, hole.position.x, y0, y1], [hole.end.x, x1, y0, y1], [hole.position.x, hole.end.x, y0, hole.position.y], [hole.position.x, hole.end.x, hole.end.y, y1]]:
		_box(Vector3(q[1] - q[0], q[3] - q[2], 4.0), Vector3((q[0] + q[1]) * 0.5, (q[2] + q[3]) * 0.5, at.z), 0.34)


func _lamp(at: Vector3, size: float) -> void:
	_put(Kind.BOX, Transform3D(Basis.from_scale(Vector3(size * 1.5, size * 0.6, size * 0.6)), at), Color(5.6, 0.0, 1.0, BLOCK))


func _build_sign(foot: Vector3, word: String = LETTERS, lost: int = 4, loose: int = 5) -> void:
	var tall := 40.0
	var step := 30.0
	var wide := step * float(word.length())
	for i in 9:
		var x := -wide * 0.5 + wide * float(i) / 8.0
		_bar(foot + Vector3(x, 0.0, -7.0), foot + Vector3(x, tall + 9.0, -7.0), 1.0)
		_bar(foot + Vector3(x, tall * 0.72, -7.0), foot + Vector3(x, 0.0, -23.0), 0.9)
	for y: float in [5.0, 27.0, 48.0]:
		_bar(foot + Vector3(-wide * 0.5, y, -7.0), foot + Vector3(wide * 0.5, y, -7.0), 0.9)
	for i in word.length():
		if i == lost:
			continue
		var text := TextMesh.new()
		text.font = WallSign.FONT
		text.text = word[i]
		text.font_size = 64
		text.pixel_size = tall / 46.0
		text.depth = 3.0
		var mi := MeshInstance3D.new()
		mi.mesh = text
		mi.position = foot + Vector3(-wide * 0.5 + (float(i) + 0.5) * step, 8.0 + tall * 0.5, -4.0)
		if i == loose:
			mi.rotation.z = -0.24
			mi.position.y -= 5.0
		var skin := _mat.duplicate() as ShaderMaterial
		skin.set_shader_parameter(&"stone", Color(0.74, 0.20, 0.15))
		skin.set_shader_parameter(&"lamps", Color(0.62, 0.15, 0.10) if i != 2 else Color(0.20, 0.05, 0.04))
		skin.set_shader_parameter(&"plain", true)
		_finish(mi, skin)


func _build_silos() -> void:
	for row: Array in [[-1.0, 138.0, -196.0, 5, 33.0, 72.0], [-1.0, 214.0, -160.0, 6, 34.0, 74.0], [1.0, 262.0, -150.0, 6, 37.0, 82.0]]:
		for k in int(row[3]):
			var r: float = row[4]
			var top := 96.0 + 78.0 * _rng.randf() + 26.0 * float(k % 2)
			_silo(Vector3(float(row[0]) * float(row[1]) + _rng.randf_range(-6.0, 6.0), 0.0, float(row[2]) - float(k) * float(row[5])), r, top, _rng.randf_range(0.80, 1.02))
	_silo(Vector3(166.0, 0.0, -292.0), 33.0, 124.0, 0.94)
	_silo(Vector3(170.0, 0.0, -376.0), 33.0, 150.0, 0.90)
	_burst_silo(Vector3(172.0, 0.0, -206.0), 35.0, 118.0)
	for spot: Array in [[-176.0, -128.0, 178.0], [-176.0, -412.0, 236.0], [226.0, -262.0, 226.0], [214.0, -432.0, 196.0]]:
		var high: float = spot[2]
		var at := Vector3(spot[0], (high + FLOOR) * 0.5, spot[1])
		_box(Vector3(25.0, high - FLOOR, 25.0), at, 0.84, 0.030)
		_box(Vector3(34.0, 22.0, 34.0), Vector3(at.x, high + 11.0, at.z), 0.74, 0.06, 0.15)
		_box(Vector3(16.0, 9.0, 16.0), Vector3(at.x, high + 26.0, at.z), 0.66, 0.0, 0.4)
		_bar(Vector3(at.x + 4.0, high + 30.0, at.z), Vector3(at.x + 4.0, high + 66.0, at.z), 0.8)
		_put(Kind.BOX, Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3(at.x + 4.0, high + 66.6, at.z)), Color(4.0, 0.0, 1.0, BLOCK))


func _silo(at: Vector3, r: float, top: float, bright: float) -> void:
	_drum(r, top - FLOOR, Vector3(at.x, (top + FLOOR) * 0.5, at.z), bright)
	_drum(r * 1.05, r * 0.42, Vector3(at.x, top + r * 0.21, at.z), bright, 0.0, Kind.CONE)
	_drum(r * 0.17, 7.0, Vector3(at.x, top + r * 0.42 + 3.0, at.z), 0.7, 0.5)
	var y := top - 5.0
	while y > -300.0:
		_drum(r + 0.9, 2.2, Vector3(at.x, y, at.z), bright * 0.86, 0.35)
		y -= 34.0
	var side := -signf(at.x)
	_box(Vector3(1.8, top + 330.0, 3.4), Vector3(at.x + side * (r + 1.2), (top - 330.0) * 0.5, at.z), 0.95, 0.0, 0.35)
	for k in 3:
		_box(Vector3(4.4, 1.2, 9.0), Vector3(at.x + side * (r + 2.4), top - 24.0 - float(k) * 68.0, at.z), 0.8, 0.0, 0.5)


func _burst_silo(at: Vector3, r: float, top: float) -> void:
	var mi := MeshInstance3D.new()
	var hole := Vector2(deg_to_rad(-118.0), deg_to_rad(-22.0))
	var shell := PackedVector2Array([Vector2(r, 0.0), Vector2(r, top - 24.0), Vector2(r - 2.6, top - 24.0), Vector2(r - 2.6, 0.0)])
	mi.mesh = _lathe(shell, hole.y, hole.x + TAU, 26, Color(0.92, 0.0, 0.0, DRUM), 0.42)
	mi.position = Vector3(at.x, 0.0, at.z)
	_finish(mi)
	_drum(r, -FLOOR, Vector3(at.x, FLOOR * 0.5, at.z), 0.92)
	_drum(r - 3.0, 1.0, Vector3(at.x, 1.0, at.z), 0.5)
	for k in 7:
		var a := lerpf(hole.y, hole.x + TAU, (float(k) + 0.5) / 7.0)
		var out := Vector3(sin(a), 0.0, cos(a))
		var cut := _rng.randf_range(4.0, 30.0)
		_box(Vector3(12.0, cut, 2.0), Vector3(at.x, top - 24.0 + cut * 0.5, at.z) + out * (r - 1.6), 0.9, 0.0, 0.1, Vector3(_rng.randf_range(-0.1, 0.1), a, 0.0))
	for side in 2:
		var y := 0.0
		while y < top - 25.0:
			var tall := _rng.randf_range(4.0, 10.0)
			var span := _rng.randf_range(0.02, 0.34) + (0.30 if y < 16.0 else 0.0)
			var a := hole.x + span * 0.5 if side == 0 else hole.y - span * 0.5
			var out := Vector3(sin(a), 0.0, cos(a))
			_box(Vector3(span * r, tall, 2.4), Vector3(at.x, y + tall * 0.5, at.z) + out * (r - 1.4), 0.92, 0.0, 0.12, Vector3(0.0, a, 0.0))
			y += tall
	var mouth := (hole.x + hole.y) * 0.5
	var spill := Vector3(sin(mouth), 0.0, cos(mouth))
	for k in 5:
		var q := float(k) / 4.0
		_drum(lerpf(24.0, 9.0, q), 5.0, Vector3(at.x, 2.5 + q * 17.0, at.z) + spill * lerpf(r - 6.0, 6.0, q), 0.86, 0.3)
	for k in 16:
		var a := lerpf(hole.x, hole.y, float(k % 2)) + _rng.randf_range(-0.05, 0.05)
		var out := Vector3(sin(a), 0.0, cos(a))
		var y := 8.0 + float(k) * 7.0
		_bar(Vector3(at.x, y, at.z) + out * (r - 1.0), Vector3(at.x, y + _rng.randf_range(-6.0, 2.0), at.z) + out.rotated(Vector3.UP, (0.16 if k % 2 == 0 else -0.16) * _rng.randf_range(0.4, 1.6)) * (r - 0.6), 0.5)
	for k in 4:
		_bar(Vector3(at.x - r + 3.0, 24.0 + float(k) * 26.0, at.z), Vector3(at.x + r - 3.0, 24.0 + float(k) * 26.0, at.z), 1.8)
	_lamp(Vector3(at.x + 6.0, 14.0, at.z + 4.0), 1.6)


func _build_galleries() -> void:
	_gallery(Vector3(-176.0, 150.0, -412.0), Vector3(-126.0, 214.0, -640.0), 9.0)
	_gallery(Vector3(226.0, 176.0, -262.0), Vector3(86.0, 262.0, -640.0), 9.0)
	_gallery(Vector3(-176.0, 104.0, -136.0), Vector3(-176.0, 176.0, -400.0), 8.0)
	_gallery(Vector3(226.0, 128.0, -272.0), Vector3(214.0, 150.0, -420.0), 8.0)
	_gallery(Vector3(-164.0, 66.0, -412.0), Vector3(204.0, 92.0, -432.0), 9.0)
	_gallery(Vector3(-126.0, 60.0, -632.0), Vector3(240.0, 34.0, -636.0), 9.0)
	_gallery(Vector3(-164.0, -70.0, -300.0), Vector3(-36.0, -84.0, -306.0), 8.0)
	_gallery(Vector3(134.0, -92.0, -312.0), Vector3(26.0, -78.0, -308.0), 8.0)
	_box(Vector3(34.0, 9.0, 8.0), Vector3(-6.0, -118.0, -306.0), 0.8, 0.0, 0.5, Vector3(0.0, 0.0, -1.15))
	for off: float in [-3.0, 3.0]:
		_bar(Vector3(-37.0, -82.0, -306.0 + off), Vector3(-13.6, -101.0, -306.0 + off), 1.0)


func _gallery(a: Vector3, b: Vector3, size: float) -> void:
	var way := (b - a).normalized()
	var long := a.distance_to(b)
	var turned := Basis.looking_at(way, Vector3.UP)
	_put(Kind.BOX, Transform3D(turned * Basis.from_scale(Vector3(size, size * 0.86, long)), (a + b) * 0.5), Color(0.86, 0.045, 0.30, BLOCK))
	var ribs := int(long / 15.0)
	var low := turned * Vector3(0.0, -size * 1.15, 0.0)
	for i in ribs + 1:
		var at := a.lerp(b, float(i) / float(ribs))
		_put(Kind.BOX, Transform3D(turned * Basis.from_scale(Vector3(size + 1.2, size * 0.86 + 1.2, 1.3)), at), Color(0.72, 0.0, 0.6, BLOCK))
		if i == ribs:
			break
		var next := a.lerp(b, float(i + 1) / float(ribs))
		for s: float in [-1.0, 1.0]:
			var out := turned * Vector3(s * size * 0.42, 0.0, 0.0)
			_bar(at + low + out, next + low + out, 0.7)
			_bar(at + low * (0.36 if i % 2 == 0 else 1.0) + out, next + low * (1.0 if i % 2 == 0 else 0.36) + out, 0.6)
	for k in int(long / 9.0):
		var drop := _rng.randf_range(1.5, 6.5)
		_put(Kind.SPIKE, Transform3D(Basis.from_scale(Vector3(0.05 * drop, drop, 0.05 * drop)), a.lerp(b, _rng.randf()) + turned * Vector3(size * 0.5 * (1.0 if k % 2 == 0 else -1.0), -size * 0.43 - drop * 0.5, 0.0)), Color(1.8, 0.0, 0.0, BLOCK))


func _build_hooks() -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in 5:
		points.append(Vector3(0.0, 8.0 - float(k) * 1.7, 0.0))
		radii.append(0.42 + 0.05 * float(k))
	for k in 13:
		var a := deg_to_rad(-6.0 + float(k) * 17.5)
		points.append(Vector3(-2.5 + cos(a) * 2.5, 0.6 - sin(a) * 2.9, 0.0))
		radii.append(lerpf(0.66, 0.10, pow(float(k) / 12.0, 1.7)))
	var shape := _tube(points, radii, Color(2.5, 0.0, 0.55, BLOCK))
	for line: Array in [[-96.0, 92.0, 1.7, 13], [-190.0, 78.0, 2.6, 10], [-330.0, 84.0, 3.0, 9]]:
		var z: float = line[0]
		var y: float = line[1]
		var big: float = line[2]
		for off: float in [-2.6, 2.6]:
			_bar(Vector3(-142.0, y, z + off), Vector3(182.0, y, z + off), 1.5)
			_bar(Vector3(-142.0, y + 9.0, z + off), Vector3(182.0, y + 9.0, z + off), 1.1)
		for i in 27:
			var x := -142.0 + 12.0 * float(i)
			_bar(Vector3(x, y, z), Vector3(x + 12.0, y + 9.0, z) if i % 2 == 0 else Vector3(x, y + 9.0, z), 0.7)
			if i % 2 == 1:
				_bar(Vector3(x, y + 9.0, z), Vector3(x + 12.0, y, z), 0.7)
		var count: int = line[3]
		for i in count:
			if i in [4, 8]:
				continue
			var x := lerpf(-124.0, 164.0, (float(i) + _rng.randf_range(0.25, 0.75)) / float(count))
			var arm := Node3D.new()
			arm.position = Vector3(x, y - 1.0, z)
			arm.set_meta(&"phase", _rng.randf() * TAU)
			add_child(arm)
			_hooks.append(arm)
			var chain := _rng.randf_range(5.0, 13.0) * big
			var rope := MeshInstance3D.new()
			var rod := BoxMesh.new()
			rod.size = Vector3(0.34 * big, chain, 0.34 * big)
			rope.mesh = rod
			rope.position.y = -chain * 0.5
			var dull := _mat.duplicate() as ShaderMaterial
			dull.set_shader_parameter(&"plain", true)
			dull.set_shader_parameter(&"stone", Color(0.22, 0.17, 0.14))
			_finish(rope, dull)
			rope.reparent(arm, false)
			var hook := MeshInstance3D.new()
			hook.mesh = shape
			hook.position.y = -chain - 8.0 * big
			hook.scale = Vector3.ONE * big
			hook.rotation.y = PI if _rng.randf() < 0.5 else 0.0
			_finish(hook)
			hook.reparent(arm, false)


func _build_town(rows: int) -> void:
	var cell := 50.0
	for i in range(-9, 11):
		for j in rows:
			var x := float(i) * cell + _rng.randf_range(-7.0, 7.0)
			var z := -76.0 - float(j) * cell + _rng.randf_range(-7.0, 7.0)
			var river := absf(x + 10.0 + 34.0 * sin(z * 0.011))
			if river < 27.0:
				continue
			var top := lerpf(-318.0, -168.0, smoothstep(27.0, 330.0, river)) + _rng.randf_range(-34.0, 30.0)
			var wide := Vector2(_rng.randf_range(24.0, 43.0), _rng.randf_range(24.0, 43.0))
			_box(Vector3(wide.x, top - FLOOR, wide.y), Vector3(x, (top + FLOOR) * 0.5, z), _rng.randf_range(0.72, 1.05), 0.075, 0.05)
			if _rng.randf() < 0.55:
				var cap := _rng.randf_range(5.0, 17.0)
				_box(Vector3(wide.x * 0.46, cap, wide.y * 0.5), Vector3(x + _rng.randf_range(-6.0, 6.0), top + cap * 0.5, z + _rng.randf_range(-5.0, 5.0)), 0.8, 0.05, 0.2)
			elif _rng.randf() < 0.4:
				_drum(_rng.randf_range(4.0, 9.0), 22.0, Vector3(x, top + 10.0, z), 0.9, 0.2)
	for k in 5:
		var z := -170.0 - float(k) * 150.0
		_bar(Vector3(-86.0, -196.0 - float(k % 2) * 34.0, z), Vector3(74.0, -204.0 - float(k % 2) * 30.0, z - 14.0), 6.0, 0.9, 0.15)


func _build_canyon() -> void:
	for row: Array in [[-1.0, 134.0, -330.0, 31, 50], [1.0, 138.0, -300.0, 28, 44], [-1.0, 158.0, -960.0, 32, 42], [1.0, 150.0, -900.0, 33, 55], [-1.0, 142.0, -1580.0, 32, 53], [1.0, 156.0, -1540.0, 34, 45]]:
		var s: float = row[0]
		_frame = Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * float(row[1]), 0.0, float(row[2])))
		_rack(Vector3(0.0, FLOOR, 0.0), row[3], row[4])
	_frame = Transform3D.IDENTITY
	for spot: Array in [[-132.0, -622.0, 292.0], [134.0, -576.0, 236.0], [-150.0, -1272.0, 214.0], [148.0, -1216.0, 330.0], [-126.0, -34.0, 262.0], [132.0, -32.0, 208.0], [-140.0, -1900.0, 318.0], [148.0, -1876.0, 244.0]]:
		var high: float = spot[2]
		_box(Vector3(34.0, high - FLOOR, 30.0), Vector3(spot[0], (high + FLOOR) * 0.5, spot[1]), 0.84, 0.050)
		_box(Vector3(42.0, 14.0, 38.0), Vector3(spot[0], high + 7.0, spot[1]), 0.72, 0.03, 0.2)
		_bar(Vector3(spot[0], high + 14.0, spot[1]), Vector3(spot[0], high + 52.0, spot[1]), 0.9)
		_put(Kind.BOX, Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3(spot[0], high + 52.6, spot[1])), Color(4.0, 0.0, 1.0, BLOCK))
	for spot: Array in [[-98.0, 96.0, -250.0], [102.0, 74.0, -372.0], [-102.0, 132.0, -520.0], [104.0, 118.0, -700.0], [-122.0, 88.0, -840.0], [116.0, 150.0, -1010.0], [-124.0, 120.0, -1120.0], [-108.0, 108.0, -1410.0], [120.0, 134.0, -1470.0], [-106.0, 128.0, -1660.0]]:
		_build_icefall(Vector3(spot[0], spot[1], spot[2]), signf(spot[0]))
	_gallery(Vector3(-130.0, 118.0, -196.0), Vector3(134.0, 96.0, -214.0), 9.0)
	_gallery(Vector3(-132.0, 150.0, -622.0), Vector3(134.0, 128.0, -576.0), 11.0)
	_gallery(Vector3(-152.0, 104.0, -908.0), Vector3(146.0, 132.0, -926.0), 9.0)
	_gallery(Vector3(-150.0, 176.0, -1272.0), Vector3(148.0, 196.0, -1216.0), 11.0)
	_gallery(Vector3(-140.0, 148.0, -1560.0), Vector3(154.0, 166.0, -1590.0), 9.0)
	_gallery(Vector3(-140.0, 190.0, -1900.0), Vector3(148.0, 174.0, -1876.0), 11.0)
	_gallery(Vector3(-130.0, -96.0, -440.0), Vector3(134.0, -112.0, -452.0), 9.0)
	_gallery(Vector3(-150.0, -84.0, -1040.0), Vector3(146.0, -104.0, -1060.0), 9.0)


func _build_icefall(lip: Vector3, s: float) -> void:
	_box(Vector3(26.0, 7.0, 22.0), lip + Vector3(s * 8.0, 2.0, 0.0), 0.78, 0.0, 0.6)
	_drum(4.2, 30.0, lip + Vector3(s * 10.0, -14.0, 0.0), 0.8, 0.7)
	for k in 17:
		var along := (float(k) - 8.0) * 1.25
		var long := (150.0 - absf(along) * 7.0) * _rng.randf_range(0.55, 1.0)
		var wide := _rng.randf_range(1.5, 3.4)
		_put(Kind.SPIKE, Transform3D(Basis.from_scale(Vector3(wide, long, wide)), lip + Vector3(-s * _rng.randf_range(2.0, 7.0), 1.0 - long * 0.5, along)), Color(_rng.randf_range(1.5, 2.3), 0.0, 0.0, BLOCK))
	for k in 9:
		var along := (float(k) - 4.0) * 2.2
		_drum(_rng.randf_range(2.2, 3.6), 6.0, lip + Vector3(-s * _rng.randf_range(2.0, 6.0), 0.4, along), _rng.randf_range(1.7, 2.2))


func _build_kitchen() -> void:
	for part: Array in [[Vector3(210.0, 640.0, 90.0), Vector3(0.0, 0.0, 0.0), 0.15], [Vector3(120.0, 900.0, 70.0), Vector3(0.0, 0.0, -10.0), 0.17], [Vector3(54.0, 1110.0, 50.0), Vector3(0.0, 0.0, -20.0), 0.11], [Vector3(330.0, 420.0, 110.0), Vector3(0.0, 0.0, -14.0), 0.10]]:
		var size: Vector3 = part[0]
		_box(size, Vector3(0.0, FLOOR + size.y * 0.5, END) + part[1], 0.86, part[2])
		_box(Vector3(size.x + 8.0, 9.0, size.z + 8.0), Vector3(0.0, FLOOR + size.y + 4.0, END) + part[1], 0.78, 0.0, 0.1)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var x := s * (128.0 + 46.0 * float(k))
			_drum(13.0, 760.0 - float(k) * 130.0, Vector3(x, FLOOR + 380.0 - float(k) * 65.0, END + 4.0), 0.92, 0.2)
			for n in 3:
				_drum(14.2, 7.0, Vector3(x, FLOOR + 690.0 - float(k) * 130.0 - float(n) * 48.0, END + 4.0), 0.55, 0.8)
		for k in 9:
			_box(Vector3(6.0, 640.0, 5.0), Vector3(s * (12.0 + 11.6 * float(k)), FLOOR + 320.0, END + 46.0), 0.72)
		for k in 4:
			var top := 120.0 + 90.0 * _rng.randf()
			_box(Vector3(90.0, top - FLOOR, 90.0), Vector3(s * (270.0 + 110.0 * float(k)), (top + FLOOR) * 0.5, END - 60.0 + 30.0 * float(k % 2)), 0.8, 0.06)
	_build_sign(Vector3(0.0, FLOOR + 644.0, END + 62.0), KITCHEN, 6, 2)


func _build_ropeway() -> void:
	if ride_from == Vector3.ZERO:
		return
	var to := Vector3(0.0, 96.0, END + 50.0)
	var count := 5
	var last := ride_from
	for i in range(1, count + 1):
		var f := float(i) / float(count)
		var at := ride_from.lerp(to, f)
		if i < count:
			for s: float in [-1.0, 1.0]:
				_bar(Vector3(at.x + s * 13.0, FLOOR, at.z), at + Vector3(s * 4.8, 5.0, 0.0), 1.7, 0.8, 0.5)
				_bar(at + Vector3(s * ROPE, 5.4, 0.0), at + Vector3(s * ROPE, 0.1, 0.0), 0.34, 0.8, 0.5)
				for k in 9:
					var y0 := lerpf(at.y - 9.0, at.y - 210.0, float(k) / 9.0)
					var y1 := lerpf(at.y - 9.0, at.y - 210.0, float(k + 1) / 9.0)
					_bar(Vector3(at.x + s * 5.4, y0, at.z), Vector3(at.x - s * 6.0, y1, at.z), 0.6, 0.8, 0.6)
			_bar(at + Vector3(-6.4, 5.6, 0.0), at + Vector3(6.4, 5.6, 0.0), 1.6, 0.8, 0.5)
			_lamp(at + Vector3(0.0, 8.0, 0.6), 1.1)
		for s: float in [-ROPE, ROPE]:
			var prior := last + Vector3(s, 0.0, 0.0)
			for k in range(1, 9):
				var q := float(k) / 8.0
				var next := last.lerp(at, q) + Vector3(s, -sin(q * PI) * 5.0, 0.0)
				_bar(prior, next, 0.16, 0.5, 0.2)
				prior = next
		last = at


func _build_far() -> void:
	for spot: Array in [[-430.0, -930.0, 104.0, 250.0], [-268.0, -1090.0, 96.0, 205.0], [474.0, -1010.0, 112.0, 268.0]]:
		var r: float = spot[2]
		var high: float = spot[3]
		var profile := PackedVector2Array()
		for i in 13:
			var f := float(i) / 12.0
			var pinch := (f - 0.76) * 1.7
			profile.append(Vector2(r * 0.60 * sqrt(1.0 + pinch * pinch * 1.4), lerpf(FLOOR, high, f)))
		var mi := MeshInstance3D.new()
		mi.mesh = _lathe(profile, 0.0, TAU, 30, Color(0.96, 0.0, 0.0, DRUM))
		mi.position = Vector3(spot[0], 0.0, spot[1])
		_finish(mi)
	for k in 26:
		var x := -1000.0 + 80.0 * float(k) + _rng.randf_range(-24.0, 24.0)
		var top := _rng.randf_range(-40.0, 300.0) * (0.7 + 0.3 * absf(x) / 1000.0)
		var z := _rng.randf_range(-1180.0, -1420.0)
		if k % 3 == 0:
			_drum(_rng.randf_range(38.0, 56.0), top - FLOOR, Vector3(x, (top + FLOOR) * 0.5, z), 1.0)
		else:
			_box(Vector3(_rng.randf_range(50.0, 96.0), top - FLOOR, 60.0), Vector3(x, (top + FLOOR) * 0.5, z), 0.9, 0.05)
	for s: float in [-1.0, 1.0]:
		for k in 7:
			var top := 60.0 + 220.0 * _rng.randf()
			_box(Vector3(80.0, top - FLOOR, 92.0), Vector3(s * (390.0 + 36.0 * float(k % 2)), (top + FLOOR) * 0.5, -70.0 - 122.0 * float(k)), 0.78, 0.04)


func _build_sky() -> void:
	_sky = SubViewport.new()
	_sky.size = SKY_SIZE
	_sky.disable_3d = true
	_sky.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var sheet := ColorRect.new()
	sheet.size = Vector2(SKY_SIZE)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = AURORA
	sheet.material = _sky_mat
	_sky.add_child(sheet)
	add_child(_sky)


func get_sky() -> Texture2D:
	return _sky.get_texture()


func set_awake(on: bool) -> void:
	visible = on
	set_process(on)
	_sky.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	var breath := 0.84 + 0.16 * sin(_t * 0.31) * sin(_t * 0.17 + 1.0)
	_sky_mat.set_shader_parameter(&"clock", _t)
	_sky_mat.set_shader_parameter(&"power", breath)
	_mat.set_shader_parameter(&"glow", GLOW * breath)
	for arm in _hooks:
		var phase: float = arm.get_meta(&"phase")
		arm.rotation.z = sin(_t * 0.46 + phase) * 0.030
		arm.rotation.x = sin(_t * 0.39 + phase * 1.7) * 0.022
