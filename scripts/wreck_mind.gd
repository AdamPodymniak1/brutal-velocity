class_name WreckMind
extends BugMind


enum Act { STALK, WARN, RUSH, CRASH, SLASH, FLEE, SPIT }

const WARN_SEC := 0.78
const RUSH_PACE := 20.0
const RUSH_SEC := 1.45
const RUSH_TURN := 1.15
const RUSH_HURT := 24.0
const CRASH_SEC := 1.9
const FLEE_PACE := 15.5
const FOE_HURT := 90.0

var _last: int = Act.SPIT
var _rush: Vector3 = Vector3.FORWARD
var _rammed: Array[int] = []
var _roots: Array[SinewRoot] = []
var _left: int = 0
var _radio: AudioStreamPlayer3D


func reset() -> void:
	_last = Act.SPIT
	_rammed.clear()
	_drop_roots()
	super()
	_step = Act.STALK
	_t = 1.6


func hide() -> void:
	_drop_roots()
	if _radio != null and is_instance_valid(_radio):
		_radio.stop()
	super()


func forget_nodes() -> void:
	_roots.clear()
	_radio = null
	super()


func is_busy() -> bool:
	return _step != Act.STALK


func on_death() -> void:
	for r in _roots:
		if is_instance_valid(r):
			r.snap(false)
	if _radio != null and is_instance_valid(_radio):
		_radio.stop()
	super()


func idle_body(delta: float) -> void:
	super(delta)
	_tick_roots(delta)


func _drop_roots() -> void:
	for r in _roots:
		if is_instance_valid(r):
			r.queue_free()
	_roots.clear()


func _tick_roots(delta: float) -> void:
	if _e._player == null:
		return
	for i in range(_roots.size() - 1, -1, -1):
		var r := _roots[i]
		if not is_instance_valid(r):
			_roots.remove_at(i)
			continue
		r.tick(delta, _e._player)
		r.draw(delta)
		if r.is_done():
			r.queue_free()
			_roots.remove_at(i)


func process(delta: float) -> void:
	super(delta)
	_tick_roots(delta)
	if _radio == null or not is_instance_valid(_radio):
		_radio = KineticAudio.attach_loop_3d(body._head, "bug_radio", -7.0, 7.0, 58.0)
	elif not _radio.playing:
		_radio.play()
	if _radio != null:
		_radio.volume_db = move_toward(_radio.volume_db, -7.0 if _step == Act.STALK else -19.0, delta * 40.0)


func _weigh(at: Vector3) -> float:
	var eye := _p.global_position + Vector3(0.0, 1.5, 0.0)
	var unseen := not _clear_line(eye, at + Vector3(0.0, 1.9, 0.0))
	if _step == Act.FLEE:
		return 22.0 if unseen else 0.0
	return 7.0 if unseen else 2.0


func _rate_stalk(at: Vector3) -> float:
	var off := at - _p.global_position
	var dist := off.length()
	var fwd := -_p.camera.global_basis.z if _p.camera != null else Vector3.FORWARD
	return -absf(dist - 19.0) * 1.2 - off.normalized().dot(fwd) * 5.0 - at.distance_to(_get_core()) * 0.22 - absf(off.y) * 0.5


func _rate_flee(at: Vector3) -> float:
	var dist := at.distance_to(_p.global_position)
	var away := (at - _get_core()).normalized().dot((_get_core() - _p.global_position).normalized())
	return minf(dist, 34.0) * 0.8 + away * 9.0 - maxf(0.0, at.distance_to(_get_core()) - 20.0) * 0.5


func _think(delta: float) -> void:
	match _step:
		Act.STALK:
			_stalk_on(delta)
		Act.WARN:
			_warn(delta)
		Act.RUSH:
			_rush_on(delta)
		Act.CRASH:
			_lie(delta)
		Act.SLASH:
			if _do_slash(delta):
				_run_off()
		Act.FLEE:
			_flee(delta)
		Act.SPIT:
			_spit(delta)


func _run_off() -> void:
	_go(Act.FLEE, 3.4)
	_spot = _pick(_rate_flee)
	_e._state = KineticEnemy.AIState.COOLDOWN


