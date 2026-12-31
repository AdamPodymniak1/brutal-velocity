class_name SinewString
extends Node3D


const JOINTS := 8

var _image: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _data: PackedFloat32Array = PackedFloat32Array()
var _rows: int = 1
var _origin: Vector3 = Vector3.ZERO


func setup(rows: int, cables: int = 0) -> void:
	_rows = rows
	_origin = global_position
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, _origin)
	_data.resize(rows * JOINTS * 4)
	_image = Image.create_empty(JOINTS, rows, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_image)
	_mat = SinewBody.make_material()
	_mat.set_shader_parameter(&"joints", _tex)
	_mat.set_shader_parameter(&"glow", 0.16)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = SinewBody.make_batch(rows, rows - cables, 60.0)
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func set_glow(amount: float) -> void:
	_mat.set_shader_parameter(&"glow", amount)


func lay(row: int, from: Vector3, to: Vector3, girth: float, sag: float, shake: float, t: float) -> void:
	var way := to - from
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
	for k in JOINTS:
		var f := float(k) / float(JOINTS - 1)
		var belly := sin(f * PI)
		var p := from + way * f
		p.y -= sag * belly
		p += side * sin(t * 46.0 + float(row) * 2.0) * shake * sin(f * PI * 2.0) + Vector3.UP * cos(t * 39.0 + float(row)) * shake * belly
		var d := (row * JOINTS + k) * 4
		_data[d] = p.x - _origin.x
		_data[d + 1] = p.y - _origin.y
		_data[d + 2] = p.z - _origin.z
		_data[d + 3] = girth


func hide_row(row: int) -> void:
	for k in JOINTS:
		var d := (row * JOINTS + k) * 4
		_data[d + 1] = -500.0
		_data[d + 3] = 0.0


func push() -> void:
	_image.set_data(JOINTS, _rows, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	_tex.update(_image)
