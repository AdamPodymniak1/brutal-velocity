@tool
class_name BrushGrassPatch
extends MultiMeshInstance3D

const WILD_GRASS_SHADER: Shader = preload("res://shaders/wild_grass.gdshader")
const MAX_SEEDS := 420

static var _shared_mesh: ArrayMesh
static var _shared_mat: ShaderMaterial

@export_range(0.5, 24.0, 0.1) var patch_radius: float = 2.0:
	set(v):
		patch_radius = maxf(v, 0.5)
		if is_inside_tree():
			rebuild()

@export_range(0.2, 3.0, 0.1) var tuft_density: float = 1.0:
	set(v):
		tuft_density = clampf(v, 0.2, 3.0)
		if is_inside_tree():
			rebuild()

@export var seed_val: int = 1:
	set(v):
		seed_val = v
		if is_inside_tree():
			rebuild()

@export var seed_points: PackedVector3Array = PackedVector3Array():
	set(v):
		seed_points = v
		if is_inside_tree():
			rebuild()

@export var clamp_half_extents: Vector2 = Vector2.ZERO


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rebuild()


static func _organic_moss_value(wx: float, wz: float) -> float:
	var a := sin(wx * 0.14 + cos(wz * 0.17) * 1.4) * cos(wz * 0.13 - sin(wx * 0.11) * 1.3)
	var b := sin((wx * 0.29 + wz * 0.23) + cos((wx - wz) * 0.19) * 1.2)
	return clampf(0.5 + a * 0.34 + b * 0.20, 0.0, 1.0)


static func _get_shared_mesh() -> ArrayMesh:
	if _shared_mesh != null:
		return _shared_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := 0.56
	var h := 0.64
	var angles: Array[float] = [0.0, PI * 0.5, PI * 0.25]
	for ang: float in angles:
		var dx := cos(ang) * half_w
		var dz := sin(ang) * half_w
		var p0 := Vector3(-dx, 0.0, -dz)
		var p1 := Vector3(dx, 0.0, dz)
		var p2 := Vector3(-dx, h, -dz)
		var p3 := Vector3(dx, h, dz)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p1)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p2)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p3)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p2)
	_shared_mesh = st.commit()
	return _shared_mesh


