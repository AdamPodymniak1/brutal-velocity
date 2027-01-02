class_name BugMind
extends AlteredMind


const STAND := 1.95
const LEAP_PACE := 23.0
const SLASH_SEC := 0.48
const SLASH_REACH := 4.7
const SLASH_HURT := 17.0

var body: BugBody

var _act_t: float = 0.0
var _goal_cd: float = 0.0
var _floor: float = 0.0
var _floor_cd: float = 0.0
var _stuck: float = 0.0
var _crouch: float = 0.0
var _slash_cd: float = 0.0
var _leap_t: float = -1.0
var _leap_sec: float = 0.6
var _leap_from: Vector3 = Vector3.ZERO
var _leap_to: Vector3 = Vector3.ZERO
var _way: Vector3 = Vector3.ZERO
var _way_cd: float = 0.0
var _bound: bool = false
var _hurt_say: float = 0.0
var _dead_floor: float = 0.0
var _spot: Vector3 = Vector3.ZERO


func reset() -> void:
	_act_t = 0.0
	_goal_cd = 0.0
	_stuck = 0.0
	_crouch = 0.0
	_slash_cd = 1.0
	_leap_t = -1.0
	_bound = false
	super()


func hide() -> void:
	if body != null and is_instance_valid(body):
		body.hide_all()
	_bound = false


func forget_nodes() -> void:
	body = null
	_bound = false
	super()


func is_launcher() -> bool:
	return false


func pounce() -> void:
	_t = minf(_t, 0.5)


func push(knock: Vector3) -> void:
	_e.velocity += Vector3(knock.x, 0.0, knock.z) * 0.10
	if body != null and is_instance_valid(body):
		body.jolt(knock)
	if _hurt_say <= 0.0:
		_hurt_say = 0.9
		_say("bug_hurt", _get_core(), -6.0, randf_range(0.95, 1.15), 80.0)


func need_body() -> void:
	if body == null or not is_instance_valid(body):
		body = BugBody.new()
		_e._visual_root.add_child(body)
		body.setup(is_launcher(), _e)
		body.visible = false
		if _e._sprite != null:
			_e._sprite.visible = false
	if not _bound:
		_bound = true
		_floor = _probe(_get_core(), _e.global_position.y)
		body.wake(_get_core(), _get_facing())


func idle_body(delta: float) -> void:
	if _e._visual_root == null:
		return
	if not _e.is_alive:
		if body == null or not is_instance_valid(body) or not body.dead:
			return
		var sunk := maxf(0.0, -_e._sprite.position.y)
		body.update_dead(delta, _dead_floor, sunk)
		if not _e._death_active:
			body.hide_all()
		return
	need_body()
	_rest_pose()
	_hold(delta)


func _rest_pose() -> void:
	body.glare = 0.0
	body.flare = 0.0
	body.jaw = 0.0
	body.rear = 0.0
	body.aim = 0.0
	body.shake = 0.0
	_crouch = 1.0


func on_death() -> void:
	_leap_t = -1.0
	if body == null or not is_instance_valid(body):
		return
	_dead_floor = _probe(_get_core(), _get_core().y - 20.0)
	_say("bug_die", _get_core(), 1.0, 1.0, 120.0)
	GoreFx.of(_e).burst(_get_core(), Vector3.UP, 1.0)
	body.die(_e._corpse_push)


func process(delta: float) -> void:
	_p = _e._player
	note_step(_p)
	need_body()
	_act_t += delta
	_t -= delta
	_slash_cd = maxf(0.0, _slash_cd - delta)
	_hurt_say = maxf(0.0, _hurt_say - delta)
	_look_cd -= delta
	if _look_cd <= 0.0:
		_look_cd = 0.10
		_seen = _clear_line(_get_core() + Vector3(0.0, 0.5, 0.0), _p.global_position + Vector3(0.0, 1.0, 0.0))
	if _leap_t >= 0.0:
		_fly(delta)
	else:
		_think(delta)
	_hold(delta)


func _think(_delta: float) -> void:
	pass


func _hold(delta: float) -> void:
	var look := _p.camera.global_position if _p != null and _p.camera != null and not _e._asleep else _get_core() + _get_facing() * Vector3(0.0, -0.6, -8.0)
	body.update(delta, _get_core(), _get_facing(), _e.velocity, look)


