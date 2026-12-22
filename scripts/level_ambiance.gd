@tool
class_name LevelAmbiance
extends RefCounted


const PRESET_NAMES: Array[String] = [
	"Soviet Overcast (Default)",
	"Industrial Dusk",
	"Cold Concrete Fog",
	"Night Megastructure",
	"Toxic Smog",
	"Red Alert Dawn",
]


static func get_preset_data(idx: int) -> Dictionary:
	match idx:
		1:
			return {
				"name": "Industrial Dusk",
				"sky_top": Color(0.42, 0.30, 0.28, 1.0),
				"sky_horizon": Color(0.68, 0.46, 0.34, 1.0),
				"ground_bottom": Color(0.32, 0.24, 0.22, 1.0),
				"ground_horizon": Color(0.62, 0.42, 0.32, 1.0),
				"fog_color": Color(0.64, 0.45, 0.35, 1.0),
				"fog_density": 0.0029,
				"psx_fog_start": 38.0,
				"psx_fog_end": 160.0,
				"exposure": 1.08,
				"sun_color": Color(1.0, 0.80, 0.62, 1.0),
				"sun_energy": 1.38,
			}
		2:
			return {
				"name": "Cold Concrete Fog",
				"sky_top": Color(0.42, 0.48, 0.54, 1.0),
				"sky_horizon": Color(0.54, 0.59, 0.63, 1.0),
				"ground_bottom": Color(0.40, 0.45, 0.49, 1.0),
				"ground_horizon": Color(0.52, 0.57, 0.61, 1.0),
				"fog_color": Color(0.53, 0.58, 0.62, 1.0),
				"fog_density": 0.0046,
				"psx_fog_start": 28.0,
				"psx_fog_end": 122.0,
				"exposure": 1.04,
				"sun_color": Color(0.88, 0.93, 1.0, 1.0),
				"sun_energy": 1.18,
			}
		3:
			return {
				"name": "Night Megastructure",
				"sky_top": Color(0.06, 0.08, 0.13, 1.0),
				"sky_horizon": Color(0.13, 0.16, 0.22, 1.0),
				"ground_bottom": Color(0.05, 0.06, 0.09, 1.0),
				"ground_horizon": Color(0.11, 0.14, 0.19, 1.0),
				"fog_color": Color(0.12, 0.15, 0.21, 1.0),
				"fog_density": 0.0038,
				"psx_fog_start": 32.0,
				"psx_fog_end": 140.0,
				"exposure": 1.20,
				"sun_color": Color(0.68, 0.78, 0.96, 1.0),
				"sun_energy": 0.68,
			}
		4:
			return {
				"name": "Toxic Smog",
				"sky_top": Color(0.30, 0.36, 0.24, 1.0),
				"sky_horizon": Color(0.46, 0.50, 0.34, 1.0),
				"ground_bottom": Color(0.24, 0.28, 0.20, 1.0),
				"ground_horizon": Color(0.42, 0.46, 0.30, 1.0),
				"fog_color": Color(0.44, 0.48, 0.32, 1.0),
				"fog_density": 0.0042,
				"psx_fog_start": 30.0,
				"psx_fog_end": 135.0,
				"exposure": 1.06,
				"sun_color": Color(0.90, 0.96, 0.72, 1.0),
				"sun_energy": 1.15,
			}
		5:
			return {
				"name": "Red Alert Dawn",
				"sky_top": Color(0.24, 0.10, 0.10, 1.0),
				"sky_horizon": Color(0.56, 0.22, 0.18, 1.0),
				"ground_bottom": Color(0.18, 0.08, 0.08, 1.0),
				"ground_horizon": Color(0.48, 0.18, 0.15, 1.0),
				"fog_color": Color(0.48, 0.20, 0.17, 1.0),
				"fog_density": 0.0035,
				"psx_fog_start": 34.0,
				"psx_fog_end": 148.0,
				"exposure": 1.10,
				"sun_color": Color(1.0, 0.56, 0.42, 1.0),
				"sun_energy": 1.24,
			}
		_:
			return {
				"name": "Soviet Overcast",
				"sky_top": Color(0.56, 0.59, 0.62, 1.0),
				"sky_horizon": Color(0.58, 0.61, 0.64, 1.0),
				"ground_bottom": Color(0.56, 0.59, 0.62, 1.0),
				"ground_horizon": Color(0.58, 0.61, 0.64, 1.0),
				"fog_color": Color(0.58, 0.61, 0.64, 1.0),
				"fog_density": 0.0026,
				"psx_fog_start": 42.0,
				"psx_fog_end": 165.0,
				"exposure": 1.12,
				"sun_color": Color(0.97, 0.94, 0.89, 1.0),
				"sun_energy": 1.52,
			}


static func build_environment(preset_idx: int) -> Environment:
	var d := get_preset_data(preset_idx)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = d["sky_top"] as Color
	sky_mat.sky_horizon_color = d["sky_horizon"] as Color
	sky_mat.ground_bottom_color = d["ground_bottom"] as Color
	sky_mat.ground_horizon_color = d["ground_horizon"] as Color
	sky_mat.sky_curve = 0.24
	sky_mat.ground_curve = 0.18
	sky_mat.sun_angle_max = 12.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(d["exposure"])
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 1.35
	env.glow_enabled = true
	env.glow_intensity = 0.24
	env.glow_strength = 0.68
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_light_color = d["fog_color"] as Color
	env.fog_density = float(d["fog_density"])
	env.fog_aerial_perspective = 0.45
	return env


static func apply_preset_to_scene(scene_root: Node, preset_idx: int) -> bool:
	if scene_root == null or preset_idx < 0:
		return false
	var d := get_preset_data(preset_idx)
	var we := scene_root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null:
		we = WorldEnvironment.new()
		we.name = "WorldEnvironment"
		scene_root.add_child(we)
		if Engine.is_editor_hint() and scene_root.get_tree() != null and scene_root.get_tree().edited_scene_root == scene_root:
			we.owner = scene_root
	we.environment = build_environment(preset_idx)

	var sun := scene_root.find_child("SunLight", true, false) as DirectionalLight3D
	if sun != null:
		sun.light_color = d["sun_color"] as Color
		sun.light_energy = float(d["sun_energy"])

	if not Engine.is_editor_hint():
		var player := scene_root.find_child("Player", true, false)
		if player != null and player.has_method("sync_psx_fog_to_world_env"):
			player.call("sync_psx_fog_to_world_env")
	return true


static func detect_preset_from_scene(scene_root: Node) -> int:
	if scene_root == null:
		return 0
	var we := scene_root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null or we.environment == null:
		return 0
	var fc := we.environment.fog_light_color
	var best_idx := 0
	var best_dist := 999.0
	for i in range(PRESET_NAMES.size()):
		var pc := get_preset_data(i)["fog_color"] as Color
		var dist := Vector3(fc.r - pc.r, fc.g - pc.g, fc.b - pc.b).length()
		if dist < best_dist:
			best_dist = dist
			best_idx = i
	return best_idx
