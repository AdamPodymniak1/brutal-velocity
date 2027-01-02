class_name SnowFall
extends Node3D


const FLAKES := 1100
const HALF := Vector3(26.0, 13.0, 26.0)
const WIND := Vector3(2.6, -2.3, 1.4)

static var _flake: StandardMaterial3D

var _snow: GPUParticles3D


static func make_flake() -> StandardMaterial3D:
	if _flake == null:
		_flake = StandardMaterial3D.new()
		_flake.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flake.albedo_color = Color(0.72, 0.80, 0.84)
		_flake.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_flake.billboard_keep_scale = true
		_flake.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		_flake.distance_fade_min_distance = 0.7
		_flake.distance_fade_max_distance = 2.6
	return _flake


func _ready() -> void:
	_snow = GPUParticles3D.new()
	_snow.amount = FLAKES
	_snow.lifetime = 9.0
	_snow.preprocess = 9.0
	_snow.local_coords = false
	_snow.visibility_aabb = AABB(-HALF * 2.0, HALF * 4.0)
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = HALF
	way.direction = WIND.normalized()
	way.spread = 9.0
	way.initial_velocity_min = WIND.length() * 0.7
	way.initial_velocity_max = WIND.length() * 1.3
	way.gravity = Vector3.ZERO
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 0.7
	way.turbulence_noise_scale = 3.0
	way.turbulence_influence_min = 0.02
	way.turbulence_influence_max = 0.06
	way.scale_min = 0.5
	way.scale_max = 1.4
	_snow.process_material = way
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE * 0.042
	flake.material = make_flake()
	_snow.draw_pass_1 = flake
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow)


func follow(at: Vector3, falling: bool) -> void:
	global_position = at + Vector3(0.0, 5.0, 0.0) - WIND * 1.5
	if _snow.emitting != falling:
		_snow.emitting = falling
