@tool
extends EditorPlugin


const GIZMO_PLUGIN_SCRIPT := preload("res://addons/brutal_level_editor/brutal_gizmos.gd")
const LEVEL_CREATOR_SCRIPT := preload("res://addons/brutal_level_editor/level_creator.gd")
const BRUSH_HELPER_SCRIPT := preload("res://addons/brutal_level_editor/brutal_brushes.gd")
const GRID_SHADER_PATH := "res://shaders/brutalist_grid.gdshader"
const BOUNCE_PAD_SCRIPT_PATH := "res://scripts/bounce_pad.gd"
const CHECKPOINT_SCRIPT_PATH := "res://scripts/checkpoint_gate.gd"
const QUICK_TEST_CFG_PATH := "user://editor_quick_test.cfg"

const BUILTIN_MAPS: Array[Dictionary] = [
	{"id": "tutorial", "name": "Tutorial", "scene": "res://scenes/maps/tutorial.tscn", "baked": ""},
	{"id": "course1", "name": "Course 1", "scene": "res://scenes/maps/course_1.tscn", "baked": "res://scenes/baked/baked_course1.tscn"},
	{"id": "course2", "name": "Course 2", "scene": "res://scenes/maps/course_2.tscn", "baked": "res://scenes/baked/baked_course2.tscn"},
	{"id": "course3", "name": "Course 3", "scene": "res://scenes/maps/course_3.tscn", "baked": "res://scenes/baked/baked_course3.tscn"},
	{"id": "sandbox", "name": "Sandbox", "scene": "res://scenes/maps/sandbox.tscn", "baked": "res://scenes/baked/baked_sandbox.tscn"},
	{"id": "all", "name": "Main (All)", "scene": "res://scenes/main.tscn", "baked": "res://scenes/baked/baked_all.tscn"},
]

const ENEMY_NAMES: Array[String] = [
	"0: Shock Wraith",
	"1: Laser Monolith",
	"2: Swarm Hive",
	"3: Seeker Bomb",
	"4: Aegis Pylon",
	"5: Phase Stalker",
	"6: Swarm Mite",
	"7: Hollow Orb",
	"8: Cinder Skull",
]

const PERK_NAMES: Array[String] = [
	"0: SMG (Pull Grapple)",
	"1: Sniper (Side Dash)",
	"2: Shotgun (Great Stomp)",
	"3: Rocket (Acceleration)",
	"4: Double Barrel (Repulsion)",
	"5: Grav Orb (Vel Convert)",
	"6: Needler (Spatial Echo)",
	"7: Orbital (Ricochet)",
	"8: Railgun (Concrete)",
]

const SOVIET_PROP_LIST: Array[Dictionary] = [
	{"label": "Wardrobe", "path": "res://assets/sprites/props/soviet/soviet_wardrobe.png", "h": 2.45},
	{"label": "Sofa", "path": "res://assets/sprites/props/soviet/soviet_sofa.png", "h": 1.45},
	{"label": "Armchair", "path": "res://assets/sprites/props/soviet/soviet_armchair.png", "h": 1.35},
	{"label": "TV", "path": "res://assets/sprites/props/soviet/soviet_tv.png", "h": 1.25},
	{"label": "Desk", "path": "res://assets/sprites/props/soviet/soviet_desk.png", "h": 1.35},
	{"label": "Chair", "path": "res://assets/sprites/props/soviet/soviet_chair.png", "h": 1.18},
	{"label": "Bed", "path": "res://assets/sprites/props/soviet/soviet_bed.png", "h": 1.40},
	{"label": "Fridge", "path": "res://assets/sprites/props/soviet/soviet_fridge.png", "h": 2.15},
	{"label": "Radiator", "path": "res://assets/sprites/props/soviet/soviet_radiator.png", "h": 1.05},
	{"label": "Locker", "path": "res://assets/sprites/props/soviet/soviet_locker.png", "h": 2.25},
	{"label": "Radio Table", "path": "res://assets/sprites/props/soviet/soviet_radio_table.png", "h": 1.35},
	{"label": "Ficus", "path": "res://assets/sprites/props/soviet/soviet_ficus.png", "h": 1.65},
	{"label": "Dead Tree (2.5D)", "path": "res://assets/sprites/props/tre2/tre2a0.png", "h": 5.8},
	{"label": "Twisted Tree (2.5D)", "path": "res://assets/sprites/props/smit/smita0.png", "h": 5.2},
	{"label": "Pine Tree (2.5D)", "path": "res://assets/sprites/props/tre1/tre1a0.png", "h": 4.6},
]

const PROP_3D_LIST: Array[Dictionary] = [
	{"label": "Hanging Industrial Lamp (+Line)", "path": "res://assets/models/props/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf", "scale": 1.5, "line_y": 0.55, "foliage": false},
	{"label": "Industrial Wall Lamp", "path": "res://assets/models/props/industrial_wall_lamp/industrial_wall_lamp_1k.gltf", "scale": 1.25, "line_y": -1.0, "foliage": false},
	{"label": "Sectioned Ladder", "path": "res://assets/models/props/ladder_sectioned_01/ladder_sectioned_01_1k.gltf", "scale": 1.0, "line_y": -1.0, "foliage": false},
	{"label": "Electric Cables", "path": "res://assets/models/props/modular_electric_cables/modular_electric_cables_1k.gltf", "scale": 1.2, "line_y": -1.0, "foliage": false},
	{"label": "Roller-Shutter Door", "path": "res://assets/models/props/rollershutter_door/rollershutter_door_1k.gltf", "scale": 1.0, "line_y": -1.0, "foliage": false},
	{"label": "Roller-Shutter Window 1", "path": "res://assets/models/props/rollershutter_window_01/rollershutter_window_01_1k.gltf", "scale": 1.1, "line_y": -1.0, "foliage": false},
	{"label": "Roller-Shutter Window 2", "path": "res://assets/models/props/rollershutter_window_02/rollershutter_window_02_1k.gltf", "scale": 1.1, "line_y": -1.0, "foliage": false},
	{"label": "Shrub 02 (3D)", "path": "res://assets/models/foliage/shrub_02/shrub_02_1k.gltf", "scale": 1.15, "line_y": -1.0, "foliage": true},
	{"label": "Shrub 03 (3D)", "path": "res://assets/models/foliage/shrub_03/shrub_03_1k.gltf", "scale": 4.4, "line_y": -1.0, "foliage": true},
	{"label": "Shrub 04 (3D)", "path": "res://assets/models/foliage/shrub_04/shrub_04_1k.gltf", "scale": 3.8, "line_y": -1.0, "foliage": true},
	{"label": "Fern (3D)", "path": "res://assets/models/foliage/fern_02/fern_02_1k.gltf", "scale": 2.0, "line_y": -1.0, "foliage": true},
	{"label": "Wild Grass (3D)", "path": "res://assets/models/foliage/grass_medium_02/grass_medium_02_1k.gltf", "scale": 1.75, "line_y": -1.0, "foliage": true},
	{"label": "Weed Plant (3D)", "path": "res://assets/models/foliage/weed_plant_02/weed_plant_02_1k.gltf", "scale": 1.55, "line_y": -1.0, "foliage": true},
]

const BRUSH_OFF := 0
const BRUSH_GRASS := 1
const BRUSH_MOSS := 2
const BRUSH_DESTROYED := 3
const BRUSH_BUSH := 4
const BRUSH_ERASE := 5
const BRUSH_NAMES: Array[String] = ["Off (Select)", "Grass", "Moss", "Destroyed Concrete", "Bushes", "Erase"]
const BRUSH_COLORS: Array[Color] = [
	Color(0.7, 0.7, 0.7),
	Color(0.32, 0.82, 0.28),
	Color(0.42, 0.68, 0.34),
	Color(0.88, 0.64, 0.34),
	Color(0.24, 0.62, 0.36),
	Color(0.95, 0.28, 0.24),
]

var _gizmo_plugin: EditorNode3DGizmoPlugin
var _dock: Control
var _tabs: TabContainer
var _status_label: Label
var _sel_label: Label
var _ruler_label: Label
var _override_label: Label
var _rail_info_label: Label

var _map_opt: OptionButton
var _ambiance_opt: OptionButton
var _bg_style_opt: OptionButton
var _bg_density_opt: OptionButton
var _test_speed_opt: OptionButton
var _test_perk_opt: OptionButton
var _snap_opt: OptionButton
var _place_mode_opt: OptionButton
var _spawn_replace_chk: CheckBox
var _enemy_opt: OptionButton
var _perk_opt: OptionButton
var _soviet_opt: OptionButton
var _prop3d_opt: OptionButton

var _size_x: SpinBox
var _size_y: SpinBox
var _size_z: SpinBox
var _extrude_step: SpinBox
var _array_count: SpinBox
var _array_step: SpinBox
var _array_dir_opt: OptionButton

var _rail_tension: SpinBox
var _rail_lock_ends_chk: CheckBox
var _rail_variant_opt: OptionButton
var _rail_radius_spin: SpinBox
var _rail_grab_spin: SpinBox

var _bp_impulse: SpinBox
var _bp_pitch: SpinBox
var _bp_yaw: SpinBox
var _bp_preserve: SpinBox

var _cp_idx: SpinBox
var _cp_total: SpinBox
var _cp_cid: SpinBox

var _ke_type_opt: OptionButton
var _ke_arena_edit: LineEdit
var _ke_patrol: SpinBox
var _ke_wave: SpinBox

var _pp_type_opt: OptionButton
var _pp_respawn: SpinBox

var _new_lvl_dialog: ConfirmationDialog
var _new_lvl_name: LineEdit
var _new_lvl_course_chk: CheckBox
var _new_lvl_tpl_opt: OptionButton
var _new_lvl_mood_opt: OptionButton
var _new_lvl_bg_style_opt: OptionButton
var _new_lvl_bg_chk: CheckBox
var _clear_ovr_dialog: ConfirmationDialog
var _delete_lvl_dialog: ConfirmationDialog
var _info_dialog: AcceptDialog
var _pending_delete_id: String = ""

var _mat_cache: Dictionary = {}
var _map_entries: Array[Dictionary] = []
var _suppress_prop_sync: bool = false

var _brush_mode: int = BRUSH_OFF
var _brush_btns: Array[Button] = []
var _brush_mode_label: Label
var _brush_radius_spin: SpinBox
var _brush_opacity_spin: SpinBox
var _brush_spacing_spin: SpinBox
var _brush_edge_rough_spin: SpinBox
var _brush_3d_grass_chk: CheckBox
var _brush_merge_chk: CheckBox
var _auto_brush_coverage: SpinBox
var _auto_brush_grass_pct: SpinBox
var _auto_brush_moss_pct: SpinBox
var _auto_brush_destroyed_pct: SpinBox
var _auto_brush_c13_extras_chk: CheckBox
var _auto_brush_walls_chk: CheckBox
var _brush_preview: MeshInstance3D
var _brush_preview_mat: StandardMaterial3D
var _brush_painting: bool = false
var _brush_last_stamp_pos: Vector3 = Vector3(1e9, 1e9, 1e9)
var _brush_stroke_added: Array[Node] = []
var _brush_stroke_erased: Array[Dictionary] = []
var _brush_stroke_modified: Dictionary = {}
var _brush_stroke_parent: Node = null


func _enter_tree() -> void:
	_gizmo_plugin = GIZMO_PLUGIN_SCRIPT.new()
	add_node_3d_gizmo_plugin(_gizmo_plugin)
	set_input_event_forwarding_always_enabled()
	_build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	_build_dialogs()

	var sel := EditorInterface.get_selection()
	if sel != null and not sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.connect(_on_selection_changed)
	if not scene_changed.is_connected(_on_scene_changed):
		scene_changed.connect(_on_scene_changed)

	_refresh_map_dropdown()
	_on_selection_changed()
	_refresh_override_badge()


func _exit_tree() -> void:
	_set_brush_mode(BRUSH_OFF)
	_destroy_brush_preview()
	var sel := EditorInterface.get_selection()
	if sel != null and sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.disconnect(_on_selection_changed)
	if scene_changed.is_connected(_on_scene_changed):
		scene_changed.disconnect(_on_scene_changed)
	if _gizmo_plugin != null:
		remove_node_3d_gizmo_plugin(_gizmo_plugin)
		_gizmo_plugin = null
	if _new_lvl_dialog != null:
		_new_lvl_dialog.queue_free()
		_new_lvl_dialog = null
	if _clear_ovr_dialog != null:
		_clear_ovr_dialog.queue_free()
		_clear_ovr_dialog = null
	if _delete_lvl_dialog != null:
		_delete_lvl_dialog.queue_free()
		_delete_lvl_dialog = null
	if _info_dialog != null:
		_info_dialog.queue_free()
		_info_dialog = null
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null


func _build_dialogs() -> void:
	var base := EditorInterface.get_base_control()
	if base == null:
		return

	_new_lvl_dialog = ConfirmationDialog.new()
	_new_lvl_dialog.title = "Create New Brutal Velocity Level"
	_new_lvl_dialog.ok_button_text = "Create & Open"
	_new_lvl_dialog.min_size = Vector2i(390, 240)
	_new_lvl_dialog.confirmed.connect(_on_confirm_create_level)

	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	_new_lvl_dialog.add_child(v)

	var r_name := HBoxContainer.new()
	v.add_child(r_name)
	var l_name := Label.new()
	l_name.text = "Level Name:"
	l_name.custom_minimum_size = Vector2(105.0, 0.0)
	r_name.add_child(l_name)
	_new_lvl_name = LineEdit.new()
	_new_lvl_name.text = "Course 4"
	_new_lvl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_name.add_child(_new_lvl_name)

	_new_lvl_course_chk = CheckBox.new()
	_new_lvl_course_chk.text = "Timed Course (Best Time, Ghost Replay & Cassette Unlock)"
	_new_lvl_course_chk.button_pressed = true
	v.add_child(_new_lvl_course_chk)

	var r_tpl := HBoxContainer.new()
	v.add_child(r_tpl)
	var l_tpl := Label.new()
	l_tpl.text = "Template:"
	l_tpl.custom_minimum_size = Vector2(105.0, 0.0)
	r_tpl.add_child(l_tpl)
	_new_lvl_tpl_opt = OptionButton.new()
	_new_lvl_tpl_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_lvl_tpl_opt.add_item("Parkour Course Starter (Room + Runway + Rail)", 0)
	_new_lvl_tpl_opt.add_item("Combat Arena Starter (Room + Arena + Enemies)", 1)
	_new_lvl_tpl_opt.add_item("Blank Brutalist Platform (40x48m)", 2)
	r_tpl.add_child(_new_lvl_tpl_opt)

	var r_mood := HBoxContainer.new()
	v.add_child(r_mood)
	var l_mood := Label.new()
	l_mood.text = "Ambiance:"
	l_mood.custom_minimum_size = Vector2(105.0, 0.0)
	r_mood.add_child(l_mood)
	_new_lvl_mood_opt = OptionButton.new()
	_new_lvl_mood_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(LevelAmbiance.PRESET_NAMES.size()):
		_new_lvl_mood_opt.add_item(LevelAmbiance.PRESET_NAMES[i], i)
	r_mood.add_child(_new_lvl_mood_opt)

	var r_bgs := HBoxContainer.new()
	v.add_child(r_bgs)
	var l_bgs := Label.new()
	l_bgs.text = "BG Style:"
	l_bgs.custom_minimum_size = Vector2(105.0, 0.0)
	r_bgs.add_child(l_bgs)
	_new_lvl_bg_style_opt = OptionButton.new()
	_new_lvl_bg_style_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(LEVEL_CREATOR_SCRIPT.BG_STYLE_NAMES.size()):
		_new_lvl_bg_style_opt.add_item(LEVEL_CREATOR_SCRIPT.BG_STYLE_NAMES[i], i)
	r_bgs.add_child(_new_lvl_bg_style_opt)

	_new_lvl_bg_chk = CheckBox.new()
	_new_lvl_bg_chk.text = "Autogenerate Distant Background"
	_new_lvl_bg_chk.button_pressed = true
	v.add_child(_new_lvl_bg_chk)

	base.add_child(_new_lvl_dialog)

	_clear_ovr_dialog = ConfirmationDialog.new()
	_clear_ovr_dialog.title = "Clear Saved Code Overrides?"
	_clear_ovr_dialog.dialog_text = "This permanently discards all synced hand edits for this map and restores factory procedural code. Continue?"
	_clear_ovr_dialog.ok_button_text = "Clear Overrides"
	_clear_ovr_dialog.confirmed.connect(_on_confirm_clear_overrides)
	base.add_child(_clear_ovr_dialog)

	_delete_lvl_dialog = ConfirmationDialog.new()
	_delete_lvl_dialog.title = "Delete Custom Level?"
	_delete_lvl_dialog.ok_button_text = "Delete Permanently"
	_delete_lvl_dialog.confirmed.connect(_on_confirm_delete_level)
	base.add_child(_delete_lvl_dialog)


func _build_dock() -> void:
	var root_v := VBoxContainer.new()
	root_v.name = "Brutal Editor"
	root_v.custom_minimum_size = Vector2(275.0, 380.0)
	root_v.add_theme_constant_override(&"separation", 6)
	_dock = root_v

	var hdr := Label.new()
	hdr.text = "BRUTAL LEVEL EDITOR v2"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_v.add_child(hdr)

	_sel_label = Label.new()
	_sel_label.text = "Selected: None"
	_sel_label.clip_text = true
	root_v.add_child(_sel_label)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_child(_tabs)

	_build_level_tab()
	_build_spawn_tab()
	_build_rail_tab()
	_build_edit_tab()
	_build_props_tab()
	_build_brush_tab()

	_status_label = Label.new()
	_status_label.text = "Ready."
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_v.add_child(_status_label)


