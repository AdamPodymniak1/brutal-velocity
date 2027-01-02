extends Node


const SETTINGS_PATH := "user://settings.cfg"
const RECORDS_PATH := "user://records.cfg"
const GHOST_PATH_FMT := "user://ghost_course_%d.bin"
const STORY_LEVELS: Dictionary = {
	"tutorial": {"story_id": 90001, "speedrun_id": 90002, "beaten_key": "tutorial_beaten"},
	"level2": {"story_id": 90003, "speedrun_id": 90004, "beaten_key": "level2_beaten"},
	"level3": {"story_id": 90005, "speedrun_id": 90006, "beaten_key": "level3_beaten"},
	"level4": {"story_id": 90007, "speedrun_id": 90008, "beaten_key": "level4_beaten"},
	"level5": {"story_id": 90009, "speedrun_id": 90010, "beaten_key": "level5_beaten"},
	"level6": {"story_id": 90011, "speedrun_id": 90012, "beaten_key": "level6_beaten"},
	"level7": {"story_id": 90013, "speedrun_id": 90014, "beaten_key": "level7_beaten"},
	"level8": {"story_id": 90015, "speedrun_id": 90016, "beaten_key": "level8_beaten"},
	"level9": {"story_id": 90017, "speedrun_id": 90018, "beaten_key": "level9_beaten"},
	"level10": {"story_id": 90019, "speedrun_id": 90020, "beaten_key": "level10_beaten"},
	"level11": {"story_id": 90021, "speedrun_id": 90022, "beaten_key": "level11_beaten"},
	"level12": {"story_id": 90023, "speedrun_id": 90024, "beaten_key": "level12_beaten"},
}
const CUSTOM_LEVELS_PATH := "res://levels/custom_levels.json"

const UPGRADES_PATH := "user://brutal_velocity_unlocks.cfg"
const UPGRADE_DOUBLE_JUMP := "double_jump"
const UPGRADE_GRAPPLE := "grapple"
const UPGRADE_SPIKES := "spikes"
const UPGRADE_NAMES: Dictionary = {
	UPGRADE_DOUBLE_JUMP: "DOUBLE JUMP",
	UPGRADE_GRAPPLE: "GRAPPLING HOOK",
	UPGRADE_SPIKES: "SPIKED BOOTS",
}
const UPGRADES_OWNED_BY_DEFAULT := true

const MAP_LIST: Array[Dictionary] = [
	{
		"id": "tutorial",
		"course_id": -1,
		"name": "TUTORIAL",
		"location_title": "RESIDENTIAL AREA",
		"sector_tag": "2137 KM FROM THE MINISTRY",
		"subtitle": "TRAINING",
		"scene": "res://scenes/maps/tutorial.tscn",
		"is_course": false,
		"upgrades": [],
	},
	{
		"id": "level2",
		"course_id": -2,
		"name": "LEVEL 1",
		"location_title": "SANATORIUM",
		"sector_tag": "2136 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_2.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP],
	},
	{
		"id": "level3",
		"course_id": -3,
		"name": "LEVEL 2",
		"location_title": "YOUNG CATERPILLAR",
		"sector_tag": "2135 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_3.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP],
	},
	{
		"id": "level4",
		"course_id": -4,
		"name": "WIP 1",
		"location_title": "WIP",
		"sector_tag": "2134 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_4.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP],
	},
	{
		"id": "level5",
		"course_id": -5,
		"name": "WIP 2",
		"location_title": "WIP",
		"sector_tag": "2133 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_5.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP],
	},
	{
		"id": "level6",
		"course_id": -6,
		"name": "LEVEL 5",
		"location_title": "OLD CATERPILLAR",
		"sector_tag": "2132 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_6.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE],
	},
	{
		"id": "level7",
		"course_id": -7,
		"name": "LEVEL 6",
		"location_title": "BUNKER",
		"sector_tag": "2131 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_7.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE],
	},
	{
		"id": "level8",
		"course_id": -8,
		"name": "LEVEL 7",
		"location_title": "DEEP BUNKER",
		"sector_tag": "2130 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_8.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE],
	},
	{
		"id": "level9",
		"course_id": -9,
		"name": "LEVEL 8",
		"location_title": "DEEPEST BUNKER",
		"sector_tag": "2129 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_9.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE],
	},
	{
		"id": "level10",
		"course_id": -10,
		"name": "LEVEL 9",
		"location_title": "EMPTIED FOODHOUSE",
		"sector_tag": "2128 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_10.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE, UPGRADE_SPIKES],
	},
	{
		"id": "level11",
		"course_id": -11,
		"name": "LEVEL 10",
		"location_title": "FROZEN ESTATE",
		"sector_tag": "2127 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_11.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE, UPGRADE_SPIKES],
	},
	{
		"id": "level12",
		"course_id": -12,
		"name": "LEVEL 11",
		"location_title": "NORTHERN LIGHTS",
		"sector_tag": "2126 KM FROM THE MINISTRY",
		"subtitle": "",
		"scene": "res://scenes/maps/level_12.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE, UPGRADE_SPIKES],
	},
	{
		"id": "sandbox",
		"course_id": 0,
		"name": "SANDBOX",
		"location_title": "SANDBOX",
		"sector_tag": "",
		"subtitle": "",
		"scene": "res://scenes/maps/sandbox.tscn",
		"is_course": false,
		"upgrades": [UPGRADE_DOUBLE_JUMP, UPGRADE_GRAPPLE, UPGRADE_SPIKES],
	},
]

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const REBIND_ACTIONS: Array[Dictionary] = [
	{"action": "move_forward", "label": "MOVE FORWARD"},
	{"action": "move_backward", "label": "MOVE BACKWARD"},
	{"action": "move_left", "label": "STRAFE LEFT"},
	{"action": "move_right", "label": "STRAFE RIGHT"},
	{"action": "jump", "label": "JUMP / DOUBLE JUMP"},
	{"action": "slide", "label": "SLIDE / SLAM"},
	{"action": "grapple_tether", "label": "GRAPPLE TETHER"},
	{"action": "use_perk", "label": "FIRE / DRAW GUN"},
	{"action": "activate_perk", "label": "USE PERK"},
	{"action": "throw_weapon", "label": "THROW WEAPON"},
	{"action": "melee_kick", "label": "WALL / MELEE KICK"},
	{"action": "perk_next", "label": "NEXT PERK"},
	{"action": "restart", "label": "CHECKPOINT / HOLD: RESTART LEVEL"},
	{"action": "toggle_hud", "label": "TOGGLE HUD"},
	{"action": "toggle_audio", "label": "MUTE AUDIO"},
	{"action": "open_cassette", "label": "CASSETTE PLAYER"},
]

