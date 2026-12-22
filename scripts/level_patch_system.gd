@tool
class_name LevelPatchSystem
extends RefCounted


const OVERRIDES_DIR := "res://levels/overrides"
const SECTION_NAMES: Array[String] = [
	"Sandbox",
	"Course1",
	"Course2",
	"Course3",
	"Skyline",
	"ArtificialGreenZones",
	"MegastructureDetails",
	"CustomLevel",
]


static func get_baseline_path(map_key: String) -> String:
	return "%s/%s_baseline.json" % [OVERRIDES_DIR, map_key]


static func get_patch_path(map_key: String) -> String:
	return "%s/%s_patch.json" % [OVERRIDES_DIR, map_key]


static func get_added_scene_path(map_key: String) -> String:
	return "%s/%s_added.tscn" % [OVERRIDES_DIR, map_key]


static func _ensure_overrides_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OVERRIDES_DIR))


static func _is_atomic_tool_node(n: Node) -> bool:
	return (
		n is GrindRail
		or n is GrappleAnchor
		or n is PerkPickup
		or n is KineticEnemy
		or n is ArenaBarrier
		or n is ArenaTrigger
		or n is VoidUpdraft
		or n is SpeedArrestor
		or n is PropSprite25D
	)


static func _is_skip_procedural_node(n: Node) -> bool:
	return n is MultiMeshInstance3D


static func stamp_procedural_uids(world_root: Node3D, map_key: String) -> void:
	if world_root == null:
		return
	for sec_name in SECTION_NAMES:
		var sec := world_root.get_node_or_null(sec_name)
		if sec == null:
			continue
		var counters: Dictionary = {}
		for child in sec.get_children():
			if _is_skip_procedural_node(child):
				continue
			if child.has_meta(&"brutal_added"):
				continue
			var base_tag := _clean_name_prefix(child.name)
			var idx: int = int(counters.get(base_tag, 0))
			counters[base_tag] = idx + 1
			var uid := "%s/%s/%s_%04d" % [map_key, sec_name, base_tag, idx]
			child.set_meta(&"brutal_uid", uid)
			child.set_meta(&"brutal_section", sec_name)


static func _clean_name_prefix(raw: String) -> String:
	var s := raw
	if s.begins_with("@"):
		var parts := s.split("@", false)
		if not parts.is_empty():
			s = parts[0]
	while s.length() > 0 and s[s.length() - 1].is_valid_int():
		s = s.substr(0, s.length() - 1)
	if s.ends_with("_") or s.ends_with("@"):
		s = s.substr(0, s.length() - 1)
	return s if not s.is_empty() else "Node"


static func _vec3_to_arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.0005), snappedf(v.y, 0.0005), snappedf(v.z, 0.0005)]


static func _arr_to_vec3(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		var arr := a as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


static func _col_to_arr(c: Color) -> Array:
	return [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001), snappedf(c.a, 0.001)]


static func _arr_to_col(a: Variant) -> Color:
	if a is Array and (a as Array).size() >= 4:
		var arr := a as Array
		return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	return Color.WHITE


static func _detect_material_key(node: Node) -> String:
	var mi: MeshInstance3D = null
	if node is MeshInstance3D:
		mi = node as MeshInstance3D
	else:
		for ch in node.get_children():
			if ch is MeshInstance3D:
				mi = ch as MeshInstance3D
				break
	if mi == null:
		return ""
	var mat := mi.material_override
	if mat == null:
		return ""
	if mat.has_meta(&"brutal_mat_key"):
		return String(mat.get_meta(&"brutal_mat_key"))
	if mat.resource_path.begins_with("res://materials/") and not mat.resource_path.contains("::"):
		return mat.resource_path.get_file().get_basename()
	return ""


static func _find_primary_box_size(node: Node) -> Variant:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is BoxMesh:
		return _vec3_to_arr(((node as MeshInstance3D).mesh as BoxMesh).size)
	for ch in node.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
			return _vec3_to_arr(((ch as MeshInstance3D).mesh as BoxMesh).size)
	for ch in node.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
			return _vec3_to_arr(((ch as CollisionShape3D).shape as BoxShape3D).size)
	return null


