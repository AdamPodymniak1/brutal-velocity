@tool
class_name BunkerScare
extends Node3D


enum Kind { WATCHER, CROWD, FALLER, RIDER, SHADOW, EYES }

const MAN: Texture2D = preload("res://assets/sprites/abstract_enemies/9_icon/idle_a.png")
const GLOOM: Shader = preload("res://shaders/gloom_sprite.gdshader")
const TALL := 3.45
const LOOK_COS := 0.965
const BLINK: Array[Vector2] = [Vector2(0.0, 0.09), Vector2(0.20, 0.12), Vector2(0.52, 0.06)]
const THIN: Array[Vector2] = [Vector2(0.0, 0.10), Vector2(0.55, 0.10), Vector2(1.10, 0.16)]
const EYE := Color(1.0, 0.30, 0.14)

@export var kind: Kind = Kind.WATCHER
@export var picture: Texture2D
@export var tall: float = TALL
@export var near: float = 13.0
@export var stare_sec: float = 0.22
@export var trigger_at: Vector3 = Vector3.ZERO
@export var trigger_size: Vector3 = Vector3.ZERO
@export var way: Vector3 = Vector3(0.0, -60.0, 0.0)
@export var sec: float = 2.6
@export var spots: PackedVector3Array = PackedVector3Array()
@export var channel: String = ""
@export var pressed: int = 1
@export var loud: bool = true

var _player: PlayerController
var _lamp: BunkerLamp
var _figures: Array[Node3D] = []
var _homes: PackedVector3Array = PackedVector3Array()
var _switches: Array[BunkerSwitch] = []
var _t: float = -1.0
var _look_t: float = 0.0
var _over: bool = false
var _thud: bool = false


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_figures.clear()
	_homes.clear()
	var places := spots if not spots.is_empty() else PackedVector3Array([Vector3.ZERO])
	for at in places:
		var f: Node3D = _make_eyes() if kind == Kind.EYES else _make_shadow() if kind == Kind.SHADOW else _make_figure()
		f.position = at
		f.visible = kind == Kind.WATCHER and channel.is_empty() or kind == Kind.EYES or kind == Kind.SHADOW or Engine.is_editor_hint()
		add_child(f)
		_figures.append(f)
		_homes.append(at)
	if Engine.is_editor_hint():
		return
	add_to_group(&"bunker_scares")
	if not channel.is_empty():
		_find_switches.call_deferred()


func _find_switches() -> void:
	_switches = BunkerSwitch.find(get_tree(), channel)


func _get_picture() -> Texture2D:
	return picture if picture != null else MAN


func _make_figure() -> Sprite3D:
	var tex := _get_picture()
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = tall / float(tex.get_height())
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == Kind.FALLER:
		s.shaded = true
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		return s
	s.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
	var mat := ShaderMaterial.new()
	mat.shader = GLOOM
	mat.set_shader_parameter(&"tex", tex)
	s.material_override = mat
	return s


