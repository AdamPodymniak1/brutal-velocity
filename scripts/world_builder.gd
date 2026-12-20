@tool
class_name BrutalistWorldBuilder
extends Node3D


const GRID_SHADER: Shader = preload("res://shaders/brutalist_grid.gdshader")
const BOUNCE_PAD_SCRIPT: Script = preload("res://scripts/bounce_pad.gd")
const CHECKPOINT_SCRIPT: Script = preload("res://scripts/checkpoint_gate.gd")
const GRIND_RAIL_SCRIPT: Script = preload("res://scripts/grind_rail.gd")
const ARENA_TRIGGER_SCRIPT: Script = preload("res://scripts/arena_trigger.gd")
const VOID_UPDRAFT_SCRIPT: Script = preload("res://scripts/void_updraft.gd")
const DEFAULT_BAKED_PATH: String = "res://scenes/baked_world.tscn"

@export var use_baked_scene: bool = false
@export var baked_scene_path: String = DEFAULT_BAKED_PATH
@export_tool_button("Bake to Editable Scene", "PackedScene") var bake_button: Callable = _bake_to_editable_scene
@export_tool_button("Revert to Procedural", "Reload") var revert_button: Callable = _revert_to_procedural

var _mat_concrete: ShaderMaterial
var _mat_dark_concrete: ShaderMaterial
var _mat_light_concrete: ShaderMaterial
var _mat_wallrun: ShaderMaterial
var _mat_bounce: ShaderMaterial
var _mat_slide_hazard: ShaderMaterial
var _mat_checkpoint: ShaderMaterial
var _mat_finish: ShaderMaterial

var _generated_root: Node3D
var _current_parent: Node3D
var _is_baking: bool = false


func _ready() -> void:
	if baked_scene_path.strip_edges().is_empty():
		baked_scene_path = DEFAULT_BAKED_PATH
	if use_baked_scene:
		var old_gen := get_node_or_null("GeneratedWorld")
		if old_gen != null:
			remove_child(old_gen)
			old_gen.queue_free()
		if get_node_or_null("BakedWorld") == null and ResourceLoader.exists(baked_scene_path):
			var packed := ResourceLoader.load(baked_scene_path) as PackedScene
			if packed != null:
				var inst := packed.instantiate()
				inst.name = "BakedWorld"
				add_child(inst)
		_configure_player_spawns()
		return
	_build_world()


func _configure_player_spawns() -> void:
	if Engine.is_editor_hint():
		return
	var player := get_tree().root.find_child("Player", true, false) as PlayerController
	if player != null:
		player.sandbox_spawn = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 8.0))
		player.course_spawn = Transform3D(Basis.IDENTITY, Vector3(-260.0, 1.3, -112.0))
		player.course_2_spawn = Transform3D(Basis.IDENTITY, Vector3(260.0, 1.3, -112.0))
		player.course_3_spawn = Transform3D(Basis.IDENTITY, Vector3(780.0, 1.3, -112.0))
		player.active_respawn = player.sandbox_spawn
		player.total_checkpoints = 2


func _build_world() -> void:
	var existing := get_node_or_null("GeneratedWorld")
	if existing != null:
		remove_child(existing)
		existing.queue_free()

	_generated_root = Node3D.new()
	_generated_root.name = "GeneratedWorld"
	add_child(_generated_root)

	_init_materials(false)
	_populate_world_into(_generated_root)
	_configure_player_spawns()


func _populate_world_into(root: Node3D) -> void:
	var sandbox_node := Node3D.new()
	sandbox_node.name = "Sandbox"
	root.add_child(sandbox_node)
	_current_parent = sandbox_node
	_build_sandbox_proving_grounds()

	var course_node := Node3D.new()
	course_node.name = "Course1"
	root.add_child(course_node)
	_current_parent = course_node
	_build_void_citadel_course()

	var course_2_node := Node3D.new()
	course_2_node.name = "Course2"
	root.add_child(course_2_node)
	_current_parent = course_2_node
	_build_overclock_course_2()

	var course_3_node := Node3D.new()
	course_3_node.name = "Course3"
	root.add_child(course_3_node)
	_current_parent = course_3_node
	_build_killbox_course_3()

	var skyline_node := Node3D.new()
	skyline_node.name = "Skyline"
	root.add_child(skyline_node)
	_current_parent = skyline_node
	_build_ambient_brutalist_skyline()


func _bake_to_editable_scene() -> void:
	var save_path := baked_scene_path.strip_edges()
	if save_path.is_empty():
		save_path = DEFAULT_BAKED_PATH
		baked_scene_path = save_path

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_path.get_base_dir()))

	_is_baking = true
	_init_materials(true)

	var bake_root := Node3D.new()
	bake_root.name = "BakedWorld"
	add_child(bake_root)
	_populate_world_into(bake_root)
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
	print("Baked editable world to %s â€” Save main.tscn (Ctrl+S), then open %s to edit!" % [save_path, save_path])


func _revert_to_procedural() -> void:
	use_baked_scene = false
	var old_baked := get_node_or_null("BakedWorld")
	if old_baked != null:
		remove_child(old_baked)
		old_baked.queue_free()
	_build_world()
	notify_property_list_changed()
	print("Reverted BrutalistWorld to procedural generator.")


