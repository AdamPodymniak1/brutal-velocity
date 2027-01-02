@tool
class_name IceDeck
extends AnimatableBody3D


enum Kind { THICK, THIN, FLOE }
enum State { WHOLE, CRACKING, GONE, FREEZING }

const THICK_ICE: Material = preload("res://materials/ice_thick.tres")
const THIN_ICE: Material = preload("res://materials/ice_thin.tres")
const SLAM_SPEED := 15.0
const FREEZE_SEC := 1.3
const SHARDS := 22
const SHARD_LIFE := 2.4
const SINK_SPEED := 1.15
const RISE_SPEED := 1.6
const TILT := 0.075
const GROUP := &"ice"

@export var kind: Kind = Kind.THICK
@export var deck_size: Vector3 = Vector3(8.0, 0.8, 8.0)
@export var rough: float = 0.34
@export var hold_sec: float = 0.62
@export var refreeze_sec: float = 4.0
@export var sink_depth: float = 2.0
@export var drift: Vector3 = Vector3.ZERO
@export var drift_sec: float = 5.0
@export var drift_phase: float = 0.0
@export var skin: Material

var _state: State = State.WHOLE
var _t: float = 0.0
var _clock: float = 0.0
var _rest: Vector3 = Vector3.ZERO
var _down: float = 0.0
var _lean: Vector2 = Vector2.ZERO
var _mesh: MeshInstance3D
var _col: CollisionShape3D
var _shards: MultiMeshInstance3D
var _shard_xf: Array[Transform3D] = []
var _shard_vel: PackedVector3Array = PackedVector3Array()
var _shard_spin: PackedVector3Array = PackedVector3Array()
var _shard_t: float = -1.0
var _player: PlayerController
var _was_on: bool = false
var _fall: float = 0.0


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	_rest = position
	_build()
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	add_to_group(&"resettable_set_pieces")
	if kind == Kind.THICK and drift == Vector3.ZERO:
		set_physics_process(false)


