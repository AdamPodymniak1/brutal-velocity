@tool
extends RefCounted


static func make_surface_basis(hit_normal: Vector3, twist_rad: float = 0.0) -> Basis:
	var up := hit_normal.normalized()
	if up.length_squared() < 0.01:
		up = Vector3.UP
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x_axis := ref.cross(up).normalized()
	var z_axis := x_axis.cross(up).normalized()
	var b := Basis(x_axis, up, z_axis)
	if absf(twist_rad) > 0.0001:
		b = b.rotated(up, twist_rad)
	return b


static func _should_skip_raycast_node(node: Node) -> bool:
	if node is CanvasItem or node is Camera3D or node is Light3D or node is WorldEnvironment:
		return true
	if node is Area3D or node is Path3D or node is SupportLines or node is BrushGrassPatch or node is SurfacePatch or node is MoodyBush or node is QuickTestMarker or node is PropSprite25D or node is Label3D or node is Decal:
		return true
	if node.has_meta(&"brush_detail"):
		return true
	var cn := String(node.name)
	if (
		cn == "SurfaceBrushes"
		or cn == "AutoBackgroundSkyline"
		or cn == "Skyline"
		or cn == "_BrutalBrushPreviewRing"
		or cn == "WildGrass"
		or cn.begins_with("Brush_")
		or cn.begins_with("BrushRebarCrack_")
		or cn.begins_with("BrushBush_")
		or cn.begins_with("BrushGrass_")
		or cn.begins_with("DeckCurbs_")
		or cn.begins_with("QuickTest")
	):
		return true
	if node is Node3D and not (node as Node3D).is_visible_in_tree():
		return true
	return false


static func _ray_intersect_aabb(ro: Vector3, rd: Vector3, half: Vector3) -> Dictionary:
	var tmin := -1e18
	var tmax := 1e18
	var hit_axis := 1
	var hit_sign := 1.0

	for axis in range(3):
		var o := ro[axis]
		var d := rd[axis]
		var h := half[axis]
		if absf(d) < 1e-7:
			if o < -h or o > h:
				return {}
		else:
			var inv_d := 1.0 / d
			var t1 := (-h - o) * inv_d
			var t2 := (h - o) * inv_d
			var s := -1.0
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
				s = 1.0
			if t1 > tmin:
				tmin = t1
				hit_axis = axis
				hit_sign = s
			if t2 < tmax:
				tmax = t2
			if tmin > tmax:
				return {}

	if tmax < 0.05:
		return {}
	var t_hit := tmin if tmin > 0.05 else tmax
	var n := Vector3.ZERO
	n[hit_axis] = hit_sign
	return {"t": t_hit, "normal": n}


static func _ray_hits_world_aabb(ro: Vector3, rd: Vector3, aabb: AABB) -> float:
	var c := aabb.get_center()
	var h := aabb.size * 0.5
	var res := _ray_intersect_aabb(ro - c, rd, h)
	if res.is_empty():
		return -1.0
	return float(res["t"])


