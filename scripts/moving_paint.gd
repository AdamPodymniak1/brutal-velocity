@tool
class_name MovingPaint
extends RefCounted


static var _made: Dictionary = {}


static func of(mat: Material) -> Material:
	var source := mat as ShaderMaterial
	if source == null:
		return mat
	var key := source.resource_path if not source.resource_path.is_empty() else str(source.get_instance_id())
	if not _made.has(key):
		var copy := source.duplicate() as ShaderMaterial
		copy.set_shader_parameter(&"moves_with_object", true)
		_made[key] = copy
	return _made[key]