const BASE_BUS_DB: Dictionary = {
	"Master": 0.0,
	"Music": 0.0,
	"SFX_Weapons": 3.5,
	"SFX_Foley": -5.5,
	"SFX_World": -4.5,
	"Ambience": -6.5,
}

var master_volume: float = 1.0
var music_volume: float = 1.0
var weapons_volume: float = 1.0
var foley_volume: float = 1.0
var world_volume: float = 1.0
var ambience_volume: float = 1.0

enum GraphicsMode {
	ULTRA_PERF = 0,
	OPTIMIZED = 1,
	ORIGINAL = 2,
}

var window_mode: int = 0
var screen_resolution: Vector2i = Vector2i(1600, 900)
var mouse_sensitivity: float = 0.0022
var graphics_mode: int = GraphicsMode.ULTRA_PERF
var vsync_enabled: bool = true
var show_perf_overlay: bool = false
var speed_fx_scale: float = 1.0

var ghost_enabled: bool = false
var speedrun_mode: bool = false
var is_restarting: bool = false
var tape_voice: AudioStreamPlayer
var tape_left: Dictionary = {}
var music_tip_seen: bool = false
var limit_upgrades: bool = true
var owned_upgrades: Dictionary = {}
var beaten_levels: Dictionary = {}
var current_map_id: String = "sandbox"
var best_times: Dictionary = {1: -1.0, 2: -1.0, 3: -1.0}
var custom_maps: Array[Dictionary] = []

var _default_keybinds: Dictionary = {}
var _ui_click_player: AudioStreamPlayer
var _ui_pause_player: AudioStreamPlayer
var _pixel_font_reg: Font
var _pixel_font_bold: Font

var _shader_pairs: Array[Array] = []
var _last_applied_scene: Node = null
var _perf_layer: CanvasLayer
var _perf_panel: PanelContainer
var _perf_label: Label
var _fps_accum: float = 0.0
var _fps_frames: int = 0
var _fps_display: float = 0.0
var _ms_display: float = 0.0

var _loading_layer: CanvasLayer
var _loading_label: Label
var _loading_bar: ProgressBar
var _loading_scene_path: String = ""
var _loading_queue: PackedStringArray = []
var _loading_done: int = 0
var _loading_kept: Array[Resource] = []

var _pso_prewarmed: bool = false
var _pso_rig: Node3D = null
var _pso_frames_left: int = 0

signal settings_changed
signal records_changed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_extra_actions()
	_capture_default_keybinds()
	_setup_ui_audio()
	_init_graphics_shader_pairs()
	_setup_perf_overlay()
	_setup_loading_overlay()
	load_custom_levels()
	load_settings()
	load_upgrades()
	load_records()
	apply_display_settings()
	apply_audio_volumes()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	call_deferred(&"apply_graphics_settings")


func _exit_tree() -> void:
	if _ui_click_player != null and is_instance_valid(_ui_click_player):
		_ui_click_player.stop()
		_ui_click_player.stream = null
	if _ui_pause_player != null and is_instance_valid(_ui_pause_player):
		_ui_pause_player.stop()
		_ui_pause_player.stream = null


func _init_graphics_shader_pairs() -> void:
	var pair_paths := [
		["res://shaders/brutalist_grid.gdshader", "res://shaders/legacy/brutalist_grid.gdshader"],
		["res://shaders/surface_brush_patch.gdshader", "res://shaders/legacy/surface_brush_patch.gdshader"],
		["res://shaders/wild_grass.gdshader", "res://shaders/legacy/wild_grass.gdshader"],
		["res://shaders/psx_camera.gdshader", "res://shaders/legacy/psx_camera.gdshader"],
		["res://shaders/kinetic_post.gdshader", "res://shaders/legacy/kinetic_post.gdshader"],
	]
	_shader_pairs.clear()
	for p in pair_paths:
		var opt_s := ResourceLoader.load(p[0]) as Shader if ResourceLoader.exists(p[0]) else null
		var leg_s := ResourceLoader.load(p[1]) as Shader if ResourceLoader.exists(p[1]) else null
		if opt_s != null and leg_s != null:
			_shader_pairs.append([opt_s, leg_s])


func _setup_perf_overlay() -> void:
	_perf_layer = CanvasLayer.new()
	_perf_layer.name = "PerfCompareLayer"
	_perf_layer.layer = 90
	add_child(_perf_layer)

	_perf_panel = PanelContainer.new()
	_perf_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_panel.anchor_left = 1.0
	_perf_panel.anchor_right = 1.0
	_perf_panel.anchor_top = 0.0
	_perf_panel.anchor_bottom = 0.0
	_perf_panel.offset_left = -178.0
	_perf_panel.offset_right = -22.0
	_perf_panel.offset_top = 66.0
	_perf_panel.offset_bottom = 96.0
	_perf_panel.add_theme_stylebox_override(&"panel", make_pixel_panel_style(Color(0.06, 0.07, 0.075, 0.78), Color(0.56, 0.58, 0.57, 0.48), 6))
	_perf_panel.visible = false
	_perf_layer.add_child(_perf_panel)

	_perf_label = Label.new()
	_perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_perf_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_perf_label.add_theme_font_override(&"font", get_pixel_font(true))
	_perf_label.add_theme_font_size_override(&"font_size", 11)
	_perf_label.add_theme_color_override(&"font_color", Color(0.86, 0.87, 0.84, 0.94))
	_perf_panel.add_child(_perf_label)


