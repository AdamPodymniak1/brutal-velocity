@tool
class_name SteamLift
extends Node3D


const PIPE_MAT: Material = preload("res://materials/rust_steel.tres")
const DARK_MAT: Material = preload("res://materials/dark_concrete.tres")

@export var column: Vector3 = Vector3(9.0, 30.0, 9.0):
	set(v):
		column = v
		if is_inside_tree():
			_rebuild()
@export var rise_speed: float = 19.0
@export var natural: bool = false

var _hiss: AudioStreamPlayer3D


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group(&"steam_lifts")


func get_rise(at: Vector3) -> float:
	var p := to_local(at)
	if absf(p.x) > column.x * 0.5 + 0.8 or absf(p.z) > column.z * 0.5 + 0.8 or p.y < -2.0 or p.y > column.y:
		return 0.0
	return rise_speed * (1.0 - smoothstep(column.y * 0.72, column.y, p.y) * 0.85)


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var wide := minf(column.x, column.z)
	if natural:
		_add_steam(wide)
		_add_hiss()
		return
	var rim := TorusMesh.new()
	rim.inner_radius = wide * 0.40
	rim.outer_radius = wide * 0.50
	rim.rings = 20
	rim.ring_segments = 6
	_add_part(rim, PIPE_MAT, Vector3(0.0, 0.25, 0.0))
	var well := CylinderMesh.new()
	well.top_radius = wide * 0.41
	well.bottom_radius = wide * 0.41
	well.height = 0.12
	well.radial_segments = 20
	_add_part(well, DARK_MAT, Vector3(0.0, 0.08, 0.0))
	for k in 5:
		var bar := BoxMesh.new()
		var off := (float(k) - 2.0) * wide * 0.16
		bar.size = Vector3(0.22, 0.16, sqrt(maxf(0.1, pow(wide * 0.41, 2.0) - off * off)) * 2.0)
		_add_part(bar, PIPE_MAT, Vector3(off, 0.30, 0.0))
	_add_steam(wide)
	_add_hiss()


func _add_hiss() -> void:
	if Engine.is_editor_hint():
		return
	_hiss = AudioStreamPlayer3D.new()
	_hiss.bus = &"Ambience"
	_hiss.stream = load("res://assets/audio/world/wind_rush_loop.ogg")
	_hiss.volume_db = -13.0
	_hiss.pitch_scale = 1.35
	_hiss.unit_size = 7.0
	_hiss.max_distance = 55.0
	_hiss.position = Vector3(0.0, 2.0, 0.0)
	add_child(_hiss)
	_hiss.play()


func _add_part(mesh: Mesh, mat: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	add_child(mi)


func _add_steam(wide: float) -> void:
	var soft := Gradient.new()
	soft.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	soft.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = soft
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.80, 0.82, 0.81, 0.13)
	mat.disable_receive_shadows = true
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.0
	mat.distance_fade_max_distance = 9.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide * 0.85
	quad.material = mat
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(1.0, 1.25))
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.08, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var jet := CPUParticles3D.new()
	jet.mesh = quad
	jet.amount = clampi(int(column.y * 0.9), 14, 44)
	jet.lifetime = column.y / 14.0
	jet.preprocess = jet.lifetime
	jet.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	jet.emission_box_extents = Vector3(wide * 0.18, 0.1, wide * 0.18)
	jet.direction = Vector3.UP
	jet.spread = 3.0
	jet.gravity = Vector3.ZERO
	jet.initial_velocity_min = 12.0
	jet.initial_velocity_max = 16.0
	jet.scale_amount_min = 0.8
	jet.scale_amount_max = 1.25
	jet.scale_amount_curve = grow
	jet.color_ramp = ramp
	jet.angle_min = -180.0
	jet.angle_max = 180.0
	jet.position = Vector3(0.0, 0.3, 0.0)
	jet.visibility_range_end = 190.0
	add_child(jet)
