@tool
class_name GripPlate
extends StaticBody3D


const MESH: Material = preload("res://materials/grip_mesh.tres")
const FRAME: Material = preload("res://materials/grip_frame.tres")
const THICK := 0.16
const RUNG_STEP := 0.9
const RUNG := Vector2(0.09, 0.06)
const RAIL := Vector2(0.16, 0.15)
const KEEP_IN := 0.46
const WEAVE := Vector2(1.3, 1.1)
const FLAT := 0.004

@export var left: PackedVector3Array = PackedVector3Array()
@export var right: PackedVector3Array = PackedVector3Array()
@export var guarded: bool = true
@export var backing: float = 0.0
@export var backing_skin: Material
@export var turning: bool = false

var _mid: PackedVector3Array = PackedVector3Array()
var _ups: PackedVector3Array = PackedVector3Array()
var _ways: PackedVector3Array = PackedVector3Array()


static func bend(from: Transform3D, steps: Array, width: float) -> Array[PackedVector3Array]:
	var at := from
	var half := width * 0.5
	var out: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var put := func(spot: Transform3D) -> void:
		out[0].append(spot * Vector3(-half, 0.0, 0.0))
		out[1].append(spot * Vector3(half, 0.0, 0.0))
	put.call(at)
	for step: Dictionary in steps:
		var run: float = step.get("run", 0.0)
		var pitch := deg_to_rad(float(step.get("pitch", 0.0)))
		var roll := deg_to_rad(float(step.get("roll", 0.0)))
		var yaw := deg_to_rad(float(step.get("yaw", 0.0)))
		var turn := absf(pitch) + absf(roll) + absf(yaw)
		var parts := maxi(1, ceili(maxf(turn / deg_to_rad(7.5), run / 6.0 if turn > 0.0 else 1.0)))
		for i in parts:
			var half_turn := Basis.from_euler(Vector3(pitch, yaw, roll) * 0.5 / float(parts))
			at.basis = (at.basis * half_turn).orthonormalized()
			at.origin -= at.basis.z * run / float(parts)
			at.basis = (at.basis * half_turn).orthonormalized()
			put.call(at)
	return out


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"grip_plates")
	build()


func build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var count := mini(left.size(), right.size())
	if count < 2:
		return
	_mid.clear()
	_ups.clear()
	_ways.clear()
	for i in count:
		_mid.append((left[i] + right[i]) * 0.5)
	for i in count:
		var along := (_mid[mini(i + 1, count - 1)] - _mid[maxi(i - 1, 0)]).normalized()
		var across := (right[i] - left[i]).normalized()
		_ups.append(across.cross(along).normalized())
		_ways.append(_ups[i].cross(across).normalized())
	_add_sheet(count)
	_add_frame(count)
	if backing > 0.0:
		_add_backing(count)
	_add_shapes(count)


