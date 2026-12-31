@tool
class_name BlastDoor
extends BunkerRig


const PLATE: Material = preload("res://materials/bunker_plate.tres")
const STEEL: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const LABEL := "THE BLAST DOOR"
const SHUT_SEC := 0.30
const PULL_SEC := 0.60

@export var hole: Vector2 = Vector2(6.0, 5.0)
@export var open_sec: float = 1.5
@export var shut_sec: float = 0.7
@export var late: float = 0.35
@export var drops: bool = false

var _leaves: Array[AnimatableBody3D] = []
var _beacon: OmniLight3D
var _was: float = 1.0


func _build() -> void:
	_leaves.clear()
	var thick := 0.7
	for s: float in ([1.0] if drops else [-1.0, 1.0]):
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group(&"no_wallrun")
		body.add_to_group(&"hollow")
		add_child(body)
		var size := Vector3(hole.x + 0.3, hole.y, thick) if drops else Vector3(hole.x * 0.5, hole.y + 0.3, thick)
		_add_box(size, MovingPaint.of(PLATE), Vector3.ZERO, body)
		var edge := Vector3(size.x + 0.02, 0.34, thick + 0.08) if drops else Vector3(0.34, size.y + 0.02, thick + 0.08)
		_add_box(edge, TRIM, Vector3(0.0, -size.y * 0.5 + 0.17, 0.0) if drops else Vector3(-s * (size.x * 0.5 - 0.17), 0.0, 0.0), body)
		for k: float in [-0.28, 0.28]:
			_add_box(Vector3(size.x * 0.8, 0.26, thick + 0.16), MovingPaint.of(STEEL), Vector3(0.0, k * size.y, 0.0), body)
		body.add_child(_make_shape(size, Vector3.ZERO))
		_leaves.append(body)
	_put(1.0)
	if Engine.is_editor_hint():
		return
	_beacon = _add_lamp(Vector3(0.0, hole.y * 0.5 - 0.25, thick * 0.5 + 0.5), Color(1.0, 0.55, 0.22), 10.0, 2.0)


func _put(open: float) -> void:
	for i in _leaves.size():
		if drops:
			_leaves[i].position = Vector3(0.0, hole.y * open, 0.0)
		else:
			var s := -1.0 if i == 0 else 1.0
			_leaves[i].position = Vector3(s * hole.x * (0.25 + 0.5 * open), 0.0, 0.0)


func get_open(t: float) -> float:
	var whole := _get_cycle()
	var u := fposmod(t + open_sec - late, whole)
	if u < open_sec:
		return 1.0
	u -= open_sec
	if u < SHUT_SEC:
		return 1.0 - pow(u / SHUT_SEC, 1.6)
	u -= SHUT_SEC
	return 0.0 if u < shut_sec else smoothstep(0.0, 1.0, (u - shut_sec) / PULL_SEC)


func _get_cycle() -> float:
	return open_sec + SHUT_SEC + shut_sec + PULL_SEC


func _run(_delta: float) -> void:
	var gap := _player.global_position.distance_to(global_position)
	if gap > 130.0:
		return
	var t := get_clock()
	var open := get_open(t)
	var shutting := open < _was
	if shutting and open <= 0.001 and _was > 0.001 and gap < 70.0:
		KineticAudio.play_world_3d("press_slam", global_position, 1.0, randf_range(0.80, 0.88), 0.0, 12.0, 90.0, KineticAudio.BUS_WORLD)
		if gap < 24.0:
			_player._shake_trauma = maxf(_player._shake_trauma, 0.35)
	_was = open
	_put(open)
	var hot := get_open(t + 0.55) < 0.99
	_beacon.light_color = Color(1.0, 0.24, 0.12) if hot else Color(1.0, 0.66, 0.34)
	_beacon.light_energy = (3.2 if int(t * 14.0) % 2 == 0 else 0.8) if hot else 1.6
	if shutting and not _player.is_dead:
		_crush(open)


func _crush(open: float) -> void:
	var at := to_local(_player.global_position)
	if absf(at.z) > 0.72 or absf(at.x) > hole.x * 0.5 or at.y < -hole.y * 0.5 - 0.6 or at.y > hole.y * 0.5:
		return
	var high := 0.9 if _player._is_sliding else 1.75
	var caught := at.y + high > hole.y * (open - 0.5) if drops else absf(at.x) > hole.x * 0.5 * open - 0.3 and (open < 0.25 or absf(at.x) > hole.x * 0.5 * open)
	if not caught or open > 0.45:
		return
	_player._shake_trauma = 1.0
	_player.take_damage(400.0, global_position, 0.0, LABEL)