func _setup_loading_overlay() -> void:
	_loading_layer = CanvasLayer.new()
	_loading_layer.name = "LoadingOverlayLayer"
	_loading_layer.layer = 100
	_loading_layer.visible = false
	add_child(_loading_layer)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.045, 0.05, 0.96)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_loading_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_layer.add_child(center)

	var card := RationCard.make(RationCard.GREEN, "0021370", 18.0)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(420.0, 0.0)
	vbox.add_theme_constant_override(&"separation", 14)
	card.add_child(vbox)

	_loading_label = RationCard.make_text("LOADING...", 16)
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_loading_label)

	_loading_bar = ProgressBar.new()
	_loading_bar.min_value = 0.0
	_loading_bar.max_value = 100.0
	_loading_bar.value = 0.0
	_loading_bar.show_percentage = false
	_loading_bar.custom_minimum_size = Vector2(420.0, 18.0)
	_loading_bar.add_theme_stylebox_override(&"background", CouponStyle.make(Color(1.0, 0.98, 0.90, 0.35), RationCard.INK, Vector2.ZERO))
	_loading_bar.add_theme_stylebox_override(&"fill", CouponStyle.make(RationCard.RED, RationCard.RED.darkened(0.35), Vector2.ZERO, 0.0, true))
	vbox.add_child(_loading_bar)


func _start_pso_prewarm(cam: Camera3D) -> void:
	if _pso_prewarmed or cam == null or not is_instance_valid(cam):
		return
	if DisplayServer.get_name() == "headless":
		_pso_prewarmed = true
		return
	_pso_prewarmed = true

	# Pre-populate 2.5D sprite & grass texture caches so first spawns never hit disk
	for et in range(9):
		Sprite25DAtlas.get_abstract_enemy_textures(et)
	for pk in ["smg", "sniper", "shotgun", "rocket", "doublebarrel", "gravorb", "needler", "orbital", "railgun", "enemy_bolt", "enemy_heavy", "enemy_seeker"]:
		Sprite25DAtlas.get_projectile_tex(pk)
	for wt in range(9):
		Sprite25DAtlas.get_weapon_textures(wt)
	BrushGrassPatch._get_shared_mat()

	var rig := Node3D.new()
	rig.name = "PSOPrewarmRig"
	rig.position = Vector3(0.0, 0.0, -2.5)
	rig.scale = Vector3.ONE * 0.001
	cam.add_child(rig)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 0.5, 0.5)

	# 1. Warm all gameplay custom shaders
	var shader_paths := [
		"res://shaders/enemy_spawn_25d.gdshader",
		"res://shaders/shield_aura_25d.gdshader",
		"res://shaders/enemy_disintegrate.gdshader",
		"res://shaders/proj_25d_billboard.gdshader",
		"res://shaders/tracer_25d.gdshader",
		"res://shaders/arena_gate.gdshader",
		"res://shaders/seethrough_bayer.gdshader",
		"res://shaders/wild_grass.gdshader",
		"res://shaders/surface_brush_patch.gdshader",
		"res://shaders/brutalist_grid.gdshader",
		"res://shaders/red_sprite_lightning.gdshader",
	]
	for sp in shader_paths:
		if ResourceLoader.exists(sp):
			var sh := ResourceLoader.load(sp) as Shader
			if sh != null:
				var mi := MeshInstance3D.new()
				mi.mesh = quad
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var sm := ShaderMaterial.new()
				sm.shader = sh
				mi.material_override = sm
				rig.add_child(mi)

	# 2. Warm Conjured Concrete Platform transparent+emissive PBR material
	var plat_mi := MeshInstance3D.new()
	plat_mi.mesh = box
	plat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plat_mat := StandardMaterial3D.new()
	plat_mat.albedo_color = Color(0.78, 0.77, 0.73, 1.0)
	plat_mat.albedo_texture = load("res://assets/textures/megastructure/concrete_floor_worn_001_diff.jpg") as Texture2D
	plat_mat.uv1_triplanar = true
	plat_mat.roughness = 0.92
	plat_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plat_mi.material_override = plat_mat
	rig.add_child(plat_mi)

	# 3. Warm unshaded transparent billboard & double-sided ring & opaque chip FX materials
	var fx_bill_mi := MeshInstance3D.new()
	fx_bill_mi.mesh = quad
	fx_bill_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fx_bill := StandardMaterial3D.new()
	fx_bill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fx_bill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx_bill.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fx_bill.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fx_bill_mi.material_override = fx_bill
	rig.add_child(fx_bill_mi)

	var fx_ring_mi := MeshInstance3D.new()
	fx_ring_mi.mesh = quad
	fx_ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fx_ring := StandardMaterial3D.new()
	fx_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fx_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx_ring.cull_mode = BaseMaterial3D.CULL_DISABLED
	fx_ring.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fx_ring_mi.material_override = fx_ring
	rig.add_child(fx_ring_mi)

	var fx_chip_mi := MeshInstance3D.new()
	fx_chip_mi.mesh = box
	fx_chip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fx_chip := StandardMaterial3D.new()
	fx_chip.roughness = 0.85
	fx_chip_mi.material_override = fx_chip
	rig.add_child(fx_chip_mi)

	# 4. Warm Sprite3D PSOs (thrown weapons BILLBOARD_ENABLED + enemies BILLBOARD_FIXED_Y)
	var sample_tex := Sprite25DAtlas.get_projectile_tex("smg")
	if sample_tex != null:
		for bmode in [BaseMaterial3D.BILLBOARD_ENABLED, BaseMaterial3D.BILLBOARD_FIXED_Y]:
			var s3 := Sprite3D.new()
			s3.texture = sample_tex
			s3.billboard = bmode
			s3.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			s3.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			s3.shaded = true
			s3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rig.add_child(s3)

	# 5. Warm GPUParticles3D + ParticleProcessMaterial PSO
	var gp := GPUParticles3D.new()
	gp.amount = 1
	gp.lifetime = 0.2
	gp.emitting = true
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.process_material = ParticleProcessMaterial.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(0.1, 0.1)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pmat.vertex_color_use_as_albedo = true
	pq.material = pmat
	gp.draw_pass_1 = pq
	rig.add_child(gp)

	_pso_rig = rig
	_pso_frames_left = 4


