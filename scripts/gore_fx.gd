class_name GoreFx
extends Node3D


const FLESH_SHADER: Shader = preload("res://shaders/caterpillar_flesh.gdshader")
const SKIN := "res://assets/models/caterpillar/skin.res"
const POOL := 9

static var instance: GoreFx

var _chunks: Array[GPUParticles3D] = []
var _drops: Array[GPUParticles3D] = []
var _mist: Array[GPUParticles3D] = []
var _next: int = 0
var _swarm: GPUParticles3D
var _rain: GPUParticles3D


static func of(near: Node) -> GoreFx:
	if instance == null or not is_instance_valid(instance):
		instance = GoreFx.new()
		instance.name = "GoreFx"
		instance._build()
		var home: Node = near.get_tree().current_scene
		if home == null:
			home = near.get_tree().root
		if home.is_node_ready():
			home.add_child(instance)
		else:
			home.add_child.call_deferred(instance)
	return instance


static func make_flesh(tile: Vector2, glow: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FLESH_SHADER
	mat.set_shader_parameter(&"skin_tex", load(SKIN))
	mat.set_shader_parameter(&"tile", tile)
	mat.set_shader_parameter(&"glow", glow)
	return mat


func _build() -> void:
	var lump := SphereMesh.new()
	lump.radius = 0.5
	lump.height = 0.8
	lump.radial_segments = 7
	lump.rings = 4
	lump.material = make_flesh(Vector2(2.0, 1.0), 0.55)
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.6
	drop.radial_segments = 5
	drop.rings = 3
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.30, 0.012, 0.012)
	wet.roughness = 0.15
	wet.emission_enabled = true
	wet.emission = Color(0.12, 0.004, 0.004)
	drop.material = wet
	var cloud := QuadMesh.new()
	cloud.size = Vector2.ONE
	var haze := StandardMaterial3D.new()
	haze.albedo_color = Color(0.34, 0.02, 0.02, 0.42)
	haze.albedo_texture = _make_puff()
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	haze.vertex_color_use_as_albedo = true
	cloud.material = haze
	for i in POOL:
		_chunks.append(_make(lump, 34, 1.9, Vector2(5.0, 20.0), Vector2(0.18, 0.75), 24.0, 58.0))
		_drops.append(_make(drop, 80, 1.1, Vector2(7.0, 30.0), Vector2(0.05, 0.17), 22.0, 74.0))
		_mist.append(_make(cloud, 9, 0.75, Vector2(2.0, 9.0), Vector2(2.0, 4.6), 1.0, 80.0))
	_add_shower(lump, drop)


func _add_shower(lump: Mesh, drop: Mesh) -> void:
	_swarm = _make(lump, 90, 2.4, Vector2(20.0, 46.0), Vector2(0.14, 0.9), 13.0, 24.0)
	_rain = _make(drop, 240, 2.0, Vector2(16.0, 48.0), Vector2(0.05, 0.22), 14.0, 34.0)
	for p: GPUParticles3D in [_swarm, _rain]:
		p.explosiveness = 0.72
		p.visibility_aabb = AABB(Vector3(-90.0, -90.0, -110.0), Vector3(180.0, 180.0, 220.0))


func shower(at: Vector3, dir: Vector3) -> void:
	if not is_inside_tree():
		return
	for p: GPUParticles3D in [_swarm, _rain]:
		p.global_transform = Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), at)
		p.restart()
		p.emitting = true


func _make_puff() -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.8))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = ramp
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _make(mesh: Mesh, amount: int, life: float, speed: Vector2, size: Vector2, fall: float, spread: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.4
	pm.direction = Vector3(0.0, 0.0, -1.0)
	pm.spread = spread
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.gravity = Vector3(0.0, -fall, 0.0)
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.angular_velocity_min = -400.0
	pm.angular_velocity_max = 400.0
	pm.particle_flag_align_y = mesh is SphereMesh and size.y < 0.3
	if mesh.surface_get_material(0) is ShaderMaterial:
		pm.color = Color(0.0, 0.0, 0.0)
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(0.75, 0.9))
	fade.add_point(Vector2(1.0, 0.0))
	var shrink := CurveTexture.new()
	shrink.curve = fade
	pm.scale_curve = shrink
	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.fixed_fps = 0
	p.visibility_aabb = AABB(Vector3(-40.0, -40.0, -40.0), Vector3(80.0, 80.0, 80.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func burst(at: Vector3, dir: Vector3, power: float = 1.0) -> void:
	if not is_inside_tree():
		return
	var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT
	var pose := Transform3D(Basis.looking_at(dir.normalized(), up).scaled(Vector3.ONE * power), at)
	for list: Array[GPUParticles3D] in [_chunks, _drops, _mist]:
		var p := list[_next]
		p.global_transform = pose
		p.restart()
		p.emitting = true
	_next = (_next + 1) % POOL
