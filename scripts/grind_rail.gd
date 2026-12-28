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
@export var rail_color: Color = Color(0.66, 0.51, 0.20):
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
@export var auto_support_lines: bool = true:
	set(value):
		auto_support_lines = value
		if is_inside_tree():
			rebuild_rail()
@export var lock_endpoints: bool = false
@export var pinned_start_world: Vector3 = Vector3.ZERO
@export var pinned_end_world: Vector3 = Vector3.ZERO
@export var glow_energy: float = 0.05
@export var remembered_speed: float = 0.0

var _visual_root: Node3D
var _trigger_area: Area3D
var _rail_lines_mmi: MultiMeshInstance3D
var _enforcing_pins: bool = false


func _ready() -> void:
	set_notify_transform(true)
	if not Engine.is_editor_hint():
		add_to_group(&"grind_rails")
	if not curve_changed.is_connected(_on_curve_changed_internal):
		curve_changed.connect(_on_curve_changed_internal)
	rebuild_rail()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree() and auto_support_lines:
		_refresh_rail_support_lines()


func pin_current_endpoints() -> void:
	if curve == null or curve.point_count < 2:
		return
	pinned_start_world = to_global(curve.get_point_position(0))
	pinned_end_world = to_global(curve.get_point_position(curve.point_count - 1))
	lock_endpoints = true


func _on_curve_changed_internal() -> void:
	if _enforcing_pins:
		return
	if lock_endpoints and curve != null and curve.point_count >= 2 and is_inside_tree():
		var want_s := to_local(pinned_start_world)
		var want_e := to_local(pinned_end_world)
		var cur_s := curve.get_point_position(0)
		var cur_e := curve.get_point_position(curve.point_count - 1)
		if cur_s.distance_squared_to(want_s) > 0.0004 or cur_e.distance_squared_to(want_e) > 0.0004:
			_enforcing_pins = true
			var fitted := refit_curve_to_endpoints(curve, want_s, want_e, 0.35)
			curve = fitted
			_enforcing_pins = false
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
	_rail_lines_mmi = null
	if auto_support_lines:
		_refresh_rail_support_lines()
	if Engine.is_editor_hint() and is_inside_tree():
		update_gizmos()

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
	m.emission_energy_multiplier = glow_energy
	return m


func _make_collar_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.20, 0.20, 0.21)
	m.roughness = 0.78
	m.metallic = 0.52
	return m


static func clone_curve(src: Curve3D) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = src.bake_interval if src != null else 0.45
	if src == null:
		return c
	for i in range(src.point_count):
		c.add_point(src.get_point_position(i), src.get_point_in(i), src.get_point_out(i))
		c.set_point_tilt(i, src.get_point_tilt(i))
	return c


static func smooth_curve_handles(c: Curve3D, tension: float = 0.35) -> Curve3D:
	var out := clone_curve(c)
	var n := out.point_count
	if n < 2:
		return out
	for i in range(n):
		if n == 2:
			out.set_point_in(i, Vector3.ZERO)
			out.set_point_out(i, Vector3.ZERO)
			continue
		var p_prev := out.get_point_position(maxi(0, i - 1))
		var p_next := out.get_point_position(mini(n - 1, i + 1))
		var tan_v := (p_next - p_prev) * tension
		out.set_point_in(i, -tan_v * 0.5 if i > 0 else Vector3.ZERO)
		out.set_point_out(i, tan_v * 0.5 if i < n - 1 else Vector3.ZERO)
	return out


static func make_extended_curve(src: Curve3D, dist: float, at_start: bool = false, tension: float = 0.35) -> Curve3D:
	var out := clone_curve(src)
	var n := out.point_count
	if n < 2:
		out.clear_points()
		out.add_point(Vector3.ZERO)
		out.add_point(Vector3(0.0, 0.0, -maxf(dist, 8.0)))
		return out
	if at_start:
		var p0 := out.get_point_position(0)
		var p1 := out.get_point_position(1)
		var dir := (p0 - p1)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.BACK
		var pts: Array[Vector3] = [p0 + dir * dist]
		for i in range(n):
			pts.append(out.get_point_position(i))
		out.clear_points()
		for p in pts:
			out.add_point(p)
	else:
		var pn := out.get_point_position(n - 1)
		var pm := out.get_point_position(n - 2)
		var dir := (pn - pm)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
		out.add_point(pn + dir * dist)
	return smooth_curve_handles(out, tension)


