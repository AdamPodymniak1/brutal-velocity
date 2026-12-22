@tool
class_name MoodyBush
extends Node3D

const BUSH_PATHS: Array[String] = [
	"res://assets/models/foliage/shrub_02/shrub_02_1k.gltf",
	"res://assets/models/foliage/shrub_03/shrub_03_1k.gltf",
	"res://assets/models/foliage/shrub_04/shrub_04_1k.gltf",
	"res://assets/models/foliage/fern_02/fern_02_1k.gltf",
]
const BUSH_SCALES: Array[float] = [1.0, 4.4, 3.8, 2.0]

static var _mesh_cache: Dictionary = {}

@export_enum("Shrub 02", "Shrub 03", "Shrub 04", "Fern 02") var bush_kind: int = 0:
	set(v):
		bush_kind = clampi(v, 0, BUSH_PATHS.size() - 1)
		if is_inside_tree():
			rebuild()

@export_range(0.3, 2.5, 0.05) var size_mult: float = 1.0:
	set(v):
		size_mult = clampf(v, 0.3, 2.5)
		if is_inside_tree():
			rebuild()

@export var tint_color: Color = Color(0.24, 0.28, 0.21):
	set(v):
		tint_color = v
		if is_inside_tree():
			rebuild()

var _visual: MeshInstance3D


func _ready() -> void:
	rebuild()


static func _extract_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			return mi
	for c in node.get_children():
		var found := _extract_first_mesh_instance(c)
		if found != null:
			return found
	return null


static func _get_graded_mesh(kind_idx: int, tint: Color) -> Mesh:
	var k := clampi(kind_idx, 0, BUSH_PATHS.size() - 1)
	var cache_key := "%d_%.2f_%.2f_%.2f" % [k, tint.r, tint.g, tint.b]
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key] as Mesh
	var p := BUSH_PATHS[k]
	if not ResourceLoader.exists(p):
		return null
	var packed := ResourceLoader.load(p) as PackedScene
	if packed == null:
		return null
	var tmp := packed.instantiate() as Node3D
	if tmp == null:
		return null
	var src_mi := _extract_first_mesh_instance(tmp)
	if src_mi == null or src_mi.mesh == null:
		tmp.free()
		return null
	var mesh_dup := src_mi.mesh.duplicate() as Mesh
	for s_idx in range(mesh_dup.get_surface_count()):
		var sm := src_mi.get_active_material(s_idx)
		if sm is StandardMaterial3D:
			var mdup := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
			mdup.albedo_color = mdup.albedo_color * tint
			mdup.roughness = maxf(mdup.roughness, 0.88)
			mdup.metallic = 0.0
			mdup.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh_dup.surface_set_material(s_idx, mdup)
	tmp.free()
	_mesh_cache[cache_key] = mesh_dup
	return mesh_dup


func rebuild() -> void:
	if _visual != null and is_instance_valid(_visual):
		_visual.queue_free()
		_visual = null
	var m := _get_graded_mesh(bush_kind, tint_color)
	if m == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "_Visual"
	mi.mesh = m
	mi.scale = Vector3.ONE * (BUSH_SCALES[clampi(bush_kind, 0, BUSH_SCALES.size() - 1)] * size_mult)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 175.0
	mi.visibility_range_end_margin = 20.0
	add_child(mi)
	_visual = mi