static func raycast_scene_surface(root: Node, cam: Camera3D, screen_pos: Vector2) -> Dictionary:
	if cam == null:
		return {}
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos).normalized()
	var best_t := 260.0
	var best_hit: Dictionary = {}

	if root != null:
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var cur := stack.pop_back() as Node
			if _should_skip_raycast_node(cur):
				continue
			if cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				var m := mi.mesh
				if m != null:
					var gt := mi.global_transform
					var det := gt.basis.determinant()
					if absf(det) > 1e-6:
						var inv := gt.affine_inverse()
						var lro := inv * origin
						var lrd := inv.basis * dir
						if m is BoxMesh:
							var bm := m as BoxMesh
							var res := _ray_intersect_aabb(lro, lrd, bm.size * 0.5)
							if not res.is_empty():
								var t := float(res["t"])
								if t > 0.01:
									var lpos := lro + lrd * t
									var wpos := gt * lpos
									var dist := origin.distance_to(wpos)
									if dist > 0.05 and dist < best_t:
										var wnorm := (gt.basis.inverse().transposed() * (res["normal"] as Vector3)).normalized()
										if wnorm.dot(dir) > 0.0:
											wnorm = -wnorm
										best_t = dist
										best_hit = {
											"position": wpos,
											"normal": wnorm,
											"mesh_instance": mi,
											"collider": mi.get_parent() if mi.get_parent() is StaticBody3D else mi,
										}
						else:
							var local_aabb := m.get_aabb()
							if local_aabb.size.length_squared() > 0.001:
								var aabb_res := _ray_intersect_aabb(lro - local_aabb.get_center(), lrd, local_aabb.size * 0.5)
								if not aabb_res.is_empty() and float(aabb_res["t"]) < best_t:
									var faces := m.get_faces()
									var f_cnt := faces.size()
									if f_cnt >= 3 and f_cnt <= 2400:
										var i := 0
										while i + 2 < f_cnt:
											var a := faces[i]
											var b := faces[i + 1]
											var c := faces[i + 2]
											var hit_v: Variant = Geometry3D.ray_intersects_triangle(lro, lrd, a, b, c)
											if hit_v is Vector3:
												var lp := hit_v as Vector3
												var wp := gt * lp
												var dist := origin.distance_to(wp)
												if dist > 0.05 and dist < best_t:
													var ln := (b - a).cross(c - a)
													if ln.length_squared() > 1e-7:
														var wn := (gt.basis.inverse().transposed() * ln.normalized()).normalized()
														if wn.dot(dir) > 0.0:
															wn = -wn
														best_t = dist
														best_hit = {
															"position": wp,
															"normal": wn,
															"mesh_instance": mi,
															"collider": mi.get_parent() if mi.get_parent() is StaticBody3D else mi,
														}
											i += 3
			for ch in cur.get_children():
				stack.append(ch)

	var w3d := cam.get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * best_t, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var ph := w3d.direct_space_state.intersect_ray(q)
		if not ph.is_empty():
			var p_pos := ph["position"] as Vector3
			var p_dist := origin.distance_to(p_pos)
			if p_dist < best_t - 0.02:
				best_hit = ph

	return best_hit


static func spawn_moody_bush(kind_idx: int, world_pos: Vector3, yaw_deg: float, sc_mult: float) -> MoodyBush:
	var mb := MoodyBush.new()
	mb.name = "BrushBush_%d" % (Time.get_ticks_usec() % 1000000)
	mb.set_meta(&"brush_detail", true)
	mb.bush_kind = posmod(kind_idx, MoodyBush.BUSH_PATHS.size())
	mb.size_mult = sc_mult
	mb.position = world_pos
	mb.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	return mb


static func make_rebar_crack_node(world_pos: Vector3, crack_len: float, yaw_deg: float, mat_getter: Callable) -> Node3D:
	var grp := Node3D.new()
	grp.name = "BrushRebarCrack_%d" % (Time.get_ticks_usec() % 1000000)
	grp.set_meta(&"brush_detail", true)
	grp.set_meta(&"_edit_group_", true)
	grp.position = world_pos
	grp.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

	var m_dark := mat_getter.call("dark_concrete") as Material
	var m_rust := mat_getter.call("rust_steel") as Material

	var cleft := MeshInstance3D.new()
	cleft.name = "CrackCleft"
	var cbm := BoxMesh.new()
	cbm.size = Vector3(crack_len, 0.04, 0.24)
	cleft.mesh = cbm
	cleft.material_override = m_dark
	cleft.position = Vector3(0.0, 0.024, 0.0)
	cleft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(cleft)

	var rebar := MeshInstance3D.new()
	rebar.name = "ExposedRebar"
	var rbm := BoxMesh.new()
	rbm.size = Vector3(crack_len * 0.58, 0.048, 0.06)
	rebar.mesh = rbm
	rebar.material_override = m_rust
	rebar.position = Vector3(0.14, 0.042, -0.08)
	rebar.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	rebar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(rebar)

	var rebar2 := MeshInstance3D.new()
	rebar2.name = "ExposedRebar2"
	var rbm2 := BoxMesh.new()
	rbm2.size = Vector3(crack_len * 0.34, 0.044, 0.055)
	rebar2.mesh = rbm2
	rebar2.material_override = m_rust
	rebar2.position = Vector3(-crack_len * 0.16, 0.044, 0.07)
	rebar2.rotation_degrees = Vector3(0.0, -18.0, 0.0)
	rebar2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(rebar2)
	return grp