static func _get_shared_mat() -> ShaderMaterial:
	if _shared_mat != null:
		return _shared_mat
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 40921
	for bi in range(44):
		var base_x := rng.randf_range(0.08, 0.92)
		var blade_h := rng.randf_range(0.32, 0.94)
		var bend := rng.randf_range(-0.24, 0.24)
		var base_w := rng.randf_range(0.011, 0.028)
		var is_dry := rng.randf() < 0.28
		var col_root := Color(0.08, 0.10, 0.07) if not is_dry else Color(0.11, 0.11, 0.08)
		var col_mid := Color(0.17, 0.22, 0.14) if not is_dry else Color(0.24, 0.22, 0.15)
		var col_tip := Color(0.26, 0.27, 0.18) if not is_dry else Color(0.32, 0.29, 0.20)
		var steps := int(blade_h * float(h))
		for si in range(steps):
			var t := float(si) / float(maxi(steps, 1))
			var py := h - 1 - si
			if py < 0 or py >= h:
				continue
			var cx := (base_x + bend * t * t) * float(w)
			var half_bw := maxf(0.65, base_w * float(w) * (1.0 - t * 0.88))
			var shade := col_root.lerp(col_mid, clampf(t * 1.5, 0.0, 1.0)).lerp(col_tip, clampf((t - 0.55) / 0.45, 0.0, 1.0))
			var x0 := clampi(int(floor(cx - half_bw)), 0, w - 1)
			var x1 := clampi(int(ceil(cx + half_bw)), 0, w - 1)
			for px in range(x0, x1 + 1):
				var edge_d := absf(float(px) - cx) / maxf(half_bw, 0.5)
				if edge_d <= 1.0:
					var rib := 0.86 + 0.18 * (1.0 - edge_d)
					var grain := 0.92 + 0.16 * sin(float(px * 13 + py * 7 + bi * 19))
					img.set_pixel(px, py, Color(shade.r * rib * grain, shade.g * rib * grain, shade.b * rib * grain, 1.0))
	for sy in range(h - 22, h):
		var root_t := float(sy - (h - 22)) / 22.0
		for sx in range(18, w - 18):
			var cur := img.get_pixel(sx, sy)
			if cur.a < 0.5 and rng.randf() < root_t * 0.55:
				img.set_pixel(sx, sy, Color(0.08, 0.10, 0.07, 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := ShaderMaterial.new()
	m.shader = WILD_GRASS_SHADER
	m.set_shader_parameter(&"grass_tex", tex)
	_shared_mat = m
	return _shared_mat


func can_accept_world(world_pos: Vector3, rad: float) -> bool:
	if seed_points.size() >= MAX_SEEDS:
		return false
	var my_up := global_basis.y.normalized()
	var diff := world_pos - global_position
	if absf(diff.dot(my_up)) > 0.55:
		return false
	var lp := to_local(world_pos)
	if clamp_half_extents.x > 0.1 and clamp_half_extents.y > 0.1:
		if absf(lp.x) <= clamp_half_extents.x + 0.35 and absf(lp.z) <= clamp_half_extents.y + 0.35:
			return true
		return false
	if seed_points.is_empty():
		return global_position.distance_to(world_pos) <= patch_radius + rad + 6.0
	for i in range(seed_points.size()):
		var p := seed_points[i]
		if Vector2(p.x - lp.x, p.z - lp.z).length() <= rad + 8.0:
			return true
	return false


func add_brush_circle_world(world_pos: Vector3, rad: float, density: float) -> bool:
	var lp := to_local(world_pos)
	lp.y = 0.0
	var arr := seed_points
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var target_cnt := clampi(int(round(PI * rad * rad * 0.42 * density)), 4, 28)
	var min_sep := 0.58
	var added := false
	for _i in range(target_cnt):
		if arr.size() >= MAX_SEEDS:
			break
		var ang := rng.randf_range(0.0, TAU)
		var rr := sqrt(rng.randf()) * rad * 0.88
		var px := lp.x + cos(ang) * rr
		var pz := lp.z + sin(ang) * rr
		if clamp_half_extents.x > 0.1 and clamp_half_extents.y > 0.1:
			if absf(px) > clamp_half_extents.x or absf(pz) > clamp_half_extents.y:
				continue
		var too_close := false
		for j in range(arr.size()):
			var ep := arr[j]
			if Vector2(ep.x - px, ep.z - pz).length() < min_sep:
				too_close = true
				break
		if not too_close:
			arr.append(Vector3(px, 0.0, pz))
			added = true
	if added:
		seed_points = arr
	return added


func scatter_rect_courses_style(sx: float, sz: float, density: float, edge_only: bool, p_seed: int) -> void:
	if sx < 1.5 or sz < 1.5 or density <= 0.01:
		return
	var area := sx * sz
	var count := clampi(int(area * 0.30 * density), 10, 200)
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(p_seed * 1664525 + 17)
	var half_x := sx * 0.48
	var half_z := sz * 0.48
	var arr := seed_points
	for _i in range(count):
		if arr.size() >= MAX_SEEDS:
			break
		var lx := rng.randf_range(-half_x, half_x)
		var lz := rng.randf_range(-half_z, half_z)
		if edge_only:
			var ex := absf(lx) / maxf(half_x, 0.1)
			var ez := absf(lz) / maxf(half_z, 0.1)
			if maxf(ex, ez) < 0.56:
				if rng.randf() < 0.68:
					if rng.randf() < 0.5:
						lx = (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(half_x * 0.60, half_x * 0.96)
					else:
						lz = (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(half_z * 0.60, half_z * 0.96)
		var wp := to_global(Vector3(lx, 0.0, lz)) if is_inside_tree() else (position + Vector3(lx, 0.0, lz))
		var moss_v := _organic_moss_value(wp.x, wp.z)
		if not edge_only and density < 0.9 and moss_v < 0.40:
			continue
		if edge_only and moss_v < 0.32 and rng.randf() < 0.48:
			continue
		arr.append(Vector3(lx, 0.0, lz))
	seed_points = arr


func erase_world(world_pos: Vector3, erase_rad: float) -> bool:
	var lp := to_local(world_pos)
	var kept := PackedVector3Array()
	var changed := false
	for i in range(seed_points.size()):
		var p := seed_points[i]
		if Vector2(p.x - lp.x, p.z - lp.z).length() <= erase_rad:
			changed = true
		else:
			kept.append(p)
	if changed:
		seed_points = kept
	return changed


func rebuild() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_val) * 3571 + 911
	var xforms: Array[Transform3D] = []
	var customs: Array[Color] = []

	if not seed_points.is_empty():
		var max_extent := 4.0
		for i in range(seed_points.size()):
			var sp := seed_points[i]
			max_extent = maxf(max_extent, maxf(absf(sp.x), absf(sp.z)) + 2.0)
			var mv := _organic_moss_value(sp.x + position.x, sp.z + position.z)
			var cluster_n := 3 + (1 if mv > 0.50 else 0) + (1 if tuft_density >= 1.1 else 0)
			for ci in range(cluster_n):
				var c_ang := rng.randf_range(0.0, TAU)
				var c_rad := 0.0 if ci == 0 else rng.randf_range(0.14, 0.78)
				var pos := Vector3(sp.x + cos(c_ang) * c_rad, -0.03, sp.z + sin(c_ang) * c_rad)
				var sc_w := rng.randf_range(0.85, 1.52)
				var sc_h := rng.randf_range(0.68, 1.42) * (0.85 + mv * 0.36)
				var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))).scaled(Vector3(sc_w, sc_h, sc_w))
				xforms.append(Transform3D(basis, pos))
				customs.append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
		extra_cull_margin = max_extent + 6.0
	else:
		var area := PI * patch_radius * patch_radius
		var cnt := clampi(int(round(area * 1.15 * tuft_density)), 8, 96)
		for _i in range(cnt):
			var ang := rng.randf_range(0.0, TAU)
			var rr := sqrt(rng.randf()) * patch_radius * 0.84
			var pos := Vector3(cos(ang) * rr, -0.03, sin(ang) * rr)
			var sc_w := rng.randf_range(0.82, 1.48)
			var sc_h := rng.randf_range(0.68, 1.38) * (1.0 - 0.25 * (rr / maxf(patch_radius, 0.1)))
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))).scaled(Vector3(sc_w, sc_h, sc_w))
			xforms.append(Transform3D(basis, pos))
			customs.append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
		extra_cull_margin = patch_radius + 4.0

	if xforms.is_empty():
		multimesh = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _get_shared_mesh()
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, customs[i])
	multimesh = mm
	material_override = _get_shared_mat()