func _stalk_on(delta: float) -> void:
	_e._state = KineticEnemy.AIState.IDLE
	_crouch = move_toward(_crouch, 0.28, delta * 2.0)
	body.glare = 0.16
	body.flare = 0.0
	body.jaw = 0.25 + 0.25 * sin(_act_t * 3.0)
	body.rear = 0.0
	body.shake = 0.0
	_goal_cd -= delta
	if _goal_cd <= 0.0 or _get_core().distance_to(_spot) < 2.8:
		_goal_cd = randf_range(1.7, 2.8)
		_spot = _pick(_rate_stalk)
	var goal := _steer(_spot, delta)
	_crawl(goal, 6.8 if _seen else 10.5, delta)
	_face(_p.global_position - _get_core() if _seen else goal - _get_core(), delta, 5.0)
	if _leap_if_stuck(_spot):
		return
	if _may_slash():
		_struck = false
		_go(Act.SLASH)
		_say("bug_rev", _get_core(), -4.0, 1.3, 70.0)
		return
	if _t > 0.0 or not _e._may_attack():
		return
	var off := _p.global_position - _get_core()
	var flat := Vector2(off.x, off.z).length()
	if _seen and _last != Act.RUSH and flat > 7.0 and flat < 27.0 and absf(off.y + STAND) < 1.6 and _is_track_open():
		_go(Act.WARN, WARN_SEC)
		_say("bug_horn", _get_core(), 2.0, 1.0, 130.0)
		return
	if flat < 42.0 and (_seen or _act_t > 4.0):
		_last = Act.SPIT
		_left = 2 if _e.hp > _e.max_hp * 0.5 else 3
		_go(Act.SPIT, 0.55)
		_say("sinew_draw", _get_core(), 0.0, 0.9, 100.0)
		return
	_t = 0.4


func _is_track_open() -> bool:
	var core := _get_core()
	var to := _p.global_position + Vector3(0.0, 1.0, 0.0)
	if not _is_lane_open(_e.get_world_3d().direct_space_state, core - Vector3(0.0, 0.6, 0.0), to, 0.9):
		return false
	for i in range(1, 6):
		if _e._cast_down(core.lerp(to, float(i) / 6.0), 4.5).is_empty():
			return false
	return true


func _warn(delta: float) -> void:
	var to := _p.global_position - _get_core()
	_e._state = KineticEnemy.AIState.AIMING
	_e._state_timer = _e._charge_duration
	_e._aim_dir = to.normalized()
	body.glare = 1.0
	body.flare = 1.0
	body.jaw = 1.0
	body.shake = 1.0
	_crouch = move_toward(_crouch, 0.85, delta * 3.0)
	_face(to, delta, 12.0)
	_crawl(_get_core() - to.normalized() * 2.0, 1.6, delta)
	if _t <= 0.0:
		_rush = Vector3(to.x, 0.0, to.z).normalized()
		_rammed.clear()
		_struck = false
		_go(Act.RUSH, RUSH_SEC)
		_say("bug_rev", _get_core(), 1.0, 1.0, 130.0)


func _rush_on(delta: float) -> void:
	_e._state = KineticEnemy.AIState.LOCKED
	_last = Act.RUSH
	_crouch = move_toward(_crouch, 0.35, delta * 5.0)
	var core := _get_core()
	var to := _p.global_position - core
	var flat := Vector3(to.x, 0.0, to.z)
	var ahead := flat.normalized().dot(_rush)
	if ahead > 0.3 and not _struck:
		_rush = _rush.slerp(flat.normalized(), clampf(RUSH_TURN * delta / maxf(_rush.angle_to(flat.normalized()), 0.01), 0.0, 1.0)).normalized()
	_face(_rush, delta, 16.0)
	_crawl(core + _rush * 9.0, RUSH_PACE, delta, 7.0)
	var low := _p._is_sliding and _p.global_position.y + 0.8 < core.y - 0.25
	if not _struck and not _p.is_dead and flat.length() < 2.15 and to.y > -2.9 and to.y < 0.95 and not low:
		_struck = true
		_p.take_damage(RUSH_HURT, core, 12.0, _e.get_short_danger_name())
		_p.velocity += _rush * 15.0 + Vector3(0.0, 6.0, 0.0)
		_say("bug_step_01", core, 3.0, 0.7, 90.0)
	_ram_foes(core)
	var hard := false
	for i in _e.get_slide_collision_count():
		var hit := _e.get_slide_collision(i)
		if hit.get_normal().dot(_rush) < -0.62 and absf(hit.get_normal().y) < 0.5:
			hard = not _break_wall(hit.get_collider() as Node, _rush)
	if hard and _act_t > 0.16:
		_crash()
	elif _t <= 0.0 or ahead < -0.2 and flat.length() > 9.0 or _probe(core + _rush * 2.4, -9999.0) < core.y - 6.0:
		_run_off()


func _ram_foes(core: Vector3) -> void:
	for n in _e.get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var other := n as KineticEnemy
		if other == null or other == _e or other is SinewKnot or not other.is_alive or not other.is_spawned or _rammed.has(other.get_instance_id()):
			continue
		if other.get_aim_target_pos().distance_to(core) < 2.5:
			_rammed.append(other.get_instance_id())
			other.take_damage(FOE_HURT, other.get_aim_target_pos(), _rush * 24.0 + Vector3(0.0, 8.0, 0.0))


