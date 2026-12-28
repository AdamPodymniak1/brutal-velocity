@tool
class_name GrappleAnchor
extends StaticBody3D


const IDLE_GLOW := 1.35
const LAMP_TINT := Color(1.0, 0.86, 0.52)

@export var assist_cone_deg: float = 16.5
@export var assist_max_range: float = 42.0
@export var anchor_scale: float = 1.0:
	set(value):
		anchor_scale = value
		if is_inside_tree():
			_build_anchor_geometry()
@export var idle_color: Color = Color(1.0, 0.80, 0.36):
	set(value):
		idle_color = value
		if is_inside_tree():
			_build_anchor_geometry()
@export var locked_color: Color = Color(1.0, 0.97, 0.84)

var _visual_root: Node3D
var _core_mesh: MeshInstance3D
var _ring_a: MeshInstance3D
var _ring_b: MeshInstance3D
var _core_mat: StandardMaterial3D
var _frame_mat: StandardMaterial3D

var _is_targeted: bool = false
var _target_blend: float = 0.0
var _spin_t: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	if not Engine.is_editor_hint():
		add_to_group(&"grapple_anchors")
	_build_anchor_geometry()


func _build_anchor_geometry() -> void:
	var old_vis := get_node_or_null("AnchorVisuals")
	if old_vis != null:
		remove_child(old_vis)
		old_vis.queue_free()
	var old_col := get_node_or_null("AnchorCollider")
	if old_col != null:
		remove_child(old_col)
		old_col.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "AnchorVisuals"
	add_child(_visual_root)

	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = Color(0.93, 0.90, 0.80)
	_frame_mat.emission_enabled = true
	_frame_mat.emission = Color(0.93, 0.88, 0.74)
	_frame_mat.emission_energy_multiplier = 0.28
	_frame_mat.metallic = 0.05
	_frame_mat.roughness = 0.82

	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = idle_color
	_core_mat.emission_enabled = true
	_core_mat.emission = idle_color
	_core_mat.emission_energy_multiplier = IDLE_GLOW
	_core_mat.roughness = 0.68

	_core_mesh = MeshInstance3D.new()
	var core_box := BoxMesh.new()
	core_box.size = Vector3(0.95, 0.95, 0.95) * anchor_scale
	_core_mesh.mesh = core_box
	_core_mesh.material_override = _core_mat
	_core_mesh.rotation_degrees = Vector3(45.0, 45.0, 0.0)
	_visual_root.add_child(_core_mesh)

	_ring_a = _make_frame_ring(1.95 * anchor_scale, 0.24 * anchor_scale)
	_visual_root.add_child(_ring_a)

	_ring_b = _make_frame_ring(1.95 * anchor_scale, 0.24 * anchor_scale)
	_ring_b.rotation_degrees = Vector3(0.0, 90.0, 45.0)
	_visual_root.add_child(_ring_b)
	_add_lamp()


func _add_lamp() -> void:
	_visual_root.add_child(WorkLamp.make_halo(LAMP_TINT, 3.4 * anchor_scale))
	var lamp := OmniLight3D.new()
	lamp.light_color = LAMP_TINT
	lamp.light_energy = 2.6
	lamp.omni_range = 11.0 * anchor_scale
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 90.0
	lamp.distance_fade_length = 30.0
	_visual_root.add_child(lamp)


func _make_frame_ring(span: float, thick: float) -> MeshInstance3D:
	var root := MeshInstance3D.new()
	var half := span * 0.5
	var offsets := [
		[Vector3(0.0, half, 0.0), Vector3(span + thick, thick, thick)],
		[Vector3(0.0, -half, 0.0), Vector3(span + thick, thick, thick)],
		[Vector3(half, 0.0, 0.0), Vector3(thick, span, thick)],
		[Vector3(-half, 0.0, 0.0), Vector3(thick, span, thick)],
	]
	for item in offsets:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = item[1]
		bar.mesh = bm
		bar.material_override = _frame_mat
		bar.position = item[0]
		root.add_child(bar)
	return root


func get_anchor_point() -> Vector3:
	return global_position


func set_targeted(targeted: bool) -> void:
	_is_targeted = targeted


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _visual_root == null:
		return

	_target_blend = lerpf(_target_blend, 1.0 if _is_targeted else 0.0, clampf(16.0 * delta, 0.0, 1.0))
	_spin_t += delta * lerpf(0.0, 1.2, _target_blend)

	if _core_mesh != null:
		_core_mesh.rotation = Vector3(deg_to_rad(45.0), _spin_t, deg_to_rad(45.0) * 0.5)
	if _ring_a != null:
		_ring_a.rotation.y = -_spin_t * 0.45
	if _ring_b != null:
		_ring_b.rotation.x = _spin_t * 0.35

	var target_s := lerpf(1.0, 1.26, _target_blend)
	_visual_root.scale = Vector3.ONE * target_s

	if _core_mat != null:
		var col := idle_color.lerp(locked_color, _target_blend)
		_core_mat.albedo_color = col
		_core_mat.emission = col
		_core_mat.emission_energy_multiplier = lerpf(IDLE_GLOW, 2.2, _target_blend)
