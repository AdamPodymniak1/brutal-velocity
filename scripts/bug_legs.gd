class_name BugLegs
extends Node3D


const TIPS := 3

static var _bone: ArrayMesh
static var _claw: ArrayMesh

var count: int = 6
var size: float = 1.0
var sound: String = "bug_step_0%d"
var sound_vol: float = -5.0
var curl: float = 0.0
var limp: bool = false
var raised: float = 0.0
var raise_at: Vector3 = Vector3.ZERO

var _hip: PackedVector3Array = PackedVector3Array()
var _rest: PackedVector3Array = PackedVector3Array()
var _foot: PackedVector3Array = PackedVector3Array()
var _hold: PackedVector3Array = PackedVector3Array()
var _goal: PackedVector3Array = PackedVector3Array()
var _from: PackedVector3Array = PackedVector3Array()
var _knee: PackedVector3Array = PackedVector3Array()
var _step_t: PackedFloat32Array = PackedFloat32Array()
var _step_sec: PackedFloat32Array = PackedFloat32Array()
var _grips: Array[bool] = []
var _steps: Array[bool] = []
var _found: Array[bool] = []
var _bones: MultiMesh
var _claws: MultiMesh
var _t: float = 0.0
var _turn: int = 0
var _noise_cd: float = 0.0
var _awake: bool = false


static func _make_art() -> void:
	if _bone != null:
		return
	_bone = SeraphLegs._lathe([
		[0.00, 0.70, BugArt.RAW], [0.05, 1.45, BugArt.MEAT], [0.13, 1.25, BugArt.RAW], [0.18, 0.62, BugArt.IRON],
		[0.34, 0.52, BugArt.RUST], [0.37, 0.92, BugArt.IRON], [0.43, 0.92, BugArt.IRON], [0.46, 0.50, BugArt.IRON], [0.74, 0.44, BugArt.RUST],
		[0.80, 0.80, BugArt.RAW], [0.92, 1.10, BugArt.MEAT], [1.00, 0.75, BugArt.RAW],
	], 6)
	_claw = SeraphLegs._lathe([
		[0.00, 1.30, BugArt.MEAT], [0.20, 1.0, BugArt.IRON], [0.55, 0.62, BugArt.RUST], [1.00, 0.04, BugArt.CHROME],
	], 5)


func _ready() -> void:
	top_level = true
	_make_art()
	_bones = _make_batch(_bone, count * 3)
	_claws = _make_batch(_claw, count * TIPS)
	for a: PackedVector3Array in [_hip, _rest, _foot, _hold, _goal, _from, _knee]:
		a.resize(count)
	_step_t.resize(count)
	_step_sec.resize(count)
	_grips.resize(count)
	_steps.resize(count)
	_found.resize(count)
	var pairs := count / 2
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var along := lerpf(-1.0, 1.0, float(i / 2) / float(maxi(pairs - 1, 1)))
		_hip[i] = Vector3(side * 0.74, -0.34, along * 0.80) * size
		_rest[i] = Vector3(side * (2.75 - 0.30 * absf(along)), 0.0, along * 2.15 - 0.1) * size
	visible = false


func _make_batch(mesh: Mesh, many: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = many
	batch.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = batch
	mi.material_override = BugArt.get_paint()
	add_child(mi)
	return batch


func wake(core: Vector3, facing: Basis) -> void:
	_awake = true
	limp = false
	curl = 0.0
	raised = 0.0
	visible = true
	for i in count:
		_foot[i] = core + facing * (_rest[i] * 0.7 + Vector3(0.0, -1.2 * size, 0.0))
		_knee[i] = core + facing * (_rest[i] * 0.6 + Vector3(0.0, 0.8 * size, 0.0))
		_grips[i] = false
		_steps[i] = false
		_found[i] = false
		_look(i, core, facing, Vector3.ZERO)
		if _found[i]:
			_hold[i] = _goal[i]
			_foot[i] = _goal[i]
			_grips[i] = true


func rest() -> void:
	_awake = false
	visible = false


func flinch(push: Vector3) -> void:
	for i in count:
		_knee[i] += (push * 0.02 + Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)) * 0.4) * size


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(q)


func _look(i: int, core: Vector3, facing: Basis, drift: Vector3) -> void:
	var at := core + facing * _rest[i] + (drift * 0.13).limit_length(1.5 * size)
	var hip := core + facing * _hip[i]
	var side := _cast(hip, Vector3(at.x, core.y + 0.5 * size, at.z))
	if not side.is_empty():
		_goal[i] = side["position"]
		_found[i] = true
		return
	var hit := _cast(Vector3(at.x, core.y + 0.6 * size, at.z), at - Vector3(0.0, 4.4 * size, 0.0))
	if hit.is_empty():
		hit = _cast(Vector3(at.x, core.y - 1.7 * size, at.z), Vector3(core.x, core.y - 2.6 * size, core.z).lerp(Vector3(at.x, core.y - 2.6 * size, at.z), -0.8))
	_found[i] = not hit.is_empty()
	if _found[i]:
		_goal[i] = hit["position"]