static func _snapshot_node(n: Node) -> Dictionary:
	var d: Dictionary = {
		"is_wallrun": String(n.name).begins_with("WallRun"),
		"section": String(n.get_meta(&"brutal_section", "")),
	}
	if n is Node3D:
		var n3 := n as Node3D
		d["pos"] = _vec3_to_arr(n3.position)
		d["rot"] = _vec3_to_arr(n3.rotation_degrees)
		d["scl"] = _vec3_to_arr(n3.scale)
		d["vis"] = n3.visible

	if not _is_atomic_tool_node(n):
		var bsz: Variant = _find_primary_box_size(n)
		if bsz != null:
			d["box_size"] = bsz
		var mk := _detect_material_key(n)
		if not mk.is_empty():
			d["mat_key"] = mk

	if n is GrindRail:
		var gr := n as GrindRail
		var pts: Array = []
		if gr.curve != null:
			for i in range(gr.curve.point_count):
				pts.append({
					"p": _vec3_to_arr(gr.curve.get_point_position(i)),
					"i": _vec3_to_arr(gr.curve.get_point_in(i)),
					"o": _vec3_to_arr(gr.curve.get_point_out(i)),
					"t": snappedf(gr.curve.get_point_tilt(i), 0.001),
				})
		d["rail"] = {
			"points": pts,
			"radius": snappedf(gr.rail_radius, 0.001),
			"grab_radius": snappedf(gr.grab_radius, 0.001),
			"color": _col_to_arr(gr.rail_color),
			"variant": gr.pipe_variant,
			"spacing": snappedf(gr.support_spacing, 0.01),
		}
	elif n is BouncePad:
		var bp := n as BouncePad
		d["bounce"] = {
			"dir": _vec3_to_arr(bp.launch_direction),
			"imp": snappedf(bp.base_impulse, 0.01),
			"pres": snappedf(bp.preserve_momentum_ratio, 0.001),
			"cd": snappedf(bp.cooldown_time, 0.001),
		}
	elif n is CheckpointGate:
		var cg := n as CheckpointGate
		d["checkpoint"] = {
			"idx": cg.checkpoint_index,
			"total": cg.total_checkpoints,
			"cid": cg.course_id,
			"title": cg.course_title,
			"start": cg.is_start_gate,
			"finish": cg.is_finish_gate,
			"roff": _vec3_to_arr(cg.respawn_offset),
			"ryaw": snappedf(cg.respawn_yaw_deg, 0.01),
		}
	elif n is GrappleAnchor:
		var ga := n as GrappleAnchor
		d["grapple"] = {
			"scale": snappedf(ga.anchor_scale, 0.01),
		}
	elif n is PerkPickup:
		var pp := n as PerkPickup
		d["perk"] = {
			"type": pp.perk_type,
			"respawn": snappedf(pp.respawn_time, 0.01),
			"min_dist": snappedf(pp.min_respawn_distance, 0.01),
			"scale": snappedf(pp.pickup_scale, 0.01),
		}
	elif n is KineticEnemy:
		var ke := n as KineticEnemy
		d["enemy"] = {
			"type": ke.enemy_type,
			"arena_id": ke.arena_id,
			"patrol": snappedf(ke.patrol_radius, 0.01),
			"vert": snappedf(ke.vertical_range, 0.01),
			"spawn_enter": ke.spawn_on_arena_enter,
		}
	elif n is ArenaBarrier:
		var ab := n as ArenaBarrier
		d["barrier"] = {
			"arena_id": ab.arena_id,
			"size": _vec3_to_arr(ab.barrier_size),
			"label": ab.label_text,
			"bounds_c": _vec3_to_arr(ab.arena_bounds_center),
			"bounds_s": _vec3_to_arr(ab.arena_bounds_size),
		}
	elif n is ArenaTrigger:
		var at := n as ArenaTrigger
		d["trigger"] = {
			"arena_id": at.arena_id,
			"title": at.arena_title,
			"size": _vec3_to_arr(at.trigger_size),
		}
	elif n is VoidUpdraft:
		var vu := n as VoidUpdraft
		d["updraft"] = {
			"size": _vec3_to_arr(vu.field_size),
			"target": _vec3_to_arr(vu.return_target),
			"speed": snappedf(vu.launch_up_speed, 0.01),
			"cost": snappedf(vu.hp_cost, 0.01),
		}
	elif n is SpeedArrestor:
		var sa := n as SpeedArrestor
		d["arrestor"] = {
			"size": _vec3_to_arr(sa.field_size),
			"min_s": snappedf(sa.min_exit_speed, 0.01),
			"max_s": snappedf(sa.max_exit_speed, 0.01),
			"color": _col_to_arr(sa.field_color),
		}
	elif n is PropSprite25D:
		var ps := n as PropSprite25D
		d["prop25d"] = {
			"frames": Array(ps.frame_paths),
			"fps": snappedf(ps.anim_fps, 0.01),
			"height": snappedf(ps.world_height, 0.01),
		}
	elif n is Label3D:
		var l3 := n as Label3D
		d["label3d"] = {
			"text": l3.text,
			"font_size": l3.font_size,
			"pixel_size": snappedf(l3.pixel_size, 0.0005),
		}

	return d