static func make_platform_curbs_node(box_xform: Transform3D, sz: Vector3, top_local_y: float, seed_s: int, mat_getter: Callable, add_top_skin: bool = false) -> Node3D:
	var grp := Node3D.new()
	grp.name = "DeckCurbs_%d" % (Time.get_ticks_usec() % 1000000)
	grp.set_meta(&"brush_detail", true)
	grp.set_meta(&"_edit_group_", true)
	grp.transform = box_xform

	var curb_k := "cracked_wall" if (seed_s % 3 == 0) else ("damaged_concrete" if (seed_s % 2 == 0) else "light_concrete")
	var m_curb := mat_getter.call(curb_k) as Material
	var m_grate := mat_getter.call("metal_cladding") as Material
	var sx := sz.x
	var sz_l := sz.z
	var curb_y := top_local_y - 0.03
	var specs := [
		["CurbN", Vector3(0.0, curb_y, -sz_l * 0.5 + 0.22), Vector3(sx + 0.12, 0.18, 0.44), m_curb],
		["CurbS", Vector3(0.0, curb_y, sz_l * 0.5 - 0.22), Vector3(sx + 0.12, 0.18, 0.44), m_curb],
		["CurbW", Vector3(-sx * 0.5 + 0.22, curb_y, 0.0), Vector3(0.44, 0.18, maxf(sz_l - 0.8, 0.5)), m_curb],
		["CurbE", Vector3(sx * 0.5 - 0.22, curb_y, 0.0), Vector3(0.44, 0.18, maxf(sz_l - 0.8, 0.5)), m_curb],
	]
	if add_top_skin and sx >= 4.0 and sz_l >= 4.0:
		var top_k := "cracked_concrete" if (seed_s % 3 == 0) else ("damaged_concrete" if (seed_s % 3 == 1) else "roof_asphalt")
		var m_top := mat_getter.call(top_k) as Material
		specs.append(["DeckTopSkin", Vector3(0.0, top_local_y + 0.015, 0.0), Vector3(maxf(sx - 0.6, 1.0), 0.03, maxf(sz_l - 0.6, 1.0)), m_top])
	if sx >= 8.0 and sz_l >= 8.0:
		var side_a := -1.0 if (seed_s % 2 == 0) else 1.0
		var edge_x := sx * 0.5 - 1.65
		var grate_y := top_local_y + (0.048 if add_top_skin else 0.025)
		specs.append(["DeckGrate", Vector3(side_a * edge_x, grate_y, 0.0), Vector3(1.1, 0.045, minf(sz_l * 0.45, 5.5)), m_grate])

	for sp in specs:
		var mi := MeshInstance3D.new()
		mi.name = String(sp[0])
		var bm := BoxMesh.new()
		bm.size = sp[2] as Vector3
		mi.mesh = bm
		mi.material_override = sp[3] as Material
		mi.position = sp[1] as Vector3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(mi)
	return grp


static func resolve_box_target(node: Node) -> Dictionary:
	var owner_n: Node3D = null
	var best_mi: MeshInstance3D = null
	if node is StaticBody3D:
		owner_n = node as StaticBody3D
	elif node is MeshInstance3D or node is CollisionShape3D:
		var p := node.get_parent()
		if p is StaticBody3D:
			owner_n = p as StaticBody3D
		elif p != null and p.get_parent() is StaticBody3D:
			owner_n = p.get_parent() as StaticBody3D
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh is BoxMesh:
			owner_n = node as MeshInstance3D
			best_mi = node as MeshInstance3D
	if owner_n == null:
		return {}
	if best_mi == null:
		var best_vol := -1.0
		for ch in owner_n.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
				var mi := ch as MeshInstance3D
				var bsz := (mi.mesh as BoxMesh).size
				var sc := mi.global_basis.get_scale().abs()
				var vol := (bsz.x * sc.x) * (bsz.y * sc.y) * (bsz.z * sc.z)
				if vol > best_vol:
					best_vol = vol
					best_mi = mi
	if best_mi == null or not (best_mi.mesh is BoxMesh):
		return {}
	var raw_sz := (best_mi.mesh as BoxMesh).size
	var sc_v := best_mi.global_basis.get_scale().abs()
	var eff_sz := Vector3(raw_sz.x * sc_v.x, raw_sz.y * sc_v.y, raw_sz.z * sc_v.z)
	var ortho_xf := Transform3D(best_mi.global_basis.orthonormalized(), best_mi.global_position)
	return {
		"owner_node": owner_n,
		"mi": best_mi,
		"size": eff_sz,
		"xform": ortho_xf,
	}


