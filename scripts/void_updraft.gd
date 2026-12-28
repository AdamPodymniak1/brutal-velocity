@tool
class_name VoidUpdraft
extends Area3D


@export var field_size: Vector3 = Vector3(165.0, 10.0, 145.0):
	set(v):
		field_size = v
		if is_inside_tree():
			_rebuild_visuals()
@export var return_target: Vector3 = Vector3.ZERO
@export var return_spots: PackedVector3Array = PackedVector3Array()
@export var launch_up_speed: float = 42.0
@export var hp_cost: float = 25.0
@export var sheet_strength: float = 1.0

var _cooldown_s: float = 0.0
var _pulse_t: float = 0.0
var _plane_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_plane_mat = StandardMaterial3D.new()
	_plane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_plane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_plane_mat.albedo_color = Color(0.76, 0.78, 0.80, 0.10 * sheet_strength)
	_plane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var plane := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(field_size.x, 0.25, field_size.z)
	plane.mesh = pm
	plane.material_override = _plane_mat
	plane.position = Vector3(0.0, field_size.y * 0.45, 0.0)
	add_child(plane)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.80, 0.82, 0.84, 0.20 * sheet_strength)
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for r_rad: float in [24.0, 48.0, 72.0]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r_rad - 0.35
		tm.outer_radius = r_rad + 0.35
		tm.rings = 36
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = ring_mat
		ring.position = Vector3(0.0, field_size.y * 0.48, 0.0)
		add_child(ring)

	if not Engine.is_editor_hint():
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = field_size
		col.shape = bs
		add_child(col)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _cooldown_s > 0.0:
		_cooldown_s = maxf(0.0, _cooldown_s - delta)
	_pulse_t += delta
	if _plane_mat != null:
		_plane_mat.albedo_color.a = (0.11 + 0.05 * sin(_pulse_t * 3.2)) * sheet_strength


func _on_body_entered(body: Node3D) -> void:
	if _cooldown_s > 0.0:
		return
	if body is PlayerController:
		_cooldown_s = 0.55
		if return_spots.is_empty():
			body.apply_void_updraft(return_target, launch_up_speed, hp_cost)
			return
		var spot := return_spots[0]
		for s in return_spots:
			if Vector2(s.x - body.global_position.x, s.z - body.global_position.z).length() < Vector2(spot.x - body.global_position.x, spot.z - body.global_position.z).length():
				spot = s
		body.apply_void_updraft(spot, launch_up_speed, hp_cost, true)