func update(delta: float, core: Vector3, facing: Basis, drift: Vector3) -> void:
	if not _awake:
		return
	_t += delta
	_noise_cd = maxf(0.0, _noise_cd - delta)
	global_position = core
	_turn = (_turn + 1) % count
	if not limp and curl < 0.5:
		_look(_turn, core, facing, drift)
		_look((_turn + count / 2) % count, core, facing, drift)
	var busy := [0, 0]
	for i in count:
		if _steps[i]:
			busy[(i + i / 2) % 2] += 1
	var long := 2.35 * size
	for i in count:
		var hip := core + facing * _hip[i]
		if limp or curl > 0.5:
			var way := facing * Vector3(_rest[i].x, 0.0, _rest[i].z)
			var tuck := hip + way * (0.62 if limp else 0.10) + Vector3(0.0, (0.5 + 0.5 * sin(float(i) * 2.0) if limp else -0.5) * size, 0.0)
			_foot[i] = _foot[i].lerp(tuck, clampf(delta * (4.0 if limp else 14.0), 0.0, 1.0))
			_grips[i] = false
			_steps[i] = false
		elif raised > 0.01 and i < 2:
			var up := hip + facing * Vector3(_rest[i].x * 0.35, 2.3 * size, -1.3 * size)
			_foot[i] = _foot[i].lerp(up.lerp(raise_at, maxf(0.0, raised - 1.0)), clampf(delta * 22.0, 0.0, 1.0))
			_grips[i] = false
			_steps[i] = false
		elif _steps[i]:
			_step_t[i] += delta / _step_sec[i]
			var f := minf(_step_t[i], 1.0)
			_hold[i] = _hold[i].lerp(_goal[i], clampf(delta * 10.0, 0.0, 1.0)) if _found[i] else _hold[i]
			_foot[i] = _from[i].lerp(_hold[i], f * f * (3.0 - 2.0 * f)) + Vector3(0.0, sin(PI * f) * 0.85 * size, 0.0)
			if f >= 1.0:
				_steps[i] = false
				_grips[i] = true
				_plant(_hold[i])
		elif _grips[i]:
			var far := _hold[i].distance_to(hip)
			var off := _hold[i].distance_to(_goal[i]) if _found[i] else 0.0
			var group := (i + i / 2) % 2
			if far > long * 1.97 or off > 1.05 * size and busy[1 - group] == 0 or off > 2.3 * size:
				if _found[i] and _goal[i].distance_to(hip) < long * 1.95:
					_begin(i, drift)
					busy[group] += 1
				elif far > long * 1.97:
					_grips[i] = false
		else:
			if _found[i] and _goal[i].distance_to(hip) < long * 1.95:
				_begin(i, drift)
			var grope := hip + facing * (_rest[i] * 0.72) + Vector3(sin(_t * 8.0 + float(i) * 2.0), -1.1 + 0.4 * sin(_t * 6.0 + float(i)), cos(_t * 7.0 + float(i))) * 0.5 * size
			_foot[i] = _foot[i].lerp(grope, clampf(delta * 9.0, 0.0, 1.0))
		var bent := _bend(hip, _foot[i], long, facing * Vector3(signf(_rest[i].x) * 0.7, 1.5 if not limp else 0.5, 0.0))
		_knee[i] = _knee[i].lerp(bent, clampf(delta * 26.0, 0.0, 1.0))
	_draw(core, facing, long)


func _begin(i: int, drift: Vector3) -> void:
	_from[i] = _foot[i]
	_hold[i] = _goal[i]
	_steps[i] = true
	_grips[i] = false
	_step_t[i] = 0.0
	_step_sec[i] = clampf(0.24 - drift.length() * 0.007, 0.10, 0.24)


func _plant(at: Vector3) -> void:
	if _noise_cd > 0.0:
		return
	_noise_cd = 0.075
	KineticAudio.play_world_3d(sound % (randi() % 3 + 1), at, sound_vol, randf_range(0.88, 1.14), 0.04, 9.0, 60.0, KineticAudio.BUS_WORLD)


func _bend(a: Vector3, b: Vector3, long: float, pole: Vector3) -> Vector3:
	var line := b - a
	var span := clampf(line.length(), 0.05, long * 1.99)
	var along := line.normalized()
	var out := pole - along * pole.dot(along)
	out = out.normalized() if out.length_squared() > 0.001 else Vector3.UP
	return a + along * span * 0.5 + out * sqrt(maxf(long * long - span * span * 0.25, 0.0))


func _put(n: int, a: Vector3, b: Vector3, thick: float, core: Vector3) -> void:
	var line := b - a
	var span := maxf(line.length(), 0.02)
	var up := line / span
	var side := up.cross(Vector3(0.31, 0.12, 0.94)).normalized()
	_bones.set_instance_transform(n, Transform3D(Basis(side * thick, up * span, side.cross(up) * thick), a - core))


func _draw(core: Vector3, facing: Basis, _long: float) -> void:
	for i in count:
		var hip := core + facing * _hip[i]
		_put(i * 3, hip, _knee[i], 0.150 * size, core)
		_put(i * 3 + 1, _knee[i], _foot[i], 0.115 * size, core)
		_put(i * 3 + 2, hip.lerp(_knee[i], 0.55) + Vector3(0.0, 0.10 * size, 0.0), _knee[i].lerp(_foot[i], 0.42), 0.055 * size, core)
		var down := (_foot[i] - _knee[i]).normalized()
		var side := down.cross(Vector3(0.2, 0.1, 0.97)).normalized()
		var other := down.cross(side)
		for k in TIPS:
			var a := TAU * float(k) / float(TIPS) + float(i)
			var toe := (down * 0.9 + (side * cos(a) + other * sin(a)) * (0.5 if _grips[i] else 0.8)).normalized()
			var s := toe.cross(Vector3(0.2, 0.9, 0.3)).normalized()
			_claws.set_instance_transform(i * TIPS + k, Transform3D(Basis(s * 0.085 * size, toe * 0.52 * size, s.cross(toe) * 0.085 * size), _foot[i] - down * 0.34 * size - core))
