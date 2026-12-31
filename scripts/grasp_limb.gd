@tool
class_name GraspLimb
extends GraspPiece


enum Kind { LOW, HIGH, LEFT, RIGHT }

const PEEK_SEC := 0.26
const LUNGE_SEC := 0.13
const HURT := 34.0
const CLUTCH := 4
const DARK := Color(0.012, 0.008, 0.008)

@export var kind: Kind = Kind.LOW
@export var span: Vector2 = Vector2(7.0, 5.0)
@export var side: float = 1.0

var _arms: GraspArms
var _rubble: GraspRubble
var _holes: Array[MeshInstance3D] = []
var _from: PackedVector3Array = PackedVector3Array()
var _to: PackedVector3Array = PackedVector3Array()
var _hurt: bool = false

static var _dark: StandardMaterial3D


func _build() -> void:
	var half := span.x * 0.5
	_from.clear()
	_to.clear()
	_holes.clear()
	match kind:
		Kind.LOW:
			for q: Vector3 in [Vector3(0.30, 0.34, 1.0), Vector3(0.66, -0.12, -1.0), Vector3(0.46, -0.52, 1.0)]:
				_from.append(Vector3(q.z * side * half, q.x + 0.30, q.y))
				_to.append(Vector3(-q.z * side * (half - 0.12), q.x, q.y))
		Kind.HIGH:
			for q: Vector3 in [Vector3(1.86, 0.3, 1.0), Vector3(2.45, -0.2, -1.0), Vector3(3.05, 0.2, 1.0), Vector3(3.75, -0.3, -1.0)]:
				_from.append(Vector3(q.z * side * half, q.x + 0.4, q.y))
				_to.append(Vector3(-q.z * side * (half - 0.12), q.x, q.y))
		_:
			var s := -1.0 if kind == Kind.LEFT else 1.0
			for q: Vector3 in [Vector3(0.90, 0.2, 0.66), Vector3(0.62, -0.25, 0.94), Vector3(0.40, 0.3, 0.30), Vector3(0.16, -0.05, 0.20)]:
				_from.append(Vector3(s * half * q.z, span.y, q.y))
				_to.append(Vector3(s * half * q.x, 0.12, q.y))
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = DARK
		_dark.roughness = 1.0
	for p in _from:
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.62
		cyl.bottom_radius = 0.62
		cyl.height = 0.05
		cyl.radial_segments = 7
		cyl.rings = 0
		disc.mesh = cyl
		disc.material_override = _dark
		disc.position = p
		if absf(p.y - span.y) > 0.01:
			disc.rotation.z = PI * 0.5
		disc.visible = false
		add_child(disc)
		_holes.append(disc)
	if Engine.is_editor_hint():
		return
	_arms = GraspArms.new()
	add_child(_arms)
	_arms.setup(_from.size(), _from.size() * CLUTCH)
	_arms.set_clear(1.1)
	_arms.visible = false
	_rubble = GraspRubble.new()
	add_child(_rubble)
	_rubble.setup(26, CHUNK, 0.6)


func reset_set_piece() -> void:
	super.reset_set_piece()
	_hurt = false
	_arms.visible = false
	_rubble.hush()
	for disc in _holes:
		disc.visible = false


func _fire() -> void:
	_t = 0.0
	_arms.visible = true
	for i in _from.size():
		_holes[i].visible = true
		_arms.girth[i] = [0.31, 0.23, 0.27, 0.20][i % 4]
		_arms.palm[i] = [2.9, 2.2, 2.5, 1.9][i % 4]
		_arms.pose[i] = 4
	_rubble.burst(to_global(_from[0]), Vector3(0.8, 0.8, 0.8), global_basis * ((_to[0] - _from[0]).normalized() * 7.0), global_position.y)
	_sound("grasp_crack_0%d" % (randi() % 3 + 1), _from[0], 3.0)
	KineticAudio.play_world_3d("concrete_chip_01", to_global(_from[0]), 2.0, 0.8, 0.08, 16.0, 90.0, KineticAudio.BUS_WORLD)


