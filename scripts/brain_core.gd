@tool
class_name BrainCore
extends BreakableWall


signal blown

@export var girth: float = 12.0

var _lump: MeshInstance3D
var _glow: OmniLight3D


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_mesh = Node3D.new()
	add_child(_mesh)
	_lump = MeshInstance3D.new()
	_lump.mesh = load("res://assets/models/old_caterpillar/brain.res") as Mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/old_brain.gdshader")
	mat.set_shader_parameter(&"skin_tex", load("res://assets/models/caterpillar/skin.res"))
	_lump.material_override = mat
	_lump.scale = Vector3.ONE * girth
	_mesh.add_child(_lump)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.95, 0.92, 0.70)
	_glow.omni_range = girth * 3.4
	_mesh.add_child(_glow)
	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	_col.shape = box
	add_child(_col)


func take_hit(amount: float, at: Vector3, dir: Vector3) -> bool:
	if not _solid or amount < 60.0:
		return false
	shatter(at, dir)
	return true


func shatter(from: Vector3, dir: Vector3, _spd: float = 24.0) -> Vector3:
	if not _solid:
		return from
	_solid = false
	_mesh.visible = false
	_col.set_deferred(&"disabled", true)
	blown.emit()
	return global_position.lerp(from, 0.4) + dir


func get_smash_sound() -> String:
	return "flesh"


func reset_set_piece() -> void:
	_solid = true
	_mesh.visible = true
	_col.set_deferred(&"disabled", false)


func _process(_delta: float) -> void:
	if _glow != null:
		_glow.light_energy = 1.6 + 0.9 * sin(Time.get_ticks_msec() * 0.013) * sin(Time.get_ticks_msec() * 0.0047)