func _on_viewport_size_changed() -> void:
	apply_graphics_settings()


func _process(delta: float) -> void:
	var tree := get_tree()
	if not _loading_scene_path.is_empty():
		_step_loading(tree)

	if _pso_rig != null:
		_pso_frames_left -= 1
		if _pso_frames_left <= 0:
			if is_instance_valid(_pso_rig):
				_pso_rig.queue_free()
			_pso_rig = null

	if tree != null:
		var cs := tree.current_scene
		if cs != null and cs != _last_applied_scene:
			_last_applied_scene = cs
			apply_graphics_settings()
			call_deferred(&"apply_graphics_settings")
			if not _pso_prewarmed and get_viewport() != null:
				var cam := get_viewport().get_camera_3d()
				if cam != null:
					_start_pso_prewarm(cam)

	if _perf_panel != null and _perf_panel.visible:
		var top_y := 66.0
		if KineticHUD.instance != null and not KineticHUD.instance.minimal_ui:
			top_y = 118.0
		if absf(_perf_panel.offset_top - top_y) > 0.5:
			_perf_panel.offset_top = top_y
			_perf_panel.offset_bottom = top_y + 30.0
		_fps_accum += delta
		_fps_frames += 1
		if _fps_accum >= 0.25:
			_fps_display = float(_fps_frames) / _fps_accum
			_ms_display = (_fps_accum / float(_fps_frames)) * 1000.0
			_fps_accum = 0.0
			_fps_frames = 0
			_refresh_perf_label()


func _update_perf_overlay_visibility() -> void:
	if _perf_panel == null:
		return
	_perf_panel.visible = show_perf_overlay
	if show_perf_overlay:
		_refresh_perf_label()


func get_graphics_mode_label(mode: int = -1) -> String:
	var m := graphics_mode if mode < 0 else mode
	match m:
		GraphicsMode.ULTRA_PERF:
			return "ULTRA PERF"
		GraphicsMode.OPTIMIZED:
			return "OPTIMIZED"
		_:
			return "ORIGINAL (LEGACY)"


func _refresh_perf_label() -> void:
	if _perf_label == null:
		return
	var fps_val := _fps_display if _fps_display > 0.1 else float(Engine.get_frames_per_second())
	var ms_val := _ms_display if _ms_display > 0.01 else (1000.0 / maxf(fps_val, 1.0))
	_perf_label.text = "%3.0f FPS  %.1fms" % [fps_val, ms_val]
	var col := Color(0.56, 0.88, 0.68, 0.96) if fps_val >= 55.0 else (Color(0.90, 0.74, 0.36, 0.96) if fps_val >= 35.0 else Color(0.88, 0.36, 0.30, 0.96))
	_perf_label.add_theme_color_override(&"font_color", col)


func set_graphics_mode(mode: Variant, _show_toast: bool = false) -> void:
	if mode is bool:
		graphics_mode = GraphicsMode.ULTRA_PERF if (mode as bool) else GraphicsMode.ORIGINAL
	else:
		graphics_mode = clampi(int(mode), 0, 2)
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func apply_graphics_settings() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var vp := get_viewport()
	if vp != null:
		var win := get_window()
		if win != null:
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if graphics_mode == GraphicsMode.ORIGINAL else Window.CONTENT_SCALE_MODE_VIEWPORT
		var render_w := maxi(1, int(roundf(vp.get_visible_rect().size.x)))
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		if graphics_mode == GraphicsMode.ULTRA_PERF:
			vp.scaling_3d_scale = clampf(960.0 / float(render_w), 0.50, 1.0)
			vp.msaa_3d = Viewport.MSAA_DISABLED
		elif graphics_mode == GraphicsMode.OPTIMIZED:
			vp.scaling_3d_scale = clampf(960.0 / float(render_w), 0.75, 1.0)
			vp.msaa_3d = Viewport.MSAA_2X
		else:
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_4X

	if graphics_mode == GraphicsMode.ULTRA_PERF:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 1, 50.0, 300.0)
		RenderingServer.directional_shadow_atlas_set_size(1024, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	elif graphics_mode == GraphicsMode.OPTIMIZED:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	else:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, false, 0.5, 2, 50.0, 300.0)
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)

	var tree := get_tree()
	if tree != null and tree.root != null:
		var visited_mats: Dictionary = {}
		_apply_graphics_to_subtree(tree.root, visited_mats)

	_update_perf_overlay_visibility()


func _swap_shader_material(mat: Material, visited: Dictionary) -> void:
	if not (mat is ShaderMaterial):
		return
	var sm := mat as ShaderMaterial
	var iid := sm.get_instance_id()
	if visited.has(iid):
		return
	visited[iid] = true
	var cur := sm.shader
	if cur == null:
		return
	var use_opt := (graphics_mode != GraphicsMode.ORIGINAL)
	for pair in _shader_pairs:
		var opt_s := pair[0] as Shader
		var leg_s := pair[1] as Shader
		if cur == opt_s or cur == leg_s:
			var want := opt_s if use_opt else leg_s
			if cur != want:
				sm.shader = want
			return