func _assign_owner_recursive(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		if child is GrindRail or child is GrappleAnchor or child is PerkPickup or child is SpeedArrestor or child is KineticEnemy or child is ArenaBarrier:
			continue
		_assign_owner_recursive(child, owner_root)


func _init_materials(save_to_disk: bool = false) -> void:
	if save_to_disk:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://materials"))

	_mat_concrete = _make_mat(
		Color(0.47, 0.48, 0.51),
		Color(0.24, 0.25, 0.28),
		Color(0.13, 0.14, 0.16),
		Color(0.17, 0.85, 1.0),
		0, 0.86, 0.04, 1.0,
		"res://materials/concrete.tres" if save_to_disk else ""
	)
	_mat_dark_concrete = _make_mat(
		Color(0.20, 0.21, 0.24),
		Color(0.12, 0.13, 0.15),
		Color(0.07, 0.08, 0.10),
		Color(0.17, 0.85, 1.0),
		0, 0.80, 0.08, 1.0,
		"res://materials/dark_concrete.tres" if save_to_disk else ""
	)
	_mat_light_concrete = _make_mat(
		Color(0.64, 0.64, 0.66),
		Color(0.38, 0.39, 0.42),
		Color(0.20, 0.21, 0.24),
		Color(0.17, 0.85, 1.0),
		0, 0.84, 0.04, 1.0,
		"res://materials/light_concrete.tres" if save_to_disk else ""
	)
	_mat_wallrun = _make_mat(
		Color(0.28, 0.25, 0.23),
		Color(0.16, 0.15, 0.14),
		Color(0.10, 0.09, 0.08),
		Color(0.95, 0.56, 0.14),
		1, 0.65, 0.10, 1.35,
		"res://materials/wallrun.tres" if save_to_disk else ""
	)
	_mat_bounce = _make_mat(
		Color(0.10, 0.24, 0.30),
		Color(0.06, 0.14, 0.18),
		Color(0.04, 0.08, 0.12),
		Color(0.15, 0.90, 1.0),
		2, 0.30, 0.35, 1.75,
		"res://materials/bounce.tres" if save_to_disk else ""
	)
	_mat_slide_hazard = _make_mat(
		Color(0.24, 0.18, 0.18),
		Color(0.14, 0.10, 0.10),
		Color(0.08, 0.06, 0.06),
		Color(0.95, 0.25, 0.20),
		3, 0.55, 0.12, 1.25,
		"res://materials/slide_hazard.tres" if save_to_disk else ""
	)
	_mat_checkpoint = _make_mat(
		Color(0.25, 0.28, 0.32),
		Color(0.14, 0.16, 0.20),
		Color(0.08, 0.10, 0.12),
		Color(0.24, 0.88, 1.0),
		4, 0.40, 0.20, 1.5,
		"res://materials/checkpoint.tres" if save_to_disk else ""
	)
	_mat_finish = _make_mat(
		Color(0.32, 0.30, 0.24),
		Color(0.18, 0.17, 0.13),
		Color(0.10, 0.09, 0.07),
		Color(1.0, 0.82, 0.30),
		4, 0.35, 0.30, 2.0,
		"res://materials/finish.tres" if save_to_disk else ""
	)


func _make_mat(
	base_col: Color,
	grid_col: Color,
	major_col: Color,
	accent_col: Color,
	mode: int,
	rough: float,
	metal: float,
	emiss_boost: float,
	save_path: String = ""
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
		"THE PROVING GROUNDS\n[2] COURSE 1  |  [3] COURSE 2 (PERKS)  |  [4] COURSE 3 (COMBAT ARENAS)",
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


func _build_void_citadel_course() -> void:
	const TOTAL_CP := 2
	const CID := 1
	const CTITLE := "COURSE 1"
	const X0 := -260.0

	_add_box(Vector3(X0, -1.5, -121.0), Vector3(14.0, 3.0, 24.0), _mat_concrete)
	_add_checkpoint_arch(Vector3(X0, 0.0, -116.0), 13.0, 10.0, 0, TOTAL_CP, true, false, _mat_slide_hazard, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, 11.4, -115.0),
		"COURSE 1  //  3-STAGE VELOCITY GAUNTLET\nSTAGE 1: IRONMAN -> CP 1 -> STAGE 2: CRUCIBLE -> CP 2 -> STAGE 3: THE MONOLITH ABYSS",
		0.0, 34
	)

	_add_sign(
		Vector3(X0, 4.2, -127.0),
		"CHAPTER 1 // VELOCITY THRESHOLD\nSlide the 25Â° Chute -> Slide / Jump / Slide -> Hold 24+ m/s across two 19M Chasms -> Wall-Skim!",
		0.0, 22
	)
	_add_ramp_flush(Vector3(X0, 0.0, -133.0), Vector3(X0, -16.0, -167.0), 11.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X0 - 6.58, -4.0, -150.0), Vector3(2.0, 22.0, 36.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 6.58, -4.0, -150.0), Vector3(2.0, 22.0, 36.0), _mat_dark_concrete)

	_add_box(Vector3(X0, -17.5, -192.5), Vector3(11.0, 3.0, 51.0), _mat_concrete)
	_add_slide_gate(Vector3(X0, -16.0, -176.0), 10.6, 1.34)
	_add_box(Vector3(X0, -15.42, -192.0), Vector3(10.6, 1.15, 0.9), _mat_light_concrete)
	_add_slide_gate(Vector3(X0, -16.0, -208.0), 10.6, 1.34)

	const DZ := -26.0

	_add_box(Vector3(X0, -19.0, -218.0 + DZ), Vector3(8.5, 3.0, 14.0), _mat_light_concrete)
	_add_sign(Vector3(X0, -13.5, -211.5 + DZ), "19M SPEED CHECK -> BOUNCE!", 0.0, 22)

	_add_box(Vector3(X0, -20.5, -252.0 + DZ), Vector3(9.5, 3.0, 14.0), _mat_concrete)

	_add_box(Vector3(X0 - 5.2, -16.0, -271.0 + DZ), Vector3(1.4, 8.0, 20.0), _mat_wallrun)
	_add_box(Vector3(X0 + 5.2, -15.6, -290.0 + DZ), Vector3(1.4, 8.0, 20.0), _mat_wallrun)
	_add_box(Vector3(X0 - 5.2, -15.2, -309.0 + DZ), Vector3(1.4, 8.0, 20.0), _mat_wallrun)

	_add_box(Vector3(X0, -20.5, -345.0 + DZ), Vector3(12.0, 3.0, 26.0), _mat_concrete)

	_add_sign(
		Vector3(X0, -14.8, -352.0 + DZ),
		"CHAPTER 2 // UNDER-DAM DIVE & 90Â° TURN\nDive the chute at full speed -> Swing UNDER the Dam [RMB] -> Ride the 90Â° WEST Rail!",
		0.0, 22
	)
	_add_ramp_flush(Vector3(X0, -19.0, -358.0 + DZ), Vector3(X0, -26.5, -374.0 + DZ), 11.0, 2.0, _mat_light_concrete)
	_add_box(Vector3(X0 - 6.58, -20.5, -366.0 + DZ), Vector3(2.0, 12.0, 18.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 6.58, -20.5, -366.0 + DZ), Vector3(2.0, 12.0, 18.0), _mat_dark_concrete)

	_add_box(Vector3(X0, -9.5, -392.0 + DZ), Vector3(26.0, 25.0, 2.6), _mat_dark_concrete)
	_add_box(Vector3(X0, -22.42, -392.0 + DZ), Vector3(26.2, 0.8, 2.8), _mat_slide_hazard)
	_add_sign(Vector3(X0, -17.5, -390.4 + DZ), "SWING UNDERNEATH [RMB]!", 0.0, 26)
	_add_grapple_anchor(Vector3(X0, -23.0, -392.0 + DZ), 1.35)

	_add_box(Vector3(X0, -30.0, -416.0 + DZ), Vector3(11.0, 3.0, 16.0), _mat_light_concrete)
	_add_box(Vector3(X0, -19.0, -459.0 + DZ), Vector3(36.0, 34.0, 4.0), _mat_dark_concrete)

	_add_grind_rail([
		Vector3(X0, -27.4, -425.0 + DZ),
		Vector3(X0, -27.4, -438.0 + DZ),
		Vector3(X0 - 10.0, -27.4, -446.0 + DZ),
		Vector3(X0 - 34.0, -27.4, -446.0 + DZ),
	], Color(0.18, 0.94, 1.0))

	_add_box(Vector3(X0 - 44.0, -30.0, -446.0 + DZ), Vector3(18.0, 3.0, 12.0), _mat_concrete)
	_add_sign(
		Vector3(X0 - 50.0, -24.2, -446.0 + DZ),
		"PINBALL RICOCHET CANYON\nSwing [RMB] into the Left Wall -> Double Ricochet around the Baffles!",
		90.0, 22
	)

	_add_grapple_anchor(Vector3(X0 - 66.0, -16.5, -440.5 + DZ), 1.25)
	_add_box(Vector3(X0 - 72.0, -20.0, -434.0 + DZ), Vector3(17.0, 24.0, 2.2), _mat_wallrun, Vector3(0.0, -34.0, 0.0))
	_add_sign(Vector3(X0 - 72.0, -19.0, -436.8 + DZ), "RICOCHET ->", 146.0, 22)
	_add_box(Vector3(X0 - 81.0, -19.0, -453.5 + DZ), Vector3(4.0, 28.0, 16.0), _mat_dark_concrete)

	_add_grapple_anchor(Vector3(X0 - 96.0, -16.5, -453.5 + DZ), 1.25)
	_add_box(Vector3(X0 - 102.0, -20.0, -460.0 + DZ), Vector3(17.0, 24.0, 2.2), _mat_wallrun, Vector3(0.0, 34.0, 0.0))
	_add_sign(Vector3(X0 - 102.0, -19.0, -457.2 + DZ), "<- RICOCHET", 34.0, 22)
	_add_box(Vector3(X0 - 111.0, -19.0, -438.5 + DZ), Vector3(4.0, 28.0, 16.0), _mat_dark_concrete)

	_add_box(Vector3(X0 - 132.0, -30.5, -446.0 + DZ), Vector3(20.0, 3.0, 12.0), _mat_concrete)
	_add_sign(Vector3(X0 - 139.0, -26.0, -446.0 + DZ), "ORBIT PILLAR -> SWING 90Â° RIGHT (NORTH)!", 90.0, 22)

	_add_box(Vector3(X0 - 166.0, -18.0, -446.0 + DZ), Vector3(14.0, 36.0, 12.0), _mat_dark_concrete)
	_add_grapple_anchor(Vector3(X0 - 162.0, -17.0, -456.0 + DZ), 1.35)

	const X2 := -422.0
	_add_box(Vector3(X2, -31.0, -486.0 + DZ), Vector3(13.0, 3.0, 28.0), _mat_concrete)

	_add_sign(
		Vector3(X2, -25.2, -494.0 + DZ),
		"CHAPTER 3 // BROKEN RAILWAYS & SLAM-CHUTE\nRail-Jump an 18M mid-air gap -> Plunge & Ground Slam Mega-Ramp -> 23M Overdrive Leap!",
		0.0, 22
	)
	_add_bounce_pad(Vector3(X2, -29.5, -497.0 + DZ), Vector3(7.0, 0.06, 5.5), Vector3(0.0, 0.30, -0.95), 26.5, 0.88)

	_add_grind_rail([
		Vector3(X2, -28.3, -505.0 + DZ),
		Vector3(X2, -27.8, -526.0 + DZ),
		Vector3(X2 - 8.0, -27.4, -542.0 + DZ),
	], Color(0.18, 0.94, 1.0))

	_add_grind_rail([
		Vector3(X2 - 20.0, -27.6, -556.0 + DZ),
		Vector3(X2 - 32.0, -27.8, -572.0 + DZ),
		Vector3(X2 - 36.0, -28.0, -592.0 + DZ),
	], Color(0.18, 0.94, 1.0))

	const X3 := -458.0
	_add_box(Vector3(X3, -31.0, -601.0 + DZ), Vector3(10.0, 3.0, 14.0), _mat_light_concrete)
	_add_sign(Vector3(X3, -26.2, -606.0 + DZ), "PLUNGE RAIL OR GROUND SLAM [CTRL] INTO MEGA-RAMP!", 0.0, 22)

	_add_grind_rail([
		Vector3(X3, -29.0, -608.0 + DZ),
		Vector3(X3, -31.0, -615.0 + DZ),
		Vector3(X3, -38.0, -620.5 + DZ),
		Vector3(X3, -41.6, -624.0 + DZ),
	], Color(1.0, 0.64, 0.16))

	_add_ramp_flush(Vector3(X3, -42.0, -622.0 + DZ), Vector3(X3, -53.0, -648.0 + DZ), 12.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X3 - 7.08, -43.0, -635.0 + DZ), Vector3(2.0, 26.0, 28.0), _mat_dark_concrete)
	_add_box(Vector3(X3 + 7.08, -43.0, -635.0 + DZ), Vector3(2.0, 26.0, 28.0), _mat_dark_concrete)

	_add_box(Vector3(X3, -54.5, -654.0 + DZ), Vector3(11.0, 3.0, 12.0), _mat_concrete)
	_add_sign(Vector3(X3, -49.5, -658.5 + DZ), "23M OVERDRIVE LONG JUMP!", 0.0, 24)

	_add_box(Vector3(X3, -55.0, -696.5 + DZ), Vector3(12.0, 3.0, 27.0), _mat_concrete)

	_add_sign(
		Vector3(X3, -49.0, -703.0 + DZ),
		"FINAL CHAPTER // THE CITADEL CORE\nPad Launch -> Wall-Kick -> Twin Mid-Air Pendulum -> Corkscrew Rail -> 24M Victory Leap!",
		0.0, 23
	)
	_add_bounce_pad(Vector3(X3, -53.5, -707.0 + DZ), Vector3(9.0, 0.06, 5.5), Vector3(0.0, 0.78, -0.62), 29.5, 0.78)

	_add_box(Vector3(X3 - 5.4, -43.0, -741.0 + DZ), Vector3(1.5, 9.5, 24.0), _mat_wallrun)
	_add_box(Vector3(X3 + 5.4, -42.0, -762.0 + DZ), Vector3(1.5, 9.5, 24.0), _mat_wallrun)

	_add_grapple_anchor(Vector3(X3, -30.5, -790.0 + DZ), 1.35)
	_add_grapple_anchor(Vector3(X3, -30.5, -824.0 + DZ), 1.35)

	_add_box(Vector3(X3, -44.5, -854.0 + DZ), Vector3(9.5, 3.0, 28.0), _mat_concrete)
	_add_slide_gate(Vector3(X3, -43.0, -854.0 + DZ), 9.0, 1.30)
	_add_bounce_pad(Vector3(X3, -43.0, -865.5 + DZ), Vector3(7.0, 0.06, 4.5), Vector3(0.0, 0.25, -0.97), 26.0, 0.90)

	_add_grind_rail([
		Vector3(X3, -42.2, -873.0 + DZ),
		Vector3(X3 + 10.0, -42.8, -888.0 + DZ),
		Vector3(X3 - 8.0, -43.5, -906.0 + DZ),
		Vector3(X3, -44.2, -925.0 + DZ),
	], Color(1.0, 0.30, 0.22))

	_add_sign(Vector3(X3, -39.5, -924.0 + DZ), "RAIL-JUMP [SPACE] -> 24M LEAP!", 0.0, 24)

	_add_box(Vector3(X3, -47.5, -977.0 + DZ), Vector3(26.0, 3.0, 56.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X3, -46.0, -962.0 + DZ), 18.0, 13.0, 1, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X3, -31.8, -961.0 + DZ),
		"CHECKPOINT 1 / 2\nACT II: THE VELOCITY CRUCIBLE â€” LOSE SPEED AND YOU FALL",
		0.0, 34
	)
	for cz in [-974.0, -988.0]:
		_add_box(Vector3(X3 - 11.5, -37.0, cz + DZ), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
		_add_box(Vector3(X3 + 11.5, -37.0, cz + DZ), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)

	_add_sign(
		Vector3(X3, -41.0, -1022.0),
		"CHAPTER 5 // SPEED-LOCK SLALOM & 4-WALL CAP GAUNTLET\nSlide Chute -> Weave the Pillar -> 20M Speed Check -> 4 Ascending Walls -> Ground Slam under the Dam!",
		0.0, 22
	)
	_add_ramp_flush(Vector3(X3, -46.0, -1031.0), Vector3(X3, -62.0, -1065.0), 12.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X3 - 7.12, -50.0, -1048.0), Vector3(2.0, 24.0, 36.0), _mat_dark_concrete)
	_add_box(Vector3(X3 + 7.12, -50.0, -1048.0), Vector3(2.0, 24.0, 36.0), _mat_dark_concrete)

	_add_box(Vector3(X3, -63.5, -1085.0), Vector3(12.0, 3.0, 40.0), _mat_concrete)
	_add_slide_gate(Vector3(X3, -62.0, -1072.0), 11.2, 1.34)
	_add_box(Vector3(X3, -57.5, -1084.0), Vector3(2.4, 9.0, 2.4), _mat_dark_concrete)
	_add_slide_gate(Vector3(X3, -62.0, -1096.0), 11.2, 1.34)

	_add_box(Vector3(X3, -65.0, -1130.0), Vector3(9.5, 3.0, 10.0), _mat_light_concrete)
	_add_sign(Vector3(X3, -59.5, -1124.5), "20M SPEED CHECK -> 4-WALL CLIMB!", 0.0, 22)

	_add_box(Vector3(X3 - 5.4, -58.5, -1148.0), Vector3(1.4, 8.5, 20.0), _mat_wallrun)
	_add_box(Vector3(X3 + 5.4, -57.3, -1167.0), Vector3(1.4, 8.5, 20.0), _mat_wallrun)
	_add_box(Vector3(X3 - 5.4, -56.1, -1186.0), Vector3(1.4, 8.5, 20.0), _mat_wallrun)
	_add_box(Vector3(X3 + 5.4, -54.9, -1205.0), Vector3(1.4, 8.5, 20.0), _mat_wallrun)

	_add_ramp_flush(Vector3(X3, -59.5, -1216.0), Vector3(X3, -64.5, -1232.0), 12.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X3, -66.0, -1240.0), Vector3(12.0, 3.0, 16.0), _mat_concrete)
	_add_box(Vector3(X3, -49.0, -1234.0), Vector3(24.0, 28.0, 3.0), _mat_dark_concrete)
	_add_box(Vector3(X3, -62.72, -1234.0), Vector3(13.0, 0.8, 3.2), _mat_slide_hazard)
	_add_sign(Vector3(X3, -55.0, -1232.2), "GROUND SLAM [CTRL] -> SLIDE DAM SLOT!", 0.0, 24)

	_add_sign(
		Vector3(X3, -59.5, -1246.0),
		"CHAPTER 6 // BROKEN S-RAILS & 90Â° RICOCHET CANYON\nPlunge Rail -> 18M Rail-Jump -> [RMB] Tether + 45Â° Wall Ricochet 90Â° WEST -> Pinball Baffles!",
		0.0, 22
	)
	_add_grind_rail([
		Vector3(X3, -63.2, -1252.0),
		Vector3(X3 + 6.0, -67.5, -1268.0),
		Vector3(X3 + 10.0, -71.0, -1286.0),
	], Color(1.0, 0.64, 0.16))

	_add_grind_rail([
		Vector3(X3 + 2.0, -70.6, -1302.0),
		Vector3(X3 - 6.0, -70.8, -1322.0),
		Vector3(X3 - 4.0, -71.0, -1342.0),
	], Color(0.18, 0.94, 1.0))

	_add_box(Vector3(X3 - 6.0, -58.0, -1382.0), Vector3(34.0, 34.0, 3.0), _mat_dark_concrete)
	_add_grapple_anchor(Vector3(X3 - 14.0, -56.5, -1362.0), 1.4)
	_add_box(Vector3(X3 - 12.0, -62.0, -1373.0), Vector3(20.0, 24.0, 2.2), _mat_wallrun, Vector3(0.0, -42.0, 0.0))
	_add_sign(Vector3(X3 - 12.0, -62.0, -1370.2), "<- 90Â° RICOCHET WEST [RMB]", -42.0, 23)

	_add_box(Vector3(X3 - 42.0, -73.5, -1366.0), Vector3(16.0, 3.0, 13.0), _mat_light_concrete)
	_add_sign(Vector3(X3 - 47.0, -68.0, -1366.0), "BOUNCE -> DOUBLE PINBALL RICOCHET!", 90.0, 22)

	_add_grapple_anchor(Vector3(X3 - 70.0, -58.0, -1361.0), 1.3)
	_add_box(Vector3(X3 - 76.0, -63.0, -1353.0), Vector3(17.0, 24.0, 2.2), _mat_wallrun, Vector3(0.0, -34.0, 0.0))
	_add_box(Vector3(X3 - 85.0, -62.0, -1375.5), Vector3(4.0, 28.0, 16.0), _mat_dark_concrete)

	_add_grapple_anchor(Vector3(X3 - 104.0, -58.0, -1371.0), 1.3)
	_add_box(Vector3(X3 - 110.0, -63.0, -1379.0), Vector3(17.0, 24.0, 2.2), _mat_wallrun, Vector3(0.0, 34.0, 0.0))
	_add_box(Vector3(X3 - 119.0, -62.0, -1356.5), Vector3(4.0, 28.0, 16.0), _mat_dark_concrete)

	const X4 := X3 - 150.0
	_add_box(Vector3(X4 + 4.0, -74.5, -1366.0), Vector3(28.0, 3.0, 20.0), _mat_concrete)
	_add_sign(
		Vector3(X4, -67.5, -1371.0),
		"CHAPTER 7 // DOUBLE-DROP SLAM FURNACE\nPad Launch -> High Wall-Kicks -> SKY GROUND SLAM [CTRL] onto Mega-Chute -> 24M & 21M Chasms!",
		0.0, 22
	)
	_add_bounce_pad(Vector3(X4, -73.0, -1373.5), Vector3(9.0, 0.06, 5.5), Vector3(0.0, 0.78, -0.62), 29.0, 0.80)

	_add_box(Vector3(X4 + 5.5, -61.5, -1404.0), Vector3(1.5, 10.0, 24.0), _mat_wallrun)
	_add_box(Vector3(X4 - 5.5, -59.5, -1426.0), Vector3(1.5, 10.0, 24.0), _mat_wallrun)
	_add_sign(Vector3(X4, -61.0, -1442.0), "HOLD [CTRL] GROUND SLAM INTO MEGA-CHUTE!", 0.0, 25)

	_add_ramp_flush(Vector3(X4, -68.0, -1444.0), Vector3(X4, -84.0, -1488.0), 13.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X4 - 7.62, -71.0, -1466.0), Vector3(2.0, 28.0, 46.0), _mat_dark_concrete)
	_add_box(Vector3(X4 + 7.62, -71.0, -1466.0), Vector3(2.0, 28.0, 46.0), _mat_dark_concrete)

	_add_box(Vector3(X4, -85.5, -1495.0), Vector3(13.0, 3.0, 14.0), _mat_concrete)
	_add_slide_gate(Vector3(X4, -84.0, -1494.0), 12.0, 1.34)
	_add_sign(Vector3(X4, -79.2, -1501.0), "24M OVERDRIVE CHASM -> BOUNCE -> 21M!", 0.0, 23)

	_add_box(Vector3(X4, -87.0, -1533.0), Vector3(9.5, 3.0, 14.0), _mat_light_concrete)

	_add_box(Vector3(X4, -88.0, -1574.0), Vector3(13.0, 3.0, 26.0), _mat_concrete)
	_add_sign(
		Vector3(X4, -81.5, -1579.0),
		"CHAPTER 8 // THE VELOCITY CRUCIBLE FINALE\nPad Launch -> Spiral Rail -> Twin Sky Wall-Kicks -> Double Mid-Air Tether -> Checkpoint 2!",
		0.0, 22
	)
	_add_bounce_pad(Vector3(X4, -86.5, -1584.0), Vector3(9.0, 0.06, 5.5), Vector3(0.0, 0.54, -0.84), 26.5, 0.86)

	_add_grind_rail([
		Vector3(X4, -80.8, -1594.0),
		Vector3(X4 + 9.0, -79.8, -1610.0),
		Vector3(X4 - 9.0, -79.0, -1626.0),
		Vector3(X4, -78.2, -1640.0),
	], Color(1.0, 0.30, 0.22))

	_add_box(Vector3(X4 - 5.4, -74.5, -1657.0), Vector3(1.5, 9.5, 22.0), _mat_wallrun)
	_add_box(Vector3(X4 + 5.4, -73.5, -1678.0), Vector3(1.5, 9.5, 22.0), _mat_wallrun)

	_add_grapple_anchor(Vector3(X4, -62.5, -1714.0), 1.4)
	_add_grapple_anchor(Vector3(X4, -61.5, -1750.0), 1.5)

	_add_box(Vector3(X4, -77.5, -1802.0), Vector3(28.0, 3.0, 56.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X4, -76.0, -1788.0), 18.0, 13.0, 2, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X4, -61.8, -1787.0),
		"CHECKPOINT 2 / 2\nACT III: THE MONOLITH ABYSS â€” EXTREME SPEED & SPLIT-SECOND REACTIONS",
		0.0, 34
	)
	for cz in [-1800.0, -1814.0]:
		_add_box(Vector3(X4 - 12.0, -67.0, cz), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
		_add_box(Vector3(X4 + 12.0, -67.0, cz), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)

	_add_sign(
		Vector3(X4, -70.8, -1822.0),
		"CHAPTER 9 // THE COLONNADE SLIDE LABYRINTH\nSlide the 26Â° Chute -> Carve through 6 Spaced Column Layers in the 136M Sloped Tunnel -> Split Sky-Bridges!",
		0.0, 22
	)
	_add_ramp_flush(Vector3(X4, -76.0, -1830.0), Vector3(X4, -96.0, -1874.0), 16.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X4 - 9.12, -81.0, -1852.0), Vector3(2.0, 28.0, 46.0), _mat_dark_concrete)
	_add_box(Vector3(X4 + 9.12, -81.0, -1852.0), Vector3(2.0, 28.0, 46.0), _mat_dark_concrete)

	_add_ramp_flush(Vector3(X4, -96.0, -1874.0), Vector3(X4, -118.0, -2010.0), 16.0, 2.4, _mat_concrete)
	_add_ramp_flush(Vector3(X4, -94.54, -1876.0), Vector3(X4, -116.54, -2008.0), 16.2, 2.4, _mat_slide_hazard, true)
	_add_box(Vector3(X4, -78.5, -1875.5), Vector3(21.0, 32.0, 3.0), _mat_dark_concrete)
	_add_box(Vector3(X4 - 9.10, -104.0, -1942.0), Vector3(2.0, 38.0, 138.0), _mat_dark_concrete)
	_add_box(Vector3(X4 + 9.10, -104.0, -1942.0), Vector3(2.0, 38.0, 138.0), _mat_dark_concrete)

	var col_pitch := -rad_to_deg(atan2(22.0, 136.0))
	var col_specs := [
		[-5.6, 4.8, -1886.0],
		[5.6, 4.8, -1886.0],
		[0.0, 5.8, -1907.0],
		[-5.6, 4.8, -1928.0],
		[5.6, 4.8, -1928.0],
		[0.0, 6.0, -1949.0],
		[-5.6, 5.0, -1970.0],
		[5.6, 5.0, -1970.0],
		[0.0, 6.0, -1991.0],
	]
	for cs in col_specs:
		var cz_val: float = cs[2]
		var t_col := (-cz_val - 1874.0) / 136.0
		var fy := lerpf(-96.0, -118.0, t_col)
		_add_box(Vector3(X4 + float(cs[0]), fy + 0.72, cz_val), Vector3(float(cs[1]), 1.38, 2.2), _mat_dark_concrete, Vector3(col_pitch, 0.0, 0.0))

	_add_box(Vector3(X4 - 5.2, -120.0, -2019.0), Vector3(3.8, 3.0, 18.0), _mat_light_concrete)
	_add_box(Vector3(X4 + 5.2, -120.0, -2017.0), Vector3(3.8, 3.0, 14.0), _mat_light_concrete)
	_add_box(Vector3(X4, -114.5, -2037.0), Vector3(1.4, 9.0, 18.0), _mat_wallrun)
	_add_box(Vector3(X4 + 5.2, -120.7, -2046.0), Vector3(3.8, 3.0, 16.0), _mat_light_concrete)
	_add_box(Vector3(X4 - 5.2, -120.7, -2052.0), Vector3(3.8, 3.0, 16.0), _mat_light_concrete)

	_add_box(Vector3(X4, -121.5, -2078.0), Vector3(14.0, 3.0, 24.0), _mat_concrete)
	_add_sign(
		Vector3(X4, -115.0, -2082.0),
		"CHAPTER 10 // LONG-RAIL LEFT / RIGHT GRAPPLE SWITCHYARD\nWhile grinding each 68M Rail, look LEFT then RIGHT and [RMB] Grapple around each Blockade!",
		0.0, 21
	)
	_add_bounce_pad(Vector3(X4, -120.0, -2087.0), Vector3(8.5, 0.06, 5.0), Vector3(0.0, 0.25, -0.97), 23.0, 0.88)

	_add_grind_rail([
		Vector3(X4, -118.8, -2094.0),
		Vector3(X4, -118.8, -2128.0),
		Vector3(X4, -118.8, -2162.0),
	], Color(0.18, 0.94, 1.0))
	_add_box(Vector3(X4, -112.0, -2166.0), Vector3(14.0, 22.0, 3.0), _mat_dark_concrete)
	_add_box(Vector3(X4, -117.0, -2164.4), Vector3(14.2, 2.2, 0.4), _mat_slide_hazard)
	_add_sign(Vector3(X4, -113.5, -2164.0), "<- LOOK LEFT & GRAPPLE [RMB]!", 0.0, 24)
	_add_grapple_anchor(Vector3(X4 - 16.0, -108.0, -2156.0), 1.5)

	_add_grind_rail([
		Vector3(X4 - 20.0, -118.8, -2172.0),
		Vector3(X4 - 20.0, -119.7, -2206.0),
		Vector3(X4 - 20.0, -120.6, -2240.0),
	], Color(0.18, 0.94, 1.0))
	_add_box(Vector3(X4 - 20.0, -113.5, -2244.0), Vector3(14.0, 22.0, 3.0), _mat_dark_concrete)
	_add_box(Vector3(X4 - 20.0, -118.5, -2242.4), Vector3(14.2, 2.2, 0.4), _mat_slide_hazard)
	_add_sign(Vector3(X4 - 20.0, -115.0, -2242.0), "LOOK RIGHT & GRAPPLE [RMB] ->", 0.0, 24)
	_add_grapple_anchor(Vector3(X4 - 2.0, -109.5, -2234.0), 1.5)

	_add_grind_rail([
		Vector3(X4, -120.4, -2250.0),
		Vector3(X4, -122.5, -2281.0),
		Vector3(X4, -125.0, -2312.0),
	], Color(1.0, 0.64, 0.16))

	_add_box(Vector3(X4, -127.5, -2328.0), Vector3(14.0, 3.0, 26.0), _mat_concrete)
	_add_sign(
		Vector3(X4, -121.0, -2333.0),
		"CHAPTER 11 // VERTICAL SLAM-TOWER & RAIL-SLALOM SKYWAY\nPad 1 -> Wall L -> Spire Pad 2 -> Wall R -> Apex [RMB] Swing EAST -> Sky-Slam Mega-Chute!",
		0.0, 21
	)
	_add_bounce_pad(Vector3(X4, -126.0, -2338.0), Vector3(9.0, 0.06, 5.5), Vector3(0.0, 0.84, -0.54), 29.0, 0.72)

	_add_box(Vector3(X4 - 5.4, -115.0, -2364.0), Vector3(1.5, 9.5, 22.0), _mat_wallrun)
	_add_box(Vector3(X4, -116.5, -2386.0), Vector3(11.0, 3.0, 14.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(X4, -115.0, -2390.0), Vector3(8.5, 0.06, 5.5), Vector3(0.0, 0.84, -0.54), 29.0, 0.72)

	_add_box(Vector3(X4 + 5.4, -104.0, -2414.0), Vector3(1.5, 9.5, 22.0), _mat_wallrun)

	_add_grapple_anchor(Vector3(X4 + 6.0, -90.0, -2438.0), 1.5)

	_add_box(Vector3(X4 + 28.0, -103.5, -2442.0), Vector3(28.0, 3.0, 18.0), _mat_light_concrete)
	_add_sign(
		Vector3(X4 + 36.0, -97.0, -2442.0),
		"SKY-DROP GROUND SLAM [CTRL] INTO MEGA-CHUTE -> RAIL-GRIND SLALOM SKYWAY!",
		-90.0, 22
	)

	_add_ramp_flush(Vector3(X4 + 52.0, -116.5, -2442.0), Vector3(X4 + 98.0, -134.5, -2442.0), 16.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X4 + 75.0, -120.5, -2451.12), Vector3(48.0, 30.0, 2.0), _mat_dark_concrete)
	_add_box(Vector3(X4 + 75.0, -120.5, -2432.88), Vector3(48.0, 30.0, 2.0), _mat_dark_concrete)

	_add_box(Vector3(X4 + 106.0, -136.0, -2442.0), Vector3(16.0, 3.0, 14.0), _mat_concrete)
	_add_sign(
		Vector3(X4 + 111.0, -129.8, -2442.0),
		"CHAPTER 12 // RAIL-GRIND SLALOM SKYWAY\nChain quick [SPACE] Rail-Jumps across staggered Slalom Rails + occasional [RMB] Grapple Swings!",
		-90.0, 21
	)
	_add_bounce_pad(Vector3(X4 + 111.5, -134.5, -2442.0), Vector3(5.5, 0.06, 9.0), Vector3(0.88, 0.47, 0.0), 24.0, 0.90)

	_add_grind_rail([
		Vector3(X4 + 122.0, -131.5, -2442.0),
		Vector3(X4 + 140.0, -131.0, -2448.0),
		Vector3(X4 + 158.0, -130.5, -2451.0),
	], Color(0.18, 0.94, 1.0))

	_add_grind_rail([
		Vector3(X4 + 174.0, -130.5, -2446.0),
		Vector3(X4 + 192.0, -130.2, -2438.0),
		Vector3(X4 + 210.0, -129.8, -2433.0),
	], Color(0.18, 0.94, 1.0))

	_add_grapple_anchor(Vector3(X4 + 230.0, -117.0, -2440.0), 1.5)
	_add_box(Vector3(X4 + 234.0, -125.0, -2427.0), Vector3(18.0, 18.0, 2.2), _mat_wallrun, Vector3(0.0, 22.0, 0.0))

	_add_grind_rail([
		Vector3(X4 + 246.0, -130.5, -2446.0),
		Vector3(X4 + 265.0, -130.0, -2453.0),
		Vector3(X4 + 284.0, -129.5, -2455.0),
	], Color(1.0, 0.64, 0.16))

	_add_grind_rail([
		Vector3(X4 + 300.0, -129.5, -2448.0),
		Vector3(X4 + 319.0, -128.8, -2440.0),
		Vector3(X4 + 338.0, -128.0, -2435.0),
	], Color(1.0, 0.64, 0.16))

	_add_grapple_anchor(Vector3(X4 + 358.0, -115.0, -2442.0), 1.5)

	_add_grind_rail([
		Vector3(X4 + 374.0, -127.5, -2442.0),
		Vector3(X4 + 398.0, -125.5, -2448.0),
		Vector3(X4 + 422.0, -123.5, -2442.0),
	], Color(1.0, 0.78, 0.18))
	_add_sign(Vector3(X4 + 420.0, -119.0, -2442.0), "RAIL-JUMP [SPACE] -> 22M VICTORY ABYSS!", -90.0, 23)

	_add_box(Vector3(X4 + 472.0, -126.0, -2442.0), Vector3(56.0, 3.0, 28.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X4 + 458.0, -124.5, -2442.0), 18.0, 13.0, 3, TOTAL_CP, false, true, _mat_finish, -90.0, CID, CTITLE)
	_add_sign(
		Vector3(X4 + 457.0, -110.3, -2442.0),
		"COURSE 1 CONQUERED\nABSOLUTE VELOCITY MASTER",
		-90.0, 40
	)
	for cx in [X4 + 470.0, X4 + 484.0]:
		_add_box(Vector3(cx, -115.5, -2430.5), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
		_add_box(Vector3(cx, -115.5, -2453.5), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
	_add_box(Vector3(X4 + 499.0, -114.5, -2442.0), Vector3(3.0, 22.0, 28.0), _mat_dark_concrete)


func _build_overclock_course_2() -> void:
	const TOTAL_CP := 3
	const CID := 2
	const CTITLE := "COURSE 2"
	const X0 := 260.0

	_add_box(Vector3(X0, -1.5, -121.0), Vector3(14.0, 3.0, 24.0), _mat_concrete)
	_add_checkpoint_arch(Vector3(X0, 0.0, -116.0), 13.0, 10.0, 0, TOTAL_CP, true, false, _mat_slide_hazard, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, 11.4, -115.0),
		"COURSE 2  //  2-SEGMENT QUANTUM VELOCITY GAUNTLET\nSEGMENT 1: THE OVERCLOCK CITADEL -> SEGMENT 2: THE QUANTUM MONOLITH ([SHIFT] PERK | [RMB] TETHER)",
		0.0, 31
	)

	_add_sign(
		Vector3(X0, 4.2, -127.0),
		"CHAPTER 1 // STEPPING-STONE CASCADE & OVERCAP ABYSS\nSlide the 26Â° Chute -> Chain Bounces across 3 Descending Megaliths -> Fire ACCELERATION [SHIFT] across 32M!",
		0.0, 21
	)
	_add_ramp_flush(Vector3(X0, 0.0, -133.0), Vector3(X0, -18.0, -171.0), 12.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X0 - 7.12, -5.0, -152.0), Vector3(2.0, 24.0, 40.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 7.12, -5.0, -152.0), Vector3(2.0, 24.0, 40.0), _mat_dark_concrete)

	_add_box(Vector3(X0, -19.5, -185.0), Vector3(12.0, 3.0, 28.0), _mat_concrete)
	_add_sign(Vector3(X0, -13.5, -196.0), "BOUNCE LEFT -> RIGHT -> CENTER!", 0.0, 23)

	_add_box(Vector3(X0 - 4.0, -21.5, -225.0), Vector3(11.0, 3.0, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 4.0, -23.5, -261.0), Vector3(11.0, 3.0, 18.0), _mat_light_concrete)

	_add_box(Vector3(X0, -25.5, -304.0), Vector3(13.0, 3.0, 32.0), _mat_concrete)
	_add_perk_pickup(Vector3(X0, -24.0, -306.0), 3, 2.5, 1.25)
	_add_sign(Vector3(X0, -18.5, -317.0), "FIRE ACCELERATION [SHIFT] -> 32M OVERCAP ABYSS!", 0.0, 24)

	_add_box(Vector3(X0 - 6.2, -21.5, -366.0), Vector3(1.5, 9.5, 28.0), _mat_wallrun)
	_add_box(Vector3(X0 + 6.2, -21.5, -366.0), Vector3(1.5, 9.5, 28.0), _mat_wallrun)
	_add_box(Vector3(X0, -28.0, -372.0), Vector3(13.0, 3.0, 40.0), _mat_concrete)

	_add_sign(
		Vector3(X0, -21.2, -382.0),
		"CHAPTER 2 // THE HELIX TOWER & GUILLOTINE SIDE-DASH\nRide the Descending Helix Rail around the Monolith -> Snag SIDE DASH -> [SHIFT] Slow-Mo + [D] 90Â° RIGHT!",
		0.0, 21
	)
	_add_bounce_pad(Vector3(X0, -26.5, -389.0), Vector3(8.5, 0.06, 5.5), Vector3(0.0, 0.25, -0.97), 24.0, 0.88)

	_add_box(Vector3(X0 + 14.0, -22.0, -440.0), Vector3(10.0, 44.0, 10.0), _mat_dark_concrete)
	_add_grind_rail([
		Vector3(X0, -25.2, -396.0),
		Vector3(X0 - 8.0, -27.2, -422.0),
		Vector3(X0 - 4.0, -29.8, -448.0),
		Vector3(X0 + 14.0, -32.2, -464.0),
		Vector3(X0 + 26.0, -34.2, -482.0),
		Vector3(X0 + 8.0, -35.8, -502.0),
		Vector3(X0, -36.5, -522.0),
	], Color(0.18, 0.94, 1.0))

	_add_box(Vector3(X0, -38.5, -544.0), Vector3(13.0, 3.0, 42.0), _mat_concrete)
	_add_perk_pickup(Vector3(X0, -37.0, -546.0), 1, 2.5, 1.25)

	_add_box(Vector3(X0, -26.0, -577.0), Vector3(24.0, 28.0, 4.0), _mat_dark_concrete)
	_add_box(Vector3(X0, -32.5, -574.8), Vector3(24.2, 2.8, 0.5), _mat_slide_hazard)
	_add_sign(Vector3(X0, -27.5, -574.4), "DEAD END!  [SHIFT] SIDE DASH -> [D] 90Â° RIGHT >>>", 0.0, 28)

	_add_box(Vector3(286.0, -32.5, -575.2), Vector3(26.0, 9.5, 1.5), _mat_wallrun)
	_add_box(Vector3(294.0, -39.0, -568.0), Vector3(44.0, 3.0, 14.0), _mat_light_concrete)
	_add_sign(
		Vector3(310.0, -32.8, -568.0),
		"CHAPTER 3 // AERIAL BOUNCE CASCADE & SKY-RING SWING\nChute -> Low Pad -> Wall-Ribbon -> Catapult Island -> [RMB] Tether 90Â° LEFT through the Sky-Ring!",
		-90.0, 21
	)

	_add_ramp_flush(Vector3(316.0, -37.5, -568.0), Vector3(344.0, -47.5, -568.0), 13.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(354.0, -49.0, -568.0), Vector3(20.0, 3.0, 13.0), _mat_concrete)
	_add_bounce_pad(Vector3(361.0, -47.5, -568.0), Vector3(5.5, 0.06, 9.0), Vector3(0.84, 0.54, 0.0), 26.5, 0.85)

	_add_box(Vector3(384.0, -40.5, -574.6), Vector3(26.0, 9.5, 1.5), _mat_wallrun)

	_add_box(Vector3(408.0, -47.5, -568.0), Vector3(20.0, 3.0, 14.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(414.0, -46.0, -568.0), Vector3(6.5, 0.06, 9.5), Vector3(0.68, 0.73, 0.0), 28.0, 0.78)
	_add_sign(Vector3(414.0, -40.8, -568.0), "CATAPULT -> [RMB] SWING 90Â° NORTH!", -90.0, 22)

	const X1 := 446.0
	_add_visual_box(Vector3(X1 - 12.0, -31.5, -578.0), Vector3(2.2, 22.0, 2.2), _mat_dark_concrete)
	_add_visual_box(Vector3(X1 + 12.0, -31.5, -578.0), Vector3(2.2, 22.0, 2.2), _mat_dark_concrete)
	_add_visual_box(Vector3(X1, -20.5, -578.0), Vector3(26.2, 2.2, 2.2), _mat_checkpoint)
	_add_grapple_anchor(Vector3(X1 - 2.0, -27.5, -578.0), 1.55)

	_add_box(Vector3(X1, -40.5, -621.0), Vector3(18.0, 3.0, 50.0), _mat_concrete)
	_add_slide_gate(Vector3(X1, -39.0, -618.0), 15.0, 1.34)
	_add_sign(
		Vector3(X1, -32.2, -628.0),
		"CHAPTER 4 // THE METEOR ANVIL (OPEN-AIR STOMP VAULT)\nFly out over the Floating Anvil -> [SHIFT] GREAT STOMP straight down -> Launch at full speed +10M to Checkpoint!",
		0.0, 21
	)
	_add_perk_pickup(Vector3(X1, -39.0, -636.0), 2, 2.5, 1.25)

	_add_box(Vector3(X1, -50.5, -674.0), Vector3(18.0, 3.0, 28.0), _mat_dark_concrete)
	_add_visual_box(Vector3(X1, -48.95, -674.0), Vector3(14.0, 0.10, 20.0), _mat_slide_hazard)
	_add_sign(Vector3(X1, -44.2, -686.0), "METEOR STOMP [SHIFT] HERE -> VAULT TO CHECKPOINT!", 0.0, 24)

	_add_box(Vector3(X1, -40.5, -732.0), Vector3(22.0, 3.0, 48.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X1, -39.0, -724.0), 16.0, 12.0, 1, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X1, -25.8, -723.0),
		"CHECKPOINT 1 / 3  //  SPLIT SKY-RAILS & MONOLITH NEEDLE\nPick High Cyan Rail OR Fast Orange Dive Rail -> Snag PULL GRAPPLE [SHIFT] -> Zip +14M up the Needle!",
		0.0, 27
	)

	_add_ramp_flush(Vector3(X1, -39.0, -756.0), Vector3(X1, -52.0, -788.0), 16.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X1 - 9.12, -43.0, -772.0), Vector3(2.0, 22.0, 34.0), _mat_dark_concrete)
	_add_box(Vector3(X1 + 9.12, -43.0, -772.0), Vector3(2.0, 22.0, 34.0), _mat_dark_concrete)

	_add_box(Vector3(X1, -53.5, -802.0), Vector3(16.0, 3.0, 28.0), _mat_concrete)
	_add_bounce_pad(Vector3(X1 - 5.2, -52.0, -812.0), Vector3(4.8, 0.06, 5.5), Vector3(-0.08, 0.45, -0.89), 24.5, 0.86)
	_add_bounce_pad(Vector3(X1 + 5.2, -52.0, -812.0), Vector3(4.8, 0.06, 5.5), Vector3(0.08, 0.25, -0.96), 25.0, 0.90)
	_add_sign(Vector3(X1, -46.8, -810.0), "LEFT: HIGH SKY RAIL   |   RIGHT: FAST PLUNGE RAIL", 0.0, 22)

	_add_grind_rail([
		Vector3(X1 - 6.0, -48.5, -822.0),
		Vector3(X1 - 14.0, -46.0, -856.0),
		Vector3(X1 - 6.0, -48.5, -890.0),
	], Color(0.18, 0.94, 1.0))

	_add_grind_rail([
		Vector3(X1 + 6.0, -50.8, -822.0),
		Vector3(X1 + 14.0, -54.5, -856.0),
		Vector3(X1 + 6.0, -50.8, -890.0),
	], Color(1.0, 0.64, 0.16))

	_add_box(Vector3(X1, -53.5, -914.0), Vector3(18.0, 3.0, 42.0), _mat_concrete)
	_add_perk_pickup(Vector3(X1, -52.0, -924.0), 0, 2.5, 1.25)
	_add_sign(Vector3(X1, -46.5, -932.0), "AIM HIGH -> PULL GRAPPLE [SHIFT] +14M UP TO THE NEEDLE!", 0.0, 24)

	_add_box(Vector3(X1, -52.0, -974.0), Vector3(16.0, 28.0, 6.0), _mat_dark_concrete)
	_add_box(Vector3(X1, -39.5, -988.0), Vector3(16.0, 3.0, 34.0), _mat_light_concrete)
	_add_grapple_anchor(Vector3(X1, -35.8, -970.5), 1.60)
	_add_sign(Vector3(X1, -31.8, -970.0), "PULL GRAPPLE [SHIFT] THROUGH HERE!", 0.0, 24)

	_add_sign(
		Vector3(X1, -32.2, -998.0),
		"CHAPTER 6 // THE KINETIC SKY-ELEVATOR & PORTAL SWING\nPlunge Ramp -> 2-Stage Kinetic Elevator Climb -> [RMB] Tether through the Sky-Portal!",
		0.0, 21
	)
	_add_ramp_flush(Vector3(X1, -38.0, -1005.0), Vector3(X1, -54.0, -1039.0), 14.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X1 - 8.12, -42.0, -1022.0), Vector3(2.0, 24.0, 36.0), _mat_dark_concrete)
	_add_box(Vector3(X1 + 8.12, -42.0, -1022.0), Vector3(2.0, 24.0, 36.0), _mat_dark_concrete)

	_add_box(Vector3(X1, -55.5, -1052.0), Vector3(15.0, 3.0, 26.0), _mat_concrete)
	_add_bounce_pad(Vector3(X1, -54.0, -1061.0), Vector3(10.0, 0.06, 6.0), Vector3(0.0, 0.84, -0.54), 29.5, 0.72)
	_add_sign(Vector3(X1, -48.5, -1061.0), "KINETIC ELEVATOR STAGE 1 ->", 0.0, 22)

	_add_box(Vector3(X1, -47.0, -1096.0), Vector3(16.0, 3.0, 30.0), _mat_light_concrete)
	_add_box(Vector3(X1 - 7.8, -41.5, -1096.0), Vector3(1.2, 8.0, 24.0), _mat_wallrun)
	_add_box(Vector3(X1 + 7.8, -41.5, -1096.0), Vector3(1.2, 8.0, 24.0), _mat_wallrun)
	_add_bounce_pad(Vector3(X1, -45.5, -1107.0), Vector3(10.0, 0.06, 6.0), Vector3(0.0, 0.84, -0.54), 29.5, 0.72)
	_add_sign(Vector3(X1, -40.0, -1107.0), "KINETIC ELEVATOR STAGE 2 ->", 0.0, 22)

	_add_box(Vector3(X1, -38.5, -1142.0), Vector3(16.0, 3.0, 30.0), _mat_concrete)
	_add_sign(Vector3(X1, -32.2, -1154.0), "PORTAL SWING [RMB] -> FINALE SPIRE!", 0.0, 23)

	_add_visual_box(Vector3(X1 - 11.0, -29.0, -1182.0), Vector3(2.2, 22.0, 2.2), _mat_dark_concrete)
	_add_visual_box(Vector3(X1 + 11.0, -29.0, -1182.0), Vector3(2.2, 22.0, 2.2), _mat_dark_concrete)
	_add_visual_box(Vector3(X1, -18.0, -1182.0), Vector3(24.2, 2.2, 2.2), _mat_finish)
	_add_grapple_anchor(Vector3(X1, -22.5, -1182.0), 1.55)

	_add_box(Vector3(X1, -37.5, -1220.0), Vector3(18.0, 3.0, 36.0), _mat_light_concrete)
	_add_sign(
		Vector3(X1, -30.5, -1212.0),
		"CHAPTER 7 // THE OVERCLOCK SYMPHONY FINALE\nCOLLECT BOTH PERKS -> 34M OVERCAP ABYSS -> 90Â° LEFT SIDE DASH [A] -> GOLDEN VICTORY RAIL!",
		0.0, 21
	)
	_add_perk_pickup(Vector3(X1, -36.0, -1216.0), 3, 2.5, 1.25)
	_add_perk_pickup(Vector3(X1, -36.0, -1228.0), 1, 2.5, 1.25)

	_add_ramp_flush(Vector3(X1, -36.0, -1238.0), Vector3(X1, -54.0, -1276.0), 14.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X1 - 8.12, -41.0, -1257.0), Vector3(2.0, 26.0, 40.0), _mat_dark_concrete)
	_add_box(Vector3(X1 + 8.12, -41.0, -1257.0), Vector3(2.0, 26.0, 40.0), _mat_dark_concrete)

	_add_box(Vector3(X1, -55.5, -1288.0), Vector3(14.0, 3.0, 24.0), _mat_concrete)
	_add_sign(Vector3(X1, -49.2, -1297.0), "FIRE ACCELERATION [SHIFT] -> 34M OVERCAP ABYSS!", 0.0, 24)

	_add_box(Vector3(X1, -57.5, -1348.0), Vector3(15.0, 3.0, 28.0), _mat_concrete)
	_add_box(Vector3(X1, -45.0, -1373.0), Vector3(26.0, 28.0, 4.0), _mat_dark_concrete)
	_add_box(Vector3(X1, -51.5, -1370.8), Vector3(26.2, 2.8, 0.5), _mat_slide_hazard)
	_add_sign(Vector3(X1, -46.5, -1370.4), "<<< FIRE SIDE DASH [SHIFT] -> [A] 90Â° LEFT (WEST)!", 0.0, 27)

	_add_box(Vector3(418.0, -51.5, -1371.6), Vector3(26.0, 9.5, 1.5), _mat_wallrun)
	_add_box(Vector3(412.0, -58.0, -1364.0), Vector3(42.0, 3.0, 14.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(394.0, -56.5, -1364.0), Vector3(5.5, 0.06, 9.5), Vector3(-0.90, 0.44, 0.0), 25.0, 0.90)

	_add_grind_rail([
		Vector3(382.0, -54.2, -1364.0),
		Vector3(358.0, -53.2, -1371.0),
		Vector3(334.0, -52.2, -1357.0),
		Vector3(310.0, -51.2, -1364.0),
	], Color(1.0, 0.78, 0.18))
	_add_sign(Vector3(312.0, -46.5, -1364.0), "RAIL-JUMP [SPACE] -> 20M VICTORY LEAP!", 90.0, 23)

	_add_box(Vector3(253.0, -54.0, -1364.0), Vector3(74.0, 3.0, 26.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(276.0, -52.5, -1364.0), 18.0, 13.0, 2, TOTAL_CP, false, false, _mat_checkpoint, 90.0, CID, CTITLE)
	_add_sign(
		Vector3(277.0, -38.3, -1364.0),
		"CHECKPOINT 2 / 3  //  SEGMENT 2: THE QUANTUM MONOLITH\nNEW PERKS UNLEASHED: SPATIAL ECHO, RICOCHET, CONVERTER, CONJURE & REPULSION!",
		90.0, 32
	)
	for cx in [262.0, 250.0]:
		_add_box(Vector3(cx, -43.5, -1352.5), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
		_add_box(Vector3(cx, -43.5, -1375.5), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)

	_add_sign(
		Vector3(234.0, -45.5, -1364.0),
		"CHAPTER 8 // THE CHRONO WELL (SPATIAL ECHO)\nGrab SPATIAL ECHO -> Dive into the Open Pit (hold [CTRL] Slam for 45 m/s!) -> [SHIFT] Snap BACK TO THE LIP & Soar 24M!",
		90.0, 21
	)
	_add_perk_pickup(Vector3(226.0, -52.5, -1364.0), 6, 2.5, 1.25)

	for sx in [212.0, 196.0]:
		_add_visual_box(Vector3(sx, -72.0, -1351.0), Vector3(2.4, 38.0, 2.4), _mat_checkpoint)
		_add_visual_box(Vector3(sx, -72.0, -1377.0), Vector3(2.4, 38.0, 2.4), _mat_checkpoint)
	_add_sign(Vector3(204.0, -64.0, -1364.0), "DROP & HARVEST SPEED -> [SHIFT] SPATIAL ECHO BACK UP!", 90.0, 24)

	const X3 := 140.0
	_add_box(Vector3(163.0, -56.0, -1364.0), Vector3(60.0, 3.0, 22.0), _mat_concrete)
	_add_speed_arrestor(Vector3(166.0, -54.5, -1364.0), Vector3(6.0, 20.0, 22.0), 20.0, 30.0)
	_add_sign(Vector3(166.0, -43.0, -1364.0), "KINETIC ARRESTOR FIELD\nScales Speed -> 20-30 m/s Flow", 90.0, 23)
	_add_box(Vector3(131.0, -40.0, -1364.0), Vector3(2.8, 30.0, 24.0), _mat_dark_concrete)
	_add_visual_box(Vector3(132.45, -48.5, -1364.0), Vector3(0.12, 2.2, 20.0), _mat_slide_hazard)
	_add_sign(Vector3(132.8, -45.5, -1364.0), "TURN RIGHT -> NORTH RAIL", 90.0, 24)
	_add_grind_rail([
		Vector3(146.0, -53.2, -1364.0),
		Vector3(X3, -52.2, -1376.0),
		Vector3(X3, -51.2, -1404.0),
	], Color(0.18, 0.94, 1.0))

	_add_box(Vector3(X3, -54.0, -1424.0), Vector3(16.0, 3.0, 36.0), _mat_concrete)
	_add_sign(
		Vector3(X3, -47.2, -1432.0),
		"CHAPTER 9 // THE PINBALL SLINGSHOT (KINETIC RICOCHET & SKY-ZIP)\nSlide Chute -> Arm KINETIC RICOCHET [SHIFT] -> Bank 118% EAST -> Ride Corner Rail OR PULL-ZIP [SHIFT] Over the Chasm!",
		0.0, 21
	)
	_add_ramp_flush(Vector3(X3, -52.5, -1442.0), Vector3(X3, -66.5, -1474.0), 14.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X3 - 8.12, -56.0, -1458.0), Vector3(2.0, 22.0, 34.0), _mat_dark_concrete)
	_add_box(Vector3(X3 + 8.12, -56.0, -1458.0), Vector3(2.0, 22.0, 34.0), _mat_dark_concrete)

	_add_box(Vector3(X3, -68.0, -1496.0), Vector3(16.0, 3.0, 44.0), _mat_concrete)
	_add_perk_pickup(Vector3(X3, -66.5, -1494.0), 7, 2.5, 1.25)
	_add_bounce_pad(Vector3(X3, -66.5, -1513.0), Vector3(11.0, 0.06, 5.5), Vector3(0.0, 0.22, -0.97), 26.0, 0.92)
	_add_sign(Vector3(X3, -60.5, -1511.0), "ARM KINETIC RICOCHET [SHIFT] -> BANK 45° WALL EAST!", 0.0, 24)

	_add_box(Vector3(X3, -55.0, -1536.0), Vector3(34.0, 28.0, 3.0), _mat_wallrun, Vector3(0.0, 45.0, 0.0))
	_add_sign(Vector3(X3 + 3.0, -56.0, -1532.5), "118% BANK SHOT EAST ->", 45.0, 26)

	_add_box(Vector3(188.0, -68.0, -1536.0), Vector3(64.0, 3.0, 26.0), _mat_light_concrete)
	_add_sign(
		Vector3(190.0, -61.0, -1536.0),
		"LOW LINE: SWEEP THE 90° CORNER RAIL   |   HIGH LINE: PULL GRAPPLE [SHIFT] SKY-SKIP NORTH!",
		-90.0, 21
	)
	_add_perk_pickup(Vector3(204.0, -66.5, -1536.0), 0, 2.5, 1.25)

	const X4 := 248.0
	_add_grind_rail([
		Vector3(220.0, -65.5, -1536.0),
		Vector3(244.0, -65.2, -1542.0),
		Vector3(X4, -66.5, -1562.0),
		Vector3(X4, -69.5, -1582.0),
	], Color(0.18, 0.94, 1.0))
	_add_grapple_anchor(Vector3(X4, -52.0, -1564.0), 1.65)
	_add_sign(Vector3(X4, -47.5, -1564.0), "PULL GRAPPLE [SHIFT] SKY-SKIP!", -45.0, 23)

	_add_box(Vector3(X4, -73.0, -1590.0), Vector3(32.0, 3.0, 64.0), _mat_concrete)
	_add_sign(
		Vector3(X4, -66.0, -1610.0),
		"CHAPTER 10 // THE SKYSCRAPER SYPHON (ACCELERATION + VELOCITY CONVERTER)\nDrop the Chute -> Fire ACCELERATION [SHIFT] -> Cash 45 m/s into VELOCITY CONVERTER [SHIFT] to Vault +20M Cliff!",
		0.0, 21
	)
	_add_ramp_flush(Vector3(X4, -71.5, -1622.0), Vector3(X4, -84.5, -1660.0), 14.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X4 - 8.12, -72.0, -1641.0), Vector3(2.0, 26.0, 40.0), _mat_dark_concrete)
	_add_box(Vector3(X4 + 8.12, -72.0, -1641.0), Vector3(2.0, 26.0, 40.0), _mat_dark_concrete)

	_add_box(Vector3(X4, -86.0, -1692.0), Vector3(14.0, 3.0, 64.0), _mat_concrete)
	_add_slide_gate(Vector3(X4, -84.5, -1672.0), 13.0, 1.34)
	_add_perk_pickup(Vector3(X4, -84.5, -1688.0), 3, 2.5, 1.25)
	_add_perk_pickup(Vector3(X4, -84.5, -1708.0), 5, 2.5, 1.25)
	_add_sign(Vector3(X4, -77.5, -1721.0), "ACCEL -> VELOCITY CONVERTER [SHIFT] -> +25M SKY LAUNCH!", 0.0, 24)

	_add_box(Vector3(X4, -76.5, -1742.0), Vector3(22.0, 22.0, 8.0), _mat_dark_concrete)
	_add_visual_box(Vector3(X4, -65.5, -1737.98), Vector3(22.0, 1.4, 0.06), _mat_finish)
	_add_box(Vector3(X4, -66.0, -1766.0), Vector3(22.0, 3.0, 56.0), _mat_light_concrete)

	_add_sign(
		Vector3(X4, -58.5, -1784.0),
		"CHAPTER 11 // SKY-RAIL DESCENT & THE SKY-FORGE ABYSS (CONJURE + GREAT STOMP)\nRail-Jump West -> Grab CONCRETE CONJURE + GREAT STOMP -> Spawn a Mid-Air Slab & Stomp off it +14M to CP 3!",
		0.0, 21
	)
	_add_bounce_pad(Vector3(X4, -64.5, -1791.0), Vector3(9.0, 0.06, 5.5), Vector3(-0.18, 0.30, -0.94), 24.5, 0.88)

	_add_grind_rail([
		Vector3(X4, -63.0, -1800.0),
		Vector3(228.0, -63.5, -1832.0),
		Vector3(204.0, -64.0, -1862.0),
	], Color(0.18, 0.94, 1.0))

	_add_grind_rail([
		Vector3(188.0, -64.2, -1878.0),
		Vector3(164.0, -64.5, -1904.0),
		Vector3(144.0, -64.8, -1932.0),
	], Color(1.0, 0.64, 0.16))

	_add_box(Vector3(X3, -66.5, -1956.0), Vector3(16.0, 3.0, 42.0), _mat_concrete)
	_add_perk_pickup(Vector3(X3, -65.0, -1956.0), 8, 2.5, 1.25)
	_add_perk_pickup(Vector3(X3, -65.0, -1968.0), 2, 2.5, 1.25)
	_add_sign(Vector3(X3, -58.5, -1974.0), "LEAP INTO VOID -> [SHIFT] CONJURE SLAB -> [SHIFT] GREAT STOMP!", 0.0, 24)

	_add_box(Vector3(X3, -57.5, -2055.0), Vector3(22.0, 3.0, 60.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X3, -56.0, -2045.0), 16.0, 12.0, 3, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X3, -42.8, -2044.0),
		"CHECKPOINT 3 / 3  //  CHAPTER 12: THE RECOIL CANYON (REPULSION BLAST)\nPure Wall-Run & Tether -> Aim DOWN-BACK & Fire REPULSION BLAST [SHIFT] to Rocket-Jump & 180Â° Jet-Boost!",
		0.0, 27
	)

	_add_ramp_flush(Vector3(X3, -56.0, -2085.0), Vector3(X3, -68.0, -2115.0), 14.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X3 - 8.12, -59.5, -2100.0), Vector3(2.0, 20.0, 32.0), _mat_dark_concrete)
	_add_box(Vector3(X3 + 8.12, -59.5, -2100.0), Vector3(2.0, 20.0, 32.0), _mat_dark_concrete)

	_add_box(Vector3(X3, -69.5, -2129.0), Vector3(14.0, 3.0, 28.0), _mat_concrete)
	_add_box(Vector3(X3 - 6.2, -63.0, -2162.0), Vector3(1.5, 9.5, 22.0), _mat_wallrun)
	_add_box(Vector3(X3 + 6.2, -63.0, -2186.0), Vector3(1.5, 9.5, 22.0), _mat_wallrun)
	_add_grapple_anchor(Vector3(X3, -53.5, -2216.0), 1.55)

	_add_box(Vector3(X3, -69.5, -2260.0), Vector3(16.0, 3.0, 44.0), _mat_concrete)
	_add_perk_pickup(Vector3(X3, -68.0, -2268.0), 4, 2.5, 1.25)
	_add_sign(Vector3(X3, -61.8, -2279.0), "LEAP -> LOOK DOWN-BACK -> [SHIFT] REPULSION ROCKET-JUMP +9M!", 0.0, 23)

	_add_box(Vector3(X3, -61.0, -2326.0), Vector3(16.0, 3.0, 40.0), _mat_light_concrete)
	_add_perk_pickup(Vector3(X3, -59.5, -2334.0), 4, 2.5, 1.25)
	_add_sign(Vector3(X3, -53.5, -2343.0), "180Â° FLICK BLAST [SHIFT] ACROSS 32M CANYON!", 0.0, 24)

	_add_box(Vector3(X3, -62.5, -2400.0), Vector3(18.0, 3.0, 44.0), _mat_concrete)
	_add_grind_rail([
		Vector3(X3, -59.5, -2420.0),
		Vector3(154.0, -59.5, -2434.0),
		Vector3(178.0, -59.5, -2434.0),
	], Color(0.18, 0.94, 1.0))

	_add_box(Vector3(198.0, -61.5, -2434.0), Vector3(40.0, 3.0, 18.0), _mat_concrete)
	_add_sign(
		Vector3(198.0, -54.5, -2434.0),
		"CHAPTER 13 // THE GRAND QUANTUM GAUNTLET\nArm KINETIC RICOCHET [SHIFT] -> Bank 118% NORTH -> Fall into Chasm & [RMB] Grapple onto Runway -> Sky-Tether Finish!",
		-90.0, 21
	)
	_add_perk_pickup(Vector3(204.0, -60.0, -2434.0), 7, 2.5, 1.25)

	_add_ramp_flush(Vector3(218.0, -60.0, -2434.0), Vector3(246.0, -72.0, -2434.0), 14.0, 2.2, _mat_light_concrete)
	const X5 := 266.0
	_add_box(Vector3(X5 + 2.0, -60.0, -2434.0), Vector3(36.0, 28.0, 3.0), _mat_wallrun, Vector3(0.0, 45.0, 0.0))
	_add_sign(Vector3(X5 - 1.5, -61.0, -2436.5), "118% BANK NORTH -> FALL -> [RMB] GRAPPLE!", -135.0, 24)

	_add_visual_box(Vector3(X5 - 14.0, -62.0, -2474.0), Vector3(2.2, 26.0, 2.2), _mat_dark_concrete)
	_add_visual_box(Vector3(X5 + 14.0, -62.0, -2474.0), Vector3(2.2, 26.0, 2.2), _mat_dark_concrete)
	_add_visual_box(Vector3(X5, -49.0, -2474.0), Vector3(30.2, 2.2, 2.2), _mat_checkpoint)
	_add_grapple_anchor(Vector3(X5, -58.5, -2474.0), 1.75)

	_add_box(Vector3(X5, -75.5, -2514.0), Vector3(26.0, 3.0, 48.0), _mat_concrete)
	_add_perk_pickup(Vector3(X5, -74.0, -2512.0), 3, 2.5, 1.25)
	_add_perk_pickup(Vector3(X5, -74.0, -2526.0), 5, 2.5, 1.25)
	_add_sign(Vector3(X5, -67.0, -2535.0), "ACCEL -> VELOCITY CONVERTER [SHIFT] -> CATCH GOLDEN [RMB] TETHER!", 0.0, 23)

	_add_visual_box(Vector3(X5 - 12.0, -41.0, -2572.0), Vector3(2.4, 26.0, 2.4), _mat_dark_concrete)
	_add_visual_box(Vector3(X5 + 12.0, -41.0, -2572.0), Vector3(2.4, 26.0, 2.4), _mat_dark_concrete)
	_add_visual_box(Vector3(X5, -28.0, -2572.0), Vector3(26.4, 2.4, 2.4), _mat_finish)
	_add_grapple_anchor(Vector3(X5, -35.0, -2572.0), 1.65)

	_add_box(Vector3(X5, -50.5, -2626.0), Vector3(32.0, 3.0, 58.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X5, -49.0, -2612.0), 18.0, 13.0, 4, TOTAL_CP, false, true, _mat_finish, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X5, -34.8, -2611.0),
		"COURSE 2 CONQUERED\nQUANTUM VELOCITY GRANDMASTER",
		0.0, 40
	)
	for cz in [-2624.0, -2638.0]:
		_add_box(Vector3(X5 - 13.0, -40.0, cz), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
		_add_box(Vector3(X5 + 13.0, -40.0, cz), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
	_add_box(Vector3(X5, -39.0, -2653.5), Vector3(32.0, 22.0, 3.0), _mat_dark_concrete)


func _build_killbox_course_3() -> void:
	const TOTAL_CP := 4
	const CID := 3
	const CTITLE := "COURSE 3"
	const X0 := 780.0

	_add_box(Vector3(X0, -1.5, -121.0), Vector3(14.0, 3.0, 24.0), _mat_concrete)
	_add_checkpoint_arch(Vector3(X0, 0.0, -116.0), 13.0, 10.0, 0, TOTAL_CP, true, false, _mat_slide_hazard, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, 11.4, -115.0),
		"COURSE 3  //  THE KILLBOX CORRIDOR\n[LMB] FIRE GUN  |  [SHIFT] SAVE-PERK ANYTIME  |  [Q] THROW EMPTY  |  [X] VELOCITY KICK",
		0.0, 30
	)

	_add_sign(
		Vector3(X0, 4.2, -127.0),
		"TRACK 1 // APPROACH GAUNTLET\nSlide Chute -> 22M Speed Check -> Wall-Skims -> [RMB] Tether -> Plunge Hot into ARENA 1!",
		0.0, 22
	)
	_add_ramp_flush(Vector3(X0, 0.0, -133.0), Vector3(X0, -18.0, -171.0), 12.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X0 - 7.12, -5.0, -152.0), Vector3(2.0, 24.0, 40.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 7.12, -5.0, -152.0), Vector3(2.0, 24.0, 40.0), _mat_dark_concrete)

	_add_box(Vector3(X0, -19.5, -192.0), Vector3(12.0, 3.0, 42.0), _mat_concrete)
	_add_slide_gate(Vector3(X0, -18.0, -182.0), 11.2, 1.34)
	_add_box(Vector3(X0, -21.0, -244.0), Vector3(11.0, 3.0, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 5.6, -15.5, -270.0), Vector3(1.5, 9.0, 22.0), _mat_wallrun)
	_add_box(Vector3(X0 + 5.6, -15.5, -292.0), Vector3(1.5, 9.0, 22.0), _mat_wallrun)
	_add_grapple_anchor(Vector3(X0, -6.5, -308.0), 1.50)

	_add_box(Vector3(X0, -20.5, -323.0), Vector3(18.0, 3.0, 14.0), _mat_light_concrete)
	_add_ramp_flush(Vector3(X0, -19.0, -330.0), Vector3(X0, -27.5, -352.0), 15.0, 2.2, _mat_light_concrete)
	_add_arena_trigger(Vector3(X0, -34.0, -352.0), Vector3(44.0, 34.0, 16.0), "c3_arena_1", "THE SUSPENDED ORBITAL")
	_add_sign(
		Vector3(X0, -10.5, -336.0),
		"ARENA 1 // THE SUSPENDED ORBITAL (OPEN VOID)\nUse [SHIFT] Pull-Hook, Echo & Conjure Slabs to Conquer Outer Void Islands & Sky-Rails!",
		0.0, 24
	)

	_add_box(Vector3(X0, -29.0, -360.0), Vector3(24.0, 3.0, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0, -24.5, -396.0), Vector3(18.0, 3.0, 18.0), _mat_concrete)
	_add_box(Vector3(X0, -11.5, -396.0), Vector3(14.0, 3.0, 14.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 6.2, -18.0, -402.2), Vector3(1.8, 12.0, 1.8), _mat_dark_concrete)
	_add_box(Vector3(X0 + 6.2, -18.0, -389.8), Vector3(1.8, 12.0, 1.8), _mat_dark_concrete)

	_add_box(Vector3(X0 - 38.0, -26.5, -364.0), Vector3(18.0, 3.0, 20.0), _mat_concrete)
	_add_box(Vector3(X0 + 38.0, -22.5, -364.0), Vector3(18.0, 3.0, 20.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 40.0, -19.5, -424.0), Vector3(18.0, 3.0, 22.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 40.0, -15.5, -424.0), Vector3(18.0, 3.0, 22.0), _mat_concrete)

	_add_box(Vector3(X0 - 54.0, -13.5, -396.0), Vector3(12.0, 3.0, 12.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 54.0, -9.5, -396.0), Vector3(12.0, 3.0, 12.0), _mat_light_concrete)

	_add_ramp_flush(Vector3(X0 - 38.0, -25.0, -374.0), Vector3(X0 - 38.0, -33.5, -394.0), 8.0, 1.8, _mat_light_concrete)
	_add_box(Vector3(X0 - 20.0, -35.5, -388.0), Vector3(13.0, 3.0, 13.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 20.0, -35.5, -404.0), Vector3(13.0, 3.0, 13.0), _mat_dark_concrete)

	_add_box(Vector3(X0, -29.5, -450.0), Vector3(26.0, 3.0, 22.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 14.5, -20.0, -459.5), Vector3(11.0, 20.0, 2.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 14.5, -20.0, -459.5), Vector3(11.0, 20.0, 2.0), _mat_dark_concrete)

	_add_box(Vector3(X0 - 20.0, -21.0, -362.0), Vector3(1.6, 10.0, 20.0), _mat_wallrun, Vector3(0.0, 18.0, 0.0))
	_add_box(Vector3(X0 + 20.0, -18.5, -362.0), Vector3(1.6, 10.0, 20.0), _mat_wallrun, Vector3(0.0, -18.0, 0.0))
	_add_box(Vector3(X0 - 22.0, -15.5, -396.0), Vector3(1.6, 11.0, 24.0), _mat_wallrun, Vector3(0.0, -16.0, 0.0))
	_add_box(Vector3(X0 + 22.0, -13.5, -396.0), Vector3(1.6, 11.0, 24.0), _mat_wallrun, Vector3(0.0, 16.0, 0.0))
	_add_box(Vector3(X0 - 22.0, -16.5, -436.0), Vector3(1.6, 10.0, 22.0), _mat_wallrun, Vector3(0.0, 22.0, 0.0))
	_add_box(Vector3(X0 + 22.0, -14.5, -436.0), Vector3(1.6, 10.0, 22.0), _mat_wallrun, Vector3(0.0, -22.0, 0.0))

	_add_bounce_pad(Vector3(X0 - 20.0, -34.0, -388.0), Vector3(8.5, 0.06, 8.5), Vector3(0.20, 0.94, -0.28), 35.0, 0.72)
	_add_bounce_pad(Vector3(X0 + 20.0, -34.0, -404.0), Vector3(8.5, 0.06, 8.5), Vector3(-0.20, 0.94, 0.28), 35.0, 0.72)
	_add_bounce_pad(Vector3(X0 - 38.0, -25.0, -358.0), Vector3(6.0, 0.06, 6.0), Vector3(0.32, 0.88, -0.35), 29.0, 0.74)
	_add_bounce_pad(Vector3(X0 + 38.0, -21.0, -358.0), Vector3(6.0, 0.06, 6.0), Vector3(-0.28, 0.88, -0.38), 29.0, 0.74)
	_add_bounce_pad(Vector3(X0 - 40.0, -18.0, -424.0), Vector3(6.0, 0.06, 6.0), Vector3(0.45, 0.82, 0.35), 28.0, 0.74)
	_add_bounce_pad(Vector3(X0, -23.0, -396.0), Vector3(6.5, 0.06, 6.5), Vector3(0.0, 0.96, -0.28), 29.0, 0.74)

	_add_grind_rail([
		Vector3(X0 - 46.0, -23.5, -356.0),
		Vector3(X0 - 65.0, -14.5, -396.0),
		Vector3(X0 - 48.0, -16.5, -442.0),
		Vector3(X0 - 15.0, -25.5, -451.0),
	], Color(0.18, 0.94, 1.0))
	_add_grind_rail([
		Vector3(X0 + 46.0, -19.5, -356.0),
		Vector3(X0 + 65.0, -10.5, -396.0),
		Vector3(X0 + 48.0, -12.5, -442.0),
		Vector3(X0 + 15.0, -25.5, -451.0),
	], Color(1.0, 0.64, 0.16))
	_add_grind_rail([
		Vector3(X0 - 32.0, -22.0, -370.0),
		Vector3(X0, -17.2, -396.0),
		Vector3(X0 + 34.0, -13.0, -422.0),
	], Color(0.95, 0.32, 0.90))

	_add_grapple_anchor(Vector3(X0 - 24.0, -2.0, -372.0), 1.60)
	_add_grapple_anchor(Vector3(X0 + 24.0, -1.0, -372.0), 1.60)
	_add_grapple_anchor(Vector3(X0, 2.0, -396.0), 1.65)
	_add_grapple_anchor(Vector3(X0 - 24.0, -1.0, -426.0), 1.60)
	_add_grapple_anchor(Vector3(X0 + 24.0, 0.5, -426.0), 1.60)
	_add_grapple_anchor(Vector3(X0 - 48.0, -23.0, -376.0), 1.45)
	_add_grapple_anchor(Vector3(X0 + 48.0, -21.0, -376.0), 1.45)
	_add_grapple_anchor(Vector3(X0 - 48.0, -22.0, -420.0), 1.45)
	_add_grapple_anchor(Vector3(X0 + 48.0, -20.0, -420.0), 1.45)

	_add_perk_pickup(Vector3(X0 - 8.0, -27.5, -360.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0, -27.5, -360.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 8.0, -27.5, -360.0), 6, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 5.0, -23.0, -396.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 5.0, -23.0, -396.0), 2, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0, -10.0, -396.0), 7, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 38.0, -25.0, -366.0), 4, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 38.0, -21.0, -366.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 40.0, -18.0, -418.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 40.0, -14.0, -418.0), 5, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 54.0, -12.0, -396.0), 6, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 54.0, -8.0, -396.0), 3, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 24.0, -34.0, -388.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 24.0, -34.0, -404.0), 5, 2.2, 1.25)

	_add_enemy(Vector3(X0 - 22.0, -21.5, -380.0), 0, "c3_arena_1", 14.0, 0.0, 5.5, true)
	_add_enemy(Vector3(X0 + 22.0, -18.5, -408.0), 0, "c3_arena_1", 14.0, 0.0, 5.5, true)
	_add_enemy(Vector3(X0 - 30.0, -12.0, -398.0), 2, "c3_arena_1", 20.0, 0.0, 9.0, true)
	_add_enemy(Vector3(X0 + 30.0, -11.0, -388.0), 2, "c3_arena_1", 20.0, 0.0, 9.0, true)
	_add_enemy(Vector3(X0 - 40.0, -17.8, -426.0), 1, "c3_arena_1", 5.5, 0.0, 3.0, true)
	_add_enemy(Vector3(X0 + 40.0, -13.8, -426.0), 1, "c3_arena_1", 5.5, 0.0, 3.0, true)

	_add_arena_barrier(Vector3(X0, -28.0, -459.5), Vector3(18.0, 16.0, 1.4), "c3_arena_1", "ARENA 1 LOCKED")
	_add_void_updraft(Vector3(X0, -47.0, -402.0), Vector3(170.0, 12.0, 150.0), Vector3(X0, -18.0, -396.0), 40.0, 25.0)

	_add_box(Vector3(X0, -29.5, -476.0), Vector3(18.0, 3.0, 32.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X0, -28.0, -474.0), 16.0, 12.0, 1, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, -14.8, -473.0),
		"CHECKPOINT 1 / 4  //  TRACK 2: THE HYPER-RAIL CANYON\nDouble Slide-Chute -> Under-Dam Tether Dive -> Lateral Rail Slalom -> Rising Wall-Kick Ascent!",
		0.0, 23
	)

	_add_ramp_flush(Vector3(X0, -28.0, -492.0), Vector3(X0, -46.0, -530.0), 13.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X0 - 7.6, -33.0, -511.0), Vector3(2.0, 24.0, 40.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 7.6, -33.0, -511.0), Vector3(2.0, 24.0, 40.0), _mat_dark_concrete)
	_add_box(Vector3(X0, -47.5, -556.0), Vector3(13.0, 3.0, 52.0), _mat_concrete)
	_add_slide_gate(Vector3(X0, -46.0, -544.0), 12.0, 1.34)
	_add_slide_gate(Vector3(X0, -46.0, -564.0), 12.0, 1.34)
	_add_bounce_pad(Vector3(X0, -46.0, -578.0), Vector3(9.5, 0.06, 5.5), Vector3(0.0, 0.24, -0.97), 27.5, 0.90)

	_add_box(Vector3(X0, -35.5, -616.0), Vector3(28.0, 23.0, 4.0), _mat_dark_concrete)
	_add_sign(
		Vector3(X0, -43.5, -613.5),
		"DIVE UNDER DAM -> [RMB] TETHER PAST LIP!",
		0.0, 24
	)
	_add_grapple_anchor(Vector3(X0, -41.5, -636.0), 1.65)

	_add_box(Vector3(X0, -55.5, -672.0), Vector3(16.0, 3.0, 36.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(X0, -54.0, -685.0), Vector3(10.0, 0.06, 5.5), Vector3(0.08, 0.34, -0.94), 26.5, 0.88)

	_add_grind_rail([
		Vector3(X0 + 2.0, -52.0, -694.0),
		Vector3(X0 + 18.0, -52.8, -722.0),
		Vector3(X0 + 16.0, -53.5, -748.0),
	], Color(0.18, 0.94, 1.0))
	_add_grapple_anchor(Vector3(X0 - 4.0, -41.5, -764.0), 1.60)
	_add_grind_rail([
		Vector3(X0 - 16.0, -53.5, -768.0),
		Vector3(X0 - 20.0, -54.2, -796.0),
		Vector3(X0 - 14.0, -55.0, -822.0),
	], Color(1.0, 0.64, 0.16))
	_add_grapple_anchor(Vector3(X0 + 4.0, -42.5, -840.0), 1.60)
	_add_grind_rail([
		Vector3(X0 + 14.0, -55.0, -842.0),
		Vector3(X0 + 12.0, -53.8, -868.0),
		Vector3(X0, -52.2, -892.0),
	], Color(0.18, 0.94, 1.0))

	_add_box(Vector3(X0, -54.5, -906.0), Vector3(14.0, 3.0, 28.0), _mat_concrete)
	_add_bounce_pad(Vector3(X0, -53.0, -916.0), Vector3(9.5, 0.06, 5.5), Vector3(0.0, 0.72, -0.69), 28.5, 0.76)
	_add_box(Vector3(X0 - 6.2, -44.0, -942.0), Vector3(1.6, 10.5, 24.0), _mat_wallrun)
	_add_box(Vector3(X0 + 6.2, -39.5, -966.0), Vector3(1.6, 10.5, 24.0), _mat_wallrun)
	_add_box(Vector3(X0 - 6.2, -35.0, -990.0), Vector3(1.6, 10.5, 24.0), _mat_wallrun)
	_add_grapple_anchor(Vector3(X0, -21.0, -1012.0), 1.60)

	_add_box(Vector3(X0, -35.5, -1042.0), Vector3(24.0, 3.0, 44.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X0, -34.0, -1036.0), 16.0, 12.0, 2, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, -20.8, -1035.0),
		"CHECKPOINT 2 / 4  //  ARENA 2: THE SHATTERED HELIX (OPEN VOID)\nLoaded with PULL / ECHO / CONJURE Save Perks - Dive the Sky-Well & Claim Outer Balconies!",
		0.0, 24
	)

	_add_arena_trigger(Vector3(X0, -52.0, -1078.0), Vector3(54.0, 48.0, 16.0), "c3_arena_2", "THE SHATTERED HELIX")

	_add_box(Vector3(X0, -35.5, -1072.0), Vector3(28.0, 3.0, 20.0), _mat_light_concrete)
	_add_ramp_flush(Vector3(X0 - 9.0, -34.0, -1082.0), Vector3(X0 - 22.0, -41.5, -1104.0), 7.5, 1.8, _mat_light_concrete)
	_add_ramp_flush(Vector3(X0 + 9.0, -34.0, -1082.0), Vector3(X0 + 22.0, -41.5, -1104.0), 7.5, 1.8, _mat_light_concrete)

	_add_box(Vector3(X0 - 28.0, -43.0, -1110.0), Vector3(16.0, 3.0, 16.0), _mat_concrete)
	_add_box(Vector3(X0 + 28.0, -43.0, -1110.0), Vector3(16.0, 3.0, 16.0), _mat_concrete)
	_add_box(Vector3(X0 - 48.0, -34.5, -1138.0), Vector3(16.0, 3.0, 22.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 48.0, -34.5, -1138.0), Vector3(16.0, 3.0, 22.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 30.0, -25.5, -1168.0), Vector3(16.0, 3.0, 16.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 30.0, -25.5, -1168.0), Vector3(16.0, 3.0, 16.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 38.0, -19.5, -1110.0), Vector3(14.0, 3.0, 14.0), _mat_concrete)
	_add_box(Vector3(X0 + 38.0, -19.5, -1110.0), Vector3(14.0, 3.0, 14.0), _mat_concrete)

	_add_box(Vector3(X0 - 60.0, -13.5, -1168.0), Vector3(12.0, 3.0, 12.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 60.0, -13.5, -1168.0), Vector3(12.0, 3.0, 12.0), _mat_light_concrete)

	_add_box(Vector3(X0, -33.5, -1122.0), Vector3(16.0, 2.4, 6.0), _mat_light_concrete)
	_add_box(Vector3(X0, -33.5, -1154.0), Vector3(16.0, 2.4, 6.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 16.0, -33.5, -1138.0), Vector3(6.0, 2.4, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 16.0, -33.5, -1138.0), Vector3(6.0, 2.4, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0, -17.5, -1138.0), Vector3(15.0, 3.0, 15.0), _mat_light_concrete)

	_add_box(Vector3(X0, -49.5, -1114.0), Vector3(15.0, 3.0, 15.0), _mat_dark_concrete)
	_add_box(Vector3(X0, -49.5, -1164.0), Vector3(15.0, 3.0, 15.0), _mat_dark_concrete)
	_add_bounce_pad(Vector3(X0, -48.0, -1114.0), Vector3(10.0, 0.06, 10.0), Vector3(0.0, 0.96, -0.28), 39.0, 0.72)
	_add_bounce_pad(Vector3(X0, -48.0, -1164.0), Vector3(10.0, 0.06, 10.0), Vector3(0.0, 0.96, 0.28), 39.0, 0.72)
	_add_bounce_pad(Vector3(X0 - 28.0, -41.5, -1110.0), Vector3(6.0, 0.06, 6.0), Vector3(-0.34, 0.88, -0.34), 31.0, 0.74)
	_add_bounce_pad(Vector3(X0 + 28.0, -41.5, -1110.0), Vector3(6.0, 0.06, 6.0), Vector3(0.34, 0.88, -0.34), 31.0, 0.74)
	_add_bounce_pad(Vector3(X0 - 48.0, -33.0, -1138.0), Vector3(6.0, 0.06, 6.0), Vector3(0.38, 0.88, -0.28), 31.0, 0.74)
	_add_bounce_pad(Vector3(X0 + 48.0, -33.0, -1138.0), Vector3(6.0, 0.06, 6.0), Vector3(-0.38, 0.88, -0.28), 31.0, 0.74)

	_add_box(Vector3(X0 - 26.0, -24.0, -1138.0), Vector3(1.6, 12.0, 22.0), _mat_wallrun, Vector3(0.0, 20.0, 0.0))
	_add_box(Vector3(X0 + 26.0, -24.0, -1138.0), Vector3(1.6, 12.0, 22.0), _mat_wallrun, Vector3(0.0, -20.0, 0.0))
	_add_box(Vector3(X0 - 16.0, -29.0, -1096.0), Vector3(1.6, 11.0, 20.0), _mat_wallrun, Vector3(0.0, -26.0, 0.0))
	_add_box(Vector3(X0 + 16.0, -29.0, -1096.0), Vector3(1.6, 11.0, 20.0), _mat_wallrun, Vector3(0.0, 26.0, 0.0))
	_add_box(Vector3(X0 - 16.0, -23.0, -1182.0), Vector3(1.6, 11.0, 20.0), _mat_wallrun, Vector3(0.0, 26.0, 0.0))
	_add_box(Vector3(X0 + 16.0, -23.0, -1182.0), Vector3(1.6, 11.0, 20.0), _mat_wallrun, Vector3(0.0, -26.0, 0.0))
	_add_box(Vector3(X0 - 58.0, -22.0, -1138.0), Vector3(1.8, 16.0, 36.0), _mat_wallrun)
	_add_box(Vector3(X0 + 58.0, -22.0, -1138.0), Vector3(1.8, 16.0, 36.0), _mat_wallrun)

	_add_grind_rail([
		Vector3(X0 - 42.0, -33.0, -1084.0),
		Vector3(X0 - 52.0, -24.5, -1118.0),
		Vector3(X0 - 50.5, -16.5, -1156.0),
		Vector3(X0 - 38.0, -21.5, -1186.0),
		Vector3(X0 - 16.0, -31.0, -1200.0),
	], Color(0.18, 0.94, 1.0))
	_add_grind_rail([
		Vector3(X0 + 42.0, -33.0, -1084.0),
		Vector3(X0 + 52.0, -24.5, -1118.0),
		Vector3(X0 + 50.5, -16.5, -1156.0),
		Vector3(X0 + 38.0, -21.5, -1186.0),
		Vector3(X0 + 16.0, -31.0, -1200.0),
	], Color(1.0, 0.64, 0.16))
	_add_grind_rail([
		Vector3(X0, -40.5, -1084.0),
		Vector3(X0 - 10.0, -42.5, -1122.0),
		Vector3(X0 + 10.0, -42.5, -1158.0),
		Vector3(X0, -33.0, -1194.0),
	], Color(0.24, 1.0, 0.68))

	_add_grapple_anchor(Vector3(X0, -4.0, -1104.0), 1.65)
	_add_grapple_anchor(Vector3(X0 - 30.0, -3.5, -1138.0), 1.65)
	_add_grapple_anchor(Vector3(X0 + 30.0, -3.5, -1138.0), 1.65)
	_add_grapple_anchor(Vector3(X0, -2.0, -1138.0), 1.65)
	_add_grapple_anchor(Vector3(X0 - 22.0, -4.5, -1178.0), 1.65)
	_add_grapple_anchor(Vector3(X0 + 22.0, -4.5, -1178.0), 1.65)
	_add_grapple_anchor(Vector3(X0 - 54.0, -34.0, -1106.0), 1.50)
	_add_grapple_anchor(Vector3(X0 + 54.0, -34.0, -1106.0), 1.50)
	_add_grapple_anchor(Vector3(X0 - 54.0, -30.0, -1176.0), 1.50)
	_add_grapple_anchor(Vector3(X0 + 54.0, -30.0, -1176.0), 1.50)

	_add_box(Vector3(X0, -35.5, -1202.0), Vector3(28.0, 3.0, 20.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 15.5, -26.0, -1211.5), Vector3(13.0, 20.0, 2.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 15.5, -26.0, -1211.5), Vector3(13.0, 20.0, 2.0), _mat_dark_concrete)

	_add_perk_pickup(Vector3(X0 - 9.0, -34.0, -1072.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0, -34.0, -1072.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 9.0, -34.0, -1072.0), 6, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 16.0, -32.3, -1138.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 16.0, -32.3, -1138.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0, -16.0, -1138.0), 7, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 48.0, -33.0, -1132.0), 6, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 48.0, -33.0, -1132.0), 4, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 30.0, -24.0, -1168.0), 5, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 30.0, -24.0, -1168.0), 2, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 60.0, -12.0, -1168.0), 3, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 60.0, -12.0, -1168.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 5.0, -48.0, -1114.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 5.0, -48.0, -1164.0), 5, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 51.2, -19.0, -1140.0), 8, 2.2, 1.20)
	_add_perk_pickup(Vector3(X0 + 51.2, -19.0, -1140.0), 0, 2.2, 1.20)

	_add_enemy(Vector3(X0 - 38.0, -17.8, -1110.0), 1, "c3_arena_2", 5.5, 0.0, 3.5, true)
	_add_enemy(Vector3(X0 + 38.0, -17.8, -1110.0), 1, "c3_arena_2", 5.5, 0.0, 3.5, true)
	_add_enemy(Vector3(X0 - 36.0, -28.0, -1146.0), 0, "c3_arena_2", 16.0, 0.0, 7.0, true)
	_add_enemy(Vector3(X0 + 36.0, -28.0, -1146.0), 0, "c3_arena_2", 16.0, 0.0, 7.0, true)
	_add_enemy(Vector3(X0, -22.0, -1120.0), 2, "c3_arena_2", 24.0, 0.0, 12.0, true)
	_add_enemy(Vector3(X0 - 22.0, -20.0, -1166.0), 2, "c3_arena_2", 24.0, 0.0, 12.0, true)
	_add_enemy(Vector3(X0 + 22.0, -20.0, -1166.0), 2, "c3_arena_2", 24.0, 0.0, 12.0, true)

	_add_arena_barrier(Vector3(X0, -34.0, -1211.5), Vector3(18.0, 16.0, 1.4), "c3_arena_2", "ARENA 2 LOCKED")
	_add_void_updraft(Vector3(X0, -62.0, -1138.0), Vector3(180.0, 12.0, 175.0), Vector3(X0, -26.0, -1138.0), 44.0, 25.0)

	_add_box(Vector3(X0, -35.5, -1230.0), Vector3(18.0, 3.0, 36.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X0, -34.0, -1226.0), 16.0, 12.0, 3, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, -20.8, -1225.0),
		"CHECKPOINT 3 / 4  //  TRACK 3: THE VELOCITY GAUNTLET\nSplit Slide-Chute -> Angled Pinball Wall-Canyon -> 150M Helix Rails -> 3-Stage Sky-Elevator!",
		0.0, 23
	)

	_add_ramp_flush(Vector3(X0, -34.0, -1248.0), Vector3(X0, -54.0, -1290.0), 16.0, 2.2, _mat_light_concrete)
	_add_box(Vector3(X0 - 9.1, -40.0, -1269.0), Vector3(2.0, 28.0, 44.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 9.1, -40.0, -1269.0), Vector3(2.0, 28.0, 44.0), _mat_dark_concrete)

	_add_box(Vector3(X0, -55.5, -1318.0), Vector3(18.0, 3.0, 56.0), _mat_concrete)
	_add_box(Vector3(X0, -48.0, -1318.0), Vector3(3.6, 12.0, 34.0), _mat_dark_concrete)
	_add_slide_gate(Vector3(X0 - 5.4, -54.0, -1314.0), 6.2, 1.34)
	_add_slide_gate(Vector3(X0 + 5.4, -54.0, -1314.0), 6.2, 1.34)
	_add_bounce_pad(Vector3(X0 - 5.4, -54.0, -1342.0), Vector3(5.5, 0.06, 5.5), Vector3(-0.14, 0.36, -0.92), 27.5, 0.88)
	_add_bounce_pad(Vector3(X0 + 5.4, -54.0, -1342.0), Vector3(5.5, 0.06, 5.5), Vector3(0.14, 0.36, -0.92), 27.5, 0.88)

	_add_box(Vector3(X0 - 10.5, -49.5, -1374.0), Vector3(1.8, 12.0, 26.0), _mat_wallrun, Vector3(0.0, -18.0, 0.0))
	_add_box(Vector3(X0 + 10.5, -49.5, -1404.0), Vector3(1.8, 12.0, 26.0), _mat_wallrun, Vector3(0.0, 18.0, 0.0))
	_add_box(Vector3(X0, -56.0, -1426.0), Vector3(12.0, 3.0, 16.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(X0, -54.5, -1428.0), Vector3(8.5, 0.06, 5.5), Vector3(0.0, 0.42, -0.91), 28.0, 0.86)
	_add_box(Vector3(X0 - 9.5, -48.0, -1454.0), Vector3(1.8, 12.0, 26.0), _mat_wallrun, Vector3(0.0, -14.0, 0.0))
	_add_box(Vector3(X0 + 9.5, -48.0, -1480.0), Vector3(1.8, 12.0, 26.0), _mat_wallrun, Vector3(0.0, 14.0, 0.0))
	_add_grapple_anchor(Vector3(X0, -36.0, -1466.0), 1.60)

	_add_box(Vector3(X0, -55.5, -1506.0), Vector3(16.0, 3.0, 24.0), _mat_concrete)
	_add_bounce_pad(Vector3(X0 - 4.8, -54.0, -1514.0), Vector3(4.8, 0.06, 5.5), Vector3(-0.12, 0.36, -0.92), 26.5, 0.88)
	_add_bounce_pad(Vector3(X0 + 4.8, -54.0, -1514.0), Vector3(4.8, 0.06, 5.5), Vector3(0.12, 0.36, -0.92), 26.5, 0.88)

	_add_box(Vector3(X0, -44.0, -1566.0), Vector3(8.0, 48.0, 8.0), _mat_dark_concrete)
	_add_box(Vector3(X0, -48.0, -1616.0), Vector3(8.0, 48.0, 8.0), _mat_dark_concrete)
	_add_grind_rail([
		Vector3(X0 - 8.0, -51.5, -1524.0),
		Vector3(X0 - 20.0, -55.5, -1562.0),
		Vector3(X0 - 6.0, -59.5, -1598.0),
		Vector3(X0 - 18.0, -62.5, -1632.0),
		Vector3(X0 - 5.0, -64.0, -1664.0),
	], Color(0.18, 0.94, 1.0))
	_add_grind_rail([
		Vector3(X0 + 8.0, -51.5, -1524.0),
		Vector3(X0 + 20.0, -55.5, -1562.0),
		Vector3(X0 + 6.0, -59.5, -1598.0),
		Vector3(X0 + 18.0, -62.5, -1632.0),
		Vector3(X0 + 5.0, -64.0, -1664.0),
	], Color(1.0, 0.64, 0.16))

	_add_box(Vector3(X0, -67.5, -1686.0), Vector3(18.0, 3.0, 36.0), _mat_concrete)
	_add_bounce_pad(Vector3(X0, -66.0, -1698.0), Vector3(10.5, 0.06, 6.0), Vector3(0.0, 0.84, -0.54), 31.5, 0.72)
	_add_box(Vector3(X0, -57.5, -1734.0), Vector3(16.0, 3.0, 26.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(X0, -56.0, -1742.0), Vector3(10.0, 0.06, 6.0), Vector3(0.0, 0.84, -0.54), 31.5, 0.72)
	_add_box(Vector3(X0 - 7.5, -45.5, -1768.0), Vector3(1.6, 11.0, 22.0), _mat_wallrun)
	_add_box(Vector3(X0 + 7.5, -45.5, -1768.0), Vector3(1.6, 11.0, 22.0), _mat_wallrun)
	_add_box(Vector3(X0, -46.5, -1790.0), Vector3(16.0, 3.0, 24.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(X0, -45.0, -1798.0), Vector3(10.0, 0.06, 6.0), Vector3(0.0, 0.86, -0.51), 31.5, 0.72)
	_add_grapple_anchor(Vector3(X0, -20.0, -1834.0), 1.65)

	_add_box(Vector3(X0, -35.5, -1874.0), Vector3(26.0, 3.0, 48.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X0, -34.0, -1866.0), 16.0, 12.0, 4, TOTAL_CP, false, false, _mat_checkpoint, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, -20.8, -1865.0),
		"CHECKPOINT 4 / 4  //  ARENA 3: THE MONOLITH ARCHIPELAGO (OPEN VOID)\nScale 52M Void Obelisk Crowns Using PULL / ECHO / CONJURE / CONVERTER - Clear All 9 Hostiles!",
		0.0, 24
	)

	_add_ramp_flush(Vector3(X0 - 9.0, -34.0, -1898.0), Vector3(X0 - 22.0, -46.0, -1924.0), 9.0, 2.2, _mat_light_concrete)
	_add_ramp_flush(Vector3(X0 + 9.0, -34.0, -1898.0), Vector3(X0 + 22.0, -46.0, -1924.0), 9.0, 2.2, _mat_light_concrete)
	_add_arena_trigger(Vector3(X0, -54.0, -1922.0), Vector3(68.0, 52.0, 18.0), "c3_arena_3", "THE MONOLITH ARCHIPELAGO")

	_add_box(Vector3(X0 - 24.0, -47.5, -1932.0), Vector3(18.0, 3.0, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 24.0, -47.5, -1932.0), Vector3(18.0, 3.0, 18.0), _mat_light_concrete)

	_add_box(Vector3(X0 - 32.0, -26.0, -1956.0), Vector3(9.0, 52.0, 9.0), _mat_wallrun)
	_add_box(Vector3(X0 + 32.0, -26.0, -1956.0), Vector3(9.0, 52.0, 9.0), _mat_wallrun)
	_add_box(Vector3(X0 - 32.0, -26.0, -2010.0), Vector3(9.0, 52.0, 9.0), _mat_wallrun)
	_add_box(Vector3(X0 + 32.0, -26.0, -2010.0), Vector3(9.0, 52.0, 9.0), _mat_wallrun)
	_add_box(Vector3(X0 - 32.0, 1.5, -1956.0), Vector3(13.0, 3.0, 13.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 32.0, 1.5, -1956.0), Vector3(13.0, 3.0, 13.0), _mat_light_concrete)

	_add_box(Vector3(X0, -31.5, -1982.0), Vector3(18.0, 3.0, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 54.0, -35.5, -1982.0), Vector3(18.0, 3.0, 32.0), _mat_concrete)
	_add_box(Vector3(X0 + 54.0, -35.5, -1982.0), Vector3(18.0, 3.0, 32.0), _mat_concrete)
	_add_ramp_flush(Vector3(X0 - 54.0, -34.0, -1998.0), Vector3(X0 - 50.0, -44.0, -2022.0), 8.0, 1.8, _mat_light_concrete)
	_add_ramp_flush(Vector3(X0 + 54.0, -34.0, -1998.0), Vector3(X0 + 50.0, -44.0, -2022.0), 8.0, 1.8, _mat_light_concrete)
	_add_box(Vector3(X0 - 22.0, -39.5, -2026.0), Vector3(16.0, 3.0, 16.0), _mat_concrete)
	_add_box(Vector3(X0 + 22.0, -39.5, -2026.0), Vector3(16.0, 3.0, 16.0), _mat_concrete)

	_add_box(Vector3(X0 - 46.0, -17.5, -1954.0), Vector3(15.0, 3.0, 15.0), _mat_light_concrete)
	_add_box(Vector3(X0 + 46.0, -17.5, -1954.0), Vector3(15.0, 3.0, 15.0), _mat_light_concrete)
	_add_box(Vector3(X0, -13.5, -2036.0), Vector3(24.0, 3.0, 15.0), _mat_light_concrete)

	_add_box(Vector3(X0, -53.5, -1956.0), Vector3(15.0, 3.0, 15.0), _mat_dark_concrete)
	_add_box(Vector3(X0 - 38.0, -53.5, -2020.0), Vector3(15.0, 3.0, 15.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 38.0, -53.5, -2020.0), Vector3(15.0, 3.0, 15.0), _mat_dark_concrete)
	_add_bounce_pad(Vector3(X0, -52.0, -1956.0), Vector3(10.0, 0.06, 10.0), Vector3(0.0, 0.96, -0.28), 40.0, 0.72)
	_add_bounce_pad(Vector3(X0 - 38.0, -52.0, -2020.0), Vector3(10.0, 0.06, 10.0), Vector3(0.24, 0.94, 0.24), 40.0, 0.72)
	_add_bounce_pad(Vector3(X0 + 38.0, -52.0, -2020.0), Vector3(10.0, 0.06, 10.0), Vector3(-0.24, 0.94, 0.24), 40.0, 0.72)

	_add_bounce_pad(Vector3(X0 - 24.0, -46.0, -1932.0), Vector3(6.0, 0.06, 6.0), Vector3(-0.26, 0.88, -0.40), 33.0, 0.74)
	_add_bounce_pad(Vector3(X0 + 24.0, -46.0, -1932.0), Vector3(6.0, 0.06, 6.0), Vector3(0.26, 0.88, -0.40), 33.0, 0.74)
	_add_bounce_pad(Vector3(X0 - 54.0, -34.0, -1974.0), Vector3(6.0, 0.06, 6.0), Vector3(0.34, 0.88, -0.32), 31.0, 0.74)
	_add_bounce_pad(Vector3(X0 + 54.0, -34.0, -1974.0), Vector3(6.0, 0.06, 6.0), Vector3(-0.34, 0.88, -0.32), 31.0, 0.74)
	_add_bounce_pad(Vector3(X0, -30.0, -1982.0), Vector3(6.5, 0.06, 6.5), Vector3(0.0, 0.94, -0.34), 31.0, 0.74)

	_add_box(Vector3(X0 - 15.0, -25.0, -1950.0), Vector3(1.6, 12.0, 22.0), _mat_wallrun, Vector3(0.0, -18.0, 0.0))
	_add_box(Vector3(X0 + 15.0, -25.0, -1950.0), Vector3(1.6, 12.0, 22.0), _mat_wallrun, Vector3(0.0, 18.0, 0.0))
	_add_box(Vector3(X0 - 15.0, -23.0, -2014.0), Vector3(1.6, 12.0, 22.0), _mat_wallrun, Vector3(0.0, 18.0, 0.0))
	_add_box(Vector3(X0 + 15.0, -23.0, -2014.0), Vector3(1.6, 12.0, 22.0), _mat_wallrun, Vector3(0.0, -18.0, 0.0))
	_add_box(Vector3(X0 - 66.0, -24.0, -1982.0), Vector3(1.8, 18.0, 44.0), _mat_wallrun)
	_add_box(Vector3(X0 + 66.0, -24.0, -1982.0), Vector3(1.8, 18.0, 44.0), _mat_wallrun)
	_add_box(Vector3(X0 - 54.0, -32.0, -2042.0), Vector3(24.0, 18.0, 2.0), _mat_wallrun, Vector3(0.0, 45.0, 0.0))
	_add_box(Vector3(X0 + 54.0, -32.0, -2042.0), Vector3(24.0, 18.0, 2.0), _mat_wallrun, Vector3(0.0, -45.0, 0.0))

	_add_grind_rail([
		Vector3(X0 - 38.0, -43.5, -1924.0),
		Vector3(X0 - 62.0, -33.0, -1958.0),
		Vector3(X0 - 60.0, -22.0, -1998.0),
		Vector3(X0 - 44.0, -14.5, -2032.0),
		Vector3(X0 - 16.0, -12.5, -2042.0),
	], Color(0.18, 0.94, 1.0))
	_add_grind_rail([
		Vector3(X0 + 38.0, -43.5, -1924.0),
		Vector3(X0 + 62.0, -33.0, -1958.0),
		Vector3(X0 + 60.0, -22.0, -1998.0),
		Vector3(X0 + 44.0, -14.5, -2032.0),
		Vector3(X0 + 16.0, -12.5, -2042.0),
	], Color(1.0, 0.64, 0.16))
	_add_grind_rail([
		Vector3(X0 - 45.0, -28.0, -1934.0),
		Vector3(X0 - 23.0, -24.5, -1954.0),
		Vector3(X0, -22.5, -1982.0),
		Vector3(X0 + 23.0, -24.5, -2014.0),
		Vector3(X0 + 42.0, -28.0, -2036.0),
	], Color(0.95, 0.30, 0.90))
	_add_grind_rail([
		Vector3(X0 + 45.0, -28.0, -1934.0),
		Vector3(X0 + 23.0, -24.5, -1954.0),
		Vector3(X0, -22.5, -1982.0),
		Vector3(X0 - 23.0, -24.5, -2014.0),
		Vector3(X0 - 42.0, -28.0, -2036.0),
	], Color(0.24, 1.0, 0.68))

	_add_grapple_anchor(Vector3(X0 - 28.0, -3.0, -1950.0), 1.65)
	_add_grapple_anchor(Vector3(X0 + 28.0, -3.0, -1950.0), 1.65)
	_add_grapple_anchor(Vector3(X0, -0.5, -1982.0), 1.75)
	_add_grapple_anchor(Vector3(X0 - 48.0, -5.0, -1982.0), 1.65)
	_add_grapple_anchor(Vector3(X0 + 48.0, -5.0, -1982.0), 1.65)
	_add_grapple_anchor(Vector3(X0 - 28.0, -2.5, -2016.0), 1.65)
	_add_grapple_anchor(Vector3(X0 + 28.0, -2.5, -2016.0), 1.65)
	_add_grapple_anchor(Vector3(X0 - 58.0, -40.0, -1948.0), 1.50)
	_add_grapple_anchor(Vector3(X0 + 58.0, -40.0, -1948.0), 1.50)
	_add_grapple_anchor(Vector3(X0 - 56.0, -38.0, -2024.0), 1.50)
	_add_grapple_anchor(Vector3(X0 + 56.0, -38.0, -2024.0), 1.50)

	_add_box(Vector3(X0, -47.5, -2050.0), Vector3(26.0, 3.0, 18.0), _mat_light_concrete)
	_add_box(Vector3(X0 - 15.5, -37.0, -2057.5), Vector3(11.0, 22.0, 2.0), _mat_dark_concrete)
	_add_box(Vector3(X0 + 15.5, -37.0, -2057.5), Vector3(11.0, 22.0, 2.0), _mat_dark_concrete)

	_add_perk_pickup(Vector3(X0 - 20.0, -46.0, -1932.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 28.0, -46.0, -1932.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 20.0, -46.0, -1932.0), 6, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 28.0, -46.0, -1932.0), 4, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 4.5, -30.0, -1982.0), 7, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 4.5, -30.0, -1982.0), 6, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 54.0, -34.0, -1988.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 54.0, -34.0, -1988.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 22.0, -38.0, -2026.0), 2, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 22.0, -38.0, -2026.0), 3, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 46.0, -16.0, -1954.0), 5, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 46.0, -16.0, -1954.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0, -12.0, -2036.0), 1, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 32.0, 3.0, -1956.0), 7, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 32.0, 3.0, -1956.0), 6, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 5.5, -52.0, -1956.0), 0, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 43.0, -52.0, -2020.0), 8, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 + 43.0, -52.0, -2020.0), 5, 2.2, 1.25)
	_add_perk_pickup(Vector3(X0 - 60.0, -20.5, -1998.0), 0, 2.2, 1.20)
	_add_perk_pickup(Vector3(X0 + 60.0, -20.5, -1998.0), 6, 2.2, 1.20)

	_add_enemy(Vector3(X0 - 46.0, -15.8, -1954.0), 1, "c3_arena_3", 5.5, 0.0, 3.5, true)
	_add_enemy(Vector3(X0 + 46.0, -15.8, -1954.0), 1, "c3_arena_3", 5.5, 0.0, 3.5, true)
	_add_enemy(Vector3(X0, -11.8, -2036.0), 1, "c3_arena_3", 8.0, 0.0, 3.5, true)
	_add_enemy(Vector3(X0 - 22.0, -37.8, -1968.0), 0, "c3_arena_3", 16.0, 0.0, 8.0, true)
	_add_enemy(Vector3(X0 + 22.0, -37.8, -1968.0), 0, "c3_arena_3", 16.0, 0.0, 8.0, true)
	_add_enemy(Vector3(X0, -29.8, -1992.0), 0, "c3_arena_3", 14.0, 0.0, 8.0, true)
	_add_enemy(Vector3(X0 - 24.0, -22.0, -2006.0), 2, "c3_arena_3", 26.0, 0.0, 13.0, true)
	_add_enemy(Vector3(X0 + 24.0, -22.0, -2006.0), 2, "c3_arena_3", 26.0, 0.0, 13.0, true)
	_add_enemy(Vector3(X0, -18.0, -1960.0), 2, "c3_arena_3", 26.0, 0.0, 13.0, true)

	_add_arena_barrier(Vector3(X0, -46.0, -2057.5), Vector3(20.0, 18.0, 1.4), "c3_arena_3", "FINAL ARENA LOCKED")
	_add_void_updraft(Vector3(X0, -68.0, -1984.0), Vector3(200.0, 12.0, 195.0), Vector3(X0, -28.0, -1982.0), 48.0, 25.0)

	_add_box(Vector3(X0, -47.5, -2072.0), Vector3(20.0, 3.0, 28.0), _mat_light_concrete)
	_add_bounce_pad(Vector3(X0, -46.0, -2082.0), Vector3(10.0, 0.06, 5.5), Vector3(0.0, 0.34, -0.94), 26.0, 0.90)
	_add_grind_rail([
		Vector3(X0, -44.2, -2090.0),
		Vector3(X0 + 8.0, -44.2, -2112.0),
		Vector3(X0 - 8.0, -44.2, -2134.0),
		Vector3(X0, -44.2, -2152.0),
	], Color(1.0, 0.78, 0.18))

	_add_box(Vector3(X0, -48.5, -2198.0), Vector3(34.0, 3.0, 56.0), _mat_light_concrete)
	_add_checkpoint_arch(Vector3(X0, -47.0, -2184.0), 18.0, 13.0, 5, TOTAL_CP, false, true, _mat_finish, 0.0, CID, CTITLE)
	_add_sign(
		Vector3(X0, -32.8, -2183.0),
		"COURSE 3 CONQUERED\nKILLBOX CORRIDOR APEX PREDATOR",
		0.0, 38
	)
	for cz in [-2196.0, -2210.0]:
		_add_box(Vector3(X0 - 13.5, -38.0, cz), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
		_add_box(Vector3(X0 + 13.5, -38.0, cz), Vector3(2.4, 18.0, 2.4), _mat_dark_concrete)
	_add_box(Vector3(X0, -37.0, -2225.5), Vector3(34.0, 22.0, 3.0), _mat_dark_concrete)


func _build_ambient_brutalist_skyline() -> void:
	var monoliths := [
		[Vector3(-108.0, 18.0, -80.0), Vector3(24.0, 90.0, 28.0)],
		[Vector3(112.0, 24.0, -95.0), Vector3(28.0, 110.0, 24.0)],
		[Vector3(-340.0, 10.0, -240.0), Vector3(28.0, 130.0, 36.0)],
		[Vector3(-190.0, 15.0, -380.0), Vector3(26.0, 140.0, 34.0)],
		[Vector3(-355.0, 5.0, -540.0), Vector3(28.0, 140.0, 32.0)],
		[Vector3(-535.0, -15.0, -655.0), Vector3(32.0, 160.0, 38.0)],
		[Vector3(-380.0, -18.0, -805.0), Vector3(28.0, 150.0, 36.0)],
		[Vector3(-535.0, -15.0, -910.0), Vector3(32.0, 165.0, 36.0)],
		[Vector3(-535.0, -20.0, -1140.0), Vector3(34.0, 175.0, 38.0)],
		[Vector3(-378.0, -15.0, -1260.0), Vector3(30.0, 180.0, 36.0)],
		[Vector3(-530.0, -25.0, -1455.0), Vector3(34.0, 195.0, 38.0)],
		[Vector3(-695.0, -25.0, -1490.0), Vector3(36.0, 200.0, 42.0)],
		[Vector3(-525.0, -30.0, -1690.0), Vector3(34.0, 210.0, 38.0)],
		[Vector3(-695.0, -30.0, -1730.0), Vector3(36.0, 215.0, 40.0)],
		[Vector3(-515.0, -45.0, -1990.0), Vector3(36.0, 225.0, 42.0)],
		[Vector3(-710.0, -50.0, -2190.0), Vector3(38.0, 230.0, 44.0)],
		[Vector3(-510.0, -50.0, -2340.0), Vector3(36.0, 235.0, 42.0)],
		[Vector3(-440.0, -60.0, -2545.0), Vector3(44.0, 245.0, 34.0)],
		[Vector3(-240.0, -60.0, -2550.0), Vector3(44.0, 250.0, 36.0)],
		[Vector3(35.0, -50.0, -2442.0), Vector3(32.0, 260.0, 84.0)],
		[Vector3(195.0, 18.0, -220.0), Vector3(30.0, 145.0, 36.0)],
		[Vector3(335.0, 12.0, -280.0), Vector3(28.0, 150.0, 34.0)],
		[Vector3(185.0, 8.0, -480.0), Vector3(32.0, 170.0, 38.0)],
		[Vector3(365.0, 0.0, -680.0), Vector3(34.0, 180.0, 40.0)],
		[Vector3(535.0, -4.0, -760.0), Vector3(36.0, 195.0, 42.0)],
		[Vector3(355.0, -10.0, -960.0), Vector3(34.0, 195.0, 38.0)],
		[Vector3(538.0, -14.0, -1100.0), Vector3(38.0, 210.0, 42.0)],
		[Vector3(538.0, -18.0, -1300.0), Vector3(38.0, 225.0, 44.0)],
		[Vector3(65.0, -24.0, -1480.0), Vector3(36.0, 235.0, 48.0)],
		[Vector3(335.0, -28.0, -1680.0), Vector3(38.0, 240.0, 44.0)],
		[Vector3(62.0, -30.0, -1880.0), Vector3(38.0, 245.0, 46.0)],
		[Vector3(335.0, -32.0, -2140.0), Vector3(40.0, 250.0, 48.0)],
		[Vector3(58.0, -34.0, -2340.0), Vector3(38.0, 255.0, 46.0)],
		[Vector3(365.0, -36.0, -2520.0), Vector3(42.0, 260.0, 50.0)],
		[Vector3(266.0, -30.0, -2715.0), Vector3(84.0, 270.0, 34.0)],
		[Vector3(640.0, 10.0, -395.0), Vector3(34.0, 195.0, 52.0)],
		[Vector3(920.0, 10.0, -395.0), Vector3(34.0, 195.0, 52.0)],
		[Vector3(650.0, -8.0, -760.0), Vector3(36.0, 210.0, 56.0)],
		[Vector3(910.0, -8.0, -760.0), Vector3(36.0, 210.0, 56.0)],
		[Vector3(635.0, 0.0, -1138.0), Vector3(38.0, 220.0, 58.0)],
		[Vector3(925.0, 0.0, -1138.0), Vector3(38.0, 220.0, 58.0)],
		[Vector3(640.0, -16.0, -1560.0), Vector3(40.0, 235.0, 62.0)],
		[Vector3(920.0, -16.0, -1560.0), Vector3(40.0, 235.0, 62.0)],
		[Vector3(630.0, -8.0, -1978.0), Vector3(42.0, 245.0, 64.0)],
		[Vector3(930.0, -8.0, -1978.0), Vector3(42.0, 245.0, 64.0)],
		[Vector3(780.0, -14.0, -2315.0), Vector3(96.0, 265.0, 38.0)],
	]
	for m in monoliths:
		_add_visual_box(m[0], m[1], _mat_dark_concrete)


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
	return body


func _add_visual_box(center: Vector3, size: Vector3, mat: Material, parent_override: Node3D = null) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Monolith"
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	mesh_inst.position = center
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

	_current_parent.add_child(body)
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
	course_title: String = "COURSE 1"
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
	area.set(&"respawn_offset", Vector3(0.0, 1.4, 1.5))
	area.set(&"respawn_yaw_deg", yaw_deg)
	_current_parent.add_child(area)

	var lp := _add_box(Vector3(-half_w - 0.68, height * 0.5, 0.0), Vector3(1.3, height, 1.55), mat, Vector3.ZERO, area)
	lp.name = "LeftPillar"
	var rp := _add_box(Vector3(half_w + 0.68, height * 0.5, 0.0), Vector3(1.3, height, 1.55), mat, Vector3.ZERO, area)
	rp.name = "RightPillar"
	var lintel := _add_box(Vector3(0.0, height + 0.67, 0.0), Vector3(width + 2.7, 1.3, 1.38), mat, Vector3.ZERO, area)
	lintel.name = "Lintel"

	if not Engine.is_editor_hint() or _is_baking:
		var col := CollisionShape3D.new()
		col.name = "TriggerShape"
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, height, 3.0)
		col.shape = shape
		col.position = Vector3(0.0, height * 0.5, 0.0)
		area.add_child(col)


