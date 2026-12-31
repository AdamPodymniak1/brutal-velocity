@tool
class_name SwitchPiece
extends Node3D


enum Look { DOOR, DECK, HATCH }

const TRIM: Material = preload("res://materials/slide_hazard.tres")
const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const JAM_SEC := 1.3
const JAM_NEAR := 9.0
const JAM_OPEN := 3.4
const JAM_RATE := 0.75

@export var channel: String = ""
@export var needs: int = 0
@export var look: Look = Look.DOOR
@export var piece_size: Vector3 = Vector3(6.0, 5.0, 0.8)
@export var piece_material: Material = PLATE
@export var hinge: Vector3 = Vector3.ZERO
@export var shift: Vector3 = Vector3(0.0, 5.0, 0.0)
@export var turn_deg: Vector3 = Vector3.ZERO
@export var starts_away: bool = false
@export var move_sec: float = 0.8
@export var back_sec: float = 0.8
@export var wait_sec: float = 0.0
@export var near: float = 0.0
@export var falls: bool = false
@export var runs_down: bool = false
@export var lamp_spots: PackedVector3Array = PackedVector3Array()

var _body: AnimatableBody3D
var _player: PlayerController
var _switches: Array[BunkerSwitch] = []
var _bulbs: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _k: float = 0.0
var _wait_t: float = 0.0
var _jam_t: float = 0.0
var _free_t: float = 0.0
var _seen: int = -1
var _t: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bulbs.clear()
	_lights.clear()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	_build()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = piece_size
	col.shape = box
	_body.add_child(col)
	for at in lamp_spots:
		_add_lamp(at)
	_pose()
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	_find_switches.call_deferred()


func _find_switches() -> void:
	_switches = BunkerSwitch.find(get_tree(), channel)
	if needs <= 0:
		needs = maxi(1, _switches.size())
	_mark()