func _apply_graphics_to_subtree(node: Node, visited_mats: Dictionary) -> void:
	if node is DirectionalLight3D:
		var dl := node as DirectionalLight3D
		if graphics_mode == GraphicsMode.ULTRA_PERF:
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			dl.directional_shadow_max_distance = 135.0
			dl.directional_shadow_blend_splits = false
		elif graphics_mode == GraphicsMode.OPTIMIZED:
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			dl.directional_shadow_max_distance = 165.0
			dl.directional_shadow_blend_splits = false
		else:
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			dl.directional_shadow_max_distance = 240.0
			dl.directional_shadow_blend_splits = true
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != null:
			_swap_shader_material(mi.material_override, visited_mats)
		if mi.mesh != null:
			var sc := mi.mesh.get_surface_count()
			for i in range(sc):
				var ov := mi.get_surface_override_material(i)
				if ov != null:
					_swap_shader_material(ov, visited_mats)
				var sm := mi.mesh.surface_get_material(i)
				if sm != null:
					_swap_shader_material(sm, visited_mats)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if mmi.material_override != null:
			_swap_shader_material(mmi.material_override, visited_mats)
		if mmi.multimesh != null and mmi.multimesh.mesh != null:
			var sc2 := mmi.multimesh.mesh.get_surface_count()
			for i in range(sc2):
				var sm2 := mmi.multimesh.mesh.surface_get_material(i)
				if sm2 != null:
					_swap_shader_material(sm2, visited_mats)
	elif node is CanvasItem:
		var ci := node as CanvasItem
		if ci.material != null:
			_swap_shader_material(ci.material, visited_mats)

	for child in node.get_children():
		_apply_graphics_to_subtree(child, visited_mats)


func _setup_ui_audio() -> void:
	if AudioServer.get_bus_index(&"Music") == -1:
		var m_idx := AudioServer.bus_count
		AudioServer.add_bus(m_idx)
		AudioServer.set_bus_name(m_idx, &"Music")
		AudioServer.set_bus_send(m_idx, &"Master")

	_ui_click_player = AudioStreamPlayer.new()
	_ui_click_player.bus = &"Master"
	_ui_click_player.volume_db = -8.0
	if ResourceLoader.exists("res://assets/audio/world/ui_click.ogg"):
		_ui_click_player.stream = ResourceLoader.load("res://assets/audio/world/ui_click.ogg") as AudioStream
	add_child(_ui_click_player)

	_ui_pause_player = AudioStreamPlayer.new()
	_ui_pause_player.bus = &"Master"
	_ui_pause_player.volume_db = -6.0
	if ResourceLoader.exists("res://assets/audio/world/ui_pause.ogg"):
		_ui_pause_player.stream = ResourceLoader.load("res://assets/audio/world/ui_pause.ogg") as AudioStream
	add_child(_ui_pause_player)


func play_ui_click(pitch: float = 1.0) -> void:
	if _ui_click_player != null and _ui_click_player.stream != null:
		_ui_click_player.pitch_scale = pitch
		_ui_click_player.play()


func play_ui_pause(opening: bool) -> void:
	if _ui_pause_player != null and _ui_pause_player.stream != null:
		_ui_pause_player.pitch_scale = 0.92 if opening else 1.12
		_ui_pause_player.play()


func get_pixel_font(bold: bool = false) -> Font:
	if bold:
		if _pixel_font_bold == null:
			_pixel_font_bold = _load_crisp_font("res://assets/fonts/Silkscreen-Bold.ttf")
		return _pixel_font_bold
	if _pixel_font_reg == null:
		_pixel_font_reg = _load_crisp_font("res://assets/fonts/Silkscreen-Regular.ttf")
	return _pixel_font_reg


func _load_crisp_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var src := ResourceLoader.load(path) as FontFile
		if src != null:
			var dup := src.duplicate() as FontFile
			dup.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			dup.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			dup.hinting = TextServer.HINTING_NONE
			dup.multichannel_signed_distance_field = false
			return dup
	return ThemeDB.fallback_font


func _ensure_extra_actions() -> void:
	if not InputMap.has_action("open_cassette"):
		InputMap.add_action("open_cassette")
		var ev := InputEventKey.new()
		ev.keycode = KEY_G
		ev.physical_keycode = KEY_G
		InputMap.action_add_event("open_cassette", ev)


func _capture_default_keybinds() -> void:
	_default_keybinds.clear()
	for entry in REBIND_ACTIONS:
		var act: String = entry["action"]
		var list: Array[InputEvent] = []
		if InputMap.has_action(act):
			for ev in InputMap.action_get_events(act):
				list.append(ev.duplicate())
		_default_keybinds[act] = list


func load_custom_levels() -> void:
	custom_maps.clear()
	if not FileAccess.file_exists(CUSTOM_LEVELS_PATH):
		return
	var f := FileAccess.open(CUSTOM_LEVELS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		for item in (parsed as Array):
			if item is Dictionary:
				var d := item as Dictionary
				var scene_p := String(d.get("scene", ""))
				if not scene_p.is_empty() and ResourceLoader.exists(scene_p):
					custom_maps.append(d)


func save_custom_levels() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_LEVELS_PATH.get_base_dir()))
	var f := FileAccess.open(CUSTOM_LEVELS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(custom_maps, "\t"))
	f.close()


func register_custom_level(info: Dictionary) -> void:
	load_custom_levels()
	var mid := String(info.get("id", ""))
	var replaced := false
	for i in range(custom_maps.size()):
		if String(custom_maps[i].get("id", "")) == mid:
			custom_maps[i] = info
			replaced = true
			break
	if not replaced:
		custom_maps.append(info)
	save_custom_levels()
	var cid := int(info.get("course_id", 0))
	if cid >= 1 and not best_times.has(cid):
		best_times[cid] = -1.0
	records_changed.emit()


func get_all_maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in MAP_LIST:
		out.append(m)
	for cm in custom_maps:
		out.append(cm)
	return out


func get_all_course_ids() -> Array[int]:
	var out: Array[int] = []
	for cm in custom_maps:
		var cid := int(cm.get("course_id", 0))
		if cid >= 1 and not out.has(cid):
			out.append(cid)
	return out


