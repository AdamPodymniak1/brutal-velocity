@tool
class_name FloodWave
extends Node3D


const LABEL := "THE FLOOD"
const LONG := 34.0
const FOAM := 16

@export var path: PackedVector3Array = PackedVector3Array()
@export var pace: float = 17.0
@export var behind: float = 34.0
@export var size: Vector2 = Vector2(9.0, 5.0)
@export var trigger_far: float = 44.0
@export var water: Material

var _player: PlayerController
var _front: float = -1.0
var _long: float = 0.0
var _root: Node3D
var _body: MeshInstance3D
var _foam: Array[Sprite3D] = []
var _loop: AudioStreamPlayer3D
var _t: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for i in range(1, path.size()):
		_long += path[i - 1].distance_to(path[i])
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	_root = Node3D.new()
	_root.visible = false
	add_child(_root)
	_body = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x, size.y, LONG)
	_body.mesh = box
	_body.material_override = water
	_body.position = Vector3(0.0, size.y * 0.5 - 0.6, LONG * 0.5)
	_root.add_child(_body)
	for i in FOAM:
		var puff := Sprite3D.new()
		puff.texture = load("res://assets/sprites/enemies/scrap/smoke_%d.png" % (i % 4))
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		puff.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		puff.shaded = true
		puff.pixel_size = 0.05
		puff.modulate = Color(1.0, 1.08, 1.04)
		_root.add_child(puff)
		_foam.append(puff)
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/water_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 16.0
	_loop.max_distance = 120.0
	_loop.volume_db = 4.0
	_loop.pitch_scale = 0.62
	_root.add_child(_loop)


func reset_set_piece() -> void:
	_front = -1.0
	_root.visible = false
	_loop.stop()


func _get_at(far: float) -> Transform3D:
	var left := far
	for i in range(1, path.size()):
		var span := path[i - 1].distance_to(path[i])
		if left <= span or i == path.size() - 1:
			var way := (path[i] - path[i - 1]).normalized()
			return Transform3D(Basis.looking_at(way, Vector3.UP), path[i - 1] + way * left)
		left -= span
	return Transform3D(Basis.IDENTITY, path[0])


func _get_progress(at: Vector3) -> float:
	var best := INF
	var done := 0.0
	var out := 0.0
	for i in range(1, path.size()):
		var near := Geometry3D.get_closest_point_to_segment(at, path[i - 1], path[i])
		if at.distance_to(near) < best:
			best = at.distance_to(near)
			out = done + path[i - 1].distance_to(near)
		done += path[i - 1].distance_to(path[i])
	return out


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or path.size() < 2:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	var at := _player.global_position
	if _front < 0.0:
		if _player.is_dead or path[0].distance_to(at) > trigger_far + 40.0:
			return
		var done := _get_progress(at)
		if done > trigger_far and done < trigger_far + 24.0 and _get_at(done).origin.distance_to(at) < 9.0:
			_front = maxf(done - behind, 0.0)
			_root.visible = true
			_loop.play()
			_player._shake_trauma = maxf(_player._shake_trauma, 0.6)
			KineticAudio.play_world_3d("press_slam", _get_at(_front).origin, 4.0, 0.7, 0.0, 26.0, 140.0, KineticAudio.BUS_WORLD)
		return
	_t += delta
	_front += pace * delta
	var over := maxf(_front - _long, 0.0)
	var here := _get_at(minf(_front, _long))
	here.origin.y -= minf(over * 0.35, size.y + 2.0)
	_root.transform = here
	for i in _foam.size():
		var puff := _foam[i]
		var beat := fposmod(_t * 1.9 + float(i) * 0.37, 1.0)
		puff.position = Vector3((fposmod(float(i) * 0.618, 1.0) - 0.5) * size.x, size.y * (0.15 + 0.8 * sin(PI * beat)) - 0.6, 0.6 - 3.4 * sin(PI * beat) * (0.5 + 0.5 * fposmod(float(i) * 0.37, 1.0)))
		puff.scale = Vector3.ONE * (0.8 + 0.7 * sin(PI * beat))
	if over > size.y * 4.0:
		_root.visible = false
		_loop.stop()
		return
	if _player.is_dead or over > 2.0:
		return
	var last := path[path.size() - 1]
	if (at - last).dot((last - path[path.size() - 2]).normalized()) > 0.5:
		return
	var gap := _get_progress(at) - _front
	if gap < 16.0:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.22)
	if gap < 0.4 and at.y < here.origin.y + size.y and at.y > here.origin.y - 6.0 and at.distance_to(here.origin) < 60.0:
		_player.take_damage(400.0, here.origin, 0.0, LABEL)