func _make_tab_vbox(tab_title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = tab_title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_child(sc)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override(&"separation", 7)
	sc.add_child(vb)
	return vb


func _add_section_hdr(parent: Control, caption: String) -> void:
	parent.add_child(HSeparator.new())
	var l := Label.new()
	l.text = caption
	parent.add_child(l)


func _add_btn(parent: Control, caption: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _make_spin(prefix: String, min_v: float, max_v: float, step_v: float, def_v: float) -> SpinBox:
	var sb := SpinBox.new()
	sb.prefix = prefix
	sb.min_value = min_v
	sb.max_value = max_v
	sb.step = step_v
	sb.value = def_v
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sb


func _build_level_tab() -> void:
	var vb := _make_tab_vbox("LEVEL")

	var map_row := HBoxContainer.new()
	vb.add_child(map_row)
	_map_opt = OptionButton.new()
	_map_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(_map_opt)
	_add_btn(map_row, "Refresh", _refresh_map_dropdown).size_flags_horizontal = Control.SIZE_SHRINK_END

	var open_row := HBoxContainer.new()
	vb.add_child(open_row)
	_add_btn(open_row, "Open Map", _open_selected_map)
	_add_btn(open_row, "Open Baked", _open_selected_baked)

	var lvl_crud_row := HBoxContainer.new()
	vb.add_child(lvl_crud_row)
	_add_btn(lvl_crud_row, "+ New Level...", _open_new_level_dialog)
	_add_btn(lvl_crud_row, "Delete Level...", _action_prompt_delete_level)

	_add_section_hdr(vb, "AMBIANCE (SKY / FOG / SUN)")
	var amb_row := HBoxContainer.new()
	vb.add_child(amb_row)
	_ambiance_opt = OptionButton.new()
	_ambiance_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(LevelAmbiance.PRESET_NAMES.size()):
		_ambiance_opt.add_item(LevelAmbiance.PRESET_NAMES[i], i)
	amb_row.add_child(_ambiance_opt)
	_add_btn(amb_row, "Apply", _action_apply_ambiance).size_flags_horizontal = Control.SIZE_SHRINK_END

	_add_section_hdr(vb, "DISTANT LOOMING STRUCTURES")
	var bg_r0 := HBoxContainer.new()
	vb.add_child(bg_r0)
	var bg_sl := Label.new()
	bg_sl.text = "Style:"
	bg_sl.custom_minimum_size = Vector2(56.0, 0.0)
	bg_r0.add_child(bg_sl)
	_bg_style_opt = OptionButton.new()
	_bg_style_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(LEVEL_CREATOR_SCRIPT.BG_STYLE_NAMES.size()):
		_bg_style_opt.add_item(LEVEL_CREATOR_SCRIPT.BG_STYLE_NAMES[i], i)
	bg_r0.add_child(_bg_style_opt)
	var bg_r1 := HBoxContainer.new()
	vb.add_child(bg_r1)
	var bg_dl := Label.new()
	bg_dl.text = "Density:"
	bg_dl.custom_minimum_size = Vector2(56.0, 0.0)
	bg_r1.add_child(bg_dl)
	_bg_density_opt = OptionButton.new()
	_bg_density_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bg_density_opt.add_item("Minimal", 0)
	_bg_density_opt.add_item("Standard", 1)
	_bg_density_opt.add_item("Dense", 2)
	_bg_density_opt.selected = 1
	bg_r1.add_child(_bg_density_opt)
	var bg_r2 := HBoxContainer.new()
	vb.add_child(bg_r2)
	_add_btn(bg_r2, "Generate BG", _action_generate_background)
	_add_btn(bg_r2, "Clear BG", _action_clear_background)

	_add_section_hdr(vb, "BAKE <-> CODE SYNC")
	_override_label = Label.new()
	_override_label.text = "Overrides: 0 mod | 0 add | 0 del"
	vb.add_child(_override_label)

	var bake_grid := GridContainer.new()
	bake_grid.columns = 2
	vb.add_child(bake_grid)
	_add_btn(bake_grid, "Bake to Editable", _action_bake_current_map)
	_add_btn(bake_grid, "Sync Edits -> Code", _action_sync_baked_to_code)
	_add_btn(bake_grid, "Revert -> Code (Keep)", _action_revert_keep_edits)
	_add_btn(bake_grid, "Clear Overrides", _action_prompt_clear_overrides)

	_add_section_hdr(vb, "QUICK SECTION PLAYTEST")
	var spd_row := HBoxContainer.new()
	vb.add_child(spd_row)
	var spd_l := Label.new()
	spd_l.text = "Start Speed:"
	spd_row.add_child(spd_l)
	_test_speed_opt = OptionButton.new()
	_test_speed_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_test_speed_opt.add_item("Standing (0 m/s)", 0)
	_test_speed_opt.add_item("Sprint (14 m/s)", 14)
	_test_speed_opt.add_item("Flow (22 m/s)", 22)
	_test_speed_opt.add_item("Overdrive (30 m/s)", 30)
	spd_row.add_child(_test_speed_opt)

	var wp_row := HBoxContainer.new()
	vb.add_child(wp_row)
	var wp_l := Label.new()
	wp_l.text = "Test Gun:"
	wp_row.add_child(wp_l)
	_test_perk_opt = OptionButton.new()
	_test_perk_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_test_perk_opt.add_item("None", -1)
	for i in range(PERK_NAMES.size()):
		_test_perk_opt.add_item(PERK_NAMES[i], i)
	wp_row.add_child(_test_perk_opt)

	var test_grid := GridContainer.new()
	test_grid.columns = 2
	vb.add_child(test_grid)
	_add_btn(test_grid, "Test From Camera", _action_quick_test_from_cam)
	_add_btn(test_grid, "Test At Spawn", _action_quick_test_at_selected)
	_add_btn(test_grid, "Play Full Level", _action_play_full_level)
	_add_btn(test_grid, "Move Spawn Here", _action_move_player_spawn_here)

	_add_section_hdr(vb, "DIAGNOSTICS")
	_add_btn(vb, "Validate Current Level", _action_validate_level)


func _build_spawn_tab() -> void:
	var vb := _make_tab_vbox("SPAWN")

	var snap_row := HBoxContainer.new()
	vb.add_child(snap_row)
	var snap_l := Label.new()
	snap_l.text = "Snap:"
	snap_row.add_child(snap_l)
	_snap_opt = OptionButton.new()
	_snap_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_snap_opt.add_item("Off", 0)
	_snap_opt.add_item("0.25 m", 1)
	_snap_opt.add_item("0.5 m", 2)
	_snap_opt.add_item("1.0 m", 3)
	_snap_opt.add_item("2.0 m", 4)
	_snap_opt.add_item("4.0 m", 5)
	_snap_opt.selected = 3
	snap_row.add_child(_snap_opt)

	var pm_row := HBoxContainer.new()
	vb.add_child(pm_row)
	var pm_l := Label.new()
	pm_l.text = "Place:"
	pm_row.add_child(pm_l)
	_place_mode_opt = OptionButton.new()
	_place_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_place_mode_opt.add_item("Raycast Surface (Smart)", 0)
	_place_mode_opt.add_item("14m In Front of Cam", 1)
	pm_row.add_child(_place_mode_opt)

	_spawn_replace_chk = CheckBox.new()
	_spawn_replace_chk.text = "Replace Selected Object In-Place"
	_spawn_replace_chk.button_pressed = false
	vb.add_child(_spawn_replace_chk)

	_add_section_hdr(vb, "GEOMETRY & PARKOUR")
	var geo := GridContainer.new()
	geo.columns = 2
	vb.add_child(geo)
	_add_btn(geo, "Concrete Block", _spawn_block.bind("concrete", Vector3(12.0, 3.0, 12.0), "Block"))
	_add_btn(geo, "Light Block", _spawn_block.bind("light_concrete", Vector3(12.0, 3.0, 12.0), "Block"))
	_add_btn(geo, "Dark Pillar", _spawn_block.bind("dark_concrete", Vector3(6.0, 14.0, 6.0), "Block"))
	_add_btn(geo, "Wall-Run Slab", _spawn_block.bind("wallrun", Vector3(1.4, 8.0, 22.0), "WallRun"))
	_add_btn(geo, "Wall-Run Building", _spawn_wallrun_building)
	_add_btn(geo, "Ping-Pong Walls", _spawn_ping_pong_walls)
	_add_btn(geo, "Wall-Jump Chimney", _spawn_walljump_chimney)
	_add_btn(geo, "Suspended Platform", _spawn_suspended_platform)
	_add_btn(geo, "Downhill Ramp", _spawn_ramp)
	_add_btn(geo, "Bounce Launch Kit", _spawn_bounce_ramp_kit)
	_add_btn(geo, "Slide Gate", _spawn_slide_gate)
	_add_btn(geo, "Slide Tunnel", _spawn_slide_tunnel)
	_add_btn(geo, "Shipping Container", _spawn_shipping_container)
	_add_btn(geo, "Starting Room", _spawn_starting_room_kit)

	_add_section_hdr(vb, "ARCHITECTURE & SETPIECES")
	var arch := GridContainer.new()
	arch.columns = 2
	vb.add_child(arch)
	_add_btn(arch, "Apartment Block", _spawn_apartment_block)
	_add_btn(arch, "Overpass Arch", _spawn_overpass_arch)
	_add_btn(arch, "Hanging Sky Beam", _spawn_hanging_sky_beam)
	_add_btn(arch, "Bio-Planter (Tree)", _spawn_bio_planter)
	_add_btn(arch, "Hanging Canopy", _spawn_park_canopy)
	_add_btn(arch, "Rooftop Shack", _spawn_rooftop_shack)
	_add_btn(arch, "Radio Mast", _spawn_rooftop_radio_mast)
	_add_btn(arch, "Guardrail Barrier", _spawn_guardrail)

	_add_section_hdr(vb, "GAMEPLAY ELEMENTS")
	var gp := GridContainer.new()
	gp.columns = 2
	vb.add_child(gp)
	_add_btn(gp, "Bounce Pad", _spawn_bounce_pad)
	_add_btn(gp, "Grind Rail", _spawn_grind_rail)
	_add_btn(gp, "Grapple Anchor", _spawn_grapple_anchor)
	_add_btn(gp, "Checkpoint Gate", _spawn_checkpoint.bind(false, false))
	_add_btn(gp, "Start Gate", _spawn_checkpoint.bind(true, false))
	_add_btn(gp, "Finish Gate", _spawn_checkpoint.bind(false, true))
	_add_btn(gp, "Void Updraft", _spawn_void_updraft)
	_add_btn(gp, "Speed Arrestor", _spawn_speed_arrestor)
	_add_btn(gp, "Arena Trigger", _spawn_arena_trigger)
	_add_btn(gp, "Wave Arena", _spawn_wave_arena_trigger)
	_add_btn(gp, "Arena Barrier", _spawn_arena_barrier)
	_add_btn(gp, "Quick Arena Kit", _spawn_arena_kit)
	_add_btn(gp, "Wave Arena Kit", _spawn_wave_arena_kit)
	_add_btn(gp, "3D Sign", _spawn_sign)
	_add_btn(gp, "Unlock Double Jump", _spawn_upgrade_unlock.bind("double_jump"))
	_add_btn(gp, "Unlock Grapple Hook", _spawn_upgrade_unlock.bind("grapple"))

	_add_section_hdr(vb, "ENEMIES (ALL 9 ARCHETYPES)")
	var erow := HBoxContainer.new()
	vb.add_child(erow)
	_enemy_opt = OptionButton.new()
	_enemy_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(ENEMY_NAMES.size()):
		_enemy_opt.add_item(ENEMY_NAMES[i], i)
	erow.add_child(_enemy_opt)
	_add_btn(erow, "Spawn", func() -> void: _spawn_enemy(_enemy_opt.selected)).size_flags_horizontal = Control.SIZE_SHRINK_END

	_add_section_hdr(vb, "PERK / WEAPON PICKUPS")
	var prow := HBoxContainer.new()
	vb.add_child(prow)
	_perk_opt = OptionButton.new()
	_perk_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PERK_NAMES.size()):
		_perk_opt.add_item(PERK_NAMES[i], i)
	prow.add_child(_perk_opt)
	_add_btn(prow, "Spawn", func() -> void: _spawn_perk(_perk_opt.selected)).size_flags_horizontal = Control.SIZE_SHRINK_END

	_add_section_hdr(vb, "2.5D SOVIET PROPS")
	var srow := HBoxContainer.new()
	vb.add_child(srow)
	_soviet_opt = OptionButton.new()
	_soviet_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(SOVIET_PROP_LIST.size()):
		_soviet_opt.add_item(String(SOVIET_PROP_LIST[i]["label"]), i)
	srow.add_child(_soviet_opt)
	_add_btn(srow, "Spawn", _spawn_selected_soviet_prop).size_flags_horizontal = Control.SIZE_SHRINK_END

	var extra_props := GridContainer.new()
	extra_props.columns = 2
	vb.add_child(extra_props)
	_add_btn(extra_props, "Street Lamp 2.5D", _spawn_lamp_25d)
	_add_btn(extra_props, "Fire Can 2.5D", _spawn_fire_can_25d)

	_add_section_hdr(vb, "3D INDUSTRIAL & FOLIAGE PROPS")
	var p3row := HBoxContainer.new()
	vb.add_child(p3row)
	_prop3d_opt = OptionButton.new()
	_prop3d_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(PROP_3D_LIST.size()):
		_prop3d_opt.add_item(String(PROP_3D_LIST[i]["label"]), i)
	p3row.add_child(_prop3d_opt)
	_add_btn(p3row, "Spawn", _spawn_selected_3d_prop).size_flags_horizontal = Control.SIZE_SHRINK_END


func _build_rail_tab() -> void:
	var vb := _make_tab_vbox("RAIL")

	_rail_info_label = Label.new()
	_rail_info_label.text = "Select a GrindRail to edit."
	vb.add_child(_rail_info_label)

	_rail_lock_ends_chk = CheckBox.new()
	_rail_lock_ends_chk.text = "Lock Start & End (Auto-Fit Curve)"
	_rail_lock_ends_chk.button_pressed = true
	_rail_lock_ends_chk.toggled.connect(_on_rail_lock_toggled)
	vb.add_child(_rail_lock_ends_chk)

	var pin_grid := GridContainer.new()
	pin_grid.columns = 2
	vb.add_child(pin_grid)
	_add_btn(pin_grid, "Pin Start & End", _rail_pin_endpoints)
	_add_btn(pin_grid, "Refit Pinned Ends", _rail_refit_pinned)
	_add_btn(pin_grid, "Fit Between 2 Sel", _rail_fit_between_selected)
	_add_btn(pin_grid, "Extend To Surfaces", _rail_extend_to_surfaces)

	_add_section_hdr(vb, "ELONGATE & POINTS")
	var len_grid := GridContainer.new()
	len_grid.columns = 2
	vb.add_child(len_grid)
	_add_btn(len_grid, "Add Slack (+Arc)", _rail_slack.bind(1.25))
	_add_btn(len_grid, "Tighten (-Arc)", _rail_slack.bind(0.75))
	_add_btn(len_grid, "Extend End +8m", _rail_extend.bind(8.0, false))
	_add_btn(len_grid, "Extend End +16m", _rail_extend.bind(16.0, false))
	_add_btn(len_grid, "Extend Start +8m", _rail_extend.bind(8.0, true))
	_add_btn(len_grid, "Trim Last Pt", _rail_trim.bind(false))
	_add_btn(len_grid, "Scale Len x0.8", _rail_scale_len.bind(0.8))
	_add_btn(len_grid, "Scale Len x1.25", _rail_scale_len.bind(1.25))
	_add_btn(len_grid, "Subdivide Pts", _rail_subdivide)
	_add_btn(len_grid, "Reverse Dir", _rail_reverse)

	_add_section_hdr(vb, "CURVE SHAPING")
	var curv_grid := GridContainer.new()
	curv_grid.columns = 2
	vb.add_child(curv_grid)
	_add_btn(curv_grid, "Bend Left (-6m)", _rail_bend.bind(-6.0, 0.0))
	_add_btn(curv_grid, "Bend Right (+6m)", _rail_bend.bind(6.0, 0.0))
	_add_btn(curv_grid, "Arch Up (+4m)", _rail_bend.bind(0.0, 4.0))
	_add_btn(curv_grid, "Dip Down (-4m)", _rail_bend.bind(0.0, -4.0))
	_add_btn(curv_grid, "S-Curve L->R", _rail_s_curve.bind(-6.0))
	_add_btn(curv_grid, "S-Curve R->L", _rail_s_curve.bind(6.0))
	_add_btn(curv_grid, "Slope Down -6m", _rail_slope.bind(-6.0))
	_add_btn(curv_grid, "Slope Up +6m", _rail_slope.bind(6.0))
	_add_btn(curv_grid, "Straighten", _rail_straighten)
	_add_btn(curv_grid, "Snap Ends Floor", _rail_snap_endpoints_floor)

	var ten_row := HBoxContainer.new()
	vb.add_child(ten_row)
	_rail_tension = _make_spin("Tension:", 0.0, 0.75, 0.05, 0.35)
	ten_row.add_child(_rail_tension)
	_add_btn(ten_row, "Smooth", _rail_smooth_handles).size_flags_horizontal = Control.SIZE_SHRINK_END
	_add_btn(ten_row, "Sharp", _rail_sharp_corners).size_flags_horizontal = Control.SIZE_SHRINK_END

	_add_section_hdr(vb, "PIPE STYLE & COLOR")
	var var_row := HBoxContainer.new()
	vb.add_child(var_row)
	var var_l := Label.new()
	var_l.text = "Variant:"
	var_row.add_child(var_l)
	_rail_variant_opt = OptionButton.new()
	_rail_variant_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rail_variant_opt.add_item("0: Flanged Industrial", 0)
	_rail_variant_opt.add_item("1: Twin Pipe", 1)
	_rail_variant_opt.add_item("2: Heavy Ribbed", 2)
	_rail_variant_opt.add_item("3: Octagonal", 3)
	_rail_variant_opt.item_selected.connect(_on_rail_variant_selected)
	var_row.add_child(_rail_variant_opt)

	var rad_row := HBoxContainer.new()
	vb.add_child(rad_row)
	_rail_radius_spin = _make_spin("Rad:", 0.08, 0.8, 0.02, 0.21)
	_rail_grab_spin = _make_spin("Grab:", 0.6, 4.0, 0.1, 1.65)
	rad_row.add_child(_rail_radius_spin)
	rad_row.add_child(_rail_grab_spin)
	_add_btn(vb, "Apply Rail Radii", _apply_rail_radii)

	var col_grid := GridContainer.new()
	col_grid.columns = 3
	vb.add_child(col_grid)
	_add_btn(col_grid, "Teal", _rail_set_color.bind(Color(0.24, 0.56, 0.58)))
	_add_btn(col_grid, "Rust", _rail_set_color.bind(Color(0.68, 0.34, 0.22)))
	_add_btn(col_grid, "Amber", _rail_set_color.bind(Color(0.84, 0.64, 0.22)))
	_add_btn(col_grid, "Soviet Grn", _rail_set_color.bind(Color(0.32, 0.50, 0.36)))
	_add_btn(col_grid, "Steel Blu", _rail_set_color.bind(Color(0.28, 0.44, 0.62)))
	_add_btn(col_grid, "Gunmetal", _rail_set_color.bind(Color(0.34, 0.36, 0.38)))


func _build_edit_tab() -> void:
	var vb := _make_tab_vbox("EDIT")

	var sz_row := HBoxContainer.new()
	vb.add_child(sz_row)
	_size_x = _make_spin("X:", 0.1, 500.0, 0.5, 12.0)
	_size_y = _make_spin("Y:", 0.1, 500.0, 0.5, 3.0)
	_size_z = _make_spin("Z:", 0.1, 500.0, 0.5, 12.0)
	sz_row.add_child(_size_x)
	sz_row.add_child(_size_y)
	sz_row.add_child(_size_z)
	_add_btn(vb, "Apply Synced Box Size", _apply_selected_box_size)

	_add_section_hdr(vb, "ONE-SIDED FACE EXTRUDE (ELONGATE)")
	var ex_row := HBoxContainer.new()
	vb.add_child(ex_row)
	_extrude_step = _make_spin("Step m:", -64.0, 64.0, 1.0, 4.0)
	ex_row.add_child(_extrude_step)

	var ex_grid := GridContainer.new()
	ex_grid.columns = 3
	vb.add_child(ex_grid)
	_add_btn(ex_grid, "+X", _extrude_selected_box.bind(Vector3(1, 0, 0)))
	_add_btn(ex_grid, "+Y", _extrude_selected_box.bind(Vector3(0, 1, 0)))
	_add_btn(ex_grid, "+Z", _extrude_selected_box.bind(Vector3(0, 0, 1)))
	_add_btn(ex_grid, "-X", _extrude_selected_box.bind(Vector3(-1, 0, 0)))
	_add_btn(ex_grid, "-Y", _extrude_selected_box.bind(Vector3(0, -1, 0)))
	_add_btn(ex_grid, "-Z", _extrude_selected_box.bind(Vector3(0, 0, -1)))

	_add_section_hdr(vb, "TRANSFORM, ALIGN & MIRROR")
	var xf := GridContainer.new()
	xf.columns = 2
	vb.add_child(xf)
	_add_btn(xf, "Snap Bottom -> Floor", _snap_selected_to_floor)
	_add_btn(xf, "Snap Pos to Grid", _snap_selected_pos)
	_add_btn(xf, "Rot Y -45", _rotate_selected_y.bind(-45.0))
	_add_btn(xf, "Rot Y +45", _rotate_selected_y.bind(45.0))
	_add_btn(xf, "Rot Y +90", _rotate_selected_y.bind(90.0))
	_add_btn(xf, "Block <-> WallRun", _toggle_block_wallrun)
	_add_btn(xf, "Add Support Lines", _action_add_support_lines)
	_add_btn(xf, "Remove Support Lines", _action_remove_support_lines)
	_add_btn(xf, "Align X", _align_selected_axis.bind(0))
	_add_btn(xf, "Align Y", _align_selected_axis.bind(1))
	_add_btn(xf, "Align Z", _align_selected_axis.bind(2))
	_add_btn(xf, "Distribute Evenly", _distribute_selected)
	_add_btn(xf, "Mirror X", _mirror_selected.bind(0))
	_add_btn(xf, "Mirror Z", _mirror_selected.bind(2))

	_add_section_hdr(vb, "ARRAY / CHAIN DUPLICATOR")
	var arr_r1 := HBoxContainer.new()
	vb.add_child(arr_r1)
	_array_count = _make_spin("Cnt:", 1.0, 20.0, 1.0, 3.0)
	_array_step = _make_spin("Step:", 1.0, 100.0, 1.0, 12.0)
	arr_r1.add_child(_array_count)
	arr_r1.add_child(_array_step)

	var arr_r2 := HBoxContainer.new()
	vb.add_child(arr_r2)
	_array_dir_opt = OptionButton.new()
	_array_dir_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_array_dir_opt.add_item("Local Forward (-Z)", 0)
	_array_dir_opt.add_item("Local Right (+X)", 1)
	_array_dir_opt.add_item("World Up (+Y)", 2)
	_array_dir_opt.add_item("World -Z", 3)
	_array_dir_opt.add_item("World +X", 4)
	arr_r2.add_child(_array_dir_opt)
	_add_btn(arr_r2, "Duplicate", _array_duplicate_selected).size_flags_horizontal = Control.SIZE_SHRINK_END

	_add_section_hdr(vb, "PARKOUR DISTANCE RULER (SELECT 2)")
	_ruler_label = Label.new()
	_ruler_label.text = "Select 2 nodes to measure jump gap."
	_ruler_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_ruler_label)

	_add_section_hdr(vb, "SWAP MATERIAL")
	var mat_grid := GridContainer.new()
	mat_grid.columns = 2
	vb.add_child(mat_grid)
	var mats: Array[Array] = [
		["Concrete", "concrete"],
		["Light", "light_concrete"],
		["Dark", "dark_concrete"],
		["WallRun", "wallrun"],
		["Bounce", "bounce"],
		["Hazard", "slide_hazard"],
		["Checkpoint", "checkpoint"],
		["Finish", "finish"],
		["Facade", "facade"],
		["Asphalt", "roof_asphalt"],
		["Rust Steel", "rust_steel"],
		["Green Steel", "green_steel"],
		["Brick", "brick_facade"],
		["Moss Brick", "moss_brick"],
		["Blue Plaster", "blue_plaster"],
		["Damaged", "damaged_concrete"],
	]
	for entry in mats:
		_add_btn(mat_grid, String(entry[0]), _apply_material_to_selected.bind(String(entry[1])))


func _build_props_tab() -> void:
	var vb := _make_tab_vbox("PROPS")

	var bp_l := Label.new()
	bp_l.text = "BOUNCE PAD TUNER"
	vb.add_child(bp_l)
	var bp_r1 := HBoxContainer.new()
	vb.add_child(bp_r1)
	_bp_impulse = _make_spin("Imp:", 6.0, 70.0, 1.0, 26.0)
	_bp_preserve = _make_spin("Keep:", 0.0, 1.2, 0.05, 0.82)
	bp_r1.add_child(_bp_impulse)
	bp_r1.add_child(_bp_preserve)
	var bp_r2 := HBoxContainer.new()
	vb.add_child(bp_r2)
	_bp_pitch = _make_spin("Pitch:", 5.0, 89.0, 1.0, 42.0)
	_bp_yaw = _make_spin("Yaw:", -180.0, 180.0, 5.0, 0.0)
	bp_r2.add_child(_bp_pitch)
	bp_r2.add_child(_bp_yaw)
	var bp_btns := GridContainer.new()
	bp_btns.columns = 2
	vb.add_child(bp_btns)
	_add_btn(bp_btns, "Apply Bounce", _apply_bounce_props)
	_add_btn(bp_btns, "Aim Toward Cam", _bounce_aim_cam)
	_add_btn(bp_btns, "Aim At 2nd Sel", _bounce_aim_second_selected)

	_add_section_hdr(vb, "CHECKPOINT / GATE TUNER")
	var cp_r := HBoxContainer.new()
	vb.add_child(cp_r)
	_cp_idx = _make_spin("Idx:", 0.0, 99.0, 1.0, 1.0)
	_cp_total = _make_spin("Tot:", 0.0, 50.0, 1.0, 2.0)
	_cp_cid = _make_spin("CID:", 0.0, 99.0, 1.0, 1.0)
	cp_r.add_child(_cp_idx)
	cp_r.add_child(_cp_total)
	cp_r.add_child(_cp_cid)
	var cp_btns := GridContainer.new()
	cp_btns.columns = 2
	vb.add_child(cp_btns)
	_add_btn(cp_btns, "Apply Gate", _apply_checkpoint_props)
	_add_btn(cp_btns, "Auto-Number All", _auto_number_checkpoints)

	_add_section_hdr(vb, "ENEMY TUNER")
	_ke_type_opt = OptionButton.new()
	for i in range(ENEMY_NAMES.size()):
		_ke_type_opt.add_item(ENEMY_NAMES[i], i)
	vb.add_child(_ke_type_opt)
	var ke_r := HBoxContainer.new()
	vb.add_child(ke_r)
	_ke_arena_edit = LineEdit.new()
	_ke_arena_edit.placeholder_text = "arena_id"
	_ke_arena_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ke_r.add_child(_ke_arena_edit)
	_ke_patrol = _make_spin("Pat:", 0.0, 40.0, 1.0, 8.0)
	ke_r.add_child(_ke_patrol)
	_ke_wave = _make_spin("Wave:", 0.0, 12.0, 1.0, 0.0)
	ke_r.add_child(_ke_wave)
	_add_btn(vb, "Apply to Selected Enemies", _apply_enemy_props)

	_add_section_hdr(vb, "PERK / WEAPON TUNER")
	_pp_type_opt = OptionButton.new()
	for i in range(PERK_NAMES.size()):
		_pp_type_opt.add_item(PERK_NAMES[i], i)
	vb.add_child(_pp_type_opt)
	var pp_r := HBoxContainer.new()
	vb.add_child(pp_r)
	_pp_respawn = _make_spin("Respawn s:", 0.0, 30.0, 0.5, 4.0)
	pp_r.add_child(_pp_respawn)
	_add_btn(pp_r, "Apply", _apply_perk_props).size_flags_horizontal = Control.SIZE_SHRINK_END


func _refresh_map_dropdown() -> void:
	if _map_opt == null:
		return
	var prev_scene := ""
	if _map_opt.selected >= 0 and _map_opt.selected < _map_entries.size():
		prev_scene = String(_map_entries[_map_opt.selected].get("scene", ""))
	_map_entries.clear()
	_map_opt.clear()
	for m in BUILTIN_MAPS:
		_map_entries.append(m)
		_map_opt.add_item(String(m["name"]))
	var customs: Array[Dictionary] = LEVEL_CREATOR_SCRIPT.load_custom_levels_list()
	for cm in customs:
		var sp := String(cm.get("scene", ""))
		if ResourceLoader.exists(sp):
			var entry: Dictionary = {
				"id": String(cm.get("id", "custom")),
				"name": "[Custom] " + String(cm.get("name", "Custom")),
				"scene": sp,
				"baked": "",
				"is_custom": true,
			}
			_map_entries.append(entry)
			_map_opt.add_item(String(entry["name"]))
	if not _sync_map_dropdown_to_open_scene() and not prev_scene.is_empty():
		for i in range(_map_entries.size()):
			if String(_map_entries[i].get("scene", "")) == prev_scene:
				_map_opt.selected = i
				break


func _sync_map_dropdown_to_open_scene() -> bool:
	if _map_opt == null:
		return false
	var root := EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path.is_empty():
		return false
	var cur_p := root.scene_file_path
	for i in range(_map_entries.size()):
		if String(_map_entries[i].get("scene", "")) == cur_p or String(_map_entries[i].get("baked", "")) == cur_p:
			_map_opt.selected = i
			return true
	return false


func _open_selected_map() -> void:
	var idx := _map_opt.selected
	if idx < 0 or idx >= _map_entries.size():
		return
	var p := String(_map_entries[idx]["scene"])
	if ResourceLoader.exists(p):
		EditorInterface.open_scene_from_path(p)
		_set_status("Opened " + p)
		_refresh_override_badge()
	else:
		_set_status("Scene missing: " + p)


func _open_selected_baked() -> void:
	var idx := _map_opt.selected
	if idx < 0 or idx >= _map_entries.size():
		return
	var p := String(_map_entries[idx].get("baked", ""))
	if p.is_empty():
		_set_status("Custom levels are already directly editable.")
		return
	if ResourceLoader.exists(p):
		EditorInterface.open_scene_from_path(p)
		_set_status("Opened baked scene: " + p)
	else:
		_set_status("No baked scene yet. Open map & click 'Bake to Editable' first.")


func _find_world_builder_in_scene(root: Node) -> BrutalistWorldBuilder:
	if root == null:
		return null
	if root is BrutalistWorldBuilder:
		return root as BrutalistWorldBuilder
	for ch in root.get_children():
		if ch is BrutalistWorldBuilder:
			return ch as BrutalistWorldBuilder
	return null


func _detect_current_map_context() -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return {}
	var scene_path := root.scene_file_path
	var wb := _find_world_builder_in_scene(root)
	if wb != null:
		return {
			"is_baked_scene": false,
			"map_key": wb.get_map_patch_key(),
			"scene_path": scene_path,
			"baked_path": wb.get_effective_baked_path(),
			"wb": wb,
			"root": root,
		}
	if scene_path.contains("/scenes/baked/baked_"):
		var base := scene_path.get_file().get_basename()
		var map_key := base.substr(6)
		var parent_scene := ""
		for m in BUILTIN_MAPS:
			if String(m["id"]) == map_key:
				parent_scene = String(m["scene"])
				break
		return {
			"is_baked_scene": true,
			"map_key": map_key,
			"scene_path": parent_scene,
			"baked_path": scene_path,
			"wb": null,
			"root": root,
		}
	return {
		"is_baked_scene": false,
		"map_key": "",
		"scene_path": scene_path,
		"baked_path": "",
		"wb": null,
		"root": root,
	}


func _on_scene_changed(_scene_root: Node) -> void:
	_end_brush_stroke()
	_hide_brush_preview()
	_sync_map_dropdown_to_open_scene()
	_refresh_override_badge()
	_refresh_ambiance_dropdown()
	_on_selection_changed()


func _refresh_ambiance_dropdown() -> void:
	if _ambiance_opt == null:
		return
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return
	var wb := _find_world_builder_in_scene(root)
	if wb != null and wb.ambiance_preset >= 0:
		_ambiance_opt.selected = clampi(wb.ambiance_preset, 0, LevelAmbiance.PRESET_NAMES.size() - 1)
		return
	_ambiance_opt.selected = clampi(LevelAmbiance.detect_preset_from_scene(root), 0, LevelAmbiance.PRESET_NAMES.size() - 1)


func _action_apply_ambiance() -> void:
	var ctx := _detect_current_map_context()
	var root := ctx.get("root", null) as Node
	if root == null:
		_set_status("Open a level scene first.")
		return
	var preset_idx := _ambiance_opt.selected if _ambiance_opt != null else 0
	var mk := String(ctx.get("map_key", ""))
	if bool(ctx.get("is_baked_scene", false)):
		LevelPatchSystem.save_ambiance_override(mk, preset_idx)
		LevelAmbiance.apply_preset_to_scene(root, preset_idx)
		EditorInterface.save_scene()
		_set_status("Saved ambiance '%s' for [%s]." % [LevelAmbiance.PRESET_NAMES[preset_idx], mk])
		return
	var wb := ctx.get("wb", null) as BrutalistWorldBuilder
	var ur := get_undo_redo()
	ur.create_action("Change Level Ambiance")
	if wb != null:
		ur.add_do_property(wb, &"ambiance_preset", preset_idx)
		ur.add_undo_property(wb, &"ambiance_preset", wb.ambiance_preset)
	ur.add_do_method(self, &"_apply_ambiance_now", root, preset_idx)
	ur.add_undo_method(self, &"_apply_ambiance_now", root, LevelAmbiance.detect_preset_from_scene(root))
	ur.commit_action()
	if not mk.is_empty() and (wb == null or wb.map_mode != "custom"):
		LevelPatchSystem.save_ambiance_override(mk, preset_idx)
	EditorInterface.save_scene()
	_set_status("Applied & saved ambiance: %s" % LevelAmbiance.PRESET_NAMES[preset_idx])