func get_all_record_ids() -> Array[int]:
	var out := get_all_course_ids()
	for map_id: String in STORY_LEVELS:
		out.append(get_story_record_id(map_id))
		out.append(get_speedrun_record_id(map_id))
	return out


func is_story_level(map_id: String) -> bool:
	return STORY_LEVELS.has(map_id)


func get_story_record_id(map_id: String) -> int:
	return int(STORY_LEVELS[map_id]["story_id"])


func get_speedrun_record_id(map_id: String) -> int:
	return int(STORY_LEVELS[map_id]["speedrun_id"])


func is_speedrun_record(record_id: int) -> bool:
	for map_id: String in STORY_LEVELS:
		if get_speedrun_record_id(map_id) == record_id:
			return true
	return false


func is_level_beaten(map_id: String) -> bool:
	return bool(beaten_levels.get(map_id, false))


func is_any_level_beaten() -> bool:
	for map_id: String in STORY_LEVELS:
		if is_level_beaten(map_id):
			return true
	return false


func is_story_speedrun(map_id: String) -> bool:
	return speedrun_mode and is_level_beaten(map_id)


func start_story_speedrun(map_id: String) -> void:
	speedrun_mode = true
	save_settings()
	load_map(map_id)


func get_next_story_level(map_id: String) -> String:
	var ids: Array = STORY_LEVELS.keys()
	var i := ids.find(map_id) + 1
	return String(ids[i]) if i > 0 and i < ids.size() else ""


func load_next_map(map_id: String) -> void:
	var next_id := get_next_story_level(map_id)
	if not next_id.is_empty():
		load_map(next_id)


func mark_level_beaten(map_id: String) -> bool:
	if is_level_beaten(map_id):
		return false
	beaten_levels[map_id] = true
	save_records()
	records_changed.emit()
	return true


func has_story_record(map_id: String) -> bool:
	var record_id := get_speedrun_record_id(map_id)
	return get_best_time(record_id) >= 0.0 or has_ghost_run(record_id)


func clear_story_records(map_id: String) -> void:
	for cid: int in [get_story_record_id(map_id), get_speedrun_record_id(map_id)]:
		best_times[cid] = -1.0
		_delete_ghost_file(cid)
	save_records()
	records_changed.emit()


func load_upgrades() -> void:
	var cfg := ConfigFile.new()
	var loaded := cfg.load(UPGRADES_PATH) == OK
	for id: String in UPGRADE_NAMES:
		owned_upgrades[id] = bool(cfg.get_value("unlocks", id, UPGRADES_OWNED_BY_DEFAULT)) if loaded else UPGRADES_OWNED_BY_DEFAULT


func owns_upgrade(id: String) -> bool:
	return bool(owned_upgrades.get(id, UPGRADES_OWNED_BY_DEFAULT))


func set_upgrade_owned(id: String, owned: bool) -> void:
	if not UPGRADE_NAMES.has(id):
		return
	owned_upgrades[id] = owned
	var cfg := ConfigFile.new()
	for uid: String in UPGRADE_NAMES:
		cfg.set_value("unlocks", uid, owns_upgrade(uid))
	cfg.save(UPGRADES_PATH)


func get_level_upgrades(info: Dictionary) -> Array:
	return info.get("upgrades", UPGRADE_NAMES.keys())


func get_map_info_by_scene(scene_path: String) -> Dictionary:
	for m in get_all_maps():
		if String(m.get("scene", "")) == scene_path:
			return m
	return {}


func is_upgrade_limited(id: String, scene_path: String) -> bool:
	return limit_upgrades and not get_level_upgrades(get_map_info_by_scene(scene_path)).has(id)


func get_next_custom_course_id() -> int:
	load_custom_levels()
	var mx := 3
	for cm in custom_maps:
		mx = maxi(mx, int(cm.get("course_id", 0)))
	return mx + 1


func get_map_info(map_id: String) -> Dictionary:
	for m in get_all_maps():
		if String(m["id"]) == map_id:
			return m
	return MAP_LIST[0]


func get_map_info_by_course_id(course_id: int) -> Dictionary:
	for map_id: String in STORY_LEVELS:
		if course_id == get_story_record_id(map_id) or course_id == get_speedrun_record_id(map_id):
			return get_map_info(map_id)
	for m in get_all_maps():
		if int(m["course_id"]) == course_id:
			return m
	return MAP_LIST[0]


func load_map(map_id: String) -> void:
	var info := get_map_info(map_id)
	var scene := get_tree().current_scene
	is_restarting = scene != null and scene.scene_file_path == String(info["scene"])
	current_map_id = String(info["id"])
	get_tree().paused = false
	Engine.time_scale = 1.0
	var scene_path: String = String(info["scene"])
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(scene_path)
		return
	if _loading_label != null:
		_loading_label.text = "LOADING %s..." % String(info.get("name", "LEVEL")).to_upper()
	if _loading_bar != null:
		_loading_bar.value = 5.0
	if _loading_layer != null:
		_loading_layer.visible = true
	_loading_queue = ResourceLoader.get_dependencies(scene_path)
	_loading_done = 0
	_loading_kept.clear()
	_loading_scene_path = scene_path


func _step_loading(tree: SceneTree) -> void:
	var until := Time.get_ticks_msec() + 24
	while _loading_done < _loading_queue.size() and Time.get_ticks_msec() < until:
		var dep := _loading_queue[_loading_done].get_slice("::", _loading_queue[_loading_done].get_slice_count("::") - 1)
		_loading_done += 1
		if ResourceLoader.exists(dep):
			_loading_kept.append(ResourceLoader.load(dep))
	if _loading_bar != null:
		_loading_bar.value = clampf(100.0 * float(_loading_done) / maxf(float(_loading_queue.size()), 1.0), 4.0, 99.0)
	if _loading_done < _loading_queue.size():
		return
	var scene_path := _loading_scene_path
	_loading_scene_path = ""
	_loading_queue = []
	var packed := ResourceLoader.load(scene_path) as PackedScene
	if _loading_layer != null:
		_loading_layer.visible = false
	if packed != null and tree != null:
		tree.change_scene_to_packed(packed)
	_loading_kept.clear()