func _add_sign(pos: Vector3, text: String, yaw_deg: float = 0.0, font_size: int = 24) -> void:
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


func _add_grind_rail(points: Array[Vector3], rail_col: Color = Color(0.18, 0.94, 1.0)) -> GrindRail:
	var rail := GrindRail.new()
	rail.name = "GrindRail"
	rail.rail_color = rail_col
	_current_parent.add_child(rail)
	rail.set_points_world(points, 0.42)
	return rail


func _add_grapple_anchor(pos: Vector3, scale_val: float = 1.0) -> GrappleAnchor:
	var anchor := GrappleAnchor.new()
	anchor.name = "GrappleAnchor"
	anchor.position = pos
	anchor.anchor_scale = scale_val
	_current_parent.add_child(anchor)
	return anchor


func _add_perk_pickup(pos: Vector3, p_type: int, respawn_sec: float = 4.0, scale_val: float = 1.0) -> PerkPickup:
	var pickup := PerkPickup.new()
	pickup.name = "PerkPickup_" + PlayerController.get_perk_name(p_type).replace(" ", "")
	pickup.position = pos
	pickup.perk_type = p_type
	pickup.respawn_time = respawn_sec
	pickup.pickup_scale = scale_val
	_current_parent.add_child(pickup)
	return pickup


