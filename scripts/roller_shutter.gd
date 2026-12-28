@tool
class_name RollerShutter
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const SLATS: Material = preload("res://materials/rust_corrugated.tres")
const DARK: Material = preload("res://materials/dark_concrete.tres")
const BARS: Shader = preload("res://shaders/arena_gate.gdshader")
const SHUT_PAINT := Color(0.50, 0.17, 0.14)
const OPEN_PAINT := Color(0.40, 0.52, 0.40)
const NOTICE := 34.0
const DEPTH := 0.34
const ROLLED := 0.35
const KNEE := 0.9

@export var arena_id: String = ""
@export var opening: Vector2 = Vector2(10.0, 7.0)
@export var closes_behind_player: bool = false
@export var opens_from_wave: int = 0
@export var move_sec: float = 0.9

var _body: AnimatableBody3D
var _slats: MeshInstance3D
var _edge: MeshInstance3D
var _col: CollisionShape3D
var _shape: BoxShape3D
var _arena: WaveArena
var _player: PlayerController
var _bars: Array[MeshInstance3D] = []
var _bars_mat: ShaderMaterial
var _paint: StandardMaterial3D
var _lamp: OmniLight3D
var _drop: float = 0.0
var _goal: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_add_box(self, Vector3(opening.x + 0.9, 0.95, 1.0), Vector3(0.0, opening.y + 0.42, 0.0), STEEL)
	for s: float in [-1.0, 1.0]:
		_add_box(self, Vector3(0.22, opening.y, 0.62), Vector3(s * (opening.x * 0.5 + 0.02), opening.y * 0.5, 0.0), STEEL)
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	_slats = _add_box(_body, Vector3(opening.x, 1.0, DEPTH * 0.6), Vector3.ZERO, SLATS)
	_edge = _add_box(_body, Vector3(opening.x - 0.1, 0.3, DEPTH), Vector3.ZERO, DARK)
	_shape = BoxShape3D.new()
	_col = CollisionShape3D.new()
	_col.shape = _shape
	_body.add_child(_col)
	if closes_behind_player:
		_build_gate()
	_drop = _get_start()
	_goal = _drop
	_pose()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func _add_box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_gate() -> void:
	_slats.visible = false
	_bars.clear()
	_bars_mat = ShaderMaterial.new()
	_bars_mat.shader = BARS
	_bars_mat.set_shader_parameter(&"gate_size", opening)
	var quad := QuadMesh.new()
	quad.size = opening
	for z: float in [-0.12, 0.12]:
		var face := MeshInstance3D.new()
		face.mesh = quad
		face.material_override = _bars_mat
		face.position = Vector3(0.0, opening.y * 0.5, z)
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(face)
		_bars.append(face)
	_paint = StandardMaterial3D.new()
	_paint.roughness = 0.85
	_paint.emission_enabled = true
	_paint.emission_energy_multiplier = 0.15
	for s: float in [-1.0, 1.0]:
		_add_box(self, Vector3(0.36, opening.y, 0.2), Vector3(s * (opening.x * 0.5 - 0.14), opening.y * 0.5, 0.46), _paint)
	_add_box(self, Vector3(opening.x, 0.34, 0.2), Vector3(0.0, opening.y - 0.15, 0.46), _paint)
	_add_box(self, Vector3(3.6, 0.96, 0.34), Vector3(0.0, opening.y - 0.62, 0.62), _paint)
	add_child(WallSign.make_text("WEJŚCIE", Vector2(3.0, 0.62), Vector3(0.0, opening.y - 0.62, 0.81), WallSign.CREAM, 0.2))
	_lamp = OmniLight3D.new()
	_lamp.light_energy = 1.3
	_lamp.omni_range = 11.0
	_lamp.position = Vector3(0.0, opening.y - 1.3, 2.2)
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 60.0
	_lamp.distance_fade_length = 20.0
	add_child(_lamp)


func _show_gate() -> void:
	var is_open := _drop < 0.5
	for face in _bars:
		face.visible = _drop > 0.01
	_bars_mat.set_shader_parameter(&"proximity", 0.75 * (0.5 - sin(asin(1.0 - 2.0 * _drop) / 3.0)))
	_paint.albedo_color = OPEN_PAINT if is_open else SHUT_PAINT
	_paint.emission = _paint.albedo_color
	_lamp.light_color = Color(0.70, 0.92, 0.70) if is_open else Color(1.0, 0.62, 0.48)


func _get_start() -> float:
	return 1.0 if closes_behind_player or opens_from_wave > 0 else 0.0


func reset_set_piece() -> void:
	_drop = _get_start()
	_goal = _drop
	_pose()


func is_shut() -> bool:
	return _drop > 0.98


func _pose() -> void:
	var height := maxf(ROLLED, opening.y * _drop)
	(_slats.mesh as BoxMesh).size.y = height
	_slats.position = Vector3(0.0, opening.y - height * 0.5, 0.0)
	_edge.position = Vector3(0.0, opening.y - height + 0.12, 0.0)
	_shape.size = Vector3(opening.x, height, DEPTH)
	_col.position = _slats.position
	if _paint != null:
		_show_gate()


func _find_arena() -> void:
	for n in get_tree().get_nodes_in_group(&"wave_arenas"):
		var found := n as WaveArena
		if found != null and found.arena_id == arena_id:
			_arena = found
			return


func _wants_shut() -> bool:
	if closes_behind_player:
		if _is_player_inside():
			return _goal > 0.5 or _arena.is_running() or _arena.is_completed()
		return _player == null or not _is_player_coming()
	return not _arena.is_completed() and _arena.get_wave_now() < opens_from_wave


func _is_player_coming() -> bool:
	var gap := _player.global_position.distance_to(to_global(Vector3(0.0, opening.y * 0.5, 0.0)))
	return gap < NOTICE + _player.velocity.length() * 1.1


func _is_player_inside() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
	if _player == null:
		return false
	var at := to_local(_player.global_position).z
	return at < (0.6 if _goal > 0.5 else -1.6)


func _is_player_below(next_drop: float) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var at := to_local(_player.global_position)
	if absf(at.x) > opening.x * 0.5 + 0.6 or absf(at.z) > KNEE:
		return false
	var edge := opening.y * (1.0 - next_drop)
	return at.y < opening.y and at.y + _player.slide_collider_height + 0.9 > edge


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _arena == null or not is_instance_valid(_arena):
		_find_arena()
		if _arena == null:
			return
	var goal := 1.0 if _wants_shut() else 0.0
	if goal != _goal:
		_goal = goal
		KineticAudio.play_world_3d("blast_door_unlatch", to_global(Vector3(0.0, opening.y, 0.0)), -4.0, 0.8, 0.04, 22.0, 140.0, KineticAudio.BUS_WORLD)
	if is_equal_approx(_drop, _goal):
		return
	var next := move_toward(_drop, _goal, delta / maxf(move_sec, 0.1))
	if next > _drop and _is_player_below(next):
		return
	_drop = next
	_pose()
	if _drop >= 1.0:
		KineticAudio.play_world_3d("gate_slam_shut", global_position, -8.0, 1.0, 0.04, 22.0, 140.0, KineticAudio.BUS_WORLD)