func _apply_ambiance_now(root: Node, preset_idx: int) -> void:
	LevelAmbiance.apply_preset_to_scene(root, preset_idx)


func _action_generate_background() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_set_status("Open a 3D level scene first.")
		return
	var wb := _find_world_builder_in_scene(root)
	var parent: Node = wb if wb != null else root
	var old_bg := parent.get_node_or_null("AutoBackgroundSkyline")
	var density := _bg_density_opt.selected if _bg_density_opt != null else 1
	var style_i := _bg_style_opt.selected if _bg_style_opt != null else 0
	var new_bg: Node3D = LEVEL_CREATOR_SCRIPT.generate_background_skyline(root, density, Callable(self, &"_get_material"), style_i)

	var ur := get_undo_redo()
	ur.create_action("Generate Distant Background Skyline")
	if old_bg != null:
		ur.add_do_method(parent, &"remove_child", old_bg)
		ur.add_undo_method(parent, &"add_child", old_bg, true)
		ur.add_undo_method(self, &"_assign_owners_for_undo", old_bg, root)
		ur.add_undo_reference(old_bg)
	ur.add_do_method(parent, &"add_child", new_bg, true)
	ur.add_do_method(self, &"_assign_owners_for_undo", new_bg, root)
	ur.add_do_reference(new_bg)
	ur.add_undo_method(parent, &"remove_child", new_bg)
	ur.commit_action()
	var sname: String = LEVEL_CREATOR_SCRIPT.BG_STYLE_NAMES[clampi(style_i, 0, LEVEL_CREATOR_SCRIPT.BG_STYLE_NAMES.size() - 1)]
	var dname: String = ["Minimal", "Standard", "Dense"][clampi(density, 0, 2)]
	_set_status("Generated %s BG (%s, %d structures)." % [sname, dname, new_bg.get_child_count()])


func _action_clear_background() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return
	var bg := root.find_child("AutoBackgroundSkyline", true, false)
	if bg == null or bg.get_parent() == null:
		_set_status("No AutoBackgroundSkyline found in scene.")
		return
	var parent := bg.get_parent()
	var ur := get_undo_redo()
	ur.create_action("Clear Distant Background Skyline")
	ur.add_do_method(parent, &"remove_child", bg)
	ur.add_undo_method(parent, &"add_child", bg, true)
	ur.add_undo_method(self, &"_assign_owners_for_undo", bg, root)
	ur.add_undo_reference(bg)
	ur.commit_action()
	_set_status("Cleared AutoBackgroundSkyline.")


func _refresh_override_badge() -> void:
	if _override_label == null:
		return
	var ctx := _detect_current_map_context()
	var mk := String(ctx.get("map_key", ""))
	if mk.is_empty():
		_override_label.text = "Overrides: (open a map or baked scene)"
		return
	var s := LevelPatchSystem.get_patch_summary(mk)
	_override_label.text = "[%s] %d mod | %d add | %d del" % [mk, int(s["modified"]), int(s["added"]), int(s["deleted"])]


func _action_bake_current_map() -> void:
	var ctx := _detect_current_map_context()
	var wb := ctx.get("wb", null) as BrutalistWorldBuilder
	if wb == null:
		_set_status("Open a procedural map (Course 1/2/3/Sandbox) first to bake.")
		return
	if wb.map_mode == "custom":
		_set_status("Custom levels are already directly editable.")
		return
	var baked_p := wb.bake_to_editable_scene()
	EditorInterface.save_scene()
	var fs := EditorInterface.get_resource_filesystem()
	if fs != null:
		fs.scan()
	if ResourceLoader.exists(baked_p):
		EditorInterface.open_scene_from_path(baked_p)
	_refresh_override_badge()
	_set_status("Baked & opened " + baked_p + ". Edit freely, then Sync or Revert -> Code!")


func _action_sync_baked_to_code() -> void:
	var ctx := _detect_current_map_context()
	var mk := String(ctx.get("map_key", ""))
	if mk.is_empty():
		_set_status("Open a baked scene or map scene first.")
		return
	EditorInterface.save_scene()
	var stats: Dictionary = {}
	if bool(ctx.get("is_baked_scene", false)):
		var root_n := ctx.get("root", null) as Node3D
		if root_n != null:
			stats = LevelPatchSystem.sync_baked_to_patch(root_n, mk)
	else:
		var wb := ctx.get("wb", null) as BrutalistWorldBuilder
		if wb != null:
			stats = wb.sync_baked_edits_to_code()
	var fs := EditorInterface.get_resource_filesystem()
	if fs != null:
		fs.scan()
	_refresh_override_badge()
	_set_status("Synced [%s] -> code: %d mod, %d add, %d del." % [mk, int(stats.get("modified", 0)), int(stats.get("added", 0)), int(stats.get("deleted", 0))])


func _action_revert_keep_edits() -> void:
	var ctx := _detect_current_map_context()
	var mk := String(ctx.get("map_key", ""))
	if mk.is_empty():
		_set_status("Open a baked scene or map scene first.")
		return
	EditorInterface.save_scene()
	if bool(ctx.get("is_baked_scene", false)):
		var root_n := ctx.get("root", null) as Node3D
		var stats := LevelPatchSystem.sync_baked_to_patch(root_n, mk) if root_n != null else {}
		var parent_sc := String(ctx.get("scene_path", ""))
		if not parent_sc.is_empty() and ResourceLoader.exists(parent_sc):
			EditorInterface.open_scene_from_path(parent_sc)
			var new_root := EditorInterface.get_edited_scene_root()
			var wb2 := _find_world_builder_in_scene(new_root)
			if wb2 != null:
				wb2.revert_to_procedural(false)
				EditorInterface.save_scene()
		_refresh_override_badge()
		_set_status("Reverted [%s] to code WITH edits (%d mod, %d add, %d del)!" % [mk, int(stats.get("modified", 0)), int(stats.get("added", 0)), int(stats.get("deleted", 0))])
		return

	var wb := ctx.get("wb", null) as BrutalistWorldBuilder
	if wb != null:
		var stats := wb.revert_to_procedural(true)
		EditorInterface.save_scene()
		_refresh_override_badge()
		_set_status("Reverted [%s] to code WITH edits (%d mod, %d add, %d del)!" % [mk, int(stats.get("modified", 0)), int(stats.get("added", 0)), int(stats.get("deleted", 0))])


func _action_prompt_clear_overrides() -> void:
	var ctx := _detect_current_map_context()
	if String(ctx.get("map_key", "")).is_empty():
		_set_status("Open a map or baked scene first.")
		return
	if _clear_ovr_dialog != null:
		_clear_ovr_dialog.popup_centered()


func _on_confirm_clear_overrides() -> void:
	var ctx := _detect_current_map_context()
	var mk := String(ctx.get("map_key", ""))
	if mk.is_empty():
		return
	var wb := ctx.get("wb", null) as BrutalistWorldBuilder
	if wb != null:
		wb.clear_code_overrides()
		EditorInterface.save_scene()
	else:
		LevelPatchSystem.clear_patch(mk)
		var parent_sc := String(ctx.get("scene_path", ""))
		if not parent_sc.is_empty() and ResourceLoader.exists(parent_sc):
			EditorInterface.open_scene_from_path(parent_sc)
			var new_wb := _find_world_builder_in_scene(EditorInterface.get_edited_scene_root())
			if new_wb != null:
				new_wb.clear_code_overrides()
				EditorInterface.save_scene()
	_refresh_override_badge()
	_set_status("Cleared overrides for [%s]; restored pure procedural code." % mk)


func _open_new_level_dialog() -> void:
	if _new_lvl_dialog != null:
		var next_num := 4 + LEVEL_CREATOR_SCRIPT.load_custom_levels_list().size()
		_new_lvl_name.text = "Course %d" % next_num
		_new_lvl_dialog.popup_centered()


func _on_confirm_create_level() -> void:
	var lvl_name := _new_lvl_name.text.strip_edges()
	var is_c := _new_lvl_course_chk.button_pressed
	var tpl := _new_lvl_tpl_opt.selected
	var mood := _new_lvl_mood_opt.selected
	var auto_bg := _new_lvl_bg_chk.button_pressed if _new_lvl_bg_chk != null else true
	var bg_style := _new_lvl_bg_style_opt.selected if _new_lvl_bg_style_opt != null else 0
	var res: Dictionary = LEVEL_CREATOR_SCRIPT.create_new_level(lvl_name, is_c, tpl, mood, Callable(self, &"_get_material"), auto_bg, bg_style)
	if not bool(res.get("ok", false)):
		_set_status("Failed creating level: " + String(res.get("error", "unknown")))
		return
	var fs := EditorInterface.get_resource_filesystem()
	if fs != null:
		fs.scan()
	var scene_p := String(res["scene"])
	_refresh_map_dropdown()
	EditorInterface.open_scene_from_path(scene_p)
	_set_status("Created & opened new level: " + scene_p + " (also added to Main Menu!)")


func _ensure_delete_dialogs() -> void:
	var base := EditorInterface.get_base_control()
	if base == null:
		return
	if _delete_lvl_dialog == null or not is_instance_valid(_delete_lvl_dialog):
		_delete_lvl_dialog = ConfirmationDialog.new()
		_delete_lvl_dialog.title = "Delete Custom Level?"
		_delete_lvl_dialog.ok_button_text = "Delete Permanently"
		_delete_lvl_dialog.confirmed.connect(_on_confirm_delete_level)
		base.add_child(_delete_lvl_dialog)
	if _info_dialog == null or not is_instance_valid(_info_dialog):
		_info_dialog = AcceptDialog.new()
		_info_dialog.title = "Brutal Level Editor"
		base.add_child(_info_dialog)


func _action_prompt_delete_level() -> void:
	_ensure_delete_dialogs()
	var selected_entry: Dictionary = {}
	var idx := _map_opt.selected if _map_opt != null else -1
	if idx >= 0 and idx < _map_entries.size() and bool(_map_entries[idx].get("is_custom", false)):
		selected_entry = _map_entries[idx]
	else:
		var root := EditorInterface.get_edited_scene_root()
		var cur_p := root.scene_file_path if root != null else ""
		for e in _map_entries:
			if bool(e.get("is_custom", false)) and String(e.get("scene", "")) == cur_p:
				selected_entry = e
				break

	if selected_entry.is_empty():
		_set_status("Built-in maps cannot be deleted. Select a [Custom] level in the dropdown first.")
		if _info_dialog != null:
			_info_dialog.dialog_text = "Built-in maps (Course 1–3, Sandbox, Main) cannot be deleted.\n\nSelect a [Custom] level in the map dropdown (or open it) to delete it."
			_info_dialog.popup_centered()
		return

	_pending_delete_id = String(selected_entry["id"])
	var lvl_name := String(selected_entry["name"])
	var sc_path := String(selected_entry["scene"])
	if _delete_lvl_dialog != null:
		_delete_lvl_dialog.dialog_text = "Permanently delete %s?\n\nFile: %s\n\nThis cannot be undone and will also remove it from Main Menu -> Courses." % [lvl_name, sc_path]
		_delete_lvl_dialog.popup_centered()


func _on_confirm_delete_level() -> void:
	if _pending_delete_id.is_empty():
		return
	var target_id := _pending_delete_id
	_pending_delete_id = ""
	var target_scene := ""
	for e in _map_entries:
		if String(e.get("id", "")) == target_id:
			target_scene = String(e.get("scene", ""))
			break
	var cur_root := EditorInterface.get_edited_scene_root()
	if cur_root != null and not target_scene.is_empty() and cur_root.scene_file_path == target_scene:
		if ResourceLoader.exists("res://scenes/maps/sandbox.tscn"):
			EditorInterface.open_scene_from_path("res://scenes/maps/sandbox.tscn")
	var res: Dictionary = LEVEL_CREATOR_SCRIPT.delete_custom_level(target_id)
	if not bool(res.get("ok", false)):
		_set_status("Delete failed: " + String(res.get("error", "unknown")))
		return
	var fs := EditorInterface.get_resource_filesystem()
	if fs != null:
		fs.scan()
	_refresh_map_dropdown()
	_refresh_override_badge()
	_set_status("Deleted custom level: %s (%s)" % [String(res["name"]), String(res["scene"])])


func _write_quick_test_and_play(spawn_pos: Vector3, yaw_deg: float) -> void:
	var ctx := _detect_current_map_context()
	var root := ctx.get("root", null) as Node
	if root == null:
		_set_status("Open a level scene first.")
		return
	EditorInterface.save_scene()
	var playable_scene := String(ctx.get("scene_path", ""))
	if bool(ctx.get("is_baked_scene", false)):
		var mk := String(ctx.get("map_key", ""))
		if root is Node3D and not mk.is_empty():
			LevelPatchSystem.sync_baked_to_patch(root as Node3D, mk)
			_refresh_override_badge()
	if playable_scene.is_empty() or not ResourceLoader.exists(playable_scene):
		_set_status("Save this scene as a playable map before testing.")
		return

	var cfg := ConfigFile.new()
	cfg.set_value("quick_test", "timestamp", int(Time.get_unix_time_from_system()))
	cfg.set_value("quick_test", "pos", spawn_pos)
	cfg.set_value("quick_test", "yaw_deg", yaw_deg)
	var spd_val := float(_test_speed_opt.get_selected_id()) if _test_speed_opt != null else 0.0
	var perk_val := int(_test_perk_opt.get_selected_id()) if _test_perk_opt != null else -1
	cfg.set_value("quick_test", "start_speed", spd_val)
	cfg.set_value("quick_test", "perk_type", perk_val)
	cfg.save(QUICK_TEST_CFG_PATH)

	EditorInterface.play_custom_scene(playable_scene)
	_set_status("Quick-testing at (%.1f, %.1f, %.1f) yaw=%.0f [R to retry section]" % [spawn_pos.x, spawn_pos.y, spawn_pos.z, yaw_deg])


func _action_quick_test_from_cam() -> void:
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if vp == null or vp.get_camera_3d() == null:
		_set_status("No 3D editor camera found.")
		return
	var cam := vp.get_camera_3d()
	var pos := cam.global_position
	var world3d := vp.find_world_3d()
	if world3d != null:
		var space := world3d.direct_space_state
		var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3(0.0, -14.0, 0.0), 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			pos = (hit["position"] as Vector3) + Vector3(0.0, 0.2, 0.0)
	var fwd := -cam.global_basis.z
	var yaw := rad_to_deg(atan2(-fwd.x, -fwd.z))
	_write_quick_test_and_play(pos, yaw)


func _find_quick_test_marker(root: Node) -> QuickTestMarker:
	if root == null:
		return null
	var sel := EditorInterface.get_selection()
	if sel != null:
		for n in sel.get_selected_nodes():
			if n is QuickTestMarker:
				return n as QuickTestMarker
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is QuickTestMarker:
			return cur as QuickTestMarker
		for ch in cur.get_children():
			stack.append(ch)
	return null


func _action_quick_test_at_selected() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_set_status("Open a level scene first.")
		return
	var marker := _find_quick_test_marker(root)
	if marker != null:
		var m_fwd := -marker.global_basis.z
		var m_yaw := rad_to_deg(atan2(-m_fwd.x, -m_fwd.z))
		_write_quick_test_and_play(marker.global_position + Vector3(0.0, 0.15, 0.0), m_yaw)
		return
	var sel := EditorInterface.get_selection()
	if sel == null or sel.get_selected_nodes().is_empty():
		_set_status("No spawn cylinder placed yet — click 'Move Spawn Here' first (or select a 3D node).")
		return
	var n3 := sel.get_selected_nodes()[0] as Node3D
	if n3 == null:
		_set_status("Selected node is not a Node3D.")
		return
	var top_offset := Vector3(0.0, 2.2, 0.0)
	var pair := _find_box_mesh_and_shape(n3)
	if pair["mesh"] != null:
		top_offset.y = (pair["mesh"] as BoxMesh).size.y * 0.5 + 0.3
	var fwd := -n3.global_basis.z
	var yaw := rad_to_deg(atan2(-fwd.x, -fwd.z))
	_write_quick_test_and_play(n3.global_position + top_offset, yaw)


func _action_play_full_level() -> void:
	var ctx := _detect_current_map_context()
	var playable := String(ctx.get("scene_path", ""))
	if playable.is_empty() or not ResourceLoader.exists(playable):
		_set_status("Open a playable map scene first.")
		return
	EditorInterface.save_scene()
	if FileAccess.file_exists(QUICK_TEST_CFG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(QUICK_TEST_CFG_PATH))
	EditorInterface.play_custom_scene(playable)
	_set_status("Launching full level: " + playable)


func _action_move_player_spawn_here() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_set_status("Open a level scene first.")
		return
	var spawn_world := _get_placement_pos(false)
	var yaw := _get_cam_yaw_snapped()
	var existing := _find_quick_test_marker(root)
	var ur := get_undo_redo()
	if existing != null:
		var p3 := existing.get_parent() as Node3D
		var local_pos := p3.to_local(spawn_world) if p3 != null else spawn_world
		ur.create_action("Move Test Spawn Cylinder")
		ur.add_do_property(existing, &"position", local_pos)
		ur.add_undo_property(existing, &"position", existing.position)
		ur.add_do_property(existing, &"rotation_degrees", Vector3(0.0, yaw, 0.0))
		ur.add_undo_property(existing, &"rotation_degrees", existing.rotation_degrees)
		ur.commit_action()
		var sel := EditorInterface.get_selection()
		if sel != null:
			sel.clear()
			sel.add_node(existing)
		_set_status("Moved Test Spawn Cylinder to (%.1f, %.1f, %.1f) yaw=%.0f" % [spawn_world.x, spawn_world.y, spawn_world.z, yaw])
		return

	var parent := _get_spawn_parent(root)
	var marker := QuickTestMarker.new()
	marker.name = "QuickTestSpawnMarker"
	marker.position = (parent as Node3D).to_local(spawn_world) if parent is Node3D else spawn_world
	marker.rotation_degrees = Vector3(0.0, yaw, 0.0)
	ur.create_action("Place Test Spawn Cylinder")
	ur.add_do_method(parent, &"add_child", marker, true)
	ur.add_do_method(self, &"_assign_owners_for_undo", marker, root)
	ur.add_do_reference(marker)
	ur.add_undo_method(parent, &"remove_child", marker)
	ur.commit_action()
	var sel2 := EditorInterface.get_selection()
	if sel2 != null:
		sel2.clear()
		sel2.add_node(marker)
	_set_status("Placed Test Spawn Cylinder at (%.1f, %.1f, %.1f) yaw=%.0f" % [spawn_world.x, spawn_world.y, spawn_world.z, yaw])


func _action_validate_level() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_set_status("Open a level scene to validate.")
		return
	var issues: Array[String] = []
	var starts := 0
	var finishes := 0
	var cp_indices: Dictionary = {}
	var trig_ids: Dictionary = {}
	var bar_ids: Dictionary = {}
	var enemy_arenas: Dictionary = {}
	var rail_bad := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is CheckpointGate:
			var cg := cur as CheckpointGate
			if cg.is_start_gate:
				starts += 1
			elif cg.is_finish_gate:
				finishes += 1
			else:
				if cp_indices.has(cg.checkpoint_index):
					issues.append("Duplicate checkpoint_index %d" % cg.checkpoint_index)
				cp_indices[cg.checkpoint_index] = true
		elif cur is ArenaTrigger:
			trig_ids[(cur as ArenaTrigger).arena_id] = true
		elif cur is ArenaBarrier:
			bar_ids[(cur as ArenaBarrier).arena_id] = true
		elif cur is KineticEnemy:
			var aid := (cur as KineticEnemy).arena_id
			if not aid.is_empty():
				enemy_arenas[aid] = true
		elif cur is GrindRail:
			var gr := cur as GrindRail
			if gr.curve == null or gr.curve.point_count < 2 or gr.get_rail_length() < 1.0:
				rail_bad += 1

	if starts == 0:
		issues.append("No Start Gate found")
	if finishes == 0:
		issues.append("No Finish Gate found")
	if rail_bad > 0:
		issues.append("%d GrindRail(s) have <2 points or <1m length" % rail_bad)
	for aid in bar_ids.keys():
		if not trig_ids.has(aid):
			issues.append("ArenaBarrier '%s' missing ArenaTrigger" % String(aid))
	for aid in enemy_arenas.keys():
		if not trig_ids.has(aid) and not bar_ids.has(aid):
			issues.append("Enemy arena_id '%s' has no trigger/barrier" % String(aid))

	if issues.is_empty():
		_set_status("Validation PASSED! (%d start, %d CP, %d finish, %d arenas)" % [starts, cp_indices.size(), finishes, trig_ids.size()])
	else:
		_set_status("Issues (%d): %s" % [issues.size(), "; ".join(issues)])


func _get_snap_step() -> float:
	if _snap_opt == null:
		return 1.0
	match _snap_opt.selected:
		1:
			return 0.25
		2:
			return 0.5
		3:
			return 1.0
		4:
			return 2.0
		5:
			return 4.0
		_:
			return 0.0


func _snap_vec3(v: Vector3) -> Vector3:
	var step := _get_snap_step()
	if step <= 0.0:
		return v
	return Vector3(snappedf(v.x, step), snappedf(v.y, step), snappedf(v.z, step))


func _get_cam_yaw_snapped() -> float:
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if vp != null and vp.get_camera_3d() != null:
		var f := -vp.get_camera_3d().global_basis.z
		var yaw := rad_to_deg(atan2(-f.x, -f.z))
		return snappedf(yaw, 45.0)
	return 0.0


func _get_placement_pos(lift_half_y: bool = false, half_y: float = 0.0) -> Vector3:
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if vp != null and vp.get_camera_3d() != null:
		var cam := vp.get_camera_3d()
		var fwd := -cam.global_basis.z
		var use_ray := (_place_mode_opt == null or _place_mode_opt.selected == 0)
		if use_ray:
			var w3d := vp.find_world_3d()
			if w3d != null:
				var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * 80.0, 1)
				q.collide_with_areas = false
				q.collide_with_bodies = true
				var hit := w3d.direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					var p: Vector3 = hit["position"]
					if lift_half_y:
						p.y += half_y
					return _snap_vec3(p)
		var fallback := cam.global_position + fwd * 14.0
		return _snap_vec3(fallback)
	return Vector3.ZERO


func _get_spawn_parent(scene_root: Node) -> Node:
	var sel := EditorInterface.get_selection()
	if sel != null and not sel.get_selected_nodes().is_empty():
		var first := sel.get_selected_nodes()[0]
		if first == scene_root:
			var custom_n := scene_root.find_child("CustomLevel", true, false)
			if custom_n != null:
				return custom_n
			return scene_root
		if first is Node3D and not (
			first is StaticBody3D
			or first is Area3D
			or first is MeshInstance3D
			or first is GrindRail
			or first is GrappleAnchor
			or first is PerkPickup
			or first is KineticEnemy
			or first is ArenaBarrier
			or first is PropSprite25D
			or first is Label3D
		):
			return first
		if first.get_parent() != null and first.get_parent() is Node3D:
			return first.get_parent()
	for name_try: String in ["CustomLevel", "Course1", "Course2", "Course3", "Sandbox"]:
		var n := scene_root.find_child(name_try, true, false)
		if n != null:
			return n
	return scene_root


func _get_material(key: String) -> Material:
	if _mat_cache.has(key) and is_instance_valid(_mat_cache[key]):
		return _mat_cache[key] as Material
	var root := EditorInterface.get_edited_scene_root()
	var wb := _find_world_builder_in_scene(root)
	if wb != null:
		var wb_mat := wb.get_material_by_key(key)
		if wb_mat != null:
			wb_mat.set_meta(&"brutal_mat_key", key)
			_mat_cache[key] = wb_mat
			return wb_mat
	var path := "res://materials/%s.tres" % key
	if ResourceLoader.exists(path):
		var loaded := ResourceLoader.load(path) as Material
		if loaded != null:
			loaded.set_meta(&"brutal_mat_key", key)
			_mat_cache[key] = loaded
			return loaded
	var sh := ResourceLoader.load(GRID_SHADER_PATH) as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	match key:
		"dark_concrete":
			sm.set_shader_parameter(&"base_color", Color(0.28, 0.29, 0.31))
			sm.set_shader_parameter(&"surface_mode", 0)
		"light_concrete":
			sm.set_shader_parameter(&"base_color", Color(0.64, 0.65, 0.66))
			sm.set_shader_parameter(&"surface_mode", 0)
		"wallrun":
			sm.set_shader_parameter(&"base_color", Color(0.42, 0.44, 0.45))
			sm.set_shader_parameter(&"accent_color", Color(0.88, 0.64, 0.26))
			sm.set_shader_parameter(&"surface_mode", 1)
		"bounce":
			sm.set_shader_parameter(&"base_color", Color(0.24, 0.34, 0.38))
			sm.set_shader_parameter(&"accent_color", Color(0.26, 0.84, 0.88))
			sm.set_shader_parameter(&"surface_mode", 2)
		"slide_hazard":
			sm.set_shader_parameter(&"base_color", Color(0.32, 0.26, 0.26))
			sm.set_shader_parameter(&"accent_color", Color(0.84, 0.28, 0.22))
			sm.set_shader_parameter(&"surface_mode", 3)
		"checkpoint":
			sm.set_shader_parameter(&"base_color", Color(0.34, 0.42, 0.44))
			sm.set_shader_parameter(&"accent_color", Color(0.34, 0.84, 0.84))
			sm.set_shader_parameter(&"surface_mode", 4)
		"finish":
			sm.set_shader_parameter(&"base_color", Color(0.48, 0.44, 0.36))
			sm.set_shader_parameter(&"accent_color", Color(0.92, 0.76, 0.34))
			sm.set_shader_parameter(&"surface_mode", 4)
		_:
			sm.set_shader_parameter(&"base_color", Color(0.52, 0.53, 0.55))
			sm.set_shader_parameter(&"surface_mode", 0)
	sm.set_meta(&"brutal_mat_key", key)
	_mat_cache[key] = sm
	return sm


