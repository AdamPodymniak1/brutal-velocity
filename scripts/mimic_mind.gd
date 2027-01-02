class_name MimicMind
extends AlteredMind


enum Act { HUNT, WARN, LUNGE, REST, WAKE, HIDE, TEASE }

const PACE := 10.5
const WAKE_SEC := 0.55
const WARN_SEC := 0.44
const LUNGE_PACE := 21.0
const LUNGE_SEC := 0.42
const REST_SEC := 1.0
const BITE := 18.0
const NEAR := 6.2
const SPRING := 5.6
const GAPE := 13.0
const PATIENCE := 22.0
const CHARGE_PACE := 14.5
const CHARGE_REST := 0.55

var body: MimicBody
var kind: String = "fridge"
var disguised: bool = true
var exposed: bool = false

var _act_t: float = 0.0
var _way: Vector3 = Vector3.ZERO
var _way_cd: float = 0.0
var _twitch: float = 2.0
var _twitch_t: float = 0.0
var _lunge: Vector3 = Vector3.FORWARD
var _calm: float = 0.0
var _yaw: float = 0.0


func reset() -> void:
	super()
	disguised = true
	exposed = false
	_step = Act.HIDE
	_act_t = 0.0
	_calm = 0.0
	_twitch = randf_range(1.0, 4.0)


func hide() -> void:
	if body != null and is_instance_valid(body):
		body.legs.rest()
		body.visible = false


func forget_nodes() -> void:
	body = null
	super()


func is_busy() -> bool:
	return _step == Act.WARN or _step == Act.LUNGE or _step == Act.WAKE


func pounce() -> void:
	_wake_up()


func expose() -> void:
	if exposed:
		return
	exposed = true
	_calm = 0.0
	if disguised or _step == Act.HIDE:
		_wake_up()


func push(knock: Vector3) -> void:
	_e.velocity += Vector3(knock.x, 0.0, knock.z) * 0.5
	if disguised:
		_wake_up()


func need_body() -> void:
	if body == null or not is_instance_valid(body):
		kind = _e.disguise if MimicBody.LOOKS.has(_e.disguise) else MimicBody.LOOKS.keys()[absi(hash(Vector3i((_e._start_pos * 2.0).round()))) % MimicBody.LOOKS.size()]
		body = MimicBody.new()
		_e._visual_root.add_child(body)
		body.setup(kind)
	if _e._sprite != null:
		_e._sprite.visible = false
	body.visible = true


func idle_body(delta: float) -> void:
	if _e._visual_root == null:
		return
	if not _e.is_alive:
		return
	need_body()
	if exposed and not disguised:
		_draw(delta)
		return
	if _e._tow_mode != 0:
		disguised = false
		body.hidden = false
		body.open = 0.9
		body.shake = 1.0
		_draw(delta)
		return
	disguised = true
	_pretend(delta)


func on_death() -> void:
	if body == null or not is_instance_valid(body):
		return
	var at := body.global_position
	var info: Dictionary = PropSprite25D.KINDS.get(kind, PropSprite25D.PLAIN)
	var fx := ImpactFx.of(_e)
	for stuff: String in info["stuff"]:
		fx.scatter(stuff, at + Vector3(0.0, body.half.y, 0.0), _e._corpse_push * 0.5 + Vector3.UP * 3.0, int(info["stuff"][stuff]) / 2, 1.0, at.y, Vector3(0.5, 0.8, 0.5))
	GoreFx.of(_e).burst(at + Vector3(0.0, 1.2, 0.0), _e._corpse_push.normalized() + Vector3.UP, 0.8)
	_say("mimic_wake", at, -2.0, 1.25, 70.0)
	hide()


func _draw(delta: float) -> void:
	var eye := _e._player.camera.global_position if _e._player != null and _e._player.camera != null else _e.global_position + Vector3.BACK
	var off := eye - _e.global_position
	var want := atan2(-off.x, -off.z)
	_yaw = want if disguised else lerp_angle(_yaw, want, clampf(delta * 14.0, 0.0, 1.0))
	body.tone = Color(1.5, 1.35, 1.3) if _e._hit_flash > 0.0 else Color.WHITE
	body.update(delta, _yaw, _e.velocity)