func _add_box(size: Vector3, at: Vector3, mat: Material, to: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	(to if to != null else _body).add_child(mi)
	return mi


func _build() -> void:
	var s := piece_size
	_add_box(s, Vector3.ZERO, piece_material)
	if look == Look.DOOR:
		_add_box(Vector3(s.x + 0.03, 0.7, s.z + 0.10), Vector3(0.0, -s.y * 0.5 + 0.34, 0.0), TRIM)
		for i in maxi(2, int(s.x / 1.8)):
			var n := maxi(2, int(s.x / 1.8))
			_add_box(Vector3(0.22, s.y - 0.9, s.z + 0.16), Vector3((float(i) + 0.5) / float(n) * s.x - s.x * 0.5, 0.35, 0.0), STEEL)
		for y: float in [0.12, 0.42]:
			_add_box(Vector3(s.x + 0.02, 0.24, s.z + 0.22), Vector3(0.0, s.y * y, 0.0), STEEL)
		return
	if look == Look.HATCH:
		for i in 3:
			_add_box(Vector3(s.x - 0.2, 0.16, 0.24), Vector3(0.0, -s.y * 0.5 - 0.06, (float(i) - 1.0) * s.z * 0.34), STEEL)
		for x: float in [-1.0, 1.0]:
			_add_box(Vector3(0.5, 0.05, s.z + 0.01), Vector3(x * (s.x * 0.5 - 0.25), s.y * 0.5, 0.0), TRIM)
		return
	for x: float in [-1.0, 1.0]:
		_add_box(Vector3(0.26, 0.62, s.z - 0.04), Vector3(x * (s.x * 0.5 - 0.14), -s.y * 0.5 - 0.10, 0.0), STEEL)
		_add_box(Vector3(0.44, 0.05, s.z - 0.1), Vector3(x * (s.x * 0.5 - 0.24), s.y * 0.5, 0.0), TRIM)
	for z: float in [-1.0, 1.0]:
		_add_box(Vector3(s.x + 0.04, s.y + 0.04, 0.34), Vector3(0.0, 0.0, z * (s.z * 0.5 - 0.14)), TRIM)
	var n := maxi(1, int(s.z / 4.0))
	for i in n:
		_add_box(Vector3(s.x - 0.4, 0.34, 0.30), Vector3(0.0, -s.y * 0.5 - 0.16, (float(i) + 0.5) / float(n) * s.z - s.z * 0.5), STEEL)


func _add_lamp(at: Vector3) -> void:
	_add_box(Vector3(0.94, 0.94, 0.20), at, STEEL, self)
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.roughness = 0.4
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.30
	cyl.bottom_radius = 0.34
	cyl.height = 0.18
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.material_override = mat
	mi.rotation.x = PI * 0.5
	mi.position = at + Vector3(0.0, 0.0, 0.16)
	add_child(mi)
	var light := OmniLight3D.new()
	light.omni_range = 9.0
	light.position = at + Vector3(0.0, 0.0, 1.0)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 80.0
	light.distance_fade_length = 30.0
	add_child(light)
	_bulbs.append(mat)
	_lights.append(light)


func _get_done() -> int:
	var n := 0
	for s in _switches:
		if is_instance_valid(s) and s.is_on():
			n += 1
	return n


func _mark() -> void:
	var done := _get_done()
	for i in _bulbs.size():
		var on := i < done
		var col := BunkerSwitch.DONE if on else BunkerSwitch.WAITING
		_bulbs[i].albedo_color = col * 0.6
		_bulbs[i].emission = col
		_bulbs[i].emission_energy_multiplier = 2.4
		_lights[i].light_color = col
		_lights[i].light_energy = 1.3
	if _seen >= 0 and done > _seen and not _lights.is_empty():
		KineticAudio.play_world_3d("lamp_click", to_global(lamp_spots[mini(done, lamp_spots.size()) - 1]), 4.0, 0.8, 0.02, 30.0, 160.0, KineticAudio.BUS_WORLD)
	_seen = done


func _get_goal() -> float:
	if near > 0.0 and _k <= 0.0 and _player != null and _player.global_position.distance_to(global_position) > near:
		return 0.0
	if _switches.is_empty() or _get_done() < needs:
		return 1.0 if _free_t > 0.0 else 0.0
	if not runs_down:
		return 1.0
	var left := 0.0
	for s in _switches:
		left = maxf(left, s.get_left())
	return maxf(clampf(left * 1.12, 0.0, 1.0), 1.0 if _free_t > 0.0 else 0.0)


func _pose() -> void:
	var far := _k * _k if falls else smoothstep(0.0, 1.0, _k)
	var much := 1.0 - far if starts_away else far
	var turn := Basis.from_euler(turn_deg * (PI / 180.0) * much)
	_body.transform = Transform3D(turn, hinge + shift * much - turn * hinge)


func reset_set_piece() -> void:
	_jam_t = 0.0
	_free_t = 0.0
	_wait_t = 0.0
	if _get_goal() >= 1.0:
		return
	_k = 0.0
	_pose()


func _is_blocked(next_k: float) -> bool:
	if look != Look.DOOR or shift.y <= 0.0 or starts_away or _player == null or _player.is_dead:
		return false
	var q := to_local(_player.global_position)
	if absf(q.x) > piece_size.x * 0.5 + 0.4 or absf(q.z) > piece_size.z * 0.5 + 0.7:
		return false
	var edge := shift.y * smoothstep(0.0, 1.0, next_k) - piece_size.y * 0.5
	return q.y < edge + 0.5 and edge < q.y + _player.slide_collider_height + 0.25


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_t += delta
	if _get_done() != _seen:
		_mark()
	_update_jam(delta)
	var goal := _get_goal()
	if goal > _k:
		_wait_t += delta
		if _wait_t < wait_sec:
			return
		if _k <= 0.0:
			KineticAudio.play_world_3d("struct_screech_02" if falls else "blast_door_unlatch", to_global(_body.position), 2.0, 0.85, 0.04, 34.0, 240.0, KineticAudio.BUS_WORLD)
		_k = minf(goal, _k + delta / (move_sec if _free_t <= 0.0 else 1.0 / JAM_RATE))
		_pose()
		if _k >= 1.0:
			_land()
	elif goal < _k:
		_wait_t = 0.0
		var next := maxf(goal, _k - delta / maxf(back_sec, 0.05))
		if _is_blocked(next):
			return
		_k = next
		_pose()
		if _k <= 0.0:
			_land()


func _update_jam(delta: float) -> void:
	if not runs_down:
		return
	_free_t = maxf(_free_t - delta, 0.0)
	var near := _k <= 0.0 and not _player.is_dead and _player.global_position.distance_to(global_position) < JAM_NEAR
	_jam_t = _jam_t + delta if near else 0.0
	if _jam_t > JAM_SEC:
		_jam_t = 0.0
		_free_t = JAM_OPEN


func _land() -> void:
	var at := to_global(_body.position)
	KineticAudio.play_world_3d("slam_concrete_01" if falls else "gate_slam_shut", at, 3.0 if falls else 0.0, 0.76 if falls else 0.86, 0.05, 36.0, 260.0, KineticAudio.BUS_WORLD)
	var near := clampf(1.0 - _player.global_position.distance_to(at) / 70.0, 0.0, 1.0)
	_player._shake_trauma = clampf(_player._shake_trauma + (0.75 if falls else 0.28) * near, 0.0, 1.0)
	if not falls or near <= 0.0:
		return
	for i in 4:
		var spot := _body.to_global(Vector3((float(i) / 3.0 - 0.5) * piece_size.x, piece_size.y * 0.5, piece_size.z * 0.5))
		_player._spawn_dust_burst(spot, Vector3.UP, 7, 1.6)
