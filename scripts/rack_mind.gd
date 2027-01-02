class_name RackMind
extends BugMind


enum Act { SEEK, BRACE, SALVO, RELOAD, SLASH }

const BRACE_SEC := 1.15
const GAP := 0.115
const RELOAD_SEC := 3.3
const PACE := 9.0
const NEAR := 17.0
const FAR := 52.0
const SHY := 7.5

var _shots: Array[CurvyMissile] = []
var _left: int = 0
var _order: int = 0
var _tick: float = 0.0


func is_launcher() -> bool:
	return true


func reset() -> void:
	_drop_shots()
	super()
	_step = Act.SEEK
	_t = 1.2


func hide() -> void:
	_drop_shots()
	super()


func forget_nodes() -> void:
	_shots.clear()
	super()


func is_busy() -> bool:
	return _step != Act.SEEK


func _drop_shots() -> void:
	for m in _shots:
		if is_instance_valid(m):
			m.queue_free()
	_shots.clear()


func _weigh(at: Vector3) -> float:
	return 14.0 if _clear_line(_p.global_position + Vector3(0.0, 1.4, 0.0), at + Vector3(0.0, 2.6, 0.0)) else 0.0


func _rate(at: Vector3) -> float:
	var off := at - _p.global_position
	return -absf(off.length() - 31.0) * 0.8 + clampf(off.y, -4.0, 12.0) * 1.1 - at.distance_to(_get_core()) * 0.16 - (20.0 if off.length() < 14.0 else 0.0)


func _think(delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		if not is_instance_valid(_shots[i]) or _shots[i].is_over:
			_shots.remove_at(i)
	match _step:
		Act.SEEK:
			_seek(delta)
		Act.BRACE:
			_brace(delta)
		Act.SALVO:
			_salvo(delta)
		Act.RELOAD:
			_reload(delta)
		Act.SLASH:
			if _do_slash(delta):
				_go(Act.SEEK, 1.0)
				_begin_leap(_pick(_rate))


func _is_crowded() -> bool:
	if _may_slash():
		_struck = false
		body.aim = 0.0
		_go(Act.SLASH)
		_say("bug_rev", _get_core(), -3.0, 0.95, 70.0)
		return true
	return false


func _seek(delta: float) -> void:
	_e._state = KineticEnemy.AIState.IDLE
	_crouch = move_toward(_crouch, 0.1, delta * 2.0)
	body.glare = 0.25
	body.flare = 0.0
	body.jaw = 0.2
	body.aim = 0.0
	body.shake = 0.0
	body.loaded = 16
	_goal_cd -= delta
	if _goal_cd <= 0.0:
		_goal_cd = randf_range(2.6, 3.8)
		_spot = _pick(_rate)
	var goal := _steer(_spot, delta)
	_crawl(goal, PACE, delta)
	_face(_p.global_position - _get_core() if _seen else goal - _get_core(), delta, 4.0)
	if _is_crowded() or _leap_if_stuck(_spot):
		return
	var dist := _get_core().distance_to(_p.global_position)
	if _t <= 0.0 and _seen and dist > NEAR * 0.6 and dist < FAR and _e._may_attack():
		_go(Act.BRACE, BRACE_SEC)
		_say("rack_arm", _get_core(), 2.0, 1.0, 140.0)


func _brace(delta: float) -> void:
	var to := _p.global_position - _get_core()
	_e._state = KineticEnemy.AIState.AIMING
	_e._state_timer = _e._charge_duration
	_e._aim_dir = to.normalized()
	_crouch = move_toward(_crouch, 1.15, delta * 2.0)
	body.glare = 1.0
	body.flare = 0.8
	body.aim = 1.0
	body.shake = 0.25
	_face(to, delta, 8.0)
	_crawl(_get_core(), 0.0, delta)
	if _t <= 0.0:
		_left = 8 + int(2.0 * clampf(_e.threat, 0.0, 2.0)) + (2 if _e.hp < _e.max_hp * 0.5 else 0)
		_order = 0
		_tick = 0.0
		_go(Act.SALVO)


func _salvo(delta: float) -> void:
	var to := _p.global_position - _get_core()
	_e._state = KineticEnemy.AIState.LOCKED
	body.shake = 0.9
	_face(to, delta, 5.0)
	_crawl(_get_core(), 0.0, delta)
	_tick -= delta
	if _tick <= 0.0 and _left > 0:
		_tick = GAP
		_left -= 1
		_fire()
	if _left <= 0:
		_go(Act.RELOAD, RELOAD_SEC)


func _fire() -> void:
	var rail := 15 - _order
	var from := body.get_muzzle(rail)
	var right := _get_facing() * Vector3.RIGHT
	var way := body.get_rack_way()
	var roof := _e.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_get_core(), _get_core() + Vector3(0.0, 9.0, 0.0), 1))
	if not roof.is_empty():
		way.y *= 0.35
	var fan := (float(_order % 5) - 2.0) * 0.30
	way = way.normalized().rotated(Vector3.UP, fan) + right * fan * 0.2
	_shots.append(CurvyMissile.launch(_e, from, way, _order))
	_order += 1
	body.loaded = maxi(0, 16 - _order)
	body.jolt(-way * 5.0)
	_say("rack_fire_0%d" % (1 + _order % 2), from, 0.0, randf_range(0.92, 1.1), 150.0)
	var smoke := RocketSmoke.of(_e)
	smoke.puff(from, 1.7, RocketSmoke.Kind.BLAST)
	smoke.puff(from - way * 1.8, 1.0, RocketSmoke.Kind.PLAIN)


func _reload(delta: float) -> void:
	_e._state = KineticEnemy.AIState.COOLDOWN
	_crouch = move_toward(_crouch, 0.9, delta * 2.0)
	body.glare = 0.1
	body.flare = 0.35
	body.aim = 0.0
	body.shake = 0.35 if fmod(_act_t, 0.4) < 0.1 else 0.0
	_crawl(_get_core(), 0.0, delta)
	var want := int(16.0 * clampf(_act_t / RELOAD_SEC, 0.0, 1.0))
	if want > body.loaded:
		body.loaded = want
		if want % 2 == 0:
			_say("metal_clank_0%d" % (1 + want / 2 % 3), _get_core(), -7.0, 1.3, 60.0)
	if _is_crowded():
		return
	if _t <= 0.0:
		_go(Act.SEEK, randf_range(0.9, 1.8))
		_goal_cd = 0.0


func _rest_pose() -> void:
	super()
	body.loaded = 16
