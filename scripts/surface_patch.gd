@tool
class_name SurfacePatch
extends MeshInstance3D

const PATCH_SHADER: Shader = preload("res://shaders/surface_brush_patch.gdshader")
const KIND_MOSS := 0
const KIND_DESTROYED := 1
const KIND_GRASS_TURF := 2
const MAX_BLOBS := 32

@export_enum("Moss", "DestroyedConcrete", "GrassTurf") var patch_kind: int = 0:
	set(v):
		patch_kind = clampi(v, 0, 2)
		if is_inside_tree():
			rebuild()

@export_range(0.1, 1.0, 0.05) var strength: float = 0.92:
	set(v):
		strength = clampf(v, 0.1, 1.0)
		if is_inside_tree():
			_sync_shader_params()

@export_range(0.0, 1.0, 0.05) var edge_roughness: float = 0.65:
	set(v):
		edge_roughness = clampf(v, 0.0, 1.0)
		if is_inside_tree():
			rebuild()

@export var blobs: PackedVector4Array = PackedVector4Array():
	set(v):
		blobs = v
		if is_inside_tree():
			rebuild()

@export var clamp_half_extents: Vector2 = Vector2.ZERO:
	set(v):
		clamp_half_extents = v
		if is_inside_tree():
			rebuild()

static var _tex_cache: Dictionary = {}

var _mat: ShaderMaterial


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rebuild()


func add_blob_world(world_pos: Vector3, rad: float) -> bool:
	var lp := to_local(world_pos)
	lp.y = 0.0
	var arr := blobs
	for i in range(arr.size()):
		var b := arr[i]
		var dist := Vector2(b.x - lp.x, b.z - lp.z).length()
		if dist < minf(b.w, rad) * 0.48:
			if rad > b.w:
				arr[i] = Vector4(lerpf(b.x, lp.x, 0.35), 0.0, lerpf(b.z, lp.z, 0.35), minf(b.w + rad * 0.24, 12.0))
				blobs = arr
				return true
			else:
				var grown := minf(b.w + rad * 0.16, maxf(rad * 2.4, 9.5))
				arr[i] = Vector4(b.x, 0.0, b.z, grown)
				blobs = arr
				return true
	if arr.size() >= MAX_BLOBS:
		return false
	arr.append(Vector4(lp.x, 0.0, lp.z, rad))
	blobs = arr
	return true


func erase_world(world_pos: Vector3, erase_rad: float) -> bool:
	var lp := to_local(world_pos)
	var kept := PackedVector4Array()
	var changed := false
	for i in range(blobs.size()):
		var b := blobs[i]
		var d := Vector2(b.x - lp.x, b.z - lp.z).length()
		if d <= erase_rad + b.w * 0.45:
			changed = true
		else:
			kept.append(b)
	if changed:
		blobs = kept
	return changed


func can_accept_world(world_pos: Vector3, hit_normal: Vector3, rad: float) -> bool:
	if blobs.size() >= MAX_BLOBS:
		return false
	var my_up := global_basis.y.normalized()
	if my_up.dot(hit_normal.normalized()) < 0.85:
		return false
	var diff := world_pos - global_position
	if absf(diff.dot(my_up)) > 0.45:
		return false
	if blobs.is_empty():
		return true
	var lp := to_local(world_pos)
	if clamp_half_extents.x > 0.1 and clamp_half_extents.y > 0.1:
		if absf(lp.x) <= clamp_half_extents.x + 0.35 and absf(lp.z) <= clamp_half_extents.y + 0.35:
			return true
		return false
	for i in range(blobs.size()):
		var b := blobs[i]
		var d := Vector2(b.x - lp.x, b.z - lp.z).length()
		if d <= (b.w + rad) * 1.45:
			return true
	return false


func _ensure_material() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = PATCH_SHADER
	var tex_base := "concrete_moss"
	var sc := 0.24
	if patch_kind == KIND_DESTROYED:
		tex_base = "concrete_debris"
		sc = 0.22
	elif patch_kind == KIND_GRASS_TURF:
		tex_base = "concrete_moss"
		sc = 0.26
	var p_root := "res://assets/textures/megastructure/" + tex_base
	_mat.set_shader_parameter(&"tex_albedo", _load_cached_tex(p_root + "_diff.jpg"))
	_mat.set_shader_parameter(&"tex_normal", _load_cached_tex(p_root + "_nor.jpg"))
	_mat.set_shader_parameter(&"tex_roughness", _load_cached_tex(p_root + "_rough.jpg"))
	_mat.set_shader_parameter(&"tex_scale", sc)
	material_override = _mat


static func _load_cached_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var t := ResourceLoader.load(path) as Texture2D
		if t != null:
			_tex_cache[path] = t
		return t
	return null


func _sync_shader_params() -> void:
	_ensure_material()
	_mat.set_shader_parameter(&"patch_kind", patch_kind)
	_mat.set_shader_parameter(&"strength", strength)
	_mat.set_shader_parameter(&"edge_roughness", edge_roughness)
	var cnt := mini(blobs.size(), MAX_BLOBS)
	_mat.set_shader_parameter(&"blob_count", cnt)
	var padded: Array[Vector4] = []
	for i in range(MAX_BLOBS):
		padded.append(blobs[i] if i < cnt else Vector4.ZERO)
	_mat.set_shader_parameter(&"blobs", padded)


func rebuild() -> void:
	if blobs.is_empty():
		mesh = null
		return
	var min_x := 1e9
	var max_x := -1e9
	var min_z := 1e9
	var max_z := -1e9
	for i in range(blobs.size()):
		var b := blobs[i]
		var pad := b.w * (1.35 + edge_roughness * 0.55) + 0.65
		min_x = minf(min_x, b.x - pad)
		max_x = maxf(max_x, b.x + pad)
		min_z = minf(min_z, b.z - pad)
		max_z = maxf(max_z, b.z + pad)

	if clamp_half_extents.x > 0.1 and clamp_half_extents.y > 0.1:
		min_x = clampf(min_x, -clamp_half_extents.x, clamp_half_extents.x)
		max_x = clampf(max_x, -clamp_half_extents.x, clamp_half_extents.x)
		min_z = clampf(min_z, -clamp_half_extents.y, clamp_half_extents.y)
		max_z = clampf(max_z, -clamp_half_extents.y, clamp_half_extents.y)

	if max_x - min_x < 0.05 or max_z - min_z < 0.05:
		mesh = null
		return

	var y_lift := 0.022 if patch_kind == KIND_GRASS_TURF else (0.030 if patch_kind == KIND_DESTROYED else 0.038)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(Vector3(min_x, y_lift, min_z))
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(Vector3(max_x, y_lift, min_z))
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(max_x, y_lift, max_z))
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(Vector3(min_x, y_lift, min_z))
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(max_x, y_lift, max_z))
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(Vector3(min_x, y_lift, max_z))
	st.generate_tangents()
	mesh = st.commit()
	_sync_shader_params()
	visibility_range_end = 155.0
	visibility_range_end_margin = 18.0