func _add_sheet(count: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := 0.0
	var base := 0
	for i in count - 1:
		var long := _mid[i].distance_to(_mid[i + 1])
		var grid := _get_weave(i)
		for r in grid.y + 1:
			var t := float(r) / float(grid.y)
			var a := left[i].lerp(left[i + 1], t)
			var b := right[i].lerp(right[i + 1], t)
			var up := _ups[i].lerp(_ups[i + 1], t).normalized()
			var side := (b - a).normalized()
			var wide := a.distance_to(b)
			for k in grid.x + 1:
				var f := float(k) / float(grid.x)
				st.set_normal(up)
				st.set_uv(Vector2((f - 0.5) * wide, far + long * t))
				st.set_tangent(Plane(side, 1.0))
				st.add_vertex(a.lerp(b, f))
		for r in grid.y:
			for k in grid.x:
				var n := base + r * (grid.x + 1) + k
				var m := n + grid.x + 1
				for id: int in [n, m, n + 1, n + 1, m, m + 1]:
					st.add_index(id)
		base += (grid.x + 1) * (grid.y + 1)
		far += long
	_show(st.commit(), MESH)


func _get_weave(i: int) -> Vector2i:
	var n := (right[i] - left[i]).cross(left[i + 1] - left[i]).normalized()
	if absf((right[i + 1] - left[i]).dot(n)) < FLAT and absf(left[i].distance_to(left[i + 1]) - right[i].distance_to(right[i + 1])) < FLAT:
		return Vector2i.ONE
	return Vector2i(maxi(2, ceili(left[i].distance_to(right[i]) / WEAVE.x)), maxi(1, ceili(_mid[i].distance_to(_mid[i + 1]) / WEAVE.y)))


func _add_frame(count: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge: PackedVector3Array in [left, right]:
		var out := -1.0 if edge == left else 1.0
		for i in count - 1:
			_add_bar(st, edge[i], edge[i + 1], _ups[i], _ups[i + 1], (right[i] - left[i]).normalized() * out, (right[i + 1] - left[i + 1]).normalized() * out, RAIL.x, RAIL.y, THICK)
	for i in count - 1:
		_quad(st, right[i] - _ups[i] * THICK, right[i + 1] - _ups[i + 1] * THICK, left[i + 1] - _ups[i + 1] * THICK, left[i] - _ups[i] * THICK)
	for i: int in [0, count - 1]:
		var a := left[i] - _ups[i] * THICK
		var b := right[i] - _ups[i] * THICK
		if i == 0:
			_quad(st, left[i], right[i], b, a)
		else:
			_quad(st, right[i], left[i], a, b)
	var far := 0.0
	var next := RUNG_STEP * 0.5
	for i in count - 1:
		var long := _mid[i].distance_to(_mid[i + 1])
		while next < far + long:
			var t := (next - far) / long
			var up := _ups[i].lerp(_ups[i + 1], t).normalized()
			var a := left[i].lerp(left[i + 1], t)
			var b := right[i].lerp(right[i + 1], t)
			_add_rung(st, a, b, up)
			next += RUNG_STEP
		far += long
	st.index()
	_show(st.commit(), FRAME)


func _add_backing(count: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := THICK + backing
	var rows: Array[PackedVector3Array] = []
	for i in count:
		var across := (right[i] - left[i]).normalized() * RAIL.x * 0.5
		var up := _ups[i]
		rows.append(PackedVector3Array([left[i] - across - up * THICK, right[i] + across - up * THICK, right[i] + across - up * low, left[i] - across - up * low]))
	for i in count - 1:
		var a := rows[i]
		var b := rows[i + 1]
		_quad(st, a[1], a[2], b[2], b[1])
		_quad(st, a[3], a[0], b[0], b[3])
		_quad(st, a[2], a[3], b[3], b[2])
	_quad(st, rows[0][0], rows[0][1], rows[0][2], rows[0][3])
	_quad(st, rows[count - 1][1], rows[count - 1][0], rows[count - 1][3], rows[count - 1][2])
	st.index()
	_show(st.commit(), backing_skin if backing_skin != null else FRAME)


func _add_rung(st: SurfaceTool, a: Vector3, b: Vector3, up: Vector3) -> void:
	var along := up.cross((b - a).normalized()).normalized() * RUNG.x * 0.5
	var high := up * RUNG.y
	_quad(st, a - along + high, a + along + high, b + along + high, b - along + high)
	_quad(st, a + along, b + along, b + along + high, a + along + high)
	_quad(st, b - along, a - along, a - along + high, b - along + high)


func _add_bar(st: SurfaceTool, a: Vector3, b: Vector3, up_a: Vector3, up_b: Vector3, out_a: Vector3, out_b: Vector3, wide: float, high: float, deep: float) -> void:
	var ring := [[0.0, -deep], [0.0, high], [wide, high], [wide, -deep]]
	for k in 4:
		var p: Array = ring[k]
		var q: Array = ring[(k + 1) % 4]
		var v0 := a + out_a * float(p[0]) + up_a * float(p[1])
		var v1 := a + out_a * float(q[0]) + up_a * float(q[1])
		var v2 := b + out_b * float(q[0]) + up_b * float(q[1])
		var v3 := b + out_b * float(p[0]) + up_b * float(p[1])
		if (v1 - v0).cross(v3 - v0).dot(a + out_a * wide * 0.5 + up_a * (high - deep) * 0.5 - v0) < 0.0:
			_quad(st, v0, v1, v2, v3)
		else:
			_quad(st, v3, v2, v1, v0)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	var u := (b - a).normalized()
	var v := n.cross(u)
	for at: Vector3 in [a, c, b, a, d, c]:
		st.set_normal(-n)
		st.set_uv(Vector2(at.dot(u), at.dot(v)))
		st.add_vertex(at)


func _show(mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)


func _add_shapes(count: int) -> void:
	var front := PackedVector3Array()
	var rest := PackedVector3Array()
	var deep := THICK + backing
	for i in count - 1:
		var grid := _get_weave(i)
		for r in grid.y:
			var t0 := float(r) / float(grid.y)
			var t1 := float(r + 1) / float(grid.y)
			for k in grid.x:
				var f0 := float(k) / float(grid.x)
				var f1 := float(k + 1) / float(grid.x)
				var p := _get_spot(i, t0, f0)
				var q := _get_spot(i, t1, f0)
				var u := _get_spot(i, t0, f1)
				var v := _get_spot(i, t1, f1)
				front.append_array([p, q, u, u, q, v])
		var a := left[i] - _ups[i] * deep
		var b := right[i] - _ups[i] * deep
		var c := right[i + 1] - _ups[i + 1] * deep
		var d := left[i + 1] - _ups[i + 1] * deep
		rest.append_array([a, c, b, a, d, c, left[i], a, d, left[i], d, left[i + 1], right[i], b, c, right[i], c, right[i + 1]])
	for list: PackedVector3Array in [front, rest]:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(list)
		var holder := CollisionShape3D.new()
		holder.shape = shape
		add_child(holder)


func _get_spot(i: int, t: float, f: float) -> Vector3:
	return left[i].lerp(left[i + 1], t).lerp(right[i].lerp(right[i + 1], t), f)


func _seek(at: Vector3) -> Array:
	var here := to_local(at)
	var best := INF
	var out: Array = [0, 0.0]
	var before := (here - _mid[0]).dot(_ways[0])
	for i in _mid.size() - 1:
		var start := before
		var end := (here - _mid[i + 1]).dot(_ways[i + 1])
		before = end
		var t := 0.0 if absf(start) < absf(end) else 1.0
		if start >= 0.0 and end <= 0.0:
			t = start / maxf(start - end, 0.0001)
		var a := left[i].lerp(left[i + 1], t)
		var b := right[i].lerp(right[i + 1], t)
		var far := here.distance_squared_to(Geometry3D.get_closest_point_to_segment(here, a, b))
		if far < best:
			best = far
			out = [i, t]
	return out


func get_up_at(at: Vector3) -> Vector3:
	var k := _seek(at)
	return (global_basis * _ups[k[0]].slerp(_ups[k[0] + 1], k[1])).normalized()


func keep_in(at: Vector3) -> Vector3:
	if not guarded:
		return at
	var k := _seek(at)
	var a := left[k[0]].lerp(left[k[0] + 1], k[1])
	var b := right[k[0]].lerp(right[k[0] + 1], k[1])
	var across := b - a
	var wide := across.length()
	across /= wide
	var here := to_local(at)
	var off := (here - a).dot(across)
	var kept := clampf(off, minf(KEEP_IN, wide * 0.5), maxf(wide - KEEP_IN, wide * 0.5))
	return at if is_equal_approx(off, kept) else to_global(here + across * (kept - off))


func is_front(shape_index: int) -> bool:
	return shape_index == 0