func _crash() -> void:
	_go(Act.CRASH, CRASH_SEC)
	_e.velocity = -_rush * 6.0
	body.jolt(-_rush * 30.0)
	var at := _get_core() + _rush * 2.0
	_say("metal_slam_01", at, 4.0, 0.7, 140.0)
	_say("bug_hurt", at, 0.0, 0.8, 110.0)
	var fx := ImpactFx.of(_e)
	fx.sparks(at, 22, 13.0, Color(1.0, 0.72, 0.36), 0.12, 0.6, -_rush)
	fx.scatter("glass", at, -_rush * 5.0, 14, 1.0, at.y - STAND)
	_p._shake_trauma = clampf(_p._shake_trauma + 0.3, 0.0, 1.0)
	_e.take_damage(30.0, at, Vector3.ZERO)


func _lie(delta: float) -> void:
	_e._state = KineticEnemy.AIState.COOLDOWN
	_crouch = move_toward(_crouch, 1.45, delta * 6.0)
	body.glare = 0.5 if fmod(_act_t, 0.22) < 0.06 else 0.0
	body.flare = 0.55
	body.jaw = 0.1
	body.shake = 0.5 if _act_t > CRASH_SEC - 0.5 else 0.15
	_crawl(_get_core(), 0.0, delta, 5.0)
	if fmod(_act_t, 0.3) < delta:
		ImpactFx.of(_e).puff(body.get_head() + Vector3(0.0, 0.4, 0.0), Vector3(0.0, 1.4, 0.0), 0.9, 1.1, Color(0.22, 0.22, 0.22, 0.5))
	if _t <= 0.0:
		_run_off()


func _flee(delta: float) -> void:
	body.glare = 0.0
	body.flare = 0.25
	body.jaw = 0.0
	body.rear = 0.0
	body.shake = 0.2
	_crouch = move_toward(_crouch, 0.5, delta * 3.0)
	var goal := _steer(_spot, delta)
	_crawl(goal, FLEE_PACE, delta, 7.0)
	_face(goal - _get_core(), delta, 10.0)
	if _leap_if_stuck(_spot):
		return
	if _t <= 0.0 or _get_core().distance_to(_spot) < 3.0:
		_go(Act.STALK, randf_range(0.9, 1.7))
		_goal_cd = 0.0


func _spit(delta: float) -> void:
	var to := _p.global_position - _get_core()
	_e._state = KineticEnemy.AIState.AIMING
	_e._state_timer = _e._charge_duration
	_e._aim_dir = to.normalized()
	body.rear = 1.0
	body.glare = 0.55
	body.jaw = 0.6
	body.shake = 0.35
	_crouch = move_toward(_crouch, 0.7, delta * 3.0)
	_face(to, delta, 9.0)
	_crawl(_get_core(), 0.0, delta)
	if _t > 0.0:
		return
	if _left > 0 and not _p.is_dead:
		_throw(_left)
		_left -= 1
		_t = 0.30 if _left > 0 else 0.9
		return
	body.rear = 0.0
	_last = Act.SPIT
	if _get_core().distance_to(_p.global_position) < 12.0:
		_run_off()
	else:
		_go(Act.STALK, randf_range(1.5, 2.4))


func _throw(order: int) -> void:
	var me := _p.global_position + Vector3(0.0, 1.0, 0.0)
	var base := me + _p.velocity * 0.3
	var way := (_get_core() - me) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 0.1 else Vector3.BACK
	for turn: float in [[0.0, 0.85, -0.85, 2.2][order % 4], 0.4, -1.3, 1.7]:
		var out := way.rotated(Vector3.UP, turn)
		var side := PhysicsRayQueryParameters3D.create(me, base + out * 8.0, 1)
		side.collide_with_areas = false
		var hit := _e.get_world_3d().direct_space_state.intersect_ray(side)
		if hit.is_empty():
			hit = _e._cast_down(base + out * 7.0, 6.0)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(me) < 2.5:
			continue
		_add_root(hit["position"], hit["normal"], order)
		return
	_add_root(_get_core() - Vector3(0.0, STAND - 0.1, 0.0) + _get_facing() * Vector3(1.5 if order % 2 == 0 else -1.5, 0.0, -2.6), Vector3.UP, order)


func _add_root(at: Vector3, up: Vector3, order: int) -> void:
	var r := SinewRoot.new()
	_e.add_child(r)
	_roots.append(r)
	r.aim_sec = 0.85 + 0.24 * float(order)
	r.damage = 11.0
	r.stay_sec = 2.4
	r.throw_at(body.get_tail(), at, up)