static func make_trimmed_curve(src: Curve3D, from_start: bool = false, tension: float = 0.35) -> Curve3D:
	var out := clone_curve(src)
	if out.point_count <= 2:
		return out
	out.remove_point(0 if from_start else out.point_count - 1)
	return smooth_curve_handles(out, tension)


static func make_scaled_length_curve(src: Curve3D, factor: float) -> Curve3D:
	var out := clone_curve(src)
	if out.point_count < 2:
		return out
	var origin := out.get_point_position(0)
	for i in range(out.point_count):
		var p := origin + (out.get_point_position(i) - origin) * factor
		out.set_point_position(i, p)
		out.set_point_in(i, out.get_point_in(i) * factor)
		out.set_point_out(i, out.get_point_out(i) * factor)
	return out


static func make_subdivided_curve(src: Curve3D, tension: float = 0.35) -> Curve3D:
	var n := src.point_count if src != null else 0
	if n < 2:
		return clone_curve(src)
	var total := src.get_baked_length()
	var target_pts := mini(n * 2 - 1, 25)
	var out := Curve3D.new()
	out.bake_interval = src.bake_interval
	for i in range(target_pts):
		var d := (float(i) / float(target_pts - 1)) * total
		out.add_point(src.sample_baked(d))
	return smooth_curve_handles(out, tension)


static func make_bent_curve(src: Curve3D, lateral_offset: float, vertical_offset: float, tension: float = 0.38) -> Curve3D:
	var base := clone_curve(src)
	if base.point_count < 2:
		return base
	if base.point_count == 2:
		base = make_subdivided_curve(base, tension)
	var p0 := base.get_point_position(0)
	var p1 := base.get_point_position(base.point_count - 1)
	var chord := p1 - p0
	var horiz := Vector3(chord.x, 0.0, chord.z)
	var fwd := horiz.normalized() if horiz.length_squared() > 0.001 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var n := base.point_count
	for i in range(1, n - 1):
		var t := float(i) / float(n - 1)
		var weight := sin(t * PI)
		var p := base.get_point_position(i) + right * (lateral_offset * weight) + Vector3.UP * (vertical_offset * weight)
		base.set_point_position(i, p)
	return smooth_curve_handles(base, tension)


static func make_s_curve(src: Curve3D, amplitude: float, tension: float = 0.38) -> Curve3D:
	var base := clone_curve(src)
	if base.point_count < 2:
		return base
	while base.point_count < 5:
		base = make_subdivided_curve(base, tension)
	var p0 := base.get_point_position(0)
	var p1 := base.get_point_position(base.point_count - 1)
	var chord := p1 - p0
	var horiz := Vector3(chord.x, 0.0, chord.z)
	var fwd := horiz.normalized() if horiz.length_squared() > 0.001 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var n := base.point_count
	for i in range(1, n - 1):
		var t := float(i) / float(n - 1)
		var weight := sin(t * TAU)
		var p := base.get_point_position(i) + right * (amplitude * weight)
		base.set_point_position(i, p)
	return smooth_curve_handles(base, tension)


static func make_sloped_curve(src: Curve3D, delta_end_y: float, tension: float = 0.35) -> Curve3D:
	var out := clone_curve(src)
	var n := out.point_count
	if n < 2:
		return out
	for i in range(1, n):
		var t := float(i) / float(n - 1)
		var p := out.get_point_position(i)
		p.y += delta_end_y * t
		out.set_point_position(i, p)
	return smooth_curve_handles(out, tension)


static func make_straight_curve(src: Curve3D) -> Curve3D:
	var out := clone_curve(src)
	var n := out.point_count
	if n < 2:
		return out
	var p0 := out.get_point_position(0)
	var p1 := out.get_point_position(n - 1)
	for i in range(n):
		var t := float(i) / float(n - 1)
		out.set_point_position(i, p0.lerp(p1, t))
		out.set_point_in(i, Vector3.ZERO)
		out.set_point_out(i, Vector3.ZERO)
	return out


static func make_reversed_curve(src: Curve3D) -> Curve3D:
	var out := Curve3D.new()
	out.bake_interval = src.bake_interval if src != null else 0.45
	if src == null:
		return out
	var n := src.point_count
	for i in range(n - 1, -1, -1):
		out.add_point(src.get_point_position(i), src.get_point_out(i), src.get_point_in(i))
		out.set_point_tilt(out.point_count - 1, -src.get_point_tilt(i))
	return out


