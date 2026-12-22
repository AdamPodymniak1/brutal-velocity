@tool
class_name QuickTestMarker
extends Node3D

var _vis_root: Node3D


func _ready() -> void:
	if not Engine.is_editor_hint():
		visible = false
		return
	visible = true
	_build_editor_visuals()


func _build_editor_visuals() -> void:
	if _vis_root != null and is_instance_valid(_vis_root):
		return
	var old := get_node_or_null("_MarkerVisuals")
	if old != null:
		old.queue_free()

	_vis_root = Node3D.new()
	_vis_root.name = "_MarkerVisuals"
	add_child(_vis_root)

	var body_mat := StandardMaterial3D.new()
	body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	body_mat.albedo_color = Color(0.18, 0.92, 0.86, 0.42)

	var accent_mat := StandardMaterial3D.new()
	accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	accent_mat.albedo_color = Color(1.0, 0.82, 0.24, 1.0)

	var cyl := MeshInstance3D.new()
	cyl.name = "BodyCylinder"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.44
	cm.bottom_radius = 0.44
	cm.height = 1.85
	cm.radial_segments = 18
	cyl.mesh = cm
	cyl.material_override = body_mat
	cyl.position = Vector3(0.0, 0.925, 0.0)
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis_root.add_child(cyl)

	var ring := MeshInstance3D.new()
	ring.name = "BaseRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.56
	tm.rings = 24
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = accent_mat
	ring.position = Vector3(0.0, 0.04, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis_root.add_child(ring)

	var arrow_shaft := MeshInstance3D.new()
	arrow_shaft.name = "ForwardArrow"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.14, 0.72)
	arrow_shaft.mesh = bm
	arrow_shaft.material_override = accent_mat
	arrow_shaft.position = Vector3(0.0, 1.42, -0.58)
	arrow_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis_root.add_child(arrow_shaft)

	var arrow_tip := MeshInstance3D.new()
	arrow_tip.name = "ForwardTip"
	var tip_m := CylinderMesh.new()
	tip_m.top_radius = 0.01
	tip_m.bottom_radius = 0.22
	tip_m.height = 0.36
	tip_m.radial_segments = 8
	arrow_tip.mesh = tip_m
	arrow_tip.material_override = accent_mat
	arrow_tip.position = Vector3(0.0, 1.42, -1.04)
	arrow_tip.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	arrow_tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis_root.add_child(arrow_tip)
