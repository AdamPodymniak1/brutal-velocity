@tool
class_name BrutalistWorldBuilder
extends Node3D


const GRID_SHADER: Shader = preload("res://shaders/brutalist_grid.gdshader")
const WILD_GRASS_SHADER: Shader = preload("res://shaders/wild_grass.gdshader")
const BOUNCE_PAD_SCRIPT: Script = preload("res://scripts/bounce_pad.gd")
const CHECKPOINT_SCRIPT: Script = preload("res://scripts/checkpoint_gate.gd")
const GRIND_RAIL_SCRIPT: Script = preload("res://scripts/grind_rail.gd")
const PROP_SPRITE_25D_SCRIPT: Script = preload("res://scripts/prop_sprite_25d.gd")
const DEFAULT_BAKED_DIR: String = "res://scenes/baked"
const QUICK_TEST_CFG_PATH: String = "user://editor_quick_test.cfg"
const CABLE_TOP_Y: float = 1400.0
const ABYSS_Y: float = -360.0

@export_enum("all", "sandbox", "custom") var map_mode: String = "all"
@export var use_baked_scene: bool = false
@export var apply_code_overrides: bool = true
@export var baked_scene_path: String = ""
@export var custom_course_id: int = 0
@export var custom_course_title: String = "CUSTOM LEVEL"
@export var custom_total_checkpoints: int = 2
@export var custom_spawn_pos: Vector3 = Vector3(0.0, 0.0, 0.0)
@export var custom_spawn_yaw_deg: float = 0.0
@export var ambiance_preset: int = -1
@export_tool_button("Bake to Editable Scene", "PackedScene") var bake_button: Callable = _bake_to_editable_scene
@export_tool_button("Sync Baked Edits to Code", "Save") var sync_button: Callable = sync_baked_edits_to_code
@export_tool_button("Revert to Code (Keep Edits)", "Reload") var revert_button: Callable = _revert_to_procedural
@export_tool_button("Clear Code Overrides", "Clear") var clear_overrides_button: Callable = clear_code_overrides

var _mat_concrete: ShaderMaterial
var _mat_dark_concrete: ShaderMaterial
var _mat_light_concrete: ShaderMaterial
var _mat_wallrun: ShaderMaterial
var _mat_bounce: ShaderMaterial
var _mat_slide_hazard: ShaderMaterial
var _mat_checkpoint: ShaderMaterial
var _mat_finish: ShaderMaterial
var _mat_megastructure: ShaderMaterial
var _mat_facade: ShaderMaterial
var _mat_roof_asphalt: ShaderMaterial
var _mat_rust_steel: ShaderMaterial
var _mat_blue_plaster: ShaderMaterial
var _mat_brick_facade: ShaderMaterial
var _mat_green_steel: ShaderMaterial
var _mat_damaged_concrete: ShaderMaterial
var _mat_moss_brick: ShaderMaterial
var _mat_park_paving: ShaderMaterial
var _mat_damaged_plaster: ShaderMaterial
var _mat_rust_corrugated: ShaderMaterial
var _mat_blue_metal: ShaderMaterial
var _mat_metal_cladding: ShaderMaterial
var _mat_broken_brick: ShaderMaterial
var _mat_concrete_debris: ShaderMaterial
var _mat_cracked_concrete: ShaderMaterial
var _mat_cracked_wall: ShaderMaterial
var _mat_cracked_plaster: ShaderMaterial
var _mat_moss_bed: ShaderMaterial
var _mat_fluor_light: StandardMaterial3D
var _mat_distant_slit: StandardMaterial3D
var _mat_window_dark: StandardMaterial3D
var _mat_window_warm: StandardMaterial3D
var _mat_cable: Material
var _seethrough_shader: Shader
var _prop_seethrough_cache: Dictionary = {}
var _foliage_cache: Dictionary = {}
var _grass_transforms: Array[Transform3D] = []
var _grass_customs: Array[Color] = []
var _cable_transforms: Array[Transform3D] = []
var _bush_batches: Dictionary = {}
var _course_bounds: Array[AABB] = []
var _wallrun_candidates: Array[Dictionary] = []
var _rail_counter: int = 0
var _smoke_tex: Texture2D
var _grass_card_tex: Texture2D
var _unit_box_mesh: BoxMesh

var _generated_root: Node3D
var _current_parent: Node3D
var _is_baking: bool = false
var _mat_by_key: Dictionary = {}


func get_map_patch_key() -> String:
	if map_mode == "custom":
		var slug := custom_course_title.to_lower().strip_edges().replace(" ", "_")
		return "custom_%d_%s" % [custom_course_id, slug]
	return map_mode


func get_effective_baked_path() -> String:
	var p := baked_scene_path.strip_edges()
	if not p.is_empty() and p != "res://scenes/baked_world.tscn":
		return p
	return "%s/baked_%s.tscn" % [DEFAULT_BAKED_DIR, get_map_patch_key()]


func get_material_by_key(key: String) -> Material:
	if _mat_by_key.is_empty():
		_init_materials(false)
	if _mat_by_key.has(key):
		return _mat_by_key[key] as Material
	var disk_p := "res://materials/%s.tres" % key
	if ResourceLoader.exists(disk_p):
		var loaded := ResourceLoader.load(disk_p) as Material
		if loaded != null:
			_mat_by_key[key] = loaded
			return loaded
	return _mat_concrete


func _ready() -> void:
	if baked_scene_path.strip_edges().is_empty() or baked_scene_path == "res://scenes/baked_world.tscn":
		baked_scene_path = get_effective_baked_path()
	if map_mode == "custom":
		_init_materials(false)
		_apply_saved_ambiance()
		_configure_player_spawns()
		return
	if use_baked_scene:
		var old_gen := get_node_or_null("GeneratedWorld")
		if old_gen != null:
			remove_child(old_gen)
			old_gen.queue_free()
		var baked_inst := get_node_or_null("BakedWorld") as Node3D
		var b_path := get_effective_baked_path()
		if baked_inst == null and ResourceLoader.exists(b_path):
			var packed := ResourceLoader.load(b_path) as PackedScene
			if packed != null:
				baked_inst = packed.instantiate() as Node3D
				if baked_inst != null:
					baked_inst.name = "BakedWorld"
					add_child(baked_inst)
		if baked_inst != null and not Engine.is_editor_hint():
			_strip_baked_track_signs(baked_inst)
		_apply_saved_ambiance()
		_configure_player_spawns()
		return
	_build_world()


func _apply_saved_ambiance() -> void:
	var target_preset := ambiance_preset
	if target_preset < 0 and apply_code_overrides and map_mode != "custom":
		target_preset = LevelPatchSystem.get_ambiance_override(get_map_patch_key())
	if target_preset >= 0 and get_parent() != null:
		LevelAmbiance.apply_preset_to_scene(get_parent(), target_preset)


func _strip_baked_track_signs(baked_root: Node3D) -> void:
	for cname: String in ["Course1", "Course2", "Course3"]:
		var cn := baked_root.get_node_or_null(cname)
		if cn == null:
			continue
		for child in cn.get_children():
			if child is Label3D:
				child.visible = false
				child.queue_free()


func _wants_map(key: String) -> bool:
	return map_mode == "all" or map_mode == key


func _configure_player_spawns() -> void:
	if Engine.is_editor_hint():
		return
	var player := get_tree().root.find_child("Player", true, false) as PlayerController
	if player != null:
		player.sandbox_spawn = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 8.0))
		player.single_map_mode = (map_mode != "all")
		match map_mode:
			"custom":
				var c_basis := Basis(Vector3.UP, deg_to_rad(custom_spawn_yaw_deg))
				var c_xf := Transform3D(c_basis, custom_spawn_pos)
				player.active_respawn = c_xf
				player.global_transform = c_xf
				player.active_course_id = custom_course_id
				player.total_checkpoints = custom_total_checkpoints
				player.current_zone = custom_course_title
				player.course_best_time = GameSettings.get_best_time(custom_course_id) if custom_course_id >= 1 else -1.0
			_:
				player.active_respawn = player.sandbox_spawn
				player.global_transform = player.sandbox_spawn
				player.active_course_id = 0
				player.total_checkpoints = 2
				player.current_zone = "SANDBOX"
		player.set_grounded_spawn()
		_try_apply_quick_test(player)
		player.zone_changed.emit(player.current_zone)


func _try_apply_quick_test(player: PlayerController) -> void:
	if Engine.is_editor_hint() or player == null:
		return
	if not FileAccess.file_exists(QUICK_TEST_CFG_PATH):
		return
	var cfg := ConfigFile.new()
	if cfg.load(QUICK_TEST_CFG_PATH) != OK:
		return
	var created_unix := int(cfg.get_value("quick_test", "timestamp", 0))
	var now_unix := int(Time.get_unix_time_from_system())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(QUICK_TEST_CFG_PATH))
	if now_unix - created_unix > 30:
		return
	var test_pos: Vector3 = cfg.get_value("quick_test", "pos", player.global_position)
	var test_yaw: float = float(cfg.get_value("quick_test", "yaw_deg", 0.0))
	var start_spd: float = float(cfg.get_value("quick_test", "start_speed", 0.0))
	var perk_idx: int = int(cfg.get_value("quick_test", "perk_type", -1))
	player.apply_quick_test_spawn(test_pos, test_yaw, start_spd, perk_idx)


func _build_world() -> void:
	if map_mode == "custom":
		_init_materials(false)
		_configure_player_spawns()
		return
	var existing := get_node_or_null("GeneratedWorld")
	if existing != null:
		remove_child(existing)
		existing.queue_free()

	_generated_root = Node3D.new()
	_generated_root.name = "GeneratedWorld"
	add_child(_generated_root)

	_init_materials(false)
	_populate_world_into(_generated_root, apply_code_overrides, false)
	_apply_saved_ambiance()
	_configure_player_spawns()


func _populate_world_into(root: Node3D, apply_overrides: bool = true, save_baseline_before_patch: bool = false) -> void:
	_grass_transforms.clear()
	_grass_customs.clear()
	_cable_transforms.clear()
	_bush_batches.clear()
	_course_bounds.clear()
	_wallrun_candidates.clear()
	_rail_counter = 0
	if _unit_box_mesh == null:
		_unit_box_mesh = BoxMesh.new()
		_unit_box_mesh.size = Vector3.ONE

	if _wants_map("sandbox"):
		var sandbox_node := Node3D.new()
		sandbox_node.name = "Sandbox"
		root.add_child(sandbox_node)
		_current_parent = sandbox_node
		_build_sandbox_proving_grounds()


	var skyline_node := Node3D.new()
	skyline_node.name = "Skyline"
	root.add_child(skyline_node)
	_current_parent = skyline_node
	_build_ambient_brutalist_skyline()

	var bio_node := Node3D.new()
	bio_node.name = "ArtificialGreenZones"
	root.add_child(bio_node)
	_current_parent = bio_node
	_build_artificial_green_zones()

	var detail_node := Node3D.new()
	detail_node.name = "MegastructureDetails"
	root.add_child(detail_node)
	_current_parent = detail_node
	_build_megastructure_details()
	_finalize_wallrun_structures()

	var p_key := get_map_patch_key()
	LevelPatchSystem.stamp_procedural_uids(root, p_key)
	if save_baseline_before_patch:
		var base_snap := LevelPatchSystem.capture_baseline(root, p_key)
		LevelPatchSystem.save_baseline(p_key, base_snap)
	if apply_overrides:
		LevelPatchSystem.apply_patch(root, p_key, Callable(self, &"get_material_by_key"))

	_append_all_rail_cables(root)
	_flush_wild_grass_multimesh(root)
	_flush_bush_multimeshes(root)
	_flush_cable_multimesh(root)


func _append_all_rail_cables(root: Node3D) -> void:
	var prev_parent := _current_parent
	for sec_name in LevelPatchSystem.SECTION_NAMES:
		var sec := root.get_node_or_null(sec_name)
		if sec == null:
			continue
		for ch in sec.get_children():
			if ch is GrindRail:
				var gr := ch as GrindRail
				for hp in gr.get_hanger_world_points():
					if not gr.auto_support_lines:
						_add_cable_segment(hp + Vector3(0.0, 0.34, 0.0), Vector3(hp.x, CABLE_TOP_Y, hp.z), 0.135)
					_course_bounds.append(AABB(hp - Vector3(2.0, 2.0, 2.0), Vector3(4.0, 4.0, 4.0)))
	_current_parent = prev_parent


func bake_to_editable_scene() -> String:
	_bake_to_editable_scene()
	return get_effective_baked_path()


