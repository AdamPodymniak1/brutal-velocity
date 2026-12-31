@tool
class_name PressRow
extends BunkerRig


const TRIM: Material = preload("res://materials/slide_hazard.tres")
const LABEL := "THE PRESS"
const FALL_SEC := 0.16
const RISE_SEC := 0.42
const RAM := 4.5
const GATE_CLEAR := 2.5
const GATE_LEAST := 9.0

@export var head: Vector3 = Vector3(4.0, 5.0, 3.4)
@export var lift: float = 5.4
@export var lanes: PackedFloat32Array = PackedFloat32Array([-2.2, 2.2])
@export var cycle: float = 1.7
@export var open_lane: int = 0
@export var head_material: Material

var _heads: Array[AnimatableBody3D] = []
var _was: PackedFloat32Array = PackedFloat32Array()
var _fitted: bool = false


func _build() -> void:
	_heads.clear()
	_was.resize(lanes.size())
	for i in lanes.size():
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group(&"no_wallrun")
		body.add_to_group(&"hollow")
		add_child(body)
		_add_box(head, MovingPaint.of(head_material) if head_material != null else null, Vector3(0.0, head.y * 0.5, 0.0), body)
		_add_box(Vector3(head.x + 0.12, 0.6, head.z + 0.12), TRIM, Vector3(0.0, 0.32, 0.0), body)
		_add_box(Vector3(head.x - 0.3, RAM, head.z - 0.3), MovingPaint.of(VentFan.STEEL), Vector3(0.0, head.y + RAM * 0.5, 0.0), body)
		body.add_child(_make_shape(head + Vector3(0.0, RAM, 0.0), Vector3(0.0, (head.y + RAM) * 0.5, 0.0)))
		body.position = Vector3(lanes[i], lift, 0.0)
		if lamp and not Engine.is_editor_hint():
			_add_lamp(Vector3(lanes[i], 0.4, head.z * 0.5 + 0.2), Color(1.0, 0.62, 0.30), 6.5, 1.2, body)
		_heads.append(body)


func _get_height(t: float) -> float:
	var u := fposmod(t, cycle)
	var hold := cycle * 0.5
	if u < FALL_SEC:
		return 1.0 - pow(u / FALL_SEC, 2.0)
	if u < hold:
		return 0.0
	return smoothstep(hold, hold + RISE_SEC, u)


func _get_cycle() -> float:
	return cycle


func get_clock() -> float:
	return maxf(_since, 0.0) - arm_ahead / flow_pace


func _keep_time(_delta: float) -> void:
	if _fitted:
		return
	_fitted = true
	for gate in get_tree().get_nodes_in_group(&"checkpoint_gates"):
		var at := ((gate as Node3D).global_position - global_position).rotated(Vector3.UP, -deg_to_rad(heading_deg))
		if at.z > GATE_LEAST and at.z - GATE_CLEAR < arm_ahead and absf(at.x) < lane.x and absf(at.y) < lane.y:
			arm_ahead = at.z - GATE_CLEAR


func _run(_delta: float) -> void:
	var t := get_clock()
	for i in _heads.size():
		var shift := cycle * (0.25 if i % 2 == open_lane else 0.75)
		var k := _get_height(t - cycle * 0.5 + shift)
		var dropping := k < _was[i]
		var y := lift * k
		if dropping and k <= 0.001 and _was[i] > 0.001:
			_land(i)
		_was[i] = k
		if dropping:
			_crush(i, y)
		_heads[i].position.y = y


func _land(i: int) -> void:
	if _player.global_position.distance_to(global_position) > 70.0:
		return
	KineticAudio.play_world_3d("press_slam", to_global(Vector3(lanes[i], 0.5, 0.0)), 0.0, randf_range(0.94, 1.04), 0.0, 11.0, 90.0, KineticAudio.BUS_WORLD)
	if _player.global_position.distance_to(global_position) < 22.0:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.28)


func _crush(i: int, y: float) -> void:
	if _player.is_dead:
		return
	var at := to_local(_player.global_position)
	if absf(at.x - lanes[i]) > head.x * 0.5 + 0.1 or absf(at.z) > head.z * 0.5 + 0.1 or at.y < -1.0 or at.y > 3.5:
		return
	if y < at.y + 1.5:
		_player.take_damage(400.0, to_global(Vector3(lanes[i], 4.0, 0.0)), 0.0, LABEL)
