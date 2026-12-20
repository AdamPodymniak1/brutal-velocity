@tool
class_name GrindRail
extends Path3D


@export var rail_radius: float = 0.21:
	set(value):
		rail_radius = value
		if is_inside_tree():
			rebuild_rail()
@export var grab_radius: float = 1.65:
	set(value):
		grab_radius = value
		if is_inside_tree():
			rebuild_rail()
@export var rail_color: Color = Color(0.24, 0.46, 0.48):
	set(value):
		rail_color = value
		if is_inside_tree():
			rebuild_rail()
@export var pipe_variant: int = 0:
	set(value):
		pipe_variant = posmod(value, 4)
		if is_inside_tree():
			rebuild_rail()
@export var support_spacing: float = 14.0
@export var generate_supports: bool = false

var _visual_root: Node3D
var _trigger_area: Area3D


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"grind_rails")
	if not curve_changed.is_connected(rebuild_rail):
		curve_changed.connect(rebuild_rail)
	rebuild_rail()


func set_points_world(points: Array[Vector3], smooth_tension: float = 0.35) -> void:
	var c := Curve3D.new()
	c.bake_interval = 0.45
	var n := points.size()
	for i in range(n):
		var p := to_local(points[i])
		var handle_in := Vector3.ZERO
		var handle_out := Vector3.ZERO
		if n >= 3:
			var prev_p := to_local(points[maxi(0, i - 1)])
			var next_p := to_local(points[mini(n - 1, i + 1)])
			var tangent := (next_p - prev_p) * smooth_tension
			if i > 0:
				handle_in = -tangent * 0.5
			if i < n - 1:
				handle_out = tangent * 0.5
		c.add_point(p, handle_in, handle_out)
	curve = c
	rebuild_rail()


func get_hanger_world_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if curve == null or curve.get_baked_length() < 0.5:
		return pts
	var total_len := curve.get_baked_length()
	var cnt := maxi(2, int(ceil(total_len / maxf(support_spacing, 8.0))) + 1)
	for i in range(cnt):
		var frac := float(i) / float(cnt - 1)
		var d := clampf(lerpf(1.2, maxf(total_len - 1.2, 1.2), frac), 0.0, total_len)
		pts.append(to_global(curve.sample_baked(d)))
	return pts