func _bake_to_editable_scene() -> void:
	if map_mode == "custom":
		print("Custom levels are already directly editable scenes.")
		return
	var save_path := get_effective_baked_path()
	baked_scene_path = save_path

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_path.get_base_dir()))

	_is_baking = true
	_init_materials(true)

	var bake_root := Node3D.new()
	bake_root.name = "BakedWorld"
	add_child(bake_root)
	_populate_world_into(bake_root, apply_code_overrides, true)
	_assign_owner_recursive(bake_root, bake_root)

	var packed := PackedScene.new()
	var pack_err := packed.pack(bake_root)
	remove_child(bake_root)
	bake_root.queue_free()
	_is_baking = false

	if pack_err != OK:
		push_error("Failed to pack baked world scene: %d" % pack_err)
		return

	var save_err := ResourceSaver.save(packed, save_path)
	if save_err != OK:
		push_error("Failed to save baked world scene to %s: %d" % [save_path, save_err])
		return

	var old_gen := get_node_or_null("GeneratedWorld")
	if old_gen != null:
		remove_child(old_gen)
		old_gen.queue_free()

	var old_baked := get_node_or_null("BakedWorld")
	if old_baked != null:
		remove_child(old_baked)
		old_baked.queue_free()

	var reloaded := ResourceLoader.load(save_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if reloaded != null:
		var inst := reloaded.instantiate()
		inst.name = "BakedWorld"
		add_child(inst)
		if Engine.is_editor_hint() and get_tree() != null and get_tree().edited_scene_root != null:
			inst.owner = get_tree().edited_scene_root

	use_baked_scene = true
	notify_property_list_changed()
	print("Baked editable world to %s" % save_path)


func sync_baked_edits_to_code(external_baked_root: Node3D = null) -> Dictionary:
	if map_mode == "custom":
		return {"modified": 0, "added": 0, "deleted": 0}
	var p_key := get_map_patch_key()
	var source_root := external_baked_root
	var temp_inst: Node3D = null
	if source_root == null:
		source_root = get_node_or_null("BakedWorld") as Node3D
	if source_root == null:
		var b_path := get_effective_baked_path()
		if ResourceLoader.exists(b_path):
			var packed := ResourceLoader.load(b_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
			if packed != null:
				temp_inst = packed.instantiate() as Node3D
				source_root = temp_inst
	if source_root == null:
		return {"modified": 0, "added": 0, "deleted": 0}
	var stats := LevelPatchSystem.sync_baked_to_patch(source_root, p_key)
	if temp_inst != null:
		temp_inst.free()
	print("Synced baked edits -> code overrides for '%s': %d modified, %d added, %d deleted." % [p_key, int(stats["modified"]), int(stats["added"]), int(stats["deleted"])])
	return stats


func _revert_to_procedural() -> void:
	revert_to_procedural(true)


func revert_to_procedural(sync_baked_first: bool = true) -> Dictionary:
	if map_mode == "custom":
		return {"modified": 0, "added": 0, "deleted": 0}
	var stats := {"modified": 0, "added": 0, "deleted": 0}
	if sync_baked_first:
		stats = sync_baked_edits_to_code()
	use_baked_scene = false
	var old_baked := get_node_or_null("BakedWorld")
	if old_baked != null:
		remove_child(old_baked)
		old_baked.queue_free()
	_build_world()
	notify_property_list_changed()
	print("Reverted BrutalistWorld to procedural code with synced hand edits applied.")
	return stats


func clear_code_overrides() -> void:
	if map_mode == "custom":
		return
	var p_key := get_map_patch_key()
	LevelPatchSystem.clear_patch(p_key)
	use_baked_scene = false
	var old_baked := get_node_or_null("BakedWorld")
	if old_baked != null:
		remove_child(old_baked)
		old_baked.queue_free()
	_build_world()
	notify_property_list_changed()
	print("Cleared all code overrides for '%s' and rebuilt pure procedural world." % p_key)


func _assign_owner_recursive(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		if (
			child is GrindRail
			or child is GrappleAnchor
			or child is PerkPickup
			or child is SpeedArrestor
			or child is KineticEnemy
			or child is ArenaBarrier
			or child is ArenaTrigger
			or child is VoidUpdraft
			or child is PropSprite25D
		):
			continue
		_assign_owner_recursive(child, owner_root)


func _init_materials(save_to_disk: bool = false) -> void:
	if save_to_disk:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://materials"))

	_mat_concrete = _make_mat(
		Color(0.55, 0.56, 0.57),
		Color(0.36, 0.37, 0.38),
		Color(0.24, 0.25, 0.26),
		Color(0.76, 0.78, 0.78),
		0, 0.90, 0.04, 0.35,
		"res://materials/concrete.tres" if save_to_disk else "",
		"concrete_pavement_02", 0.14, 0.85, 0.95
	)
	_mat_dark_concrete = _make_mat(
		Color(0.36, 0.37, 0.39),
		Color(0.24, 0.25, 0.27),
		Color(0.15, 0.16, 0.18),
		Color(0.74, 0.76, 0.76),
		0, 0.88, 0.06, 0.35,
		"res://materials/dark_concrete.tres" if save_to_disk else "",
		"concrete_slab_wall", 0.11, 0.85, 1.0
	)
	_mat_light_concrete = _make_mat(
		Color(0.66, 0.67, 0.68),
		Color(0.46, 0.47, 0.48),
		Color(0.32, 0.33, 0.34),
		Color(0.80, 0.82, 0.82),
		0, 0.88, 0.03, 0.35,
		"res://materials/light_concrete.tres" if save_to_disk else "",
		"concrete_layers_02", 0.14, 0.86, 0.95
	)
	_mat_wallrun = _make_mat(
		Color(0.46, 0.48, 0.49),
		Color(0.30, 0.31, 0.32),
		Color(0.20, 0.21, 0.22),
		Color(0.88, 0.64, 0.26),
		1, 0.84, 0.08, 0.28,
		"res://materials/wallrun.tres" if save_to_disk else "",
		"anti_slip_concrete", 0.20, 0.88, 1.05
	)
	_mat_bounce = _make_mat(
		Color(0.32, 0.38, 0.40),
		Color(0.22, 0.24, 0.25),
		Color(0.14, 0.15, 0.16),
		Color(0.46, 0.37, 0.19),
		2, 0.56, 0.24, 0.05,
		"res://materials/bounce.tres" if save_to_disk else "",
		"metal_plate_02", 0.22, 0.72, 0.85
	)
	_mat_slide_hazard = _make_mat(
		Color(0.36, 0.34, 0.34),
		Color(0.24, 0.23, 0.23),
		Color(0.16, 0.15, 0.15),
		Color(0.78, 0.28, 0.22),
		3, 0.80, 0.14, 0.22,
		"res://materials/slide_hazard.tres" if save_to_disk else "",
		"corrugated_iron_02", 0.20, 0.76, 0.92
	)
	_mat_checkpoint = _make_mat(
		Color(0.42, 0.48, 0.50),
		Color(0.28, 0.30, 0.31),
		Color(0.18, 0.19, 0.20),
		Color(0.42, 0.50, 0.42),
		4, 0.62, 0.18, 0.05,
		"res://materials/checkpoint.tres" if save_to_disk else "",
		"concrete_floor_worn_001", 0.18, 0.75, 0.85
	)
	_mat_finish = _make_mat(
		Color(0.54, 0.50, 0.44),
		Color(0.34, 0.33, 0.30),
		Color(0.22, 0.21, 0.19),
		Color(0.58, 0.22, 0.17),
		4, 0.58, 0.20, 0.08,
		"res://materials/finish.tres" if save_to_disk else "",
		"concrete_layers_02", 0.18, 0.75, 0.85
	)
	_mat_megastructure = _make_mat(
		Color(0.42, 0.44, 0.46),
		Color(0.28, 0.29, 0.31),
		Color(0.18, 0.19, 0.21),
		Color(0.72, 0.74, 0.74),
		0, 0.90, 0.08, 0.18,
		"res://materials/megastructure.tres" if save_to_disk else "",
		"concrete_block_wall_02", 0.055, 0.88, 0.98
	)
	_mat_facade = _make_mat(
		Color(0.54, 0.55, 0.56),
		Color(0.34, 0.35, 0.37),
		Color(0.22, 0.23, 0.25),
		Color(0.76, 0.78, 0.78),
		0, 0.88, 0.04, 0.15,
		"res://materials/facade.tres" if save_to_disk else "",
		"concrete_tile_facade", 0.12, 0.90, 1.02
	)
	_mat_roof_asphalt = _make_mat(
		Color(0.40, 0.42, 0.44),
		Color(0.26, 0.27, 0.28),
		Color(0.18, 0.19, 0.20),
		Color(0.74, 0.76, 0.76),
		0, 0.92, 0.03, 0.12,
		"res://materials/roof_asphalt.tres" if save_to_disk else "",
		"asphalt_02", 0.18, 0.92, 1.05
	)
	_mat_rust_steel = _make_mat(
		Color(0.68, 0.44, 0.34),
		Color(0.44, 0.28, 0.22),
		Color(0.28, 0.18, 0.14),
		Color(0.84, 0.58, 0.36),
		0, 0.78, 0.34, 0.12,
		"res://materials/rust_steel.tres" if save_to_disk else "",
		"rusty_metal_02", 0.22, 0.92, 1.05
	)
	_mat_blue_plaster = _make_mat(
		Color(0.48, 0.60, 0.64),
		Color(0.32, 0.40, 0.44),
		Color(0.22, 0.28, 0.30),
		Color(0.66, 0.78, 0.80),
		0, 0.88, 0.03, 0.12,
		"res://materials/blue_plaster.tres" if save_to_disk else "",
		"blue_plaster_weathered", 0.14, 0.90, 0.98
	)
	_mat_brick_facade = _make_mat(
		Color(0.64, 0.48, 0.42),
		Color(0.44, 0.32, 0.28),
		Color(0.28, 0.20, 0.18),
		Color(0.76, 0.60, 0.50),
		0, 0.90, 0.02, 0.12,
		"res://materials/brick_facade.tres" if save_to_disk else "",
		"brick_wall_005", 0.16, 0.92, 1.08
	)
	_mat_green_steel = _make_mat(
		Color(0.44, 0.56, 0.48),
		Color(0.28, 0.36, 0.30),
		Color(0.18, 0.24, 0.20),
		Color(0.62, 0.74, 0.64),
		0, 0.76, 0.32, 0.12,
		"res://materials/green_steel.tres" if save_to_disk else "",
		"green_metal_rust", 0.20, 0.92, 1.02
	)
	_mat_damaged_concrete = _make_mat(
		Color(0.50, 0.51, 0.50),
		Color(0.32, 0.33, 0.32),
		Color(0.20, 0.21, 0.20),
		Color(0.74, 0.74, 0.70),
		0, 0.92, 0.03, 0.12,
		"res://materials/damaged_concrete.tres" if save_to_disk else "",
		"damaged_concrete_floor", 0.16, 0.94, 1.12
	)
	_mat_moss_brick = _make_mat(
		Color(0.56, 0.48, 0.40),
		Color(0.38, 0.32, 0.28),
		Color(0.24, 0.20, 0.18),
		Color(0.62, 0.68, 0.48),
		0, 0.92, 0.02, 0.10,
		"res://materials/moss_brick.tres" if save_to_disk else "",
		"brick_moss_001", 0.18, 0.94, 1.12
	)
	_mat_park_paving = _make_mat(
		Color(0.46, 0.54, 0.44),
		Color(0.30, 0.36, 0.30),
		Color(0.20, 0.24, 0.20),
		Color(0.54, 0.74, 0.50),
		5, 0.92, 0.02, 0.10,
		"res://materials/park_paving.tres" if save_to_disk else "",
		"grass_concrete_pavement", 0.20, 0.95, 1.08
	)
	_mat_damaged_plaster = _make_mat(
		Color(0.62, 0.58, 0.52),
		Color(0.42, 0.39, 0.35),
		Color(0.28, 0.26, 0.23),
		Color(0.78, 0.74, 0.66),
		0, 0.92, 0.02, 0.10,
		"res://materials/damaged_plaster.tres" if save_to_disk else "",
		"damaged_plaster", 0.15, 0.92, 1.05
	)
	_mat_rust_corrugated = _make_mat(
		Color(0.60, 0.42, 0.34),
		Color(0.38, 0.26, 0.22),
		Color(0.24, 0.16, 0.14),
		Color(0.80, 0.54, 0.34),
		0, 0.82, 0.28, 0.10,
		"res://materials/rust_corrugated.tres" if save_to_disk else "",
		"rusty_corrugated_iron", 0.20, 0.94, 1.10
	)
	_mat_blue_metal = _make_mat(
		Color(0.38, 0.48, 0.56),
		Color(0.24, 0.31, 0.36),
		Color(0.16, 0.20, 0.24),
		Color(0.62, 0.74, 0.82),
		0, 0.76, 0.34, 0.10,
		"res://materials/blue_metal.tres" if save_to_disk else "",
		"blue_metal_plate", 0.22, 0.92, 1.04
	)
	_mat_metal_cladding = _make_mat(
		Color(0.46, 0.48, 0.50),
		Color(0.30, 0.32, 0.34),
		Color(0.20, 0.21, 0.22),
		Color(0.72, 0.74, 0.76),
		0, 0.78, 0.32, 0.10,
		"res://materials/metal_cladding.tres" if save_to_disk else "",
		"box_profile_metal_sheet", 0.22, 0.92, 1.06
	)
	_mat_broken_brick = _make_mat(
		Color(0.58, 0.44, 0.38),
		Color(0.38, 0.29, 0.25),
		Color(0.24, 0.18, 0.16),
		Color(0.74, 0.58, 0.48),
		0, 0.94, 0.02, 0.10,
		"res://materials/broken_brick.tres" if save_to_disk else "",
		"broken_brick_wall", 0.18, 0.94, 1.12
	)
	_mat_concrete_debris = _make_mat(
		Color(0.52, 0.52, 0.50),
		Color(0.34, 0.34, 0.32),
		Color(0.22, 0.22, 0.21),
		Color(0.74, 0.74, 0.70),
		0, 0.94, 0.02, 0.10,
		"res://materials/concrete_debris.tres" if save_to_disk else "",
		"concrete_debris", 0.18, 0.94, 1.14
	)
	_mat_cracked_concrete = _make_mat(
		Color(0.54, 0.54, 0.53),
		Color(0.35, 0.35, 0.35),
		Color(0.23, 0.23, 0.23),
		Color(0.74, 0.75, 0.74),
		0, 0.93, 0.03, 0.10,
		"res://materials/cracked_concrete.tres" if save_to_disk else "",
		"cracked_concrete", 0.18, 0.95, 1.18
	)
	_mat_cracked_wall = _make_mat(
		Color(0.46, 0.47, 0.47),
		Color(0.30, 0.31, 0.31),
		Color(0.19, 0.20, 0.20),
		Color(0.72, 0.73, 0.73),
		0, 0.93, 0.03, 0.10,
		"res://materials/cracked_wall.tres" if save_to_disk else "",
		"cracked_concrete_wall", 0.16, 0.95, 1.18
	)
	_mat_cracked_plaster = _make_mat(
		Color(0.58, 0.55, 0.50),
		Color(0.38, 0.36, 0.33),
		Color(0.25, 0.24, 0.22),
		Color(0.76, 0.72, 0.66),
		0, 0.93, 0.02, 0.10,
		"res://materials/cracked_plaster.tres" if save_to_disk else "",
		"worn_cracked_plaster", 0.16, 0.94, 1.14
	)
	_mat_moss_bed = _make_mat(
		Color(0.30, 0.44, 0.34),
		Color(0.20, 0.30, 0.24),
		Color(0.14, 0.20, 0.16),
		Color(0.48, 0.72, 0.54),
		5, 0.92, 0.02, 0.10,
		"res://materials/moss_bed.tres" if save_to_disk else "",
		"concrete_moss", 0.22, 0.92, 1.05
	)

	_mat_fluor_light = StandardMaterial3D.new()
	_mat_fluor_light.albedo_color = Color(0.84, 0.88, 0.86)
	_mat_fluor_light.emission_enabled = true
	_mat_fluor_light.emission = Color(0.82, 0.88, 0.86)
	_mat_fluor_light.emission_energy_multiplier = 1.45
	_mat_fluor_light.roughness = 0.35

	_mat_distant_slit = StandardMaterial3D.new()
	_mat_distant_slit.albedo_color = Color(0.82, 0.84, 0.82)
	_mat_distant_slit.emission_enabled = true
	_mat_distant_slit.emission = Color(0.80, 0.82, 0.80)
	_mat_distant_slit.emission_energy_multiplier = 1.15
	_mat_distant_slit.roughness = 0.4

	_mat_window_dark = StandardMaterial3D.new()
	_mat_window_dark.albedo_color = Color(0.11, 0.12, 0.14)
	_mat_window_dark.roughness = 0.28
	_mat_window_dark.metallic = 0.25

	_mat_window_warm = StandardMaterial3D.new()
	_mat_window_warm.albedo_color = Color(0.82, 0.76, 0.62)
	_mat_window_warm.emission_enabled = true
	_mat_window_warm.emission = Color(0.80, 0.72, 0.56)
	_mat_window_warm.emission_energy_multiplier = 0.85
	_mat_window_warm.roughness = 0.40

	_seethrough_shader = load("res://shaders/seethrough_bayer.gdshader") as Shader
	_prop_seethrough_cache.clear()
	if _seethrough_shader != null:
		var cmat := ShaderMaterial.new()
		cmat.shader = _seethrough_shader
		cmat.set_shader_parameter(&"albedo_color", Color(0.15, 0.16, 0.17, 1.0))
		cmat.set_shader_parameter(&"roughness_val", 0.90)
		cmat.set_shader_parameter(&"metallic_val", 0.12)
		cmat.set_shader_parameter(&"fade_range", 30.0)
		cmat.set_shader_parameter(&"fade_radius", 5.2)
		cmat.set_shader_parameter(&"close_radius", 7.0)
		cmat.set_shader_parameter(&"max_fade", 0.85)
		_mat_cable = cmat
	else:
		var cmat_fb := StandardMaterial3D.new()
		cmat_fb.albedo_color = Color(0.15, 0.16, 0.17)
		cmat_fb.roughness = 0.90
		cmat_fb.metallic = 0.12
		_mat_cable = cmat_fb
	_register_material_keys()


func _register_material_keys() -> void:
	_mat_by_key = {
		"concrete": _mat_concrete,
		"dark_concrete": _mat_dark_concrete,
		"light_concrete": _mat_light_concrete,
		"wallrun": _mat_wallrun,
		"bounce": _mat_bounce,
		"slide_hazard": _mat_slide_hazard,
		"checkpoint": _mat_checkpoint,
		"finish": _mat_finish,
		"megastructure": _mat_megastructure,
		"facade": _mat_facade,
		"roof_asphalt": _mat_roof_asphalt,
		"rust_steel": _mat_rust_steel,
		"blue_plaster": _mat_blue_plaster,
		"brick_facade": _mat_brick_facade,
		"green_steel": _mat_green_steel,
		"damaged_concrete": _mat_damaged_concrete,
		"moss_brick": _mat_moss_brick,
		"park_paving": _mat_park_paving,
		"damaged_plaster": _mat_damaged_plaster,
		"rust_corrugated": _mat_rust_corrugated,
		"blue_metal": _mat_blue_metal,
		"metal_cladding": _mat_metal_cladding,
		"broken_brick": _mat_broken_brick,
		"concrete_debris": _mat_concrete_debris,
		"cracked_concrete": _mat_cracked_concrete,
		"cracked_wall": _mat_cracked_wall,
		"cracked_plaster": _mat_cracked_plaster,
		"moss_bed": _mat_moss_bed,
	}
	for k in _mat_by_key.keys():
		var mat := _mat_by_key[k] as Material
		if mat != null:
			mat.set_meta(&"brutal_mat_key", String(k))


func _make_mat(
	base_col: Color,
	grid_col: Color,
	major_col: Color,
	accent_col: Color,
	mode: int,
	rough: float,
	metal: float,
	emiss_boost: float,
	save_path: String = "",
	tex_id: String = "",
	tex_sc: float = 0.16,
	tex_str: float = 0.0,
	norm_str: float = 0.85
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GRID_SHADER
	m.set_shader_parameter(&"base_color", base_col)
	m.set_shader_parameter(&"grid_color", grid_col)
	m.set_shader_parameter(&"major_grid_color", major_col)
	m.set_shader_parameter(&"accent_color", accent_col)
	m.set_shader_parameter(&"surface_mode", mode)
	m.set_shader_parameter(&"roughness_base", rough)
	m.set_shader_parameter(&"metallic_base", metal)
	m.set_shader_parameter(&"emission_boost", emiss_boost)
	m.set_shader_parameter(&"tex_scale", tex_sc)
	m.set_shader_parameter(&"normal_strength", norm_str)
	if not tex_id.is_empty() and tex_str > 0.01:
		var base_p := "res://assets/textures/megastructure/" + tex_id
		var t_diff := ResourceLoader.load(base_p + "_diff.jpg") as Texture2D if ResourceLoader.exists(base_p + "_diff.jpg") else null
		var t_nor := ResourceLoader.load(base_p + "_nor.jpg") as Texture2D if ResourceLoader.exists(base_p + "_nor.jpg") else null
		var t_rough := ResourceLoader.load(base_p + "_rough.jpg") as Texture2D if ResourceLoader.exists(base_p + "_rough.jpg") else null
		if t_diff != null:
			m.set_shader_parameter(&"tex_albedo", t_diff)
			if t_nor != null:
				m.set_shader_parameter(&"tex_normal", t_nor)
			if t_rough != null:
				m.set_shader_parameter(&"tex_roughness", t_rough)
			m.set_shader_parameter(&"tex_strength", tex_str)
	if not save_path.is_empty():
		ResourceSaver.save(m, save_path)
		var loaded := ResourceLoader.load(save_path, "", ResourceLoader.CACHE_MODE_REPLACE) as ShaderMaterial
		if loaded != null:
			return loaded
	return m


func _build_sandbox_proving_grounds() -> void:
	_add_box(Vector3(0.0, -1.5, -44.0), Vector3(148.0, 3.0, 128.0), _mat_concrete)

	_add_box(Vector3(0.0, 5.0, 21.0), Vector3(148.0, 10.0, 2.5), _mat_dark_concrete)
	_add_box(Vector3(-73.0, 4.0, -44.0), Vector3(2.5, 8.0, 128.0), _mat_dark_concrete)
	_add_box(Vector3(73.0, 4.0, -44.0), Vector3(2.5, 8.0, 128.0), _mat_dark_concrete)

	_add_sign(
		Vector3(0.0, 6.2, -5.0),
		"THE PROVING GROUNDS",
		0.0, 30
	)

	_add_sign(
		Vector3(0.0, 3.8, -0.5),
		"DUAL-USE PERK / GUN GALLERY (ALL 9)\n[LMB] Fire Gun ([Q] Throw Empty)  |  [SHIFT] Use Perk Anytime  |  [E/Wheel] Switch",
		0.0, 21
	)
	_add_perk_pickup(Vector3(-9.0, 0.0, -1.5), 0, 4.0)
	_add_perk_pickup(Vector3(-3.0, 0.0, -1.5), 1, 4.0)
	_add_perk_pickup(Vector3(3.0, 0.0, -1.5), 2, 4.0)
	_add_perk_pickup(Vector3(9.0, 0.0, -1.5), 3, 4.0)
	_add_perk_pickup(Vector3(-12.0, 0.0, 3.2), 4, 4.0)
	_add_perk_pickup(Vector3(-6.0, 0.0, 3.2), 5, 4.0)
	_add_perk_pickup(Vector3(0.0, 0.0, 3.2), 6, 4.0)
	_add_perk_pickup(Vector3(6.0, 0.0, 3.2), 7, 4.0)
	_add_perk_pickup(Vector3(12.0, 0.0, 3.2), 8, 4.0)
	_add_perk_pickup(Vector3(4.2, 0.0, -34.0), 3, 4.0)
	_add_perk_pickup(Vector3(35.0, 0.0, -30.0), 1, 4.0)
	_add_perk_pickup(Vector3(50.0, 0.0, -48.0), 0, 4.0)
	_add_perk_pickup(Vector3(-38.0, 0.0, -18.0), 2, 4.0)
	_add_perk_pickup(Vector3(13.0, 0.0, -14.0), 4, 4.0)
	_add_sign(Vector3(13.0, 5.2, -12.0), "SMASH LANE\n[SHIFT] WRECKING BALL, THEN RUN THROUGH THE CRACKED WALLS", 0.0, 20)
	for wall_z in [-32.0, -50.0, -68.0]:
		var smash_wall := BreakableWall.new()
		smash_wall.wall_size = Vector3(8.0, 7.0, 1.2)
		smash_wall.rebuild_after_sec = 5.0
		smash_wall.position = Vector3(13.0, 3.5, wall_z)
		add_child(smash_wall)

	_add_box(Vector3(0.0, 0.03, -48.0), Vector3(12.0, 0.06, 98.0), _mat_light_concrete)
	_add_sign(
		Vector3(0.0, 3.6, -12.0),
		"LANE 1: HEAVY -> FLOW RUNWAY\nFeel heavy initial accel (0-9 m/s) turn into silk Flow -> Overdrive\nChain [SPACE] bounces to preserve & build speed!",
		0.0, 24
	)
	for i in range(6):
		var z_rib := -18.0 - float(i) * 14.0
		_add_box(Vector3(-7.0, 4.2, z_rib), Vector3(1.2, 8.4, 1.2), _mat_dark_concrete)
		_add_box(Vector3(7.0, 4.2, z_rib), Vector3(1.2, 8.4, 1.2), _mat_dark_concrete)
		_add_box(Vector3(0.0, 8.2, z_rib), Vector3(15.2, 1.0, 1.2), _mat_dark_concrete)
		_add_sign(Vector3(0.0, 7.1, z_rib + 0.7), "%d M" % ((i + 1) * 15), 0.0, 28)

	_add_sign(
		Vector3(24.0, 4.2, -6.0),
		"LANE 2: SLIDE GATES & SLOPE CHUTE\nPress [CTRL / C / SHIFT] to Power-Slide under low beams\nTake the Bounce Pad up to the 24Â° Chute for 30+ m/s Slope Boost!",
		0.0, 22
	)
	for gz in [-18.0, -34.0, -50.0]:
		_add_slide_gate(Vector3(24.0, 0.0, gz), 9.0, 1.32)

	_add_box(Vector3(35.0, 5.0, -76.0), Vector3(10.0, 10.0, 14.0), _mat_dark_concrete)
	_add_bounce_pad(Vector3(35.0, 0.0, -88.0), Vector3(4.5, 0.45, 4.5), Vector3(0.0, 0.88, 0.46), 25.0, 0.35)
	_add_sign(Vector3(35.0, 2.8, -86.0), "LIFT TO\nSLOPE CHUTE", 180.0, 22)
	_add_ramp_flush(Vector3(35.0, 10.0, -69.0), Vector3(35.0, 0.0, -44.0), 9.0, 1.4, _mat_light_concrete)
	_add_box(Vector3(30.12, 5.8, -56.5), Vector3(0.6, 11.6, 26.0), _mat_dark_concrete)
	_add_box(Vector3(39.88, 5.8, -56.5), Vector3(0.6, 11.6, 26.0), _mat_dark_concrete)
	_add_slide_gate(Vector3(35.0, 0.0, -36.0), 9.5, 1.32)
	_add_sign(Vector3(35.0, 12.6, -70.0), "HOLD SLIDE DOWN RAMP!\nConverts gravity -> Overdrive!", 180.0, 22)

	_add_sign(
		Vector3(54.0, 4.4, -6.0),
		"LANE 3: GRIND RAILS, TETHER GRAPPLE & VAULT\nJump onto Cyan Rails to keep full speed around sharp turns & downward drops!\nHold [RMB] to Tether-Swing & Bounce off walls while grappling!",
		0.0, 22
	)
	_add_box(Vector3(54.0, 0.375, -16.0), Vector3(8.0, 0.75, 2.2), _mat_light_concrete)
	_add_box(Vector3(54.0, 0.55, -24.0), Vector3(8.0, 1.10, 2.2), _mat_light_concrete)
	_add_box(Vector3(54.0, 0.725, -32.0), Vector3(8.0, 1.45, 2.2), _mat_light_concrete)
	_add_sign(Vector3(54.0, 2.8, -16.0), "FLOW VAULT STEPS (Jump into lip)", 0.0, 20)

	_add_bounce_pad(Vector3(54.0, 0.0, -43.0), Vector3(5.5, 0.06, 5.0), Vector3(0.0, 0.45, -0.89), 23.0, 0.85)
	_add_sign(Vector3(54.0, 2.8, -42.0), "BOOST PAD -> HIGH-SPEED TURN RAIL", 0.0, 20)

	_add_grind_rail([
		Vector3(54.0, 1.6, -54.0),
		Vector3(55.0, 2.4, -68.0),
		Vector3(64.0, 2.8, -76.0),
		Vector3(69.0, 2.4, -66.0),
		Vector3(66.0, 1.6, -50.0),
	], Color(0.18, 0.94, 1.0))
	_add_sign(Vector3(62.0, 5.6, -77.0), "QUICK-TURN RAIL\nKeeps full speed through 180Â° turns!", 0.0, 22)

	_add_box(Vector3(52.0, 6.5, -94.0), Vector3(9.0, 13.0, 9.0), _mat_dark_concrete)
	_add_bounce_pad(Vector3(44.5, 0.0, -94.0), Vector3(4.5, 0.06, 4.5), Vector3(0.32, 0.95, 0.0), 27.5, 0.35)
	_add_sign(Vector3(44.5, 2.8, -94.0), "LIFT TO\nPLUNGE RAIL", 90.0, 20)
	_add_sign(Vector3(52.0, 15.0, -90.0), "DOWNWARD PLUNGE RAIL\nLoses forward momentum, keeps pure speed!", 180.0, 22)
	_add_grind_rail([
		Vector3(52.0, 13.4, -89.0),
		Vector3(52.0, 12.2, -83.0),
		Vector3(51.0, 7.5, -77.5),
		Vector3(50.0, 2.2, -74.0),
	], Color(1.0, 0.64, 0.16))

	_add_grapple_anchor(Vector3(59.0, 16.5, -58.0), 1.15)
	_add_grapple_anchor(Vector3(46.0, 15.5, -72.0), 1.15)
	_add_grapple_anchor(Vector3(64.0, 17.5, -86.0), 1.15)
	_add_grapple_anchor(Vector3(52.0, 16.5, -94.0), 1.05)
	_add_box(Vector3(44.5, 6.5, -58.0), Vector3(1.6, 13.0, 14.0), _mat_wallrun)
	_add_sign(Vector3(59.0, 19.6, -58.0), "AIM-ASSIST GRAPPLE ANCHORS\nLook near an anchor to auto-lock -> Hold [RMB] to Tether Swing & Wall Ricochet!", 0.0, 22)

	_add_sign(
		Vector3(-24.0, 4.4, -6.0),
		"LANE 4: WALL-RUN SPEED CAP TEST\nJump onto the long amber monolith at high speed:\n0.85s Sweet Spot -> Then WALL CAP drags speed to 11.8 m/s!",
		0.0, 22
	)
	_add_ramp_flush(Vector3(-23.0, 0.0, -14.0), Vector3(-23.0, 1.4, -20.0), 5.0, 1.4, _mat_light_concrete)
	_add_box(Vector3(-28.0, 3.6, -50.0), Vector3(1.4, 6.4, 58.0), _mat_wallrun)
	_add_sign(Vector3(-26.8, 7.6, -30.0), "SWEET SPOT (0 - 0.85s): FULL SPEED", 90.0, 24)
	_add_sign(Vector3(-26.8, 7.6, -54.0), "PAST 0.85s: SPEED CAP DRAGS YOU DOWN!", 90.0, 24)

	_add_sign(
		Vector3(-50.0, 4.4, -6.0),
		"LANE 5: WALL-KICK CHAIN CORRIDOR\nKick off each wall BEFORE the speed cap hits!\nAlternating Left <-> Right builds massive Overdrive speed!",
		0.0, 22
	)
	var wall_configs := [
		Vector3(-54.5, 3.6, -24.0),
		Vector3(-45.5, 4.0, -39.0),
		Vector3(-54.5, 4.4, -54.0),
		Vector3(-45.5, 4.8, -69.0),
		Vector3(-54.5, 5.2, -84.0),
	]
	for wc in wall_configs:
		_add_box(wc, Vector3(1.2, 6.8, 15.0), _mat_wallrun)


func _build_ambient_brutalist_skyline() -> void:
	var monoliths := [
		[Vector3(-124.0, 75.0, -80.0), Vector3(38.0, 560.0, 42.0)],
		[Vector3(128.0, 85.0, -95.0), Vector3(44.0, 620.0, 38.0)],
	]
	for idx in range(monoliths.size()):
		var m: Array = monoliths[idx]
		var pos: Vector3 = m[0]
		var sz: Vector3 = m[1]
		var use_mat: Material = _mat_megastructure if (idx % 2 == 0) else _mat_dark_concrete
		_add_visual_box(pos, sz, use_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_visual_box(pos + Vector3(0.0, 45.0, 0.0), Vector3(sz.x * 1.18, 16.0, sz.z * 1.18), _mat_dark_concrete).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_visual_box(pos + Vector3(0.0, -55.0, 0.0), Vector3(sz.x * 1.16, 14.0, sz.z * 1.16), _mat_dark_concrete).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if idx % 3 == 0:
			_add_visual_box(pos + Vector3(0.0, 120.0, sz.z * 0.5 + 0.6), Vector3(sz.x * 0.42, 3.2, 1.2), _mat_distant_slit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add_visual_box(pos + Vector3(0.0, 28.0, sz.z * 0.5 + 0.6), Vector3(2.4, 38.0, 1.2), _mat_distant_slit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sky_beam_zs: Array[float] = [80.0, -220.0, -560.0, -940.0, -1340.0, -1740.0, -2140.0, -2540.0]
	for bz: float in sky_beam_zs:
		_add_visual_box(Vector3(160.0, 215.0, bz), Vector3(2200.0, 26.0, 28.0), _mat_megastructure).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_visual_box(Vector3(160.0, 198.0, bz), Vector3(2200.0, 8.0, 44.0), _mat_dark_concrete).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_visual_box(Vector3(160.0, 193.0, bz), Vector3(1800.0, 1.6, 3.2), _mat_distant_slit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sky_spine_xs: Array[float] = [-620.0, -458.0, -260.0, -140.0, 260.0, 446.0, 780.0, 880.0]
	for sx: float in sky_spine_xs:
		_add_visual_box(Vector3(sx, 224.0, -1240.0), Vector3(22.0, 28.0, 3100.0), _mat_dark_concrete).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_visual_box(Vector3(sx, 208.0, -1240.0), Vector3(12.0, 10.0, 3100.0), _mat_megastructure).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var horizon_walls: Array = [
		[Vector3(150.0, 60.0, 380.0), Vector3(2400.0, 1100.0, 90.0)],
	]
	for hw in horizon_walls:
		_add_visual_box(hw[0], hw[1], _mat_megastructure).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var cathedral_slits_z: Array[float] = [-180.0, -680.0, -1180.0, -1680.0, -2180.0]
	for cz: float in cathedral_slits_z:
		_add_visual_box(Vector3(-875.0, 85.0, cz), Vector3(4.0, 260.0, 12.0), _mat_distant_slit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_visual_box(Vector3(1175.0, 85.0, cz), Vector3(4.0, 260.0, 12.0), _mat_distant_slit).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _load_foliage_scene(path: String) -> PackedScene:
	if _foliage_cache.has(path):
		return _foliage_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var sc := ResourceLoader.load(path) as PackedScene
	if sc != null:
		_foliage_cache[path] = sc
	return sc


func _apply_moody_foliage_grade(node: Node, tint_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 245.0
		mi.visibility_range_end_margin = 20.0
		var mesh := mi.mesh
		if mesh != null:
			for s_idx in range(mesh.get_surface_count()):
				var src_mat := mi.get_active_material(s_idx)
				if src_mat is StandardMaterial3D:
					var dup := (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color * tint_col
					dup.roughness = maxf(dup.roughness, 0.84)
					dup.metallic = 0.0
					mi.set_surface_override_material(s_idx, dup)
				else:
					var m := StandardMaterial3D.new()
					m.albedo_color = tint_col
					m.roughness = 0.88
					mi.set_surface_override_material(s_idx, m)
	for child in node.get_children():
		_apply_moody_foliage_grade(child, tint_col)


func _spawn_foliage_prop(path: String, pos: Vector3, rot_y_deg: float, sc: float, tint_col: Color) -> void:
	var packed := _load_foliage_scene(path)
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	inst.scale = Vector3.ONE * sc
	_apply_moody_foliage_grade(inst, tint_col)
	_current_parent.add_child(inst)


func _add_brutalist_bio_planter(floor_center: Vector3, basin_size: Vector3, has_tree: bool, bush_count: int, add_grow_light: bool = true) -> void:
	var w := basin_size.x
	var h := basin_size.y
	var d := basin_size.z
	var rim := 0.65

	_add_solid_prop_box(floor_center + Vector3(0.0, h * 0.42, 0.0), Vector3(w - rim * 1.4, h * 0.78, d - rim * 1.4), _mat_moss_bed)
	_add_solid_prop_box(floor_center + Vector3(0.0, h * 0.5, -d * 0.5 + rim * 0.5), Vector3(w, h, rim), _mat_dark_concrete)
	_add_solid_prop_box(floor_center + Vector3(0.0, h * 0.5, d * 0.5 - rim * 0.5), Vector3(w, h, rim), _mat_dark_concrete)
	_add_solid_prop_box(floor_center + Vector3(-w * 0.5 + rim * 0.5, h * 0.5, 0.0), Vector3(rim, h, d - rim * 2.0), _mat_dark_concrete)
	_add_solid_prop_box(floor_center + Vector3(w * 0.5 - rim * 0.5, h * 0.5, 0.0), Vector3(rim, h, d - rim * 2.0), _mat_dark_concrete)

	var soil_y := floor_center.y + h * 0.78
	var seed_v: int = int(abs(round(floor_center.x * 13.0 + floor_center.z * 7.0)))
	_scatter_grass_on_rect(Vector3(floor_center.x, soil_y, floor_center.z), maxf(w - rim * 2.2, 1.5), maxf(d - rim * 2.2, 1.5), 1.65, false, seed_v)
	var dark_olive := Color(0.20, 0.25, 0.19)

	if has_tree:
		var tree_h := 5.6 + float(seed_v % 4) * 0.55
		var tree_pick := seed_v % 3
		if tree_pick == 0:
			_spawn_prop_25d(Vector3(floor_center.x, soil_y, floor_center.z), ["res://assets/sprites/props/tre2/tre2a0.png"], tree_h, 0.0)
		elif tree_pick == 1:
			_spawn_prop_25d(Vector3(floor_center.x, soil_y, floor_center.z), ["res://assets/sprites/props/smit/smita0.png"], tree_h * 0.88, 0.0)
		else:
			_spawn_prop_25d(Vector3(floor_center.x, soil_y, floor_center.z), ["res://assets/sprites/props/tre1/tre1a0.png"], tree_h * 0.72, 0.0)

	var usable_x := maxf(w * 0.5 - 1.5, 0.8)
	var usable_z := maxf(d * 0.5 - 1.5, 0.8)
	for i in range(bush_count):
		var ang := (float(i) / float(maxi(bush_count, 1))) * TAU + float(seed_v % 7) * 0.45
		var rad_f := 0.55 + float((i + seed_v) % 3) * 0.16
		var bx := floor_center.x + cos(ang) * usable_x * rad_f
		var bz := floor_center.z + sin(ang) * usable_z * rad_f
		_add_bush((i + seed_v) % 4, Vector3(bx, soil_y, bz), float((i * 73 + seed_v * 19) % 360), 0.90 + float((i * 3 + seed_v) % 4) * 0.16)

	if add_grow_light:
		var rig_h := 8.8 if has_tree else 5.4
		var ly := floor_center.y + rig_h
		_add_visual_box(Vector3(floor_center.x, ly + 0.35, floor_center.z), Vector3(w * 0.72, 0.35, d * 0.72), _mat_dark_concrete)
		_add_visual_box(Vector3(floor_center.x, ly + 0.10, floor_center.z), Vector3(w * 0.62, 0.14, d * 0.62), _mat_fluor_light)
		for sx: float in [-1.0, 1.0]:
			for sz_s: float in [-1.0, 1.0]:
				var rx := floor_center.x + sx * (w * 0.32)
				var rz := floor_center.z + sz_s * (d * 0.32)
				_add_visual_box(Vector3(rx, ly + 12.0, rz), Vector3(0.14, 24.0, 0.14), _mat_dark_concrete)


func _build_artificial_green_zones() -> void:
	if _wants_map("sandbox"):
		_add_brutalist_bio_planter(Vector3(-54.0, 0.0, -14.0), Vector3(14.0, 1.1, 18.0), true, 6, true)
		_add_brutalist_bio_planter(Vector3(54.0, 0.0, -14.0), Vector3(14.0, 1.1, 18.0), true, 6, true)
		_add_brutalist_bio_planter(Vector3(-54.0, 0.0, -78.0), Vector3(14.0, 1.1, 18.0), true, 6, true)
		_add_brutalist_bio_planter(Vector3(54.0, 0.0, -78.0), Vector3(14.0, 1.1, 18.0), true, 6, true)
		_add_brutalist_bio_planter(Vector3(-24.0, 0.0, 14.0), Vector3(10.0, 0.9, 8.0), false, 5, true)
		_add_brutalist_bio_planter(Vector3(24.0, 0.0, 14.0), Vector3(10.0, 0.9, 8.0), false, 5, true)


func _add_visual_box_rot(center: Vector3, size: Vector3, mat: Material, rot_deg: Vector3, parent_override: Node3D = null) -> MeshInstance3D:
	var mi := _add_visual_box(center, size, mat, parent_override)
	mi.rotation_degrees = rot_deg
	return mi


func _add_cable_segment(p0: Vector3, p1: Vector3, thickness: float = 0.10) -> void:
	var diff := p1 - p0
	var dist := diff.length()
	if dist < 0.2:
		return
	var eff_thick := maxf(thickness * 2.2, 0.24)
	var dir := diff / dist
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := up_ref.cross(dir).normalized()
	var fwd := dir.cross(right).normalized()
	var basis := Basis(right * eff_thick, dir * dist, fwd * eff_thick)
	_cable_transforms.append(Transform3D(basis, (p0 + p1) * 0.5))


func _add_hanging_sky_beam(center: Vector3, beam_size: Vector3, tilt_deg: Vector3, cable_top_y: float = CABLE_TOP_Y) -> void:
	_add_visual_box_rot(center, beam_size, _mat_light_concrete, tilt_deg).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_visual_box_rot(center + Vector3(0.0, beam_size.y * 0.45, 0.0), Vector3(beam_size.x * 1.04, 0.45, beam_size.z * 1.18), _mat_dark_concrete, tilt_deg).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_visual_box_rot(center - Vector3(0.0, beam_size.y * 0.45, 0.0), Vector3(beam_size.x * 1.04, 0.45, beam_size.z * 1.18), _mat_dark_concrete, tilt_deg).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rot_basis := Basis.from_euler(Vector3(deg_to_rad(tilt_deg.x), deg_to_rad(tilt_deg.y), deg_to_rad(tilt_deg.z)))
	var span_axis := Vector3(beam_size.x * 0.36, 0.0, 0.0) if beam_size.x >= beam_size.z else Vector3(0.0, 0.0, beam_size.z * 0.36)
	for s_dir: float in [-1.0, 1.0]:
		var local_anchor := span_axis * s_dir + Vector3(0.0, beam_size.y * 0.5, 0.0)
		var world_anchor := center + rot_basis * local_anchor
		_add_visual_box(world_anchor, Vector3(0.75, 0.55, 0.75), _mat_dark_concrete)
		var top_pt := Vector3(world_anchor.x, cable_top_y, world_anchor.z)
		_add_cable_segment(world_anchor, top_pt, 0.11)


func _add_brutalist_apartment_block(center: Vector3, size: Vector3, balcony_side_x: float) -> void:
	var seed_b: int = int(abs(round(center.x * 3.0 + center.z * 5.0)))
	var block_mats: Array[Material] = [_mat_facade, _mat_blue_plaster, _mat_brick_facade, _mat_cracked_wall, _mat_broken_brick, _mat_cracked_plaster]
	var main_mat: Material = block_mats[seed_b % block_mats.size()]
	var top_y := center.y + size.y * 0.5
	var full_h := maxf(top_y - ABYSS_Y, size.y)
	var full_center := Vector3(center.x, top_y - full_h * 0.5, center.z)
	_add_solid_prop_box(full_center, Vector3(size.x, full_h, size.z), main_mat)
	_add_solid_prop_box(Vector3(center.x, top_y + 0.6, center.z), Vector3(size.x + 1.2, 1.2, size.z + 1.2), _mat_dark_concrete)
	_add_visual_box(Vector3(center.x, top_y + 1.22, center.z), Vector3(size.x - 1.2, 0.14, size.z - 1.2), _mat_roof_asphalt)

	_add_visual_box(Vector3(center.x - size.x * 0.18, top_y + 3.2, center.z - size.z * 0.20), Vector3(size.x * 0.36, 5.2, size.z * 0.28), _mat_concrete)
	_add_visual_box(Vector3(center.x + size.x * 0.22, top_y + 1.6, center.z + size.z * 0.22), Vector3(4.2, 2.4, 5.4), _mat_rust_steel)
	_add_cable_segment(Vector3(center.x - size.x * 0.18, top_y + 5.8, center.z - size.z * 0.20), Vector3(center.x - size.x * 0.18, top_y + 19.0, center.z - size.z * 0.20), 0.14)

	var face_x := center.x + balcony_side_x * (size.x * 0.5)
	var floors := mini(14, maxi(4, int(size.y / 8.5)))
	var cols := mini(5, maxi(2, int(size.z / 10.5)))
	var z_span := size.z * 0.78
	var y_top_win := top_y - 6.5

	for f_idx in range(floors):
		var wy := y_top_win - float(f_idx) * 8.4
		_add_visual_box(Vector3(face_x + balcony_side_x * 1.1, wy - 2.2, center.z), Vector3(2.2, 0.55, size.z * 0.88), _mat_light_concrete)
		_add_visual_box(Vector3(face_x + balcony_side_x * 2.0, wy - 1.35, center.z), Vector3(0.32, 1.25, size.z * 0.88), _mat_rust_steel if (seed_b % 3 == 0) else _mat_green_steel)
		for c_idx in range(cols):
			var frac := (float(c_idx) + 0.5) / float(cols) - 0.5
			var wz := center.z + frac * z_span
			var is_lit := ((seed_b + f_idx * 7 + c_idx * 13) % 9 == 0)
			var wmat: Material = _mat_window_warm if is_lit else _mat_window_dark
			_add_visual_box(Vector3(face_x + balcony_side_x * 0.18, wy, wz), Vector3(0.38, 3.6, 4.6), wmat)


func _add_rooftop_utility_cluster(pos: Vector3, yaw_deg: float = 0.0) -> void:
	var rb := Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0))
	_add_solid_prop_box(pos + rb * Vector3(0.0, 1.8, 0.0), Vector3(4.8, 3.6, 6.2), _mat_dark_concrete, Vector3(0.0, yaw_deg, 0.0))
	_add_solid_prop_box(pos + rb * Vector3(3.4, 0.9, -1.2), Vector3(2.2, 1.8, 2.2), _mat_concrete, Vector3(0.0, yaw_deg, 0.0))
	_add_solid_prop_box(pos + rb * Vector3(3.4, 0.9, 1.6), Vector3(2.2, 1.8, 2.2), _mat_concrete, Vector3(0.0, yaw_deg, 0.0))
	_add_solid_prop_box(pos + rb * Vector3(0.0, 3.85, 0.0), Vector3(5.2, 0.45, 6.6), _mat_light_concrete, Vector3(0.0, yaw_deg, 0.0))
	_add_cable_segment(pos + rb * Vector3(-1.8, 3.6, -2.2), pos + rb * Vector3(-1.8, 15.0, -2.2), 0.12)


func _build_megastructure_details() -> void:
	if _wants_map("sandbox"):
		_add_brutalist_apartment_block(Vector3(-102.0, 32.0, -36.0), Vector3(34.0, 128.0, 72.0), 1.0)
		_add_brutalist_apartment_block(Vector3(102.0, 38.0, -48.0), Vector3(34.0, 140.0, 72.0), -1.0)
		_add_brutalist_apartment_block(Vector3(0.0, 44.0, -142.0), Vector3(88.0, 146.0, 34.0), 1.0)
		_add_hanging_sky_beam(Vector3(-34.0, 36.0, -56.0), Vector3(26.0, 3.6, 4.2), Vector3(0.0, 14.0, 6.0), CABLE_TOP_Y)
		_add_hanging_sky_beam(Vector3(38.0, 48.0, -24.0), Vector3(4.0, 3.4, 28.0), Vector3(-5.0, -18.0, 3.0), CABLE_TOP_Y)
		_add_hanging_sky_beam(Vector3(4.0, 64.0, -88.0), Vector3(34.0, 4.2, 4.8), Vector3(2.0, 8.0, -4.0), CABLE_TOP_Y)
		_add_rooftop_utility_cluster(Vector3(-64.0, 0.0, 10.0), 0.0)
		_add_rooftop_utility_cluster(Vector3(64.0, 0.0, 10.0), 180.0)


	_build_industrial_rooftop_props()
	_build_distinct_megastructure_zones()


const SOVIET_PROPS: Dictionary = {
	"wardrobe": ["res://assets/sprites/props/soviet/soviet_wardrobe.png", 2.45],
	"armchair": ["res://assets/sprites/props/soviet/soviet_armchair.png", 1.35],
	"sofa": ["res://assets/sprites/props/soviet/soviet_sofa.png", 1.45],
	"tv": ["res://assets/sprites/props/soviet/soviet_tv.png", 1.25],
	"radiator": ["res://assets/sprites/props/soviet/soviet_radiator.png", 1.05],
	"bed": ["res://assets/sprites/props/soviet/soviet_bed.png", 1.40],
	"fridge": ["res://assets/sprites/props/soviet/soviet_fridge.png", 2.15],
	"desk": ["res://assets/sprites/props/soviet/soviet_desk.png", 1.35],
	"chair": ["res://assets/sprites/props/soviet/soviet_chair.png", 1.18],
	"locker": ["res://assets/sprites/props/soviet/soviet_locker.png", 2.25],
	"radio_table": ["res://assets/sprites/props/soviet/soviet_radio_table.png", 1.35],
	"ficus": ["res://assets/sprites/props/soviet/soviet_ficus.png", 1.65],
	"barrels": ["res://assets/sprites/props/soviet/soviet_barrels.png", 1.24],
	"bathtub": ["res://assets/sprites/props/soviet/soviet_bathtub.png", 1.94],
	"bench": ["res://assets/sprites/props/soviet/soviet_bench.png", 0.86],
	"bicycle": ["res://assets/sprites/props/soviet/soviet_bicycle.png", 1.13],
	"blackboard": ["res://assets/sprites/props/soviet/soviet_blackboard.png", 2.21],
	"bookshelf": ["res://assets/sprites/props/soviet/soviet_bookshelf.png", 2.48],
	"bust": ["res://assets/sprites/props/soviet/soviet_bust.png", 2.00],
	"cabinet": ["res://assets/sprites/props/soviet/soviet_cabinet.png", 1.84],
	"coat_rack": ["res://assets/sprites/props/soviet/soviet_coat_rack.png", 2.21],
	"console": ["res://assets/sprites/props/soviet/soviet_console.png", 1.84],
	"crates": ["res://assets/sprites/props/soviet/soviet_crates.png", 1.51],
	"floor_lamp": ["res://assets/sprites/props/soviet/soviet_floor_lamp.png", 1.89],
	"fusebox": ["res://assets/sprites/props/soviet/soviet_fusebox.png", 1.95],
	"globe": ["res://assets/sprites/props/soviet/soviet_globe.png", 1.62],
	"kitchen_table": ["res://assets/sprites/props/soviet/soviet_kitchen_table.png", 1.24],
	"med_cabinet": ["res://assets/sprites/props/soviet/soviet_med_cabinet.png", 2.16],
	"phone_booth": ["res://assets/sprites/props/soviet/soviet_phone_booth.png", 2.65],
	"piano": ["res://assets/sprites/props/soviet/soviet_piano.png", 1.67],
	"school_desk": ["res://assets/sprites/props/soviet/soviet_school_desk.png", 1.03],
	"screen": ["res://assets/sprites/props/soviet/soviet_screen.png", 1.94],
	"sewing": ["res://assets/sprites/props/soviet/soviet_sewing.png", 1.30],
	"stove": ["res://assets/sprites/props/soviet/soviet_stove.png", 1.35],
	"theatre_seats": ["res://assets/sprites/props/soviet/soviet_theatre_seats.png", 1.24],
	"typewriter": ["res://assets/sprites/props/soviet/soviet_typewriter.png", 1.46],
	"vending": ["res://assets/sprites/props/soviet/soviet_vending.png", 2.11],
	"washbasin": ["res://assets/sprites/props/soviet/soviet_washbasin.png", 2.05],
	"water_heater": ["res://assets/sprites/props/soviet/soviet_water_heater.png", 2.48],
	"wheelchair": ["res://assets/sprites/props/soviet/soviet_wheelchair.png", 1.19],
}


func _spawn_soviet_prop(key: String, pos: Vector3, scale_mult: float = 1.0, parent_override: Node3D = null) -> void:
	if not SOVIET_PROPS.has(key):
		return
	var entry: Array = SOVIET_PROPS[key]
	var tex_path: String = String(entry[0])
	var base_h: float = float(entry[1]) * clampf(scale_mult, 0.75, 1.55)
	_spawn_prop_25d(pos, [tex_path], base_h, 0.0, parent_override)


func _spawn_prop_25d(pos: Vector3, frames: Array[String], world_h: float, fps: float = 5.0, parent_override: Node3D = null) -> void:
	var sp := PROP_SPRITE_25D_SCRIPT.new() as PropSprite25D
	sp.name = "Prop25D"
	sp.position = pos
	sp.frame_paths = frames
	sp.world_height = world_h
	sp.anim_fps = fps
	var target_parent := parent_override if parent_override != null else _current_parent
	target_parent.add_child(sp)


func _spawn_prop_model(path: String, pos: Vector3, rot_y_deg: float, sc: float = 1.0, parent_override: Node3D = null) -> void:
	var h_seed: int = int(abs(round(pos.x * 7.0 + pos.y * 3.0 + pos.z * 11.0)))
	if path.contains("street_lamp_01"):
		_spawn_prop_25d(pos, ["res://assets/sprites/props/tlmp/tlmpa0.png", "res://assets/sprites/props/tlmp/tlmpb0.png", "res://assets/sprites/props/tlmp/tlmpc0.png", "res://assets/sprites/props/tlmp/tlmpd0.png"], 3.85 * clampf(sc, 0.85, 1.35), 4.5, parent_override)
		return
	if path.contains("Barrel_01"):
		var picks: Array[String] = ["fridge", "radiator", "locker", "tv"]
		_spawn_soviet_prop(picks[h_seed % picks.size()], pos, 1.0, parent_override)
		return
	if path.contains("barrel_03") or path.contains("metal_trash_can"):
		if h_seed % 4 == 0:
			_spawn_prop_25d(pos, ["res://assets/sprites/props/fcan/fcana0.png", "res://assets/sprites/props/fcan/fcanb0.png", "res://assets/sprites/props/fcan/fcanc0.png"], 1.45, 7.5, parent_override)
		else:
			var picks_b: Array[String] = ["radiator", "chair", "ficus", "tv"]
			_spawn_soviet_prop(picks_b[h_seed % picks_b.size()], pos, 1.0, parent_override)
		return
	if path.contains("old_military_crate"):
		var picks_c: Array[String] = ["wardrobe", "desk", "sofa", "bed"]
		_spawn_soviet_prop(picks_c[h_seed % picks_c.size()], pos, 1.0, parent_override)
		return
	if path.contains("metal_tool_chest"):
		var picks_t: Array[String] = ["tv", "radio_table", "armchair"]
		_spawn_soviet_prop(picks_t[h_seed % picks_t.size()], pos, 1.0, parent_override)
		return
	if path.contains("portable_generator"):
		var picks_g: Array[String] = ["fridge", "locker", "radiator"]
		_spawn_soviet_prop(picks_g[h_seed % picks_g.size()], pos, 1.0, parent_override)
		return
	if path.contains("propane_tank"):
		_spawn_soviet_prop("radiator" if (h_seed % 2 == 0) else "tv", pos, 1.05, parent_override)
		return
	if path.contains("painted_wooden_bench") or path.contains("modular_street_seating"):
		var picks_s: Array[String] = ["sofa", "armchair", "chair", "desk"]
		_spawn_soviet_prop(picks_s[h_seed % picks_s.size()], pos, 1.05, parent_override)
		return
	if path.contains("planter_box_01") or path.contains("planter_box_02"):
		_spawn_soviet_prop("ficus", pos, 1.10, parent_override)
		return
	if path.contains("concrete_road_barrier"):
		var picks_r: Array[String] = ["sofa", "bed", "desk", "radiator", "wardrobe"]
		_spawn_soviet_prop(picks_r[h_seed % picks_r.size()], pos, 1.0, parent_override)
		return

	var packed := _load_foliage_scene(path)
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	inst.scale = Vector3.ONE * sc
	_optimize_prop_node(inst, 245.0)
	var target_parent := parent_override if parent_override != null else _current_parent
	target_parent.add_child(inst)


func _to_seethrough_prop_mat(src_mat: Material) -> Material:
	if _seethrough_shader == null:
		return src_mat
	var key := src_mat.get_instance_id() if src_mat != null else -1
	if _prop_seethrough_cache.has(key):
		return _prop_seethrough_cache[key] as Material
	var smat := ShaderMaterial.new()
	smat.shader = _seethrough_shader
	smat.set_shader_parameter(&"fade_range", 12.5)
	smat.set_shader_parameter(&"fade_radius", 2.4)
	smat.set_shader_parameter(&"max_fade", 0.58)
	if src_mat is StandardMaterial3D:
		var std := src_mat as StandardMaterial3D
		smat.set_shader_parameter(&"albedo_color", std.albedo_color)
		if std.albedo_texture != null:
			smat.set_shader_parameter(&"albedo_tex", std.albedo_texture)
		smat.set_shader_parameter(&"roughness_val", std.roughness)
		smat.set_shader_parameter(&"roughness_channel", int(std.roughness_texture_channel))
		if std.roughness_texture != null:
			smat.set_shader_parameter(&"roughness_tex", std.roughness_texture)
		smat.set_shader_parameter(&"metallic_val", std.metallic)
		smat.set_shader_parameter(&"metallic_channel", int(std.metallic_texture_channel))
		if std.metallic_texture != null:
			smat.set_shader_parameter(&"metallic_tex", std.metallic_texture)
		if std.normal_enabled and std.normal_texture != null:
			smat.set_shader_parameter(&"use_normal_map", 1.0)
			smat.set_shader_parameter(&"normal_tex", std.normal_texture)
			smat.set_shader_parameter(&"normal_strength", std.normal_scale)
	else:
		smat.set_shader_parameter(&"albedo_color", Color(0.55, 0.56, 0.57, 1.0))
		smat.set_shader_parameter(&"roughness_val", 0.88)
	_prop_seethrough_cache[key] = smat
	return smat


func _optimize_prop_node(node: Node, vis_end: float) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = vis_end
		gi.visibility_range_end_margin = 22.0
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var mesh := mi.mesh
			if mesh != null:
				for s_idx in range(mesh.get_surface_count()):
					var orig := mi.get_active_material(s_idx)
					var conv := _to_seethrough_prop_mat(orig)
					if conv != null:
						mi.set_surface_override_material(s_idx, conv)
	for c in node.get_children():
		_optimize_prop_node(c, vis_end)


func _build_industrial_rooftop_props() -> void:
	var barrier_a := "res://assets/models/props/concrete_road_barrier/concrete_road_barrier_1k.gltf"
	var barrier_b := "res://assets/models/props/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
	var barrel_a := "res://assets/models/props/Barrel_01/Barrel_01_1k.gltf"
	var barrel_b := "res://assets/models/props/barrel_03/barrel_03_1k.gltf"
	var lamp := "res://assets/models/props/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"
	var bench := "res://assets/models/props/modular_street_seating/modular_street_seating_1k.gltf"
	var chest := "res://assets/models/props/metal_tool_chest/metal_tool_chest_1k.gltf"

	if _wants_map("sandbox"):
		var sandbox_barriers: Array = [
			[Vector3(-36.0, 0.0, 12.0), 0.0],
			[Vector3(-12.0, 0.0, 16.0), 0.0],
			[Vector3(12.0, 0.0, 16.0), 0.0],
			[Vector3(36.0, 0.0, 12.0), 0.0],
			[Vector3(-68.0, 0.0, -44.0), 90.0],
			[Vector3(68.0, 0.0, -44.0), 90.0],
		]
		for idx in range(sandbox_barriers.size()):
			var sb: Array = sandbox_barriers[idx]
			_spawn_prop_model(barrier_a if (idx % 2 == 0) else barrier_b, sb[0], float(sb[1]), 1.65)

		_spawn_prop_model(barrel_a, Vector3(-42.0, 0.0, 6.0), 22.0, 1.75)
		_spawn_prop_model(barrel_b, Vector3(-40.2, 0.0, 7.5), 110.0, 1.75)
		_spawn_prop_model(chest, Vector3(42.0, 0.0, 6.0), -35.0, 1.95)
		_spawn_prop_model(bench, Vector3(-42.0, 0.0, -14.0), 90.0, 1.65)
		_spawn_prop_model(bench, Vector3(42.0, 0.0, -14.0), -90.0, 1.65)
		_spawn_prop_model(barrel_a, Vector3(41.0, 0.0, -76.0), 45.0, 1.75)
		_spawn_prop_model(barrel_b, Vector3(-41.0, 0.0, -76.0), 140.0, 1.75)


func _add_hanging_park_canopy(center: Vector3, span_x: float, span_z: float, arch_h: float, with_benches: bool = true) -> void:
	var arch_cnt := clampi(int(span_z / 7.5), 2, 5)
	for ai in range(arch_cnt):
		var frac := (float(ai) + 0.5) / float(arch_cnt) - 0.5
		var az := center.z + frac * (span_z * 0.84)
		for sx: float in [-1.0, 1.0]:
			_add_visual_box(Vector3(center.x + sx * span_x * 0.48, center.y + arch_h * 0.5, az), Vector3(0.42, arch_h, 0.42), _mat_rust_steel)
		_add_visual_box(Vector3(center.x, center.y + arch_h, az), Vector3(span_x, 0.42, 0.46), _mat_rust_steel)
		_add_visual_box_rot(Vector3(center.x - span_x * 0.34, center.y + arch_h - 0.9, az), Vector3(span_x * 0.28, 0.30, 0.36), _mat_green_steel, Vector3(0.0, 0.0, 26.0))
		_add_visual_box_rot(Vector3(center.x + span_x * 0.34, center.y + arch_h - 0.9, az), Vector3(span_x * 0.28, 0.30, 0.36), _mat_green_steel, Vector3(0.0, 0.0, -26.0))

	for sx: float in [-1.0, 1.0]:
		_add_visual_box(Vector3(center.x + sx * span_x * 0.48, center.y + arch_h, center.z), Vector3(0.36, 0.36, span_z * 0.90), _mat_green_steel)
		_add_cable_segment(Vector3(center.x + sx * span_x * 0.48, center.y + arch_h, center.z - span_z * 0.40), Vector3(center.x + sx * span_x * 0.48, CABLE_TOP_Y, center.z - span_z * 0.40), 0.10)
		_add_cable_segment(Vector3(center.x + sx * span_x * 0.48, center.y + arch_h, center.z + span_z * 0.40), Vector3(center.x + sx * span_x * 0.48, CABLE_TOP_Y, center.z + span_z * 0.40), 0.10)

	var lamp_p := "res://assets/models/props/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"
	var canopy_lamp_pos := Vector3(center.x, center.y + arch_h - 0.9, center.z)
	_spawn_prop_model(lamp_p, canopy_lamp_pos, 0.0, 1.45)
	_add_cable_segment(canopy_lamp_pos + Vector3(0.0, 0.55, 0.0), Vector3(canopy_lamp_pos.x, CABLE_TOP_Y, canopy_lamp_pos.z), 0.12)

	if with_benches:
		var bench_p := "res://assets/models/props/painted_wooden_bench/painted_wooden_bench_1k.gltf"
		var plan_p := "res://assets/models/props/planter_box_01/planter_box_01_1k.gltf"
		var bin_p := "res://assets/models/props/metal_trash_can/metal_trash_can_1k.gltf"
		var grass_p := "res://assets/models/foliage/grass_medium_02/grass_medium_02_1k.gltf"
		var weed_p := "res://assets/models/foliage/weed_plant_02/weed_plant_02_1k.gltf"
		var lamp_st := "res://assets/models/props/street_lamp_01/street_lamp_01_1k.gltf"
		_spawn_prop_model(bench_p, Vector3(center.x - span_x * 0.38, center.y, center.z), 90.0, 1.15)
		_spawn_prop_model(bench_p, Vector3(center.x + span_x * 0.38, center.y, center.z), -90.0, 1.15)
		_spawn_prop_model(plan_p, Vector3(center.x - span_x * 0.40, center.y, center.z - span_z * 0.32), 0.0, 1.2)
		_spawn_prop_model(plan_p, Vector3(center.x + span_x * 0.40, center.y, center.z + span_z * 0.32), 180.0, 1.2)
		_spawn_prop_model(bin_p, Vector3(center.x + span_x * 0.38, center.y, center.z - span_z * 0.18), 35.0, 1.15)
		_spawn_prop_model(lamp_st, Vector3(center.x - span_x * 0.44, center.y, center.z + span_z * 0.38), 180.0, 1.0)
		var shrub_a := "res://assets/models/foliage/shrub_02/shrub_02_1k.gltf"
		var shrub_b := "res://assets/models/foliage/shrub_03/shrub_03_1k.gltf"
		var shrub_c := "res://assets/models/foliage/shrub_04/shrub_04_1k.gltf"
		_spawn_foliage_prop(grass_p, Vector3(center.x - span_x * 0.42, center.y, center.z + span_z * 0.22), 20.0, 1.75, Color(0.20, 0.24, 0.17))
		_spawn_foliage_prop(weed_p, Vector3(center.x + span_x * 0.42, center.y, center.z - span_z * 0.34), 140.0, 1.55, Color(0.19, 0.23, 0.17))
		_spawn_foliage_prop(shrub_a, Vector3(center.x - span_x * 0.44, center.y, center.z - span_z * 0.14), 55.0, 1.15, Color(0.18, 0.22, 0.16))
		_spawn_foliage_prop(shrub_b, Vector3(center.x + span_x * 0.44, center.y, center.z + span_z * 0.16), 215.0, 1.20, Color(0.17, 0.21, 0.16))
		_spawn_foliage_prop(shrub_c, Vector3(center.x - span_x * 0.36, center.y, center.z + span_z * 0.38), 115.0, 1.05, Color(0.20, 0.23, 0.17))
	_scatter_grass_on_rect(center, span_x * 0.92, span_z * 0.92, 0.85, true, int(abs(round(center.x + center.z))))
	_add_park_leaf_emitter(center + Vector3(0.0, arch_h * 0.65, 0.0), Vector3(span_x * 0.48, arch_h * 0.35, span_z * 0.48))


func _add_rooftop_shack(pos: Vector3, yaw_deg: float) -> void:
	var shack := Node3D.new()
	shack.name = "RooftopUtilityShack"
	shack.position = pos
	shack.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	_current_parent.add_child(shack)
	_add_solid_prop_box(Vector3(0.0, 1.65, 0.0), Vector3(4.6, 3.3, 5.4), _mat_rust_corrugated, Vector3.ZERO, shack)
	_add_solid_prop_box(Vector3(0.0, 3.45, 0.0), Vector3(5.1, 0.28, 5.9), _mat_dark_concrete, Vector3(0.0, 0.0, 5.0), shack)
	_add_solid_prop_box(Vector3(-1.3, 4.4, -1.4), Vector3(0.62, 2.0, 0.62), _mat_rust_steel, Vector3.ZERO, shack)
	var ladder_p := "res://assets/models/props/ladder_sectioned_01/ladder_sectioned_01_1k.gltf"
	var barrel_p := "res://assets/models/props/Barrel_01/Barrel_01_1k.gltf"
	var door_p := "res://assets/models/props/rollershutter_door/rollershutter_door_1k.gltf"
	var gen_p := "res://assets/models/props/portable_generator/portable_generator_1k.gltf"
	_spawn_prop_model(ladder_p, Vector3(2.4, 0.0, 0.0), 90.0, 0.95, shack)
	_spawn_prop_model(barrel_p, Vector3(2.8, 0.0, 2.2), 40.0, 1.05, shack)
	_spawn_prop_model(door_p, Vector3(0.0, 0.0, 2.74), 0.0, 0.92, shack)
	_spawn_prop_model(gen_p, Vector3(-3.2, 0.0, 1.4), 25.0, 1.15, shack)


func _add_rooftop_radio_mast(pos: Vector3, height: float = 28.0) -> void:
	_add_visual_box(pos + Vector3(0.0, 0.9, 0.0), Vector3(2.8, 1.8, 2.8), _mat_damaged_concrete)
	_add_visual_box(pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.45, height, 0.45), _mat_rust_steel)
	_add_visual_box(pos + Vector3(0.0, height * 0.65, 0.0), Vector3(4.8, 0.24, 0.24), _mat_rust_steel)
	_add_visual_box(pos + Vector3(0.0, height * 0.82, 0.0), Vector3(0.24, 0.24, 3.8), _mat_rust_steel)
	_add_visual_box(pos + Vector3(0.0, height + 0.35, 0.0), Vector3(0.55, 0.55, 0.55), _mat_distant_slit)
	for sx: float in [-1.0, 1.0]:
		_add_cable_segment(pos + Vector3(0.0, height * 0.85, 0.0), pos + Vector3(sx * 4.5, 0.2, sx * 4.5), 0.06)


func _build_distinct_megastructure_zones() -> void:
	var cable_p := "res://assets/models/props/modular_electric_cables/modular_electric_cables_1k.gltf"
	var ladder_p := "res://assets/models/props/ladder_sectioned_01/ladder_sectioned_01_1k.gltf"
	var plan2_p := "res://assets/models/props/planter_box_02/planter_box_02_1k.gltf"
	var bin_p := "res://assets/models/props/metal_trash_can/metal_trash_can_1k.gltf"
	var tank_p := "res://assets/models/props/propane_tank/propane_tank_1k.gltf"
	var crate_p := "res://assets/models/props/old_military_crate/old_military_crate_1k.gltf"
	var street_lamp_p := "res://assets/models/props/street_lamp_01/street_lamp_01_1k.gltf"

	if _wants_map("sandbox"):
		_add_hanging_park_canopy(Vector3(-54.0, 0.0, -14.0), 14.0, 18.0, 7.6, false)
		_add_hanging_park_canopy(Vector3(54.0, 0.0, -14.0), 14.0, 18.0, 7.6, false)
		_add_rooftop_shack(Vector3(-60.0, 0.0, -46.0), 90.0)
		_add_rooftop_shack(Vector3(60.0, 0.0, -46.0), -90.0)
		_spawn_prop_model(street_lamp_p, Vector3(-44.0, 0.0, 4.0), 90.0, 1.05)
		_spawn_prop_model(street_lamp_p, Vector3(44.0, 0.0, 4.0), -90.0, 1.05)
		_spawn_prop_model(crate_p, Vector3(-39.0, 0.0, 11.0), 18.0, 1.25)
		_spawn_prop_model(tank_p, Vector3(39.0, 0.0, 11.0), -25.0, 1.20)
		_scatter_grass_on_rect(Vector3(0.0, 0.0, -44.0), 140.0, 120.0, 0.24, true, 101)
		for si in range(6):
			var sx_s := -62.0 if (si < 3) else 62.0
			var sz_s := -2.0 - float(si % 3) * 34.0
			_add_bush(si % 3, Vector3(sx_s, 0.0, sz_s), float(si * 67), 1.05 + float(si % 2) * 0.20)


func _organic_moss_value(wx: float, wz: float) -> float:
	var a := sin(wx * 0.14 + cos(wz * 0.17) * 1.4) * cos(wz * 0.13 - sin(wx * 0.11) * 1.3)
	var b := sin((wx * 0.29 + wz * 0.23) + cos((wx - wz) * 0.19) * 1.2)
	return clampf(0.5 + a * 0.34 + b * 0.20, 0.0, 1.0)


func _scatter_grass_on_rect(top_center: Vector3, sx: float, sz: float, density: float, edge_only: bool, seed_v: int) -> void:
	if sx < 1.5 or sz < 1.5 or density <= 0.01:
		return
	var area := sx * sz
	var count := clampi(int(area * 0.30 * density), 10, 210)
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(seed_v * 1664525 + int(round(top_center.x * 17.0 + top_center.z * 31.0))) + 17
	var half_x := sx * 0.48
	var half_z := sz * 0.48
	for _i in range(count):
		var lx := rng.randf_range(-half_x, half_x)
		var lz := rng.randf_range(-half_z, half_z)
		if edge_only:
			var ex := absf(lx) / maxf(half_x, 0.1)
			var ez := absf(lz) / maxf(half_z, 0.1)
			if maxf(ex, ez) < 0.56:
				if rng.randf() < 0.65:
					if rng.randf() < 0.5:
						lx = (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(half_x * 0.60, half_x * 0.96)
					else:
						lz = (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(half_z * 0.60, half_z * 0.96)
		var wx := top_center.x + lx
		var wz := top_center.z + lz
		var moss_v := _organic_moss_value(wx, wz)
		if not edge_only and density < 0.9 and moss_v < 0.40:
			continue
		if edge_only and moss_v < 0.32 and rng.randf() < 0.48:
			continue
		var cluster_n := 3 + (1 if moss_v > 0.50 else 0) + (2 if (density >= 0.85 and moss_v > 0.60) else 0)
		for ci in range(cluster_n):
			var c_ang := rng.randf_range(0.0, TAU)
			var c_rad := 0.0 if ci == 0 else rng.randf_range(0.14, 0.82)
			var clx := clampf(lx + cos(c_ang) * c_rad, -half_x, half_x)
			var clz := clampf(lz + sin(c_ang) * c_rad, -half_z, half_z)
			var yaw := rng.randf_range(0.0, TAU)
			var sc_w := rng.randf_range(0.85, 1.55)
			var sc_h := rng.randf_range(0.68, 1.45) * (0.85 + moss_v * 0.38)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(Vector3(sc_w, sc_h, sc_w))
			_grass_transforms.append(Transform3D(basis, Vector3(top_center.x + clx, top_center.y - 0.03, top_center.z + clz)))
			_grass_customs.append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))


func _create_realistic_grass_card_texture() -> Texture2D:
	if _grass_card_tex != null:
		return _grass_card_tex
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
					var c := Color(shade.r * rib * grain, shade.g * rib * grain, shade.b * rib * grain, 1.0)
					img.set_pixel(px, py, c)

	for sy in range(h - 22, h):
		var root_t := float(sy - (h - 22)) / 22.0
		for sx in range(18, w - 18):
			var cur := img.get_pixel(sx, sy)
			if cur.a < 0.5 and rng.randf() < root_t * 0.55:
				img.set_pixel(sx, sy, Color(0.08, 0.10, 0.07, 1.0))

	img.generate_mipmaps()
	_grass_card_tex = ImageTexture.create_from_image(img)
	return _grass_card_tex


func _create_grass_clump_mesh() -> ArrayMesh:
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
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p2)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p3)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p2)
	return st.commit()


func _flush_wild_grass_multimesh(root: Node3D) -> void:
	if _grass_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _create_grass_clump_mesh()
	mm.instance_count = _grass_transforms.size()
	for i in range(_grass_transforms.size()):
		mm.set_instance_transform(i, _grass_transforms[i])
		mm.set_instance_custom_data(i, _grass_customs[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "OvergrownWildGrass"
	mmi.multimesh = mm
	mmi.extra_cull_margin = 16384.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g_mat := ShaderMaterial.new()
	g_mat.shader = WILD_GRASS_SHADER
	g_mat.set_shader_parameter(&"grass_tex", _create_realistic_grass_card_texture())
	mmi.material_override = g_mat
	root.add_child(mmi)


func _add_bush(kind: int, pos: Vector3, yaw_deg: float, sc: float = 1.0) -> void:
	var paths: Array[String] = [
		"res://assets/models/foliage/shrub_02/shrub_02_1k.gltf",
		"res://assets/models/foliage/shrub_03/shrub_03_1k.gltf",
		"res://assets/models/foliage/shrub_04/shrub_04_1k.gltf",
		"res://assets/models/foliage/fern_02/fern_02_1k.gltf",
	]
	var norm_scales: Array[float] = [1.0, 4.4, 3.8, 2.0]
	var k := posmod(kind, paths.size())
	var path: String = paths[k]
	var final_sc := sc * norm_scales[k]
	if not _bush_batches.has(path):
		_bush_batches[path] = []
	var arr: Array = _bush_batches[path]
	var basis := Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0)).scaled(Vector3.ONE * final_sc)
	arr.append(Transform3D(basis, pos))


func _extract_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			return mi
	for c in node.get_children():
		var found := _extract_first_mesh_instance(c)
		if found != null:
			return found
	return null


func _flush_bush_multimeshes(root: Node3D) -> void:
	var tint_col := Color(0.24, 0.28, 0.21)
	for path_k in _bush_batches.keys():
		var path: String = str(path_k)
		var xforms: Array = _bush_batches[path]
		if xforms.is_empty():
			continue
		var packed := _load_foliage_scene(path)
		if packed == null:
			continue
		var tmp := packed.instantiate() as Node3D
		if tmp == null:
			continue
		var src_mi := _extract_first_mesh_instance(tmp)
		if src_mi == null or src_mi.mesh == null:
			tmp.free()
			continue
		var mesh_dup := src_mi.mesh.duplicate() as Mesh
		for s_idx in range(mesh_dup.get_surface_count()):
			var sm := src_mi.get_active_material(s_idx)
			if sm is StandardMaterial3D:
				var mdup := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
				mdup.albedo_color = mdup.albedo_color * tint_col
				mdup.roughness = maxf(mdup.roughness, 0.88)
				mdup.metallic = 0.0
				mesh_dup.surface_set_material(s_idx, mdup)
		var local_xform := src_mi.transform
		tmp.free()

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_dup
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			var xf: Transform3D = xforms[i]
			mm.set_instance_transform(i, xf * local_xform)

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "InstancedBushes_" + path.get_file().get_basename()
		mmi.multimesh = mm
		mmi.extra_cull_margin = 16384.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)


func _flush_cable_multimesh(root: Node3D) -> void:
	if _cable_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _unit_box_mesh
	mm.instance_count = _cable_transforms.size()
	for i in range(_cable_transforms.size()):
		mm.set_instance_transform(i, _cable_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SuspensionCablesBatch"
	mmi.multimesh = mm
	mmi.extra_cull_margin = 16384.0
	mmi.material_override = _mat_cable
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


func _get_smoke_texture() -> Texture2D:
	if _smoke_tex != null:
		return _smoke_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.18, 1.0, d), 0.0, 1.0)
			a = a * a * 0.85
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_smoke_tex = ImageTexture.create_from_image(img)
	return _smoke_tex


func _add_park_leaf_emitter(pos: Vector3, extents: Vector3) -> void:
	if Engine.is_editor_hint() and not _is_baking:
		return
	var gp := GPUParticles3D.new()
	gp.name = "ParkLeaves"
	gp.position = pos
	gp.amount = 20
	gp.visibility_range_end = 245.0
	gp.visibility_range_end_margin = 20.0
	gp.lifetime = 5.5
	gp.preprocess = 2.5
	gp.visibility_aabb = AABB(-extents - Vector3.ONE * 4.0, extents * 2.0 + Vector3.ONE * 8.0)

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.45, -0.65, -0.30).normalized()
	pm.spread = 38.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0.35, -0.45, -0.20)
	pm.angular_velocity_min = -1.8
	pm.angular_velocity_max = 1.8
	pm.scale_min = 0.10
	pm.scale_max = 0.22
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.36, 0.44, 0.26, 0.0), Color(0.42, 0.46, 0.26, 0.72), Color(0.48, 0.42, 0.25, 0.58), Color(0.38, 0.36, 0.24, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.78, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.35, 0.18)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = mat
	gp.draw_pass_1 = qm
	_current_parent.add_child(gp)


