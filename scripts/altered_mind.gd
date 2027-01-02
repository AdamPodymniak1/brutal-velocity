class_name AlteredMind
extends RefCounted


enum Kind { ICON = 9, CENSER = 10, SERAPH = 11 }

const TRAIL_STEP := 1.3
const TRAIL_MAX := 46
const NET_TRIES := 6
const BODY_TOP := 0.8

const ICON_NEAR := 3.1
const ICON_REACH := 3.7
const ICON_WINDUP := 0.40
const ICON_STARE := 2.5
const ICON_WARN := 0.62
const ICON_LUNGE := 27.0
const ICON_LUNGE_SEC := 0.85
const ICON_REST := 1.35

const CENSER_SWING := 0.17
const CENSER_WINDUP := 0.62
const CENSER_CLOUDS := 2
const CENSER_CHAIN := 1.5
const COAL_AIR := 0.95

const SERAPH_CORE := 1.65
const SERAPH_CRUISE := 2.45
const SERAPH_HIGH := 1.60
const SERAPH_HIGHER := 2.70
const SERAPH_HIGH_CORE := 2.15
const SERAPH_LOW := 0.82
const SERAPH_LOW_CORE := 1.15
const SERAPH_CUT := 0.75
const SERAPH_TALL := 6.0
const SERAPH_PERCH := 7.6
const SERAPH_SHY := 13.0
const SERAPH_FURY := 0.4
const ICON_POUND := 0.46
const SERAPH_BRACE := 1.0
const SERAPH_DIP := 0.55
const SERAPH_SWEEP := 1.15
const SERAPH_ARC := 2.6
const SERAPH_NEAR := 8.0
const SERAPH_RANGE := 20.0
const SERAPH_THICK := 0.17
const SERAPH_REACH := 40.0
const SERAPH_LASH := 3.5
const SERAPH_LASH_WAIT := 1.5
const SERAPH_COLD := Color(0.98, 0.74, 0.34, 0.42)
const SERAPH_HOT := Color(1.0, 0.36, 0.14, 0.96)

static var _trail: Array[Vector3] = []
static var _trail_frame: int = -1
static var nets: Dictionary = {}
static var side_nets: Dictionary = {}

var pose: String = ""
var tone: Color = Color.WHITE
var loose: bool = false

var _e: KineticEnemy
var _p: PlayerController
var _t: float = 0.0
var _step: int = 0
var _look_cd: float = 0.0
var _seen: bool = false
var _stare: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _scrape_cd: float = 0.0
var _struck: bool = false
var _dash: Vector3 = Vector3.ZERO

var _pivot: Vector3 = Vector3.ZERO
var _rope: float = 0.0
var _sway_t: float = 0.0
var _swing: Vector2 = Vector2.ZERO
var _swing_vel: Vector2 = Vector2.ZERO
var _chain: MeshInstance3D
var _clouds: Array[IncenseCloud] = []

var _legs: SeraphLegs
var _beams: Array[MeshInstance3D] = []
var _beam_mat: StandardMaterial3D
var _haze_mat: StandardMaterial3D
var _beam_glow: OmniLight3D
var _beam_angle: float = 0.0
var _beam_side: float = 1.0
var _floor_y: float = 0.0
var _own_floor: float = 0.0
var _own_roof: float = 0.0
var _hurt_cd: float = 0.0
var _lash_cd: float = 0.0
var _flank: float = 1.0
var _shy_t: float = 0.0
var _shy_cd: float = 0.0
var _burn_cd: float = 0.0


static func is_altered(type: int) -> bool:
	return type >= Kind.ICON and type <= Kind.SERAPH


func _init(enemy: KineticEnemy) -> void:
	_e = enemy


func reset() -> void:
	pose = ""
	tone = Color.WHITE
	loose = false
	_step = 0
	_t = 0.5 + 0.32 * float(_e._spawn_order_slot % 4)
	_stare = 0.0
	_seen = false
	_rope = 0.0
	_swing = Vector2.ZERO
	_swing_vel = Vector2.ZERO
	_lash_cd = 0.6
	_shy_t = 0.0
	_shy_cd = 3.0
	_beam_side = 1.0 if _e._spawn_order_slot % 2 == 0 else -1.0
	hide()


func hide() -> void:
	hide_beam()
	if _legs != null and is_instance_valid(_legs):
		_legs.rest()
	if _beam_glow != null and is_instance_valid(_beam_glow):
		_beam_glow.visible = false
	if _chain != null and is_instance_valid(_chain):
		_chain.visible = false


func forget_nodes() -> void:
	_beams.clear()
	_legs = null
	_beam_glow = null
	_chain = null
	_rope = 0.0


func is_busy() -> bool:
	return _e.enemy_type != Kind.CENSER and _step != 0


func spare(amount: float) -> float:
	return amount


func is_frozen() -> bool:
	return _e.enemy_type == Kind.ICON and _step == 0 and _seen


