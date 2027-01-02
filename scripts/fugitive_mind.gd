class_name FugitiveMind
extends RackMind


const SPARED := Vector2(0.86, 0.46)
const CROWDED := 21.0
const SHORT_SALVO := 6
const SMASH_AHEAD := 5.0

var cornered: bool = false
var hunt: RocketHunt

var _hops: PackedVector3Array = PackedVector3Array()
var _perch: Vector3 = Vector3.INF
var _puff_cd: float = 0.0


func reset() -> void:
	super()
	cornered = false
	_hops.clear()
	_perch = Vector3.INF


func is_fleeing() -> bool:
	return _leap_t >= 0.0 or not _hops.is_empty()


func flee(points: PackedVector3Array) -> void:
	_hops.append_array(points)
	_perch = points[points.size() - 1]
	_spot = _perch
	_goal_cd = 0.0
	body.aim = 0.0
	body.flare = 1.0
	_go(Act.SEEK, 1.1)
	_say("bug_rev", _get_core(), 1.0, 1.15, 130.0)


func stand(at: Vector3) -> void:
	_perch = at


func call_out() -> void:
	body.flare = 1.0
	body.jaw = 1.0
	_say("flood_horn", _get_core(), -5.0, 1.55, 170.0)


func spare(amount: float) -> float:
	if cornered or hunt == null:
		return amount
	var least := _e.max_hp * lerpf(SPARED.x, SPARED.y, hunt.get_progress())
	if _e.hp - amount > least:
		return amount
	hunt.spook(_e)
	return maxf(0.0, _e.hp - least)


func _pick(rate: Callable, tries: int = 9) -> Vector3:
	return super(rate, tries) if cornered or _perch == Vector3.INF else _perch


func _steer(goal: Vector3, delta: float) -> Vector3:
	return super(goal, delta) if cornered else goal


func _leap_if_stuck(goal: Vector3) -> bool:
	return cornered and super(goal)


func _is_crowded() -> bool:
	if not cornered and hunt != null and not is_fleeing() and _seen and _get_core().distance_to(_p.global_position) < CROWDED:
		hunt.spook(_e)
		return true
	return super()


func _think(delta: float) -> void:
	if not _hops.is_empty():
		var next := _hops[0]
		_hops.remove_at(0)
		_begin_leap(next)
		return
	super(delta)


func _brace(delta: float) -> void:
	super(delta)
	if _step == Act.SALVO and not cornered:
		_left = SHORT_SALVO


func _fly(delta: float) -> void:
	super(delta)
	_puff_cd -= delta
	if _puff_cd <= 0.0:
		_puff_cd = 0.05
		RocketSmoke.of(_e).puff(_get_core() - Vector3(0.0, 0.8, 0.0), 1.1, RocketSmoke.Kind.PLAIN)
	var way := _e.velocity.normalized()
	if way.length_squared() < 0.5:
		return
	var from := _get_core()
	for off: Vector3 in [Vector3.ZERO, Vector3(0.0, -1.3, 0.0)]:
		var q := PhysicsRayQueryParameters3D.create(from + off, from + off + way * SMASH_AHEAD, 1)
		q.collide_with_areas = false
		var hit := _e.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and _break_wall(hit["collider"] as Node, way):
			return