func _is_box_clear_of_course(test_aabb: AABB, ignore_aabb: AABB) -> bool:
	for cb: AABB in _course_bounds:
		if cb.position.distance_squared_to(ignore_aabb.position) < 0.04 and cb.size.distance_squared_to(ignore_aabb.size) < 0.04:
			continue
		if test_aabb.intersects(cb):
			return false
	return true


func _finalize_wallrun_structures() -> void:
	for item in _wallrun_candidates:
		var body := item["body"] as StaticBody3D
		if body == null or not is_instance_valid(body):
			continue
		var mesh_inst := item["mesh"] as MeshInstance3D
		var center: Vector3 = item["center"]
		var size: Vector3 = item["size"]
		var rot_deg: Vector3 = item["rot"]
		var seed_s: int = int(item["seed"])

		var sx := size.x
		var sy := size.y
		var sz := size.z
		var long_z := sz >= sx
		var span := sz if long_z else sx
		var thick := sx if long_z else sz
		var steel_mat: Material = _mat_rust_steel if (seed_s % 2 == 0) else _mat_green_steel
		var self_aabb := AABB(center - size * 0.5, size)

		var chosen_out := 0.0
		var variant := (seed_s / 3) % 3
		var b_depth := 16.0 if variant == 1 else (18.0 if variant == 0 else 20.0)
		if span >= 14.0 and rot_deg.length_squared() < 0.1 and (seed_s % 3 == 0):
			var sum_lat := 0.0
			var cnt_lat := 0
			for cb: AABB in _course_bounds:
				if cb.position.distance_squared_to(self_aabb.position) < 0.04 and cb.size.distance_squared_to(self_aabb.size) < 0.04:
					continue
				var cb_c := cb.position + cb.size * 0.5
				if absf(cb_c.y - center.y) > 42.0:
					continue
				var along_d := absf(cb_c.z - center.z) if long_z else absf(cb_c.x - center.x)
				var lat_d := (cb_c.x - center.x) if long_z else (cb_c.z - center.z)
				if along_d <= span * 0.5 + 58.0 and absf(lat_d) <= 44.0:
					sum_lat += lat_d
					cnt_lat += 1
			var out_dir := 0.0
			if cnt_lat > 0:
				var avg_lat := sum_lat / float(cnt_lat)
				if absf(avg_lat) > 1.2:
					out_dir = -1.0 if avg_lat > 0.0 else 1.0
			if out_dir != 0.0:
				var probe_w := b_depth + 10.0
				var probe_sz := Vector3(probe_w, sy + 44.0, span + 22.0) if long_z else Vector3(span + 22.0, sy + 44.0, probe_w)
				var probe_off := Vector3(out_dir * (thick * 0.5 + probe_w * 0.5), 4.0, 0.0) if long_z else Vector3(0.0, 4.0, out_dir * (thick * 0.5 + probe_w * 0.5))
				var probe_aabb := AABB(center + probe_off - probe_sz * 0.5, probe_sz)
				if _is_box_clear_of_course(probe_aabb, self_aabb):
					chosen_out = out_dir

		if chosen_out != 0.0:
			if mesh_inst != null:
				mesh_inst.visible = false
			var bldg_parent := body.get_parent() as Node3D
			var up_h := 11.5 if variant == 0 else (9.5 if variant == 1 else 14.0)
			var b_top_y := center.y + sy * 0.5 + up_h
			var b_full_h := maxf(b_top_y - ABYSS_Y, 80.0)
			var local_top_y := sy * 0.5 + up_h
			var local_cy := local_top_y - b_full_h * 0.5
			var b_mat: Material = (_mat_facade if (seed_s % 2 == 0) else _mat_blue_plaster) if variant == 0 else ((_mat_broken_brick if (seed_s % 2 == 0) else _mat_moss_brick) if variant == 1 else (_mat_cracked_wall if (seed_s % 2 == 0) else _mat_cracked_plaster))

			var front_plane := -chosen_out * (thick * 0.5)
			var center_out := front_plane + chosen_out * (b_depth * 0.5)
			var b_center := Vector3(center_out, local_cy, 0.0) if long_z else Vector3(0.0, local_cy, center_out)
			var b_size := Vector3(b_depth, b_full_h, span) if long_z else Vector3(span, b_full_h, b_depth)
			_add_solid_prop_box(center + b_center, b_size, b_mat, Vector3.ZERO, bldg_parent)

			var roof_c := Vector3(center_out, local_top_y + 0.45, 0.0) if long_z else Vector3(0.0, local_top_y + 0.45, center_out)
			var roof_sz := Vector3(b_depth + 0.8, 0.9, span + 0.8) if long_z else Vector3(span + 0.8, 0.9, b_depth + 0.8)
			_add_solid_prop_box(center + roof_c, roof_sz, _mat_dark_concrete, Vector3.ZERO, bldg_parent)

			var win_cnt := clampi(int(span / 4.4), 3, 7)
			var win_h := 2.7 if variant != 1 else 3.3
			var win_w := minf((span / float(win_cnt)) * 0.54, 2.5)
			var win_face := front_plane - chosen_out * 0.04
			var shutter_p := "res://assets/models/props/rollershutter_window_01/rollershutter_window_01_1k.gltf" if (variant == 1) else "res://assets/models/props/rollershutter_window_02/rollershutter_window_02_1k.gltf"
			var floor_ys: Array[float] = [sy * 0.5 + 4.8, 0.2, -sy * 0.5 - 5.2, -sy * 0.5 - 13.8]

			for fy_idx in range(floor_ys.size()):
				var fy: float = floor_ys[fy_idx]
				for wi in range(win_cnt):
					var frac := (float(wi) + 0.5) / float(win_cnt) - 0.5
					var off := frac * (span * 0.82)
					var w_mat: Material = _mat_window_warm if ((seed_s + wi * 3 + fy_idx * 5) % 7 == 0) else _mat_window_dark
					var w_pos := Vector3(win_face, fy, off) if long_z else Vector3(off, fy, win_face)
					var w_sz := Vector3(0.08, win_h, win_w) if long_z else Vector3(win_w, win_h, 0.08)
					_add_visual_box(w_pos, w_sz, w_mat, body)
					var sill_off := win_face - chosen_out * 0.05
					var sill_p := Vector3(sill_off, fy - win_h * 0.5 - 0.12, off) if long_z else Vector3(off, fy - win_h * 0.5 - 0.12, sill_off)
					var sill_sz := Vector3(0.18, 0.22, win_w + 0.28) if long_z else Vector3(win_w + 0.28, 0.22, 0.18)
					_add_visual_box(sill_p, sill_sz, _mat_damaged_concrete, body)
					if variant == 1 and fy_idx == 0 and wi % 2 == 0:
						var sh_p := Vector3(win_face - chosen_out * 0.06, fy - 0.3, off) if long_z else Vector3(off, fy - 0.3, win_face - chosen_out * 0.06)
						var sh_rot := (-90.0 if chosen_out > 0.0 else 90.0) if long_z else (0.0 if chosen_out > 0.0 else 180.0)
						_spawn_prop_model(shutter_p, sh_p, sh_rot, 1.1, body)

			var ledge_face := front_plane - chosen_out * 0.36
			for ly: float in [sy * 0.5 + 1.8, -sy * 0.5 - 1.8]:
				var lp := Vector3(ledge_face, ly, 0.0) if long_z else Vector3(0.0, ly, ledge_face)
				var lsz := Vector3(0.75, 0.34, span * 0.94) if long_z else Vector3(span * 0.94, 0.34, 0.75)
				_add_visual_box(lp, lsz, _mat_dark_concrete, body)

			if variant == 0:
				var ph_p := Vector3(center_out, local_top_y + 3.0, -span * 0.16) if long_z else Vector3(-span * 0.16, local_top_y + 3.0, center_out)
				_add_solid_prop_box(center + ph_p, Vector3(5.6, 4.2, 5.2), _mat_concrete, Vector3.ZERO, bldg_parent)
			elif variant == 1:
				var ch_p := Vector3(center_out, local_top_y + 3.4, -span * 0.22) if long_z else Vector3(-span * 0.22, local_top_y + 3.4, center_out)
				_add_solid_prop_box(center + ch_p, Vector3(1.5, 5.4, 1.5), _mat_broken_brick, Vector3.ZERO, bldg_parent)
				var sky_p := Vector3(center_out, local_top_y + 1.3, span * 0.16) if long_z else Vector3(span * 0.16, local_top_y + 1.3, center_out)
				_add_solid_prop_box(center + sky_p, Vector3(4.8, 1.0, 6.2), _mat_window_dark, Vector3.ZERO, bldg_parent)
			else:
				var hv_p := Vector3(center_out, local_top_y + 2.0, 0.0) if long_z else Vector3(0.0, local_top_y + 2.0, center_out)
				_add_solid_prop_box(center + hv_p, Vector3(5.2, 2.2, 6.0), _mat_blue_metal, Vector3.ZERO, bldg_parent)
				_add_rooftop_radio_mast(center + (Vector3(center_out, local_top_y + 0.9, span * 0.26) if long_z else Vector3(span * 0.26, local_top_y + 0.9, center_out)), 20.0)
			continue

		var top_cap := _add_visual_box(Vector3(0.0, sy * 0.5 + 0.16, 0.0), Vector3(sx + 0.28, 0.34, sz + 0.24), steel_mat, body)
		top_cap.name = "WallBeamTop"
		var bot_cap := _add_visual_box(Vector3(0.0, -sy * 0.5 - 0.16, 0.0), Vector3(sx + 0.28, 0.34, sz + 0.24), steel_mat, body)
		bot_cap.name = "WallBeamBot"
		var rib_cnt := clampi(int(span / 8.0), 2, 5)
		for ri in range(rib_cnt):
			var frac := (float(ri) + 0.5) / float(rib_cnt) - 0.5
			var off := frac * (span * 0.82)
			var r_pos := Vector3(0.0, 0.0, off) if long_z else Vector3(off, 0.0, 0.0)
			var r_sz := Vector3(sx + 0.20, sy + 0.12, 0.28) if long_z else Vector3(0.28, sy + 0.12, sz + 0.20)
			_add_visual_box(r_pos, r_sz, _mat_dark_concrete, body)
		if sy <= 34.0:
			var rot_b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
			var rope_fracs: Array[float] = [-0.38, 0.38]
			if span >= 26.0:
				rope_fracs = [-0.40, 0.0, 0.40]
			for rf: float in rope_fracs:
				var end_off := Vector3(0.0, sy * 0.5 + 0.25, span * rf) if long_z else Vector3(span * rf, sy * 0.5 + 0.25, 0.0)
				_add_visual_box(end_off, Vector3(0.65, 0.55, 0.65), _mat_dark_concrete, body)
				var wp := center + rot_b * end_off
				_add_cable_segment(wp, Vector3(wp.x, CABLE_TOP_Y, wp.z), 0.16)


