@tool
extends EditorPlugin


const GRID_SHADER_PATH := "res://shaders/brutalist_grid.gdshader"
const BOUNCE_PAD_SCRIPT_PATH := "res://scripts/bounce_pad.gd"
const CHECKPOINT_SCRIPT_PATH := "res://scripts/checkpoint_gate.gd"
const BAKED_SCENE_PATH := "res://scenes/baked_world.tscn"
const MAIN_SCENE_PATH := "res://scenes/main.tscn"

var _dock: Control
var _snap_opt: OptionButton
var _size_x: SpinBox
var _size_y: SpinBox
var _size_z: SpinBox
var _sel_label: Label
var _status_label: Label
var _mat_cache: Dictionary = {}


func _enter_tree() -> void:
	_build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	var sel := EditorInterface.get_selection()
	if sel != null and not sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.connect(_on_selection_changed)
	_on_selection_changed()


func _exit_tree() -> void:
	var sel := EditorInterface.get_selection()
	if sel != null and sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.disconnect(_on_selection_changed)
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null


func _build_dock() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Brutal Editor"
	scroll.custom_minimum_size = Vector2(245.0, 320.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dock = scroll

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override(&"separation", 8)
	scroll.add_child(vbox)

	var title := Label.new()
	title.text = "BRUTAL LEVEL EDITOR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var scene_row := HBoxContainer.new()
	vbox.add_child(scene_row)
	var btn_baked := Button.new()
	btn_baked.text = "Open Baked"
	btn_baked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_baked.pressed.connect(_open_scene.bind(BAKED_SCENE_PATH))
	scene_row.add_child(btn_baked)

	var btn_main := Button.new()
	btn_main.text = "Open Main"
	btn_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_main.pressed.connect(_open_scene.bind(MAIN_SCENE_PATH))
	scene_row.add_child(btn_main)

	var snap_row := HBoxContainer.new()
	vbox.add_child(snap_row)
	var snap_lbl := Label.new()
	snap_lbl.text = "Grid Snap:"
	snap_row.add_child(snap_lbl)
	_snap_opt = OptionButton.new()
	_snap_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_snap_opt.add_item("Off", 0)
	_snap_opt.add_item("0.5 m", 1)
	_snap_opt.add_item("1.0 m", 2)
	_snap_opt.add_item("2.0 m", 3)
	_snap_opt.add_item("4.0 m", 4)
	_snap_opt.selected = 2
	snap_row.add_child(_snap_opt)

	vbox.add_child(HSeparator.new())
	var sec_geo := Label.new()
	sec_geo.text = "SPAWN GEOMETRY (IN FRONT OF CAM)"
	vbox.add_child(sec_geo)

	var geo_grid := GridContainer.new()
	geo_grid.columns = 2
	vbox.add_child(geo_grid)
	_add_btn(geo_grid, "Concrete Block", _spawn_block.bind("concrete", Vector3(12.0, 3.0, 12.0), "Block"))
	_add_btn(geo_grid, "Light Block", _spawn_block.bind("light_concrete", Vector3(12.0, 3.0, 12.0), "Block"))
	_add_btn(geo_grid, "Dark Block", _spawn_block.bind("dark_concrete", Vector3(8.0, 12.0, 8.0), "Block"))
	_add_btn(geo_grid, "Wall-Run Slab", _spawn_block.bind("wallrun", Vector3(1.4, 8.0, 20.0), "WallRun"))
	_add_btn(geo_grid, "Downhill Ramp", _spawn_ramp)
	_add_btn(geo_grid, "Slide Gate", _spawn_slide_gate)

	vbox.add_child(HSeparator.new())
	var sec_gp := Label.new()
	sec_gp.text = "SPAWN GAMEPLAY ELEMENTS"
	vbox.add_child(sec_gp)

	var gp_grid := GridContainer.new()
	gp_grid.columns = 2
	vbox.add_child(gp_grid)
	_add_btn(gp_grid, "Bounce Pad", _spawn_bounce_pad)
	_add_btn(gp_grid, "Grind Rail", _spawn_grind_rail)
	_add_btn(gp_grid, "Grapple Anchor", _spawn_grapple_anchor)
	_add_btn(gp_grid, "Checkpoint Gate", _spawn_checkpoint)
	_add_btn(gp_grid, "3D Sign", _spawn_sign)

	vbox.add_child(HSeparator.new())
	var sec_perks := Label.new()
	sec_perks.text = "SPAWN PERK PICKUPS"
	vbox.add_child(sec_perks)

	var perk_grid := GridContainer.new()
	perk_grid.columns = 2
	vbox.add_child(perk_grid)
	_add_btn(perk_grid, "Pull Grapple", _spawn_perk.bind(0))
	_add_btn(perk_grid, "Side Dash", _spawn_perk.bind(1))
	_add_btn(perk_grid, "Great Stomp", _spawn_perk.bind(2))
	_add_btn(perk_grid, "Acceleration", _spawn_perk.bind(3))
	_add_btn(perk_grid, "Repulsion Blast", _spawn_perk.bind(4))
	_add_btn(perk_grid, "Vel Converter", _spawn_perk.bind(5))
	_add_btn(perk_grid, "Spatial Echo", _spawn_perk.bind(6))
	_add_btn(perk_grid, "Kinetic Ricochet", _spawn_perk.bind(7))
	_add_btn(perk_grid, "Concrete Conjure", _spawn_perk.bind(8))

	vbox.add_child(HSeparator.new())
	var sec_combat := Label.new()
	sec_combat.text = "SPAWN ENEMIES & BARRIERS"
	vbox.add_child(sec_combat)

	var combat_grid := GridContainer.new()
	combat_grid.columns = 2
	vbox.add_child(combat_grid)
	_add_btn(combat_grid, "Striker", _spawn_enemy.bind(0))
	_add_btn(combat_grid, "Rail Sniper", _spawn_enemy.bind(1))
	_add_btn(combat_grid, "Sweeper", _spawn_enemy.bind(2))
	_add_btn(combat_grid, "Arena Barrier", _spawn_arena_barrier)

	vbox.add_child(HSeparator.new())
	var sec_mod := Label.new()
	sec_mod.text = "EDIT SELECTED BOX (MESH + COLLIDER)"
	vbox.add_child(sec_mod)

	_sel_label = Label.new()
	_sel_label.text = "Selected: None"
	_sel_label.clip_text = true
	vbox.add_child(_sel_label)

	var sz_row := HBoxContainer.new()
	vbox.add_child(sz_row)
	_size_x = _make_size_spin("X", 12.0)
	_size_y = _make_size_spin("Y", 3.0)
	_size_z = _make_size_spin("Z", 12.0)
	sz_row.add_child(_size_x)
	sz_row.add_child(_size_y)
	sz_row.add_child(_size_z)

	var apply_sz_btn := Button.new()
	apply_sz_btn.text = "Apply Synced Box Size"
	apply_sz_btn.pressed.connect(_apply_selected_box_size)
	vbox.add_child(apply_sz_btn)

	vbox.add_child(HSeparator.new())
	var sec_mat := Label.new()
	sec_mat.text = "SWAP MATERIAL ON SELECTED"
	vbox.add_child(sec_mat)

	var mat_grid := GridContainer.new()
	mat_grid.columns = 2
	vbox.add_child(mat_grid)
	_add_btn(mat_grid, "Concrete", _apply_material_to_selected.bind("concrete"))
	_add_btn(mat_grid, "Light", _apply_material_to_selected.bind("light_concrete"))
	_add_btn(mat_grid, "Dark", _apply_material_to_selected.bind("dark_concrete"))
	_add_btn(mat_grid, "WallRun", _apply_material_to_selected.bind("wallrun"))
	_add_btn(mat_grid, "Bounce", _apply_material_to_selected.bind("bounce"))
	_add_btn(mat_grid, "Hazard", _apply_material_to_selected.bind("slide_hazard"))
	_add_btn(mat_grid, "Checkpoint", _apply_material_to_selected.bind("checkpoint"))
	_add_btn(mat_grid, "Finish", _apply_material_to_selected.bind("finish"))

	vbox.add_child(HSeparator.new())
	var sec_xf := Label.new()
	sec_xf.text = "QUICK TRANSFORM"
	vbox.add_child(sec_xf)

	var xf_grid := GridContainer.new()
	xf_grid.columns = 2
	vbox.add_child(xf_grid)
	_add_btn(xf_grid, "Snap Pos", _snap_selected_pos)
	_add_btn(xf_grid, "Rot Y -45°", _rotate_selected_y.bind(-45.0))
	_add_btn(xf_grid, "Rot Y +45°", _rotate_selected_y.bind(45.0))
	_add_btn(xf_grid, "Rot Y +90°", _rotate_selected_y.bind(90.0))
	_add_btn(xf_grid, "Dup +12m Fwd", _duplicate_selected_forward)
	_add_btn(xf_grid, "Drop Y = 0", _drop_selected_to_zero)

	_status_label = Label.new()
	_status_label.text = "Ready."
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_label)