static func get_platform_top_local_y(owner_node: Node3D, base_sy: float) -> float:
	var best_y := base_sy * 0.5
	var sc_y := absf(owner_node.global_basis.get_scale().y)
	for ch in owner_node.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if mi.mesh is BoxMesh:
				var m_sc := mi.global_basis.get_scale().abs()
				var bsz := (mi.mesh as BoxMesh).size * m_sc
				if bsz.y <= 0.16 and bsz.x >= 2.0 and bsz.z >= 2.0:
					var top_c := mi.position.y * sc_y + bsz.y * 0.5
					if top_c > best_y and top_c <= base_sy * 0.5 + 0.22:
						best_y = top_c
	return best_y


static func platform_has_curbs(owner_node: Node3D, world_center: Vector3, cont: Node3D) -> bool:
	for ch in owner_node.get_children():
		if ch is MeshInstance3D and String(ch.name).begins_with("Curb"):
			return true
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
			var bsz := ((ch as MeshInstance3D).mesh as BoxMesh).size
			if absf(bsz.y - 0.18) < 0.03 and (absf(bsz.x - 0.44) < 0.05 or absf(bsz.z - 0.44) < 0.05):
				return true
	if cont != null:
		for ch in cont.get_children():
			if ch is Node3D and String(ch.name).begins_with("DeckCurbs_"):
				if (ch as Node3D).global_position.distance_to(world_center) < 0.65:
					return true
	return false


static func get_box_node_surface_clamp(box_node: Node3D, sz: Vector3, hit_normal: Vector3) -> Dictionary:
	var gt := box_node.global_transform
	var scale_v := gt.basis.get_scale()
	var eff_sz := Vector3(sz.x * absf(scale_v.x), sz.y * absf(scale_v.y), sz.z * absf(scale_v.z))
	var ortho_b := gt.basis.orthonormalized()
	var loc_n := (ortho_b.inverse() * hit_normal).normalized()
	var ax := absf(loc_n.x)
	var ay := absf(loc_n.y)
	var az := absf(loc_n.z)
	if ay >= ax and ay >= az:
		var sign_y := 1.0 if loc_n.y >= 0.0 else -1.0
		var center_w := gt.origin + ortho_b * Vector3(0.0, sign_y * eff_sz.y * 0.5, 0.0)
		var b := ortho_b
		if sign_y < 0.0:
			b = Basis(-b.x, -b.y, b.z)
		return {"transform": Transform3D(b, center_w), "half": Vector2(eff_sz.x * 0.495, eff_sz.z * 0.495)}
	elif ax >= az:
		var sign_x := 1.0 if loc_n.x >= 0.0 else -1.0
		var center_w := gt.origin + ortho_b * Vector3(sign_x * eff_sz.x * 0.5, 0.0, 0.0)
		var up_w := (ortho_b * Vector3(sign_x, 0.0, 0.0)).normalized()
		var x_w := (ortho_b * Vector3(0.0, 0.0, -sign_x)).normalized()
		var z_w := x_w.cross(up_w).normalized()
		return {"transform": Transform3D(Basis(x_w, up_w, z_w), center_w), "half": Vector2(eff_sz.z * 0.495, eff_sz.y * 0.495)}
	else:
		var sign_z := 1.0 if loc_n.z >= 0.0 else -1.0
		var center_w := gt.origin + ortho_b * Vector3(0.0, 0.0, sign_z * eff_sz.z * 0.5)
		var up_w := (ortho_b * Vector3(0.0, 0.0, sign_z)).normalized()
		var x_w := (ortho_b * Vector3(sign_z, 0.0, 0.0)).normalized()
		var z_w := x_w.cross(up_w).normalized()
		return {"transform": Transform3D(Basis(x_w, up_w, z_w), center_w), "half": Vector2(eff_sz.x * 0.495, eff_sz.y * 0.495)}


static func get_surface_clamp_from_hit(hit: Dictionary) -> Dictionary:
	var hn := (hit.get("normal", Vector3.UP) as Vector3).normalized()
	var mi := hit.get("mesh_instance") as MeshInstance3D
	if mi != null and mi.mesh is BoxMesh:
		return get_box_node_surface_clamp(mi, (mi.mesh as BoxMesh).size, hn)
	var col := hit.get("collider") as Object
	if col is StaticBody3D:
		var sb := col as StaticBody3D
		for ch in sb.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
				return get_box_node_surface_clamp(ch as MeshInstance3D, ((ch as MeshInstance3D).mesh as BoxMesh).size, hn)
	return {}