func _populate_deck_micro_details(
	body: StaticBody3D,
	center: Vector3,
	sx: float,
	sy: float,
	sz: float,
	seed_s: int,
	is_c1: bool,
	is_c2: bool,
	is_a1: bool,
	is_a2: bool,
	is_hanging_park: bool
) -> void:
	var top_y := sy * 0.5
	var top_w := center + Vector3(0.0, top_y, 0.0)
	var edge_x := sx * 0.5 - 1.45
	var edge_z := sz * 0.5 - 1.65
	if edge_x < 2.4 or edge_z < 2.2:
		return

	var lamp_st := "res://assets/models/props/street_lamp_01/street_lamp_01_1k.gltf"

	var side_a := -1.0 if (seed_s % 2 == 0) else 1.0
	var side_b := -side_a

	_add_visual_box(Vector3(side_a * (edge_x - 0.25), top_y + 0.03, 0.0), Vector3(1.1, 0.05, minf(sz * 0.45, 5.5)), _mat_metal_cladding, body)

	var vig := seed_s % 6
	if is_hanging_park or is_a1:
		_spawn_soviet_prop("ficus", top_w + Vector3(side_a * edge_x, 0.0, -edge_z * 0.55), 1.15)
		_spawn_soviet_prop("sofa" if (seed_s % 2 == 0) else "armchair", top_w + Vector3(side_b * edge_x, 0.0, edge_z * 0.42), 1.05)
		if sx >= 11.5:
			_spawn_soviet_prop("radio_table" if (seed_s % 2 == 0) else "tv", top_w + Vector3(side_a * edge_x, 0.0, edge_z * 0.35), 1.05)
		if sx >= 13.0 and sz >= 16.0:
			_spawn_prop_model(lamp_st, top_w + Vector3(side_b * (edge_x + 0.2), 0.0, -edge_z * 0.5), -90.0 * side_b, 1.35)
	elif vig == 0:
		_spawn_soviet_prop("sofa", top_w + Vector3(side_a * edge_x, 0.0, -edge_z * 0.42), 1.08)
		_spawn_soviet_prop("tv", top_w + Vector3(side_b * edge_x, 0.0, edge_z * 0.42), 1.05)
		if sz >= 16.0:
			_spawn_soviet_prop("ficus", top_w + Vector3(side_a * edge_x, 0.0, edge_z * 0.45), 1.08)
	elif vig == 1:
		_spawn_soviet_prop("desk", top_w + Vector3(side_a * edge_x, 0.0, -edge_z * 0.38), 1.05)
		_spawn_soviet_prop("chair", top_w + Vector3(side_a * (edge_x - 0.8), 0.0, -edge_z * 0.38 + 1.5), 1.02)
		_spawn_soviet_prop("radio_table", top_w + Vector3(side_b * edge_x, 0.0, edge_z * 0.36), 1.05)
	elif vig == 2:
		_spawn_soviet_prop("bed", top_w + Vector3(side_a * edge_x, 0.0, -edge_z * 0.40), 1.05)
		_spawn_soviet_prop("wardrobe", top_w + Vector3(side_b * edge_x, 0.0, edge_z * 0.42), 1.02)
		if sz >= 15.0:
			_spawn_soviet_prop("radiator", top_w + Vector3(side_a * edge_x, 0.0, edge_z * 0.42), 1.05)
	elif vig == 3:
		_spawn_soviet_prop("fridge", top_w + Vector3(side_a * edge_x, 0.0, -edge_z * 0.45), 1.04)
		_spawn_soviet_prop("radiator", top_w + Vector3(side_b * edge_x, 0.0, edge_z * 0.40), 1.05)
		_spawn_soviet_prop("chair", top_w + Vector3(side_b * edge_x, 0.0, -edge_z * 0.35), 1.04)
	elif vig == 4:
		_spawn_soviet_prop("locker", top_w + Vector3(side_a * edge_x, 0.0, -edge_z * 0.42), 1.04)
		_spawn_soviet_prop("armchair", top_w + Vector3(side_b * edge_x, 0.0, edge_z * 0.38), 1.08)
		_spawn_soviet_prop("ficus", top_w + Vector3(side_a * edge_x, 0.0, edge_z * 0.44), 1.05)
	else:
		_spawn_soviet_prop("armchair", top_w + Vector3(side_a * edge_x, 0.0, -edge_z * 0.35), 1.08)
		_spawn_soviet_prop("tv", top_w + Vector3(side_a * edge_x, 0.0, edge_z * 0.38), 1.05)
		_spawn_soviet_prop("wardrobe", top_w + Vector3(side_b * edge_x, 0.0, 0.0), 1.02)
		if sx >= 13.0 and sz >= 18.0:
			_spawn_prop_model(lamp_st, top_w + Vector3(side_b * (edge_x + 0.15), 0.0, -edge_z * 0.50), -90.0 * side_b, 1.35)

	if is_c1 and sx >= 14.0 and sz >= 18.0 and seed_s % 3 == 1:
		_add_solid_prop_box(Vector3(side_a * (edge_x - 0.6), top_y + 0.24, edge_z * 0.55), Vector3(2.2, 0.42, 3.2), _mat_window_dark, Vector3.ZERO, body)
		_add_solid_prop_box(Vector3(side_a * (edge_x - 0.6), top_y + 0.08, edge_z * 0.55), Vector3(2.5, 0.18, 3.5), _mat_rust_steel, Vector3.ZERO, body)