func _assign_owners_for_undo(node: Node, owner_root: Node) -> void:
	node.owner = owner_root
	if not node.scene_file_path.is_empty() and node != owner_root:
		return
	if (
		node is GrindRail
		or node is GrappleAnchor
		or node is PerkPickup
		or node is KineticEnemy
		or node is ArenaBarrier
		or node is ArenaTrigger
		or node is WaveArena
		or node is TutorialPromptZone
		or node is VoidUpdraft
		or node is SpeedArrestor
		or node is PropSprite25D
		or node is SupportLines
		or node is BrushGrassPatch
		or node is SurfacePatch
		or node is MoodyBush
		or node is QuickTestMarker
	):
		return
	for child in node.get_children():
		_assign_owners_for_undo(child, owner_root)


func _commit_spawn(node: Node3D, action_name: String, lift_half_y: bool = false, half_y: float = 0.0) -> void:
	var scene_root := EditorInterface.get_edited_scene_root()
	if scene_root == null:
		_set_status("Open a 3D map or baked scene first!")
		node.queue_free()
		return
	if node.get_child_count() > 0:
		node.set_meta(&"_edit_group_", true)

	var replace_target: Node3D = null
	var sel := EditorInterface.get_selection()
	if _spawn_replace_chk != null and _spawn_replace_chk.button_pressed and sel != null and not sel.get_selected_nodes().is_empty():
		var cand := sel.get_selected_nodes()[0] as Node3D
		if cand != null and cand != scene_root and not (cand is BrutalistWorldBuilder) and cand.get_parent() != null:
			replace_target = cand

	var parent: Node = replace_target.get_parent() if replace_target != null else _get_spawn_parent(scene_root)
	var world_pos := Vector3.ZERO
	if replace_target != null:
		node.position = replace_target.position
		node.rotation = replace_target.rotation
		world_pos = replace_target.global_position
	else:
		world_pos = _get_placement_pos(lift_half_y, half_y)
		if parent is Node3D:
			node.position = (parent as Node3D).to_local(world_pos)
		else:
			node.position = world_pos

	var ur := get_undo_redo()
	ur.create_action(("Replace with " + node.name) if replace_target != null else action_name)
	if replace_target != null:
		ur.add_do_method(parent, &"remove_child", replace_target)
		ur.add_undo_method(parent, &"add_child", replace_target, true)
		ur.add_undo_method(self, &"_assign_owners_for_undo", replace_target, scene_root)
		ur.add_undo_reference(replace_target)
	ur.add_do_method(parent, &"add_child", node, true)
	ur.add_do_method(self, &"_assign_owners_for_undo", node, scene_root)
	ur.add_do_reference(node)
	ur.add_undo_method(parent, &"remove_child", node)
	ur.commit_action()

	if sel != null:
		sel.clear()
		sel.add_node(node)
	if replace_target != null:
		_set_status("Replaced %s with %s" % [replace_target.name, node.name])
	else:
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


func _attach_support_lines(target: Node3D, mode: int, offset_y: float = 0.0, thickness: float = 0.14) -> SupportLines:
	var existing := target.get_node_or_null("SupportLines") as SupportLines
	if existing != null:
		existing.line_mode = mode
		existing.anchor_offset_y = offset_y
		existing.line_thickness = thickness
		existing.rebuild()
		return existing
	var sl := SupportLines.new()
	sl.name = "SupportLines"
	sl.line_mode = mode
	sl.anchor_offset_y = offset_y
	sl.line_thickness = thickness
	target.add_child(sl)
	return sl


func _refresh_child_support_lines(node: Node) -> void:
	if node == null:
		return
	for ch in node.get_children():
		if ch is SupportLines:
			(ch as SupportLines).rebuild()


func _spawn_block(mat_key: String, size: Vector3, node_name: String) -> void:
	var body := _make_static_box(node_name, size, mat_key)
	body.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	if node_name == "WallRun" or mat_key == "wallrun":
		_attach_support_lines(body, SupportLines.MODE_WALLRUN, 0.0, 0.15)
	_commit_spawn(body, "Spawn " + node_name, true, size.y * 0.5)


func _spawn_ping_pong_walls() -> void:
	var grp := Node3D.new()
	grp.name = "WallRunPingPong"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var w1 := _make_static_box("WallRun", Vector3(1.4, 8.0, 20.0), "wallrun")
	w1.position = Vector3(-5.5, 4.0, -10.0)
	_attach_support_lines(w1, SupportLines.MODE_WALLRUN, 0.0, 0.15)
	grp.add_child(w1)
	var w2 := _make_static_box("WallRun", Vector3(1.4, 8.0, 20.0), "wallrun")
	w2.position = Vector3(5.5, 4.5, -28.0)
	_attach_support_lines(w2, SupportLines.MODE_WALLRUN, 0.0, 0.15)
	grp.add_child(w2)
	var w3 := _make_static_box("WallRun", Vector3(1.4, 8.0, 20.0), "wallrun")
	w3.position = Vector3(-5.5, 5.0, -46.0)
	_attach_support_lines(w3, SupportLines.MODE_WALLRUN, 0.0, 0.15)
	grp.add_child(w3)
	_commit_spawn(grp, "Spawn Ping-Pong Walls")


func _spawn_ramp() -> void:
	var body := _make_static_box("Ramp", Vector3(12.0, 2.0, 28.0), "light_concrete")
	body.rotation_degrees = Vector3(-24.0, _get_cam_yaw_snapped(), 0.0)
	_attach_support_lines(body, SupportLines.MODE_FOUR_CORNERS, 0.0, 0.15)
	_commit_spawn(body, "Spawn Downhill Ramp", true, 1.0)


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


func _spawn_starting_room_kit() -> void:
	var kit := Node3D.new()
	kit.name = "StartingRoomKit"
	kit.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	LEVEL_CREATOR_SCRIPT._make_starting_room(
		kit,
		_get_material("concrete"),
		_get_material("dark_concrete"),
		_get_material("light_concrete"),
		_get_material("slide_hazard"),
		1,
		"NEW COURSE",
		2
	)
	_commit_spawn(kit, "Spawn Starting Room Kit")


func _spawn_bounce_pad() -> void:
	var area := Area3D.new()
	area.name = "BouncePad"
	area.set_script(ResourceLoader.load(BOUNCE_PAD_SCRIPT_PATH))
	area.collision_layer = 0
	area.collision_mask = 2
	var yaw := _get_cam_yaw_snapped()
	var fwd := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.FORWARD
	area.set(&"launch_direction", (fwd * 0.76 + Vector3.UP * 0.65).normalized())
	area.set(&"base_impulse", 26.0)
	area.set(&"preserve_momentum_ratio", 0.82)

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
	rail.rail_color = Color(0.24, 0.56, 0.58)
	var c := Curve3D.new()
	c.bake_interval = 0.45
	c.add_point(Vector3(0.0, 0.0, 0.0))
	c.add_point(Vector3(0.0, 0.0, -16.0))
	c.add_point(Vector3(4.0, 0.0, -32.0))
	rail.curve = GrindRail.smooth_curve_handles(c, 0.35)
	rail.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(rail, "Spawn Grind Rail", true, 1.2)


func _spawn_grapple_anchor() -> void:
	var anchor := GrappleAnchor.new()
	anchor.name = "GrappleAnchor"
	anchor.anchor_scale = 1.3
	_commit_spawn(anchor, "Spawn Grapple Anchor", true, 6.0)


func _spawn_checkpoint(is_start: bool, is_finish: bool) -> void:
	var mat_key := "slide_hazard" if is_start else ("finish" if is_finish else "checkpoint")
	var label_name := "StartGate" if is_start else ("FinishGate" if is_finish else "CheckpointGate")
	var cp_i := 0 if is_start else (99 if is_finish else 1)
	var yaw := _get_cam_yaw_snapped()
	var gate := LEVEL_CREATOR_SCRIPT._make_gate(
		label_name,
		Vector3.ZERO,
		cp_i,
		2,
		1,
		"COURSE",
		is_start,
		is_finish,
		_get_material(mat_key),
		_get_material("dark_concrete")
	)
	gate.rotation_degrees = Vector3(0.0, yaw, 0.0)
	gate.set(&"respawn_yaw_deg", yaw)
	_commit_spawn(gate, "Spawn " + label_name)


func _spawn_void_updraft() -> void:
	var vu := VoidUpdraft.new()
	vu.name = "VoidUpdraft"
	vu.field_size = Vector3(60.0, 8.0, 60.0)
	_commit_spawn(vu, "Spawn Void Updraft")


func _spawn_speed_arrestor() -> void:
	var sa := SpeedArrestor.new()
	sa.name = "SpeedArrestor"
	sa.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(sa, "Spawn Speed Arrestor")


func _spawn_arena_trigger() -> void:
	var tr := ArenaTrigger.new()
	tr.name = "ArenaTrigger"
	tr.arena_id = "custom_arena_1"
	tr.arena_title = "ARENA"
	tr.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(tr, "Spawn Arena Trigger")


func _spawn_wave_arena_trigger() -> void:
	var wa := WaveArena.new()
	wa.name = "WaveArena"
	wa.arena_id = "wave_arena_1"
	wa.arena_title = "WAVE ARENA"
	wa.wave_delay = 1.65
	wa.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(wa, "Spawn Wave Arena")


func _spawn_arena_barrier() -> void:
	var b := ArenaBarrier.new()
	b.name = "ArenaBarrier"
	b.arena_id = "custom_arena_1"
	b.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	_commit_spawn(b, "Spawn Arena Barrier")


func _spawn_arena_kit() -> void:
	var kit := Node3D.new()
	kit.name = "CombatArenaKit"
	kit.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var aid := "arena_%d" % (Time.get_ticks_msec() % 1000)

	var fl := _make_static_box("ArenaFloor", Vector3(42.0, 3.0, 44.0), "concrete")
	fl.position = Vector3(0.0, -1.5, -22.0)
	kit.add_child(fl)
	var c1 := _make_static_box("CoverLeft", Vector3(4.0, 5.0, 7.0), "dark_concrete")
	c1.position = Vector3(-10.0, 2.5, -20.0)
	kit.add_child(c1)
	var c2 := _make_static_box("CoverRight", Vector3(4.0, 5.0, 7.0), "dark_concrete")
	c2.position = Vector3(10.0, 2.5, -26.0)
	kit.add_child(c2)

	var tr := ArenaTrigger.new()
	tr.name = "ArenaTrigger"
	tr.arena_id = aid
	tr.arena_title = "COMBAT ARENA"
	tr.position = Vector3(0.0, 0.0, -3.0)
	tr.trigger_size = Vector3(18.0, 12.0, 4.0)
	kit.add_child(tr)

	var br := ArenaBarrier.new()
	br.name = "ArenaBarrier"
	br.arena_id = aid
	br.position = Vector3(0.0, 0.0, -44.0)
	br.bounds_center = Vector3(0.0, 12.0, -22.0)
	br.bounds_size = Vector3(42.0, 26.0, 44.0)
	kit.add_child(br)

	var p0 := PerkPickup.new()
	p0.name = "PerkSMG"
	p0.perk_type = 0
	p0.position = Vector3(-6.0, 0.0, -8.0)
	kit.add_child(p0)

	var p1 := PerkPickup.new()
	p1.name = "PerkShotgun"
	p1.perk_type = 2
	p1.position = Vector3(6.0, 0.0, -8.0)
	kit.add_child(p1)

	var e1 := KineticEnemy.new()
	e1.name = "ShockWraith"
	e1.enemy_type = 0
	e1.arena_id = aid
	e1.spawn_on_arena_enter = true
	e1.position = Vector3(-10.0, 2.0, -34.0)
	kit.add_child(e1)

	var e2 := KineticEnemy.new()
	e2.name = "AegisPylon"
	e2.enemy_type = 4
	e2.arena_id = aid
	e2.spawn_on_arena_enter = true
	e2.position = Vector3(10.0, 0.0, -34.0)
	kit.add_child(e2)

	_commit_spawn(kit, "Spawn Combat Arena Kit")


func _spawn_wave_arena_kit() -> void:
	var kit := Node3D.new()
	kit.name = "WaveArenaKit"
	kit.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var aid := "wave_arena_%d" % (Time.get_ticks_msec() % 1000)

	var fl := _make_static_box("ArenaFloor", Vector3(46.0, 3.0, 48.0), "concrete")
	fl.position = Vector3(0.0, -1.5, -24.0)
	kit.add_child(fl)
	var c1 := _make_static_box("CoverLeft", Vector3(4.2, 5.2, 7.5), "dark_concrete")
	c1.position = Vector3(-11.0, 2.6, -20.0)
	kit.add_child(c1)
	var c2 := _make_static_box("CoverRight", Vector3(4.2, 5.2, 7.5), "dark_concrete")
	c2.position = Vector3(11.0, 2.6, -28.0)
	kit.add_child(c2)

	var wa := WaveArena.new()
	wa.name = "WaveArena"
	wa.arena_id = aid
	wa.arena_title = "WAVE ARENA"
	wa.wave_delay = 1.65
	wa.position = Vector3(0.0, 0.0, -3.5)
	wa.trigger_size = Vector3(22.0, 14.0, 5.0)
	kit.add_child(wa)

	var br := ArenaBarrier.new()
	br.name = "ArenaBarrier"
	br.arena_id = aid
	br.position = Vector3(0.0, 0.0, -48.0)
	br.bounds_center = Vector3(0.0, 14.0, -24.0)
	br.bounds_size = Vector3(46.0, 30.0, 48.0)
	kit.add_child(br)

	var p0 := PerkPickup.new()
	p0.name = "PerkSMG"
	p0.perk_type = 0
	p0.position = Vector3(-7.0, 0.0, -8.0)
	kit.add_child(p0)

	var p1 := PerkPickup.new()
	p1.name = "PerkShotgun"
	p1.perk_type = 2
	p1.position = Vector3(7.0, 0.0, -8.0)
	kit.add_child(p1)

	var w0a := KineticEnemy.new()
	w0a.name = "Wave0_HollowOrbA"
	w0a.enemy_type = 7
	w0a.arena_id = aid
	w0a.wave_index = 0
	w0a.spawn_on_arena_enter = true
	w0a.position = Vector3(-9.0, 2.4, -34.0)
	kit.add_child(w0a)

	var w0b := KineticEnemy.new()
	w0b.name = "Wave0_ShockWraith"
	w0b.enemy_type = 0
	w0b.arena_id = aid
	w0b.wave_index = 0
	w0b.spawn_on_arena_enter = true
	w0b.position = Vector3(9.0, 2.0, -34.0)
	kit.add_child(w0b)

	var w1a := KineticEnemy.new()
	w1a.name = "Wave1_AegisPylon"
	w1a.enemy_type = 4
	w1a.arena_id = aid
	w1a.wave_index = 1
	w1a.spawn_on_arena_enter = true
	w1a.position = Vector3(0.0, 0.0, -39.0)
	kit.add_child(w1a)

	var w1b := KineticEnemy.new()
	w1b.name = "Wave1_LaserMonolith"
	w1b.enemy_type = 1
	w1b.arena_id = aid
	w1b.wave_index = 1
	w1b.spawn_on_arena_enter = true
	w1b.position = Vector3(-13.0, 0.0, -37.0)
	kit.add_child(w1b)

	_commit_spawn(kit, "Spawn Wave Arena Kit")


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
	_commit_spawn(lbl, "Spawn 3D Sign", true, 2.2)


func _spawn_perk(perk_type: int) -> void:
	var pickup := PerkPickup.new()
	pickup.name = "PerkPickup_" + str(perk_type)
	pickup.perk_type = perk_type
	pickup.respawn_time = 4.0
	_commit_spawn(pickup, "Spawn Perk Pickup")


func _spawn_upgrade_unlock(upgrade_id: String) -> void:
	var unlock := UpgradeUnlock.new()
	unlock.name = "UpgradeUnlock_" + upgrade_id
	unlock.upgrade_id = upgrade_id
	_commit_spawn(unlock, "Spawn Permanent Upgrade")


func _spawn_enemy(enemy_type: int) -> void:
	var enemy := KineticEnemy.new()
	enemy.name = "Enemy_" + str(enemy_type)
	enemy.enemy_type = enemy_type
	_commit_spawn(enemy, "Spawn Kinetic Enemy", true, 0.2)


func _spawn_selected_soviet_prop() -> void:
	var idx := _soviet_opt.selected if _soviet_opt != null else 0
	if idx < 0 or idx >= SOVIET_PROP_LIST.size():
		return
	var d := SOVIET_PROP_LIST[idx]
	var sp := PropSprite25D.new()
	sp.name = "Prop_" + String(d["label"]).replace(" ", "")
	sp.frame_paths = [String(d["path"])]
	sp.world_height = float(d["h"])
	sp.anim_fps = 0.0
	_commit_spawn(sp, "Spawn Soviet Prop")


func _spawn_lamp_25d() -> void:
	var sp := PropSprite25D.new()
	sp.name = "StreetLamp25D"
	sp.frame_paths = [
		"res://assets/sprites/props/tlmp/tlmpa0.png",
		"res://assets/sprites/props/tlmp/tlmpb0.png",
		"res://assets/sprites/props/tlmp/tlmpc0.png",
		"res://assets/sprites/props/tlmp/tlmpd0.png",
	]
	sp.world_height = 3.85
	sp.anim_fps = 4.5
	_commit_spawn(sp, "Spawn Street Lamp 2.5D")


func _spawn_fire_can_25d() -> void:
	var sp := PropSprite25D.new()
	sp.name = "FireCan25D"
	sp.frame_paths = [
		"res://assets/sprites/props/fcan/fcana0.png",
		"res://assets/sprites/props/fcan/fcanb0.png",
		"res://assets/sprites/props/fcan/fcanc0.png",
	]
	sp.world_height = 1.45
	sp.anim_fps = 7.5
	_commit_spawn(sp, "Spawn Fire Can 2.5D")


func _make_visual_box_editor(node_name: String, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_window_mat(lit: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if lit:
		m.albedo_color = Color(0.82, 0.72, 0.54)
		m.emission_enabled = true
		m.emission = Color(0.80, 0.70, 0.52)
		m.emission_energy_multiplier = 0.85
		m.roughness = 0.42
	else:
		m.albedo_color = Color(0.08, 0.09, 0.11)
		m.roughness = 0.25
		m.metallic = 0.22
	return m


func _spawn_wallrun_building() -> void:
	var grp := Node3D.new()
	grp.name = "WallRunBuilding"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)

	var span := 24.0
	var sy := 8.5
	var b_depth := 12.0
	var top_h := 12.5
	var bot_h := 360.0
	var full_h := top_h + bot_h
	var local_cy := (top_h - bot_h) * 0.5

	var bldg_mats := ["facade", "brick_facade", "cracked_wall", "blue_plaster", "damaged_concrete"]
	var bmat_k: String = bldg_mats[randi() % bldg_mats.size()]
	var body := _make_static_box("WallRun", Vector3(b_depth, full_h, span), bmat_k)
	body.position = Vector3(b_depth * 0.5, sy * 0.5 + local_cy, 0.0)
	grp.add_child(body)

	var roof := _make_static_box("RoofCornice", Vector3(b_depth + 0.9, 1.0, span + 0.9), "dark_concrete")
	roof.position = Vector3(b_depth * 0.5, sy * 0.5 + top_h + 0.5, 0.0)
	grp.add_child(roof)

	var ph := _make_static_box("RoofPenthouse", Vector3(5.6, 4.2, 5.4), "concrete")
	ph.position = Vector3(b_depth * 0.5, sy * 0.5 + top_h + 3.1, -span * 0.18)
	grp.add_child(ph)

	var m_dark := _get_material("dark_concrete")
	var m_dmg := _get_material("damaged_concrete")
	var m_w_dark := _make_window_mat(false)
	var m_w_lit := _make_window_mat(true)

	var face_x := -0.05
	for ly: float in [sy + 1.6, -1.6]:
		grp.add_child(_make_visual_box_editor("Ledge_%d" % int(ly > 0.0), Vector3(face_x - 0.34, ly, 0.0), Vector3(0.75, 0.36, span * 0.96), m_dark))

	var win_cnt := 5
	var floor_ys: Array[float] = [sy + 4.8, sy * 0.5, -5.2, -13.4, -21.6, -29.8, -38.0, -46.2, -54.4, -62.6, -70.8]
	for fi in range(floor_ys.size()):
		var fy: float = floor_ys[fi]
		for wi in range(win_cnt):
			var frac := (float(wi) + 0.5) / float(win_cnt) - 0.5
			var wz := frac * (span * 0.82)
			var wm: Material = m_w_lit if ((wi * 3 + fi * 5) % 7 == 0) else m_w_dark
			grp.add_child(_make_visual_box_editor("Win_%d_%d" % [fi, wi], Vector3(face_x, fy, wz), Vector3(0.10, 2.7, 2.4), wm))
			grp.add_child(_make_visual_box_editor("Sill_%d_%d" % [fi, wi], Vector3(face_x - 0.08, fy - 1.48, wz), Vector3(0.22, 0.24, 2.68), m_dmg))

	_commit_spawn(grp, "Spawn Wall-Run Building")


func _spawn_walljump_chimney() -> void:
	var grp := Node3D.new()
	grp.name = "WallJumpChimney"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var w1 := _make_static_box("WallRun", Vector3(1.4, 22.0, 12.0), "wallrun")
	w1.position = Vector3(-4.4, 11.0, 0.0)
	_attach_support_lines(w1, SupportLines.MODE_WALLRUN, 0.0, 0.15)
	grp.add_child(w1)
	var w2 := _make_static_box("WallRun", Vector3(1.4, 22.0, 12.0), "wallrun")
	w2.position = Vector3(4.4, 11.0, 0.0)
	_attach_support_lines(w2, SupportLines.MODE_WALLRUN, 0.0, 0.15)
	grp.add_child(w2)
	_commit_spawn(grp, "Spawn Wall-Jump Chimney")


func _spawn_suspended_platform() -> void:
	var body := _make_static_box("SuspendedPlatform", Vector3(14.0, 2.4, 18.0), "concrete")
	body.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var m_rust := _get_material("rust_steel")
	var m_metal := _get_material("metal_cladding")
	body.add_child(_make_visual_box_editor("TopRim", Vector3(0.0, 1.12, 0.0), Vector3(14.28, 0.24, 18.28), m_metal))
	for sx: float in [-4.8, 4.8]:
		body.add_child(_make_visual_box_editor("UnderBeam_%d" % int(sx > 0.0), Vector3(sx, -1.7, 0.0), Vector3(0.95, 1.0, 18.6), m_rust))
	_attach_support_lines(body, SupportLines.MODE_FOUR_CORNERS, 0.0, 0.15)
	_commit_spawn(body, "Spawn Suspended Platform", true, 1.2)


func _spawn_bounce_ramp_kit() -> void:
	var grp := Node3D.new()
	grp.name = "BounceLaunchKit"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var deck := _make_static_box("LaunchDeck", Vector3(12.0, 2.4, 14.0), "light_concrete")
	deck.position = Vector3(0.0, -1.2, 0.0)
	_attach_support_lines(deck, SupportLines.MODE_FOUR_CORNERS, 0.0, 0.15)
	grp.add_child(deck)

	var area := Area3D.new()
	area.name = "BouncePad"
	area.set_script(ResourceLoader.load(BOUNCE_PAD_SCRIPT_PATH))
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = Vector3(0.0, 0.0, -3.5)
	area.set(&"launch_direction", Vector3(0.0, 0.65, -0.76).normalized())
	area.set(&"base_impulse", 28.0)
	area.set(&"preserve_momentum_ratio", 0.85)
	var vis := _make_visual_box_editor("VisualPad", Vector3(0.0, 0.05, 0.0), Vector3(7.4, 0.08, 5.8), _get_material("bounce"))
	area.add_child(vis)
	var col := CollisionShape3D.new()
	col.name = "TriggerShape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(8.0, 1.5, 6.4)
	col.shape = bs
	col.position = Vector3(0.0, 0.65, 0.0)
	area.add_child(col)
	grp.add_child(area)
	_commit_spawn(grp, "Spawn Bounce Launch Kit")


func _spawn_slide_tunnel() -> void:
	var grp := Node3D.new()
	grp.name = "SlideTunnel"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var w := 10.0
	var clear_h := 1.38
	var len_z := 14.0
	var roof_h := 2.4
	var fl := _make_static_box("TunnelFloor", Vector3(w + 2.4, 1.6, len_z), "concrete")
	fl.position = Vector3(0.0, -0.8, 0.0)
	grp.add_child(fl)
	var lp := _make_static_box("LeftWall", Vector3(1.2, clear_h + roof_h, len_z), "dark_concrete")
	lp.position = Vector3(-w * 0.5 - 0.6, (clear_h + roof_h) * 0.5, 0.0)
	grp.add_child(lp)
	var rp := _make_static_box("RightWall", Vector3(1.2, clear_h + roof_h, len_z), "dark_concrete")
	rp.position = Vector3(w * 0.5 + 0.6, (clear_h + roof_h) * 0.5, 0.0)
	grp.add_child(rp)
	var roof := _make_static_box("TunnelCeiling", Vector3(w, roof_h, len_z), "dark_concrete")
	roof.position = Vector3(0.0, clear_h + roof_h * 0.5, 0.0)
	grp.add_child(roof)
	var hdr := _make_static_box("HazardFace", Vector3(w, roof_h, 0.35), "slide_hazard")
	hdr.position = Vector3(0.0, clear_h + roof_h * 0.5, len_z * 0.5 + 0.18)
	grp.add_child(hdr)
	_commit_spawn(grp, "Spawn Slide Tunnel")


func _spawn_shipping_container() -> void:
	var c_mats := ["rust_corrugated", "green_steel", "blue_metal"]
	var mat_k: String = c_mats[randi() % c_mats.size()]
	var body := _make_static_box("ShippingContainer", Vector3(3.6, 3.4, 10.5), mat_k)
	body.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var m_dark := _get_material("dark_concrete")
	for sx: float in [-1.82, 1.82]:
		for sz: float in [-5.26, 5.26]:
			body.add_child(_make_visual_box_editor("CornerPost_%d_%d" % [int(sx > 0.0), int(sz > 0.0)], Vector3(sx, 0.0, sz), Vector3(0.32, 3.56, 0.32), m_dark))
	_attach_support_lines(body, SupportLines.MODE_FOUR_CORNERS, 0.0, 0.10)
	_commit_spawn(body, "Spawn Shipping Container", true, 1.7)


func _spawn_apartment_block() -> void:
	var grp := Node3D.new()
	grp.name = "BrutalistApartmentBlock"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)

	var sx := 14.0
	var top_y := 26.0
	var bot_h := 340.0
	var sy := top_y + bot_h
	var sz := 26.0
	var bldg_mats := ["facade", "blue_plaster", "brick_facade", "cracked_wall", "cracked_plaster"]
	var main_b := _make_static_box("TowerBody", Vector3(sx, sy, sz), bldg_mats[randi() % bldg_mats.size()])
	main_b.position = Vector3(0.0, (top_y - bot_h) * 0.5, 0.0)
	grp.add_child(main_b)

	var roof := _make_static_box("RoofRim", Vector3(sx + 1.2, 1.2, sz + 1.2), "dark_concrete")
	roof.position = Vector3(0.0, top_y + 0.6, 0.0)
	grp.add_child(roof)
	var ph := _make_static_box("Penthouse", Vector3(sx * 0.42, 4.8, sz * 0.32), "concrete")
	ph.position = Vector3(-sx * 0.14, top_y + 3.0, -sz * 0.18)
	grp.add_child(ph)

	var m_light := _get_material("light_concrete")
	var m_rail := _get_material("rust_steel" if randf() < 0.5 else "green_steel")
	var m_wd := _make_window_mat(false)
	var m_wl := _make_window_mat(true)

	var face_x := -sx * 0.5
	for fi in range(10):
		var wy := top_y - 5.5 - float(fi) * 7.8
		grp.add_child(_make_visual_box_editor("BalconySlab_%d" % fi, Vector3(face_x - 1.1, wy - 2.1, 0.0), Vector3(2.2, 0.52, sz * 0.88), m_light))
		grp.add_child(_make_visual_box_editor("BalconyRail_%d" % fi, Vector3(face_x - 2.0, wy - 1.25, 0.0), Vector3(0.32, 1.25, sz * 0.88), m_rail))
		for ci in range(4):
			var frac := (float(ci) + 0.5) / 4.0 - 0.5
			var wz := frac * sz * 0.78
			var wm: Material = m_wl if ((fi * 7 + ci * 11) % 6 == 0) else m_wd
			grp.add_child(_make_visual_box_editor("AptWin_%d_%d" % [fi, ci], Vector3(face_x - 0.16, wy, wz), Vector3(0.34, 3.4, 4.2), wm))

	_commit_spawn(grp, "Spawn Brutalist Apartment Block")


