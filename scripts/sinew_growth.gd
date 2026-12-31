class_name SinewGrowth
extends Node3D


const JOINTS := 8

@export var paths: PackedVector3Array = PackedVector3Array()
@export var girths: PackedFloat32Array = PackedFloat32Array()
@export var wires: int = 0
@export var glow: float = 0.03


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var rows := girths.size()
	if rows == 0 or paths.size() != rows * JOINTS:
		return
	var data := PackedFloat32Array()
	var box := AABB(paths[0], Vector3.ZERO)
	for i in rows:
		for k in JOINTS:
			var p := paths[i * JOINTS + k]
			box = box.expand(p)
			data.append_array([p.x, p.y, p.z, girths[i]])
	var image := Image.create_from_data(JOINTS, rows, false, Image.FORMAT_RGBAF, data.to_byte_array())
	var mat := SinewBody.make_material()
	mat.set_shader_parameter(&"joints", ImageTexture.create_from_image(image))
	mat.set_shader_parameter(&"glow", glow)
	mat.set_shader_parameter(&"flow", 0.45)
	var batch := SinewBody.make_batch(rows, rows - wires, 1.0)
	batch.custom_aabb = box.grow(1.0)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = batch
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 95.0
	add_child(mi)