func _go(step: int, sec: float = 0.0) -> void:
	_step = step
	_act_t = 0.0
	_t = sec
	_stuck = 0.0


func _probe(at: Vector3, other: float) -> float:
	var hit := _e._cast_down(at + Vector3(0.0, 0.2, 0.0), 15.0)
	return (hit["position"] as Vector3).y if not hit.is_empty() else other


func _crawl(goal: Vector3, pace: float, delta: float, sharp: float = 6.0) -> void:
	var core := _get_core()
	var way := Vector3(goal.x - core.x, 0.0, goal.z - core.z)
	var want := way.normalized() * minf(pace, way.length() * 5.0) if way.length() > 0.7 else Vector3.ZERO
	_floor_cd -= delta
	if _floor_cd <= 0.0:
		_floor_cd = 0.05
		_floor = maxf(_probe(core, goal.y), _probe(core + want.limit_length(1.8), goal.y))
	if pace > 3.0 and want.length() > 1.0 and _is_gap(core + want.limit_length(2.4)):
		want = Vector3.ZERO
		_stuck = 1.0
	var high := _floor + STAND - 0.72 * _crouch
	want.y = clampf((high - core.y) * 8.0, -13.0, 12.0)
	_e.velocity = Vector3(lerpf(_e.velocity.x, want.x, clampf(sharp * delta, 0.0, 1.0)), lerpf(_e.velocity.y, want.y, clampf(14.0 * delta, 0.0, 1.0)), lerpf(_e.velocity.z, want.z, clampf(sharp * delta, 0.0, 1.0)))
	var was := _e.global_position
	_e.move_and_slide()
	for i in _e.get_slide_collision_count():
		_break_wall(_e.get_slide_collision(i).get_collider() as Node, way)
	var moved := Vector2(_e.global_position.x - was.x, _e.global_position.z - was.z).length() / maxf(delta, 0.0001)
	_stuck = _stuck + delta if pace > 3.0 and way.length() > 2.0 and moved < pace * 0.22 else maxf(0.0, _stuck - delta * 2.0)
	if absf(goal.y + STAND - core.y) > 2.2 and way.length() < 3.0 and pace > 3.0:
		_stuck += delta * 1.5


func _is_gap(at: Vector3) -> bool:
	return _e._cast_down(at + Vector3(0.0, 0.2, 0.0), 9.0).is_empty()


func _break_wall(at: Node, way: Vector3) -> bool:
	while at != null and not at is BreakableWall:
		at = at.get_parent()
	var wall := at as BreakableWall
	if wall == null or not wall.is_solid():
		return false
	_p.break_wall_with_body(wall, _get_core(), way.normalized() * 30.0)
	return true


func _get_nodes() -> PackedVector3Array:
	var net := nets.get(_e.arena_id) as AStar3D
	var out := PackedVector3Array()
	if net != null:
		for id in net.get_point_ids():
			out.append(net.get_point_position(id))
	if out.is_empty():
		for i in 14:
			var at := _p.global_position + Vector3(0.0, 1.5, 0.0) + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 14.0 + randf() * 0.3) * randf_range(11.0, 26.0)
			var hit := _e._cast_down(at, 12.0)
			if not hit.is_empty() and _clear_line(_get_core(), (hit["position"] as Vector3) + Vector3(0.0, 1.4, 0.0)):
				out.append(hit["position"])
	return out


func _steer(goal: Vector3, delta: float) -> Vector3:
	_way_cd -= delta
	if _way_cd <= 0.0:
		_way_cd = 0.14
		var core := _get_core()
		var space := _e.get_world_3d().direct_space_state
		_way = goal if _is_lane_open(space, core, goal + Vector3(0.0, 1.4, 0.0), 0.9) else _ask_net(_e, space, core, goal, 0.9, nets.get(_e.arena_id) as AStar3D)
	return _way


func _pick(rate: Callable, tries: int = 9) -> Vector3:
	var nodes := _get_nodes()
	var best := _get_core() - Vector3(0.0, STAND, 0.0)
	var top := -INF
	var list: Array[Vector2] = []
	for i in nodes.size():
		list.append(Vector2(float(rate.call(nodes[i])) + randf() * 3.0, i))
	list.sort()
	list.reverse()
	for k in mini(tries, list.size()):
		var at := nodes[int(list[k].y)]
		var score := list[k].x + _weigh(at)
		if score > top:
			top = score
			best = at
	return best