func rebuild_rail() -> void:
	if _visual_root != null and is_instance_valid(_visual_root):
		remove_child(_visual_root)
		_visual_root.queue_free()
	if _trigger_area != null and is_instance_valid(_trigger_area):
		remove_child(_trigger_area)
		_trigger_area.queue_free()

	if curve == null or curve.get_baked_length() < 0.5:
		return

	_visual_root = Node3D.new()
	_visual_root.name = "RailGeometry"
	add_child(_visual_root)

	var pipe_mat := _make_pipe_material()
	var collar_mat := _make_collar_material()
	var total_len := curve.get_baked_length()
	var seg_len := 1.45
	var seg_count := maxi(3, int(ceil(total_len / seg_len)))
	var step := total_len / float(seg_count)

	var main_rad := rail_radius
	var sides := 10
	var flange_interval := 5.5
	if pipe_variant == 1:
		main_rad = rail_radius * 0.92
		sides = 10
		flange_interval = 4.6
	elif pipe_variant == 2:
		main_rad = rail_radius * 1.16
		sides = 12
		flange_interval = 6.2
	elif pipe_variant == 3:
		main_rad = rail_radius * 1.05
		sides = 8
		flange_interval = 5.2

	var ring_centers: Array[Vector3] = []
	var ring_rights: Array[Vector3] = []
	var ring_ups: Array[Vector3] = []
	var ring_fwds: Array[Vector3] = []

	for i in range(seg_count + 1):
		var d := clampf(float(i) * step, 0.0, total_len)
		var p := curve.sample_baked(d)
		var d_prev := maxf(0.0, d - 0.35)
		var d_next := minf(total_len, d + 0.35)
		var fwd := (curve.sample_baked(d_next) - curve.sample_baked(d_prev))
		fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
		var b := _basis_from_forward(fwd)
		ring_centers.append(p)
		ring_rights.append(b.x)
		ring_ups.append(b.y)
		ring_fwds.append(b.z)

	var st_pipe := SurfaceTool.new()
	st_pipe.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_extruded_tube(st_pipe, ring_centers, ring_rights, ring_ups, main_rad, sides, Vector2.ZERO)
	if pipe_variant == 1:
		_append_extruded_tube(st_pipe, ring_centers, ring_rights, ring_ups, main_rad * 0.42, 7, Vector2(0.0, -main_rad * 1.38))
	var pipe_mesh := st_pipe.commit()

	var pipe_mi := MeshInstance3D.new()
	pipe_mi.name = "PipeBody"
	pipe_mi.mesh = pipe_mesh
	pipe_mi.material_override = pipe_mat
	pipe_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(pipe_mi)

	var st_collar := SurfaceTool.new()
	st_collar.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collar_rad := main_rad * (1.42 if pipe_variant == 0 else (1.32 if pipe_variant == 2 else 1.28))
	var collar_half := 0.14 if pipe_variant == 0 else 0.18
	var f_count := maxi(2, int(ceil(total_len / flange_interval)) + 1)
	for fi in range(f_count):
		var fd := clampf((float(fi) / float(f_count - 1)) * total_len, 0.12, maxf(total_len - 0.12, 0.12))
		var fp := curve.sample_baked(fd)
		var f_fwd := (curve.sample_baked(minf(total_len, fd + 0.25)) - curve.sample_baked(maxf(0.0, fd - 0.25)))
		f_fwd = f_fwd.normalized() if f_fwd.length_squared() > 0.0001 else Vector3.FORWARD
		var fb := _basis_from_forward(f_fwd)
		_append_collar_ring(st_collar, fp, fb.x, fb.y, fb.z, collar_rad, collar_half, sides)
		if pipe_variant == 2 and fi % 2 == 1:
			_append_collar_ring(st_collar, fp + fb.z * 0.34, fb.x, fb.y, fb.z, collar_rad * 0.94, 0.08, sides)

	for end_i in [0, seg_count]:
		var ep := ring_centers[end_i]
		var er := ring_rights[end_i]
		var eu := ring_ups[end_i]
		var ef := ring_fwds[end_i]
		_append_collar_ring(st_collar, ep, er, eu, ef, collar_rad * 1.15, 0.22, sides)

	var collar_mesh := st_collar.commit()
	var collar_mi := MeshInstance3D.new()
	collar_mi.name = "PipeFlanges"
	collar_mi.mesh = collar_mesh
	collar_mi.material_override = collar_mat
	collar_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	collar_mi.visibility_range_end = 240.0
	collar_mi.visibility_range_end_margin = 24.0
	_visual_root.add_child(collar_mi)

	if not Engine.is_editor_hint():
		_trigger_area = Area3D.new()
		_trigger_area.name = "RailGrabArea"
		_trigger_area.collision_layer = 0
		_trigger_area.collision_mask = 2
		_trigger_area.body_entered.connect(_on_body_entered)
		add_child(_trigger_area)

		for i in range(seg_count):
			var p0 := ring_centers[i]
			var p1 := ring_centers[i + 1]
			var diff := p1 - p0
			var l := diff.length()
			if l < 0.05:
				continue
			var mid := (p0 + p1) * 0.5
			var seg_basis := _basis_from_forward(diff.normalized())
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(grab_radius * 2.0, grab_radius * 2.1, l + 0.35)
			col.shape = shape
			col.position = mid
			col.basis = seg_basis
			_trigger_area.add_child(col)


