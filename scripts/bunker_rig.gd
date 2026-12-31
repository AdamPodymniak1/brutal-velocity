@tool
class_name BunkerRig
extends Node3D


@export var arm_ahead: float = 60.0
@export var flow_pace: float = 21.0
@export var lane: Vector2 = Vector2(30.0, 26.0)
@export var heading_deg: float = 0.0
@export var lamp: bool = true

const SETTLE := 0.34
const RATE_LOW := 0.62
const RATE_HIGH := 1.6

static var _bulb_mats: Dictionary = {}

var _player: PlayerController
var _since: float = -1.0
var _clock: float = 0.0
var _rate: float = 1.0
var _pace: float = 21.0
var _was_z: float = INF
var _turn: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func _build() -> void:
	pass


func _run(_delta: float) -> void:
	pass


func _on_armed() -> void:
	pass


func reset_set_piece() -> void:
	_since = -1.0
	_clock = 0.0
	_rate = 1.0
	_pace = flow_pace
	_was_z = INF
	_turn = 0.0


func _is_armed() -> bool:
	return _since >= 0.0


func _get_lead() -> float:
	return _since - arm_ahead / flow_pace


func _get_cycle() -> float:
	return 0.0


func get_clock() -> float:
	return _clock


func _keep_time(delta: float) -> void:
	var want := 1.0
	var whole := _get_cycle()
	var at := _get_player_offset()
	var closing := (_was_z - at.z) / maxf(delta, 0.0001) if _was_z != INF else 0.0
	_was_z = at.z
	if absf(closing) < 90.0:
		_pace = lerpf(_pace, clampf(closing, flow_pace * 0.6, 40.0), clampf(delta * 4.0, 0.0, 1.0))
	if whole > 0.0 and arm_ahead > 0.0 and closing > 2.0 and at.z < arm_ahead * 1.6 and at.z > arm_ahead * SETTLE and absf(at.x) < lane.x and absf(at.y) < lane.y:
		var left := at.z / _pace
		var miss := wrapf(-(_clock + left), -whole * 0.5, whole * 0.5)
		if absf(miss) > whole * 0.36 and _turn != 0.0 and signf(miss) != _turn:
			miss += _turn * whole
		_turn = signf(miss)
		want = clampf(1.0 + miss / maxf(left - arm_ahead * SETTLE / _pace, 0.3), RATE_LOW, RATE_HIGH)
	else:
		_turn = 0.0
	_rate = move_toward(_rate, want, delta * 2.4)
	_clock += _rate * delta


func _sees_player_coming() -> bool:
	var at := _get_player_offset()
	return at.z < arm_ahead and at.z > -4.0 and absf(at.x) < lane.x and absf(at.y) < lane.y


func _get_player_offset() -> Vector3:
	return (_player.global_position - global_position).rotated(Vector3.UP, -deg_to_rad(heading_deg))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_keep_time(delta)
	if _since >= 0.0:
		_since += delta
	elif not _player.is_dead and _sees_player_coming():
		_since = maxf(0.0, (arm_ahead - _get_player_offset().z) / flow_pace)
		_on_armed()
	_run(delta)


func _add_mesh(mesh: Mesh, mat: Material, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	(parent if parent != null else self).add_child(mi)
	return mi


func _add_box(size: Vector3, mat: Material, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add_mesh(box, mat, at, parent)


func _make_shape(size: Vector3, at: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = at
	return col


func _add_lamp(at: Vector3, color: Color, far: float = 9.0, power: float = 1.6, parent: Node3D = null) -> OmniLight3D:
	if not _bulb_mats.has(color):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		_bulb_mats[color] = mat
	_add_box(Vector3(0.26, 0.16, 0.26), VentFan.STEEL, at + Vector3(0.0, 0.14, 0.0), parent)
	_add_box(Vector3(0.18, 0.18, 0.18), _bulb_mats[color], at, parent)
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = far
	light.light_energy = power
	light.position = at - Vector3(0.0, 0.2, 0.0)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 20.0
	(parent if parent != null else self).add_child(light)
	return light
