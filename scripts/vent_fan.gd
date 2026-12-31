@tool
class_name VentFan
extends BunkerRig


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const BLADES := 5
const HUB := 0.9
const THICK := 0.55
const MARGIN := 0.16
const LABEL := "THE FAN"

@export var hole: Vector2 = Vector2(8.0, 7.0)
@export var gap_deg: float = 128.0
@export var turn: float = 1.25
@export var gap_at_deg: float = 0.0
@export var hurt: float = 400.0

var _wheel: Node3D
var _angle: float = 0.0
var _last_z: float = INF
var _hurt_cd: float = 0.0
var _loop: AudioStreamPlayer3D


func _get_radius() -> float:
	return maxf(hole.x, hole.y) * 0.5 + 0.7


func _build() -> void:
	_wheel = Node3D.new()
	add_child(_wheel)
	var steel := MovingPaint.of(STEEL)
	var solid := TAU - deg_to_rad(gap_deg)
	var wide := solid / float(BLADES)
	for i in BLADES:
		var blade := _add_mesh(_make_blade(wide * 0.9), steel, Vector3.ZERO, _wheel)
		blade.rotation.z = deg_to_rad(gap_deg) * 0.5 + wide * (float(i) + 0.5)
	var hub := CylinderMesh.new()
	hub.top_radius = HUB
	hub.bottom_radius = HUB * 1.1
	hub.height = 1.3
	_add_mesh(hub, steel, Vector3.ZERO, _wheel).rotation.x = PI * 0.5
	for k in 2:
		_add_box(Vector3(0.22, _get_radius() * 2.0, 0.18), STEEL, Vector3(0.0, 0.0, 0.85)).rotation.z = PI * 0.25 + PI * 0.5 * k
	if Engine.is_editor_hint():
		return
	var core := StaticBody3D.new()
	core.collision_layer = 1
	core.collision_mask = 0
	core.add_to_group(&"no_wallrun")
	core.add_child(_make_shape(Vector3(1.4, 1.4, 1.6), Vector3.ZERO))
	add_child(core)
	if lamp:
		for s: float in [-1.0, 1.0]:
			_add_lamp(Vector3(s * (hole.x * 0.5 - 0.35), hole.y * 0.5 - 0.35, 1.3), Color(1.0, 0.66, 0.34), 8.0, 1.3)
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/fan_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 9.0
	_loop.max_distance = 80.0
	_loop.volume_db = -5.0
	add_child(_loop)
	_loop.play(randf() * 3.0)


func _make_blade(wide: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := _get_radius()
	var steps := 4
	for side: float in [1.0, -1.0]:
		for i in steps:
			var a0 := -wide * 0.5 + wide * float(i) / steps
			var a1 := -wide * 0.5 + wide * float(i + 1) / steps
			var z0 := lerpf(-0.42, 0.42, float(i) / steps) + side * 0.05
			var z1 := lerpf(-0.42, 0.42, float(i + 1) / steps) + side * 0.05
			var q := [_spoke(a0, HUB * 0.8, z0 * 0.7), _spoke(a0, far, z0), _spoke(a1, far, z1), _spoke(a1, HUB * 0.8, z1 * 0.7)]
			for k: int in ([0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]):
				st.set_uv(Vector2(q[k].x, q[k].y) * 0.2)
				st.add_vertex(q[k])
	st.generate_normals()
	return st.commit()


func _spoke(a: float, r: float, z: float) -> Vector3:
	return Vector3(sin(a) * r, -cos(a) * r, z)


func _run(delta: float) -> void:
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	var goal := _angle + turn * delta
	if _is_armed():
		var want := deg_to_rad(gap_at_deg) + turn * _get_lead()
		var off := wrapf(want - goal, -PI, PI)
		goal += off * clampf(delta * 5.0, 0.0, 1.0) if _since < 0.9 else off
	_angle = wrapf(goal, -PI, PI)
	_wheel.rotation.z = _angle
	var chest := to_local(_player.global_position + Vector3(0.0, 0.45 if _player._is_sliding else 0.95, 0.0))
	var before := _last_z
	_last_z = chest.z
	if absf(chest.x) > hole.x * 0.5 + 0.6 or absf(chest.y) > hole.y * 0.5 + 0.8 or _player.is_dead:
		return
	if before == INF or signf(before) == signf(chest.z) and absf(chest.z) > THICK:
		return
	var spot := atan2(chest.x, -chest.y)
	if absf(wrapf(spot - _angle, -PI, PI)) < deg_to_rad(gap_deg) * 0.5 - MARGIN * 0.5:
		return
	if _hurt_cd > 0.0:
		return
	_hurt_cd = 0.9
	_player.velocity *= 0.5
	_player.take_damage(hurt, global_position, 0.0, LABEL)
	_player._shake_trauma = maxf(_player._shake_trauma, 0.8)
	KineticAudio.play_world_3d("metal_slam_01", _player.global_position, 1.0, 1.1, 0.05, 14.0, 90.0, KineticAudio.BUS_WORLD)