static func refit_curve_to_endpoints(src: Curve3D, target_start: Vector3, target_end: Vector3, tension: float = 0.35) -> Curve3D:
	var out := Curve3D.new()
	out.bake_interval = src.bake_interval if src != null else 0.45
	if src == null or src.point_count < 2:
		out.add_point(target_start)
		out.add_point(target_end)
		return out
	var n := src.point_count
	var old_s := src.get_point_position(0)
	var old_e := src.get_point_position(n - 1)
	var old_chord := old_e - old_s
	var new_chord := target_end - target_start
	var old_len := maxf(old_chord.length(), 0.01)
	var new_len := maxf(new_chord.length(), 0.01)

	var old_fwd := old_chord / old_len
	var new_fwd := new_chord / new_len
	var old_up_ref := Vector3.UP if absf(old_fwd.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
	var old_right := old_fwd.cross(old_up_ref).normalized()
	var old_up := old_right.cross(old_fwd).normalized()

	var new_up_ref := Vector3.UP if absf(new_fwd.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
	var new_right := new_fwd.cross(new_up_ref).normalized()
	var new_up := new_right.cross(new_fwd).normalized()

	var len_ratio := clampf(new_len / old_len, 0.35, 3.0)
	for i in range(n):
		if i == 0:
			out.add_point(target_start)
			continue
		if i == n - 1:
			out.add_point(target_end)
			continue
		var rel := src.get_point_position(i) - old_s
		var along_t := clampf(rel.dot(old_fwd) / old_len, 0.02, 0.98)
		var off_r := rel.dot(old_right)
		var off_u := rel.dot(old_up)
		var np := target_start + new_chord * along_t + new_right * (off_r * len_ratio) + new_up * (off_u * len_ratio)
		out.add_point(np)
	return smooth_curve_handles(out, tension)


static func make_slack_curve(src: Curve3D, delta_scale: float, tension: float = 0.38) -> Curve3D:
	var base := clone_curve(src)
	if base.point_count < 2:
		return base
	if base.point_count == 2:
		base = make_subdivided_curve(base, tension)
	var n := base.point_count
	var p0 := base.get_point_position(0)
	var p1 := base.get_point_position(n - 1)
	var has_bend := false
	for i in range(1, n - 1):
		var t := float(i) / float(n - 1)
		var chord_p := p0.lerp(p1, t)
		var off := base.get_point_position(i) - chord_p
		if off.length_squared() > 0.05:
			has_bend = true
			base.set_point_position(i, chord_p + off * delta_scale)
	if not has_bend and delta_scale > 1.0:
		return make_bent_curve(base, 0.0, 3.5, tension)
	return smooth_curve_handles(base, tension)


func _refresh_rail_support_lines() -> void:
	if _visual_root == null or not is_instance_valid(_visual_root) or not is_inside_tree():
		return
	var hangers := get_hanger_world_points()
	if hangers.is_empty():
		return
	if _rail_lines_mmi == null or not is_instance_valid(_rail_lines_mmi):
		_rail_lines_mmi = MultiMeshInstance3D.new()
		_rail_lines_mmi.name = "RailSupportLines"
		_rail_lines_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rail_lines_mmi.extra_cull_margin = 16384.0
		_rail_lines_mmi.material_override = SupportLines.get_cable_material()
		_visual_root.add_child(_rail_lines_mmi)
	var inv_self := global_transform.affine_inverse()
	var eff_thick := maxf(0.135 * 2.2, 0.24)
	var xforms: Array[Transform3D] = []
	for hp in hangers:
		var p0 := hp + Vector3(0.0, 0.34, 0.0)
		var top_y := maxf(SupportLines.CABLE_TOP_Y, p0.y + 40.0)
		var h := top_y - p0.y
		if h < 0.5:
			continue
		var world_xf := Transform3D(Basis.IDENTITY.scaled(Vector3(eff_thick, h, eff_thick)), Vector3(p0.x, p0.y + h * 0.5, p0.z))
		xforms.append(inv_self * world_xf)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = SupportLines.get_unit_box_mesh()
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	_rail_lines_mmi.multimesh = mm