func _make_shadow() -> MeshInstance3D:
	var tex := _get_picture()
	var quad := QuadMesh.new()
	quad.size = Vector2(tall * float(tex.get_width()) / float(tex.get_height()), tall)
	quad.center_offset = Vector3(0.0, tall * 0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return mi


func _make_eyes() -> Node3D:
	var pair := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = EYE
	for x: float in [-0.09, 0.09]:
		var mi := MeshInstance3D.new()
		var dot := SphereMesh.new()
		dot.radius = 0.034
		dot.height = 0.068
		dot.radial_segments = 6
		dot.rings = 3
		mi.mesh = dot
		mi.material_override = mat
		mi.position.x = x
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pair.add_child(mi)
	return pair


func _find_player() -> void:
	_player = get_tree().root.find_child("Player", true, false) as PlayerController
	if _player == null:
		return
	for child in _player.camera.get_children():
		if child is BunkerLamp:
			_lamp = child


func _say(key: String, at: Vector3, vol: float, pitch: float) -> void:
	KineticAudio.play_world_3d(key, at, vol, pitch, 0.04, 16.0, 130.0, KineticAudio.BUS_WORLD)


func _is_inside() -> bool:
	if trigger_size == Vector3.ZERO:
		return false
	var q := (to_local(_player.global_position) - trigger_at).abs()
	return q.x < trigger_size.x * 0.5 and q.y < trigger_size.y * 0.5 and q.z < trigger_size.z * 0.5


func _get_pressed() -> int:
	var n := 0
	for s in _switches:
		if s.is_on():
			n += 1
	return n


func _is_called() -> bool:
	if channel.is_empty():
		return _is_inside()
	return _get_pressed() >= pressed


func _is_seen(at: Vector3) -> bool:
	var to := at - _player.camera.global_position
	return to.length() < 75.0 and to.normalized().dot(-_player.camera.global_basis.z) > LOOK_COS


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _over:
		return
	if _player == null or not is_instance_valid(_player):
		_find_player()
		return
	if _lamp == null:
		_find_player()
	if _player.console_open or _player.is_dead:
		return
	match kind:
		Kind.WATCHER, Kind.SHADOW:
			_run_watcher(delta)
		Kind.EYES:
			_run_eyes(delta)
		_:
			if _t < 0.0:
				if _is_called():
					_t = 0.0
					_begin()
				return
			_t += delta
			if kind == Kind.CROWD:
				_run_crowd()
			else:
				_run_along(delta)


func _begin() -> void:
	if kind == Kind.FALLER:
		_say("cable_creak_02", global_position, 1.0, 0.8)
	for f in _figures:
		f.visible = true


func _run_watcher(delta: float) -> void:
	if not channel.is_empty() and _t < 0.0:
		var here := _get_pressed() == pressed
		_figures[0].visible = here
		if not here:
			_look_t = 0.0
			return
	if _t >= 0.0:
		_t += delta
		if _t > 0.05:
			_figures[0].visible = false
			_over = true
			if kind == Kind.SHADOW:
				_say("far_steps_01", _figures[0].global_position, 2.0, 1.1)
		return
	if trigger_size != Vector3.ZERO and not _is_inside():
		return
	var at := _figures[0].global_position + Vector3(0.0, tall * 0.6, 0.0)
	_look_t = _look_t + delta if _is_seen(at) else 0.0
	var far := at.distance_to(_player.global_position)
	if far > near and (kind == Kind.SHADOW or _look_t < stare_sec):
		return
	_t = 0.0
	if _lamp != null:
		_lamp.stutter(BLINK)
	if kind == Kind.WATCHER and loud:
		_say("dread_hit", at, -3.0, 0.9)


func _run_eyes(delta: float) -> void:
	_t += delta
	var left := 0
	for i in _figures.size():
		var f := _figures[i]
		if not is_instance_valid(f) or f.has_meta(&"gone"):
			continue
		left += 1
		var eye := _player.camera.global_position
		if f.global_position.distance_to(eye) > 1.0:
			f.look_at(eye, Vector3.UP)
		var blink := fposmod(_t + float(i) * 1.37, 3.1 + 0.4 * float(i % 3))
		f.visible = blink > 0.13
		if f.global_position.distance_to(eye) < near:
			f.set_meta(&"gone", true)
			f.visible = false
			_say("duct_scratch_%02d" % (1 + i % 2), f.global_position, -2.0, 1.15)
	if left == 0:
		_over = true


func _run_crowd() -> void:
	var begin := sec
	if _t < begin:
		return
	if _look_t <= 0.0:
		_look_t = 1.0
		if _lamp != null:
			_lamp.stutter(THIN)
		_say("dread_hit", _figures[0].global_position, -2.0, 0.8)
	var u := _t - begin
	for i in _figures.size():
		var cut := THIN[i % THIN.size()]
		if u > cut.x + cut.y * 0.5:
			_figures[i].visible = false
	if u > 1.6:
		_over = true


func _run_along(_delta: float) -> void:
	var f := clampf(_t / maxf(sec, 0.1), 0.0, 1.0)
	for i in _figures.size():
		var fig := _figures[i]
		fig.position = _homes[i] + way * (f * f if kind == Kind.FALLER else f)
		if kind == Kind.FALLER:
			var eye := _player.camera.global_position
			if fig.global_position.distance_to(eye) > 1.0:
				fig.look_at(Vector3(eye.x, fig.global_position.y, eye.z), Vector3.UP, true)
			fig.rotate_object_local(Vector3.BACK, _t * 2.3 + float(i))
	if f < 1.0:
		return
	for fig in _figures:
		fig.visible = false
	if kind == Kind.FALLER and not _thud:
		_thud = true
		_t = sec
		_say("enemy_collapse_02", to_global(way), 4.0, 0.7)
	_over = true
