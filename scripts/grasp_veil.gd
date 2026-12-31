class_name GraspVeil
extends CanvasLayer


const SHEET: Texture2D = preload("res://assets/sprites/grasp/hands.png")
const CELL := 88.0
const HANDS := 14
const GRAB_SEC := 0.30

var near: float = 0.0

var _face: Control
var _shown: float = 0.0
var _grab: float = -1.0
var _clock: float = 0.0


func _ready() -> void:
	layer = 3
	_face = Control.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.draw.connect(_paint)
	add_child(_face)
	visible = false


func grab() -> void:
	_grab = 0.0


func forget() -> void:
	_grab = -1.0
	_shown = 0.0
	near = 0.0
	visible = false


func _process(delta: float) -> void:
	_clock += delta
	_shown = move_toward(_shown, near, delta * (3.2 if near > _shown else 2.0))
	if _grab >= 0.0:
		_grab += delta
	visible = _shown > 0.02 or _grab >= 0.0
	if visible:
		_face.queue_redraw()


func _paint() -> void:
	var size := _face.size
	var unit := size.y / 720.0
	var close := clampf(_grab / GRAB_SEC, 0.0, 1.0) if _grab >= 0.0 else 0.0
	var beat := floorf(_clock * 11.0)
	for i in HANDS:
		var f := (float(i) + 0.5) / float(HANDS)
		var round_way := f * TAU + 0.21
		var way := Vector2(cos(round_way), sin(round_way))
		var edge := size * 0.5 + way * Vector2(size.x * 0.5, size.y * 0.5) / maxf(absf(way.x), absf(way.y))
		var late := 0.5 + 0.5 * sin(float(i) * 2.7)
		var here := clampf(_shown * 1.5 - late * 0.5, 0.0, 1.0)
		var big := (190.0 + 60.0 * late) * unit * (1.0 + 0.9 * close)
		var creep := (sin(beat * 1.9 + float(i) * 1.3) * 7.0) * unit * here
		var inward := (big * 0.36 * here + creep) * (1.0 - close) + size.y * 0.52 * close * (0.75 + 0.35 * late)
		if inward <= 0.5:
			continue
		var frame := [0, 1, 7, 2, 1, 6][i % 6] as int
		var spot := edge - way * (inward - big * 0.36)
		_face.draw_set_transform(spot, way.angle() - PI * 0.5 + sin(beat * 0.7 + float(i)) * 0.07, Vector2(-1.0 if i % 2 == 0 else 1.0, 1.0))
		_face.draw_texture_rect_region(SHEET, Rect2(Vector2(-0.5, -0.5) * big, Vector2(big, big)), Rect2(float(frame % 8) * CELL, float(frame / 8) * CELL, CELL, CELL), Color(0.42, 0.38, 0.36, 1.0).lerp(Color(0.12, 0.10, 0.10, 1.0), close))
	_face.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