func pounce() -> void:
	if _step != 0:
		return
	if _e.enemy_type == Kind.ICON:
		_step = 2
		_t = ICON_WARN
		_say("icon_wake", _e.get_aim_target_pos(), 3.0, 0.95, 80.0)
	elif _e.enemy_type == Kind.SERAPH:
		_begin_brace(0.8)


func push(knock: Vector3) -> void:
	if _e.enemy_type == Kind.CENSER and _rope > 0.0:
		_swing_vel += Vector2(knock.x, knock.z).limit_length(26.0) * 0.045
	elif _e.enemy_type == Kind.SERAPH:
		_e.velocity += knock * 0.4
		if _legs != null and is_instance_valid(_legs):
			_legs.flinch(knock)


func process(delta: float) -> void:
	_p = _e._player
	note_step(_p)
	match _e.enemy_type:
		Kind.ICON:
			_run_icon(delta)
		Kind.CENSER:
			_run_censer(delta)
		Kind.SERAPH:
			_run_seraph(delta)


func idle_body(delta: float) -> void:
	match _e.enemy_type:
		Kind.CENSER:
			if not loose and _e.is_alive and _rope <= 0.0:
				_hang()
				_chain.visible = true
				var ring := _pivot - Vector3(0.0, _rope, 0.0)
				_chain.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(0.07, _rope, 0.07)), (_pivot + ring) * 0.5)
		Kind.SERAPH:
			_need_legs()
			if not _e.is_alive and not _e._death_active:
				_legs.rest()
				return
			_legs.brace = 0.0
			var low := 0.0 if _e.is_alive else 1.1
			_legs.update(delta, _get_core() - Vector3(0.0, low, 0.0), _get_facing(), _e.velocity if _e.is_alive else Vector3.ZERO)


func on_death() -> void:
	if _e.enemy_type == Kind.SERAPH:
		hide_beam()
		if _legs != null and is_instance_valid(_legs):
			_legs.go_limp(_e._corpse_push)
		return
	hide()
	if _e.enemy_type != Kind.CENSER or not _e.is_inside_tree():
		return
	var at := _e.get_aim_target_pos()
	_say("incense_burst", at, 0.0, 0.9)
	_drop_cloud(at, true)


func _say(key: String, at: Vector3, vol: float, pitch: float, far: float = 60.0) -> void:
	KineticAudio.play_world_3d(key, at, vol, pitch, 0.05, 11.0, far, KineticAudio.BUS_WORLD)


