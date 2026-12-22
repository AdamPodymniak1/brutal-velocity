@tool
extends RefCounted


const CUSTOM_LEVELS_JSON := "res://levels/custom_levels.json"
const PLAYER_SCENE_PATH := "res://scenes/player.tscn"
const WORLD_BUILDER_PATH := "res://scripts/world_builder.gd"
const POSTFX_SCRIPT_PATH := "res://scripts/kinetic_post_fx.gd"
const POSTFX_SHADER_PATH := "res://shaders/kinetic_post.gdshader"
const HUD_SCRIPT_PATH := "res://scripts/hud.gd"
const AUDIO_SCRIPT_PATH := "res://scripts/kinetic_audio.gd"
const CONSOLE_SCRIPT_PATH := "res://scripts/dev_console.gd"
const PAUSE_SCRIPT_PATH := "res://scripts/pause_menu.gd"
const GHOST_SCRIPT_PATH := "res://scripts/ghost_player.gd"
const BOUNCE_SCRIPT_PATH := "res://scripts/bounce_pad.gd"
const CHECKPOINT_SCRIPT_PATH := "res://scripts/checkpoint_gate.gd"

const BG_STYLE_RESIDENTIAL := 0
const BG_STYLE_INDUSTRIAL := 1
const BG_STYLE_NAMES: Array[String] = [
	"Residential (Endless Megastructure)",
	"Industrial (Rough Metallic)",
]


static func sanitize_slug(raw_name: String) -> String:
	var s := raw_name.strip_edges().to_lower()
	var out := ""
	for i in range(s.length()):
		var ch := s[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif ch == " " or ch == "-" or ch == "_":
			if not out.is_empty() and not out.ends_with("_"):
				out += "_"
	while out.ends_with("_"):
		out = out.substr(0, out.length() - 1)
	return out if not out.is_empty() else "custom_level"


static func load_custom_levels_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(CUSTOM_LEVELS_JSON):
		return out
	var f := FileAccess.open(CUSTOM_LEVELS_JSON, FileAccess.READ)
	if f == null:
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		for item in (parsed as Array):
			if item is Dictionary:
				out.append(item as Dictionary)
	return out


static func _save_custom_levels_list(items: Array[Dictionary]) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_LEVELS_JSON.get_base_dir()))
	var f := FileAccess.open(CUSTOM_LEVELS_JSON, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(items, "\t"))
	f.close()


static func _next_course_id(items: Array[Dictionary]) -> int:
	var mx := 3
	for d in items:
		mx = maxi(mx, int(d.get("course_id", 0)))
	return mx + 1


static func delete_custom_level(map_id: String) -> Dictionary:
	var items := load_custom_levels_list()
	var found_idx := -1
	for i in range(items.size()):
		if String(items[i].get("id", "")) == map_id:
			found_idx = i
			break
	if found_idx == -1:
		return {"ok": false, "error": "Custom level not found: " + map_id}

	var entry := items[found_idx]
	var scene_path := String(entry.get("scene", ""))
	var cid := int(entry.get("course_id", 0))
	var title := String(entry.get("name", map_id))

	if not scene_path.is_empty():
		for p: String in [scene_path, scene_path + ".uid"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var slug := title.to_lower().strip_edges().replace(" ", "_")
	LevelPatchSystem.clear_patch("custom_%d_%s" % [cid, slug])
	LevelPatchSystem.clear_patch(map_id)

	if cid >= 4:
		var ghost_p := "user://ghost_course_%d.bin" % cid
		if FileAccess.file_exists(ghost_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ghost_p))

	items.remove_at(found_idx)
	_save_custom_levels_list(items)
	return {"ok": true, "name": title, "scene": scene_path}


static func _make_env(mood_idx: int) -> Environment:
	return LevelAmbiance.build_environment(mood_idx)


static func _collect_playable_aabbs(scene_root: Node) -> Array[AABB]:
	var boxes: Array[AABB] = []
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		var cname := String(cur.name)
		if cname == "AutoBackgroundSkyline" or cname == "Skyline" or cname == "SurfaceBrushes" or cname == "Player" or cur is CanvasLayer or cur is Camera3D or cur is Decal or cur is BrushGrassPatch or cur is SurfacePatch or cur is MoodyBush or cur is SupportLines or cur is QuickTestMarker:
			continue
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				var xf := mi.global_transform if mi.is_inside_tree() else Transform3D(Basis.IDENTITY, mi.position)
				var world_box := AABB(xf * aabb.position, Vector3.ZERO)
				for cx_f: float in [aabb.position.x, aabb.end.x]:
					for cy_f: float in [aabb.position.y, aabb.end.y]:
						for cz_f: float in [aabb.position.z, aabb.end.z]:
							world_box = world_box.expand(xf * Vector3(cx_f, cy_f, cz_f))
				boxes.append(world_box)
		elif cur is GrindRail:
			var gr := cur as GrindRail
			if gr.curve != null and gr.curve.point_count >= 2:
				var first_p := gr.to_global(gr.curve.get_point_position(0)) if gr.is_inside_tree() else (gr.position + gr.curve.get_point_position(0))
				var rbox := AABB(first_p, Vector3.ZERO)
				for pi in range(1, gr.curve.point_count):
					var wp := gr.to_global(gr.curve.get_point_position(pi)) if gr.is_inside_tree() else (gr.position + gr.curve.get_point_position(pi))
					rbox = rbox.expand(wp)
				boxes.append(rbox.grow(2.5))
	if boxes.is_empty():
		boxes.append(AABB(Vector3(-24.0, -4.0, -150.0), Vector3(48.0, 16.0, 165.0)))
	return boxes


static func _overlaps_any_playable(candidate: AABB, playable: Array[AABB], margin: float) -> bool:
	var padded := candidate.grow(margin)
	for pb in playable:
		if padded.intersects(pb):
			return true
	return false


static func _nearest_playable_xz_dist(pt: Vector3, playable: Array[AABB]) -> float:
	var best_sq := 1e18
	for pb in playable:
		var cx := clampf(pt.x, pb.position.x, pb.end.x)
		var cz := clampf(pt.z, pb.position.z, pb.end.z)
		var dx := pt.x - cx
		var dz := pt.z - cz
		var d2 := dx * dx + dz * dz
		if d2 < best_sq:
			best_sq = d2
	return sqrt(best_sq)