func _pretend(delta: float) -> void:
	body.hidden = true
	body.open = 0.0
	body.reach = 0.0
	body.hop = 0.0
	body.tilt = 0.0
	_twitch -= delta
	_twitch_t = maxf(0.0, _twitch_t - delta)
	body.shake = 1.0 if _twitch_t > 0.0 else 0.0
	if _twitch <= 0.0 and _e._player != null:
		var far := _e._player.global_position.distance_to(_e.global_position)
		_twitch = randf_range(2.4, 5.0) if far < 20.0 else randf_range(5.0, 9.0)
		if far < 34.0:
			_twitch_t = randf_range(0.18, 0.34)
			_say("mimic_rattle_0%d" % randi_range(1, 2), _e.global_position + Vector3(0.0, 1.2, 0.0), -9.0, randf_range(0.9, 1.2), 34.0)
	_draw(delta)


func _wake_up() -> void:
	if _step == Act.WAKE or not disguised and _step != Act.HIDE:
		return
	disguised = false
	_step = Act.WAKE
	_act_t = 0.0
	_say("mimic_wake", _e.global_position + Vector3(0.0, 1.5, 0.0), 1.0, randf_range(0.94, 1.08), 90.0)
	if body != null and is_instance_valid(body):
		ImpactFx.of(_e).dust(_e.global_position + Vector3(0.0, 0.1, 0.0), Vector3.UP, 6, 0.7)


func _go(step: int) -> void:
	_step = step
	_act_t = 0.0


func _run(goal: Vector3, pace: float, delta: float) -> void:
	_way_cd -= delta
	if _way_cd <= 0.0:
		_way_cd = 0.15
		_way = find_way(_e, _e.global_position + Vector3(0.0, 1.0, 0.0), _p, 0.6) if goal == Vector3.INF else goal
		if _e.try_breach(_way - _e.global_position) and _e._breach != null:
			_e._breach_left = 1
			_e.strike_breach(20.0)
	var way := _way - _e.global_position
	way.y = 0.0
	var want := way.normalized() * pace if way.length() > 0.7 else Vector3.ZERO
	_e.velocity = _e.velocity.lerp(want, clampf(9.0 * delta, 0.0, 1.0))
	_e._walk()