func _clear_line(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.collide_with_areas = false
	return _e.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _face(way: Vector3, delta: float, rate: float = 9.0) -> void:
	if Vector2(way.x, way.z).length_squared() > 0.01:
		_e.rotation.y = lerp_angle(_e.rotation.y, atan2(-way.x, -way.z), clampf(rate * delta, 0.0, 1.0))


func _is_watched() -> bool:
	var cam := _p.camera
	if cam == null:
		return false
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var side := cam.global_basis.x
	var half := deg_to_rad(cam.fov) * 0.5
	var screen := _e.get_viewport().get_visible_rect().size
	var wide := atan(tan(half) * screen.x / maxf(screen.y, 1.0)) + 0.05
	for up: float in [2.6, 1.5, 0.5]:
		var way := _e.global_position + Vector3(0.0, up, 0.0) - eye
		if way.length() > 85.0:
			continue
		var ahead := way.dot(fwd)
		if ahead <= 0.0 or absf(atan2(way.dot(side), ahead)) > wide:
			continue
		if _clear_line(eye, eye + way):
			return true
	return false


static func note_step(p: PlayerController) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _trail_frame or p == null:
		return
	_trail_frame = frame
	var at := p.global_position + Vector3(0.0, 0.4, 0.0)
	if not _trail.is_empty() and _trail[-1].distance_to(at) > 24.0:
		_trail.clear()
	if _trail.is_empty() or _trail[-1].distance_to(at) > TRAIL_STEP and p.is_on_floor():
		_trail.append(at)
		if _trail.size() > TRAIL_MAX:
			_trail.pop_front()


static func find_way(e: KineticEnemy, from: Vector3, p: PlayerController, half: float) -> Vector3:
	var space := e.get_world_3d().direct_space_state
	if e.has_post:
		if _is_lane_open(space, from, e.post + Vector3(0.0, 0.9, 0.0), half):
			return e.post
		return _ask_net(e, space, from, e.post, half, side_nets.get(e.arena_id, nets.get(e.arena_id)) as AStar3D)
	if _is_lane_open(space, from, p.global_position + Vector3(0.0, 0.9, 0.0), half):
		return p.global_position
	for i in range(_trail.size() - 1, maxi(-1, _trail.size() - 31), -1):
		if _is_lane_open(space, from, _trail[i] + Vector3(0.0, 0.5, 0.0), half):
			return _trail[i]
	return _ask_net(e, space, from, p.global_position, half, nets.get(e.arena_id) as AStar3D)


static func _ask_net(_e: KineticEnemy, space: PhysicsDirectSpaceState3D, from: Vector3, goal: Vector3, half: float, net: AStar3D) -> Vector3:
	if net == null:
		return goal
	var last := _get_end(space, net, goal)
	var close: Array[Vector2] = []
	for id in net.get_point_ids():
		var gap := from.distance_to(net.get_point_position(id))
		if gap < 34.0:
			close.append(Vector2(gap, id))
	close.sort()
	var first := -1
	var near := INF
	var cost := INF
	var path := PackedVector3Array()
	var tried := 0
	for c in close:
		if tried >= NET_TRIES or not _is_lane_open(space, from, net.get_point_position(int(c.y)) + Vector3(0.0, 1.0, 0.0), 0.0):
			continue
		tried += 1
		var ids := net.get_id_path(int(c.y), last)
		if ids.is_empty():
			continue
		var line := PackedVector3Array()
		var long := c.x
		for i in ids.size():
			line.append(net.get_point_position(ids[i]))
			if i > 0:
				long += line[i - 1].distance_to(line[i]) * net.get_point_weight_scale(ids[i])
		if long < cost:
			cost = long
			near = c.x
			first = int(c.y)
			path = line
	if first < 0:
		return net.get_point_position(net.get_closest_point(from))
	for i in range(mini(path.size() - 1, 4), 0, -1):
		if _is_lane_open(space, from, path[i] + Vector3(0.0, 1.0, 0.0), half):
			return path[i]
	if near < 1.6 and path.size() > 1:
		return path[1]
	return net.get_point_position(first)


static func _get_end(space: PhysicsDirectSpaceState3D, net: AStar3D, goal: Vector3) -> int:
	var close: Array[Vector2] = []
	for id in net.get_point_ids():
		var gap := goal.distance_to(net.get_point_position(id))
		if gap < 16.0:
			close.append(Vector2(gap, id))
	close.sort()
	for c: Vector2 in close.slice(0, NET_TRIES):
		if _is_lane_open(space, goal + Vector3(0.0, 0.9, 0.0), net.get_point_position(int(c.y)) + Vector3(0.0, 1.0, 0.0), 0.0):
			return int(c.y)
	return net.get_closest_point(goal)


static func _is_lane_open(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, half: float) -> bool:
	var side := (to - from).cross(Vector3.UP).normalized() * half
	var tall := Vector3.UP * BODY_TOP
	for s: Vector3 in ([Vector3.ZERO, tall] if half <= 0.0 else [side, -side, tall]):
		var q := PhysicsRayQueryParameters3D.create(from + s, to + s, 1)
		q.collide_with_areas = false
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func _get_icon_goal() -> Vector3:
	return find_way(_e, _e.global_position + Vector3(0.0, 0.9, 0.0), _p, 0.0)


func _run_icon(delta: float) -> void:
	_look_cd -= delta
	if _look_cd <= 0.0:
		_look_cd = 0.07
		_seen = _is_watched()
		_goal = _get_icon_goal()
		if not _seen and _step == 0 and _e.try_breach(_goal - _e.global_position):
			_step = 6
			_t = ICON_POUND * 0.8
	var to_p := _p.global_position - _e.global_position
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	var level := absf(to_p.y) < 2.6
	match _step:
		0:
			pose = "idle_b" if _stare > 1.2 and int(_stare * 14.0) % 2 == 0 else "idle_a"
			_stare = _stare + delta if _seen and dist < 30.0 else maxf(0.0, _stare - delta * 1.6)
			tone = Color.WHITE * (1.0 + 0.5 * smoothstep(1.2, ICON_STARE, _stare))
			_e._state = KineticEnemy.AIState.IDLE
			if dist < ICON_NEAR and level and _clear_line(_e._get_eye_pos(), _p.global_position + Vector3(0.0, 1.0, 0.0)):
				_step = 1
				_t = ICON_WINDUP
				_struck = false
				_say("icon_wake", _e.get_aim_target_pos(), 0.0, 1.15)
			elif _stare >= ICON_STARE and level and _e._may_attack():
				_step = 2
				_t = ICON_WARN
				_say("icon_wake", _e.get_aim_target_pos(), 3.0, 0.85, 80.0)
			elif _seen:
				_e.velocity = Vector3.ZERO
			else:
				_glide_to(_goal, _e._move_speed * (1.35 if _e.has_post else 1.0), delta)
		1:
			pose = "attack"
			tone = Color(1.25, 1.12, 1.0)
			_e._state = KineticEnemy.AIState.AIMING
			_e._state_timer = _e._charge_duration
			_e._aim_dir = flat.normalized()
			_e.velocity = _e.velocity.move_toward(flat.normalized() * 4.0, 60.0 * delta)
			_e._walk()
			_face(flat, delta)
			_t -= delta
			if _t <= 0.0:
				if dist < ICON_REACH and level and _clear_line(_e._get_eye_pos(), _p.global_position + Vector3(0.0, 1.0, 0.0)):
					_p.take_damage(_e._shot_damage, _e.global_position, 11.0, "THE ICON")
				_say("icon_strike", _e.get_aim_target_pos(), 0.0, 1.0)
				_rest_icon()
		2:
			pose = "attack"
			var beat := 0.5 + 0.5 * sin(_t * 60.0)
			tone = Color.WHITE.lerp(Color(1.9, 1.35, 1.0), beat)
			_e._state = KineticEnemy.AIState.AIMING
			_e._state_timer = _e._charge_duration
			_e._aim_dir = flat.normalized()
			_e.velocity = Vector3.ZERO
			_face(flat, delta, 14.0)
			_t -= delta
			if _t <= 0.0:
				_step = 3
				_t = ICON_LUNGE_SEC
				_struck = false
				_dash = flat.normalized()
				_say("icon_strike", _e.get_aim_target_pos(), 2.0, 0.8, 80.0)
		3:
			pose = "attack"
			tone = Color(1.3, 1.1, 1.0)
			_e._state = KineticEnemy.AIState.LOCKED
			_dash = _e._rotate_dir_toward(_dash, flat.normalized(), 1.1 * delta) if dist > 3.0 else _dash
			_e.velocity = _dash * ICON_LUNGE
			_face(_dash, delta, 20.0)
			var held := not _e._walk()
			_t -= delta
			if not _struck and dist < 2.7 and level:
				_struck = true
				_p.take_damage(_e._shot_damage, _e.global_position, 13.0, "THE ICON")
			if _t <= 0.0 or held or _e.is_on_wall() or _struck:
				_rest_icon()
		4:
			pose = "pain" if _t > ICON_REST - 0.22 else "idle_a"
			tone = Color(0.86, 0.86, 0.86)
			_e._state = KineticEnemy.AIState.COOLDOWN
			_e.velocity = _e.velocity.move_toward(Vector3.ZERO, 70.0 * delta)
			_e._walk()
			_t -= delta
			if _t <= 0.0:
				_step = 0
		6:
			pose = "attack" if _t < 0.17 else "idle_b"
			tone = Color(1.12, 1.05, 1.0)
			_e.velocity = Vector3.ZERO
			_face(_e._breach_dir, delta, 14.0)
			_t -= delta
			if _t <= 0.0:
				_t = ICON_POUND
				if _e.strike_breach(24.0):
					_say("icon_strike", _e.get_aim_target_pos(), 1.0, 0.9, 80.0)
					_step = 0
					_look_cd = 0.0


func _rest_icon() -> void:
	_step = 4
	_t = ICON_REST * (1.0 - 0.2 * _e.threat)
	_stare = 0.0


func _glide_to(goal: Vector3, pace: float, delta: float) -> void:
	var way := goal - _e.global_position
	way.y = 0.0
	if way.length() < 0.6:
		_e.velocity = _e.velocity.move_toward(Vector3.ZERO, 40.0 * delta)
		_e._walk()
		return
	_e.velocity = _e.velocity.lerp(way.normalized() * pace + _keep_apart(), clampf(9.0 * delta, 0.0, 1.0))
	_e._walk()
	_face(_p.global_position - _e.global_position, delta)
	_scrape_cd -= delta
	if _scrape_cd <= 0.0 and _e.velocity.length() > 3.0:
		_scrape_cd = randf_range(0.42, 0.6)
		_say("icon_scrape", _e.global_position + Vector3(0.0, 0.3, 0.0), -9.0, randf_range(0.86, 1.12))


func _keep_apart() -> Vector3:
	var out := Vector3.ZERO
	for n in _e.get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var other := n as KineticEnemy
		if other == null or other == _e or other.enemy_type != Kind.ICON or not other.is_alive or not other.is_spawned:
			continue
		var gap := _e.global_position - other.global_position
		gap.y = 0.0
		if gap.length() < 2.6:
			out += gap.normalized() * (2.6 - gap.length()) * 3.0
	return out


func _hang() -> void:
	var foot := _e._home_pos
	var top := foot + Vector3(0.0, _e._sprite_height_m, 0.0)
	var space := _e.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3(0.0, 0.2, 0.0), foot + Vector3(0.0, 60.0, 0.0), 1)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	_pivot = (hit["position"] as Vector3) if not hit.is_empty() else top + Vector3(0.0, 6.0, 0.0)
	q.to = foot - Vector3(0.0, 12.0, 0.0)
	var under := space.intersect_ray(q)
	var room := _pivot.y - ((under["position"] as Vector3).y if not under.is_empty() else foot.y - 12.0)
	_rope = clampf(_pivot.y - top.y, 0.35, maxf(room - _e._sprite_height_m - 0.3, 0.35))
	if _rope < CENSER_CHAIN:
		_rope = clampf(room - _e._sprite_height_m - 0.5, 0.35, CENSER_CHAIN)
	_swing = Vector2(CENSER_SWING, 0.0).rotated(_e._patrol_phase)
	_swing_vel = Vector2.ZERO
	if _chain == null or not is_instance_valid(_chain):
		_chain = MeshInstance3D.new()
		_chain.mesh = SupportLines.get_unit_box_mesh()
		_chain.material_override = SupportLines.get_cable_material()
		_chain.top_level = true
		_e.add_child(_chain)