func _spawn_overpass_arch() -> void:
	var grp := Node3D.new()
	grp.name = "OverpassArch"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var span := 16.0
	var h := 11.0
	var pl := _make_static_box("LeftPier", Vector3(2.8, h, 4.2), "dark_concrete")
	pl.position = Vector3(-span * 0.5 - 1.4, h * 0.5, 0.0)
	grp.add_child(pl)
	var pr := _make_static_box("RightPier", Vector3(2.8, h, 4.2), "dark_concrete")
	pr.position = Vector3(span * 0.5 + 1.4, h * 0.5, 0.0)
	grp.add_child(pr)
	var deck := _make_static_box("ArchDeck", Vector3(span + 6.4, 2.8, 5.2), "concrete")
	deck.position = Vector3(0.0, h + 1.4, 0.0)
	grp.add_child(deck)
	var m_rust := _get_material("rust_steel")
	grp.add_child(_make_visual_box_editor("TrimBeam", Vector3(0.0, h - 0.25, 0.0), Vector3(span + 1.0, 0.55, 4.4), m_rust))
	_commit_spawn(grp, "Spawn Overpass Arch")


func _spawn_hanging_sky_beam() -> void:
	var body := _make_static_box("HangingSkyBeam", Vector3(18.0, 2.6, 3.2), "light_concrete")
	body.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), randf_range(-5.0, 5.0))
	var m_dark := _get_material("dark_concrete")
	body.add_child(_make_visual_box_editor("TopFlange", Vector3(0.0, 1.35, 0.0), Vector3(18.6, 0.45, 3.8), m_dark))
	body.add_child(_make_visual_box_editor("BotFlange", Vector3(0.0, -1.35, 0.0), Vector3(18.6, 0.45, 3.8), m_dark))
	_attach_support_lines(body, SupportLines.MODE_WALLRUN, 0.0, 0.14)
	_commit_spawn(body, "Spawn Hanging Sky Beam", true, 9.0)


func _spawn_bio_planter() -> void:
	var grp := Node3D.new()
	grp.name = "BioPlanter"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var w := 12.0
	var h := 1.0
	var d := 14.0
	var rim := 0.65

	var soil := _make_static_box("MossSoil", Vector3(w - rim * 1.4, h * 0.78, d - rim * 1.4), "moss_bed")
	soil.position = Vector3(0.0, h * 0.42, 0.0)
	grp.add_child(soil)
	var rn := _make_static_box("RimN", Vector3(w, h, rim), "dark_concrete")
	rn.position = Vector3(0.0, h * 0.5, -d * 0.5 + rim * 0.5)
	grp.add_child(rn)
	var rs := _make_static_box("RimS", Vector3(w, h, rim), "dark_concrete")
	rs.position = Vector3(0.0, h * 0.5, d * 0.5 - rim * 0.5)
	grp.add_child(rs)
	var rw := _make_static_box("RimW", Vector3(rim, h, d - rim * 2.0), "dark_concrete")
	rw.position = Vector3(-w * 0.5 + rim * 0.5, h * 0.5, 0.0)
	grp.add_child(rw)
	var re := _make_static_box("RimE", Vector3(rim, h, d - rim * 2.0), "dark_concrete")
	re.position = Vector3(w * 0.5 - rim * 0.5, h * 0.5, 0.0)
	grp.add_child(re)

	var grass := BrushGrassPatch.new()
	grass.name = "PlanterGrass"
	grass.position = Vector3(0.0, h * 0.80, 0.0)
	grass.patch_radius = 4.8
	grass.tuft_density = 1.3
	grass.seed_val = randi_range(1, 99999)
	grp.add_child(grass)

	var tree := PropSprite25D.new()
	tree.name = "PlanterTree"
	tree.position = Vector3(0.0, h * 0.78, 0.0)
	tree.frame_paths = ["res://assets/sprites/props/tre2/tre2a0.png"]
	tree.world_height = 5.8
	tree.anim_fps = 0.0
	grp.add_child(tree)

	var rig := Node3D.new()
	rig.name = "GrowLightRig"
	rig.position = Vector3(0.0, 8.8, 0.0)
	var m_dark := _get_material("dark_concrete")
	var m_fl := StandardMaterial3D.new()
	m_fl.albedo_color = Color(0.92, 0.96, 0.94)
	m_fl.emission_enabled = true
	m_fl.emission = Color(0.88, 0.94, 0.92)
	m_fl.emission_energy_multiplier = 2.0
	rig.add_child(_make_visual_box_editor("Hood", Vector3(0.0, 0.35, 0.0), Vector3(w * 0.72, 0.35, d * 0.72), m_dark))
	rig.add_child(_make_visual_box_editor("LightPanel", Vector3(0.0, 0.10, 0.0), Vector3(w * 0.62, 0.14, d * 0.62), m_fl))
	_attach_support_lines(rig, SupportLines.MODE_FOUR_CORNERS, 0.35, 0.10)
	grp.add_child(rig)
	_commit_spawn(grp, "Spawn Bio-Planter")


func _spawn_park_canopy() -> void:
	var grp := Node3D.new()
	grp.name = "HangingParkCanopy"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var span_x := 14.0
	var span_z := 22.0
	var arch_h := 7.6
	var m_rust := _get_material("rust_steel")
	var m_green := _get_material("green_steel")

	for ai in range(3):
		var frac := (float(ai) + 0.5) / 3.0 - 0.5
		var az := frac * (span_z * 0.82)
		for sx: float in [-1.0, 1.0]:
			grp.add_child(_make_visual_box_editor("Post_%d_%d" % [ai, int(sx > 0.0)], Vector3(sx * span_x * 0.48, arch_h * 0.5, az), Vector3(0.42, arch_h, 0.42), m_rust))
		grp.add_child(_make_visual_box_editor("CrossBeam_%d" % ai, Vector3(0.0, arch_h, az), Vector3(span_x, 0.42, 0.46), m_rust))
		grp.add_child(_make_visual_box_editor("BraceL_%d" % ai, Vector3(-span_x * 0.34, arch_h - 0.9, az), Vector3(span_x * 0.28, 0.30, 0.36), m_green, Vector3(0.0, 0.0, 26.0)))
		grp.add_child(_make_visual_box_editor("BraceR_%d" % ai, Vector3(span_x * 0.34, arch_h - 0.9, az), Vector3(span_x * 0.28, 0.30, 0.36), m_green, Vector3(0.0, 0.0, -26.0)))

	var top_frame := Node3D.new()
	top_frame.name = "CanopyTopAnchor"
	top_frame.position = Vector3(0.0, arch_h, 0.0)
	var ref_mi := _make_visual_box_editor("TopFrameRef", Vector3.ZERO, Vector3(span_x * 0.96, 0.36, span_z * 0.88), m_green)
	ref_mi.visible = false
	top_frame.add_child(ref_mi)
	_attach_support_lines(top_frame, SupportLines.MODE_FOUR_CORNERS, 0.0, 0.11)
	grp.add_child(top_frame)
	for sx: float in [-1.0, 1.0]:
		grp.add_child(_make_visual_box_editor("TopRail_%d" % int(sx > 0.0), Vector3(sx * span_x * 0.48, arch_h, 0.0), Vector3(0.36, 0.36, span_z * 0.90), m_green))

	var lamp_p := "res://assets/models/props/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"
	if ResourceLoader.exists(lamp_p):
		var lps := ResourceLoader.load(lamp_p) as PackedScene
		if lps != null:
			var lamp := lps.instantiate() as Node3D
			lamp.name = "CanopyLamp"
			lamp.position = Vector3(0.0, arch_h - 0.9, 0.0)
			lamp.scale = Vector3.ONE * 1.45
			grp.add_child(lamp)
	_commit_spawn(grp, "Spawn Hanging Park Canopy")


func _spawn_rooftop_shack() -> void:
	var grp := Node3D.new()
	grp.name = "RooftopUtilityShack"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var main_b := _make_static_box("ShackBody", Vector3(4.6, 3.3, 5.4), "rust_corrugated")
	main_b.position = Vector3(0.0, 1.65, 0.0)
	grp.add_child(main_b)
	var roof := _make_static_box("ShackRoof", Vector3(5.1, 0.28, 5.9), "dark_concrete")
	roof.position = Vector3(0.0, 3.45, 0.0)
	roof.rotation_degrees = Vector3(0.0, 0.0, 5.0)
	grp.add_child(roof)
	var chim := _make_static_box("Chimney", Vector3(0.62, 2.0, 0.62), "rust_steel")
	chim.position = Vector3(-1.3, 4.4, -1.4)
	grp.add_child(chim)
	var door_p := "res://assets/models/props/rollershutter_door/rollershutter_door_1k.gltf"
	if ResourceLoader.exists(door_p):
		var dps := ResourceLoader.load(door_p) as PackedScene
		if dps != null:
			var door := dps.instantiate() as Node3D
			door.name = "ShutterDoor"
			door.position = Vector3(0.0, 0.0, 2.74)
			door.scale = Vector3.ONE * 0.92
			grp.add_child(door)
	var lad_p := "res://assets/models/props/ladder_sectioned_01/ladder_sectioned_01_1k.gltf"
	if ResourceLoader.exists(lad_p):
		var lps := ResourceLoader.load(lad_p) as PackedScene
		if lps != null:
			var lad := lps.instantiate() as Node3D
			lad.name = "SideLadder"
			lad.position = Vector3(2.4, 0.0, 0.0)
			lad.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			lad.scale = Vector3.ONE * 0.95
			grp.add_child(lad)
	_commit_spawn(grp, "Spawn Rooftop Utility Shack")


func _spawn_rooftop_radio_mast() -> void:
	var grp := Node3D.new()
	grp.name = "RooftopRadioMast"
	grp.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	var h := 26.0
	var base := _make_static_box("MastPlinth", Vector3(2.8, 1.8, 2.8), "damaged_concrete")
	base.position = Vector3(0.0, 0.9, 0.0)
	grp.add_child(base)
	var m_rust := _get_material("rust_steel")
	grp.add_child(_make_visual_box_editor("Pole", Vector3(0.0, h * 0.5, 0.0), Vector3(0.45, h, 0.45), m_rust))
	grp.add_child(_make_visual_box_editor("CrossA", Vector3(0.0, h * 0.65, 0.0), Vector3(4.8, 0.24, 0.24), m_rust))
	grp.add_child(_make_visual_box_editor("CrossB", Vector3(0.0, h * 0.82, 0.0), Vector3(0.24, 0.24, 3.8), m_rust))
	var beacon_m := StandardMaterial3D.new()
	beacon_m.albedo_color = Color(1.0, 0.24, 0.16)
	beacon_m.emission_enabled = true
	beacon_m.emission = Color(1.0, 0.24, 0.16)
	beacon_m.emission_energy_multiplier = 2.0
	grp.add_child(_make_visual_box_editor("Beacon", Vector3(0.0, h + 0.35, 0.0), Vector3(0.6, 0.6, 0.6), beacon_m))
	_commit_spawn(grp, "Spawn Rooftop Radio Mast")


func _spawn_guardrail() -> void:
	var body := _make_static_box("Guardrail", Vector3(0.85, 1.35, 14.0), "damaged_concrete")
	body.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
	body.add_child(_make_visual_box_editor("TopCoping", Vector3(0.0, 0.72, 0.0), Vector3(1.05, 0.18, 14.1), _get_material("rust_steel")))
	_commit_spawn(body, "Spawn Guardrail Barrier", true, 0.675)


func _spawn_selected_3d_prop() -> void:
	var idx := _prop3d_opt.selected if _prop3d_opt != null else 0
	if idx < 0 or idx >= PROP_3D_LIST.size():
		return
	var d := PROP_3D_LIST[idx]
	var p := String(d["path"])
	if not ResourceLoader.exists(p):
		_set_status("Missing 3D prop asset: " + p)
		return
	var ps := ResourceLoader.load(p) as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return
	var clean_name := String(d["label"]).split("(")[0].strip_edges().replace(" ", "").replace("-", "")
	inst.name = clean_name
	var sc := float(d["scale"])
	inst.scale = Vector3.ONE * sc
	var line_y := float(d["line_y"])
	if line_y >= 0.0:
		var holder := Node3D.new()
		holder.name = clean_name + "Rig"
		holder.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
		holder.add_child(inst)
		_attach_support_lines(holder, SupportLines.MODE_SINGLE_CENTER, line_y * sc, 0.12)
		_commit_spawn(holder, "Spawn " + clean_name, true, 5.5)
	else:
		inst.rotation_degrees = Vector3(0.0, _get_cam_yaw_snapped(), 0.0)
		_commit_spawn(inst, "Spawn " + clean_name)


func _get_selected_rails() -> Array[GrindRail]:
	var out: Array[GrindRail] = []
	var sel := EditorInterface.get_selection()
	if sel == null:
		return out
	for n in sel.get_selected_nodes():
		if n is GrindRail:
			out.append(n as GrindRail)
	return out


func _commit_rail_curve_change(rail: GrindRail, new_curve: Curve3D, action_name: String, allow_endpoint_move: bool = false) -> void:
	var old_curve := GrindRail.clone_curve(rail.curve)
	var final_curve := new_curve
	var keep_locked := (not allow_endpoint_move) and (_rail_lock_ends_chk != null and _rail_lock_ends_chk.button_pressed)
	if keep_locked and old_curve != null and old_curve.point_count >= 2 and final_curve != null and final_curve.point_count >= 2:
		var want_s := rail.to_local(rail.pinned_start_world) if rail.lock_endpoints else old_curve.get_point_position(0)
		var want_e := rail.to_local(rail.pinned_end_world) if rail.lock_endpoints else old_curve.get_point_position(old_curve.point_count - 1)
		var ten := _rail_tension.value if _rail_tension != null else 0.35
		final_curve = GrindRail.refit_curve_to_endpoints(final_curve, want_s, want_e, ten)
	var old_lock := rail.lock_endpoints
	var old_ps := rail.pinned_start_world
	var old_pe := rail.pinned_end_world
	var ur := get_undo_redo()
	ur.create_action(action_name)
	if allow_endpoint_move and rail.lock_endpoints and final_curve != null and final_curve.point_count >= 2:
		var new_ps := rail.to_global(final_curve.get_point_position(0))
		var new_pe := rail.to_global(final_curve.get_point_position(final_curve.point_count - 1))
		ur.add_do_property(rail, &"pinned_start_world", new_ps)
		ur.add_do_property(rail, &"pinned_end_world", new_pe)
		ur.add_undo_property(rail, &"pinned_start_world", old_ps)
		ur.add_undo_property(rail, &"pinned_end_world", old_pe)
	ur.add_do_property(rail, &"curve", final_curve)
	ur.add_do_method(rail, &"rebuild_rail")
	ur.add_undo_property(rail, &"lock_endpoints", old_lock)
	ur.add_undo_property(rail, &"curve", old_curve)
	ur.add_undo_method(rail, &"rebuild_rail")
	ur.commit_action()
	_refresh_rail_info(rail)


func _on_rail_lock_toggled(pressed: bool) -> void:
	if _suppress_prop_sync:
		return
	var rails := _get_selected_rails()
	if rails.is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Toggle Rail Endpoint Lock")
	for r in rails:
		if pressed and r.curve != null and r.curve.point_count >= 2:
			ur.add_do_property(r, &"pinned_start_world", r.to_global(r.curve.get_point_position(0)))
			ur.add_do_property(r, &"pinned_end_world", r.to_global(r.curve.get_point_position(r.curve.point_count - 1)))
			ur.add_undo_property(r, &"pinned_start_world", r.pinned_start_world)
			ur.add_undo_property(r, &"pinned_end_world", r.pinned_end_world)
		ur.add_do_property(r, &"lock_endpoints", pressed)
		ur.add_undo_property(r, &"lock_endpoints", r.lock_endpoints)
	ur.commit_action()
	_set_status("Endpoint lock %s on %d rail(s)." % ["ON" if pressed else "OFF", rails.size()])


func _rail_pin_endpoints() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ur := get_undo_redo()
	ur.create_action("Pin Rail Start & End")
	for r in rails:
		if r.curve == null or r.curve.point_count < 2:
			continue
		ur.add_do_property(r, &"pinned_start_world", r.to_global(r.curve.get_point_position(0)))
		ur.add_do_property(r, &"pinned_end_world", r.to_global(r.curve.get_point_position(r.curve.point_count - 1)))
		ur.add_do_property(r, &"lock_endpoints", true)
		ur.add_undo_property(r, &"pinned_start_world", r.pinned_start_world)
		ur.add_undo_property(r, &"pinned_end_world", r.pinned_end_world)
		ur.add_undo_property(r, &"lock_endpoints", r.lock_endpoints)
	ur.commit_action()
	if _rail_lock_ends_chk != null:
		_suppress_prop_sync = true
		_rail_lock_ends_chk.button_pressed = true
		_suppress_prop_sync = false
	_set_status("Pinned exact Start & End world points on %d rail(s)." % rails.size())


func _rail_refit_pinned() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	var cnt := 0
	for r in rails:
		if not r.lock_endpoints:
			continue
		var nc := GrindRail.refit_curve_to_endpoints(r.curve, r.to_local(r.pinned_start_world), r.to_local(r.pinned_end_world), ten)
		_commit_rail_curve_change(r, nc, "Refit Rail to Pinned Ends", false)
		cnt += 1
	if cnt == 0:
		_set_status("Pin Start & End first (or enable Lock Start & End).")
	else:
		_set_status("Refitted %d rail(s) to exact pinned Start & End." % cnt)


func _rail_fit_between_selected() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	var rail: GrindRail = null
	var targets: Array[Node3D] = []
	for n in nodes:
		if n is GrindRail and rail == null:
			rail = n as GrindRail
		elif n is Node3D:
			targets.append(n as Node3D)
	if rail == null or targets.size() < 2:
		_set_status("Select 1 GrindRail + 2 target nodes (start & end) to fit between them.")
		return
	var p_start_w := targets[0].global_position + Vector3(0.0, 1.3, 0.0)
	var p_end_w := targets[1].global_position + Vector3(0.0, 1.3, 0.0)
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	var nc := GrindRail.refit_curve_to_endpoints(rail.curve, rail.to_local(p_start_w), rail.to_local(p_end_w), ten)
	_commit_rail_curve_change(rail, nc, "Fit Rail Between 2 Nodes", true)
	_set_status("Fitted %s cleanly between %s and %s (len=%.1fm)." % [rail.name, targets[0].name, targets[1].name, rail.get_rail_length()])


func _rail_extend_to_surfaces() -> void:
	var rails := _get_selected_rails()
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if rails.is_empty() or vp == null or vp.find_world_3d() == null:
		_set_status("Select a GrindRail in a 3D viewport.")
		return
	var space := vp.find_world_3d().direct_space_state
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	for r in rails:
		if r.curve == null or r.curve.point_count < 2:
			continue
		var total := r.get_rail_length()
		var p0_w := r.sample_world_pos(0.0)
		var p1_w := r.sample_world_pos(total)
		var t0_w := r.sample_world_tangent(0.0)
		var t1_w := r.sample_world_tangent(total)
		var new_s_w := p0_w
		var new_e_w := p1_w
		var q0 := PhysicsRayQueryParameters3D.create(p0_w, p0_w - t0_w * 40.0, 1)
		q0.collide_with_areas = false
		q0.collide_with_bodies = true
		var h0 := space.intersect_ray(q0)
		if not h0.is_empty():
			new_s_w = h0["position"] as Vector3
		var q1 := PhysicsRayQueryParameters3D.create(p1_w, p1_w + t1_w * 40.0, 1)
		q1.collide_with_areas = false
		q1.collide_with_bodies = true
		var h1 := space.intersect_ray(q1)
		if not h1.is_empty():
			new_e_w = h1["position"] as Vector3
		var nc := GrindRail.refit_curve_to_endpoints(r.curve, r.to_local(new_s_w), r.to_local(new_e_w), ten)
		_commit_rail_curve_change(r, nc, "Extend Rail Ends to Surfaces", true)
	_set_status("Extended %d rail(s) to meet surrounding surfaces." % rails.size())


func _rail_slack(scale_mult: float) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.38
	for r in rails:
		var nc := GrindRail.make_slack_curve(r.curve, scale_mult, ten)
		_commit_rail_curve_change(r, nc, "Adjust Rail Curve Slack", false)
	_set_status("Adjusted curve slack (x%.2f) keeping exact Start & End." % scale_mult)


func _rail_extend(dist: float, at_start: bool) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	for r in rails:
		var nc := GrindRail.make_extended_curve(r.curve, dist, at_start, ten)
		_commit_rail_curve_change(r, nc, "Extend GrindRail", true)
	_set_status("Extended %d rail(s) by %.0fm." % [rails.size(), dist])


func _rail_trim(from_start: bool) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	for r in rails:
		if r.curve == null or r.curve.point_count <= 2:
			_set_status("Rail already at minimum 2 points.")
			continue
		var nc := GrindRail.make_trimmed_curve(r.curve, from_start, ten)
		_commit_rail_curve_change(r, nc, "Trim GrindRail Point", true)
	_set_status("Trimmed rail endpoint.")


func _rail_scale_len(factor: float) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	for r in rails:
		var nc := GrindRail.make_scaled_length_curve(r.curve, factor)
		_commit_rail_curve_change(r, nc, "Scale GrindRail Length", true)
	_set_status("Scaled %d rail(s) by x%.2f." % [rails.size(), factor])


func _rail_subdivide() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	for r in rails:
		var nc := GrindRail.make_subdivided_curve(r.curve, ten)
		_commit_rail_curve_change(r, nc, "Subdivide GrindRail", false)
	_set_status("Subdivided %d rail(s)." % rails.size())


func _rail_reverse() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	for r in rails:
		var nc := GrindRail.make_reversed_curve(r.curve)
		_commit_rail_curve_change(r, nc, "Reverse GrindRail", true)
	_set_status("Reversed direction on %d rail(s)." % rails.size())


func _rail_bend(lat: float, vert: float) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.38
	for r in rails:
		var nc := GrindRail.make_bent_curve(r.curve, lat, vert, ten)
		_commit_rail_curve_change(r, nc, "Bend GrindRail", false)
	_set_status("Bent %d rail(s) (Start & End locked)." % rails.size())


func _rail_s_curve(amp: float) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.38
	for r in rails:
		var nc := GrindRail.make_s_curve(r.curve, amp, ten)
		_commit_rail_curve_change(r, nc, "S-Curve GrindRail", false)
	_set_status("Applied S-Curve to %d rail(s) (Start & End locked)." % rails.size())


func _rail_slope(delta_y: float) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	for r in rails:
		var nc := GrindRail.make_sloped_curve(r.curve, delta_y, ten)
		_commit_rail_curve_change(r, nc, "Slope GrindRail", true)
	_set_status("Sloped %d rail(s) by %+.1fm." % [rails.size(), delta_y])


