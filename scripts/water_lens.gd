class_name WaterLens
extends CanvasLayer


const LOOK: Shader = preload("res://shaders/water_lens.gdshader")
const SPAN := 0.10

var _mat: ShaderMaterial
var _pane: ColorRect
var _wet: float = 0.0
var _beat: float = 0.0


func _ready() -> void:
	layer = 1
	_mat = ShaderMaterial.new()
	_mat.shader = LOOK
	_pane = ColorRect.new()
	_pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.material = _mat
	add_child(_pane)
	visible = false


func soak(amount: float) -> void:
	_wet = maxf(_wet, amount)


func thump() -> void:
	_beat = 1.0


func clear() -> void:
	_wet = 0.0
	_beat = 0.0
	visible = false


func show_depth(camera: Camera3D, surface: float, inside: bool, choke: float, delta: float) -> void:
	var gap := camera.global_position.y - surface
	var line := remap(gap, -SPAN, SPAN, -0.12, 1.12) if inside else 2.0
	if inside and gap < SPAN:
		_wet = maxf(_wet, 0.9)
	else:
		_wet = move_toward(_wet, 0.0, delta * 0.75)
	_beat = move_toward(_beat, 0.0, delta * 2.6)
	visible = _wet > 0.01 or line < 1.15 or choke > 0.01
	if not visible:
		return
	_mat.set_shader_parameter(&"line", line)
	_mat.set_shader_parameter(&"tilt", clampf(camera.global_rotation.z * 1.5, -0.5, 0.5))
	_mat.set_shader_parameter(&"wet", _wet)
	_mat.set_shader_parameter(&"choke", choke)
	_mat.set_shader_parameter(&"beat", _beat)