func _run_censer(delta: float) -> void:
	if loose:
		_e.velocity = Vector3.ZERO
	else:
		if _rope <= 0.0:
			_hang()
		_sway_t += delta
		var long := _rope + _e._sprite_height_m * 0.6
		var pull := 25.0 / maxf(long, 2.5)
		_swing_vel -= _swing * pull * delta
		_swing_vel *= 1.0 - 0.35 * delta
		if _swing.length() < CENSER_SWING * 0.8 and _swing_vel.length() < CENSER_SWING:
			_swing_vel += Vector2(_p.global_position.x - _pivot.x, _p.global_position.z - _pivot.z).normalized() * delta * 0.9
		_swing = (_swing + _swing_vel * delta).limit_length(0.62)
		var out := Vector3(sin(_swing.x), 0.0, sin(_swing.y)) * _rope
		var drop := sqrt(maxf(_rope * _rope - out.length_squared(), 0.04))
		var ring := _pivot + out - Vector3(0.0, drop, 0.0)
		_e.global_position = ring - Vector3(0.0, _e._sprite_height_m, 0.0)
		_chain.visible = _e._visual_root != null and _e._visual_root.visible
		_chain.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (_pivot - ring).normalized())).scaled_local(Vector3(0.07, _pivot.distance_to(ring), 0.07)), (_pivot + ring) * 0.5)
	var to_p := _p.global_position + Vector3(0.0, 1.0, 0.0) - _e.get_aim_target_pos()
	_face(to_p, delta)
	_t -= delta
	match _step:
		0:
			pose = "idle_a" if int(_sway_t * 2.2) % 2 == 0 else "idle_b"
			tone = Color.WHITE
			_e._state = KineticEnemy.AIState.IDLE
			if _t <= 0.0 and to_p.length() < 46.0 and _e._may_attack() and _clear_line(_e.get_aim_target_pos(), _p.global_position + Vector3(0.0, 1.3, 0.0)):
				_step = 1
				_t = CENSER_WINDUP * (1.0 - 0.15 * _e.threat)
				_say("censer_open", _e.get_aim_target_pos(), -1.0, 1.0)
		1:
			pose = "attack"
			tone = Color.WHITE * (1.1 + 0.2 * sin(_t * 48.0))
			_e._state = KineticEnemy.AIState.AIMING
			_e._state_timer = _e._charge_duration
			_e._aim_dir = to_p.normalized()
			if _t <= 0.0:
				_throw_coal()
				_step = 0
				_t = _e._cooldown_duration + 0.25 * float(_e._spawn_order_slot % 3)