func _rail_straighten() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	for r in rails:
		var nc := GrindRail.make_straight_curve(r.curve)
		_commit_rail_curve_change(r, nc, "Straighten GrindRail", false)
	_set_status("Straightened %d rail(s) (Start & End locked)." % rails.size())


func _rail_smooth_handles() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ten := _rail_tension.value if _rail_tension != null else 0.35
	for r in rails:
		var nc := GrindRail.smooth_curve_handles(r.curve, ten)
		_commit_rail_curve_change(r, nc, "Smooth GrindRail Handles", false)
	_set_status("Smoothed handles (tension=%.2f)." % ten)


func _rail_sharp_corners() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	for r in rails:
		var nc := GrindRail.smooth_curve_handles(r.curve, 0.0)
		_commit_rail_curve_change(r, nc, "Sharpen GrindRail Corners", false)
	_set_status("Zeroed handles for sharp pipe corners.")


func _rail_snap_endpoints_floor() -> void:
	var rails := _get_selected_rails()
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if rails.is_empty() or vp == null or vp.find_world_3d() == null:
		_set_status("Select a GrindRail in a 3D viewport.")
		return
	var space := vp.find_world_3d().direct_space_state
	for r in rails:
		if r.curve == null or r.curve.point_count < 2:
			continue
		var nc := GrindRail.clone_curve(r.curve)
		for idx: int in [0, nc.point_count - 1]:
			var wp := r.to_global(nc.get_point_position(idx))
			var q := PhysicsRayQueryParameters3D.create(wp + Vector3(0.0, 2.0, 0.0), wp + Vector3(0.0, -40.0, 0.0), 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hp := (hit["position"] as Vector3) + Vector3(0.0, 1.35, 0.0)
				nc.set_point_position(idx, r.to_local(hp))
		nc = GrindRail.smooth_curve_handles(nc, _rail_tension.value if _rail_tension != null else 0.35)
		_commit_rail_curve_change(r, nc, "Snap Rail Ends to Floor", true)
	_set_status("Snapped rail endpoints 1.35m above floor.")


func _on_rail_variant_selected(idx: int) -> void:
	if _suppress_prop_sync:
		return
	var rails := _get_selected_rails()
	if rails.is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Set Rail Pipe Variant")
	for r in rails:
		ur.add_do_property(r, &"pipe_variant", idx)
		ur.add_undo_property(r, &"pipe_variant", r.pipe_variant)
	ur.commit_action()
	_set_status("Set rail pipe variant to %d." % idx)


func _apply_rail_radii() -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ur := get_undo_redo()
	ur.create_action("Apply Rail Radii")
	for r in rails:
		ur.add_do_property(r, &"rail_radius", _rail_radius_spin.value)
		ur.add_undo_property(r, &"rail_radius", r.rail_radius)
		ur.add_do_property(r, &"grab_radius", _rail_grab_spin.value)
		ur.add_undo_property(r, &"grab_radius", r.grab_radius)
	ur.commit_action()
	_set_status("Updated rail radius & grab radius.")


func _rail_set_color(col: Color) -> void:
	var rails := _get_selected_rails()
	if rails.is_empty():
		_set_status("Select a GrindRail first.")
		return
	var ur := get_undo_redo()
	ur.create_action("Set Rail Color")
	for r in rails:
		ur.add_do_property(r, &"rail_color", col)
		ur.add_undo_property(r, &"rail_color", r.rail_color)
	ur.commit_action()
	_set_status("Updated color on %d rail(s)." % rails.size())


func _refresh_rail_info(r: GrindRail) -> void:
	if _rail_info_label == null:
		return
	if r == null:
		_rail_info_label.text = "Select a GrindRail to edit."
		return
	var pts := r.curve.point_count if r.curve != null else 0
	var pin_tag := " [PINNED]" if r.lock_endpoints else ""
	_rail_info_label.text = "%s | Len: %.1fm | Pts: %d%s" % [r.name, r.get_rail_length(), pts, pin_tag]
	_suppress_prop_sync = true
	if _rail_variant_opt != null:
		_rail_variant_opt.selected = clampi(r.pipe_variant, 0, 3)
	if _rail_radius_spin != null:
		_rail_radius_spin.value = r.rail_radius
	if _rail_grab_spin != null:
		_rail_grab_spin.value = r.grab_radius
	if _rail_lock_ends_chk != null and r.lock_endpoints:
		_rail_lock_ends_chk.button_pressed = true
	_suppress_prop_sync = false


func _on_selection_changed() -> void:
	if _sel_label == null:
		return
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		_sel_label.text = "Selected: None"
		_refresh_rail_info(null)
		_update_distance_ruler(nodes)
		return
	var first := nodes[0]
	_sel_label.text = "Selected: %s (%d)" % [first.name, nodes.size()]

	var pair := _find_box_mesh_and_shape(first)
	if pair["mesh"] != null:
		var bm := pair["mesh"] as BoxMesh
		_size_x.value = bm.size.x
		_size_y.value = bm.size.y
		_size_z.value = bm.size.z

	if first is GrindRail:
		_refresh_rail_info(first as GrindRail)
	else:
		_refresh_rail_info(null)

	if first is BouncePad:
		var bp := first as BouncePad
		_bp_impulse.value = bp.base_impulse
		_bp_preserve.value = bp.preserve_momentum_ratio
		var d := bp.launch_direction.normalized()
		var horiz := Vector2(d.x, d.z).length()
		_bp_pitch.value = rad_to_deg(atan2(d.y, maxf(horiz, 0.0001)))
		_bp_yaw.value = rad_to_deg(atan2(-d.x, -d.z))
	elif first is CheckpointGate:
		var cg := first as CheckpointGate
		_cp_idx.value = cg.checkpoint_index
		_cp_total.value = cg.total_checkpoints
		_cp_cid.value = cg.course_id
	elif first is KineticEnemy:
		var ke := first as KineticEnemy
		_ke_type_opt.selected = clampi(ke.enemy_type, 0, ENEMY_NAMES.size() - 1)
		_ke_arena_edit.text = ke.arena_id
		_ke_patrol.value = ke.patrol_radius
		if _ke_wave != null:
			_ke_wave.value = ke.wave_index
	elif first is PerkPickup:
		var pp := first as PerkPickup
		_pp_type_opt.selected = clampi(pp.perk_type, 0, PERK_NAMES.size() - 1)
		_pp_respawn.value = pp.respawn_time

	_update_distance_ruler(nodes)


func _update_distance_ruler(nodes: Array[Node]) -> void:
	if _ruler_label == null:
		return
	var n3s: Array[Node3D] = []
	for n in nodes:
		if n is Node3D:
			n3s.append(n as Node3D)
	if n3s.size() < 2:
		_ruler_label.text = "Select 2 nodes to measure jump gap."
		return
	var a := n3s[0].global_position
	var b := n3s[1].global_position
	var d3 := a.distance_to(b)
	var dh := Vector2(b.x - a.x, b.z - a.z).length()
	var dy := b.y - a.y
	var verdict := "Easy Walk Jump"
	if dy > 6.5 or dh > 32.0:
		verdict = "Needs Grapple / Bounce Pad / Rail"
	elif dy > 3.2 or dh > 19.0:
		verdict = "Needs Double Jump / Flow (22+ m/s)"
	elif dh > 11.0 or dy > 1.8:
		verdict = "Flow / Slide-Jump OK (14-20 m/s)"
	_ruler_label.text = "Horiz: %.1fm | dY: %+.1fm | 3D: %.1fm\nVerdict: %s" % [dh, dy, d3, verdict]


func _find_box_mesh_and_shape(node: Node) -> Dictionary:
	var found_mi: MeshInstance3D = null
	var found_mesh: BoxMesh = null
	var found_cs: CollisionShape3D = null
	var found_shape: BoxShape3D = null
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is BoxMesh:
		found_mi = node as MeshInstance3D
		found_mesh = found_mi.mesh as BoxMesh
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh and found_mesh == null:
			found_mi = child as MeshInstance3D
			found_mesh = found_mi.mesh as BoxMesh
		elif child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D and found_shape == null:
			found_cs = child as CollisionShape3D
			found_shape = found_cs.shape as BoxShape3D
	return {"mi": found_mi, "mesh": found_mesh, "cs": found_cs, "shape": found_shape}


func _apply_selected_box_size() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null or sel.get_selected_nodes().is_empty():
		_set_status("Select a Block, WallRun, or Ramp first.")
		return
	var new_sz := Vector3(_size_x.value, _size_y.value, _size_z.value)
	var ur := get_undo_redo()
	ur.create_action("Resize Brutal Box")
	var count := 0
	for n in sel.get_selected_nodes():
		var pair := _find_box_mesh_and_shape(n)
		if pair["mi"] != null and pair["mesh"] != null:
			var mi := pair["mi"] as MeshInstance3D
			var old_bm := pair["mesh"] as BoxMesh
			var new_bm := old_bm.duplicate() as BoxMesh
			new_bm.size = new_sz
			ur.add_do_property(mi, &"mesh", new_bm)
			ur.add_undo_property(mi, &"mesh", old_bm)
			count += 1
		if pair["cs"] != null and pair["shape"] != null:
			var cs := pair["cs"] as CollisionShape3D
			var old_bs := pair["shape"] as BoxShape3D
			var new_bs := old_bs.duplicate() as BoxShape3D
			new_bs.size = new_sz
			ur.add_do_property(cs, &"shape", new_bs)
			ur.add_undo_property(cs, &"shape", old_bs)
		ur.add_do_method(self, &"_refresh_child_support_lines", n)
		ur.add_undo_method(self, &"_refresh_child_support_lines", n)
	ur.commit_action()
	_set_status("Resized %d box(es) to (%.1f, %.1f, %.1f)" % [count, new_sz.x, new_sz.y, new_sz.z])


func _extrude_selected_box(local_dir: Vector3) -> void:
	var sel := EditorInterface.get_selection()
	if sel == null or sel.get_selected_nodes().is_empty():
		_set_status("Select a box to extrude.")
		return
	var amount := _extrude_step.value if _extrude_step != null else 4.0
	var ur := get_undo_redo()
	ur.create_action("Extrude Box Face")
	var count := 0
	for n in sel.get_selected_nodes():
		if not (n is Node3D):
			continue
		var n3 := n as Node3D
		var pair := _find_box_mesh_and_shape(n)
		if pair["mi"] == null or pair["mesh"] == null:
			continue
		var old_bm := pair["mesh"] as BoxMesh
		var abs_d := Vector3(absf(local_dir.x), absf(local_dir.y), absf(local_dir.z))
		var new_sz := old_bm.size + abs_d * amount
		new_sz = Vector3(maxf(0.2, new_sz.x), maxf(0.2, new_sz.y), maxf(0.2, new_sz.z))
		var actual_delta := (new_sz - old_bm.size).dot(abs_d)
		var shift_local := local_dir * (actual_delta * 0.5)
		var new_pos := n3.position + n3.basis * shift_local

		var new_bm := old_bm.duplicate() as BoxMesh
		new_bm.size = new_sz
		ur.add_do_property(pair["mi"] as MeshInstance3D, &"mesh", new_bm)
		ur.add_undo_property(pair["mi"] as MeshInstance3D, &"mesh", old_bm)
		if pair["cs"] != null and pair["shape"] != null:
			var old_bs := pair["shape"] as BoxShape3D
			var new_bs := old_bs.duplicate() as BoxShape3D
			new_bs.size = new_sz
			ur.add_do_property(pair["cs"] as CollisionShape3D, &"shape", new_bs)
			ur.add_undo_property(pair["cs"] as CollisionShape3D, &"shape", old_bs)
		ur.add_do_property(n3, &"position", new_pos)
		ur.add_undo_property(n3, &"position", n3.position)
		ur.add_do_method(self, &"_refresh_child_support_lines", n3)
		ur.add_undo_method(self, &"_refresh_child_support_lines", n3)
		count += 1
	ur.commit_action()
	_on_selection_changed()
	_set_status("Extruded %d box(es) by %.1fm." % [count, amount])


func _snap_selected_to_floor() -> void:
	var sel := EditorInterface.get_selection()
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if sel == null or vp == null or vp.find_world_3d() == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		return
	var space := vp.find_world_3d().direct_space_state
	var ur := get_undo_redo()
	ur.create_action("Snap Bottom to Floor")
	var snapped_cnt := 0
	for n in nodes:
		if not (n is Node3D):
			continue
		var n3 := n as Node3D
		var exclude_rids: Array[RID] = []
		if n3 is CollisionObject3D:
			exclude_rids.append((n3 as CollisionObject3D).get_rid())
		var bottom_offset := 0.0
		var pair := _find_box_mesh_and_shape(n3)
		if pair["mesh"] != null and not (n3 is Area3D):
			bottom_offset = (pair["mesh"] as BoxMesh).size.y * 0.5
		var from_p := n3.global_position + Vector3(0.0, 0.5, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from_p, from_p + Vector3(0.0, -120.0, 0.0), 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.exclude = exclude_rids
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp := hit["position"] as Vector3
			var target_world := Vector3(n3.global_position.x, hp.y + bottom_offset, n3.global_position.z)
			var parent3 := n3.get_parent() as Node3D
			var target_local := parent3.to_local(target_world) if parent3 != null else target_world
			ur.add_do_property(n3, &"position", target_local)
			ur.add_undo_property(n3, &"position", n3.position)
			snapped_cnt += 1
	ur.commit_action()
	_set_status("Snapped %d node(s) flush to floor." % snapped_cnt)


func _toggle_block_wallrun() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null or sel.get_selected_nodes().is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Toggle Block / WallRun")
	var cnt := 0
	var root := EditorInterface.get_edited_scene_root()
	for n in sel.get_selected_nodes():
		if not (n is StaticBody3D):
			continue
		var sb := n as StaticBody3D
		var is_wr := sb.name.begins_with("WallRun")
		var new_name := "Block" if is_wr else "WallRun"
		var new_mat := _get_material("concrete" if is_wr else "wallrun")
		ur.add_do_property(sb, &"name", new_name)
		ur.add_undo_property(sb, &"name", sb.name)
		for ch in sb.get_children():
			if ch is MeshInstance3D:
				var mi := ch as MeshInstance3D
				ur.add_do_property(mi, &"material_override", new_mat)
				ur.add_undo_property(mi, &"material_override", mi.material_override)
		var existing_sl := sb.get_node_or_null("SupportLines") as SupportLines
		if not is_wr and existing_sl == null and root != null:
			var sl := SupportLines.new()
			sl.name = "SupportLines"
			sl.line_mode = SupportLines.MODE_WALLRUN
			sl.line_thickness = 0.15
			ur.add_do_method(sb, &"add_child", sl, true)
			ur.add_do_method(self, &"_assign_owners_for_undo", sl, root)
			ur.add_do_reference(sl)
			ur.add_undo_method(sb, &"remove_child", sl)
		cnt += 1
	ur.commit_action()
	_set_status("Toggled Block <-> WallRun on %d node(s)." % cnt)


func _action_add_support_lines() -> void:
	var sel := EditorInterface.get_selection()
	var root := EditorInterface.get_edited_scene_root()
	if sel == null or root == null or sel.get_selected_nodes().is_empty():
		_set_status("Select 3D node(s) to add support lines.")
		return
	var ur := get_undo_redo()
	ur.create_action("Add Support Lines")
	var cnt := 0
	for n in sel.get_selected_nodes():
		if n is GrindRail:
			var gr := n as GrindRail
			ur.add_do_property(gr, &"auto_support_lines", true)
			ur.add_undo_property(gr, &"auto_support_lines", gr.auto_support_lines)
			cnt += 1
			continue
		if not (n is Node3D):
			continue
		var n3 := n as Node3D
		if n3.get_node_or_null("SupportLines") != null:
			ur.add_do_method(self, &"_refresh_child_support_lines", n3)
			cnt += 1
			continue
		var sl := SupportLines.new()
		sl.name = "SupportLines"
		var pair := _find_box_mesh_and_shape(n3)
		if n3.name.begins_with("WallRun"):
			sl.line_mode = SupportLines.MODE_WALLRUN
			sl.line_thickness = 0.15
		elif pair["mesh"] != null:
			sl.line_mode = SupportLines.MODE_FOUR_CORNERS
			sl.line_thickness = 0.15
		else:
			sl.line_mode = SupportLines.MODE_SINGLE_CENTER
			sl.line_thickness = 0.13
		ur.add_do_method(n3, &"add_child", sl, true)
		ur.add_do_method(self, &"_assign_owners_for_undo", sl, root)
		ur.add_do_reference(sl)
		ur.add_undo_method(n3, &"remove_child", sl)
		cnt += 1
	ur.commit_action()
	_set_status("Added/updated support lines on %d node(s)." % cnt)


func _action_remove_support_lines() -> void:
	var sel := EditorInterface.get_selection()
	var root := EditorInterface.get_edited_scene_root()
	if sel == null or root == null or sel.get_selected_nodes().is_empty():
		_set_status("Select 3D node(s) to remove support lines.")
		return
	var ur := get_undo_redo()
	ur.create_action("Remove Support Lines")
	var cnt := 0
	for n in sel.get_selected_nodes():
		if n is GrindRail:
			var gr := n as GrindRail
			ur.add_do_property(gr, &"auto_support_lines", false)
			ur.add_undo_property(gr, &"auto_support_lines", gr.auto_support_lines)
			cnt += 1
			continue
		var sl := n.get_node_or_null("SupportLines")
		if sl != null:
			ur.add_do_method(n, &"remove_child", sl)
			ur.add_undo_method(n, &"add_child", sl, true)
			ur.add_undo_method(self, &"_assign_owners_for_undo", sl, root)
			ur.add_undo_reference(sl)
			cnt += 1
	ur.commit_action()
	_set_status("Removed support lines from %d node(s)." % cnt)


func _align_selected_axis(axis: int) -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var n3s: Array[Node3D] = []
	for n in sel.get_selected_nodes():
		if n is Node3D:
			n3s.append(n as Node3D)
	if n3s.size() < 2:
		_set_status("Select 2+ nodes to align.")
		return
	var ref := n3s[0].position
	var ur := get_undo_redo()
	ur.create_action("Align Selected Axis")
	for i in range(1, n3s.size()):
		var p := n3s[i].position
		if axis == 0:
			p.x = ref.x
		elif axis == 1:
			p.y = ref.y
		else:
			p.z = ref.z
		ur.add_do_property(n3s[i], &"position", p)
		ur.add_undo_property(n3s[i], &"position", n3s[i].position)
	ur.commit_action()
	_set_status("Aligned %d nodes to first selection." % n3s.size())


func _distribute_selected() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var n3s: Array[Node3D] = []
	for n in sel.get_selected_nodes():
		if n is Node3D:
			n3s.append(n as Node3D)
	if n3s.size() < 3:
		_set_status("Select 3+ nodes to distribute evenly.")
		return
	var a := n3s[0].position
	var b := n3s[n3s.size() - 1].position
	var ur := get_undo_redo()
	ur.create_action("Distribute Selected Evenly")
	for i in range(1, n3s.size() - 1):
		var t := float(i) / float(n3s.size() - 1)
		var target := a.lerp(b, t)
		ur.add_do_property(n3s[i], &"position", target)
		ur.add_undo_property(n3s[i], &"position", n3s[i].position)
	ur.commit_action()
	_set_status("Distributed %d nodes evenly." % n3s.size())


func _mirror_selected(axis: int) -> void:
	var scene_root := EditorInterface.get_edited_scene_root()
	var sel := EditorInterface.get_selection()
	if scene_root == null or sel == null:
		return
	var n3s: Array[Node3D] = []
	for n in sel.get_selected_nodes():
		if n is Node3D and n.get_parent() != null:
			n3s.append(n as Node3D)
	if n3s.is_empty():
		return
	var pivot := Vector3.ZERO
	for n3 in n3s:
		pivot += n3.position
	pivot /= float(n3s.size())
	var ur := get_undo_redo()
	ur.create_action("Mirror Selected")
	var spawned: Array[Node] = []
	for src in n3s:
		var dup := src.duplicate() as Node3D
		if dup.has_meta(&"brutal_uid"):
			dup.remove_meta(&"brutal_uid")
		var rel := src.position - pivot
		if axis == 0:
			rel.x = -rel.x
			dup.rotation_degrees.y = -src.rotation_degrees.y
		else:
			rel.z = -rel.z
			dup.rotation_degrees.y = 180.0 - src.rotation_degrees.y
		dup.position = pivot + rel
		var parent := src.get_parent()
		ur.add_do_method(parent, &"add_child", dup, true)
		ur.add_do_method(self, &"_assign_owners_for_undo", dup, scene_root)
		ur.add_do_reference(dup)
		ur.add_undo_method(parent, &"remove_child", dup)
		spawned.append(dup)
	ur.commit_action()
	sel.clear()
	for s in spawned:
		sel.add_node(s)
	_set_status("Mirrored %d node(s)." % spawned.size())


func _array_duplicate_selected() -> void:
	var scene_root := EditorInterface.get_edited_scene_root()
	var sel := EditorInterface.get_selection()
	if scene_root == null or sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.is_empty():
		_set_status("Select node(s) to array-duplicate.")
		return
	var cnt := int(_array_count.value) if _array_count != null else 3
	var step := float(_array_step.value) if _array_step != null else 12.0
	var dir_idx := _array_dir_opt.selected if _array_dir_opt != null else 0
	var ur := get_undo_redo()
	ur.create_action("Array Duplicate x%d" % cnt)
	var spawned: Array[Node] = []
	for n in nodes:
		if not (n is Node3D) or n.get_parent() == null:
			continue
		var src := n as Node3D
		var dir_v := -src.basis.z
		match dir_idx:
			1:
				dir_v = src.basis.x
			2:
				dir_v = Vector3.UP
			3:
				dir_v = Vector3.FORWARD
			4:
				dir_v = Vector3.RIGHT
		if dir_v.length_squared() < 0.001:
			dir_v = Vector3.FORWARD
		dir_v = dir_v.normalized()
		var parent := src.get_parent()
		for i in range(1, cnt + 1):
			var dup := src.duplicate() as Node3D
			if dup.has_meta(&"brutal_uid"):
				dup.remove_meta(&"brutal_uid")
			dup.position = _snap_vec3(src.position + dir_v * (step * float(i)))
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
		_set_status("Array-duplicated %d node(s)." % spawned.size())


func _apply_material_to_selected(mat_key: String) -> void:
	var sel := EditorInterface.get_selection()
	if sel == null or sel.get_selected_nodes().is_empty():
		_set_status("Select one or more meshes/blocks first.")
		return
	var mat := _get_material(mat_key)
	var ur := get_undo_redo()
	ur.create_action("Swap Material: " + mat_key)
	var count := 0
	for n in sel.get_selected_nodes():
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
	if sel == null or sel.get_selected_nodes().is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Snap Selected to Grid")
	for n in sel.get_selected_nodes():
		if n is Node3D:
			var n3 := n as Node3D
			ur.add_do_property(n3, &"position", _snap_vec3(n3.position))
			ur.add_undo_property(n3, &"position", n3.position)
	ur.commit_action()
	_set_status("Snapped selection to grid.")


func _rotate_selected_y(delta_deg: float) -> void:
	var sel := EditorInterface.get_selection()
	if sel == null or sel.get_selected_nodes().is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Rotate Selected Y")
	for n in sel.get_selected_nodes():
		if n is Node3D:
			var n3 := n as Node3D
			ur.add_do_property(n3, &"rotation_degrees", n3.rotation_degrees + Vector3(0.0, delta_deg, 0.0))
			ur.add_undo_property(n3, &"rotation_degrees", n3.rotation_degrees)
	ur.commit_action()
	_set_status("Rotated selection by %.0f deg." % delta_deg)


func _apply_bounce_props() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var pitch_r := deg_to_rad(_bp_pitch.value)
	var yaw_r := deg_to_rad(_bp_yaw.value)
	var horiz_dir := Vector3(-sin(yaw_r), 0.0, -cos(yaw_r))
	var launch_d := (horiz_dir * cos(pitch_r) + Vector3.UP * sin(pitch_r)).normalized()
	var ur := get_undo_redo()
	ur.create_action("Tune BouncePad")
	var cnt := 0
	for n in sel.get_selected_nodes():
		if n is BouncePad:
			var bp := n as BouncePad
			ur.add_do_property(bp, &"launch_direction", launch_d)
			ur.add_undo_property(bp, &"launch_direction", bp.launch_direction)
			ur.add_do_property(bp, &"base_impulse", _bp_impulse.value)
			ur.add_undo_property(bp, &"base_impulse", bp.base_impulse)
			ur.add_do_property(bp, &"preserve_momentum_ratio", _bp_preserve.value)
			ur.add_undo_property(bp, &"preserve_momentum_ratio", bp.preserve_momentum_ratio)
			cnt += 1
	ur.commit_action()
	_set_status("Updated %d BouncePad(s)." % cnt)


func _bounce_aim_cam() -> void:
	var vp := EditorInterface.get_editor_viewport_3d(0)
	if vp == null or vp.get_camera_3d() == null:
		return
	var f := -vp.get_camera_3d().global_basis.z
	_bp_yaw.value = snappedf(rad_to_deg(atan2(-f.x, -f.z)), 5.0)
	_apply_bounce_props()


func _bounce_aim_second_selected() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var nodes := sel.get_selected_nodes()
	if nodes.size() < 2 or not (nodes[0] is BouncePad) or not (nodes[1] is Node3D):
		_set_status("Select a BouncePad first, then Shift-select the target platform.")
		return
	var bp := nodes[0] as BouncePad
	var target := (nodes[1] as Node3D).global_position + Vector3(0.0, 2.5, 0.0)
	var diff := target - (bp.global_position + Vector3(0.0, 0.4, 0.0))
	var horiz := Vector3(diff.x, 0.0, diff.z)
	var dist_h := maxf(horiz.length(), 2.0)
	var g := 25.0
	var flight_t := clampf(dist_h / 20.0, 0.65, 2.4)
	var vx := dist_h / flight_t
	var vy := (diff.y + 0.5 * g * flight_t * flight_t) / flight_t
	var vel := horiz.normalized() * vx + Vector3.UP * maxf(vy, 8.0)
	var imp := clampf(vel.length(), 10.0, 60.0)
	var launch_d := vel.normalized()

	var ur := get_undo_redo()
	ur.create_action("Auto-Aim BouncePad to Target")
	ur.add_do_property(bp, &"launch_direction", launch_d)
	ur.add_undo_property(bp, &"launch_direction", bp.launch_direction)
	ur.add_do_property(bp, &"base_impulse", imp)
	ur.add_undo_property(bp, &"base_impulse", bp.base_impulse)
	ur.commit_action()
	_on_selection_changed()
	_set_status("Auto-aimed BouncePad to target (imp=%.1f)." % imp)


func _apply_checkpoint_props() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var ur := get_undo_redo()
	ur.create_action("Tune CheckpointGate")
	var cnt := 0
	for n in sel.get_selected_nodes():
		if n is CheckpointGate:
			var cg := n as CheckpointGate
			ur.add_do_property(cg, &"checkpoint_index", int(_cp_idx.value))
			ur.add_undo_property(cg, &"checkpoint_index", cg.checkpoint_index)
			ur.add_do_property(cg, &"total_checkpoints", int(_cp_total.value))
			ur.add_undo_property(cg, &"total_checkpoints", cg.total_checkpoints)
			ur.add_do_property(cg, &"course_id", int(_cp_cid.value))
			ur.add_undo_property(cg, &"course_id", cg.course_id)
			cnt += 1
	ur.commit_action()
	_set_status("Updated %d CheckpointGate(s)." % cnt)


func _auto_number_checkpoints() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return
	var mids: Array[CheckpointGate] = []
	var all_gates: Array[CheckpointGate] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is CheckpointGate:
			var cg := cur as CheckpointGate
			all_gates.append(cg)
			if not cg.is_start_gate and not cg.is_finish_gate:
				mids.append(cg)
	mids.sort_custom(func(a: CheckpointGate, b: CheckpointGate) -> bool: return a.global_position.z > b.global_position.z)
	var total := mids.size()
	var ur := get_undo_redo()
	ur.create_action("Auto-Number Checkpoints")
	for i in range(mids.size()):
		ur.add_do_property(mids[i], &"checkpoint_index", i + 1)
		ur.add_undo_property(mids[i], &"checkpoint_index", mids[i].checkpoint_index)
	for g in all_gates:
		ur.add_do_property(g, &"total_checkpoints", total)
		ur.add_undo_property(g, &"total_checkpoints", g.total_checkpoints)
	var wb := _find_world_builder_in_scene(root)
	if wb != null and wb.map_mode == "custom":
		ur.add_do_property(wb, &"custom_total_checkpoints", total)
		ur.add_undo_property(wb, &"custom_total_checkpoints", wb.custom_total_checkpoints)
	ur.commit_action()
	_set_status("Auto-numbered %d checkpoint(s) across %d gate(s)." % [total, all_gates.size()])


func _apply_enemy_props() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var ur := get_undo_redo()
	ur.create_action("Tune KineticEnemy")
	var cnt := 0
	for n in sel.get_selected_nodes():
		if n is KineticEnemy:
			var ke := n as KineticEnemy
			ur.add_do_property(ke, &"enemy_type", _ke_type_opt.selected)
			ur.add_undo_property(ke, &"enemy_type", ke.enemy_type)
			ur.add_do_property(ke, &"arena_id", _ke_arena_edit.text.strip_edges())
			ur.add_undo_property(ke, &"arena_id", ke.arena_id)
			ur.add_do_property(ke, &"patrol_radius", _ke_patrol.value)
			ur.add_undo_property(ke, &"patrol_radius", ke.patrol_radius)
			if _ke_wave != null:
				ur.add_do_property(ke, &"wave_index", int(_ke_wave.value))
				ur.add_undo_property(ke, &"wave_index", ke.wave_index)
			cnt += 1
	ur.commit_action()
	_set_status("Updated %d enemy(s)." % cnt)


func _apply_perk_props() -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var ur := get_undo_redo()
	ur.create_action("Tune PerkPickup")
	var cnt := 0
	for n in sel.get_selected_nodes():
		if n is PerkPickup:
			var pp := n as PerkPickup
			ur.add_do_property(pp, &"perk_type", _pp_type_opt.selected)
			ur.add_undo_property(pp, &"perk_type", pp.perk_type)
			ur.add_do_property(pp, &"respawn_time", _pp_respawn.value)
			ur.add_undo_property(pp, &"respawn_time", pp.respawn_time)
			cnt += 1
	ur.commit_action()
	_set_status("Updated %d PerkPickup(s)." % cnt)


func _set_status(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg


func _build_brush_tab() -> void:
	var vb := _make_tab_vbox("BRUSH")

	_brush_mode_label = Label.new()
	_brush_mode_label.text = "Active Brush: Off (Select)"
	vb.add_child(_brush_mode_label)

	var hint_l := Label.new()
	hint_l.text = "LMB click/drag in 3D viewport to paint.\n[ / ] or Shift+Wheel: radius. ESC: exit."
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint_l)

	_add_section_hdr(vb, "SURFACE & FOLIAGE BRUSHES")
	_brush_btns.clear()
	var mode_grid := GridContainer.new()
	mode_grid.columns = 2
	vb.add_child(mode_grid)
	var labels: Array[String] = ["Off (Select)", "Grass Brush", "Moss Brush", "Destroyed Concrete", "Bushes Brush", "Erase Brush"]
	for i in range(labels.size()):
		var b := Button.new()
		b.text = labels[i]
		b.toggle_mode = true
		b.button_pressed = (i == BRUSH_OFF)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_brush_mode.bind(i))
		mode_grid.add_child(b)
		_brush_btns.append(b)

	_add_section_hdr(vb, "BRUSH SETTINGS")
	var r1 := HBoxContainer.new()
	vb.add_child(r1)
	_brush_radius_spin = _make_spin("Radius:", 0.8, 16.0, 0.2, 3.2)
	_brush_opacity_spin = _make_spin("Strength:", 0.2, 1.0, 0.05, 0.92)
	r1.add_child(_brush_radius_spin)
	r1.add_child(_brush_opacity_spin)

	var r2 := HBoxContainer.new()
	vb.add_child(r2)
	_brush_spacing_spin = _make_spin("Spacing:", 0.20, 1.5, 0.05, 0.45)
	_brush_edge_rough_spin = _make_spin("Edge Rough:", 0.0, 1.0, 0.05, 0.65)
	_brush_edge_rough_spin.value_changed.connect(_on_brush_edge_rough_changed)
	r2.add_child(_brush_spacing_spin)
	r2.add_child(_brush_edge_rough_spin)

	_brush_3d_grass_chk = CheckBox.new()
	_brush_3d_grass_chk.text = "Grass Brush: Spawn 3D Wild Grass Blades (Floors)"
	_brush_3d_grass_chk.button_pressed = true
	vb.add_child(_brush_3d_grass_chk)

	_brush_merge_chk = CheckBox.new()
	_brush_merge_chk.text = "Smoothly Merge Nearby Strokes Into One Patch"
	_brush_merge_chk.button_pressed = true
	vb.add_child(_brush_merge_chk)

	_add_section_hdr(vb, "AUTO-DETAIL (COURSES 1-3 STYLE)")
	var ar0 := HBoxContainer.new()
	vb.add_child(ar0)
	_auto_brush_coverage = _make_spin("Coverage:", 0.1, 2.0, 0.05, 1.0)
	_auto_brush_grass_pct = _make_spin("Grass%:", 0.0, 100.0, 5.0, 40.0)
	ar0.add_child(_auto_brush_coverage)
	ar0.add_child(_auto_brush_grass_pct)

	var ar1 := HBoxContainer.new()
	vb.add_child(ar1)
	_auto_brush_moss_pct = _make_spin("Moss%:", 0.0, 100.0, 5.0, 25.0)
	_auto_brush_destroyed_pct = _make_spin("Cracks%:", 0.0, 100.0, 5.0, 35.0)
	ar1.add_child(_auto_brush_moss_pct)
	ar1.add_child(_auto_brush_destroyed_pct)

	_auto_brush_c13_extras_chk = CheckBox.new()
	_auto_brush_c13_extras_chk.text = "Add Curbs, Rebar Cracks & Corner Bushes (Courses 1-3)"
	_auto_brush_c13_extras_chk.button_pressed = true
	vb.add_child(_auto_brush_c13_extras_chk)

	_auto_brush_walls_chk = CheckBox.new()
	_auto_brush_walls_chk.text = "Also Weather Vertical Wall Flanks (Moss/Cracks)"
	_auto_brush_walls_chk.button_pressed = false
	vb.add_child(_auto_brush_walls_chk)

	var auto_grid := GridContainer.new()
	auto_grid.columns = 2
	vb.add_child(auto_grid)
	_add_btn(auto_grid, "Auto-Detail Selected", _action_auto_brush_selected)
	_add_btn(auto_grid, "Auto-Detail Level", _action_auto_brush_whole_level)

	_add_section_hdr(vb, "COAT SELECTED BLOCKS")
	var coat_grid := GridContainer.new()
	coat_grid.columns = 2
	vb.add_child(coat_grid)
	_add_btn(coat_grid, "Moss Bed", _apply_material_to_selected.bind("moss_bed"))
	_add_btn(coat_grid, "Moss Brick", _apply_material_to_selected.bind("moss_brick"))
	_add_btn(coat_grid, "Concrete Debris", _apply_material_to_selected.bind("concrete_debris"))
	_add_btn(coat_grid, "Damaged Concrete", _apply_material_to_selected.bind("damaged_concrete"))
	_add_btn(coat_grid, "Cracked Concrete", _apply_material_to_selected.bind("cracked_concrete"))
	_add_btn(coat_grid, "Broken Brick", _apply_material_to_selected.bind("broken_brick"))

	_add_section_hdr(vb, "MANAGE PAINTED DETAILS")
	_add_btn(vb, "Apply Edge Roughness To All Patches", _action_apply_edge_rough_all)
	_add_btn(vb, "Clear All Brush Details", _action_clear_all_brushes)


func _set_brush_mode(mode: int) -> void:
	_end_brush_stroke()
	_brush_mode = clampi(mode, BRUSH_OFF, BRUSH_ERASE)
	for i in range(_brush_btns.size()):
		_brush_btns[i].set_pressed_no_signal(i == _brush_mode)
	if _brush_mode_label != null:
		_brush_mode_label.text = "Active Brush: " + BRUSH_NAMES[_brush_mode]
	set_input_event_forwarding_always_enabled()
	if _brush_mode == BRUSH_OFF:
		_hide_brush_preview()
		_set_status("Brush mode OFF (normal selection).")
	else:
		var sel := EditorInterface.get_selection()
		var root := EditorInterface.get_edited_scene_root()
		if sel != null and root != null and sel.get_selected_nodes().is_empty():
			sel.add_node(root)
		_update_brush_preview_color()
		_set_status("Brush active: %s — LMB click/drag on any surface in 3D viewport (ESC to exit)." % BRUSH_NAMES[_brush_mode])


func _handles(object: Object) -> bool:
	return object is Node


func _ensure_brush_preview(cam: Camera3D = null) -> void:
	var target_vp: Viewport = cam.get_viewport() if cam != null else EditorInterface.get_editor_viewport_3d(0)
	if target_vp == null:
		target_vp = EditorInterface.get_editor_viewport_3d(0)
	if target_vp == null:
		return
	if _brush_preview != null and is_instance_valid(_brush_preview):
		if _brush_preview.get_parent() != target_vp:
			if _brush_preview.get_parent() != null:
				_brush_preview.get_parent().remove_child(_brush_preview)
			target_vp.add_child(_brush_preview)
		return
	var mi := MeshInstance3D.new()
	mi.name = "_BrutalBrushPreviewRing"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := TorusMesh.new()
	tm.inner_radius = 0.88
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 10
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.32, 0.82, 0.28, 0.92)
	mi.material_override = mat

	var dot := MeshInstance3D.new()
	dot.name = "CenterDot"
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	dot.mesh = sm
	dot.material_override = mat
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(dot)

	mi.visible = false
	target_vp.add_child(mi)
	_brush_preview = mi
	_brush_preview_mat = mat


