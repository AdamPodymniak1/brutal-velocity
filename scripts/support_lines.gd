@tool
class_name SupportLines
extends Node3D

const MODE_WALLRUN := 0
const MODE_FOUR_CORNERS := 1
const MODE_SINGLE_CENTER := 2
const CABLE_TOP_Y: float = 1400.0

static var _shared_cable_mat: Material
static var _shared_shackle_mat: Material
static var _unit_box_mesh: BoxMesh

@export_enum("WallRun", "FourCorners", "SingleCenter") var line_mode: int = 0:
	set(v):
		line_mode = v
		if is_inside_tree():
			rebuild()

@export var line_thickness: float = 0.14:
	set(v):
		line_thickness = maxf(v, 0.04)
		if is_inside_tree():
			rebuild()

@export var anchor_offset_y: float = 0.0:
	set(v):
		anchor_offset_y = v
		if is_inside_tree():
			rebuild()

@export var top_y: float = CABLE_TOP_Y:
	set(v):
		top_y = v
		if is_inside_tree():
			rebuild()

@export var add_shackles: bool = true:
	set(v):
		add_shackles = v
		if is_inside_tree():
			rebuild()

var _cable_mmi: MultiMeshInstance3D
var _shackle_mmi: MultiMeshInstance3D
var _rebuilding: bool = false


static func get_cable_material() -> Material:
	if _shared_cable_mat != null:
		return _shared_cable_mat
	var sh := ResourceLoader.load("res://shaders/seethrough_bayer.gdshader") as Shader
	if sh != null:
		var cmat := ShaderMaterial.new()
		cmat.shader = sh
		cmat.set_shader_parameter(&"albedo_color", Color(0.15, 0.16, 0.17, 1.0))
		cmat.set_shader_parameter(&"roughness_val", 0.90)
		cmat.set_shader_parameter(&"metallic_val", 0.12)
		cmat.set_shader_parameter(&"fade_range", 30.0)
		cmat.set_shader_parameter(&"fade_radius", 5.2)
		cmat.set_shader_parameter(&"close_radius", 7.0)
		cmat.set_shader_parameter(&"max_fade", 0.85)
		_shared_cable_mat = cmat
	else:
		var fb := StandardMaterial3D.new()
		fb.albedo_color = Color(0.15, 0.16, 0.17)
		fb.roughness = 0.90
		fb.metallic = 0.12
		_shared_cable_mat = fb
	return _shared_cable_mat


static func get_shackle_material() -> Material:
	if _shared_shackle_mat != null:
		return _shared_shackle_mat
	if ResourceLoader.exists("res://materials/dark_concrete.tres"):
		var r := ResourceLoader.load("res://materials/dark_concrete.tres")
		if r is Material:
			_shared_shackle_mat = r as Material
			return _shared_shackle_mat
	var fb := StandardMaterial3D.new()
	fb.albedo_color = Color(0.18, 0.19, 0.20)
	fb.roughness = 0.90
	_shared_shackle_mat = fb
	return _shared_shackle_mat


static func get_unit_box_mesh() -> BoxMesh:
	if _unit_box_mesh == null:
		_unit_box_mesh = BoxMesh.new()
		_unit_box_mesh.size = Vector3.ONE
	return _unit_box_mesh


func _ready() -> void:
	set_notify_transform(true)
	rebuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree() and not _rebuilding:
		rebuild()


func _find_parent_box_size() -> Vector3:
	var p := get_parent()
	if p == null:
		return Vector3(1.4, 8.0, 20.0)
	for ch in p.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
			return ((ch as MeshInstance3D).mesh as BoxMesh).size
	return Vector3(1.4, 8.0, 20.0)


func rebuild() -> void:
	if not is_inside_tree() or _rebuilding:
		return
	_rebuilding = true

	var p3 := get_parent() as Node3D
	var local_anchors: Array[Vector3] = []

	if line_mode == MODE_SINGLE_CENTER:
		local_anchors.append(Vector3(0.0, anchor_offset_y, 0.0))
	elif line_mode == MODE_FOUR_CORNERS:
		var sz := _find_parent_box_size()
		for sx: float in [-1.0, 1.0]:
			for sz_s: float in [-1.0, 1.0]:
				local_anchors.append(Vector3(sx * sz.x * 0.46, sz.y * 0.5 + anchor_offset_y, sz_s * sz.z * 0.46))
	else:
		var sz := _find_parent_box_size()
		var long_z := sz.z >= sz.x
		var span := sz.z if long_z else sz.x
		var fracs: Array[float] = [-0.38, 0.38]
		if span >= 24.0:
			fracs = [-0.42, 0.0, 0.42]
		for rf: float in fracs:
			var lp := Vector3(0.0, sz.y * 0.5 + 0.22 + anchor_offset_y, span * rf) if long_z else Vector3(span * rf, sz.y * 0.5 + 0.22 + anchor_offset_y, 0.0)
			local_anchors.append(lp)

	if _cable_mmi == null or not is_instance_valid(_cable_mmi):
		_cable_mmi = MultiMeshInstance3D.new()
		_cable_mmi.name = "_CableMesh"
		_cable_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cable_mmi.extra_cull_margin = 16384.0
		_cable_mmi.material_override = get_cable_material()
		add_child(_cable_mmi)

	var eff_thick := maxf(line_thickness * 2.2, 0.24)
	var inv_self := global_transform.affine_inverse()
	var c_xforms: Array[Transform3D] = []
	var s_xforms: Array[Transform3D] = []

	for lp in local_anchors:
		var wp := p3.to_global(lp) if p3 != null else to_global(lp)
		var top_pt := Vector3(wp.x, maxf(top_y, wp.y + 40.0), wp.z)
		var h := top_pt.y - wp.y
		if h < 0.5:
			continue
		var mid_w := Vector3(wp.x, wp.y + h * 0.5, wp.z)
		var world_xf := Transform3D(Basis.IDENTITY.scaled(Vector3(eff_thick, h, eff_thick)), mid_w)
		c_xforms.append(inv_self * world_xf)
		if add_shackles:
			var sh_xf := Transform3D(Basis.IDENTITY.scaled(Vector3(0.65, 0.55, 0.65)), wp)
			s_xforms.append(inv_self * sh_xf)

	var cmm := MultiMesh.new()
	cmm.transform_format = MultiMesh.TRANSFORM_3D
	cmm.mesh = get_unit_box_mesh()
	cmm.instance_count = c_xforms.size()
	for i in range(c_xforms.size()):
		cmm.set_instance_transform(i, c_xforms[i])
	_cable_mmi.multimesh = cmm

	if add_shackles and not s_xforms.is_empty():
		if _shackle_mmi == null or not is_instance_valid(_shackle_mmi):
			_shackle_mmi = MultiMeshInstance3D.new()
			_shackle_mmi.name = "_ShackleMesh"
			_shackle_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_shackle_mmi.material_override = get_shackle_material()
			add_child(_shackle_mmi)
		var smm := MultiMesh.new()
		smm.transform_format = MultiMesh.TRANSFORM_3D
		smm.mesh = get_unit_box_mesh()
		smm.instance_count = s_xforms.size()
		for i in range(s_xforms.size()):
			smm.set_instance_transform(i, s_xforms[i])
		_shackle_mmi.multimesh = smm
	elif _shackle_mmi != null and is_instance_valid(_shackle_mmi):
		_shackle_mmi.multimesh = null

	_rebuilding = false