func _throw_coal() -> void:
	var from := _e.get_aim_target_pos() + Vector3(0.0, 0.7, 0.0)
	var lead := _p.velocity * _p.movement_time_scale
	lead.y = 0.0
	var goal := _p.global_position + lead.limit_length(24.0) * COAL_AIR * 0.62
	var gap := goal - from
	var vel := Vector3(gap.x, 0.0, gap.z) / COAL_AIR
	vel.y = (gap.y + 0.5 * IncenseCloud.PULL * COAL_AIR * COAL_AIR) / COAL_AIR
	_clouds.assign(_clouds.filter(func(c) -> bool: return is_instance_valid(c)))
	while _clouds.size() >= CENSER_CLOUDS:
		_clouds.pop_front().fade()
	var cloud := IncenseCloud.new()
	cloud.throw_from(_e, from, vel, _p, _e._shot_damage)
	_clouds.append(cloud)
	_say("censer_throw", from, 0.0, 1.0)


func _drop_cloud(at: Vector3, burns_all: bool) -> void:
	var cloud := IncenseCloud.new()
	cloud.burns_robots = burns_all
	cloud.throw_from(_e, at, Vector3(0.0, -2.0, 0.0), _p if _p != null else _e._player, _e._shot_damage)


func _get_floor() -> float:
	var hit := _e._cast_down(_p.global_position + Vector3(0.0, 0.6, 0.0), 12.0)
	if hit.is_empty():
		hit = _e._cast_down(_e.global_position, 12.0)
	return (hit["position"] as Vector3).y if not hit.is_empty() else _e.global_position.y


func _build_beam() -> void:
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_haze_mat = _beam_mat.duplicate() as StandardMaterial3D
	_beams.clear()
	for i in 2:
		var ray := MeshInstance3D.new()
		ray.mesh = SupportLines.get_unit_box_mesh()
		ray.material_override = _beam_mat
		ray.top_level = true
		ray.visible = false
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_e.add_child(ray)
		var haze := MeshInstance3D.new()
		haze.mesh = ray.mesh
		haze.scale = Vector3(2.6, 2.6, 1.0)
		haze.material_override = _haze_mat
		haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.add_child(haze)
		_beams.append(ray)
	_beam_glow = OmniLight3D.new()
	_beam_glow.light_color = Color(1.0, 0.56, 0.26)
	_beam_glow.omni_range = 13.0
	_beam_glow.top_level = true
	_beam_glow.visible = false
	_e.add_child(_beam_glow)