func _update_brush_preview_color() -> void:
	_ensure_brush_preview()
	if _brush_preview_mat != null:
		var c: Color = BRUSH_COLORS[_brush_mode]
		_brush_preview_mat.albedo_color = Color(c.r, c.g, c.b, 0.92)


func _hide_brush_preview() -> void:
	if _brush_preview != null and is_instance_valid(_brush_preview):
		_brush_preview.visible = false


func _destroy_brush_preview() -> void:
	if _brush_preview != null and is_instance_valid(_brush_preview):
		_brush_preview.queue_free()
	_brush_preview = null
	_brush_preview_mat = null


func _raycast_brush_surface(cam: Camera3D, screen_pos: Vector2) -> Dictionary:
	return BRUSH_HELPER_SCRIPT.raycast_scene_surface(EditorInterface.get_edited_scene_root(), cam, screen_pos)


func _forward_3d_gui_input(viewport_camera: Camera3D, event: InputEvent) -> int:
	if _brush_mode == BRUSH_OFF:
		return EditorPlugin.AFTER_GUI_INPUT_PASS

	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and not ek.echo:
			if ek.keycode == KEY_ESCAPE:
				_set_brush_mode(BRUSH_OFF)
				return EditorPlugin.AFTER_GUI_INPUT_STOP
			if ek.keycode == KEY_BRACKETLEFT and _brush_radius_spin != null:
				_brush_radius_spin.value = clampf(_brush_radius_spin.value - 0.4, _brush_radius_spin.min_value, _brush_radius_spin.max_value)
				_set_status("Brush radius: %.1fm" % _brush_radius_spin.value)
				return EditorPlugin.AFTER_GUI_INPUT_STOP
			if ek.keycode == KEY_BRACKETRIGHT and _brush_radius_spin != null:
				_brush_radius_spin.value = clampf(_brush_radius_spin.value + 0.4, _brush_radius_spin.min_value, _brush_radius_spin.max_value)
				_set_status("Brush radius: %.1fm" % _brush_radius_spin.value)
				return EditorPlugin.AFTER_GUI_INPUT_STOP
		return EditorPlugin.AFTER_GUI_INPUT_PASS

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.shift_pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if mb.pressed and _brush_radius_spin != null:
				var delta := 0.4 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -0.4
				_brush_radius_spin.value = clampf(_brush_radius_spin.value + delta, _brush_radius_spin.min_value, _brush_radius_spin.max_value)
				var hit_w := _raycast_brush_surface(viewport_camera, mb.position)
				_update_brush_ring(hit_w, viewport_camera)
			return EditorPlugin.AFTER_GUI_INPUT_STOP

		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.alt_pressed and not mb.ctrl_pressed:
			if mb.pressed:
				var hit := _raycast_brush_surface(viewport_camera, mb.position)
				_update_brush_ring(hit, viewport_camera)
				if not hit.is_empty():
					_begin_brush_stroke()
					_apply_brush_at(hit)
				else:
					_set_status("No surface under cursor to paint.")
			else:
				_end_brush_stroke()
			return EditorPlugin.AFTER_GUI_INPUT_STOP
		return EditorPlugin.AFTER_GUI_INPUT_PASS

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hit := _raycast_brush_surface(viewport_camera, mm.position)
		_update_brush_ring(hit, viewport_camera)
		if _brush_painting:
			if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
				_end_brush_stroke()
				return EditorPlugin.AFTER_GUI_INPUT_PASS
			if not hit.is_empty():
				var hp := hit["position"] as Vector3
				var rad := _brush_radius_spin.value if _brush_radius_spin != null else 3.2
				var sp := _brush_spacing_spin.value if _brush_spacing_spin != null else 0.45
				var min_step := maxf(rad * sp, 0.30)
				if hp.distance_to(_brush_last_stamp_pos) >= min_step:
					_apply_brush_at(hit)
			return EditorPlugin.AFTER_GUI_INPUT_STOP
		return EditorPlugin.AFTER_GUI_INPUT_PASS

	return EditorPlugin.AFTER_GUI_INPUT_PASS


func _update_brush_ring(hit: Dictionary, cam: Camera3D = null) -> void:
	_ensure_brush_preview(cam)
	if _brush_preview == null or not is_instance_valid(_brush_preview):
		return
	if hit.is_empty():
		_brush_preview.visible = false
		return
	var hp := hit["position"] as Vector3
	var hn := (hit["normal"] as Vector3).normalized()
	var rad := _brush_radius_spin.value if _brush_radius_spin != null else 3.2
	_brush_preview.global_transform = Transform3D(BRUSH_HELPER_SCRIPT.make_surface_basis(hn, 0.0).scaled(Vector3(rad, 1.0, rad)), hp + hn * 0.07)
	var dot := _brush_preview.get_node_or_null("CenterDot") as Node3D
	if dot != null:
		var inv_r := 1.0 / maxf(rad, 0.25)
		dot.scale = Vector3(inv_r, 1.0, inv_r)
	_brush_preview.visible = true
	_update_brush_preview_color()


func _get_or_create_brush_container(root: Node) -> Node3D:
	var wb := _find_world_builder_in_scene(root)
	var parent: Node = wb if wb != null else root
	var existing := parent.get_node_or_null("SurfaceBrushes") as Node3D
	if existing != null:
		return existing
	var cont := Node3D.new()
	cont.name = "SurfaceBrushes"
	parent.add_child(cont)
	cont.owner = root
	return cont


func _begin_brush_stroke() -> void:
	_brush_painting = true
	_brush_last_stamp_pos = Vector3(1e9, 1e9, 1e9)
	_brush_stroke_added.clear()
	_brush_stroke_erased.clear()
	_brush_stroke_modified.clear()
	var root := EditorInterface.get_edited_scene_root()
	if root != null:
		_brush_stroke_parent = _get_or_create_brush_container(root)
	else:
		_brush_stroke_parent = null


func _record_pre_stroke_mod(node: Node3D) -> void:
	if _brush_stroke_added.has(node) or _brush_stroke_modified.has(node):
		return
	if node is SurfacePatch:
		var sp := node as SurfacePatch
		_brush_stroke_modified[node] = {
			"kind": "surface_patch",
			"old_blobs": sp.blobs.duplicate(),
			"old_strength": sp.strength,
			"old_edge_rough": sp.edge_roughness,
		}
	elif node is BrushGrassPatch:
		var g := node as BrushGrassPatch
		_brush_stroke_modified[node] = {
			"kind": "grass",
			"old_seeds": g.seed_points.duplicate(),
			"old_den": g.tuft_density,
		}


func _absorb_or_remove_brush_node(rem: Node3D) -> void:
	var p := rem.get_parent()
	if p != null:
		p.remove_child(rem)
	if _brush_stroke_added.has(rem):
		_brush_stroke_added.erase(rem)
		rem.queue_free()
		return
	if _brush_stroke_modified.has(rem):
		var rec: Dictionary = _brush_stroke_modified[rem]
		if String(rec["kind"]) == "surface_patch" and rem is SurfacePatch:
			var sp := rem as SurfacePatch
			sp.blobs = (rec["old_blobs"] as PackedVector4Array).duplicate()
			sp.strength = float(rec["old_strength"])
			sp.edge_roughness = float(rec.get("old_edge_rough", 0.65))
		elif String(rec["kind"]) == "grass" and rem is BrushGrassPatch:
			var g := rem as BrushGrassPatch
			g.seed_points = (rec["old_seeds"] as PackedVector3Array).duplicate()
			g.tuft_density = float(rec["old_den"])
		_brush_stroke_modified.erase(rem)
	if p != null:
		_brush_stroke_erased.append({"parent": p, "node": rem})


func _stamp_surface_patch(
	cont: Node3D,
	root: Node,
	kind_int: int,
	hit: Dictionary,
	rad: float,
	strength_val: float,
	allow_merge: bool
) -> void:
	var hit_pos := hit["position"] as Vector3
	var hit_normal := (hit["normal"] as Vector3).normalized()
	if hit_normal.length_squared() < 0.01:
		hit_normal = Vector3.UP

	var edge_rough := _brush_edge_rough_spin.value if _brush_edge_rough_spin != null else 0.65

	if allow_merge:
		for ch in cont.get_children():
			if ch is SurfacePatch:
				var sp := ch as SurfacePatch
				if sp.patch_kind == kind_int and sp.can_accept_world(hit_pos, hit_normal, rad):
					_record_pre_stroke_mod(sp)
					sp.strength = maxf(sp.strength, strength_val)
					sp.edge_roughness = edge_rough
					if sp.add_blob_world(hit_pos, rad):
						return

	var patch := SurfacePatch.new()
	var k_label := "Moss" if kind_int == SurfacePatch.KIND_MOSS else ("Destroyed" if kind_int == SurfacePatch.KIND_DESTROYED else "Turf")
	patch.name = "Surface_%s_%d" % [k_label, Time.get_ticks_usec() % 1000000]
	patch.patch_kind = kind_int
	patch.strength = strength_val
	patch.edge_roughness = edge_rough

	var clamp_info: Dictionary = BRUSH_HELPER_SCRIPT.get_surface_clamp_from_hit(hit)
	cont.add_child(patch)
	if not clamp_info.is_empty():
		patch.global_transform = clamp_info["transform"] as Transform3D
		patch.clamp_half_extents = clamp_info["half"] as Vector2
	else:
		patch.global_transform = Transform3D(BRUSH_HELPER_SCRIPT.make_surface_basis(hit_normal, 0.0), hit_pos)
	patch.add_blob_world(hit_pos, rad)
	patch.owner = root
	_brush_stroke_added.append(patch)


func _stamp_grass_brush(
	cont: Node3D,
	root: Node,
	hit: Dictionary,
	rad: float,
	strength_val: float,
	allow_merge: bool,
	spawn_3d: bool
) -> void:
	_stamp_surface_patch(cont, root, SurfacePatch.KIND_GRASS_TURF, hit, rad * 0.95, clampf(strength_val * 0.85, 0.2, 0.95), allow_merge)
	var hit_pos := hit["position"] as Vector3
	var hit_normal := (hit["normal"] as Vector3).normalized()
	if not spawn_3d or hit_normal.y <= 0.58:
		return

	if allow_merge:
		for ch in cont.get_children():
			if ch is BrushGrassPatch:
				var gp := ch as BrushGrassPatch
				if gp.can_accept_world(hit_pos, rad):
					_record_pre_stroke_mod(gp)
					gp.tuft_density = maxf(gp.tuft_density, strength_val)
					gp.add_brush_circle_world(hit_pos, rad, strength_val)
					return

	var tuft := BrushGrassPatch.new()
	tuft.name = "BrushGrass_%d" % (Time.get_ticks_usec() % 1000000)
	tuft.patch_radius = clampf(rad, 1.0, 12.0)
	tuft.tuft_density = strength_val
	tuft.seed_val = randi_range(1, 999999)
	var clamp_info: Dictionary = BRUSH_HELPER_SCRIPT.get_surface_clamp_from_hit(hit)
	cont.add_child(tuft)
	if not clamp_info.is_empty():
		tuft.global_transform = clamp_info["transform"] as Transform3D
		var raw_half := clamp_info["half"] as Vector2
		tuft.clamp_half_extents = Vector2(maxf(raw_half.x - 0.35, 0.25), maxf(raw_half.y - 0.35, 0.25))
	else:
		tuft.global_transform = Transform3D(BRUSH_HELPER_SCRIPT.make_surface_basis(hit_normal, 0.0), hit_pos)
	tuft.add_brush_circle_world(hit_pos, rad, strength_val)
	tuft.owner = root
	_brush_stroke_added.append(tuft)


func _stamp_bush_brush(cont: Node3D, root: Node, hit: Dictionary, rad: float) -> void:
	var hit_pos := hit["position"] as Vector3
	var hit_normal := (hit["normal"] as Vector3).normalized()
	if hit_normal.y <= 0.55:
		return
	var min_dist := maxf(rad * 0.52, 1.35)
	for ch in cont.get_children():
		if ch is MoodyBush and (ch as MoodyBush).global_position.distance_to(hit_pos) < min_dist:
			return
	var sc_mult := clampf(rad / 3.4, 0.65, 1.45) * randf_range(0.86, 1.16)
	var bush: MoodyBush = BRUSH_HELPER_SCRIPT.spawn_moody_bush(randi() % 4, hit_pos, randf_range(0.0, 360.0), sc_mult)
	if bush == null:
		return
	cont.add_child(bush)
	bush.global_position = hit_pos
	bush.owner = root
	_brush_stroke_added.append(bush)


func _erase_brush_at(cont: Node3D, hit_pos: Vector3, erase_r: float) -> void:
	var children := cont.get_children().duplicate()
	for ch in children:
		if not is_instance_valid(ch):
			continue
		if ch is SurfacePatch:
			var sp := ch as SurfacePatch
			var prev_blobs := sp.blobs.duplicate()
			var prev_str := sp.strength
			if sp.erase_world(hit_pos, erase_r):
				if sp.blobs.is_empty():
					sp.blobs = prev_blobs
					sp.strength = prev_str
					_absorb_or_remove_brush_node(sp)
				else:
					if not _brush_stroke_added.has(sp) and not _brush_stroke_modified.has(sp):
						_brush_stroke_modified[sp] = {
							"kind": "surface_patch",
							"old_blobs": prev_blobs,
							"old_strength": prev_str,
						}
		elif ch is BrushGrassPatch:
			var gp := ch as BrushGrassPatch
			var prev_seeds := gp.seed_points.duplicate()
			var prev_den := gp.tuft_density
			if gp.erase_world(hit_pos, erase_r):
				if gp.seed_points.is_empty():
					gp.seed_points = prev_seeds
					gp.tuft_density = prev_den
					_absorb_or_remove_brush_node(gp)
				else:
					if not _brush_stroke_added.has(gp) and not _brush_stroke_modified.has(gp):
						_brush_stroke_modified[gp] = {
							"kind": "grass",
							"old_seeds": prev_seeds,
							"old_den": prev_den,
						}
			elif gp.seed_points.is_empty() and gp.global_position.distance_to(hit_pos) <= erase_r:
				_absorb_or_remove_brush_node(gp)
		elif ch is Node3D:
			var n3 := ch as Node3D
			var near := n3.global_position.distance_to(hit_pos) <= erase_r
			if not near and String(n3.name).begins_with("DeckCurbs_"):
				for sub in n3.get_children():
					if sub is Node3D and (sub as Node3D).global_position.distance_to(hit_pos) <= erase_r * 1.1:
						near = true
						break
			if near:
				_absorb_or_remove_brush_node(n3)