func _dress_box_as_real_structure(body: StaticBody3D, center: Vector3, size: Vector3, mat: Material, rot_deg: Vector3) -> void:
	var sx := size.x
	var sy := size.y
	var sz := size.z
	var seed_s: int = int(abs(round(center.x * 5.0 + center.y * 3.0 + center.z * 7.0)))
	var steel_mat: Material = _mat_rust_steel if (seed_s % 2 == 0) else _mat_green_steel

	if mat == _mat_wallrun:
		_wallrun_candidates.append({
			"body": body,
			"mesh": body.get_node_or_null("Mesh"),
			"center": center,
			"size": size,
			"rot": rot_deg,
			"seed": seed_s,
		})
		return

	if sy <= 5.0 and (sx >= 100.0 or sz >= 100.0):
		_add_visual_box(Vector3(0.0, sy * 0.5 + 0.02, 0.0), Vector3(sx - 1.2, 0.06, sz - 1.2), _mat_roof_asphalt, body)
		return

	if sy >= 2.2 and sy <= 5.0 and sx >= 8.5 and sz >= 8.5:
		var is_c1 := center.x < -120.0
		var is_c2 := center.x > 120.0 and center.x < 560.0
		var is_a1 := center.x >= 650.0 and center.x <= 910.0 and center.z <= -346.0 and center.z >= -462.0
		var is_a2 := center.x >= 650.0 and center.x <= 910.0 and center.z <= -1068.0 and center.z >= -1214.0
		var is_a3 := center.x >= 650.0 and center.x <= 910.0 and center.z <= -1916.0 and center.z >= -2062.0
		var is_hanging_park := (is_c1 and (seed_s % 3 == 0)) or is_a1 or (is_a3 and center.y >= 0.0)

		var top_mat: Material = _mat_cracked_concrete if (is_hanging_park and seed_s % 2 == 0) else (_mat_damaged_concrete if is_hanging_park else (_mat_concrete_debris if (is_c2 and seed_s % 3 == 0) else (_mat_cracked_concrete if (seed_s % 3 == 1) else (_mat_damaged_concrete if is_c2 else _mat_roof_asphalt))))
		_add_visual_box(Vector3(0.0, sy * 0.5 + 0.02, 0.0), Vector3(sx - 0.5, 0.05, sz - 0.5), top_mat, body)
		var curb_mat: Material = _mat_cracked_wall if (seed_s % 3 == 0) else (_mat_damaged_concrete if (seed_s % 2 == 0) else _mat_light_concrete)
		_add_visual_box(Vector3(0.0, sy * 0.5 - 0.04, -sz * 0.5 + 0.22), Vector3(sx + 0.12, 0.18, 0.44), curb_mat, body)
		_add_visual_box(Vector3(0.0, sy * 0.5 - 0.04, sz * 0.5 - 0.22), Vector3(sx + 0.12, 0.18, 0.44), curb_mat, body)
		_add_visual_box(Vector3(-sx * 0.5 + 0.22, sy * 0.5 - 0.04, 0.0), Vector3(0.44, 0.18, sz - 0.8), curb_mat, body)
		_add_visual_box(Vector3(sx * 0.5 - 0.22, sy * 0.5 - 0.04, 0.0), Vector3(0.44, 0.18, sz - 0.8), curb_mat, body)

		if rot_deg.length_squared() < 0.1:
			var top_c := center + Vector3(0.0, sy * 0.5 + 0.04, 0.0)
			if (seed_s % 3 == 1 or is_c2) and sx >= 10.0 and sz >= 10.0:
				var crack_len := minf(sx, sz) * 0.52
				var crack_yaw := 18.0 + float((seed_s * 37) % 140)
				var cx_off := (float(seed_s % 5) - 2.0) * (sx * 0.10)
				var cz_off := (float((seed_s / 3) % 5) - 2.0) * (sz * 0.10)
				_add_visual_box_rot(Vector3(cx_off, sy * 0.5 + 0.03, cz_off), Vector3(crack_len, 0.03, 0.22), _mat_dark_concrete, Vector3(0.0, crack_yaw, 0.0), body)
				_add_visual_box_rot(Vector3(cx_off + 0.14, sy * 0.5 + 0.04, cz_off - 0.10), Vector3(crack_len * 0.58, 0.04, 0.05), _mat_rust_steel, Vector3(0.0, crack_yaw + 14.0, 0.0), body)
				_scatter_grass_on_rect(top_c + Vector3(cx_off, 0.0, cz_off), 2.6, 2.6, 1.1, false, seed_s + 77)
			if is_hanging_park:
				_scatter_grass_on_rect(top_c, sx - 1.4, sz - 1.4, 1.25, true, seed_s)
				_add_bush(seed_s % 4, top_c + Vector3(-sx * 0.40, 0.0, -sz * 0.34), float(seed_s % 360), 1.0)
				_add_bush((seed_s + 1) % 4, top_c + Vector3(sx * 0.40, 0.0, sz * 0.34), float((seed_s * 3) % 360), 1.05)
				if sx >= 11.5 and sz >= 11.5:
					_add_bush((seed_s + 2) % 4, top_c + Vector3(-sx * 0.40, 0.0, sz * 0.32), float((seed_s * 7) % 360), 0.95)
					_add_bush((seed_s + 3) % 4, top_c + Vector3(sx * 0.40, 0.0, -sz * 0.32), float((seed_s * 11) % 360), 0.92)
			else:
				_scatter_grass_on_rect(top_c, sx - 1.4, sz - 1.4, 0.48, true, seed_s)
				if sx >= 9.5 and sz >= 10.0 and seed_s % 2 == 0:
					_add_bush(seed_s % 4, top_c + Vector3(-sx * 0.40, 0.0, -sz * 0.34), float((seed_s * 5) % 360), 0.90)
					if sz >= 16.0:
						_add_bush((seed_s + 2) % 4, top_c + Vector3(sx * 0.40, 0.0, sz * 0.30), float((seed_s * 13) % 360), 0.85)
				if is_c2:
					for rx_s: float in [-1.0, 1.0]:
						_add_visual_box(Vector3(rx_s * (sx * 0.5 + 0.65), sy * 0.15, (float(seed_s % 3) - 1.0) * sz * 0.28), Vector3(1.3, 0.10, 0.10), _mat_rust_steel, body)
			_populate_deck_micro_details(body, center, sx, sy, sz, seed_s, is_c1, is_c2, is_a1, is_a2, is_hanging_park)

		if rot_deg.length_squared() > 0.1 or (mat != _mat_concrete and mat != _mat_light_concrete):
			var belly_mat: Material = _mat_blue_metal if (is_a2 and seed_s % 2 == 0) else (_mat_rust_corrugated if is_a2 else (steel_mat if not is_a3 else _mat_moss_brick))
			_add_visual_box(Vector3(0.0, -sy * 0.5 - 0.35, 0.0), Vector3(sx * 0.94, 0.72, sz * 0.94), belly_mat, body)
			var belly_col := CollisionShape3D.new()
			var belly_bs := BoxShape3D.new()
			belly_bs.size = Vector3(sx * 0.94, 0.72, sz * 0.94)
			belly_col.shape = belly_bs
			belly_col.position = Vector3(0.0, -sy * 0.5 - 0.35, 0.0)
			body.add_child(belly_col)
			_add_visual_box(Vector3(0.0, -sy * 0.5 - 0.92, 0.0), Vector3(sx * 0.84, 0.42, 0.65), _mat_dark_concrete, body)
			_add_visual_box(Vector3(0.0, -sy * 0.5 - 0.92, 0.0), Vector3(0.65, 0.42, sz * 0.84), _mat_dark_concrete, body)
			var rot_p := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
			for cx_s: float in [-1.0, 1.0]:
				for cz_s: float in [-1.0, 1.0]:
					var wp_c := center + rot_p * Vector3(cx_s * sx * 0.46, sy * 0.5, cz_s * sz * 0.46)
					_add_cable_segment(wp_c, Vector3(wp_c.x, CABLE_TOP_Y, wp_c.z), 0.15)
		else:
			var b_top_local := -sy * 0.5
			var b_h := maxf((center.y + b_top_local) - ABYSS_Y, 64.0)
			var facade_mats: Array[Material] = [_mat_broken_brick, _mat_cracked_wall, _mat_cracked_plaster, _mat_damaged_plaster, _mat_moss_brick, _mat_blue_plaster, _mat_facade, _mat_brick_facade]
			if is_c2:
				facade_mats = [_mat_cracked_concrete, _mat_cracked_wall, _mat_damaged_concrete, _mat_rust_corrugated, _mat_blue_metal, _mat_metal_cladding]
			var f_mat: Material = facade_mats[seed_s % facade_mats.size()]
			var bw := sx - 0.6
			var bd := sz - 0.6
			_add_solid_prop_box(center + Vector3(0.0, b_top_local - b_h * 0.5, 0.0), Vector3(bw, b_h, bd), f_mat, Vector3.ZERO, body.get_parent() as Node3D)
			for fi in range(4):
				var ly := b_top_local - 6.5 - float(fi) * 11.5
				_add_visual_box(Vector3(0.0, ly - 1.9, 0.0), Vector3(bw + 1.4, 0.48, bd + 1.4), _mat_damaged_concrete, body)
				_add_visual_box(Vector3(0.0, ly, 0.0), Vector3(bw + 0.18, 2.8, bd * 0.78), _mat_window_dark, body)
				_add_visual_box(Vector3(0.0, ly, 0.0), Vector3(bw * 0.78, 2.8, bd + 0.18), _mat_window_dark, body)
				if (seed_s + fi) % 3 == 0:
					_add_visual_box(Vector3(bw * 0.5 + 0.12, ly, (float(fi) - 1.0) * bd * 0.22), Vector3(0.18, 2.5, minf(4.2, bd * 0.24)), _mat_window_warm, body)
					_add_visual_box(Vector3(-bw * 0.5 - 0.12, ly, (1.0 - float(fi)) * bd * 0.22), Vector3(0.18, 2.5, minf(4.2, bd * 0.24)), _mat_window_warm, body)
		return

	if sy >= 2.2 and sy <= 5.0 and maxf(sx, sz) >= 8.0 and minf(sx, sz) < 8.5:
		var rot_b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
		var along_z := sz >= sx
		var span := sz if along_z else sx
		var width_n := sx if along_z else sz
		var arch_type := seed_s % 3

		if arch_type == 0:
			_add_visual_box(Vector3(0.0, sy * 0.5 - 0.08, 0.0), Vector3(sx + 0.24, 0.22, sz + 0.24), _mat_metal_cladding, body)
			var truss_h := 2.4
			var rail_off := width_n * 0.48
			for side_s: float in [-1.0, 1.0]:
				var bp := Vector3(side_s * rail_off, -sy * 0.5 - truss_h, 0.0) if along_z else Vector3(0.0, -sy * 0.5 - truss_h, side_s * rail_off)
				var bsz := Vector3(0.32, 0.32, span + 0.4) if along_z else Vector3(span + 0.4, 0.32, 0.32)
				_add_visual_box(bp, bsz, _mat_rust_steel, body)
			var bay_cnt := clampi(int(span / 4.0), 2, 8)
			for bi in range(bay_cnt):
				var frac := (float(bi) + 0.5) / float(bay_cnt) - 0.5
				var boff := frac * (span * 0.88)
				var strut_p := Vector3(0.0, -sy * 0.5 - truss_h * 0.5, boff) if along_z else Vector3(boff, -sy * 0.5 - truss_h * 0.5, 0.0)
				var strut_sz := Vector3(width_n + 0.16, 0.28, 0.28) if along_z else Vector3(0.28, 0.28, width_n + 0.16)
				_add_visual_box(strut_p, strut_sz, _mat_rust_steel, body)
				for side_s: float in [-1.0, 1.0]:
					var vp := Vector3(side_s * rail_off, -sy * 0.5 - truss_h * 0.5, boff) if along_z else Vector3(boff, -sy * 0.5 - truss_h * 0.5, side_s * rail_off)
					_add_visual_box(vp, Vector3(0.28, truss_h, 0.28), _mat_rust_steel, body)
			for es: float in [-1.0, 1.0]:
				var loc_p := Vector3(0.0, sy * 0.5, es * span * 0.38) if along_z else Vector3(es * span * 0.38, sy * 0.5, 0.0)
				var wp := center + rot_b * loc_p
				_add_cable_segment(wp, Vector3(wp.x, CABLE_TOP_Y, wp.z), 0.10)
		elif arch_type == 1 and width_n >= 2.6:
			var cont_mats: Array[Material] = [_mat_blue_metal, _mat_rust_corrugated, _mat_green_steel]
			var c_mat: Material = cont_mats[(seed_s / 3) % cont_mats.size()]
			var cont_h := 3.4
			_add_visual_box(Vector3(0.0, sy * 0.5 - cont_h * 0.5, 0.0), Vector3(sx + 0.16, cont_h, sz + 0.16), c_mat, body)
			var c_col := CollisionShape3D.new()
			var c_bs := BoxShape3D.new()
			c_bs.size = Vector3(sx + 0.16, cont_h, sz + 0.16)
			c_col.shape = c_bs
			c_col.position = Vector3(0.0, sy * 0.5 - cont_h * 0.5, 0.0)
			body.add_child(c_col)
			_add_visual_box(Vector3(0.0, sy * 0.5 + 0.02, 0.0), Vector3(sx - 0.12, 0.06, sz - 0.12), _mat_metal_cladding, body)
			for cx_s: float in [-1.0, 1.0]:
				for cz_s: float in [-1.0, 1.0]:
					_add_visual_box(Vector3(cx_s * (sx * 0.5 + 0.06), sy * 0.5 - cont_h * 0.5, cz_s * (sz * 0.5 + 0.06)), Vector3(0.32, cont_h + 0.16, 0.32), _mat_dark_concrete, body)
					var wp := center + rot_b * Vector3(cx_s * (sx * 0.46), sy * 0.5, cz_s * (sz * 0.46))
					_add_cable_segment(wp, Vector3(wp.x, CABLE_TOP_Y, wp.z), 0.08)
		else:
			_add_visual_box(Vector3(0.0, sy * 0.5 - 0.08, 0.0), Vector3(sx + 0.30, 0.24, sz + 0.30), _mat_metal_cladding, body)
			for ps: float in [-1.0, 1.0]:
				var pp := Vector3(ps * (width_n * 0.34), -sy * 0.5 - 0.65, 0.0) if along_z else Vector3(0.0, -sy * 0.5 - 0.65, ps * (width_n * 0.34))
				var psz := Vector3(0.95, 0.95, span + 0.6) if along_z else Vector3(span + 0.6, 0.95, 0.95)
				_add_visual_box(pp, psz, steel_mat, body)
			for es: float in [-1.0, 1.0]:
				var loc_p := Vector3(0.0, sy * 0.5, es * span * 0.38) if along_z else Vector3(es * span * 0.38, sy * 0.5, 0.0)
				var wp := center + rot_b * loc_p
				_add_cable_segment(wp, Vector3(wp.x, CABLE_TOP_Y, wp.z), 0.10)
		return

	if sy >= 16.0 and sx <= 14.0 and sz <= 14.0:
		var collar_cnt := clampi(int(sy / 14.0), 2, 4)
		for ci in range(collar_cnt):
			var cy := -sy * 0.5 + (float(ci) + 0.5) / float(collar_cnt) * sy
			_add_visual_box(Vector3(0.0, cy, 0.0), Vector3(sx + 0.7, 0.9, sz + 0.7), steel_mat, body)