func hide_beam() -> void:
	for ray in _beams:
		if is_instance_valid(ray):
			ray.visible = false
	if _beam_glow != null and is_instance_valid(_beam_glow):
		_beam_glow.visible = false


func _get_core() -> Vector3:
	return _e.global_position + Vector3(0.0, SERAPH_CORE, 0.0)


func _get_facing() -> Basis:
	return Basis(Vector3.UP, _e.rotation.y)


func _need_legs() -> void:
	if _legs == null or not is_instance_valid(_legs):
		_legs = SeraphLegs.new()
		_e.add_child(_legs)
	if not _legs.visible and (_e.is_alive or _e._death_active):
		_legs.wake(_get_core(), _get_facing())


func _look_around(core: Vector3) -> void:
	_seen = _clear_line(core, _p.global_position + Vector3(0.0, 1.0, 0.0))
	_goal = _p.global_position if _seen and not _e.has_post else find_way(_e, core, _p, 0.55)
	if _step == 0 and (_e.has_post or not _seen) and _e.try_breach(_goal - _e.global_position):
		_step = 6
		_t = SERAPH_CUT
		_say("seraph_beam", core, 1.0, 1.3, 90.0)
	var low := _e._cast_down(core - Vector3(0.0, 1.3, 0.0), 14.0)
	_own_floor = (low["position"] as Vector3).y if not low.is_empty() else _p.global_position.y
	var q := PhysicsRayQueryParameters3D.create(core, core + Vector3(0.0, 14.0, 0.0), 1)
	q.collide_with_areas = false
	var high := _e.get_world_3d().direct_space_state.intersect_ray(q)
	_own_roof = (high["position"] as Vector3).y if not high.is_empty() else core.y + 14.0


func _is_furious() -> bool:
	return _e.hp < _e.max_hp * SERAPH_FURY


func _begin_brace(haste: float) -> void:
	_step = 1
	_t = SERAPH_BRACE * haste * (0.85 if _is_furious() else 1.0)
	_say("seraph_choir_low", _get_core(), 2.0, 1.0, 90.0)


func _get_perch(near: bool) -> float:
	var tall := _own_roof - _own_floor
	if _e.has_post and not near:
		return minf(_own_roof - 1.05, _own_floor + SERAPH_PERCH)
	return minf(_own_roof - 1.5, _own_floor + SERAPH_PERCH) if tall > SERAPH_TALL and not near else _own_floor + SERAPH_CRUISE


func _creep(goal: Vector3, pace: float, high: float, delta: float, drop: float = 9.0) -> void:
	var core := _get_core()
	var way := Vector3(goal.x - core.x, 0.0, goal.z - core.z)
	_sway_t += delta
	var lurch := 0.45 + 0.9 * pow(absf(sin(_sway_t * 4.4 + _e._patrol_phase)), 1.6)
	var want := way.normalized() * pace * lurch if way.length() > 0.5 else Vector3.ZERO
	want.y = clampf((clampf(high, _own_floor + 0.86, maxf(_own_roof - 0.95, _own_floor + 1.0)) - core.y) * 6.0, -drop, 9.0)
	_e.velocity = _e.velocity.lerp(want, clampf(7.5 * delta, 0.0, 1.0))
	_e.move_and_slide()
	for i in _e.get_slide_collision_count():
		_ram_wall(_e.get_slide_collision(i).get_collider() as Node, way)


func _ram_wall(at: Node, way: Vector3) -> void:
	while at != null and not at is BreakableWall:
		at = at.get_parent()
	var wall := at as BreakableWall
	if wall == null or not wall.is_solid():
		return
	_legs.flinch(-way.normalized() * 6.0)
	_p.break_wall_with_body(wall, _get_core(), way.normalized() * 24.0)