func _pose(delta: float) -> void:
	for i in _from.size():
		var a := _from[i]
		var b := _to[i]
		var way := (b - a).normalized()
		var late := 0.05 * float(i)
		var peek := smoothstep(0.0, 0.10, _t - late)
		var f := clampf((_t - PEEK_SEC - late) / LUNGE_SEC, 0.0, 1.0)
		var tip := a + way * 0.75 * peek
		tip = tip.lerp(b, f * f)
		if f >= 1.0:
			tip += Vector3(0.0, sin(_t * 9.0 + float(i)) * 0.03, 0.0)
		_arms.pose[i] = 0 if f > 0.0 else 4
		_arms.root[i] = to_global(a - way * 0.5)
		_arms.tip[i] = to_global(tip)
		_arms.length[i] = _arms.root[i].distance_to(_arms.tip[i]) * (1.05 + 0.02 * float(i % 3))
		var across := way.cross(global_basis.z if absf(way.z) < 0.7 else Vector3.RIGHT).normalized()
		var over := across.cross(way)
		for k in CLUTCH:
			var turn := TAU * (float(k) + 0.35 * float(i)) / float(CLUTCH)
			var rim := across * cos(turn) + over * sin(turn)
			var grown := smoothstep(0.04 * float(k), 0.16 + 0.04 * float(k), _t)
			var hold := (rim * 0.9 + way * (0.55 + 0.25 * sin(_t * 7.0 + float(k + i * 3)))).normalized()
			_arms.pose[_arms.arms + i * CLUTCH + k] = (k + i) % 4
			_arms.place_loose(i * CLUTCH + k, to_global(a + rim * 0.42 + way * 0.12), global_basis * hold, 1.35 * grown)
		_arms.pole[i] = Vector3.UP if kind == Kind.LOW or kind == Kind.HIGH else global_basis.z
		var flat := kind == Kind.LOW or kind == Kind.HIGH
		_arms.lay[i] = (global_basis * (Vector3.UP if flat else Vector3(0.0, 0.0, 1.0))) if f >= 1.0 else Vector3.ZERO
	_arms.refresh(global_position)
	if delta > 0.0 and _t - delta < PEEK_SEC + LUNGE_SEC and _t >= PEEK_SEC + LUNGE_SEC:
		_sound("grasp_slap_0%d" % (randi() % 4 + 1), _to[0], 6.0, 0.8)
		_sound("grasp_lunge", _to[0], -4.0, 1.1)


func _is_struck(at: Vector3) -> bool:
	if absf(at.z) > 0.75 or absf(at.x) > span.x * 0.5 + 0.5 or at.y < -1.0:
		return false
	match kind:
		Kind.LOW:
			return at.y < 0.72
		Kind.HIGH:
			return at.y + (0.88 if _player._is_sliding else 1.8) > 1.66 and at.y < 3.4
		Kind.LEFT:
			return at.x < 0.10 and at.y < span.y - 0.4
	return at.x > -0.10 and at.y < span.y - 0.4


func _physics_process(delta: float) -> void:
	if not _find_player():
		return
	var at := _get_offset()
	if _t < 0.0:
		if _is_due(at, lead_sec):
			_fire()
			_pose(0.0)
		return
	_t += delta
	if _t > 9.0:
		_arms.visible = false
		return
	_pose(delta)
	if _hurt or _player.is_dead or _t < PEEK_SEC + LUNGE_SEC * 0.6 or not _is_struck(at):
		return
	_hurt = true
	if _player.wrecking_timer > 0.0:
		_t = 9.0
		return
	_player.take_damage(HURT, to_global(_to[0]), 0.0, LABEL)
	_player.velocity = Vector3(_player.velocity.x * 0.5, _player.velocity.y, _player.velocity.z * 0.5)
	_sound("grasp_grab", at, -2.0, 1.2)