func process(delta: float) -> void:
	_p = _e._player
	note_step(_p)
	need_body()
	_act_t += delta
	_look_cd -= delta
	if _look_cd <= 0.0:
		_look_cd = 0.1
		_seen = _clear_line(_e.global_position + Vector3(0.0, 1.5, 0.0), _p.global_position + Vector3(0.0, 1.0, 0.0))
	var to := _p.global_position - _e.global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var dist := flat.length()
	match _step:
		Act.HIDE:
			disguised = true
			_e.velocity = Vector3.ZERO
			_e._state = KineticEnemy.AIState.IDLE
			_pretend(delta)
			if _e.hp < _e.max_hp and not _e.has_post or _seen and dist < SPRING and absf(to.y) < 3.0 or not _e.has_post and (_act_t > PATIENCE or _act_t > 1.4 and _seen and dist < GAPE):
				_wake_up()
			elif _e.has_post and not _e.is_at_post():
				_wake_up()
			return
		Act.WAKE:
			body.hidden = false
			_e.velocity = Vector3.ZERO
			body.open = 1.0 if _act_t > 0.16 else 0.0
			body.shake = 1.2
			body.hop = sin(minf(_act_t / WAKE_SEC, 1.0) * PI) * 0.55
			if _act_t > WAKE_SEC:
				_go(Act.HUNT)
		Act.HUNT:
			_hunt(to, flat, dist, delta)
		Act.WARN:
			_e._state = KineticEnemy.AIState.AIMING
			_e._state_timer = _e._charge_duration
			_e._aim_dir = to.normalized()
			_e.velocity = _e.velocity.move_toward(-flat.normalized() * 2.5, 60.0 * delta)
			_e._walk()
			body.open = 1.15
			body.tilt = lerpf(body.tilt, 0.28, clampf(delta * 14.0, 0.0, 1.0))
			body.shake = 0.9
			if _act_t > WARN_SEC:
				_lunge = flat.normalized()
				_struck = false
				_go(Act.LUNGE)
				_say("mimic_step_01", _e.global_position, 4.0, 0.7, 60.0)
		Act.LUNGE:
			_bite(to, dist, delta)
		Act.REST:
			_e._state = KineticEnemy.AIState.COOLDOWN
			body.open = 0.16 + 0.12 * sin(_act_t * 9.0)
			body.reach = move_toward(body.reach, 0.0, delta * 6.0)
			body.tilt = lerpf(body.tilt, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			body.shake = 0.1
			_e.velocity = _e.velocity.move_toward(-flat.normalized() * 3.0, 50.0 * delta)
			_e._walk()
			if _act_t > (CHARGE_REST if exposed else REST_SEC):
				_go(Act.HUNT)
	_draw(delta)


func _hunt(to: Vector3, flat: Vector3, dist: float, delta: float) -> void:
	_e._state = KineticEnemy.AIState.IDLE
	body.hidden = false
	body.open = 0.22 + 0.16 * absf(sin(_act_t * 7.0))
	body.tilt = lerpf(body.tilt, -0.12, clampf(delta * 8.0, 0.0, 1.0))
	body.shake = 0.0
	body.hop = move_toward(body.hop, 0.0, delta * 3.0)
	body.reach = 0.0
	if not exposed and _e.has_post and _e.is_at_post():
		_e.velocity = Vector3.ZERO
		_calm += delta
		body.open = 0.0
		if _calm > 0.35 and (dist > SPRING + 2.0 or not _seen):
			_calm = 0.0
			_go(Act.HIDE)
			_say("mimic_rattle_01", _e.global_position, -6.0, 0.9, 40.0)
			return
	else:
		_calm = 0.0
		_run(Vector3.INF, CHARGE_PACE if exposed else PACE * (1.2 if _e.has_post else 1.0), delta)
	if _seen and dist < NEAR and absf(to.y) < 2.4 and _act_t > 0.25:
		_go(Act.WARN)
		_say("mimic_rattle_02", _e.global_position + Vector3(0.0, 1.2, 0.0), 0.0, 1.3, 50.0)
	elif _e.velocity.length() < 1.0 and _act_t > 1.5 and flat.length() > 3.0 and not _e.has_post:
		_act_t = 0.3


func _bite(to: Vector3, dist: float, delta: float) -> void:
	_e._state = KineticEnemy.AIState.LOCKED
	body.tilt = lerpf(body.tilt, -0.42, clampf(delta * 20.0, 0.0, 1.0))
	body.hop = sin(minf(_act_t / LUNGE_SEC, 1.0) * PI) * 0.7
	body.reach = clampf(_act_t * 7.0, 0.0, 1.0) if dist < 4.5 else 0.3
	body.reach_at = _p.global_position + Vector3(0.0, 1.0, 0.0)
	_e.velocity = _lunge * LUNGE_PACE * (1.0 - 0.5 * _act_t / LUNGE_SEC)
	_e._walk()
	if not _struck and dist < 1.75 and to.y > -1.6 and to.y < 2.3:
		_struck = true
		body.open = 0.0
		_say("mimic_bite", _e.global_position + Vector3(0.0, 1.5, 0.0), 2.0, 1.0, 60.0)
		_p.take_damage(BITE, _e.global_position + Vector3(0.0, 1.4, 0.0), 7.0, "MIMIC")
	if _act_t > LUNGE_SEC:
		if not _struck:
			_say("mimic_bite", _e.global_position + Vector3(0.0, 1.5, 0.0), -4.0, 1.15, 50.0)
		body.open = 0.0
		_go(Act.REST)