func _run_seraph(delta: float) -> void:
	if _beams.is_empty() or not is_instance_valid(_beams[0]):
		_build_beam()
	_need_legs()
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	_lash_cd = maxf(0.0, _lash_cd - delta)
	_shy_cd = maxf(0.0, _shy_cd - delta)
	_burn_cd = maxf(0.0, _burn_cd - delta)
	var core := _get_core()
	_look_cd -= delta
	if _look_cd <= 0.0:
		_look_cd = 0.09
		_look_around(core)
	var to_p := _p.global_position + Vector3(0.0, 1.0, 0.0) - core
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	_t -= delta
	match _step:
		0:
			_stalk(to_p, flat, dist, delta)
		1:
			pose = "idle_b" if int(_t * 22.0) % 2 == 0 else "idle_a"
			tone = Color.WHITE * (1.0 + 0.7 * (1.0 - _t / SERAPH_BRACE))
			_e._state = KineticEnemy.AIState.AIMING
			_e._state_timer = _e._charge_duration
			_e._aim_dir = to_p.normalized()
			_face(to_p, delta, 14.0)
			_floor_y = _get_floor()
			_beam_angle = atan2(to_p.x, to_p.z) + _beam_side * SERAPH_ARC * 0.5
			_legs.brace = 1.0 - _t / SERAPH_BRACE
			_creep(core, 0.0, _floor_y + SERAPH_HIGH_CORE, delta, 17.0)
			_draw_beam(0.045, SERAPH_COLD, false)
			if _t <= 0.0:
				_begin_sweep(2, 1.15)
		2, 4:
			pose = "attack"
			tone = Color(1.25, 1.18, 1.05)
			_e.velocity = Vector3.ZERO
			_e._state = KineticEnemy.AIState.LOCKED
			_beam_angle -= _beam_side * SERAPH_ARC / _get_sweep_sec() * delta
			_e.rotation.y = atan2(-sin(_beam_angle), -cos(_beam_angle))
			_legs.brace = 1.0
			_draw_beam(SERAPH_THICK, SERAPH_HOT, true)
			if _t <= 0.0:
				_beam_side = -_beam_side
				if _step == 2:
					_step = 3
					_t = SERAPH_DIP
					_say("seraph_choir_high", core, 2.0, 0.8, 90.0)
				else:
					hide_beam()
					_step = 5
					_t = 0.7
					_flank = -_flank
		3:
			pose = "idle_b" if int(_t * 26.0) % 2 == 0 else "idle_a"
			tone = Color.WHITE * 1.5
			_e._state = KineticEnemy.AIState.AIMING
			_e._state_timer = _e._charge_duration
			_floor_y = _get_floor()
			_beam_angle = lerp_angle(_beam_angle, atan2(to_p.x, to_p.z) + _beam_side * SERAPH_ARC * 0.5, clampf(12.0 * delta, 0.0, 1.0))
			_creep(core, 0.0, _floor_y + SERAPH_LOW_CORE, delta)
			_draw_beam(0.045, SERAPH_COLD, false)
			if _t <= 0.0:
				_begin_sweep(4, 0.86)
		5:
			pose = "pain" if _t > 0.4 else "idle_a"
			tone = Color(0.82, 0.82, 0.82)
			_e._state = KineticEnemy.AIState.COOLDOWN
			_legs.brace = 0.0
			_creep(core, 0.0, _own_floor + SERAPH_CRUISE, delta)
			if _t <= 0.0:
				_step = 0
				_t = _e._cooldown_duration * (0.5 if _is_furious() else 1.0)
				if not _is_furious():
					_e.wants_cover = randf_range(2.4, 4.2)
		6:
			pose = "attack"
			tone = Color(1.25, 1.18, 1.05)
			_e.velocity = _e.velocity.move_toward(Vector3.ZERO, 40.0 * delta)
			_legs.brace = 0.8
			_face(_e._breach_dir, delta, 14.0)
			var wall := _e._breach
			if wall == null or not is_instance_valid(wall) or not wall.is_solid():
				_e._breach = null
				hide_beam()
				_step = 0
				_t = maxf(_t, 0.3)
			else:
				var k := 1.0 - _t / SERAPH_CUT
				var half := wall.wall_size * 0.5
				var mark := wall.to_global(Vector3((sin(k * 9.0) * 0.8) * half.x, (0.85 - 1.7 * k) * half.y, (sin(k * 9.0) * 0.8 if half.z > half.x else 0.0) * half.z))
				_haze_mat.albedo_color = Color(SERAPH_HOT.r, SERAPH_HOT.g * 0.8, SERAPH_HOT.b * 0.7, 0.30)
				_beam_mat.albedo_color = Color(1.0, 0.72, 0.48, 0.96)
				_beam_glow.visible = true
				_beam_glow.light_energy = 2.6
				_beam_glow.global_position = mark - _e._breach_dir * 0.5
				_lay_beam(0, core, mark, SERAPH_THICK)
				if _e._laser_spark_cd <= 0.0:
					_e._laser_spark_cd = 0.06
					_p._spawn_fx_spark_burst(mark + _e._breach_dir * 0.4, Color(1.0, 0.62, 0.24), 5, 9.0, 0.08, 0.26, 0.8)
				_e._laser_spark_cd = maxf(0.0, _e._laser_spark_cd - delta)
				if _t <= 0.0:
					hide_beam()
					_e.strike_breach(26.0)
					_step = 0
					_t = 0.35
					_look_cd = 0.0
	_legs.update(delta, _get_core(), _get_facing(), _e.velocity)


func _get_sweep_sec() -> float:
	return SERAPH_SWEEP * (1.0 - 0.10 * _e.threat)


func _begin_sweep(step: int, pitch: float) -> void:
	_step = step
	_t = _get_sweep_sec()
	_say("seraph_beam", _get_core(), 1.0, pitch, 90.0)


