@tool
class_name GrindRail
extends Path3D


@export var rail_radius: float = 0.14:
	set(value):
		rail_radius = value
		if is_inside_tree():
			rebuild_rail()
@export var grab_radius: float = 1.65:
	set(value):
		grab_radius = value
		if is_inside_tree():
			rebuild_rail()
@export var rail_color: Color = Color(0.18, 0.92, 1.0):
	set(value):
		rail_color = value
		if is_inside_tree():
			rebuild_rail()
@export var support_spacing: float = 10.0
@export var generate_supports: bool = false

const GRID_SHADER: Shader = preload("res://shaders/brutalist_grid.gdshader")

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
	c.bake_interval = 0.4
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

	var rail_mat := _make_rail_material()
	var total_len := curve.get_baked_length()
	var seg_len := 1.4
	var seg_count := maxi(2, int(ceil(total_len / seg_len)))
	var step := total_len / float(seg_count)

	if not Engine.is_editor_hint():
		_trigger_area = Area3D.new()
		_trigger_area.name = "RailGrabArea"
		_trigger_area.collision_layer = 0
		_trigger_area.collision_mask = 2
		_trigger_area.body_entered.connect(_on_body_entered)
		add_child(_trigger_area)

	for i in range(seg_count):
		var d0 := float(i) * step
		var d1 := minf(total_len, float(i + 1) * step)
		var p0 := curve.sample_baked(d0)
		var p1 := curve.sample_baked(d1)
		var diff := p1 - p0
		var l := diff.length()
		if l < 0.05:
			continue

		var mid := (p0 + p1) * 0.5
		var seg_basis := _basis_from_forward(diff.normalized())

		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rail_radius * 2.1, rail_radius * 1.4, l + 0.08)
		mesh_inst.mesh = box
		mesh_inst.material_override = rail_mat
		mesh_inst.position = mid
		mesh_inst.basis = seg_basis
		_visual_root.add_child(mesh_inst)

		if _trigger_area != null:
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(grab_radius * 2.0, grab_radius * 2.1, l + 0.35)
			col.shape = shape
			col.position = mid
			col.basis = seg_basis
			_trigger_area.add_child(col)

	for end_d in [0.0, total_len]:
		var ep := curve.sample_baked(end_d)
		var cap := MeshInstance3D.new()
		var cap_mesh := BoxMesh.new()
		cap_mesh.size = Vector3(rail_radius * 3.4, rail_radius * 2.8, rail_radius * 3.4)
		cap.mesh = cap_mesh
		cap.material_override = rail_mat
		cap.position = ep
		_visual_root.add_child(cap)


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


func _make_rail_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GRID_SHADER
	m.set_shader_parameter(&"base_color", Color(0.14, 0.17, 0.21))
	m.set_shader_parameter(&"grid_color", Color(0.08, 0.10, 0.13))
	m.set_shader_parameter(&"major_grid_color", Color(0.05, 0.06, 0.08))
	m.set_shader_parameter(&"accent_color", rail_color)
	m.set_shader_parameter(&"surface_mode", 4)
	m.set_shader_parameter(&"roughness_base", 0.25)
	m.set_shader_parameter(&"metallic_base", 0.65)
	m.set_shader_parameter(&"emission_boost", 1.35)
	return m