func _append_extruded_tube(
	st: SurfaceTool,
	centers: Array[Vector3],
	rights: Array[Vector3],
	ups: Array[Vector3],
	rad: float,
	sides: int,
	offset_ru: Vector2
) -> void:
	var n_rings := centers.size()
	for i in range(n_rings - 1):
		var c0 := centers[i] + rights[i] * offset_ru.x + ups[i] * offset_ru.y
		var c1 := centers[i + 1] + rights[i + 1] * offset_ru.x + ups[i + 1] * offset_ru.y
		var r0 := rights[i]
		var u0 := ups[i]
		var r1 := rights[i + 1]
		var u1 := ups[i + 1]
		for s in range(sides):
			var a0 := (float(s) / float(sides)) * TAU
			var a1 := (float(s + 1) / float(sides)) * TAU
			var ca0 := cos(a0)
			var sa0 := sin(a0)
			var ca1 := cos(a1)
			var sa1 := sin(a1)

			var n00 := (r0 * ca0 + u0 * sa0).normalized()
			var n01 := (r0 * ca1 + u0 * sa1).normalized()
			var n10 := (r1 * ca0 + u1 * sa0).normalized()
			var n11 := (r1 * ca1 + u1 * sa1).normalized()

			var v00 := c0 + n00 * rad
			var v01 := c0 + n01 * rad
			var v10 := c1 + n10 * rad
			var v11 := c1 + n11 * rad

			st.set_normal(n00); st.add_vertex(v00)
			st.set_normal(n10); st.add_vertex(v10)
			st.set_normal(n01); st.add_vertex(v01)

			st.set_normal(n01); st.add_vertex(v01)
			st.set_normal(n10); st.add_vertex(v10)
			st.set_normal(n11); st.add_vertex(v11)


func _append_collar_ring(
	st: SurfaceTool,
	center: Vector3,
	right: Vector3,
	up: Vector3,
	fwd: Vector3,
	rad: float,
	half_len: float,
	sides: int
) -> void:
	var c0 := center - fwd * half_len
	var c1 := center + fwd * half_len
	for s in range(sides):
		var a0 := (float(s) / float(sides)) * TAU
		var a1 := (float(s + 1) / float(sides)) * TAU
		var n0 := (right * cos(a0) + up * sin(a0)).normalized()
		var n1 := (right * cos(a1) + up * sin(a1)).normalized()
		var v00 := c0 + n0 * rad
		var v01 := c0 + n1 * rad
		var v10 := c1 + n0 * rad
		var v11 := c1 + n1 * rad

		st.set_normal(n0); st.add_vertex(v00)
		st.set_normal(n0); st.add_vertex(v10)
		st.set_normal(n1); st.add_vertex(v01)

		st.set_normal(n1); st.add_vertex(v01)
		st.set_normal(n0); st.add_vertex(v10)
		st.set_normal(n1); st.add_vertex(v11)

		st.set_normal(-fwd); st.add_vertex(c0)
		st.set_normal(-fwd); st.add_vertex(v00)
		st.set_normal(-fwd); st.add_vertex(v01)

		st.set_normal(fwd); st.add_vertex(c1)
		st.set_normal(fwd); st.add_vertex(v11)
		st.set_normal(fwd); st.add_vertex(v10)


func get_closest_offset_world(world_pos: Vector3) -> float:
	if curve == null:
		return 0.0
	return curve.get_closest_offset(to_local(world_pos))


func sample_world_pos(offset: float) -> Vector3:
	if curve == null:
		return global_position
	var clamped := clampf(offset, 0.0, curve.get_baked_length())
	return to_global(curve.sample_baked(clamped))


func sample_world_tangent(offset: float) -> Vector3:
	if curve == null:
		return Vector3.FORWARD
	var total := curve.get_baked_length()
	var d0 := clampf(offset - 0.25, 0.0, total)
	var d1 := clampf(offset + 0.25, 0.0, total)
	if absf(d1 - d0) < 0.01:
		return Vector3.FORWARD
	var p0 := to_global(curve.sample_baked(d0))
	var p1 := to_global(curve.sample_baked(d1))
	var t := p1 - p0
	return t.normalized() if t.length_squared() > 0.0001 else Vector3.FORWARD


func get_rail_length() -> float:
	return curve.get_baked_length() if curve != null else 0.0


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		body.try_attach_rail(self)


func _basis_from_forward(fwd: Vector3) -> Basis:
	var up := Vector3.UP
	if absf(fwd.dot(up)) > 0.96:
		up = Vector3.RIGHT
	var right := up.cross(fwd).normalized()
	var ortho_up := fwd.cross(right).normalized()
	return Basis(right, ortho_up, fwd)


func _make_pipe_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = rail_color
	m.roughness = 0.56
	m.metallic = 0.44
	m.emission_enabled = true
	m.emission = rail_color
	m.emission_energy_multiplier = 0.14
	return m


func _make_collar_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.20, 0.20, 0.21)
	m.roughness = 0.78
	m.metallic = 0.52
	return m
