@tool
class_name PropSprite25D
extends Sprite3D


@export var frame_paths: Array[String] = []:
	set(v):
		frame_paths = v
		if is_inside_tree():
			_reload_frames()
@export var anim_fps: float = 5.0
@export var world_height: float = 1.6:
	set(v):
		world_height = maxf(0.2, v)
		if is_inside_tree() and not _frames.is_empty():
			_last_idx = -1
			_apply_frame(0)

var _frames: Array[Texture2D] = []
var _clock: float = 0.0
var _last_idx: int = -1


func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	alpha_scissor_threshold = 0.5
	shaded = true
	double_sided = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 245.0
	visibility_range_end_margin = 22.0
	_reload_frames()


func _reload_frames() -> void:
	_frames.clear()
	_last_idx = -1
	for p in frame_paths:
		var t := Sprite25DAtlas.load_tex(p)
		if t != null:
			_frames.append(t)
	if not _frames.is_empty():
		_apply_frame(0)
	if _frames.size() <= 1 or Engine.is_editor_hint():
		set_process(false)
	else:
		set_process(true)
		_clock = randf_range(0.0, 4.0)


func _apply_frame(idx: int) -> void:
	if idx == _last_idx or idx < 0 or idx >= _frames.size():
		return
	_last_idx = idx
	var tex := _frames[idx]
	texture = tex
	var h_px := maxf(float(tex.get_height()), 8.0)
	pixel_size = world_height / h_px
	offset = Vector2(0.0, h_px * 0.5)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _frames.size() <= 1:
		return
	_clock += delta
	var idx := int(_clock * anim_fps) % _frames.size()
	_apply_frame(idx)