func restart_current_map() -> void:
	is_restarting = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func return_to_main_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func quit_game() -> void:
	save_settings()
	save_records()
	get_tree().quit()


func get_safe_windowed_resolution(desired: Vector2i) -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return desired
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	var max_w := maxi(800, usable.size.x - 24)
	var max_h := maxi(600, usable.size.y - 54)
	if desired.x <= max_w and desired.y <= max_h:
		return desired
	var fallback := Vector2i(1280, 720)
	for res in RESOLUTIONS:
		if res.x <= max_w and res.y <= max_h:
			fallback = res
	return Vector2i(mini(fallback.x, max_w), mini(fallback.y, max_h))


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)
	var win := get_window()
	if win == null:
		return
	if window_mode == 0:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif window_mode == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		var scr := DisplayServer.window_get_current_screen()
		var scr_size := DisplayServer.screen_get_size(scr)
		var scr_pos := DisplayServer.screen_get_position(scr)
		DisplayServer.window_set_size(scr_size)
		DisplayServer.window_set_position(scr_pos)
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_apply_windowed_geometry()
		call_deferred("_apply_windowed_geometry")


func _apply_windowed_geometry() -> void:
	if DisplayServer.get_name() == "headless" or window_mode != 2:
		return
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	var target := get_safe_windowed_resolution(screen_resolution)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, false)
	DisplayServer.window_set_size(target)
	var px := usable.position.x + maxi(8, (usable.size.x - target.x) / 2)
	var py := usable.position.y + maxi(34, (usable.size.y - target.y) / 2)
	DisplayServer.window_set_position(Vector2i(px, py))


func _set_bus_linear(bus_name: String, lin: float) -> void:
	var idx := AudioServer.get_bus_index(StringName(bus_name))
	if idx == -1:
		return
	var clamped := clampf(lin, 0.0, 1.5)
	if clamped <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		var base_db: float = float(BASE_BUS_DB.get(bus_name, 0.0))
		AudioServer.set_bus_volume_db(idx, base_db + linear_to_db(clamped))


func apply_audio_volumes() -> void:
	_set_bus_linear("Master", master_volume)
	_set_bus_linear("Music", music_volume)
	_set_bus_linear("SFX_Weapons", weapons_volume)
	_set_bus_linear("SFX_Foley", foley_volume)
	_set_bus_linear("SFX_World", world_volume)
	_set_bus_linear("Ambience", ambience_volume)


func apply_player_settings() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var player := tree.root.find_child("Player", true, false) as PlayerController
	if player != null:
		player.mouse_sensitivity = mouse_sensitivity


func set_action_bind(action_name: String, event: InputEvent) -> void:
	if not InputMap.has_action(action_name):
		return
	InputMap.action_erase_events(action_name)
	InputMap.action_add_event(action_name, event.duplicate())
	save_settings()
	settings_changed.emit()


func reset_keybinds_to_default() -> void:
	for act in _default_keybinds.keys():
		if not InputMap.has_action(act):
			continue
		InputMap.action_erase_events(act)
		var events: Array = _default_keybinds[act]
		for ev in events:
			if ev is InputEvent:
				InputMap.action_add_event(act, (ev as InputEvent).duplicate())
	save_settings()
	settings_changed.emit()


func get_action_bind_label(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "UNBOUND"
	var evs := InputMap.action_get_events(action_name)
	if evs.is_empty():
		return "UNBOUND"
	var ev := evs[0]
	if ev is InputEventKey:
		var ke := ev as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		var txt := OS.get_keycode_string(code).to_upper()
		if txt == "CONTROL":
			return "CTRL"
		if txt == "ESCAPE":
			return "ESC"
		if txt.is_empty():
			return "KEY %d" % code
		return txt
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			MOUSE_BUTTON_XBUTTON1:
				return "MOUSE 4"
			MOUSE_BUTTON_XBUTTON2:
				return "MOUSE 5"
			_:
				return "MOUSE %d" % mb.button_index
	return ev.as_text().to_upper()


func _serialize_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var ke := ev as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		return {"type": "key", "code": code}
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		return {"type": "mouse", "button": mb.button_index}
	return {}


func _deserialize_event(d: Dictionary) -> InputEvent:
	var t: String = String(d.get("type", ""))
	if t == "key":
		var ke := InputEventKey.new()
		ke.physical_keycode = int(d.get("code", 0)) as Key
		return ke
	if t == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = int(d.get("button", 1)) as MouseButton
		return mb
	return null


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "weapons", weapons_volume)
	cfg.set_value("audio", "foley", foley_volume)
	cfg.set_value("audio", "world", world_volume)
	cfg.set_value("audio", "ambience", ambience_volume)

	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "res_w", screen_resolution.x)
	cfg.set_value("display", "res_h", screen_resolution.y)
	cfg.set_value("display", "graphics_mode", graphics_mode)
	cfg.set_value("display", "vsync_enabled", vsync_enabled)
	cfg.set_value("display", "show_perf_overlay", show_perf_overlay)
	cfg.set_value("display", "speed_fx_scale", speed_fx_scale)

	cfg.set_value("gameplay", "speedrun_mode", speedrun_mode)
	cfg.set_value("gameplay", "music_tip_seen", music_tip_seen)
	cfg.set_value("gameplay", "limit_upgrades", limit_upgrades)

	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	for entry in REBIND_ACTIONS:
		var act: String = entry["action"]
		if InputMap.has_action(act):
			var arr: Array = []
			for ev in InputMap.action_get_events(act):
				var ser := _serialize_event(ev)
				if not ser.is_empty():
					arr.append(ser)
			cfg.set_value("keybinds", act, arr)

	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		window_mode = 0
		return
	master_volume = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.5)
	music_volume = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.5)
	weapons_volume = clampf(float(cfg.get_value("audio", "weapons", 1.0)), 0.0, 1.5)
	foley_volume = clampf(float(cfg.get_value("audio", "foley", 1.0)), 0.0, 1.5)
	world_volume = clampf(float(cfg.get_value("audio", "world", 1.0)), 0.0, 1.5)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience", 1.0)), 0.0, 1.5)

	window_mode = clampi(int(cfg.get_value("display", "window_mode", 0)), 0, 2)
	var rw := clampi(int(cfg.get_value("display", "res_w", 1600)), 800, 7680)
	var rh := clampi(int(cfg.get_value("display", "res_h", 900)), 600, 4320)
	screen_resolution = Vector2i(rw, rh)
	if cfg.has_section_key("display", "graphics_mode"):
		graphics_mode = clampi(int(cfg.get_value("display", "graphics_mode", GraphicsMode.ULTRA_PERF)), 0, 2)
	else:
		var legacy_opt := bool(cfg.get_value("display", "optimized_graphics", true))
		graphics_mode = GraphicsMode.ULTRA_PERF if legacy_opt else GraphicsMode.ORIGINAL
	vsync_enabled = bool(cfg.get_value("display", "vsync_enabled", true))
	show_perf_overlay = bool(cfg.get_value("display", "show_perf_overlay", false))
	speed_fx_scale = clampf(float(cfg.get_value("display", "speed_fx_scale", 1.0)), 0.0, 1.0)

	speedrun_mode = bool(cfg.get_value("gameplay", "speedrun_mode", false))
	music_tip_seen = bool(cfg.get_value("gameplay", "music_tip_seen", false))
	limit_upgrades = bool(cfg.get_value("gameplay", "limit_upgrades", true))

	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 0.0022)), 0.0004, 0.008)

	if cfg.has_section("keybinds"):
		for entry in REBIND_ACTIONS:
			var act: String = entry["action"]
			if cfg.has_section_key("keybinds", act) and InputMap.has_action(act):
				var arr: Array = cfg.get_value("keybinds", act, [])
				if not arr.is_empty():
					InputMap.action_erase_events(act)
					for item in arr:
						if item is Dictionary:
							var ev := _deserialize_event(item as Dictionary)
							if ev != null:
								InputMap.action_add_event(act, ev)