static func _make_visual_box(node_name: String, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, vis_end: float = 205.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 22.0
	return mi


static func _make_visual_cyl(node_name: String, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, sides: int = 12, rot_deg: Vector3 = Vector3.ZERO, vis_end: float = 205.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = sides
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 22.0
	return mi


static func _load_bg_mat(path: String, fallback: Material) -> Material:
	if ResourceLoader.exists(path):
		var r := ResourceLoader.load(path)
		if r is Material:
			return r as Material
	return fallback


static func _make_emissive_mat(col: Color, energy: float = 1.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.40
	return m


static func _make_recess_shadow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.06, 0.07, 0.08)
	m.roughness = 0.96
	m.metallic = 0.05
	return m


static func _build_res_endless_wall(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	side: float,
	bw: float,
	bd: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "EndlessPanelkaWall_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var bot_y := min_y - 340.0
	var top_y := max_y + rng.randf_range(210.0, 340.0) * height_boost
	var h := top_y - bot_y
	var cy := (top_y + bot_y) * 0.5
	var m_wall := (mats["panelka_a"] if rng.randf() < 0.58 else mats["panelka_b"]) as Material
	var m_alt := (mats["panelka_b"] if m_wall == mats["panelka_a"] else mats["panelka_a"]) as Material
	var m_dark := mats["dark"] as Material
	var m_recess := mats["recess"] as Material

	var core_w := bw * 0.56
	var wing_space := bw - core_w
	var core_cx := side * (wing_space * 0.5)
	holder.add_child(_make_visual_box("InfiniteSlab", Vector3(core_cx, cy, 0.0), Vector3(core_w, h, bd * 0.96), m_wall, Vector3.ZERO, vis_end))

	var face_x := core_cx + (-side) * (core_w * 0.5)
	var shaft_cnt := clampi(int(round(bd / 28.0)), 2, 3)
	var shaft_zs: Array[float] = []
	for si in range(shaft_cnt):
		var frac := (float(si) + 0.5) / float(shaft_cnt) - 0.5
		var sz := frac * bd * 0.78
		shaft_zs.append(sz)
		holder.add_child(_make_visual_box("EndlessShaft_%d" % si, Vector3(face_x + (-side) * 1.15, cy, sz), Vector3(2.8, h - 1.0, 4.6), m_dark, Vector3.ZERO, vis_end))

	var seam_cnt := rng.randi_range(2, 4)
	for ci in range(seam_cnt):
		var sy := max_y + 4.0 + float(ci) * 44.0 + rng.randf_range(-6.0, 6.0)
		holder.add_child(_make_visual_box("VoidCorridor_%d" % ci, Vector3(face_x + (-side) * 0.30, sy, 0.0), Vector3(0.9, rng.randf_range(3.8, 6.2), bd * 0.92), m_recess, Vector3.ZERO, vis_end))

	var wing_cnt := rng.randi_range(2, 3)
	var used_ys: Array[float] = []
	for wi in range(wing_cnt):
		var wy := max_y + 18.0 + float(wi) * rng.randf_range(42.0, 58.0)
		used_ys.append(wy)
		var ww := clampf(wing_space * rng.randf_range(0.68, 0.94), 10.0, wing_space - 1.0)
		var wh := rng.randf_range(16.0, 28.0)
		var wd := clampf(bd * rng.randf_range(0.24, 0.36), 12.0, 26.0)
		var wz := rng.randf_range(-bd * 0.30, bd * 0.30)
		for sz_ex in shaft_zs:
			if absf(wz - sz_ex) < (wd * 0.5 + 3.0):
				wz = sz_ex + (wd * 0.5 + 3.6) * (1.0 if wz >= sz_ex else -1.0)
		wz = clampf(wz, -bd * 0.44 + wd * 0.5, bd * 0.44 - wd * 0.5)
		var wx := face_x + (-side) * (ww * 0.5 - 1.2)
		holder.add_child(_make_visual_box("ImpossibleWing_%d" % wi, Vector3(wx, wy, wz), Vector3(ww, wh, wd), m_alt, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_box("WingUnderslab_%d" % wi, Vector3(wx, wy - wh * 0.5 - 1.1, wz), Vector3(ww + 1.4, 2.8, wd + 1.4), m_dark, Vector3.ZERO, vis_end))


static func _build_res_impossible_stack(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	side: float,
	bw: float,
	bd: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "ImpossibleStack_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var bot_y := min_y - 340.0
	var top_y := max_y + rng.randf_range(200.0, 320.0) * height_boost
	var m_pa := mats["panelka_a"] as Material
	var m_pb := mats["panelka_b"] as Material
	var m_dark := mats["dark"] as Material

	var core_s := minf(bw, bd) * 0.34
	holder.add_child(_make_visual_box("SpineCore", Vector3(0.0, (top_y + bot_y) * 0.5, 0.0), Vector3(core_s, top_y - bot_y, core_s), m_dark, Vector3.ZERO, vis_end))

	var block_cnt := rng.randi_range(5, 7)
	var cur_y := min_y - 60.0
	for bi in range(block_cnt):
		var bh := rng.randf_range(26.0, 48.0) * height_boost
		var b_w := bw * rng.randf_range(0.56, 0.78)
		var b_d := bd * rng.randf_range(0.56, 0.78)
		var max_ox := maxf((bw - b_w) * 0.44, 0.0)
		var max_oz := maxf((bd - b_d) * 0.44, 0.0)
		var ox := rng.randf_range(-max_ox, max_ox)
		if bi % 2 == 0:
			ox = (-side) * rng.randf_range(max_ox * 0.35, max_ox)
		var oz := rng.randf_range(-max_oz, max_oz)
		var yaw := 0.0 if (bi % 3 != 2) else (10.0 if bi % 2 == 0 else -10.0)
		var bm := m_pa if (bi % 2 == 0) else m_pb
		holder.add_child(_make_visual_box("StackBlock_%d" % bi, Vector3(ox, cur_y + bh * 0.5, oz), Vector3(b_w, bh, b_d), bm, Vector3(0.0, yaw, 0.0), vis_end))
		holder.add_child(_make_visual_box("StackCollar_%d" % bi, Vector3(ox, cur_y - 1.1, oz), Vector3(b_w + 1.8, 3.0, b_d + 1.8), m_dark, Vector3(0.0, yaw, 0.0), vis_end))
		cur_y += bh + rng.randf_range(4.5, 11.0)

	holder.add_child(_make_visual_box("UpperInfiniteCap", Vector3(0.0, cur_y + 98.0, 0.0), Vector3(bw * 0.86, 190.0, bd * 0.86), m_pa, Vector3.ZERO, vis_end))


static func _build_res_inverted_spire(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	side: float,
	bw: float,
	bd: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "InvertedPanelkaSpire_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var bot_y := min_y - 340.0
	var m_pa := mats["panelka_a"] as Material
	var m_pb := mats["panelka_b"] as Material
	var m_dark := mats["dark"] as Material
	var m_recess := mats["recess"] as Material

	var t0_top := max_y + rng.randf_range(12.0, 32.0)
	var t1_top := t0_top + rng.randf_range(36.0, 58.0) * height_boost
	var t2_top := t1_top + rng.randf_range(48.0, 78.0) * height_boost
	var t3_top := t2_top + rng.randf_range(115.0, 185.0) * height_boost

	var w0 := bw * 0.34
	var d0 := bd * 0.36
	holder.add_child(_make_visual_box("NarrowStem", Vector3(side * bw * 0.14, (t0_top + 1.5 + bot_y) * 0.5, 0.0), Vector3(w0, t0_top + 1.5 - bot_y, d0), m_dark, Vector3.ZERO, vis_end))

	var w1 := bw * 0.58
	var d1 := bd * 0.60
	var x1 := side * bw * 0.08
	holder.add_child(_make_visual_box("TierExpandA", Vector3(x1, (t1_top + 1.5 + t0_top) * 0.5, 0.0), Vector3(w1, t1_top + 1.5 - t0_top, d1), m_pa, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("UnderbellyA", Vector3(x1, t0_top - 1.0, 0.0), Vector3(w1 + 1.6, 2.8, d1 + 1.6), m_recess, Vector3.ZERO, vis_end))

	var w2 := bw * 0.78
	var d2 := bd * 0.80
	var x2 := side * bw * 0.04
	holder.add_child(_make_visual_box("TierExpandB", Vector3(x2, (t2_top + 1.5 + t1_top) * 0.5, 0.0), Vector3(w2, t2_top + 1.5 - t1_top, d2), m_pb, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("UnderbellyB", Vector3(x2, t1_top - 1.2, 0.0), Vector3(w2 + 1.8, 3.2, d2 + 1.8), m_dark, Vector3.ZERO, vis_end))

	var w3 := bw * 0.96
	var d3 := bd * 0.96
	holder.add_child(_make_visual_box("EndlessCrownBlock", Vector3(0.0, (t3_top + t2_top) * 0.5, 0.0), Vector3(w3, t3_top - t2_top, d3), m_pa, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("UnderbellyC", Vector3(0.0, t2_top - 1.5, 0.0), Vector3(w3 + 2.0, 3.8, d3 + 2.0), m_recess, Vector3.ZERO, vis_end))


static func _build_res_void_core(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	bw: float,
	bd: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "VoidCoreMonolith_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var bot_y := min_y - 340.0
	var top_y := max_y + rng.randf_range(210.0, 340.0) * height_boost
	var h := top_y - bot_y
	var cy := (top_y + bot_y) * 0.5
	var m_pa := mats["panelka_a"] as Material
	var m_pb := mats["panelka_b"] as Material
	var m_dark := mats["dark"] as Material

	var td := clampf(bd * 0.30, 14.0, 24.0)
	var gap := maxf(bd - td * 2.0, 18.0)
	var off_z := (td + gap) * 0.5

	holder.add_child(_make_visual_box("EndlessWallA", Vector3(0.0, cy, -off_z), Vector3(bw * 0.96, h, td), m_pa, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("EndlessWallB", Vector3(0.0, cy, off_z), Vector3(bw * 0.96, h, td), m_pb, Vector3.ZERO, vis_end))

	var bridge_cnt := rng.randi_range(3, 5)
	for bi in range(bridge_cnt):
		var by := max_y + 10.0 + float(bi) * rng.randf_range(34.0, 44.0)
		var bh := rng.randf_range(12.0, 22.0)
		var sw := bw * rng.randf_range(0.62, 0.84)
		var bx := rng.randf_range(-(bw * 0.45 - sw * 0.5), bw * 0.45 - sw * 0.5)
		holder.add_child(_make_visual_box("InhabitedSpan_%d" % bi, Vector3(bx, by, 0.0), Vector3(sw, bh, gap + 4.0), m_pa if (bi % 2 == 0) else m_pb, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_box("SpanSill_%d" % bi, Vector3(bx, by - bh * 0.5 - 1.0, 0.0), Vector3(sw + 1.4, 2.6, gap + 1.2), m_dark, Vector3.ZERO, vis_end))


static func _build_ind_hanging_beam_rig(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	max_y: float,
	bw: float,
	bd: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "HangingBeamRig_%d" % idx
	var base_y := max_y + rng.randf_range(18.0, 62.0)
	holder.position = Vector3(tx, base_y, tz)
	holder.rotation_degrees = Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(0.0, 180.0), rng.randf_range(-10.0, 10.0))
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var m_steel := mats["ind_steel"] as Material
	var m_girder := mats["ind_girder"] as Material
	var m_rust := mats["rust"] as Material
	var m_green := mats["green"] as Material
	var m_dark := mats["dark"] as Material
	var m_slit := mats["slit_cold"] as Material
	var beam_mats: Array[Material] = [m_girder, m_steel, m_rust, m_green]

	var main_len := rng.randf_range(28.0, 56.0)
	var main_h := rng.randf_range(5.5, 11.5)
	var main_d := rng.randf_range(5.0, 10.0)
	var bm := beam_mats[rng.randi() % beam_mats.size()]

	holder.add_child(_make_visual_box("MainHangingBeam", Vector3.ZERO, Vector3(main_len, main_h, main_d), bm, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("TopFlange", Vector3(0.0, main_h * 0.5 + 0.6, 0.0), Vector3(main_len * 1.04, 1.8, main_d * 1.32), m_dark, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("BotFlange", Vector3(0.0, -main_h * 0.5 - 0.6, 0.0), Vector3(main_len * 1.04, 1.8, main_d * 1.32), m_dark, Vector3.ZERO, vis_end))
	if rng.randf() < 0.45:
		holder.add_child(_make_visual_box("BeamSlit", Vector3(0.0, 0.0, main_d * 0.54), Vector3(main_len * 0.62, 1.2, 0.7), m_slit, Vector3.ZERO, vis_end))

	for sx: float in [-main_len * 0.36, main_len * 0.36]:
		holder.add_child(_make_visual_cyl("RopeUp_%d" % int(sx > 0.0), Vector3(sx, 145.0, 0.0), 0.38, 0.38, 290.0, m_dark, 6, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_box("Shackle_%d" % int(sx > 0.0), Vector3(sx, main_h * 0.5 + 2.4, 0.0), Vector3(2.4, 2.8, 2.4), m_steel, Vector3.ZERO, vis_end))

	var chain_cnt := rng.randi_range(1, 2)
	var drop_y := -main_h * 0.5
	for ci in range(chain_cnt):
		var rope_len := rng.randf_range(14.0, 28.0)
		var sub_len := main_len * rng.randf_range(0.55, 0.88)
		var sub_h := rng.randf_range(3.8, 8.5)
		var sub_d := rng.randf_range(3.8, 8.0)
		var sub_y := drop_y - rope_len - sub_h * 0.5
		var sub_rot := Vector3(rng.randf_range(-6.0, 6.0), rng.randf_range(-28.0, 28.0), rng.randf_range(-8.0, 8.0))
		holder.add_child(_make_visual_box("SubBeam_%d" % ci, Vector3(0.0, sub_y, 0.0), Vector3(sub_len, sub_h, sub_d), beam_mats[rng.randi() % beam_mats.size()], sub_rot, vis_end))
		for sx: float in [-sub_len * 0.34, sub_len * 0.34]:
			holder.add_child(_make_visual_cyl("LinkRope_%d_%d" % [ci, int(sx > 0.0)], Vector3(sx, drop_y - rope_len * 0.5, 0.0), 0.30, 0.30, rope_len + 2.0, m_dark, 6, Vector3.ZERO, vis_end))
		drop_y = sub_y - sub_h * 0.5


static func _build_ind_endless_iron_monolith(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	side: float,
	bw: float,
	bd: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "EndlessIronMonolith_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	holder.rotation_degrees = Vector3(0.0, rng.randf_range(-12.0, 12.0) if rng.randf() < 0.36 else 0.0, 0.0)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var bot_y := min_y - 310.0
	var top_y := max_y + rng.randf_range(140.0, 265.0) * height_boost
	var h := top_y - bot_y
	var cy := (top_y + bot_y) * 0.5

	var iron_mats: Array[Material] = [mats["ind_steel"], mats["ind_girder"], mats["factory"], mats["ind_steel"], mats["factory"]]
	var main_m := iron_mats[rng.randi() % iron_mats.size()]
	var m_dark := mats["dark"] as Material
	var m_girder := mats["ind_girder"] as Material
	var m_slit := (mats["slit_cold"] if rng.randf() < 0.55 else mats["slit_warm"]) as Material

	var core_w := bw * 0.72
	holder.add_child(_make_visual_box("IronCore", Vector3(0.0, cy, 0.0), Vector3(core_w, h, bd * 0.92), main_m, Vector3.ZERO, vis_end))

	var collar_cnt := rng.randi_range(2, 4)
	for ci in range(collar_cnt):
		var col_y := max_y + rng.randf_range(-10.0, 145.0)
		holder.add_child(_make_visual_box("IronCollar_%d" % ci, Vector3(0.0, col_y, 0.0), Vector3(core_w * rng.randf_range(1.10, 1.24), rng.randf_range(3.5, 7.2), bd * rng.randf_range(1.02, 1.14)), m_dark if ci % 2 == 0 else m_girder, Vector3.ZERO, vis_end))

	var deck_cnt := rng.randi_range(1, 2)
	for di in range(deck_cnt):
		var dw := bw * rng.randf_range(0.36, 0.52)
		var dh := rng.randf_range(10.0, 22.0)
		var dd := bd * rng.randf_range(0.48, 0.78)
		var dy := max_y + 18.0 + float(di) * rng.randf_range(44.0, 62.0)
		var dx := (-side) * (core_w * 0.44 + dw * 0.42)
		holder.add_child(_make_visual_box("CantDeck_%d" % di, Vector3(dx, dy, rng.randf_range(-bd * 0.14, bd * 0.14)), Vector3(dw, dh, dd), m_girder if di == 0 else mats["ind_steel"] as Material, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_cyl("DeckCable_%d" % di, Vector3(dx + (-side) * dw * 0.35, dy + 115.0, 0.0), 0.36, 0.36, 230.0, m_dark, 6, Vector3.ZERO, vis_end))

	var inward_x := (-side) * (core_w * 0.5 + 0.55)
	var slit_cnt := rng.randi_range(2, 4)
	for wi in range(slit_cnt):
		var wy := max_y + rng.randf_range(-4.0, 105.0)
		holder.add_child(_make_visual_box("IronSlit_%d" % wi, Vector3(inward_x, wy, rng.randf_range(-bd * 0.14, bd * 0.14)), Vector3(0.9, rng.randf_range(1.6, 3.4), bd * rng.randf_range(0.32, 0.64)), m_slit if rng.randf() < 0.50 else mats["recess"] as Material, Vector3.ZERO, vis_end))


static func _build_ind_mega_silo_stack(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	bw: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "MegaSiloStack_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	holder.rotation_degrees = Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var m_steel := mats["ind_steel"] as Material
	var m_girder := mats["ind_girder"] as Material
	var m_rust := mats["rust"] as Material
	var m_green := mats["green"] as Material
	var m_dark := mats["dark"] as Material
	var m_beacon := mats["beacon_red"] as Material

	var bot_y := min_y - 300.0
	var top_y := max_y + rng.randf_range(115.0, 225.0) * height_boost
	var h := top_y - bot_y
	var cy := (top_y + bot_y) * 0.5
	var bot_r := clampf(bw * 0.38, 12.0, 22.0)
	var top_r := bot_r * rng.randf_range(0.74, 0.98)

	holder.add_child(_make_visual_cyl("MainSilo", Vector3(0.0, cy, 0.0), top_r, bot_r, h, m_steel if rng.randf() < 0.55 else m_girder, 14, Vector3.ZERO, vis_end))
	for ri in range(3):
		var ry := max_y + rng.randf_range(5.0, 115.0)
		holder.add_child(_make_visual_cyl("Ring_%d" % ri, Vector3(0.0, ry, 0.0), bot_r * 1.09, bot_r * 1.09, 3.8, m_girder if ri % 2 == 0 else m_dark, 14, Vector3.ZERO, vis_end))

	var pipe_cnt := rng.randi_range(3, 5)
	for pi in range(pipe_cnt):
		var ang := float(pi) * TAU / float(pipe_cnt) + rng.randf_range(-0.22, 0.22)
		var pr := rng.randf_range(2.0, 4.2)
		var p_top := max_y + rng.randf_range(135.0, 255.0) * height_boost
		var px := cos(ang) * (bot_r + pr * 1.35)
		var pz := sin(ang) * (bot_r + pr * 1.35)
		holder.add_child(_make_visual_cyl("Pipe_%d" % pi, Vector3(px, (p_top + bot_y) * 0.5, pz), pr * 0.90, pr, p_top - bot_y, m_rust if pi % 2 == 0 else m_green, 10, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_box("PipeClamp_%d" % pi, Vector3(px * 0.55, max_y + 34.0 + float(pi) * 14.0, pz * 0.55), Vector3(bot_r * 1.2, 2.8, 3.2), m_dark, Vector3(0.0, -rad_to_deg(ang), 0.0), vis_end))

	holder.add_child(_make_visual_box("Beacon", Vector3(top_r * 0.6, top_y + 2.5, 0.0), Vector3(2.2, 2.2, 2.2), m_beacon, Vector3.ZERO, vis_end))


static func _build_ind_radio_lattice(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "EndlessRadioLattice_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	holder.rotation_degrees = Vector3(0.0, rng.randf_range(0.0, 90.0), 0.0)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var m_steel := (mats["ind_girder"] if rng.randf() < 0.55 else mats["green"]) as Material
	var m_dark := mats["dark"] as Material
	var m_beacon := mats["beacon_red"] as Material

	var bot_y := min_y - 280.0
	var top_y := max_y + rng.randf_range(155.0, 275.0) * height_boost
	var h := top_y - bot_y
	var cy := (top_y + bot_y) * 0.5
	var base_w := rng.randf_range(10.0, 16.0)

	for sx: float in [-1.0, 1.0]:
		for sz_s: float in [-1.0, 1.0]:
			holder.add_child(_make_visual_box("Leg_%d_%d" % [int(sx > 0.0), int(sz_s > 0.0)], Vector3(sx * base_w * 0.44, cy, sz_s * base_w * 0.44), Vector3(2.0, h, 2.0), m_steel, Vector3.ZERO, vis_end))

	var brace_cnt := rng.randi_range(6, 10)
	for bi in range(brace_cnt):
		var by := lerpf(min_y - 20.0, top_y - 10.0, float(bi) / float(brace_cnt))
		holder.add_child(_make_visual_box("BraceX_%d" % bi, Vector3(0.0, by, 0.0), Vector3(base_w * 1.18, 1.6, 1.9), m_dark, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_box("BraceZ_%d" % bi, Vector3(0.0, by, 0.0), Vector3(1.9, 1.6, base_w * 1.18), m_dark, Vector3.ZERO, vis_end))

	var boom_y := max_y + rng.randf_range(44.0, 96.0)
	var boom_len := rng.randf_range(26.0, 44.0)
	holder.add_child(_make_visual_box("CraneBoom", Vector3(boom_len * 0.25, boom_y, 0.0), Vector3(boom_len, 3.0, 3.0), m_steel, Vector3(0.0, 0.0, rng.randf_range(-6.0, 8.0)), vis_end))
	holder.add_child(_make_visual_cyl("BoomDropRope", Vector3(boom_len * 0.65, boom_y - 24.0, 0.0), 0.30, 0.30, 48.0, m_dark, 6, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("BoomWeight", Vector3(boom_len * 0.65, boom_y - 50.0, 0.0), Vector3(12.0, 4.4, 4.4), mats["ind_steel"] as Material, Vector3(4.0, 22.0, -7.0), vis_end))
	holder.add_child(_make_visual_box("BeaconTop", Vector3(0.0, top_y + 2.0, 0.0), Vector3(2.4, 2.4, 2.4), m_beacon, Vector3.ZERO, vis_end))


static func _build_ind_steel_arch(
	bg: Node3D,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	bw: float,
	bd: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	holder.name = "ImpossibleSteelArch_%d" % idx
	holder.position = Vector3(tx, 0.0, tz)
	holder.rotation_degrees = Vector3(0.0, rng.randf_range(-18.0, 18.0), 0.0)
	bg.add_child(holder)

	var vis_end := float(mats["vis_end"])
	var m_main := (mats["ind_steel"] if rng.randf() < 0.55 else mats["factory"]) as Material
	var m_girder := mats["ind_girder"] as Material
	var m_dark := mats["dark"] as Material
	var m_slit := mats["slit_warm"] as Material

	var span := clampf(bd * 0.52, 22.0, 42.0)
	var pier_w := clampf(bw * 0.52, 9.0, 16.0)
	var pier_d := clampf(bd * 0.24, 9.0, 16.0)
	var bot_y := min_y - 300.0
	var top_y := max_y + rng.randf_range(90.0, 185.0) * height_boost
	var ph := top_y - bot_y
	var py := (top_y + bot_y) * 0.5

	holder.add_child(_make_visual_box("PierA", Vector3(0.0, py, -span * 0.5), Vector3(pier_w, ph, pier_d), m_main, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("PierB", Vector3(0.0, py + 18.0, span * 0.5), Vector3(pier_w, ph + 36.0, pier_d), m_girder, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("LintelBeam", Vector3(0.0, top_y - 26.0, 0.0), Vector3(pier_w * 1.24, 11.0, span + pier_d * 1.4), m_dark, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("LintelSlit", Vector3(0.0, top_y - 32.2, 0.0), Vector3(pier_w * 1.28, 1.8, span * 0.78), m_slit, Vector3.ZERO, vis_end))

	var drop_h := rng.randf_range(26.0, 52.0)
	for dz: float in [-span * 0.22, span * 0.22]:
		holder.add_child(_make_visual_cyl("ArchRope_%d" % int(dz > 0.0), Vector3(0.0, top_y - 31.0 - drop_h * 0.5, dz), 0.32, 0.32, drop_h, m_dark, 6, Vector3.ZERO, vis_end))
	holder.add_child(_make_visual_box("DanglingGirder", Vector3(0.0, top_y - 31.0 - drop_h - 3.0, 0.0), Vector3(6.8, 5.8, span * 0.72), m_girder, Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-5.0, 5.0)), vis_end))


static func _pick_style_footprint(style_idx: int, rng: RandomNumberGenerator, ring: int) -> Dictionary:
	var scale_m := 1.15 if ring > 0 else 1.0
	if style_idx == BG_STYLE_RESIDENTIAL:
		var r := rng.randf()
		if r < 0.34:
			return {"kind": 0, "w": rng.randf_range(38.0, 56.0) * scale_m, "d": rng.randf_range(56.0, 88.0) * scale_m}
		elif r < 0.62:
			return {"kind": 1, "w": rng.randf_range(34.0, 48.0) * scale_m, "d": rng.randf_range(40.0, 58.0) * scale_m}
		elif r < 0.82:
			var s := rng.randf_range(38.0, 54.0) * scale_m
			return {"kind": 2, "w": s, "d": s}
		return {"kind": 3, "w": rng.randf_range(28.0, 40.0) * scale_m, "d": rng.randf_range(54.0, 78.0) * scale_m}
	else:
		var r := rng.randf()
		if r < 0.24:
			return {"kind": 0, "w": rng.randf_range(26.0, 38.0) * scale_m, "d": rng.randf_range(30.0, 46.0) * scale_m}
		elif r < 0.50:
			return {"kind": 1, "w": rng.randf_range(32.0, 46.0) * scale_m, "d": rng.randf_range(32.0, 50.0) * scale_m}
		elif r < 0.70:
			var d := rng.randf_range(30.0, 44.0) * scale_m
			return {"kind": 2, "w": d, "d": d}
		elif r < 0.86:
			var s := rng.randf_range(22.0, 32.0) * scale_m
			return {"kind": 3, "w": s, "d": s}
		return {"kind": 4, "w": rng.randf_range(24.0, 34.0) * scale_m, "d": rng.randf_range(44.0, 66.0) * scale_m}


static func _spawn_style_structure(
	bg: Node3D,
	style_idx: int,
	kind: int,
	rng: RandomNumberGenerator,
	idx: int,
	tx: float,
	tz: float,
	side: float,
	bw: float,
	bd: float,
	min_y: float,
	max_y: float,
	height_boost: float,
	mats: Dictionary
) -> void:
	if style_idx == BG_STYLE_RESIDENTIAL:
		match kind:
			0:
				_build_res_endless_wall(bg, rng, idx, tx, tz, side, bw, bd, min_y, max_y, height_boost, mats)
			1:
				_build_res_impossible_stack(bg, rng, idx, tx, tz, side, bw, bd, min_y, max_y, height_boost, mats)
			2:
				_build_res_inverted_spire(bg, rng, idx, tx, tz, side, bw, bd, min_y, max_y, height_boost, mats)
			_:
				_build_res_void_core(bg, rng, idx, tx, tz, bw, bd, min_y, max_y, height_boost, mats)
	else:
		match kind:
			0:
				_build_ind_hanging_beam_rig(bg, rng, idx, tx, tz, max_y, bw, bd, mats)
			1:
				_build_ind_endless_iron_monolith(bg, rng, idx, tx, tz, side, bw, bd, min_y, max_y, height_boost, mats)
			2:
				_build_ind_mega_silo_stack(bg, rng, idx, tx, tz, bw, min_y, max_y, height_boost, mats)
			3:
				_build_ind_radio_lattice(bg, rng, idx, tx, tz, min_y, max_y, height_boost, mats)
			_:
				_build_ind_steel_arch(bg, rng, idx, tx, tz, bw, bd, min_y, max_y, height_boost, mats)


static func _build_style_overhead(
	bg: Node3D,
	style_idx: int,
	rng: RandomNumberGenerator,
	idx: int,
	cx: float,
	cz: float,
	span_x: float,
	max_y: float,
	fog_end: float,
	mats: Dictionary
) -> void:
	var holder := Node3D.new()
	var vis_end := float(mats["vis_end"])
	var m_dark := mats["dark"] as Material
	if style_idx == BG_STYLE_RESIDENTIAL:
		holder.name = "EndlessSkyBlock_%d" % idx
		var by := max_y + clampf(fog_end * rng.randf_range(0.48, 0.68), 64.0, 114.0)
		holder.position = Vector3(cx, by, cz)
		bg.add_child(holder)
		var w := span_x + fog_end * 1.55
		var bh := rng.randf_range(18.0, 32.0)
		var bd := rng.randf_range(16.0, 26.0)
		var bm := (mats["panelka_a"] if rng.randf() < 0.55 else mats["panelka_b"]) as Material
		holder.add_child(_make_visual_box("InhabitedBridge", Vector3.ZERO, Vector3(w, bh, bd), bm, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_box("BridgeUnder", Vector3(0.0, -bh * 0.5 - 1.6, 0.0), Vector3(w + 2.0, 4.0, bd + 2.2), m_dark, Vector3.ZERO, vis_end))
	else:
		holder.name = "HangingSkyBeam_%d" % idx
		var by := max_y + clampf(fog_end * rng.randf_range(0.42, 0.64), 54.0, 106.0)
		var yaw := rng.randf_range(-16.0, 16.0)
		var roll := rng.randf_range(-4.5, 4.5)
		holder.position = Vector3(cx, by, cz)
		holder.rotation_degrees = Vector3(0.0, yaw, roll)
		bg.add_child(holder)
		var w := span_x + fog_end * 1.45
		var bh := rng.randf_range(6.5, 11.5)
		var bd := rng.randf_range(6.5, 11.5)
		var bm := (mats["ind_girder"] if rng.randf() < 0.58 else mats["ind_steel"]) as Material
		holder.add_child(_make_visual_box("MainBeam", Vector3.ZERO, Vector3(w, bh, bd), bm, Vector3.ZERO, vis_end))
		holder.add_child(_make_visual_box("BeamFlange", Vector3(0.0, -bh * 0.5 - 0.9, 0.0), Vector3(w + 1.0, 2.4, bd * 1.32), m_dark, Vector3.ZERO, vis_end))
		if rng.randf() < 0.58:
			holder.add_child(_make_visual_box("BeamSlit", Vector3(0.0, -bh * 0.5 - 2.4, 0.0), Vector3(w * rng.randf_range(0.40, 0.68), 1.3, 1.8), mats["slit_cold"] as Material, Vector3.ZERO, vis_end))
		for sx: float in [-w * 0.28, w * 0.28]:
			holder.add_child(_make_visual_cyl("SkyRope_%d" % int(sx > 0.0), Vector3(sx, 125.0, 0.0), 0.38, 0.38, 250.0, m_dark, 6, Vector3.ZERO, vis_end))
		if rng.randf() < 0.55:
			var sub_drop := rng.randf_range(16.0, 32.0)
			var sub_x := rng.randf_range(-span_x * 0.4, span_x * 0.4)
			var sub_w := rng.randf_range(22.0, 44.0)
			holder.add_child(_make_visual_cyl("SubRopeA", Vector3(sub_x - sub_w * 0.32, -sub_drop * 0.5, 0.0), 0.28, 0.28, sub_drop, m_dark, 6, Vector3.ZERO, vis_end))
			holder.add_child(_make_visual_cyl("SubRopeB", Vector3(sub_x + sub_w * 0.32, -sub_drop * 0.5, 0.0), 0.28, 0.28, sub_drop, m_dark, 6, Vector3.ZERO, vis_end))
			holder.add_child(_make_visual_box("DanglingSubBeam", Vector3(sub_x, -sub_drop - 2.5, 0.0), Vector3(sub_w, 4.5, 4.5), mats["ind_steel"] as Material, Vector3(0.0, rng.randf_range(-20.0, 20.0), rng.randf_range(-6.0, 6.0)), vis_end))


static func generate_background_skyline(scene_root: Node, density_idx: int, mat_getter: Callable, style_idx: int = 0, seed_val: int = 0) -> Node3D:
	var playable := _collect_playable_aabbs(scene_root)
	var overall := playable[0]
	for i in range(1, playable.size()):
		overall = overall.merge(playable[i])

	var rng := RandomNumberGenerator.new()
	if seed_val == 0:
		rng.randomize()
	else:
		rng.seed = int(seed_val) * 7919 + 1337

	var mood_idx := LevelAmbiance.detect_preset_from_scene(scene_root)
	var mood_d := LevelAmbiance.get_preset_data(mood_idx)
	var fog_end := float(mood_d.get("psx_fog_end", 165.0))
	var vis_end := fog_end + 30.0
	var max_visible_dist := fog_end * 0.88
	var min_visible_dist := maxf(fog_end * 0.28, 30.0)

	var safe_style := clampi(style_idx, BG_STYLE_RESIDENTIAL, BG_STYLE_INDUSTRIAL)
	var m_mega := mat_getter.call("megastructure") as Material
	var m_dark := mat_getter.call("dark_concrete") as Material
	var m_cracked := mat_getter.call("cracked_wall") as Material
	var m_rust := mat_getter.call("rust_steel") as Material
	var m_green := mat_getter.call("green_steel") as Material
	var m_corrug := mat_getter.call("rust_corrugated") as Material
	var m_metal := mat_getter.call("metal_cladding") as Material

	var mats: Dictionary = {
		"vis_end": vis_end,
		"mega": m_mega,
		"dark": m_dark,
		"cracked": m_cracked,
		"rust": m_rust,
		"green": m_green,
		"corrug": m_corrug,
		"metal": m_metal,
		"recess": _make_recess_shadow_mat(),
		"slit_cold": _make_emissive_mat(Color(0.82, 0.88, 0.86), 1.35),
		"slit_warm": _make_emissive_mat(Color(0.96, 0.76, 0.44), 1.35),
		"beacon_red": _make_emissive_mat(Color(1.0, 0.24, 0.16), 2.10),
		"panelka_a": _load_bg_mat("res://materials/bg_panelka_a.tres", m_mega),
		"panelka_b": _load_bg_mat("res://materials/bg_panelka_b.tres", m_mega),
		"factory": _load_bg_mat("res://materials/bg_factory_wall.tres", m_mega),
		"ind_steel": _load_bg_mat("res://materials/bg_industrial_steel.tres", m_rust),
		"ind_girder": _load_bg_mat("res://materials/bg_industrial_girder.tres", m_corrug),
	}

	var bg := Node3D.new()
	bg.name = "AutoBackgroundSkyline"

	var min_z := overall.position.z
	var max_z := overall.end.z
	var placed_boxes: Array[AABB] = []
	var t_idx := 0

	var ring_configs: Array[Dictionary] = []
	if density_idx == 0:
		ring_configs.append({"ring": 0, "step_z": 112.0, "skip": 0.42, "dist_min": fog_end * 0.58, "dist_max": fog_end * 0.78, "gap": 28.0, "h_boost": 1.0})
	elif density_idx == 1:
		ring_configs.append({"ring": 0, "step_z": 66.0, "skip": 0.16, "dist_min": fog_end * 0.54, "dist_max": fog_end * 0.72, "gap": 10.0, "h_boost": 1.0})
		ring_configs.append({"ring": 1, "step_z": 96.0, "skip": 0.34, "dist_min": fog_end * 0.70, "dist_max": fog_end * 0.83, "gap": 14.0, "h_boost": 1.18})
	else:
		ring_configs.append({"ring": 0, "step_z": 40.0, "skip": 0.03, "dist_min": fog_end * 0.52, "dist_max": fog_end * 0.68, "gap": 3.5, "h_boost": 1.0})
		ring_configs.append({"ring": 1, "step_z": 52.0, "skip": 0.12, "dist_min": fog_end * 0.68, "dist_max": fog_end * 0.83, "gap": 5.0, "h_boost": 1.24})

	var z_start := max_z - 8.0
	var z_end := min_z - fog_end * 0.42

	for rc in ring_configs:
		var ring_id := int(rc["ring"])
		var step_z := float(rc["step_z"])
		var skip_p := float(rc["skip"])
		var d_min := float(rc["dist_min"])
		var d_max := float(rc["dist_max"])
		var gap_m := float(rc["gap"])
		var h_boost := float(rc["h_boost"])

		var z_cursor := z_start
		while z_cursor >= z_end:
			var slice_min_x := 1e9
			var slice_max_x := -1e9
			var slice_min_y := 1e9
			var slice_max_y := -1e9
			var has_slice := false
			for pb in playable:
				if pb.end.z >= z_cursor - 70.0 and pb.position.z <= z_cursor + 70.0:
					slice_min_x = minf(slice_min_x, pb.position.x)
					slice_max_x = maxf(slice_max_x, pb.end.x)
					slice_min_y = minf(slice_min_y, pb.position.y)
					slice_max_y = maxf(slice_max_y, pb.end.y)
					has_slice = true
			if not has_slice:
				slice_min_x = overall.position.x
				slice_max_x = overall.end.x
				slice_min_y = overall.position.y
				slice_max_y = overall.end.y

			for side: float in [-1.0, 1.0]:
				if rng.randf() < skip_p:
					continue
				var spec := _pick_style_footprint(safe_style, rng, ring_id)
				var bw := float(spec["w"])
				var bd := float(spec["d"])
				var kind := int(spec["kind"])
				var is_closer := (ring_id == 0 and rng.randf() < 0.32)
				var placed_ok := false
				var final_x := 0.0
				var final_z := 0.0
				for attempt in range(3):
					var dist_out := rng.randf_range(maxf(fog_end * 0.30, 32.0), fog_end * 0.46) if is_closer else rng.randf_range(d_min, d_max)
					dist_out += float(attempt) * 8.0
					var cand_x := (slice_min_x - dist_out - bw * 0.5) if side < 0.0 else (slice_max_x + dist_out + bw * 0.5)
					var cand_z := z_cursor + rng.randf_range(-step_z * 0.30, step_z * 0.30)
					var inward_pt := Vector3(cand_x + (-side) * (bw * 0.5), slice_max_y, cand_z)
					var near_d := _nearest_playable_xz_dist(inward_pt, playable)
					if near_d > max_visible_dist or near_d < min_visible_dist:
						continue
					var fp := AABB(Vector3(cand_x - bw * 0.5, slice_min_y - 320.0, cand_z - bd * 0.5), Vector3(bw, 640.0, bd))
					if _overlaps_any_playable(fp, playable, 22.0):
						continue
					if _overlaps_any_playable(fp, placed_boxes, gap_m):
						continue
					placed_boxes.append(fp)
					final_x = cand_x
					final_z = cand_z
					placed_ok = true
					break
				if placed_ok:
					_spawn_style_structure(bg, safe_style, kind, rng, t_idx, final_x, final_z, side, bw, bd, slice_min_y, slice_max_y, h_boost, mats)
					t_idx += 1

			if ring_id == 0:
				var ov_prob := 0.48 if density_idx == 2 else (0.30 if density_idx == 1 else 0.14)
				if rng.randf() < ov_prob:
					var span_x := slice_max_x - slice_min_x
					var cx := (slice_min_x + slice_max_x) * 0.5
					if _nearest_playable_xz_dist(Vector3(cx, slice_max_y, z_cursor), playable) <= max_visible_dist * 0.85:
						_build_style_overhead(bg, safe_style, rng, t_idx, cx, z_cursor, span_x, slice_max_y, fog_end, mats)
						t_idx += 1

			z_cursor -= step_z * rng.randf_range(0.84, 1.16)

	var end_cx := (overall.position.x + overall.end.x) * 0.5
	var end_span := maxf(overall.size.x, 54.0)
	var end_cnt := 5 if density_idx == 2 else (3 if density_idx == 1 else 2)
	for ei in range(end_cnt):
		var frac := (float(ei) + 0.5) / float(end_cnt) - 0.5
		var spec := _pick_style_footprint(safe_style, rng, 1)
		var bw := float(spec["w"])
		var bd := float(spec["d"])
		var ex := end_cx + frac * (end_span + fog_end * 0.85) + rng.randf_range(-12.0, 12.0)
		var ez := min_z - rng.randf_range(fog_end * 0.54, fog_end * 0.78) - bd * 0.5
		var inward_pt := Vector3(ex, overall.end.y, ez + bd * 0.5)
		var near_d := _nearest_playable_xz_dist(inward_pt, playable)
		if near_d > max_visible_dist or near_d < min_visible_dist:
			continue
		var cand := AABB(Vector3(ex - bw * 0.5, overall.position.y - 320.0, ez - bd * 0.5), Vector3(bw, 640.0, bd))
		if _overlaps_any_playable(cand, playable, 24.0) or _overlaps_any_playable(cand, placed_boxes, 6.0):
			continue
		placed_boxes.append(cand)
		_spawn_style_structure(bg, safe_style, int(spec["kind"]), rng, t_idx, ex, ez, -1.0 if ex < end_cx else 1.0, bw, bd, overall.position.y, overall.end.y, 1.20, mats)
		t_idx += 1

	return bg


static func _make_box(node_name: String, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = rot_deg

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	col.name = "Collider"
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	body.add_child(col)
	return body


static func _make_gate(
	node_name: String,
	pos: Vector3,
	cp_idx: int,
	total_cp: int,
	cid: int,
	title: String,
	is_start: bool,
	is_finish: bool,
	mat_frame: Material,
	mat_shutter: Material
) -> Area3D:
	var area := Area3D.new()
	area.name = node_name
	area.set_script(ResourceLoader.load(CHECKPOINT_SCRIPT_PATH))
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = pos
	area.set(&"checkpoint_index", cp_idx)
	area.set(&"total_checkpoints", total_cp)
	area.set(&"course_id", cid)
	area.set(&"course_title", title)
	area.set(&"is_start_gate", is_start)
	area.set(&"is_finish_gate", is_finish)
	area.set(&"respawn_offset", Vector3(0.0, 1.2, 2.0 if not is_start else -2.0))
	area.set(&"respawn_yaw_deg", 0.0)

	var w := 10.0 if is_start else 14.0
	var h := 6.0 if is_start else 10.0
	area.add_child(_make_box("LeftPillar", Vector3(-w * 0.5 - 0.6, h * 0.5, 0.0), Vector3(1.2, h, 1.4), mat_frame))
	area.add_child(_make_box("RightPillar", Vector3(w * 0.5 + 0.6, h * 0.5, 0.0), Vector3(1.2, h, 1.4), mat_frame))
	area.add_child(_make_box("Lintel", Vector3(0.0, h + 0.6, 0.0), Vector3(w + 2.4, 1.2, 1.4), mat_frame))

	if is_start:
		var shutter := _make_box("BlastShutter", Vector3(0.0, 8.4, 0.0), Vector3(w, h, 0.5), mat_shutter)
		area.add_child(shutter)
		area.set(&"shutter_open_y", 8.4)
		area.set(&"shutter_closed_y", h * 0.5)

	var col := CollisionShape3D.new()
	col.name = "TriggerShape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 2.8)
	col.shape = bs
	col.position = Vector3(0.0, h * 0.5, 0.0)
	area.add_child(col)
	return area


static func _make_starting_room(parent: Node3D, mat_floor: Material, mat_wall: Material, mat_trim: Material, mat_hazard: Material, cid: int, title: String, total_cp: int) -> void:
	var room := Node3D.new()
	room.name = "StartingRoom"
	parent.add_child(room)

	room.add_child(_make_box("RoomFloor", Vector3(0.0, -1.0, 2.0), Vector3(16.0, 2.0, 16.0), mat_floor))
	room.add_child(_make_box("RoomCeiling", Vector3(0.0, 7.2, 2.0), Vector3(16.0, 1.2, 16.0), mat_wall))
	room.add_child(_make_box("BackWall", Vector3(0.0, 3.3, 9.6), Vector3(16.0, 7.2, 1.0), mat_wall))
	room.add_child(_make_box("LeftWall", Vector3(-7.6, 3.3, 2.0), Vector3(1.0, 7.2, 16.0), mat_wall))
	room.add_child(_make_box("RightWall", Vector3(7.6, 3.3, 2.0), Vector3(1.0, 7.2, 16.0), mat_wall))
	room.add_child(_make_box("FrontLeft", Vector3(-6.4, 3.3, -5.6), Vector3(3.4, 7.2, 1.0), mat_wall))
	room.add_child(_make_box("FrontRight", Vector3(6.4, 3.3, -5.6), Vector3(3.4, 7.2, 1.0), mat_wall))
	room.add_child(_make_box("FrontHeader", Vector3(0.0, 6.6, -5.6), Vector3(10.0, 1.2, 1.0), mat_trim))

	var warm_light := OmniLight3D.new()
	warm_light.name = "RoomLamp"
	warm_light.position = Vector3(0.0, 5.8, 2.0)
	warm_light.light_color = Color(1.0, 0.88, 0.72)
	warm_light.light_energy = 1.65
	warm_light.omni_range = 16.0
	room.add_child(warm_light)

	var desk := PropSprite25D.new()
	desk.name = "PropDesk"
	desk.position = Vector3(5.2, 0.0, 3.5)
	desk.frame_paths = ["res://assets/sprites/props/soviet/soviet_desk.png"]
	desk.world_height = 1.35
	room.add_child(desk)

	var tv := PropSprite25D.new()
	tv.name = "PropTV"
	tv.position = Vector3(-5.2, 0.0, 2.8)
	tv.frame_paths = ["res://assets/sprites/props/soviet/soviet_tv.png"]
	tv.world_height = 1.25
	room.add_child(tv)

	var start_gate := _make_gate("StartGate", Vector3(0.0, 0.0, -7.2), 0, total_cp, cid, title, true, false, mat_hazard, mat_wall)
	parent.add_child(start_gate)


static func _assign_owners(node: Node, owner_root: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_root
		if ch.scene_file_path != "":
			continue
		if (
			ch is GrindRail
			or ch is GrappleAnchor
			or ch is PerkPickup
			or ch is KineticEnemy
			or ch is ArenaBarrier
			or ch is ArenaTrigger
			or ch is VoidUpdraft
			or ch is SpeedArrestor
			or ch is PropSprite25D
			or ch is SupportLines
			or ch is BrushGrassPatch
			or ch is SurfacePatch
			or ch is MoodyBush
			or ch is QuickTestMarker
		):
			continue
		_assign_owners(ch, owner_root)


static func create_new_level(
	display_name: String,
	is_course: bool,
	template_idx: int,
	mood_idx: int,
	mat_getter: Callable,
	auto_bg: bool = true,
	bg_style_idx: int = 0
) -> Dictionary:
	var clean_title := display_name.strip_edges().to_upper()
	if clean_title.is_empty():
		clean_title = "CUSTOM LEVEL"
	var slug := sanitize_slug(display_name)
	var existing := load_custom_levels_list()
	var final_slug := slug
	var suffix := 2
	while ResourceLoader.exists("res://scenes/maps/%s.tscn" % final_slug):
		final_slug = "%s_%d" % [slug, suffix]
		suffix += 1

	var scene_path := "res://scenes/maps/%s.tscn" % final_slug
	var cid := _next_course_id(existing) if is_course else 0
	var total_cp := 1 if (is_course and template_idx != 2) else 0

	var root := Node3D.new()
	root.name = final_slug.to_pascal_case() + "Map"

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = _make_env(mood_idx)
	root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.transform = Transform3D(
		Vector3(0.848048, 0.0, -0.529919),
		Vector3(-0.378886, 0.699184, -0.606305),
		Vector3(0.370487, 0.714942, 0.592942),
		Vector3(0.0, 48.0, 0.0)
	)
	var mood_data := LevelAmbiance.get_preset_data(mood_idx)
	sun.light_color = mood_data["sun_color"] as Color
	sun.light_energy = float(mood_data["sun_energy"])
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.8
	sun.directional_shadow_max_distance = 240.0
	sun.directional_shadow_pancake_size = 180.0
	root.add_child(sun)

	var wb := Node3D.new()
	wb.name = "BrutalistWorld"
	wb.set_script(ResourceLoader.load(WORLD_BUILDER_PATH))
	wb.set(&"map_mode", "custom")
	wb.set(&"custom_course_id", cid)
	wb.set(&"custom_course_title", clean_title)
	wb.set(&"custom_total_checkpoints", total_cp)
	wb.set(&"custom_spawn_pos", Vector3(0.0, 0.0, 3.0))
	wb.set(&"custom_spawn_yaw_deg", 0.0)
	wb.set(&"ambiance_preset", mood_idx)
	root.add_child(wb)

	var custom_geo := Node3D.new()
	custom_geo.name = "CustomLevel"
	wb.add_child(custom_geo)

	var m_conc := mat_getter.call("concrete") as Material
	var m_dark := mat_getter.call("dark_concrete") as Material
	var m_light := mat_getter.call("light_concrete") as Material
	var m_wall := mat_getter.call("wallrun") as Material
	var m_bounce := mat_getter.call("bounce") as Material
	var m_haz := mat_getter.call("slide_hazard") as Material
	var m_cp := mat_getter.call("checkpoint") as Material
	var m_fin := mat_getter.call("finish") as Material

	if template_idx == 0:
		_make_starting_room(custom_geo, m_conc, m_dark, m_light, m_haz, cid, clean_title, total_cp)
		custom_geo.add_child(_make_box("StartRunway", Vector3(0.0, -1.5, -34.0), Vector3(14.0, 3.0, 56.0), m_conc))
		var wr0 := _make_box("WallRun", Vector3(-7.8, 4.2, -46.0), Vector3(1.4, 8.0, 26.0), m_wall)
		var wr0_sl := SupportLines.new()
		wr0_sl.name = "SupportLines"
		wr0_sl.line_mode = SupportLines.MODE_WALLRUN
		wr0.add_child(wr0_sl)
		custom_geo.add_child(wr0)

		var bpad := Area3D.new()
		bpad.name = "BouncePad"
		bpad.set_script(ResourceLoader.load(BOUNCE_SCRIPT_PATH))
		bpad.collision_layer = 0
		bpad.collision_mask = 2
		bpad.position = Vector3(0.0, 0.0, -58.0)
		bpad.set(&"launch_direction", Vector3(0.0, 0.62, -0.78).normalized())
		bpad.set(&"base_impulse", 26.0)
		bpad.set(&"preserve_momentum_ratio", 0.82)
		var bp_vis := MeshInstance3D.new()
		bp_vis.name = "VisualPad"
		var bp_bm := BoxMesh.new()
		bp_bm.size = Vector3(7.0, 0.08, 5.5)
		bp_vis.mesh = bp_bm
		bp_vis.material_override = m_bounce
		bp_vis.position = Vector3(0.0, 0.04, 0.0)
		bpad.add_child(bp_vis)
		var bp_col := CollisionShape3D.new()
		bp_col.name = "TriggerShape"
		var bp_bs := BoxShape3D.new()
		bp_bs.size = Vector3(7.6, 1.4, 6.0)
		bp_col.shape = bp_bs
		bp_col.position = Vector3(0.0, 0.65, 0.0)
		bpad.add_child(bp_col)
		custom_geo.add_child(bpad)

		var rail := GrindRail.new()
		rail.name = "StarterRail"
		rail.position = Vector3(0.0, 3.0, -76.0)
		rail.rail_color = Color(0.24, 0.56, 0.58)
		var rc := Curve3D.new()
		rc.bake_interval = 0.45
		rc.add_point(Vector3(0.0, 0.0, 0.0))
		rc.add_point(Vector3(3.5, 0.5, -18.0))
		rc.add_point(Vector3(0.0, 0.0, -36.0))
		rail.curve = GrindRail.smooth_curve_handles(rc, 0.35)
		custom_geo.add_child(rail)

		custom_geo.add_child(_make_box("LandingDeck", Vector3(0.0, -1.5, -138.0), Vector3(18.0, 3.0, 44.0), m_light))
		custom_geo.add_child(_make_gate("Checkpoint1", Vector3(0.0, 0.0, -124.0), 1, total_cp, cid, clean_title, false, false, m_cp, m_dark))
		if is_course:
			custom_geo.add_child(_make_gate("FinishGate", Vector3(0.0, 0.0, -154.0), 99, total_cp, cid, clean_title, false, true, m_fin, m_dark))
	elif template_idx == 1:
		_make_starting_room(custom_geo, m_conc, m_dark, m_light, m_haz, cid, clean_title, total_cp)
		custom_geo.add_child(_make_box("EntryBridge", Vector3(0.0, -1.5, -18.0), Vector3(12.0, 3.0, 24.0), m_conc))
		custom_geo.add_child(_make_box("ArenaFloor", Vector3(0.0, -1.5, -54.0), Vector3(46.0, 3.0, 48.0), m_conc))
		custom_geo.add_child(_make_box("CoverLeft", Vector3(-11.0, 2.5, -50.0), Vector3(4.0, 5.0, 8.0), m_dark))
		custom_geo.add_child(_make_box("CoverRight", Vector3(11.0, 2.5, -58.0), Vector3(4.0, 5.0, 8.0), m_dark))
		var aw_l := _make_box("WallRun", Vector3(-22.2, 5.0, -54.0), Vector3(1.4, 9.0, 30.0), m_wall)
		var aw_l_sl := SupportLines.new()
		aw_l_sl.name = "SupportLines"
		aw_l_sl.line_mode = SupportLines.MODE_WALLRUN
		aw_l.add_child(aw_l_sl)
		custom_geo.add_child(aw_l)
		var aw_r := _make_box("WallRun", Vector3(22.2, 5.0, -54.0), Vector3(1.4, 9.0, 30.0), m_wall)
		var aw_r_sl := SupportLines.new()
		aw_r_sl.name = "SupportLines"
		aw_r_sl.line_mode = SupportLines.MODE_WALLRUN
		aw_r.add_child(aw_r_sl)
		custom_geo.add_child(aw_r)

		var aid := final_slug + "_arena_1"
		var trig := ArenaTrigger.new()
		trig.name = "ArenaTrigger_1"
		trig.position = Vector3(0.0, 0.0, -34.0)
		trig.arena_id = aid
		trig.arena_title = clean_title + " ARENA"
		trig.trigger_size = Vector3(16.0, 12.0, 4.0)
		custom_geo.add_child(trig)

		var bar := ArenaBarrier.new()
		bar.name = "ArenaBarrier_1"
		bar.position = Vector3(0.0, 0.0, -78.0)
		bar.arena_id = aid
		bar.barrier_size = Vector3(14.0, 10.0, 1.4)
		bar.label_text = "CLEAR ARENA TO ADVANCE"
		bar.arena_bounds_center = Vector3(0.0, 0.0, -54.0)
		bar.arena_bounds_size = Vector3(46.0, 26.0, 48.0)
		custom_geo.add_child(bar)

		var p0 := PerkPickup.new()
		p0.name = "WeaponSMG"
		p0.position = Vector3(-6.0, 0.0, -39.0)
		p0.perk_type = 0
		custom_geo.add_child(p0)

		var p1 := PerkPickup.new()
		p1.name = "WeaponShotgun"
		p1.position = Vector3(6.0, 0.0, -39.0)
		p1.perk_type = 2
		custom_geo.add_child(p1)

		var e_specs := [
			[0, Vector3(-12.0, 2.0, -64.0)],
			[0, Vector3(12.0, 2.0, -64.0)],
			[4, Vector3(0.0, 0.0, -70.0)],
			[7, Vector3(0.0, 3.5, -56.0)],
		]
		for ei in range(e_specs.size()):
			var ke := KineticEnemy.new()
			ke.name = "Enemy_%d" % (ei + 1)
			ke.enemy_type = int(e_specs[ei][0])
			ke.position = e_specs[ei][1] as Vector3
			ke.arena_id = aid
			ke.spawn_on_arena_enter = true
			custom_geo.add_child(ke)

		custom_geo.add_child(_make_box("ExitDeck", Vector3(0.0, -1.5, -92.0), Vector3(16.0, 3.0, 28.0), m_light))
		if is_course:
			custom_geo.add_child(_make_gate("FinishGate", Vector3(0.0, 0.0, -100.0), 99, total_cp, cid, clean_title, false, true, m_fin, m_dark))
	else:
		custom_geo.add_child(_make_box("StarterPlatform", Vector3(0.0, -1.5, -12.0), Vector3(40.0, 3.0, 48.0), m_conc))

	if auto_bg:
		var auto_sky := generate_background_skyline(custom_geo, 1, mat_getter, bg_style_idx)
		wb.add_child(auto_sky)

	var player_ps := ResourceLoader.load(PLAYER_SCENE_PATH) as PackedScene
	var player_inst := player_ps.instantiate() as Node3D
	player_inst.name = "Player"
	player_inst.position = Vector3(0.0, 0.0, 3.0)
	root.add_child(player_inst)

	var ghost := Node3D.new()
	ghost.name = "GhostPlayer"
	ghost.set_script(ResourceLoader.load(GHOST_SCRIPT_PATH))
	ghost.set(&"course_id", cid)
	ghost.set(&"player_path", NodePath("../Player"))
	root.add_child(ghost)

	var ka := Node.new()
	ka.name = "KineticAudio"
	ka.set_script(ResourceLoader.load(AUDIO_SCRIPT_PATH))
	ka.set(&"player_path", NodePath("../Player"))
	root.add_child(ka)

	var pfx := CanvasLayer.new()
	pfx.name = "KineticPostFX"
	pfx.set_script(ResourceLoader.load(POSTFX_SCRIPT_PATH))
	pfx.set(&"player_path", NodePath("../Player"))
	root.add_child(pfx)

	var pfx_rect := ColorRect.new()
	pfx_rect.name = "PostFXRect"
	var pmat := ShaderMaterial.new()
	pmat.shader = ResourceLoader.load(POSTFX_SHADER_PATH) as Shader
	pfx_rect.material = pmat
	pfx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	pfx_rect.anchor_right = 1.0
	pfx_rect.anchor_bottom = 1.0
	pfx_rect.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pfx_rect.grow_vertical = Control.GROW_DIRECTION_BOTH
	pfx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pfx.add_child(pfx_rect)

	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HUDLayer"
	hud_layer.layer = 2
	root.add_child(hud_layer)

	var hud_ctrl := Control.new()
	hud_ctrl.name = "KineticHUD"
	hud_ctrl.set_script(ResourceLoader.load(HUD_SCRIPT_PATH))
	hud_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_ctrl.anchor_right = 1.0
	hud_ctrl.anchor_bottom = 1.0
	hud_ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud_ctrl.grow_vertical = Control.GROW_DIRECTION_BOTH
	hud_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_ctrl.set(&"player_path", NodePath("../../Player"))
	hud_layer.add_child(hud_ctrl)

	var pause_layer := CanvasLayer.new()
	pause_layer.name = "PauseMenu"
	pause_layer.layer = 8
	pause_layer.set_script(ResourceLoader.load(PAUSE_SCRIPT_PATH))
	pause_layer.set(&"player_path", NodePath("../Player"))
	root.add_child(pause_layer)

	var con_layer := CanvasLayer.new()
	con_layer.name = "DevConsole"
	con_layer.layer = 10
	con_layer.set_script(ResourceLoader.load(CONSOLE_SCRIPT_PATH))
	con_layer.set(&"player_path", NodePath("../Player"))
	root.add_child(con_layer)

	_assign_owners(root, root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/maps"))

	var packed := PackedScene.new()
	var perr := packed.pack(root)
	root.free()
	if perr != OK:
		return {"ok": false, "error": "Failed to pack scene (%d)" % perr}
	var serr := ResourceSaver.save(packed, scene_path)
	if serr != OK:
		return {"ok": false, "error": "Failed to save scene (%d)" % serr}

	var entry: Dictionary = {
		"id": final_slug,
		"course_id": cid,
		"name": clean_title,
		"location_title": clean_title,
		"sector_tag": "",
		"subtitle": "",
		"scene": scene_path,
		"is_course": is_course,
	}
	existing.append(entry)
	_save_custom_levels_list(existing)

	return {"ok": true, "scene": scene_path, "entry": entry}