func _add_btn(parent: Control, caption: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _make_size_spin(prefix: String, default_val: float) -> SpinBox:
	var sb := SpinBox.new()
	sb.prefix = prefix + ":"
	sb.min_value = 0.1
	sb.max_value = 400.0
	sb.step = 0.5
	sb.value = default_val
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sb


func _open_scene(path: String) -> void:
	if ResourceLoader.exists(path):
		EditorInterface.open_scene_from_path(path)
		_set_status("Opened " + path)
	else:
		_set_status("Scene not found: " + path + " (Click Bake first!)")


func _get_snap_step() -> float:
	if _snap_opt == null:
		return 1.0
	match _snap_opt.selected:
		1:
			return 0.5
		2:
			return 1.0
		3:
			return 2.0
		4:
			return 4.0
		_:
			return 0.0


func _snap_vec3(v: Vector3) -> Vector3:
	var step := _get_snap_step()
	if step <= 0.0:
		return v
	return Vector3(snappedf(v.x, step), snappedf(v.y, step), snappedf(v.z, step))


func _get_spawn_parent(scene_root: Node) -> Node:
	var sel := EditorInterface.get_selection()
	if sel != null:
		var nodes := sel.get_selected_nodes()
		if not nodes.is_empty():
			var first := nodes[0]
			if first == scene_root:
				return scene_root
			if first is Node3D and not (first is StaticBody3D or first is Area3D or first is MeshInstance3D or first is GrindRail or first is GrappleAnchor or first is PerkPickup):
				return first
			if first.get_parent() != null and first.get_parent() is Node3D:
				return first.get_parent()
	var course_node := scene_root.get_node_or_null("Course1")
	if course_node != null:
		return course_node
	return scene_root


func _get_spawn_pos() -> Vector3:
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null:
			var raw_pos := cam.global_position + (-cam.global_basis.z) * 14.0
			return _snap_vec3(raw_pos)
	return Vector3.ZERO


func _get_cam_yaw_snapped() -> float:
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null:
			var f := -cam.global_basis.z
			var yaw := rad_to_deg(atan2(-f.x, -f.z))
			return snappedf(yaw, 45.0)
	return 0.0


func _get_material(key: String) -> Material:
	if _mat_cache.has(key) and is_instance_valid(_mat_cache[key]):
		return _mat_cache[key]
	var path := "res://materials/%s.tres" % key
	if ResourceLoader.exists(path):
		var loaded := ResourceLoader.load(path) as Material
		if loaded != null:
			_mat_cache[key] = loaded
			return loaded
	var sh := ResourceLoader.load(GRID_SHADER_PATH) as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	match key:
		"dark_concrete":
			sm.set_shader_parameter(&"base_color", Color(0.20, 0.21, 0.24))
			sm.set_shader_parameter(&"surface_mode", 0)
		"light_concrete":
			sm.set_shader_parameter(&"base_color", Color(0.64, 0.64, 0.66))
			sm.set_shader_parameter(&"surface_mode", 0)
		"wallrun":
			sm.set_shader_parameter(&"base_color", Color(0.28, 0.25, 0.23))
			sm.set_shader_parameter(&"accent_color", Color(0.95, 0.56, 0.14))
			sm.set_shader_parameter(&"surface_mode", 1)
		"bounce":
			sm.set_shader_parameter(&"base_color", Color(0.10, 0.24, 0.30))
			sm.set_shader_parameter(&"accent_color", Color(0.15, 0.90, 1.0))
			sm.set_shader_parameter(&"surface_mode", 2)
		"slide_hazard":
			sm.set_shader_parameter(&"base_color", Color(0.24, 0.18, 0.18))
			sm.set_shader_parameter(&"accent_color", Color(0.95, 0.25, 0.20))
			sm.set_shader_parameter(&"surface_mode", 3)
		"checkpoint":
			sm.set_shader_parameter(&"base_color", Color(0.25, 0.28, 0.32))
			sm.set_shader_parameter(&"accent_color", Color(0.24, 0.88, 1.0))
			sm.set_shader_parameter(&"surface_mode", 4)
		"finish":
			sm.set_shader_parameter(&"base_color", Color(0.32, 0.30, 0.24))
			sm.set_shader_parameter(&"accent_color", Color(1.0, 0.82, 0.30))
			sm.set_shader_parameter(&"surface_mode", 4)
		_:
			sm.set_shader_parameter(&"base_color", Color(0.47, 0.48, 0.51))
			sm.set_shader_parameter(&"surface_mode", 0)
	_mat_cache[key] = sm
	return sm


func _assign_owners_for_undo(node: Node, owner_root: Node) -> void:
	node.owner = owner_root
	if node is GrindRail or node is GrappleAnchor or node is PerkPickup or node is KineticEnemy or node is ArenaBarrier or node is SpeedArrestor:
		return
	for child in node.get_children():
		_assign_owners_for_undo(child, owner_root)


func _commit_spawn(node: Node3D, action_name: String) -> void:
	var scene_root := EditorInterface.get_edited_scene_root()
	if scene_root == null:
		_set_status("Open a 3D scene (e.g. baked_world.tscn) first!")
		node.queue_free()
		return
	var parent := _get_spawn_parent(scene_root)
	var world_pos := _get_spawn_pos()
	if parent is Node3D:
		node.position = (parent as Node3D).to_local(world_pos)
	else:
		node.position = world_pos

	var ur := get_undo_redo()
	ur.create_action(action_name)
	ur.add_do_method(parent, &"add_child", node, true)
	ur.add_do_method(self, &"_assign_owners_for_undo", node, scene_root)
	ur.add_do_reference(node)
	ur.add_undo_method(parent, &"remove_child", node)
	ur.commit_action()

	var sel := EditorInterface.get_selection()
	if sel != null:
		sel.clear()
		sel.add_node(node)
	_set_status("Spawned %s at (%.1f, %.1f, %.1f)" % [node.name, world_pos.x, world_pos.y, world_pos.z])


func _make_static_box(node_name: String, size: Vector3, mat_key: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _get_material(mat_key)
	body.add_child(mi)

	var col := CollisionShape3D.new()
	col.name = "Collider"
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	return body


func _spawn_block(mat_key: String, size: Vector3, node_name: String) -> void:
	var body := _make_static_box(node_name, size, mat_key)
	body.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(body, "Spawn " + node_name)


func _spawn_ramp() -> void:
	var body := _make_static_box("Ramp", Vector3(12.0, 2.0, 28.0), "light_concrete")
	body.rotation_degrees = Vector3(-24.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(body, "Spawn Downhill Ramp")


func _spawn_slide_gate() -> void:
	var gate := Node3D.new()
	gate.name = "SlideGate"
	gate.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var width := 10.0
	var clear_h := 1.34
	var header_h := 2.4
	var pillar_h := clear_h + header_h
	var lp := _make_static_box("LeftPillar", Vector3(1.1, pillar_h, 1.5), "dark_concrete")
	lp.position = Vector3(-width * 0.5 - 0.62, pillar_h * 0.5, 0.0)
	gate.add_child(lp)
	var rp := _make_static_box("RightPillar", Vector3(1.1, pillar_h, 1.5), "dark_concrete")
	rp.position = Vector3(width * 0.5 + 0.62, pillar_h * 0.5, 0.0)
	gate.add_child(rp)
	var hdr := _make_static_box("HazardHeader", Vector3(width + 0.14, header_h, 1.3), "slide_hazard")
	hdr.position = Vector3(0.0, clear_h + header_h * 0.5, 0.0)
	gate.add_child(hdr)
	_commit_spawn(gate, "Spawn Slide Gate")


func _spawn_bounce_pad() -> void:
	var area := Area3D.new()
	area.name = "BouncePad"
	area.set_script(ResourceLoader.load(BOUNCE_PAD_SCRIPT_PATH))
	area.collision_layer = 0
	area.collision_mask = 2
	area.set(&"launch_direction", Vector3(0.0, 0.65, -0.76).normalized())
	area.set(&"base_impulse", 26.0)
	area.set(&"preserve_momentum_ratio", 0.85)

	var vis := MeshInstance3D.new()
	vis.name = "VisualPad"
	var bm := BoxMesh.new()
	bm.size = Vector3(7.0, 0.06, 5.5)
	vis.mesh = bm
	vis.material_override = _get_material("bounce")
	vis.position = Vector3(0.0, 0.045, 0.0)
	area.add_child(vis)

	var col := CollisionShape3D.new()
	col.name = "TriggerShape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(7.8, 1.45, 6.2)
	col.shape = bs
	col.position = Vector3(0.0, 0.65, 0.0)
	area.add_child(col)

	_commit_spawn(area, "Spawn Bounce Pad")


func _spawn_grind_rail() -> void:
	var rail := GrindRail.new()
	rail.name = "GrindRail"
	rail.rail_color = Color(0.18, 0.94, 1.0)
	var c := Curve3D.new()
	c.add_point(Vector3(0.0, 0.0, 0.0))
	c.add_point(Vector3(0.0, 0.0, -16.0))
	c.add_point(Vector3(6.0, 0.0, -32.0))
	rail.curve = c
	rail.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(rail, "Spawn Grind Rail")


func _spawn_grapple_anchor() -> void:
	var anchor := GrappleAnchor.new()
	anchor.name = "GrappleAnchor"
	anchor.anchor_scale = 1.3
	_commit_spawn(anchor, "Spawn Grapple Anchor")


func _spawn_checkpoint() -> void:
	var area := Area3D.new()
	area.name = "CheckpointGate"
	area.set_script(ResourceLoader.load(CHECKPOINT_SCRIPT_PATH))
	area.collision_layer = 0
	area.collision_mask = 2
	var yaw := _get_cam_yaw_snapped()
	area.rotation_degrees = Vector3(0.0, yaw, 0.0)
	area.set(&"checkpoint_index", 1)
	area.set(&"total_checkpoints", 2)
	area.set(&"course_id", 1)
	area.set(&"course_title", "COURSE 1")
	area.set(&"respawn_offset", Vector3(0.0, 1.4, 1.5))
	area.set(&"respawn_yaw_deg", yaw)

	var w := 14.0
	var h := 11.0
	var lp := _make_static_box("LeftPillar", Vector3(1.3, h, 1.55), "checkpoint")
	lp.position = Vector3(-w * 0.5 - 0.68, h * 0.5, 0.0)
	area.add_child(lp)
	var rp := _make_static_box("RightPillar", Vector3(1.3, h, 1.55), "checkpoint")
	rp.position = Vector3(w * 0.5 + 0.68, h * 0.5, 0.0)
	area.add_child(rp)
	var lt := _make_static_box("Lintel", Vector3(w + 2.7, 1.3, 1.38), "checkpoint")
	lt.position = Vector3(0.0, h + 0.67, 0.0)
	area.add_child(lt)

	var col := CollisionShape3D.new()
	col.name = "TriggerShape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 3.0)
	col.shape = bs
	col.position = Vector3(0.0, h * 0.5, 0.0)
	area.add_child(col)

	_commit_spawn(area, "Spawn Checkpoint Gate")


func _spawn_sign() -> void:
	var lbl := Label3D.new()
	lbl.name = "Sign"
	lbl.text = "NEW SECTION"
	lbl.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	lbl.font_size = 28
	lbl.pixel_size = 0.011
	lbl.modulate = Color(0.95, 0.96, 0.98, 0.96)
	lbl.outline_modulate = Color(0.05, 0.06, 0.08, 0.92)
	lbl.outline_size = 10
	lbl.double_sided = true
	_commit_spawn(lbl, "Spawn 3D Sign")


func _spawn_perk(perk_type: int) -> void:
	var pickup := PerkPickup.new()
	pickup.name = "PerkPickup_" + str(perk_type)
	pickup.perk_type = perk_type
	pickup.respawn_time = 4.0
	_commit_spawn(pickup, "Spawn Perk Pickup")


func _spawn_enemy(enemy_type: int) -> void:
	var enemy := KineticEnemy.new()
	enemy.name = "KineticEnemy_" + str(enemy_type)
	enemy.enemy_type = enemy_type
	_commit_spawn(enemy, "Spawn Kinetic Enemy")


func _spawn_arena_barrier() -> void:
	var b := ArenaBarrier.new()
	b.name = "ArenaBarrier"
	b.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(b, "Spawn Arena Barrier")


func _on_selection_changed() -> void:
	if _sel_label == null:
		return
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		_sel_label.text = "Selected: None"
		return
	var first := nodes[0]
	_sel_label.text = "Selected: %s (%d)" % [first.name, nodes.size()]
	var pair := _find_box_mesh_and_shape(first)
	if pair["mesh"] != null:
		var bm := pair["mesh"] as BoxMesh
		_size_x.value = bm.size.x
		_size_y.value = bm.size.y
		_size_z.value = bm.size.z


func _find_box_mesh_and_shape(node: Node) -> Dictionary:
	var found_mesh: BoxMesh = null
	var found_shape: BoxShape3D = null
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is BoxMesh:
		found_mesh = (node as MeshInstance3D).mesh as BoxMesh
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh and found_mesh == null:
			found_mesh = (child as MeshInstance3D).mesh as BoxMesh
		elif child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D and found_shape == null:
			found_shape = (child as CollisionShape3D).shape as BoxShape3D
	return {"mesh": found_mesh, "shape": found_shape}


func _apply_selected_box_size() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		_set_status("Select a Block, WallRun, or Ramp first.")
		return
	var new_sz := Vector3(_size_x.value, _size_y.value, _size_z.value)
	var ur := get_undo_redo()
	ur.create_action("Resize Brutal Box")
	var count := 0
	for n in nodes:
		var pair := _find_box_mesh_and_shape(n)
		if pair["mesh"] != null:
			var bm := pair["mesh"] as BoxMesh
			ur.add_do_property(bm, &"size", new_sz)
			ur.add_undo_property(bm, &"size", bm.size)
			count += 1
		if pair["shape"] != null:
			var bs := pair["shape"] as BoxShape3D
			ur.add_do_property(bs, &"size", new_sz)
			ur.add_undo_property(bs, &"size", bs.size)
	ur.commit_action()
	_set_status("Resized %d box(es) to (%.1f, %.1f, %.1f)" % [count, new_sz.x, new_sz.y, new_sz.z])


func _apply_material_to_selected(mat_key: String) -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		_set_status("Select one or more meshes/blocks first.")
		return
	var mat := _get_material(mat_key)
	var ur := get_undo_redo()
	ur.create_action("Swap Material: " + mat_key)
	var count := 0
	for n in nodes:
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			ur.add_do_property(mi, &"material_override", mat)
			ur.add_undo_property(mi, &"material_override", mi.material_override)
			count += 1
		for child in n.get_children():
			if child is MeshInstance3D:
				var cmi := child as MeshInstance3D
				ur.add_do_property(cmi, &"material_override", mat)
				ur.add_undo_property(cmi, &"material_override", cmi.material_override)
				count += 1
	ur.commit_action()
	_set_status("Applied '%s' to %d mesh(es)." % [mat_key, count])


func _snap_selected_pos() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Snap Selected to Grid")
	for n in nodes:
		if n is Node3D:
			var n3 := n as Node3D
			var snapped := _snap_vec3(n3.position)
			ur.add_do_property(n3, &"position", snapped)
			ur.add_undo_property(n3, &"position", n3.position)
	ur.commit_action()
	_set_status("Snapped %d node(s) to grid." % nodes.size())


func _rotate_selected_y(delta_deg: float) -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Rotate Selected Y")
	for n in nodes:
		if n is Node3D:
			var n3 := n as Node3D
			var target_rot := n3.rotation_degrees + Vector3(0.0, delta_deg, 0.0)
			ur.add_do_property(n3, &"rotation_degrees", target_rot)
			ur.add_undo_property(n3, &"rotation_degrees", n3.rotation_degrees)
	ur.commit_action()
	_set_status("Rotated %d node(s) by %.0f°." % [nodes.size(), delta_deg])


func _duplicate_selected_forward() -> void:
	var scene_root := EditorInterface.get_edited_scene_root()
	var sel := EditorInterface.get_selection()
	if scene_root == null or sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Duplicate Forward +12m")
	var spawned: Array[Node] = []
	for n in nodes:
		if n is Node3D and n.get_parent() != null:
			var src := n as Node3D
			var dup := src.duplicate() as Node3D
			var fwd := -src.basis.z
			fwd.y = 0.0
			if fwd.length_squared() < 0.001:
				fwd = Vector3.FORWARD
			else:
				fwd = fwd.normalized()
			dup.position = _snap_vec3(src.position + fwd * 12.0)
			var parent := src.get_parent()
			ur.add_do_method(parent, &"add_child", dup, true)
			ur.add_do_method(self, &"_assign_owners_for_undo", dup, scene_root)
			ur.add_do_reference(dup)
			ur.add_undo_method(parent, &"remove_child", dup)
			spawned.append(dup)
	ur.commit_action()
	if not spawned.is_empty():
		sel.clear()
		for s in spawned:
			sel.add_node(s)
		_set_status("Duplicated %d node(s) +12m forward." % spawned.size())


func _drop_selected_to_zero() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Drop Selected to Y=0")
	for n in nodes:
		if n is Node3D:
			var n3 := n as Node3D
			var target := Vector3(n3.position.x, 0.0, n3.position.z)
			ur.add_do_property(n3, &"position", target)
			ur.add_undo_property(n3, &"position", n3.position)
	ur.commit_action()
	_set_status("Aligned %d node(s) to Y = 0." % nodes.size())


func _set_status(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg
