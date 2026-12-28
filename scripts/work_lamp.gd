@tool
class_name WorkLamp
extends Node3D


const HALO_SHADER := preload("res://shaders/lamp_halo.gdshader")

@export var light_color: Color = Color(1.0, 0.93, 0.78):
	set(v):
		light_color = v
		_rebuild_soon()
@export var energy: float = 5.0:
	set(v):
		energy = v
		_rebuild_soon()
@export var reach: float = 22.0:
	set(v):
		reach = v
		_rebuild_soon()
@export_range(10.0, 85.0, 1.0) var spread_deg: float = 48.0:
	set(v):
		spread_deg = v
		_rebuild_soon()
@export var halo_size: float = 2.6:
	set(v):
		halo_size = v
		_rebuild_soon()


func _ready() -> void:
	_rebuild()


func _rebuild_soon() -> void:
	if is_inside_tree():
		_rebuild()


func _rebuild() -> void:
	for child in get_children():
		if child.has_meta(&"lamp_part"):
			remove_child(child)
			child.queue_free()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.30, 0.31, 0.30)
	steel.roughness = 0.8
	var glass := StandardMaterial3D.new()
	glass.albedo_color = light_color
	glass.emission_enabled = true
	glass.emission = light_color
	glass.emission_energy_multiplier = 1.8
	_add_box(Vector3(1.10, 0.80, 0.42), Vector3(0.0, 0.0, 0.24), steel)
	_add_box(Vector3(0.94, 0.64, 0.06), Vector3(0.0, 0.0, 0.0), glass)
	for x: float in [-0.24, 0.24]:
		_add_box(Vector3(0.05, 0.70, 0.05), Vector3(x, 0.0, -0.05), steel)
	_add_part(make_halo(light_color, halo_size))
	if energy <= 0.0:
		return
	var spot := SpotLight3D.new()
	spot.light_color = light_color
	spot.light_energy = energy
	spot.spot_range = reach
	spot.spot_angle = spread_deg
	spot.spot_attenuation = 0.8
	spot.shadow_enabled = false
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 110.0
	spot.distance_fade_length = 40.0
	_add_part(spot)


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var part := MeshInstance3D.new()
	part.mesh = box
	part.material_override = mat
	part.position = pos
	_add_part(part)


func _add_part(part: Node3D) -> void:
	part.set_meta(&"lamp_part", true)
	add_child(part)


static func make_halo(tint: Color, size: float) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = HALO_SHADER
	mat.render_priority = 20
	mat.set_shader_parameter(&"tint", tint)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.material_override = mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin = 12.0
	return halo