func _apply_brush_at(hit: Dictionary) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or hit.is_empty():
		return
	var cont := _brush_stroke_parent as Node3D
	if cont == null or not is_instance_valid(cont):
		cont = _get_or_create_brush_container(root)
		_brush_stroke_parent = cont

	var hit_pos := hit["position"] as Vector3
	var rad := _brush_radius_spin.value if _brush_radius_spin != null else 3.2
	var strength_val := _brush_opacity_spin.value if _brush_opacity_spin != null else 0.92
	var allow_merge := (_brush_merge_chk == null or _brush_merge_chk.button_pressed)
	var spawn_3d := (_brush_3d_grass_chk == null or _brush_3d_grass_chk.button_pressed)
	_brush_last_stamp_pos = hit_pos

	match _brush_mode:
		BRUSH_ERASE:
			_erase_brush_at(cont, hit_pos, rad * 1.05)
		BRUSH_GRASS:
			_stamp_grass_brush(cont, root, hit, rad, strength_val, allow_merge, spawn_3d)
		BRUSH_MOSS:
			_stamp_surface_patch(cont, root, SurfacePatch.KIND_MOSS, hit, rad, strength_val, allow_merge)
		BRUSH_DESTROYED:
			_stamp_surface_patch(cont, root, SurfacePatch.KIND_DESTROYED, hit, rad, strength_val, allow_merge)
		BRUSH_BUSH:
			_stamp_bush_brush(cont, root, hit, rad)


func _commit_brush_stroke_undo(action_name: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	var cont := _brush_stroke_parent
	if root == null or cont == null or not is_instance_valid(cont):
		_brush_stroke_added.clear()
		_brush_stroke_erased.clear()
		_brush_stroke_modified.clear()
		return

	var has_any := (not _brush_stroke_added.is_empty()) or (not _brush_stroke_erased.is_empty()) or (not _brush_stroke_modified.is_empty())
	if has_any:
		var ur := get_undo_redo()
		ur.create_action(action_name)
		for n in _brush_stroke_added:
			if is_instance_valid(n):
				ur.add_do_method(cont, &"add_child", n, true)
				ur.add_do_method(self, &"_assign_owners_for_undo", n, root)
				ur.add_do_reference(n)
				ur.add_undo_method(cont, &"remove_child", n)
		for rec in _brush_stroke_erased:
			var p := rec["parent"] as Node
			var n := rec["node"] as Node
			if is_instance_valid(p) and is_instance_valid(n):
				ur.add_do_method(p, &"remove_child", n)
				ur.add_undo_method(p, &"add_child", n, true)
				ur.add_undo_method(self, &"_assign_owners_for_undo", n, root)
				ur.add_undo_reference(n)
		for node_k in _brush_stroke_modified.keys():
			var node := node_k as Node3D
			if not is_instance_valid(node):
				continue
			var rec: Dictionary = _brush_stroke_modified[node_k]
			if String(rec["kind"]) == "surface_patch" and node is SurfacePatch:
				var sp := node as SurfacePatch
				ur.add_do_property(sp, &"blobs", sp.blobs.duplicate())
				ur.add_undo_property(sp, &"blobs", rec["old_blobs"])
				ur.add_do_property(sp, &"strength", sp.strength)
				ur.add_undo_property(sp, &"strength", rec["old_strength"])
				ur.add_do_property(sp, &"edge_roughness", sp.edge_roughness)
				ur.add_undo_property(sp, &"edge_roughness", rec.get("old_edge_rough", 0.65))
			elif String(rec["kind"]) == "grass" and node is BrushGrassPatch:
				var g := node as BrushGrassPatch
				ur.add_do_property(g, &"seed_points", g.seed_points.duplicate())
				ur.add_undo_property(g, &"seed_points", rec["old_seeds"])
				ur.add_do_property(g, &"tuft_density", g.tuft_density)
				ur.add_undo_property(g, &"tuft_density", rec["old_den"])
		ur.commit_action(false)

	var added_c := _brush_stroke_added.size()
	var mod_c := _brush_stroke_modified.size()
	var del_c := _brush_stroke_erased.size()
	_brush_stroke_added.clear()
	_brush_stroke_erased.clear()
	_brush_stroke_modified.clear()
	if has_any:
		_set_status("%s (+%d new, %d updated, %d removed)." % [action_name, added_c, mod_c, del_c])


func _end_brush_stroke() -> void:
	if not _brush_painting:
		return
	_brush_painting = false
	var title := "Brush Erase" if _brush_mode == BRUSH_ERASE else ("Brush Paint (%s)" % BRUSH_NAMES[_brush_mode])
	_commit_brush_stroke_undo(title)


func _on_brush_edge_rough_changed(val: float) -> void:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return
	var updated := 0
	for n in sel.get_selected_nodes():
		if n is SurfacePatch:
			(n as SurfacePatch).edge_roughness = val
			updated += 1
	if updated > 0:
		_set_status("Updated Edge Roughness to %.2f on %d selected patch(es)." % [val, updated])


func _action_apply_edge_rough_all() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return
	var val := _brush_edge_rough_spin.value if _brush_edge_rough_spin != null else 0.65
	var patches: Array[SurfacePatch] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is SurfacePatch:
			patches.append(cur as SurfacePatch)
		for ch in cur.get_children():
			stack.append(ch)
	if patches.is_empty():
		_set_status("No SurfacePatch nodes found in scene.")
		return
	var ur := get_undo_redo()
	ur.create_action("Apply Edge Roughness To All Patches")
	for sp in patches:
		ur.add_do_property(sp, &"edge_roughness", val)
		ur.add_undo_property(sp, &"edge_roughness", sp.edge_roughness)
	ur.commit_action()
	_set_status("Applied Edge Roughness %.2f to %d patch(es)." % [val, patches.size()])


func _is_auto_brush_platform(sb: StaticBody3D) -> bool:
	var cur: Node = sb
	while cur != null:
		var cn := String(cur.name)
		if (
			cn == "StartingRoom"
			or cn == "StartingRoomKit"
			or cn == "AutoBackgroundSkyline"
			or cn == "Skyline"
			or cn == "SurfaceBrushes"
			or cn.begins_with("StartGate")
			or cn.begins_with("FinishGate")
			or cn.begins_with("Checkpoint")
			or cn.begins_with("SlideGate")
			or cn.begins_with("ArenaBarrier")
			or cn.begins_with("WallRun")
		):
			return false
		cur = cur.get_parent()
	var info: Dictionary = BRUSH_HELPER_SCRIPT.resolve_box_target(sb)
	if info.is_empty():
		return false
	var sz := info["size"] as Vector3
	if sz.x < 3.0 or sz.z < 3.0:
		return false
	if sz.y > maxf(sz.x, sz.z) * 1.6 and minf(sz.x, sz.z) < 4.5:
		return false
	return true


func _collect_selected_brush_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	var sel := EditorInterface.get_selection()
	if sel == null:
		return out
	for n in sel.get_selected_nodes():
		var direct: Dictionary = BRUSH_HELPER_SCRIPT.resolve_box_target(n)
		if not direct.is_empty():
			var own := direct["owner_node"] as Node3D
			if not seen.has(own):
				seen[own] = true
				out.append(direct)
			continue
		var stack: Array[Node] = [n]
		while not stack.is_empty():
			var cur := stack.pop_back() as Node
			if cur != n:
				var cn := String(cur.name)
				if (
					cn == "SurfaceBrushes"
					or cn == "AutoBackgroundSkyline"
					or cn == "Skyline"
					or cn == "QuickTestMarker"
					or cur is SupportLines
					or cur is SurfacePatch
					or cur is BrushGrassPatch
					or cur is MoodyBush
				):
					continue
			if cur is StaticBody3D:
				var info: Dictionary = BRUSH_HELPER_SCRIPT.resolve_box_target(cur)
				if not info.is_empty():
					var own := info["owner_node"] as Node3D
					if not seen.has(own):
						seen[own] = true
						out.append(info)
					continue
			elif cur is MeshInstance3D and (cur as MeshInstance3D).mesh is BoxMesh and not (cur.get_parent() is StaticBody3D):
				var info_m: Dictionary = BRUSH_HELPER_SCRIPT.resolve_box_target(cur)
				if not info_m.is_empty():
					var own_m := info_m["owner_node"] as Node3D
					if not seen.has(own_m):
						seen[own_m] = true
						out.append(info_m)
					continue
			for ch in cur.get_children():
				stack.append(ch)
	return out


func _auto_brush_targets(targets: Array[Dictionary], action_title: String, explicit_selection: bool = false) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_set_status("Open a 3D level scene first.")
		return
	if targets.is_empty():
		_set_status("No valid platform or block nodes found to auto-detail.")
		return

	var cov := _auto_brush_coverage.value if _auto_brush_coverage != null else 1.0
	var w_grass := maxf(_auto_brush_grass_pct.value if _auto_brush_grass_pct != null else 40.0, 0.0)
	var w_moss := maxf(_auto_brush_moss_pct.value if _auto_brush_moss_pct != null else 25.0, 0.0)
	var w_dest := maxf(_auto_brush_destroyed_pct.value if _auto_brush_destroyed_pct != null else 35.0, 0.0)
	var add_c13 := (_auto_brush_c13_extras_chk == null or _auto_brush_c13_extras_chk.button_pressed)
	var do_walls := (_auto_brush_walls_chk != null and _auto_brush_walls_chk.button_pressed)
	var spawn_3d := (_brush_3d_grass_chk == null or _brush_3d_grass_chk.button_pressed)
	var strength_val := _brush_opacity_spin.value if _brush_opacity_spin != null else 0.92
	var edge_rough := _brush_edge_rough_spin.value if _brush_edge_rough_spin != null else 0.65

	var w_tot := w_grass + w_moss + w_dest
	if w_tot <= 0.01 and not add_c13:
		_set_status("Enable at least one proportion > 0% or Courses 1-3 extras.")
		return

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	_brush_stroke_added.clear()
	_brush_stroke_erased.clear()
	_brush_stroke_modified.clear()
	var cont := _get_or_create_brush_container(root)
	_brush_stroke_parent = cont

	var detailed_surfaces := 0
	for tgt in targets:
		var owner_node := tgt["owner_node"] as Node3D
		var sz := tgt["size"] as Vector3
		var box_xf := tgt["xform"] as Transform3D
		var ortho_b := box_xf.basis
		var box_origin := box_xf.origin
		var top_n := (ortho_b * Vector3.UP).normalized()
		var seed_s := int(abs(round(box_origin.x * 5.0 + box_origin.y * 3.0 + box_origin.z * 7.0))) + rng.randi_range(1, 97)
		var did_any := false

		var min_deck := 1.6 if explicit_selection else 2.8
		var has_deck := top_n.y > 0.55 and sz.x >= min_deck and sz.z >= min_deck
		var is_tall_wall := sz.y >= 2.5 and (sz.x < 2.8 or sz.z < 2.8 or sz.y > maxf(sz.x, sz.z) * 1.4)

		if has_deck and (not is_tall_wall or not explicit_selection or minf(sz.x, sz.z) >= 2.8):
			did_any = true
			var area := sz.x * sz.z
			var base_top_y: float = BRUSH_HELPER_SCRIPT.get_platform_top_local_y(owner_node, sz.y)
			var top_local_y := base_top_y
			var max_blob_r := clampf(minf(sz.x, sz.z) * 0.40, 1.2, 5.2)

			if add_c13 and sz.x >= 7.5 and sz.z >= 7.5 and not BRUSH_HELPER_SCRIPT.platform_has_curbs(owner_node, box_origin, cont):
				var want_skin := base_top_y <= sz.y * 0.5 + 0.005
				var curbs: Node3D = BRUSH_HELPER_SCRIPT.make_platform_curbs_node(box_xf, sz, base_top_y, seed_s, Callable(self, "_get_material"), want_skin)
				cont.add_child(curbs)
				curbs.global_transform = box_xf
				_assign_owners_for_undo(curbs, root)
				_brush_stroke_added.append(curbs)
				if want_skin:
					top_local_y = base_top_y + 0.032

			var top_center_w := box_xf * Vector3(0.0, top_local_y, 0.0)
			var top_xform := Transform3D(ortho_b, top_center_w)
			var edge_inset := 0.48 if (add_c13 and sz.x >= 7.5 and sz.z >= 7.5) else 0.06
			var half_top := Vector2(maxf(sz.x * 0.5 - edge_inset, 0.45), maxf(sz.z * 0.5 - edge_inset, 0.45))

			var deck_grass: BrushGrassPatch = null
			if w_grass > 0.01:
				var g_scale := (w_grass / maxf(w_tot, 1.0)) * 2.5
				var g_den := clampf(0.95 * cov * g_scale, 0.16, 2.2)
				if spawn_3d:
					deck_grass = BrushGrassPatch.new()
					deck_grass.name = "AutoGrass_%d" % (Time.get_ticks_usec() % 1000000)
					deck_grass.tuft_density = clampf(g_den, 0.5, 2.0)
					deck_grass.seed_val = seed_s
					deck_grass.clamp_half_extents = Vector2(maxf(sz.x * 0.5 - 0.90, 0.35), maxf(sz.z * 0.5 - 0.90, 0.35))
					cont.add_child(deck_grass)
					deck_grass.global_transform = top_xform
					deck_grass.scatter_rect_courses_style(maxf(sz.x - 2.0, 1.6), maxf(sz.z - 2.0, 1.6), g_den, true, seed_s)
					deck_grass.owner = root
					_brush_stroke_added.append(deck_grass)

				var turf := SurfacePatch.new()
				turf.name = "AutoTurf_%d" % (Time.get_ticks_usec() % 1000000)
				turf.patch_kind = SurfacePatch.KIND_GRASS_TURF
				turf.strength = clampf(strength_val * 0.82, 0.35, 0.90)
				turf.edge_roughness = edge_rough
				turf.clamp_half_extents = half_top
				cont.add_child(turf)
				turf.global_transform = top_xform
				var turf_cnt := clampi(int(round((area / 44.0) * cov * g_scale)), 2, 12)
				for _ti in range(turf_cnt):
					var lx := 0.0
					var lz := 0.0
					var inset := rng.randf_range(0.5, minf(2.4, minf(sz.x, sz.z) * 0.28))
					if rng.randf() < 0.5:
						lx = (sz.x * 0.5 - inset) * (1.0 if rng.randf() < 0.5 else -1.0)
						lz = rng.randf_range(-sz.z * 0.44, sz.z * 0.44)
					else:
						lz = (sz.z * 0.5 - inset) * (1.0 if rng.randf() < 0.5 else -1.0)
						lx = rng.randf_range(-sz.x * 0.44, sz.x * 0.44)
					turf.add_blob_world(box_xf * Vector3(lx, top_local_y, lz), rng.randf_range(maxf(1.3, max_blob_r * 0.55), max_blob_r))
				turf.owner = root
				_brush_stroke_added.append(turf)

			if w_moss > 0.01:
				var m_scale := (w_moss / maxf(w_tot, 1.0)) * 4.0
				var moss := SurfacePatch.new()
				moss.name = "AutoMoss_%d" % (Time.get_ticks_usec() % 1000000)
				moss.patch_kind = SurfacePatch.KIND_MOSS
				moss.strength = clampf(strength_val * 0.90, 0.40, 0.95)
				moss.edge_roughness = edge_rough
				moss.clamp_half_extents = half_top
				cont.add_child(moss)
				moss.global_transform = top_xform
				var moss_cnt := clampi(int(round((area / 42.0) * cov * m_scale)), 2, 14)
				for _mi in range(moss_cnt):
					var lx := 0.0
					var lz := 0.0
					if rng.randf() < 0.72:
						var inset := rng.randf_range(0.4, minf(2.8, minf(sz.x, sz.z) * 0.32))
						if rng.randf() < 0.5:
							lx = (sz.x * 0.5 - inset) * (1.0 if rng.randf() < 0.5 else -1.0)
							lz = rng.randf_range(-sz.z * 0.46, sz.z * 0.46)
						else:
							lz = (sz.z * 0.5 - inset) * (1.0 if rng.randf() < 0.5 else -1.0)
							lx = rng.randf_range(-sz.x * 0.46, sz.x * 0.46)
					else:
						lx = rng.randf_range(-sz.x * 0.42, sz.x * 0.42)
						lz = rng.randf_range(-sz.z * 0.42, sz.z * 0.42)
					moss.add_blob_world(box_xf * Vector3(lx, top_local_y, lz), rng.randf_range(maxf(1.3, max_blob_r * 0.50), max_blob_r))
				moss.owner = root
				_brush_stroke_added.append(moss)

			if w_dest > 0.01:
				var d_scale := (w_dest / maxf(w_tot, 1.0)) * (100.0 / 35.0)
				var dest := SurfacePatch.new()
				dest.name = "AutoDestroyed_%d" % (Time.get_ticks_usec() % 1000000)
				dest.patch_kind = SurfacePatch.KIND_DESTROYED
				dest.strength = clampf(strength_val * 0.94, 0.45, 0.98)
				dest.edge_roughness = edge_rough
				dest.clamp_half_extents = half_top
				cont.add_child(dest)
				dest.global_transform = top_xform
				var dest_cnt := clampi(int(round((area / 38.0) * cov * d_scale)), 2, 14)
				for _di in range(dest_cnt):
					var lx := rng.randf_range(-sz.x * 0.42, sz.x * 0.42)
					var lz := rng.randf_range(-sz.z * 0.42, sz.z * 0.42)
					dest.add_blob_world(box_xf * Vector3(lx, top_local_y, lz), rng.randf_range(maxf(1.4, max_blob_r * 0.52), max_blob_r * 1.08))
				dest.owner = root
				_brush_stroke_added.append(dest)

				if add_c13 and sz.x >= 9.0 and sz.z >= 9.0:
					var rebar_n := 2 if (area >= 320.0 and cov >= 0.85) else 1
					for ri in range(rebar_n):
						var crack_len := clampf(minf(sz.x, sz.z) * 0.46, 3.2, 7.6)
						var crack_yaw := rng.randf_range(12.0, 168.0)
						var cx_off := rng.randf_range(-sz.x * 0.24, sz.x * 0.24)
						var cz_off := rng.randf_range(-sz.z * 0.24, sz.z * 0.24)
						var crack_w := box_xf * Vector3(cx_off, top_local_y, cz_off)
						var crack_node: Node3D = BRUSH_HELPER_SCRIPT.make_rebar_crack_node(crack_w, crack_len, crack_yaw, Callable(self, "_get_material"))
						cont.add_child(crack_node)
						crack_node.global_transform = Transform3D(ortho_b.rotated(top_n, deg_to_rad(crack_yaw)), crack_w)
						_assign_owners_for_undo(crack_node, root)
						_brush_stroke_added.append(crack_node)
						dest.add_blob_world(crack_w, clampf(crack_len * 0.48, 2.2, 4.4))
						if deck_grass != null:
							deck_grass.add_brush_circle_world(crack_w, 1.85, 1.25)

			if add_c13 and sz.x >= 8.5 and sz.z >= 8.5:
				var bx := maxf(sz.x * 0.5 - 1.45, 1.5)
				var bz := maxf(sz.z * 0.5 - 1.55, 1.5)
				var corners: Array[Vector2] = [
					Vector2(-bx, -bz),
					Vector2(bx, bz),
				]
				if sz.x >= 11.5 and sz.z >= 11.5 and cov >= 0.65:
					corners.append(Vector2(-bx, bz))
					corners.append(Vector2(bx, -bz))
				for ci in range(corners.size()):
					var c2 := corners[ci]
					var bpos := box_xf * Vector3(c2.x, top_local_y, c2.y)
					var bush: MoodyBush = BRUSH_HELPER_SCRIPT.spawn_moody_bush(
						(seed_s + ci) % 4,
						bpos,
						rng.randf_range(0.0, 360.0),
						rng.randf_range(0.88, 1.08)
					)
					if bush != null:
						cont.add_child(bush)
						bush.global_position = bpos
						bush.owner = root
						_brush_stroke_added.append(bush)

		var weather_walls_here := do_walls or (explicit_selection and is_tall_wall)
		if weather_walls_here and sz.y >= 2.5 and (w_moss + w_dest) > 0.01:
			did_any = true
			var wall_faces: Array[Dictionary] = [
				{"up": Vector3.LEFT, "x": Vector3.BACK, "u": sz.z, "v": sz.y, "off": Vector3(-sz.x * 0.5, 0.0, 0.0)},
				{"up": Vector3.RIGHT, "x": Vector3.FORWARD, "u": sz.z, "v": sz.y, "off": Vector3(sz.x * 0.5, 0.0, 0.0)},
				{"up": Vector3.FORWARD, "x": Vector3.LEFT, "u": sz.x, "v": sz.y, "off": Vector3(0.0, 0.0, -sz.z * 0.5)},
				{"up": Vector3.BACK, "x": Vector3.RIGHT, "u": sz.x, "v": sz.y, "off": Vector3(0.0, 0.0, sz.z * 0.5)},
			]
			var wm_ratio := w_moss / (w_moss + w_dest)
			for wf in wall_faces:
				var span_u := float(wf["u"])
				var span_v := float(wf["v"])
				if span_u < 2.6:
					continue
				var w_cnt := clampi(int(round((span_u * minf(span_v, 14.0) / 48.0) * cov)), 1, 6)
				var up_w := (ortho_b * (wf["up"] as Vector3)).normalized()
				var x_w := (ortho_b * (wf["x"] as Vector3)).normalized()
				var z_w := x_w.cross(up_w).normalized()
				var face_c := box_xf * (wf["off"] as Vector3)
				var face_xf := Transform3D(Basis(x_w, up_w, z_w), face_c)
				var face_half := Vector2(span_u * 0.495, span_v * 0.495)

				var w_moss_p: SurfacePatch = null
				var w_dest_p: SurfacePatch = null
				for _wi in range(w_cnt):
					var is_m := rng.randf() < wm_ratio
					var lu := rng.randf_range(-span_u * 0.42, span_u * 0.42)
					var lv := rng.randf_range(-minf(span_v * 0.40, 6.0), minf(span_v * 0.40, 6.0))
					var w_pt := face_xf * Vector3(lu, 0.0, lv)
					var wrad := rng.randf_range(1.6, minf(4.0, minf(span_u, span_v) * 0.42))
					if is_m:
						if w_moss_p == null:
							w_moss_p = SurfacePatch.new()
							w_moss_p.name = "AutoWallMoss_%d" % (Time.get_ticks_usec() % 1000000)
							w_moss_p.patch_kind = SurfacePatch.KIND_MOSS
							w_moss_p.strength = clampf(strength_val * 0.85, 0.35, 0.90)
							w_moss_p.edge_roughness = edge_rough
							w_moss_p.clamp_half_extents = face_half
							cont.add_child(w_moss_p)
							w_moss_p.global_transform = face_xf
							w_moss_p.owner = root
							_brush_stroke_added.append(w_moss_p)
						w_moss_p.add_blob_world(w_pt, wrad)
					else:
						if w_dest_p == null:
							w_dest_p = SurfacePatch.new()
							w_dest_p.name = "AutoWallDestroyed_%d" % (Time.get_ticks_usec() % 1000000)
							w_dest_p.patch_kind = SurfacePatch.KIND_DESTROYED
							w_dest_p.strength = clampf(strength_val * 0.90, 0.40, 0.95)
							w_dest_p.edge_roughness = edge_rough
							w_dest_p.clamp_half_extents = face_half
							cont.add_child(w_dest_p)
							w_dest_p.global_transform = face_xf
							w_dest_p.owner = root
							_brush_stroke_added.append(w_dest_p)
						w_dest_p.add_blob_world(w_pt, wrad)

		if did_any:
			detailed_surfaces += 1

	if detailed_surfaces == 0:
		_set_status("Selected block(s) too small or not box platforms to auto-detail.")
		return
	_commit_brush_stroke_undo("%s (%d surfaces)" % [action_title, detailed_surfaces])


func _action_auto_brush_selected() -> void:
	var targets := _collect_selected_brush_targets()
	if targets.is_empty():
		_set_status("Select 1 or more platform/block nodes (or their Mesh) first.")
		return
	_auto_brush_targets(targets, "Auto-Detail Selected", true)


func _action_auto_brush_whole_level() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_set_status("Open a 3D level scene first.")
		return
	var targets: Array[Dictionary] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is StaticBody3D and _is_auto_brush_platform(cur as StaticBody3D):
			var info: Dictionary = BRUSH_HELPER_SCRIPT.resolve_box_target(cur)
			if not info.is_empty():
				targets.append(info)
		for ch in cur.get_children():
			stack.append(ch)
	_auto_brush_targets(targets, "Auto-Detail Whole Level", false)


func _action_clear_all_brushes() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return
	var cont := root.find_child("SurfaceBrushes", true, false)
	if cont == null or cont.get_parent() == null:
		_set_status("No painted SurfaceBrushes found in scene.")
		return
	var p := cont.get_parent()
	var ur := get_undo_redo()
	ur.create_action("Clear All Brush Details")
	ur.add_do_method(p, &"remove_child", cont)
	ur.add_undo_method(p, &"add_child", cont, true)
	ur.add_undo_method(self, &"_assign_owners_for_undo", cont, root)
	ur.add_undo_reference(cont)
	ur.commit_action()
	_set_status("Cleared all painted brush details.")