func _add_box(center: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, parent_override: Node3D = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "WallRun" if mat == _mat_wallrun else "Block"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.rotation_degrees = rot_deg

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Mesh"
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	col.name = "Collider"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var target_parent := parent_override if parent_override != null else _current_parent
	target_parent.add_child(body)

	if parent_override == null:
		_course_bounds.append(AABB(center - size * 0.5, size))
	if parent_override == null and mat != _mat_slide_hazard and mat != _mat_checkpoint and mat != _mat_finish:
		_dress_box_as_real_structure(body, center, size, mat, rot_deg)
	return body


func _add_solid_prop_box(center: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, parent_override: Node3D = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "SolidProp"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.rotation_degrees = rot_deg

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Mesh"
	mesh_inst.mesh = _unit_box_mesh
	mesh_inst.scale = size
	mesh_inst.material_override = mat
	if maxf(size.x, maxf(size.y, size.z)) < 18.0:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	col.name = "Collider"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var target_parent := parent_override if parent_override != null else _current_parent
	target_parent.add_child(body)
	return body


func _add_visual_box(center: Vector3, size: Vector3, mat: Material, parent_override: Node3D = null) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Monolith"
	mesh_inst.mesh = _unit_box_mesh
	mesh_inst.scale = size
	mesh_inst.material_override = mat
	mesh_inst.position = center
	var max_dim := maxf(size.x, maxf(size.y, size.z))
	if max_dim < 24.0:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if max_dim < 8.5:
			mesh_inst.visibility_range_end = 245.0
			mesh_inst.visibility_range_end_margin = 22.0
	var target_parent := parent_override if parent_override != null else _current_parent
	target_parent.add_child(mesh_inst)
	return mesh_inst


func _add_ramp_flush(p_start: Vector3, p_end: Vector3, width: float, thickness: float, mat: Material, ceiling_underside: bool = false) -> StaticBody3D:
	var delta_vec := p_end - p_start
	var h_delta := Vector3(delta_vec.x, 0.0, delta_vec.z)
	var horiz_len := h_delta.length()
	var dy := delta_vec.y
	var slope_len := sqrt(horiz_len * horiz_len + dy * dy) + 0.35

	var fwd_dir := delta_vec.normalized()
	var h_fwd := (h_delta / maxf(horiz_len, 0.0001))
	var right_dir := h_fwd.cross(Vector3.UP).normalized()
	var top_normal := right_dir.cross(fwd_dir).normalized()
	var basis_rot := Basis(right_dir, top_normal, -fwd_dir)
	var midpoint := (p_start + p_end) * 0.5
	var box_center := midpoint + top_normal * (thickness * 0.5) if ceiling_underside else midpoint - top_normal * (thickness * 0.5)

	var body := StaticBody3D.new()
	body.name = "Ramp"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = box_center
	body.basis = basis_rot

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Mesh"
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(width, thickness, slope_len)
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	col.name = "Collider"
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thickness, slope_len)
	col.shape = shape
	body.add_child(col)

	if not ceiling_underside:
		var str_mat: Material = _mat_rust_steel if (int(abs(round(p_start.z))) % 2 == 0) else _mat_green_steel
		_add_visual_box(Vector3(-width * 0.5 - 0.16, 0.05, 0.0), Vector3(0.36, thickness + 0.35, slope_len), str_mat, body)
		_add_visual_box(Vector3(width * 0.5 + 0.16, 0.05, 0.0), Vector3(0.36, thickness + 0.35, slope_len), str_mat, body)
		_add_visual_box(Vector3(0.0, thickness * 0.5 + 0.02, 0.0), Vector3(width - 0.4, 0.05, slope_len - 0.2), _mat_roof_asphalt, body)
		if absf(p_start.x) > 85.0:
			for sr: float in [-1.0, 1.0]:
				var a0 := p_start + right_dir * (sr * (width * 0.48))
				var a1 := p_end + right_dir * (sr * (width * 0.48))
				_add_cable_segment(a0, Vector3(a0.x, CABLE_TOP_Y, a0.z), 0.15)
				_add_cable_segment(a1, Vector3(a1.x, CABLE_TOP_Y, a1.z), 0.15)

	_current_parent.add_child(body)
	var min_p := Vector3(minf(p_start.x, p_end.x) - width * 0.5, minf(p_start.y, p_end.y) - thickness, minf(p_start.z, p_end.z) - width * 0.5)
	var max_p := Vector3(maxf(p_start.x, p_end.x) + width * 0.5, maxf(p_start.y, p_end.y) + 2.0, maxf(p_start.z, p_end.z) + width * 0.5)
	_course_bounds.append(AABB(min_p, max_p - min_p))
	return body


func _add_slide_gate(floor_center: Vector3, width: float, clearance_height: float, yaw_deg: float = 0.0) -> void:
	var gate := Node3D.new()
	gate.name = "SlideGate"
	gate.position = floor_center
	gate.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	_current_parent.add_child(gate)

	var header_h := 2.4
	var pillar_h := clearance_height + header_h
	var half_w := width * 0.5
	var left_p := _add_box(Vector3(-half_w - 0.62, pillar_h * 0.5, 0.0), Vector3(1.1, pillar_h, 1.5), _mat_dark_concrete, Vector3.ZERO, gate)
	left_p.name = "LeftPillar"
	var right_p := _add_box(Vector3(half_w + 0.62, pillar_h * 0.5, 0.0), Vector3(1.1, pillar_h, 1.5), _mat_dark_concrete, Vector3.ZERO, gate)
	right_p.name = "RightPillar"
	var header := _add_box(Vector3(0.0, clearance_height + header_h * 0.5, 0.0), Vector3(width + 0.14, header_h, 1.3), _mat_slide_hazard, Vector3.ZERO, gate)
	header.name = "HazardHeader"


func _add_bounce_pad(
	floor_center: Vector3,
	size: Vector3,
	launch_dir: Vector3,
	base_impulse: float,
	preserve_ratio: float
) -> void:
	var visual_h := 0.06
	var area := Area3D.new()
	area.name = "BouncePad"
	area.set_script(BOUNCE_PAD_SCRIPT)
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = floor_center
	area.set(&"launch_direction", launch_dir.normalized())
	area.set(&"base_impulse", base_impulse)
	area.set(&"preserve_momentum_ratio", preserve_ratio)
	_current_parent.add_child(area)

	var pad_vis := _add_visual_box(Vector3(0.0, visual_h * 0.5 + 0.015, 0.0), Vector3(size.x, visual_h, size.z), _mat_bounce, area)
	pad_vis.name = "VisualPad"

	if not Engine.is_editor_hint() or _is_baking:
		var col := CollisionShape3D.new()
		col.name = "TriggerShape"
		var shape := BoxShape3D.new()
		shape.size = Vector3(size.x * 1.12, 1.45, size.z * 1.12)
		col.shape = shape
		col.position = Vector3(0.0, 0.65, 0.0)
		area.add_child(col)


func build_runtime_start_room(origin: Vector3, record_id: int, cp_total: int, title: String) -> void:
	if _unit_box_mesh == null:
		_unit_box_mesh = BoxMesh.new()
		_unit_box_mesh.size = Vector3.ONE
	var holder := Node3D.new()
	holder.name = "RuntimeStartRoom"
	holder.position = origin
	add_child(holder)
	var prev_parent := _current_parent
	_current_parent = holder
	_cable_transforms.clear()
	_build_course_starting_room(0.0, 1)
	_add_checkpoint_arch(Vector3(0.0, 0.0, -116.0), 9.0, 5.4, 0, cp_total, true, false, _mat_slide_hazard, 0.0, record_id, title)
	_flush_cable_multimesh(holder)
	_cable_transforms.clear()
	_current_parent = prev_parent


func _build_course_starting_room(x0: float, course_id: int) -> void:
	var room := Node3D.new()
	room.name = "StartingRoom_%d" % course_id
	_current_parent.add_child(room)

	var accent_mat: Material = _mat_moss_brick if course_id == 1 else (_mat_blue_metal if course_id == 2 else _mat_rust_corrugated)
	var warm_col: Color = Color(1.0, 0.78, 0.48) if course_id == 1 else (Color(0.95, 0.80, 0.56) if course_id == 2 else Color(1.0, 0.68, 0.38))

	_add_box(Vector3(x0, -1.5, -108.0), Vector3(14.0, 3.0, 18.0), _mat_concrete, Vector3.ZERO, room)
	var pier_h := maxf(-3.0 - ABYSS_Y, 60.0)
	_add_solid_prop_box(Vector3(x0, -3.0 - pier_h * 0.5, -108.0), Vector3(11.5, pier_h, 15.5), _mat_cracked_wall, Vector3.ZERO, room)
	_add_visual_box(Vector3(x0, 0.04, -107.4), Vector3(6.6, 0.06, 11.4), _mat_park_paving, room)
	_add_visual_box(Vector3(x0, 0.04, -116.0), Vector3(8.9, 0.06, 1.2), _mat_rust_steel, room)

	_add_box(Vector3(x0, 6.0, -107.18), Vector3(14.6, 1.0, 16.16), _mat_dark_concrete, Vector3.ZERO, room)
	for rib_z: float in [-113.2, -109.2, -105.2, -101.4]:
		_add_visual_box(Vector3(x0, 5.28, rib_z), Vector3(12.6, 0.34, 0.44), _mat_megastructure, room)

	_add_box(Vector3(x0, 2.75, -99.5), Vector3(14.6, 5.5, 0.8), _mat_dark_concrete, Vector3.ZERO, room)
	_add_visual_box(Vector3(x0, 2.55, -100.02), Vector3(9.6, 3.6, 0.18), accent_mat, room)
	_add_visual_box(Vector3(x0, 0.58, -100.18), Vector3(12.4, 0.32, 0.14), _mat_megastructure, room)
	_add_visual_box(Vector3(x0, 4.52, -100.18), Vector3(12.4, 0.28, 0.14), _mat_megastructure, room)

	for sx: float in [-1.0, 1.0]:
		var wx := x0 + sx * 6.75
		_add_box(Vector3(wx, 0.72, -107.65), Vector3(0.74, 1.44, 15.5), _mat_dark_concrete, Vector3.ZERO, room)
		_add_box(Vector3(wx, 4.53, -107.65), Vector3(0.74, 1.94, 15.5), _mat_dark_concrete, Vector3.ZERO, room)
		_add_visual_box(Vector3(wx - sx * 0.20, 1.51, -107.65), Vector3(0.56, 0.14, 15.3), _mat_rust_steel, room)
		_add_visual_box(Vector3(wx - sx * 0.20, 3.49, -107.65), Vector3(0.56, 0.14, 15.3), _mat_rust_steel, room)
		for mz: float in [-114.4, -110.1, -105.8, -101.5]:
			_add_box(Vector3(wx, 2.50, mz), Vector3(0.78, 1.84, 0.54), _mat_megastructure, Vector3.ZERO, room)

	_add_box(Vector3(x0 - 6.12, 2.75, -115.65), Vector3(0.52, 5.5, 0.85), _mat_dark_concrete, Vector3.ZERO, room)
	_add_box(Vector3(x0 + 6.12, 2.75, -115.65), Vector3(0.52, 5.5, 0.85), _mat_dark_concrete, Vector3.ZERO, room)
	_add_box(Vector3(x0, 9.5, -116.0), Vector3(13.2, 5.4, 2.2), _mat_dark_concrete, Vector3.ZERO, room)
	_add_visual_box(Vector3(x0, 5.65, -117.0), Vector3(10.6, 0.42, 0.45), _mat_rust_steel, room)

	for sx: float in [-1.0, 1.0]:
		for cz: float in [-114.5, -100.5]:
			_add_cable_segment(Vector3(x0 + sx * 6.4, 6.4, cz), Vector3(x0 + sx * 6.4, CABLE_TOP_Y, cz), 0.12)

	var lamp_hang := "res://assets/models/props/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"
	var lamp_wall := "res://assets/models/props/industrial_wall_lamp/industrial_wall_lamp_1k.gltf"

	_spawn_prop_model(lamp_hang, Vector3(x0, 5.42, -103.5), 0.0, 1.0, room)
	_spawn_prop_model(lamp_hang, Vector3(x0, 5.42, -110.8), 0.0, 1.0, room)
	_spawn_prop_model(lamp_wall, Vector3(x0 - 6.22, 3.85, -107.6), 90.0, 1.25, room)
	_spawn_prop_model(lamp_wall, Vector3(x0 + 6.22, 3.85, -107.6), -90.0, 1.25, room)
	_spawn_prop_model(lamp_wall, Vector3(x0 - 2.8, 3.65, -100.18), 0.0, 1.25, room)
	_spawn_prop_model(lamp_wall, Vector3(x0 + 2.8, 3.65, -100.18), 0.0, 1.25, room)

	_spawn_soviet_prop("sofa", Vector3(x0 - 5.35, 0.0, -107.6), 1.02, room)
	_spawn_soviet_prop("radio_table", Vector3(x0 - 5.25, 0.0, -102.0), 1.02, room)
	_spawn_soviet_prop("tv", Vector3(x0 - 5.35, 0.0, -112.4), 1.04, room)
	_spawn_soviet_prop("ficus", Vector3(x0 - 3.65, 0.0, -101.2), 1.05, room)
	_spawn_soviet_prop("radiator", Vector3(x0 - 6.10, 0.0, -110.2), 0.95, room)

	var tall_right := "wardrobe" if course_id == 1 else ("fridge" if course_id == 2 else "locker")
	_spawn_soviet_prop(tall_right, Vector3(x0 + 5.25, 0.0, -102.4), 1.0, room)
	_spawn_soviet_prop("armchair", Vector3(x0 + 5.35, 0.0, -106.8), 1.04, room)
	_spawn_soviet_prop("desk" if course_id != 3 else "bed", Vector3(x0 + 5.20, 0.0, -111.8), 1.0, room)
	_spawn_soviet_prop("chair", Vector3(x0 + 3.65, 0.0, -101.4), 1.02, room)
	_spawn_soviet_prop("radiator", Vector3(x0 + 6.10, 0.0, -109.4), 0.95, room)

	var main_light := OmniLight3D.new()
	main_light.name = "WarmRoomLight"
	main_light.position = Vector3(x0, 4.35, -106.8)
	main_light.light_color = warm_col
	main_light.light_energy = 2.15
	main_light.omni_range = 17.5
	main_light.omni_attenuation = 1.25
	main_light.shadow_enabled = false
	room.add_child(main_light)

	var back_light := OmniLight3D.new()
	back_light.name = "WarmBackLight"
	back_light.position = Vector3(x0, 3.25, -101.4)
	back_light.light_color = warm_col.lerp(Color(1.0, 0.62, 0.30), 0.35)
	back_light.light_energy = 1.15
	back_light.omni_range = 11.0
	back_light.omni_attenuation = 1.4
	back_light.shadow_enabled = false
	room.add_child(back_light)


func _add_checkpoint_arch(
	floor_center: Vector3,
	width: float,
	height: float,
	cp_index: int,
	cp_total: int,
	is_start: bool,
	is_finish: bool,
	mat: Material,
	yaw_deg: float = 0.0,
	course_id: int = 1,
	course_title: String = "CUSTOM LEVEL"
) -> void:
	var half_w := width * 0.5
	var rot_v := Vector3(0.0, yaw_deg, 0.0)

	var area := Area3D.new()
	area.name = "StartGate" if is_start else ("FinishGate" if is_finish else ("Checkpoint_%d" % cp_index))
	area.set_script(CHECKPOINT_SCRIPT)
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = floor_center
	area.rotation_degrees = rot_v
	area.set(&"checkpoint_index", cp_index)
	area.set(&"total_checkpoints", cp_total)
	area.set(&"course_id", course_id)
	area.set(&"course_title", course_title)
	area.set(&"is_start_gate", is_start)
	area.set(&"is_finish_gate", is_finish)
	area.set(&"respawn_offset", Vector3(0.0, 1.4, -2.6 if is_start else 1.5))
	area.set(&"respawn_yaw_deg", yaw_deg)
	_current_parent.add_child(area)

	var lp := _add_box(Vector3(-half_w - 0.68, height * 0.5, 0.0), Vector3(1.3, height, 1.55), mat, Vector3.ZERO, area)
	lp.name = "LeftPillar"
	var rp := _add_box(Vector3(half_w + 0.68, height * 0.5, 0.0), Vector3(1.3, height, 1.55), mat, Vector3.ZERO, area)
	rp.name = "RightPillar"
	var lintel := _add_box(Vector3(0.0, height + 0.67, 0.0), Vector3(width + 2.7, 1.3, 1.38), mat, Vector3.ZERO, area)
	lintel.name = "Lintel"

	if is_start:
		var shutter_h := height + 0.1
		var closed_y := shutter_h * 0.5
		var open_y := height + shutter_h * 0.5 + 0.65
		area.set(&"shutter_open_y", open_y)
		area.set(&"shutter_closed_y", closed_y)

		var shutter := StaticBody3D.new()
		shutter.name = "BlastShutter"
		shutter.collision_layer = 1
		shutter.collision_mask = 0
		shutter.position = Vector3(0.0, open_y, 0.0)
		area.add_child(shutter)

		var smesh := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(width + 0.35, shutter_h, 0.62)
		smesh.mesh = sbox
		smesh.material_override = _mat_rust_steel
		shutter.add_child(smesh)

		for rib_i in range(4):
			var ry := -shutter_h * 0.36 + float(rib_i) * (shutter_h * 0.24)
			var rib_mi := MeshInstance3D.new()
			var rib_bm := BoxMesh.new()
			rib_bm.size = Vector3(width + 0.45, 0.26, 0.78)
			rib_mi.mesh = rib_bm
			rib_mi.material_override = _mat_dark_concrete
			rib_mi.position = Vector3(0.0, ry, 0.0)
			shutter.add_child(rib_mi)

		var lip_mi := MeshInstance3D.new()
		var lip_bm := BoxMesh.new()
		lip_bm.size = Vector3(width + 0.44, 0.42, 0.78)
		lip_mi.mesh = lip_bm
		lip_mi.material_override = _mat_slide_hazard
		lip_mi.position = Vector3(0.0, -shutter_h * 0.5 + 0.27, 0.0)
		shutter.add_child(lip_mi)

		var scol := CollisionShape3D.new()
		var sshape := BoxShape3D.new()
		sshape.size = Vector3(width + 0.35, shutter_h, 0.72)
		scol.shape = sshape
		shutter.add_child(scol)

	if not Engine.is_editor_hint() or _is_baking:
		var col := CollisionShape3D.new()
		col.name = "TriggerShape"
		var shape := BoxShape3D.new()
		shape.size = Vector3(width + 2.0, height, 2.2 if is_start else 3.0)
		col.shape = shape
		col.position = Vector3(0.0, height * 0.5, -1.8 if is_start else 0.0)
		area.add_child(col)


func _add_sign(pos: Vector3, text: String, yaw_deg: float = 0.0, font_size: int = 24) -> void:
	if _current_parent != null and _current_parent.name != "Sandbox":
		return
	var lbl := Label3D.new()
	lbl.name = "Sign"
	lbl.text = text
	lbl.position = pos
	lbl.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	lbl.font_size = font_size
	lbl.pixel_size = 0.011
	lbl.modulate = Color(0.95, 0.96, 0.98, 0.96)
	lbl.outline_modulate = Color(0.05, 0.06, 0.08, 0.92)
	lbl.outline_size = 10
	lbl.double_sided = true
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_current_parent.add_child(lbl)


func _add_grind_rail(points: Array[Vector3], _rail_col: Color = Color(0.18, 0.94, 1.0)) -> GrindRail:
	var pipe_palette: Array[Color] = [
		Color(0.58, 0.23, 0.17),
		Color(0.20, 0.48, 0.50),
		Color(0.68, 0.54, 0.20),
		Color(0.24, 0.36, 0.54),
		Color(0.34, 0.42, 0.26),
		Color(0.66, 0.36, 0.18),
		Color(0.54, 0.58, 0.60),
	]
	var r_idx := _rail_counter
	_rail_counter += 1

	var rail := GrindRail.new()
	rail.name = "GrindRail"
	rail.pipe_variant = r_idx % 4
	rail.rail_color = pipe_palette[r_idx % pipe_palette.size()]
	_current_parent.add_child(rail)
	rail.set_points_world(points, 0.42)
	return rail


func _add_grapple_anchor(pos: Vector3, scale_val: float = 1.0) -> GrappleAnchor:
	var anchor := GrappleAnchor.new()
	anchor.name = "GrappleAnchor"
	anchor.position = pos
	anchor.anchor_scale = scale_val
	_current_parent.add_child(anchor)
	_course_bounds.append(AABB(pos - Vector3(3.0, 3.0, 3.0), Vector3(6.0, 6.0, 6.0)))
	return anchor


func _add_perk_pickup(pos: Vector3, p_type: int, respawn_sec: float = 4.0, scale_val: float = 1.0) -> PerkPickup:
	var pickup := PerkPickup.new()
	pickup.name = "PerkPickup_" + PlayerController.get_perk_name(p_type).replace(" ", "")
	pickup.position = pos
	pickup.perk_type = p_type
	pickup.respawn_time = respawn_sec
	pickup.pickup_scale = scale_val
	if _current_parent != null and _current_parent.name == "Course3":
		pickup.min_respawn_distance = 24.0
	_current_parent.add_child(pickup)
	return pickup


