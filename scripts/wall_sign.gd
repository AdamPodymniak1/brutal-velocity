@tool
class_name WallSign
extends Node3D


enum Look { EVAC, EXIT, WARN, PAINT }

const FONT: Font = preload("res://assets/fonts/SairaStencilOne-Regular.ttf")
const PLATE: Shader = preload("res://shaders/enamel_sign.gdshader")
const LETTERS: Shader = preload("res://shaders/sign_paint.gdshader")
const CREAM := Color(0.86, 0.82, 0.69)
const PLATES := {
	Look.EVAC: [Color(0.13, 0.27, 0.19), CREAM, CREAM],
	Look.EXIT: [Color(0.80, 0.75, 0.62), Color(0.45, 0.11, 0.08), Color(0.42, 0.10, 0.07)],
	Look.WARN: [Color(0.76, 0.55, 0.14), Color(0.09, 0.08, 0.07), Color(0.08, 0.07, 0.06)],
}

@export var text: String = "WYJŚCIE":
	set(v):
		text = v
		_queue_build()
@export_range(-1, 1) var arrow: int = 0:
	set(v):
		arrow = v
		_queue_build()
@export var board: Vector2 = Vector2(4.6, 1.5):
	set(v):
		board = v.max(Vector2(0.6, 0.3))
		_queue_build()
@export var look: Look = Look.EVAC:
	set(v):
		look = v
		_queue_build()
@export var ink: Color = Color(0.42, 0.12, 0.09):
	set(v):
		ink = v
		_queue_build()
@export var hanger: float = 0.0:
	set(v):
		hanger = maxf(0.0, v)
		_queue_build()

var _queued := false


func _ready() -> void:
	_build()


func _queue_build() -> void:
	if not is_inside_tree() or _queued:
		return
	_queued = true
	_build.call_deferred()


func _build() -> void:
	_queued = false
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var paint := ink
	var room := board * 0.94
	if look != Look.PAINT:
		var tones: Array = PLATES[look]
		paint = tones[2]
		room = board - Vector2(minf(0.62, board.x * 0.2), minf(0.5, board.y * 0.42))
		add_child(make_plate(board, tones[0], tones[1], float(hash(text) % 97) + position.x))
	if hanger > 0.0:
		for s: float in [-0.36, 0.36]:
			add_child(_make_bar(Vector3(0.05, hanger, 0.05), Vector3(s * board.x, (board.y + hanger) * 0.5, 0.0)))
	var shift := 0.0
	if arrow != 0:
		var span := minf(room.y * 1.15, room.x * 0.26)
		shift = -float(arrow) * (span * 0.5 + 0.08)
		_draw_arrow(Vector3(float(arrow) * (room.x - span) * 0.5, 0.0, 0.066), span, paint)
		room.x -= span + 0.16
	add_child(make_text(text, room, Vector3(shift, 0.0, 0.064 if look != Look.PAINT else 0.012), paint, 0.4 if board.y > 1.1 else 0.1))


func _draw_arrow(at: Vector3, span: float, paint: Color) -> void:
	var mat := make_paint(paint)
	var way := float(arrow)
	var bars: Array = [[Vector3(span * 0.94, span * 0.17, 0.012), Vector3.ZERO, 0.0]]
	for s: float in [-1.0, 1.0]:
		bars.append([Vector3(span * 0.52, span * 0.17, 0.012), Vector3(way * span * 0.30, s * span * 0.165, 0.0), -s * way * 45.0])
	for bar: Array in bars:
		var part := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = bar[0]
		part.mesh = box
		part.material_override = mat
		part.position = at + (bar[1] as Vector3)
		part.rotation_degrees.z = bar[2]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 120.0
		add_child(part)


func _make_bar(size: Vector3, at: Vector3) -> MeshInstance3D:
	var bar := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	bar.mesh = box
	bar.material_override = load("res://materials/rust_steel.tres") as Material
	bar.position = at
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return bar


static func make_paint(tone: Color, worn: float = 0.4) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LETTERS
	mat.set_shader_parameter(&"tint", tone)
	mat.set_shader_parameter(&"worn", worn)
	return mat


static func make_plate(size: Vector2, plate: Color, trim: Color, number: float = 0.0, thick: float = 0.12) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = PLATE
	mat.set_shader_parameter(&"plate", plate)
	mat.set_shader_parameter(&"trim", trim)
	mat.set_shader_parameter(&"size", size)
	mat.set_shader_parameter(&"number", fposmod(number, 97.0))
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x, size.y, thick)
	node.mesh = box
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func make_text(words: String, room: Vector2, at: Vector3, tone: Color, worn: float = 0.4) -> MeshInstance3D:
	var best: TextMesh = null
	var fit := 0.0
	for option in _split(words):
		var mesh := TextMesh.new()
		mesh.font = FONT
		mesh.font_size = 48
		mesh.pixel_size = 0.01
		mesh.depth = 0.0
		mesh.curve_step = 1.5
		mesh.line_spacing = -14.0
		mesh.text = option
		var size := mesh.get_aabb().size
		var k := minf(room.x / maxf(size.x, 0.01), room.y / maxf(size.y, 0.01))
		if k > fit * 1.12:
			fit = k
			best = mesh
	var node := MeshInstance3D.new()
	node.mesh = best
	node.scale = Vector3(fit, fit, 1.0)
	var mid := best.get_aabb().get_center()
	node.position = at - Vector3(mid.x * fit, mid.y * fit, 0.0)
	node.material_override = make_paint(tone, worn)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 120.0
	return node


static func _split(words: String) -> PackedStringArray:
	var found := PackedStringArray([words])
	if words.contains("\n"):
		return found
	for i in words.length():
		if words[i] == " ":
			found.append(words.substr(0, i) + "\n" + words.substr(i + 1))
	return found