func _stalk(to_p: Vector3, flat: Vector3, dist: float, delta: float) -> void:
	pose = "idle_a" if int(_e._anim_clock * 3.0) % 2 == 0 else "idle_b"
	tone = Color.WHITE
	_e._state = KineticEnemy.AIState.IDLE
	_legs.brace = 0.0
	_face(to_p if _seen else (_e.post_face if _e.is_at_post() else _goal) - _e.global_position, delta, 6.0)
	if _e.has_post:
		_creep(_goal, _e._move_speed * 1.7, _get_perch(false) if _goal.distance_to(_e.post) < 0.5 else _goal.y + 1.25, delta)
		return
	_note_light(dist, delta)
	if _seen:
		var ring := -flat.normalized().rotated(Vector3.UP, _flank * 0.7) * SERAPH_NEAR
		var spot := _p.global_position + ring if dist < SERAPH_NEAR * 1.6 else _p.global_position
		_creep(spot, _e._move_speed * (1.0 if dist > SERAPH_NEAR * 1.6 else 0.6) * (1.3 if _is_furious() else 1.0), maxf(_get_perch(dist < SERAPH_RANGE * 0.7), _p.global_position.y + SERAPH_CRUISE if _p.is_on_floor() else _own_floor), delta)
	else:
		_creep(_goal, _e._move_speed * 1.12, _goal.y + 1.25, delta)
	if dist < SERAPH_LASH and absf(to_p.y) < 2.8 and _lash_cd <= 0.0 and _seen:
		_lash_cd = SERAPH_LASH_WAIT
		_legs.lash(_p.global_position + Vector3(0.0, 1.1, 0.0))
		_say("icon_strike", _get_core(), -4.0, 1.35)
		_p.take_damage(_e._shot_damage * 0.5, _e.global_position, 9.0, "THE SERAPH")
	elif _t <= 0.0 and _seen and dist < SERAPH_RANGE and absf(to_p.y) < 6.0 and _e._may_attack():
		_begin_brace(1.0)


func _note_light(dist: float, delta: float) -> void:
	if dist < SERAPH_SHY or not _seen or _is_furious() or _shy_cd > 0.0 or not _is_watched():
		_shy_t = maxf(0.0, _shy_t - delta * 2.0)
		return
	_shy_t += delta
	if _shy_t > 0.7:
		_shy_t = 0.0
		_shy_cd = 9.0
		_e.wants_cover = randf_range(1.6, 3.0)


func _lay_beam(which: int, from: Vector3, to: Vector3, wide: float) -> void:
	var ray := _beams[which]
	var way := to - from
	ray.visible = way.length() > 0.1
	if ray.visible:
		ray.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT).scaled_local(Vector3(wide, wide, way.length())), (from + to) * 0.5)


func _draw_beam(thick: float, col: Color, hurts: bool) -> void:
	var from := _get_core()
	var low := _step == 3 or _step == 4
	_beam_mat.albedo_color = col.lerp(Color(1.0, 0.95, 0.82, col.a), 0.45) if hurts else col
	_haze_mat.albedo_color = Color(col.r, col.g * 0.8, col.b * 0.7, 0.30 if hurts else 0.12)
	_beam_glow.visible = true
	_beam_glow.global_position = from + Vector3(0.0, 0.3, 0.0)
	_beam_glow.light_energy = 2.6 if hurts else 0.8
	var dir := Vector3(sin(_beam_angle), 0.0, cos(_beam_angle))
	var wide := thick * (1.0 if not hurts else 0.85 + 0.3 * absf(sin(_e._hover_t * 47.0)))
	var sparks := hurts and _e._laser_spark_cd <= 0.0
	_beams[1].visible = false
	var rows: Array = [SERAPH_LOW] if low else [SERAPH_HIGH, SERAPH_HIGHER]
	for i in rows.size():
		from.y = _floor_y + float(rows[i])
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * SERAPH_REACH, 1)
		q.collide_with_areas = false
		var hit := _e.get_world_3d().direct_space_state.intersect_ray(q)
		var far := SERAPH_REACH if hit.is_empty() else from.distance_to(hit["position"])
		_lay_beam(i, from, from + dir * far, wide)
		if not hurts:
			continue
		_touch_beam(from, dir, far, from.y)
		var wall := hit.get("collider") as BreakableWall
		if wall != null and _burn_cd <= 0.0:
			_burn_cd = 0.05
			wall.take_hit(130.0, hit["position"], dir)
		if sparks:
			_e._laser_spark_cd = 0.07
			ImpactFx.of(_e).hit_props(from, from + dir * far, 26.0, dir * 9.0, 4)
			if not hit.is_empty():
				_p._spawn_fx_spark_burst(hit["position"], Color(1.0, 0.62, 0.24), 3, 8.0, 0.08, 0.22, 0.8)
	_e._laser_spark_cd = maxf(0.0, _e._laser_spark_cd - _e.get_physics_process_delta_time())


func _touch_beam(from: Vector3, dir: Vector3, far: float, y: float) -> void:
	if _hurt_cd > 0.0 or _p.is_dead:
		return
	var feet := _p.global_position
	var head := feet.y + (_p.slide_collider_height if _p._is_sliding else 1.75)
	if y < feet.y + 0.12 or y > head:
		return
	var off := Vector3(feet.x - from.x, 0.0, feet.z - from.z)
	var along := off.dot(dir)
	if along < 0.3 or along > far + 0.3 or (off - dir * along).length() > 0.55:
		return
	_hurt_cd = 0.8
	_p.take_damage(_e._shot_damage, from, 7.0, "THE SERAPH")