func _weigh(_at: Vector3) -> float:
	return 0.0


func _begin_leap(to: Vector3) -> void:
	_leap_from = _e.global_position
	_leap_to = to + Vector3(0.0, STAND - 1.65, 0.0)
	_leap_sec = clampf(_leap_from.distance_to(_leap_to) / LEAP_PACE, 0.42, 1.25)
	_leap_t = 0.0
	_stuck = 0.0
	_say("sinew_whip", _get_core(), -3.0, 0.8, 90.0)


func _fly(delta: float) -> void:
	_leap_t += delta / _leap_sec
	var f := minf(_leap_t, 1.0)
	var was := _e.global_position
	var high := 2.2 + _leap_from.distance_to(_leap_to) * 0.16
	_e.global_position = _leap_from.lerp(_leap_to, f) + Vector3(0.0, sin(f * PI) * high, 0.0)
	_e.velocity = (_e.global_position - was) / maxf(delta, 0.0001)
	_face(_leap_to - _leap_from, delta, 8.0)
	body.legs.curl = 1.0 if f < 0.82 else 0.0
	body.flare = 0.9 * sin(f * PI)
	if f >= 1.0:
		_leap_t = -1.0
		_e.velocity = Vector3.ZERO
		body.legs.curl = 0.0
		body.flare = 0.0
		_floor_cd = 0.0
		var at := _leap_to - Vector3(0.0, STAND - 1.65, 0.0)
		_say("metal_slam_01", at, 0.0, 0.9, 110.0)
		ImpactFx.of(_e).dust(at, Vector3.UP, 8, 1.0)
		var near := _p.global_position.distance_to(at)
		if near < 18.0:
			_p._shake_trauma = clampf(_p._shake_trauma + 0.35 * (1.0 - near / 18.0), 0.0, 1.0)


func _leap_if_stuck(goal: Vector3) -> bool:
	if _stuck < 0.75:
		return false
	_stuck = 0.0
	var core := _get_core()
	var near := goal
	var gap := INF
	for at in _get_nodes():
		var d := at.distance_to(goal)
		if d < gap and core.distance_to(at) < 30.0 and core.distance_to(at) > 4.0:
			gap = d
			near = at
	_begin_leap(near)
	return true


func _may_slash() -> bool:
	var off := _p.global_position + Vector3(0.0, 0.9, 0.0) - _get_core()
	return _slash_cd <= 0.0 and _seen and absf(off.y) < 2.6 and Vector2(off.x, off.z).length() < SLASH_REACH - 0.5


func _do_slash(delta: float) -> bool:
	var to := _p.global_position - _get_core()
	_e._state = KineticEnemy.AIState.AIMING
	_e._state_timer = _e._charge_duration
	_e._aim_dir = to.normalized()
	body.jaw = 1.0
	body.shake = 0.6
	body.glare = 1.0
	if _act_t < SLASH_SEC:
		_face(to, delta, 11.0)
		body.legs.raised = minf(1.0, _act_t / 0.2)
		_crawl(_get_core(), 0.0, delta, 12.0)
		return false
	if not _struck:
		_struck = true
		body.legs.raised = 2.0
		body.legs.raise_at = _p.global_position + Vector3(0.0, 0.8, 0.0)
		_say("icon_strike", _get_core(), 0.0, 0.9, 70.0)
		var ahead := _get_facing() * Vector3.FORWARD
		var flat := Vector3(to.x, 0.0, to.z)
		if flat.length() < SLASH_REACH and absf(to.y + 0.9) < 2.6 and ahead.dot(flat.normalized()) > 0.2:
			_p.take_damage(SLASH_HURT, _get_core(), 9.0, _e.get_short_danger_name())
	if _act_t < SLASH_SEC + 0.18:
		_crawl(_get_core(), 0.0, delta, 12.0)
		return false
	_struck = false
	_slash_cd = 2.6
	body.legs.raised = 0.0
	body.jaw = 0.0
	body.shake = 0.0
	return true