func load_records() -> void:
	best_times = {}
	beaten_levels = {}
	for cid in get_all_record_ids():
		best_times[cid] = -1.0
	var cfg := ConfigFile.new()
	if cfg.load(RECORDS_PATH) != OK:
		return
	for map_id: String in STORY_LEVELS:
		beaten_levels[map_id] = bool(cfg.get_value("progress", String(STORY_LEVELS[map_id]["beaten_key"]), false))
	for cid in get_all_record_ids():
		best_times[cid] = float(cfg.get_value("best_times", "course_%d" % cid, -1.0))


func save_records() -> void:
	var cfg := ConfigFile.new()
	for map_id: String in STORY_LEVELS:
		cfg.set_value("progress", String(STORY_LEVELS[map_id]["beaten_key"]), is_level_beaten(map_id))
	for cid in get_all_record_ids():
		cfg.set_value("best_times", "course_%d" % cid, float(best_times.get(cid, -1.0)))
	cfg.save(RECORDS_PATH)


func get_best_time(course_id: int) -> float:
	return float(best_times.get(course_id, -1.0))


func format_time(sec: float) -> String:
	if sec < 0.0:
		return "--:--.--"
	var mins := int(sec / 60.0)
	var rem := fmod(sec, 60.0)
	return "%02d:%05.2f" % [mins, rem]


func submit_course_time(course_id: int, finish_time: float, ghost_samples: PackedFloat32Array) -> bool:
	if course_id < 1:
		return false
	var prev := get_best_time(course_id)
	var is_new_best := (prev < 0.0 or finish_time < prev)
	if is_new_best:
		best_times[course_id] = finish_time
		save_records()
		if ghost_samples.size() >= 10:
			save_ghost_run(course_id, ghost_samples)
		records_changed.emit()
	return is_new_best


func save_ghost_run(course_id: int, samples: PackedFloat32Array) -> void:
	var path := GHOST_PATH_FMT % course_id
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_var(samples)
	f.close()


func has_ghost_run(course_id: int) -> bool:
	var path := GHOST_PATH_FMT % course_id
	return FileAccess.file_exists(path)


func _delete_ghost_file(course_id: int) -> void:
	var path := GHOST_PATH_FMT % course_id
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func has_any_course_record() -> bool:
	for cid in get_all_course_ids():
		if get_best_time(cid) >= 0.0 or has_ghost_run(cid):
			return true
	return false


func clear_course_record(course_id: int) -> void:
	if course_id < 1:
		return
	best_times[course_id] = -1.0
	_delete_ghost_file(course_id)
	save_records()
	if not has_any_course_record() and not STORY_LEVELS.keys().any(has_story_record):
		ghost_enabled = false
	records_changed.emit()


func clear_all_course_records() -> void:
	for cid in get_all_record_ids():
		best_times[cid] = -1.0
		_delete_ghost_file(cid)
	ghost_enabled = false
	save_records()
	records_changed.emit()


func load_ghost_run(course_id: int) -> PackedFloat32Array:
	var path := GHOST_PATH_FMT % course_id
	if not FileAccess.file_exists(path):
		return PackedFloat32Array()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedFloat32Array()
	var v: Variant = f.get_var()
	f.close()
	if v is PackedFloat32Array:
		return v as PackedFloat32Array
	return PackedFloat32Array()


func make_pixel_panel_style(bg: Color = Color(0.055, 0.062, 0.068, 0.94), border: Color = Color(0.56, 0.58, 0.56, 0.72), pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


func style_pixel_button(btn: Button, font_size: int = 16, accent: Color = RationCard.INK) -> void:
	RationCard.style_button(btn, font_size, accent)
	btn.pressed.connect(func() -> void: play_ui_click(randf_range(0.96, 1.04)))