func _add_speed_arrestor(pos: Vector3, sz: Vector3, min_spd: float = 20.0, max_spd: float = 30.0) -> SpeedArrestor:
	var gate := SpeedArrestor.new()
	gate.name = "SpeedArrestor"
	gate.position = pos
	gate.field_size = sz
	gate.min_exit_speed = min_spd
	gate.max_exit_speed = max_spd
	_current_parent.add_child(gate)
	return gate


func _add_enemy(pos: Vector3, e_type: int, aid: String = "", p_rad: float = 8.5, respawn_s: float = 0.0, vert_range: float = 0.0, spawn_on_enter: bool = false) -> KineticEnemy:
	var e := KineticEnemy.new()
	e.name = "KineticEnemy_" + str(e_type)
	e.position = pos
	e.enemy_type = e_type
	e.arena_id = aid
	e.patrol_radius = p_rad
	e.respawn_on_death_sec = respawn_s
	e.vertical_range = vert_range
	e.spawn_on_arena_enter = spawn_on_enter
	_current_parent.add_child(e)
	return e


func _add_arena_trigger(pos: Vector3, sz: Vector3, aid: String, title: String) -> Area3D:
	var trig := ARENA_TRIGGER_SCRIPT.new() as Area3D
	trig.name = "ArenaTrigger_" + aid
	trig.position = pos
	trig.set(&"arena_id", aid)
	trig.set(&"arena_title", title)
	trig.set(&"trigger_size", sz)
	_current_parent.add_child(trig)
	return trig


func _add_void_updraft(pos: Vector3, sz: Vector3, ret_target: Vector3, up_spd: float, cost: float) -> Area3D:
	var updraft := VOID_UPDRAFT_SCRIPT.new() as Area3D
	updraft.name = "VoidUpdraft"
	updraft.position = pos
	updraft.set(&"field_size", sz)
	updraft.set(&"return_target", ret_target)
	updraft.set(&"launch_up_speed", up_spd)
	updraft.set(&"hp_cost", cost)
	_current_parent.add_child(updraft)
	return updraft


func _add_arena_barrier(pos: Vector3, sz: Vector3, aid: String, lbl: String) -> ArenaBarrier:
	var b := ArenaBarrier.new()
	b.name = "ArenaBarrier_" + aid
	b.position = pos
	b.barrier_size = sz
	b.arena_id = aid
	b.barrier_label = lbl
	_current_parent.add_child(b)
	return b