func _get_rim(rng: RandomNumberGenerator) -> PackedVector2Array:
	var half := Vector2(deck_size.x, deck_size.z) * 0.5
	var out := PackedVector2Array()
	var cut := minf(minf(half.x, half.y) * 0.5, 1.1)
	var corners: Array[Vector2] = [Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y), Vector2(half.x, -half.y)]
	for i in 4:
		var here := corners[i]
		var before := (corners[(i + 3) % 4] - here).normalized()
		var after := (corners[(i + 1) % 4] - here).normalized()
		out.append(here + before * cut * rng.randf_range(0.4, 1.0))
		out.append(here + after * cut * rng.randf_range(0.4, 1.0))
		var far := here.distance_to(corners[(i + 1) % 4])
		var count := maxi(1, int(far / 2.4))
		for k in range(1, count):
			var inward := Vector2(-after.y, after.x)
			if inward.dot(-here) < 0.0:
				inward = -inward
			out.append(here + after * far * (float(k) + rng.randf_range(-0.25, 0.25)) / float(count) + inward * rng.randf_range(0.0, rough))
	return out


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i((position * 3.0).round()))
	var rim := _get_rim(rng)
	var low := PackedVector2Array()
	for p in rim:
		low.append(p * rng.randf_range(0.80, 0.93))
	var top := deck_size.y * 0.5
	var bottom := PackedFloat32Array()
	for p in rim:
		bottom.append(-top - rng.randf_range(0.0, 0.3) * deck_size.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := rim.size()
	var points := PackedVector3Array()
	for i in n:
		var j := (i + 1) % n
		var a := Vector3(rim[i].x, top, rim[i].y)
		var b := Vector3(rim[j].x, top, rim[j].y)
		var c := Vector3(low[j].x, bottom[j], low[j].y)
		var d := Vector3(low[i].x, bottom[i], low[i].y)
		for v: Vector3 in [Vector3(0.0, top, 0.0), a, b, a, d, c, a, c, b, d, Vector3(0.0, -top * 1.25, 0.0), c]:
			st.add_vertex(v)
		points.append(a)
		points.append(d)
	st.generate_normals()
	_mesh = MeshInstance3D.new()
	_mesh.name = "Slab"
	_mesh.mesh = st.commit()
	_mesh.material_override = skin if skin != null else (THIN_ICE if kind == Kind.THIN else THICK_ICE)
	_mesh.set_instance_shader_parameter(&"seed", Vector3(rng.randf() * 40.0, rng.randf() * 9.0, rng.randf() * 40.0))
	add_child(_mesh)
	_col = CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	_col.shape = hull
	add_child(_col)


func is_whole() -> bool:
	return _state == State.WHOLE or _state == State.CRACKING


func reset_set_piece() -> void:
	_state = State.WHOLE
	_t = 0.0
	_clock = 0.0
	_down = 0.0
	_lean = Vector2.ZERO
	_was_on = false
	_shard_t = -1.0
	if _shards != null:
		_shards.visible = false
	_show_whole(1.0)
	_mesh.set_instance_shader_parameter(&"strain", 0.0)
	_place(0.0)


func _show_whole(size: float) -> void:
	_mesh.visible = size > 0.01
	_mesh.scale = Vector3(size, 1.0, size)
	_col.disabled = size < 0.99


func _is_ridden() -> bool:
	if not _player.is_on_floor():
		return false
	var at := to_local(_player.global_position)
	return absf(at.y - deck_size.y * 0.5) < 0.5 and absf(at.x) < deck_size.x * 0.5 + 0.2 and absf(at.z) < deck_size.z * 0.5 + 0.2


func _get_drift() -> Vector3:
	return drift * (0.5 - 0.5 * cos(TAU * (_clock / drift_sec + drift_phase))) if drift != Vector3.ZERO else Vector3.ZERO


func _place(delta: float) -> void:
	_clock += delta
	var bob := 0.07 * sin(_clock * 1.7 + _rest.x + _rest.z) if kind == Kind.FLOE else 0.0
	position = _rest + _get_drift() + Vector3(0.0, bob - _down, 0.0)
	if kind == Kind.FLOE:
		basis = Basis.from_euler(Vector3(_lean.y, 0.0, -_lean.x))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_t += delta
	var on := is_whole() and _is_ridden()
	if on and not _was_on:
		_feel_landing()
	_was_on = on
	_fall = 0.0 if _player.is_on_floor() else _player.velocity.y
	if kind == Kind.FLOE:
		_float(on, delta)
	if kind == Kind.FLOE or drift != Vector3.ZERO:
		_place(delta)
	match _state:
		State.WHOLE:
			if on and kind == Kind.THIN:
				_crack()
		State.CRACKING:
			_mesh.set_instance_shader_parameter(&"strain", clampf(0.25 + 0.75 * _t / hold_sec, 0.0, 1.0))
			_mesh.position = Vector3(sin(_t * 91.0), -0.4 * _t, cos(_t * 77.0)) * 0.03
			if _t >= hold_sec:
				shatter()
		State.GONE:
			if refreeze_sec > 0.0 and _t >= refreeze_sec and not _is_in_way():
				_state = State.FREEZING
				_t = 0.0
				_mesh.set_instance_shader_parameter(&"strain", 0.0)
				KineticAudio.play_world_3d("ice_freeze", global_position, -6.0, randf_range(0.9, 1.1), 0.05, 12.0, 70.0, KineticAudio.BUS_WORLD)
		State.FREEZING:
			_show_whole(clampf(_t / FREEZE_SEC, 0.02, 0.98))
			if _t >= FREEZE_SEC and not _is_in_way():
				_state = State.WHOLE
				_show_whole(1.0)
	if _shard_t >= 0.0:
		_fly_shards(delta)


func _is_in_way() -> bool:
	var at := to_local(_player.global_position)
	return at.y > -3.2 and at.y < deck_size.y * 0.5 - 0.1 and absf(at.x) < deck_size.x * 0.5 + 0.6 and absf(at.z) < deck_size.z * 0.5 + 0.6


func _feel_landing() -> void:
	KineticAudio.play_world_3d("ice_step_0%d" % (1 + randi() % 3), _player.global_position, -3.0, randf_range(0.85, 1.05), 0.05, 10.0, 60.0, KineticAudio.BUS_WORLD)
	if kind == Kind.THIN and _fall < -SLAM_SPEED * 1.6:
		_crack()
		_t = hold_sec * 0.72


func _crack() -> void:
	_state = State.CRACKING
	_t = 0.0
	KineticAudio.play_world_3d("ice_crack_0%d" % (1 + randi() % 3), global_position, 0.0, randf_range(0.92, 1.1), 0.05, 14.0, 90.0, KineticAudio.BUS_WORLD)


func shatter() -> void:
	if not is_whole():
		return
	_state = State.GONE
	_t = 0.0
	_mesh.position = Vector3.ZERO
	_show_whole(0.0)
	_throw_shards()
	KineticAudio.play_world_3d("ice_break_0%d" % (1 + randi() % 2), global_position, 0.0, randf_range(0.92, 1.08), 0.05, 18.0, 120.0, KineticAudio.BUS_WORLD)


func _float(on: bool, delta: float) -> void:
	var at := to_local(_player.global_position) if on else Vector3.ZERO
	var want := Vector2(clampf(at.x / maxf(deck_size.x, 1.0), -0.5, 0.5), clampf(at.z / maxf(deck_size.z, 1.0), -0.5, 0.5)) * 2.0 * TILT
	_lean = _lean.lerp(want, clampf(delta * 2.6, 0.0, 1.0))
	_down = move_toward(_down, sink_depth if on else 0.0, delta * (SINK_SPEED if on else RISE_SPEED))


func _throw_shards() -> void:
	if _shards == null:
		var bit := PrismMesh.new()
		bit.size = Vector3(1.0, 0.9, 0.26)
		bit.material = THIN_ICE
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bit
		mm.instance_count = SHARDS
		_shards = MultiMeshInstance3D.new()
		_shards.multimesh = mm
		_shards.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
		_shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shards)
	_shards.visible = true
	_shard_xf.clear()
	_shard_vel.clear()
	_shard_spin.clear()
	_shard_t = 0.0
	for i in SHARDS:
		var spot := Vector3(randf_range(-0.46, 0.46) * deck_size.x, 0.0, randf_range(-0.46, 0.46) * deck_size.z)
		var size := randf_range(0.5, 1.5)
		_shard_xf.append(Transform3D(Basis.from_euler(Vector3(PI * 0.5, randf() * TAU, 0.0)).scaled(Vector3.ONE * size), spot))
		_shard_vel.append(Vector3(randf_range(-1.6, 1.6), randf_range(-3.5, 0.8), randf_range(-1.6, 1.6)))
		_shard_spin.append(Vector3(randf_range(-5.0, 5.0), randf_range(-3.0, 3.0), randf_range(-5.0, 5.0)))
	if _player != null:
		ImpactFx.of(self).scatter("glass", global_position, Vector3.DOWN * 2.0, 16, 4.0, global_position.y - 30.0, Vector3(deck_size.x, 0.3, deck_size.z) * 0.4)


func _fly_shards(delta: float) -> void:
	_shard_t += delta
	if _shard_t > SHARD_LIFE:
		_shard_t = -1.0
		_shards.visible = false
		return
	for i in _shard_xf.size():
		_shard_vel[i] += Vector3(0.0, -25.0 * delta, 0.0)
		var xf := _shard_xf[i]
		xf.origin += _shard_vel[i] * delta
		xf.basis = Basis.from_euler(_shard_spin[i] * delta) * xf.basis
		_shard_xf[i] = xf
		_shards.multimesh.set_instance_transform(i, xf)