static func capture_baseline(world_root: Node3D, map_key: String) -> Dictionary:
	var nodes_map: Dictionary = {}
	for sec_name in SECTION_NAMES:
		var sec := world_root.get_node_or_null(sec_name)
		if sec == null:
			continue
		for child in sec.get_children():
			if _is_skip_procedural_node(child):
				continue
			if not child.has_meta(&"brutal_uid"):
				continue
			var uid := String(child.get_meta(&"brutal_uid"))
			nodes_map[uid] = _snapshot_node(child)
	return {
		"version": 1,
		"map_key": map_key,
		"nodes": nodes_map,
	}


static func save_baseline(map_key: String, baseline: Dictionary) -> void:
	_ensure_overrides_dir()
	var path := get_baseline_path(map_key)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(baseline, "\t"))
	f.close()


static func load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func _dict_equal(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return absf(float(a) - float(b)) <= 0.0015
	if a is bool and b is bool:
		return bool(a) == bool(b)
	if a is String and b is String:
		return String(a) == String(b)
	if a is Array and b is Array:
		var aa := a as Array
		var ba := b as Array
		if aa.size() != ba.size():
			return false
		for i in range(aa.size()):
			if not _dict_equal(aa[i], ba[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		var ad := a as Dictionary
		var bd := b as Dictionary
		if ad.size() != bd.size():
			return false
		for k in ad.keys():
			if not bd.has(k) or not _dict_equal(ad[k], bd[k]):
				return false
		return true
	return a == b


static func _collect_uid_nodes(root: Node, out_uid: Dictionary, out_added: Array[Dictionary], cur_sec: String = "") -> void:
	for child in root.get_children():
		if _is_skip_procedural_node(child):
			continue
		var cname := String(child.name)
		if cur_sec.is_empty() and SECTION_NAMES.has(cname):
			_collect_uid_nodes(child, out_uid, out_added, cname)
			continue
		if child.has_meta(&"brutal_uid"):
			var uid := String(child.get_meta(&"brutal_uid"))
			if not out_uid.has(uid):
				out_uid[uid] = child
			else:
				out_added.append({"node": child, "section": cur_sec})
		else:
			out_added.append({"node": child, "section": cur_sec})


static func _set_owner_for_pack(node: Node, owner_root: Node) -> void:
	node.owner = owner_root
	if _is_atomic_tool_node(node):
		return
	for ch in node.get_children():
		_set_owner_for_pack(ch, owner_root)


static func sync_baked_to_patch(baked_root: Node3D, map_key: String) -> Dictionary:
	_ensure_overrides_dir()
	var baseline := load_json_dict(get_baseline_path(map_key))
	var base_nodes: Dictionary = baseline.get("nodes", {}) as Dictionary

	var prev_patch := load_json_dict(get_patch_path(map_key))
	var prev_deleted_arr: Array = prev_patch.get("deleted", []) as Array
	var prev_modified: Dictionary = prev_patch.get("modified", {}) as Dictionary
	var prev_ambiance: int = int(prev_patch.get("ambiance", -1))

	var current_uids: Dictionary = {}
	var added_entries: Array[Dictionary] = []
	_collect_uid_nodes(baked_root, current_uids, added_entries)

	var deleted_list: Array[String] = []
	for d_uid in prev_deleted_arr:
		var ds := String(d_uid)
		if not current_uids.has(ds) and not deleted_list.has(ds):
			deleted_list.append(ds)

	for base_uid in base_nodes.keys():
		var uid_s := String(base_uid)
		if not current_uids.has(uid_s):
			if not deleted_list.has(uid_s):
				deleted_list.append(uid_s)

	var modified_map: Dictionary = {}
	for k in prev_modified.keys():
		var ks := String(k)
		if not deleted_list.has(ks):
			modified_map[ks] = prev_modified[k]

	for uid_key in current_uids.keys():
		var uid_s := String(uid_key)
		var node := current_uids[uid_s] as Node
		var cur_snap := _snapshot_node(node)
		var base_snap: Dictionary = base_nodes.get(uid_s, {}) as Dictionary
		if base_snap.is_empty():
			continue
		var diff: Dictionary = {}
		for field in cur_snap.keys():
			if field == "section":
				continue
			if not base_snap.has(field) or not _dict_equal(cur_snap[field], base_snap[field]):
				diff[field] = cur_snap[field]
		if not diff.is_empty():
			modified_map[uid_s] = diff
		elif modified_map.has(uid_s):
			modified_map.erase(uid_s)

	var added_count := 0
	var added_path := get_added_scene_path(map_key)
	if not added_entries.is_empty():
		var pack_root := Node3D.new()
		pack_root.name = "AddedOverrides"
		for entry in added_entries:
			var src := entry["node"] as Node
			var sec_name := String(entry["section"])
			if src == null or not is_instance_valid(src):
				continue
			var dup := src.duplicate(Node.DUPLICATE_USE_INSTANTIATION)
			if dup == null:
				continue
			if dup.has_meta(&"brutal_uid"):
				dup.remove_meta(&"brutal_uid")
			dup.set_meta(&"brutal_added", true)
			dup.set_meta(&"brutal_section", sec_name)
			pack_root.add_child(dup)
			_set_owner_for_pack(dup, pack_root)
			added_count += 1
		if added_count > 0:
			var ps := PackedScene.new()
			if ps.pack(pack_root) == OK:
				ResourceSaver.save(ps, added_path)
		pack_root.free()
	else:
		if FileAccess.file_exists(added_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(added_path))

	var patch_data: Dictionary = {
		"version": 1,
		"map_key": map_key,
		"deleted": deleted_list,
		"modified": modified_map,
		"added_count": added_count,
		"ambiance": prev_ambiance,
	}
	var patch_path := get_patch_path(map_key)
	if deleted_list.is_empty() and modified_map.is_empty() and added_count == 0 and prev_ambiance < 0:
		if FileAccess.file_exists(patch_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(patch_path))
	else:
		var f := FileAccess.open(patch_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(patch_data, "\t"))
			f.close()

	return {
		"modified": modified_map.size(),
		"added": added_count,
		"deleted": deleted_list.size(),
	}


static func save_ambiance_override(map_key: String, preset_idx: int) -> void:
	if map_key.is_empty():
		return
	_ensure_overrides_dir()
	var patch_path := get_patch_path(map_key)
	var patch_data := load_json_dict(patch_path)
	if patch_data.is_empty():
		patch_data = {
			"version": 1,
			"map_key": map_key,
			"deleted": [],
			"modified": {},
			"added_count": 0,
		}
	patch_data["ambiance"] = preset_idx
	var f := FileAccess.open(patch_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(patch_data, "\t"))
		f.close()


static func get_ambiance_override(map_key: String) -> int:
	if map_key.is_empty():
		return -1
	var patch_data := load_json_dict(get_patch_path(map_key))
	if patch_data.is_empty():
		return -1
	return int(patch_data.get("ambiance", -1))


static func get_patch_summary(map_key: String) -> Dictionary:
	var patch := load_json_dict(get_patch_path(map_key))
	if patch.is_empty():
		return {"modified": 0, "added": 0, "deleted": 0}
	return {
		"modified": (patch.get("modified", {}) as Dictionary).size(),
		"added": int(patch.get("added_count", 0)),
		"deleted": (patch.get("deleted", []) as Array).size(),
	}


static func clear_patch(map_key: String) -> void:
	for p: String in [get_patch_path(map_key), get_added_scene_path(map_key), get_baseline_path(map_key)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func _apply_box_size_to_node(node: Node, new_sz: Vector3) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is BoxMesh:
		var mi := node as MeshInstance3D
		var bm := (mi.mesh as BoxMesh).duplicate() as BoxMesh
		bm.size = new_sz
		mi.mesh = bm
	for ch in node.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
			var cmi := ch as MeshInstance3D
			var cbm := (cmi.mesh as BoxMesh).duplicate() as BoxMesh
			cbm.size = new_sz
			cmi.mesh = cbm
		elif ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
			var cs := ch as CollisionShape3D
			var cbs := (cs.shape as BoxShape3D).duplicate() as BoxShape3D
			cbs.size = new_sz
			cs.shape = cbs


static func _apply_material_to_node(node: Node, mat: Material) -> void:
	if mat == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for ch in node.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).material_override = mat


static func _apply_node_diff(node: Node, diff: Dictionary, mat_resolver: Callable) -> void:
	if diff.has("is_wallrun") and node is StaticBody3D:
		node.name = "WallRun" if bool(diff["is_wallrun"]) else "Block"
	if node is Node3D:
		var n3 := node as Node3D
		if diff.has("pos"):
			n3.position = _arr_to_vec3(diff["pos"])
		if diff.has("rot"):
			n3.rotation_degrees = _arr_to_vec3(diff["rot"])
		if diff.has("scl"):
			n3.scale = _arr_to_vec3(diff["scl"])
		if diff.has("vis"):
			n3.visible = bool(diff["vis"])

	if diff.has("box_size") and not _is_atomic_tool_node(node):
		_apply_box_size_to_node(node, _arr_to_vec3(diff["box_size"]))

	if diff.has("mat_key") and mat_resolver.is_valid():
		var mk := String(diff["mat_key"])
		var mat := mat_resolver.call(mk) as Material
		if mat != null:
			_apply_material_to_node(node, mat)

	if diff.has("rail") and node is GrindRail:
		var rd: Dictionary = diff["rail"] as Dictionary
		var gr := node as GrindRail
		if rd.has("radius"):
			gr.rail_radius = float(rd["radius"])
		if rd.has("grab_radius"):
			gr.grab_radius = float(rd["grab_radius"])
		if rd.has("color"):
			gr.rail_color = _arr_to_col(rd["color"])
		if rd.has("variant"):
			gr.pipe_variant = int(rd["variant"])
		if rd.has("spacing"):
			gr.support_spacing = float(rd["spacing"])
		if rd.has("points"):
			var c := Curve3D.new()
			c.bake_interval = 0.45
			for pt_v in (rd["points"] as Array):
				if pt_v is Dictionary:
					var pt := pt_v as Dictionary
					c.add_point(_arr_to_vec3(pt.get("p", [0, 0, 0])), _arr_to_vec3(pt.get("i", [0, 0, 0])), _arr_to_vec3(pt.get("o", [0, 0, 0])))
					c.set_point_tilt(c.point_count - 1, float(pt.get("t", 0.0)))
			gr.curve = c
		gr.rebuild_rail()

	if diff.has("bounce") and node is BouncePad:
		var bd: Dictionary = diff["bounce"] as Dictionary
		var bp := node as BouncePad
		if bd.has("dir"):
			bp.launch_direction = _arr_to_vec3(bd["dir"])
		if bd.has("imp"):
			bp.base_impulse = float(bd["imp"])
		if bd.has("pres"):
			bp.preserve_momentum_ratio = float(bd["pres"])
		if bd.has("cd"):
			bp.cooldown_time = float(bd["cd"])

	if diff.has("checkpoint") and node is CheckpointGate:
		var cd: Dictionary = diff["checkpoint"] as Dictionary
		var cg := node as CheckpointGate
		if cd.has("idx"):
			cg.checkpoint_index = int(cd["idx"])
		if cd.has("total"):
			cg.total_checkpoints = int(cd["total"])
		if cd.has("cid"):
			cg.course_id = int(cd["cid"])
		if cd.has("title"):
			cg.course_title = String(cd["title"])
		if cd.has("start"):
			cg.is_start_gate = bool(cd["start"])
		if cd.has("finish"):
			cg.is_finish_gate = bool(cd["finish"])
		if cd.has("roff"):
			cg.respawn_offset = _arr_to_vec3(cd["roff"])
		if cd.has("ryaw"):
			cg.respawn_yaw_deg = float(cd["ryaw"])

	if diff.has("grapple") and node is GrappleAnchor:
		var gd: Dictionary = diff["grapple"] as Dictionary
		var ga := node as GrappleAnchor
		if gd.has("scale"):
			ga.anchor_scale = float(gd["scale"])

	if diff.has("perk") and node is PerkPickup:
		var pd: Dictionary = diff["perk"] as Dictionary
		var pp := node as PerkPickup
		if pd.has("type"):
			pp.perk_type = int(pd["type"])
		if pd.has("respawn"):
			pp.respawn_time = float(pd["respawn"])
		if pd.has("min_dist"):
			pp.min_respawn_distance = float(pd["min_dist"])
		if pd.has("scale"):
			pp.pickup_scale = float(pd["scale"])

	if diff.has("enemy") and node is KineticEnemy:
		var ed: Dictionary = diff["enemy"] as Dictionary
		var ke := node as KineticEnemy
		if ed.has("type"):
			ke.enemy_type = int(ed["type"])
		if ed.has("arena_id"):
			ke.arena_id = String(ed["arena_id"])
		if ed.has("patrol"):
			ke.patrol_radius = float(ed["patrol"])
		if ed.has("vert"):
			ke.vertical_range = float(ed["vert"])
		if ed.has("spawn_enter"):
			ke.spawn_on_arena_enter = bool(ed["spawn_enter"])

	if diff.has("barrier") and node is ArenaBarrier:
		var br: Dictionary = diff["barrier"] as Dictionary
		var ab := node as ArenaBarrier
		if br.has("arena_id"):
			ab.arena_id = String(br["arena_id"])
		if br.has("size"):
			ab.barrier_size = _arr_to_vec3(br["size"])
		if br.has("label"):
			ab.label_text = String(br["label"])
		if br.has("bounds_c"):
			ab.arena_bounds_center = _arr_to_vec3(br["bounds_c"])
		if br.has("bounds_s"):
			ab.arena_bounds_size = _arr_to_vec3(br["bounds_s"])

	if diff.has("trigger") and node is ArenaTrigger:
		var tr: Dictionary = diff["trigger"] as Dictionary
		var at := node as ArenaTrigger
		if tr.has("arena_id"):
			at.arena_id = String(tr["arena_id"])
		if tr.has("title"):
			at.arena_title = String(tr["title"])
		if tr.has("size"):
			at.trigger_size = _arr_to_vec3(tr["size"])

	if diff.has("updraft") and node is VoidUpdraft:
		var ud: Dictionary = diff["updraft"] as Dictionary
		var vu := node as VoidUpdraft
		if ud.has("size"):
			vu.field_size = _arr_to_vec3(ud["size"])
		if ud.has("target"):
			vu.return_target = _arr_to_vec3(ud["target"])
		if ud.has("speed"):
			vu.launch_up_speed = float(ud["speed"])
		if ud.has("cost"):
			vu.hp_cost = float(ud["cost"])

	if diff.has("arrestor") and node is SpeedArrestor:
		var ad: Dictionary = diff["arrestor"] as Dictionary
		var sa := node as SpeedArrestor
		if ad.has("size"):
			sa.field_size = _arr_to_vec3(ad["size"])
		if ad.has("min_s"):
			sa.min_exit_speed = float(ad["min_s"])
		if ad.has("max_s"):
			sa.max_exit_speed = float(ad["max_s"])
		if ad.has("color"):
			sa.field_color = _arr_to_col(ad["color"])

	if diff.has("prop25d") and node is PropSprite25D:
		var p2: Dictionary = diff["prop25d"] as Dictionary
		var ps := node as PropSprite25D
		if p2.has("frames"):
			var f_arr: Array[String] = []
			for fv in (p2["frames"] as Array):
				f_arr.append(String(fv))
			ps.frame_paths = f_arr
		if p2.has("fps"):
			ps.anim_fps = float(p2["fps"])
		if p2.has("height"):
			ps.world_height = float(p2["height"])

	if diff.has("label3d") and node is Label3D:
		var ld: Dictionary = diff["label3d"] as Dictionary
		var l3 := node as Label3D
		if ld.has("text"):
			l3.text = String(ld["text"])
		if ld.has("font_size"):
			l3.font_size = int(ld["font_size"])
		if ld.has("pixel_size"):
			l3.pixel_size = float(ld["pixel_size"])


static func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for ch in node.get_children():
		_clear_owner_recursive(ch)


static func apply_patch(world_root: Node3D, map_key: String, mat_resolver: Callable) -> Dictionary:
	var patch := load_json_dict(get_patch_path(map_key))
	if patch.is_empty():
		return {"modified": 0, "added": 0, "deleted": 0}

	var uid_lookup: Dictionary = {}
	var _unused_added: Array[Dictionary] = []
	_collect_uid_nodes(world_root, uid_lookup, _unused_added)

	var del_count := 0
	var deleted_arr: Array = patch.get("deleted", []) as Array
	for d_uid in deleted_arr:
		var uid_s := String(d_uid)
		if uid_lookup.has(uid_s):
			var target := uid_lookup[uid_s] as Node
			if target != null and is_instance_valid(target) and target.get_parent() != null:
				target.get_parent().remove_child(target)
				target.queue_free()
				del_count += 1
			uid_lookup.erase(uid_s)

	var mod_count := 0
	var modified_map: Dictionary = patch.get("modified", {}) as Dictionary
	for uid_k in modified_map.keys():
		var uid_s := String(uid_k)
		if uid_lookup.has(uid_s):
			var target := uid_lookup[uid_s] as Node
			var diff: Dictionary = modified_map[uid_k] as Dictionary
			if target != null and is_instance_valid(target):
				_apply_node_diff(target, diff, mat_resolver)
				mod_count += 1

	var add_count := 0
	var added_path := get_added_scene_path(map_key)
	if ResourceLoader.exists(added_path):
		var packed := ResourceLoader.load(added_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
		if packed != null:
			var container := packed.instantiate()
			if container != null:
				var children := container.get_children()
				for ch in children:
					container.remove_child(ch)
					_clear_owner_recursive(ch)
					var sec_name := String(ch.get_meta(&"brutal_section", ""))
					var dst_parent: Node = world_root.get_node_or_null(sec_name) if not sec_name.is_empty() else null
					if dst_parent == null:
						dst_parent = world_root
					dst_parent.add_child(ch)
					add_count += 1
				container.free()

	return {"modified": mod_count, "added": add_count, "deleted": del_count}
