class_name PackHunt
extends RefCounted


enum Gap { OPEN, DOOR, PLANKS }

const THINK := 0.25
const CROWD := 3
const STICK := 3.0
const SERAPH_STICK := 9.0
const SIGHT_FAR := 40.0
const NEAR_FAR := 19.0
const LURK_FAR := 8.0
const SPRING_FAR := 13.0
const QUIET := 7.0
const PACK_LOW := 3
const FILL_SEC := 4.5
const PATIENCE := Vector2(7.0, 13.0)
const ROOM_COST := 9.0
const PLANK_COST := 3.0
const STUCK_SEC := 3.5
const SERAPH_WAIT := 6.0

var _arena: WaveArena
var _player: PlayerController
var _hunt_net: AStar3D
var _side_net: AStar3D
var _rooms: Array[AABB] = []
var _in_room: Array[PackedInt32Array] = []
var _posts: Dictionary = {}
var _notes: Dictionary = {}
var _here: int = -1
var _clock: float = 0.0
var _wait: float = 0.0
var _quiet: float = 0.0
var _started: int = 0
var _start_cd: float = 0.4
var _hit_cd: float = 0.0
var _fill_cd: float = 5.0


func setup(arena: WaveArena, player: PlayerController, net: AStar3D) -> void:
	_arena = arena
	_player = player
	_hunt_net = net
	_side_net = AStar3D.new()
	for id in net.get_point_ids():
		_side_net.add_point(id, net.get_point_position(id))
	for id in net.get_point_ids():
		for other in net.get_point_connections(id):
			_side_net.connect_points(id, other)
	AlteredMind.side_nets[arena.arena_id] = _side_net
	for i in arena.den_from.size():
		_rooms.append(AABB(arena.den_from[i], arena.den_to[i] - arena.den_from[i]))
		_in_room.append(PackedInt32Array())
	for id in net.get_point_ids():
		var room := _get_room(net.get_point_position(id))
		if room >= 0:
			_in_room[room].append(id)
	_weigh()


func forget() -> void:
	_notes.clear()
	_here = -1
	_clock = 0.0
	_wait = 0.0
	_quiet = 0.0
	_started = 0
	_start_cd = 0.4
	_fill_cd = 5.0


func _get_room(at: Vector3) -> int:
	var local := _arena.to_local(at + Vector3(0.0, 0.8, 0.0))
	for i in _rooms.size():
		if _rooms[i].has_point(local):
			return i
	return -1


func _note(e: KineticEnemy) -> Dictionary:
	var id := e.get_instance_id()
	if not _notes.has(id):
		_notes[id] = {"since": -99.0, "until": 0.0, "room": -1, "door": -1, "saw": 0, "sees": false, "sprung": -99.0, "at": e.global_position, "still": 0.0, "blind": 0.0, "cover": 0.0}
	return _notes[id]


func tick(delta: float) -> void:
	_clock += delta
	_hit_cd -= delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = THINK
	var room := _get_room(_player.global_position)
	if room >= 0 and room != _here:
		_here = room
	_weigh()
	var foes := _arena.get_pack()
	var pack: Array[KineticEnemy] = []
	var contact := false
	for e in foes:
		var note := _note(e)
		note["sees"] = _can_see(e)
		if e.is_asleep():
			if _should_wake(e, note, foes):
				e.wake()
			continue
		if note["sees"] and e.global_position.distance_to(_player.global_position) < 24.0:
			contact = true
		if e.is_walker():
			pack.append(e)
	_quiet = 0.0 if contact else _quiet + THINK
	_fill_cd -= THINK
	if _quiet > QUIET and _rouse_one(foes, true):
		_quiet = QUIET - 3.0
	elif pack.size() < PACK_LOW and _fill_cd <= 0.0 and _rouse_one(foes, false):
		_fill_cd = FILL_SEC
	_cast_roles(pack)


func _weigh() -> void:
	for id in _side_net.get_point_ids():
		_side_net.set_point_weight_scale(id, 1.0)
	if _here >= 0:
		for id in _in_room[_here]:
			_side_net.set_point_weight_scale(id, ROOM_COST)
	for i in _arena.door_at.size():
		var id := _arena.door_node[i]
		if id < 0 or _arena.door_kind[i] != Gap.PLANKS:
			continue
		var cost := PLANK_COST if _is_shut(i) else 1.0
		_side_net.set_point_weight_scale(id, cost)
		_hunt_net.set_point_weight_scale(id, cost)


func _is_shut(door: int) -> bool:
	var at := _arena.to_global(_arena.door_at[door])
	for n in _arena.get_tree().get_nodes_in_group(&"breakable_walls"):
		var w := n as BreakableWall
		if w != null and w.global_position.distance_squared_to(at + Vector3(0.0, w.wall_size.y * 0.5, 0.0)) < 1.0:
			return w.is_solid()
	return false


func _can_see(e: KineticEnemy) -> bool:
	return e.global_position.distance_to(_player.global_position) < SIGHT_FAR and e.can_see_target()


func _should_wake(e: KineticEnemy, note: Dictionary, foes: Array[KineticEnemy]) -> bool:
	var way := e.global_position - _player.global_position
	var gap := way.length()
	note["saw"] = int(note["saw"]) + 1 if note["sees"] else 0
	match e.stirs:
		KineticEnemy.Stir.START:
			if e.enemy_type == KineticEnemy.EnemyType.SERAPH and _clock < SERAPH_WAIT:
				return int(note["saw"]) >= 2
			_start_cd -= THINK
			if _start_cd <= 0.0:
				_start_cd = 1.6
				return true
			return int(note["saw"]) >= 2
		KineticEnemy.Stir.NEAR:
			return gap < NEAR_FAR and absf(way.y) < 4.0 or int(note["saw"]) >= 2
		KineticEnemy.Stir.LURK:
			return gap < LURK_FAR and absf(way.y) < 3.0 and (note["sees"] or gap < 4.2)
		KineticEnemy.Stir.LATE:
			return foes.size() * 2 <= _arena.get_wave_size() or gap < 6.0 and note["sees"]
	return int(note["saw"]) >= 2


func _rouse_one(foes: Array[KineticEnemy], anyone: bool) -> bool:
	var best: KineticEnemy = null
	var near := INF
	for e in foes:
		var gap := e.global_position.distance_to(_player.global_position)
		if not anyone and (e.stirs == KineticEnemy.Stir.LURK or e.stirs == KineticEnemy.Stir.LATE):
			continue
		if e.is_asleep() and e.is_walker() and gap < near:
			near = gap
			best = e
	if best != null:
		best.wake()
	return best != null


func _cast_roles(pack: Array[KineticEnemy]) -> void:
	if pack.is_empty() or _here < 0:
		return
	var hunters: Array[KineticEnemy] = []
	var inside := 0
	for e in pack:
		var note := _note(e)
		_watch_stuck(e, note)
		note["blind"] = 0.0 if note["sees"] else float(note["blind"]) + THINK
		var gap := e.global_position.distance_to(_player.global_position)
		var same := _get_room(e.global_position) == _here
		if e.role != KineticEnemy.Role.HUNT:
			if _clock < float(note["cover"]):
				pass
			elif same and gap < SPRING_FAR + 5.0 and note["sees"] or note["sees"] and gap < SPRING_FAR or gap < 3.2:
				_spring(e, note, e.is_at_post())
			elif _clock > float(note["until"]) and (e.role == KineticEnemy.Role.FLANK or note["sees"]):
				_spring(e, note, false)
		if e.role == KineticEnemy.Role.HUNT:
			hunters.append(e)
			if same or gap < 11.0 and note["sees"]:
				inside += 1
	var want := clampi(roundi(float(pack.size()) * 0.18 * float(_arena.hunters)), 1, _arena.hunters)
	var spare := hunters.filter(func(e: KineticEnemy) -> bool: return _is_spare(e))
	spare.sort_custom(func(a: KineticEnemy, b: KineticEnemy) -> bool: return a.global_position.distance_squared_to(_player.global_position) > b.global_position.distance_squared_to(_player.global_position))
	var left := hunters.size()
	for e: KineticEnemy in spare:
		if left <= want and (inside <= CROWD or left <= 1):
			break
		if _send_round(e):
			left -= 1
	for e in pack:
		if e.wants_cover <= 0.0:
			continue
		if e.role == KineticEnemy.Role.HUNT and pack.size() > 1 and _send_round(e):
			_note(e)["cover"] = _clock + e.wants_cover
			_note(e)["until"] = _clock + e.wants_cover + 2.0
		e.wants_cover = 0.0
	if left < want:
		var idle := pack.filter(func(e: KineticEnemy) -> bool: return e.role != KineticEnemy.Role.HUNT and _clock >= float(_note(e)["cover"]))
		idle.sort_custom(func(a: KineticEnemy, b: KineticEnemy) -> bool: return float(_note(a)["since"]) < float(_note(b)["since"]))
		for e: KineticEnemy in idle.slice(0, want - left):
			_spring(e, _note(e), false)
	for e in pack:
		if e.role == KineticEnemy.Role.FLANK and not _is_beside(int(_note(e)["door"])):
			_send_round(e)


func _is_spare(e: KineticEnemy) -> bool:
	var note := _note(e)
	return not note["sees"] and float(note["blind"]) > 0.6 and _clock - float(note["sprung"]) > (STICK if e.enemy_type != KineticEnemy.EnemyType.SERAPH else SERAPH_STICK) and not e.is_busy()


func _is_beside(door: int) -> bool:
	return door >= 0 and (_arena.door_rooms[door * 2] == _here or _arena.door_rooms[door * 2 + 1] == _here)


func _spring(e: KineticEnemy, note: Dictionary, leaps: bool) -> void:
	e.role = KineticEnemy.Role.HUNT
	e.has_post = false
	e.wants_cover = 0.0
	note["sprung"] = _clock
	note["since"] = _clock
	note["door"] = -1
	note["room"] = -1
	if leaps:
		e.pounce(_hit_cd <= 0.0)
		if _hit_cd <= 0.0:
			_hit_cd = 5.0


func _send_round(e: KineticEnemy) -> bool:
	var note := _note(e)
	var taken: Dictionary = {}
	for id: int in _notes:
		if id != e.get_instance_id() and int(_notes[id]["room"]) >= 0:
			var other := instance_from_id(id) as KineticEnemy
			if other != null and other.is_alive and other.role == KineticEnemy.Role.FLANK:
				taken[int(_notes[id]["room"])] = int(taken.get(int(_notes[id]["room"]), 0)) + 1
	var run := _player.velocity
	run.y = 0.0
	if run.length() < 4.0:
		run = -_player.global_basis.z
	run = run.normalized()
	var best := INF
	var goal := Vector3.ZERO
	var pick := -1
	var pick_room := -1
	for i in _arena.door_at.size():
		if not _is_beside(i):
			continue
		var room := _arena.door_rooms[i * 2] if _arena.door_rooms[i * 2 + 1] == _here else _arena.door_rooms[i * 2 + 1]
		var crowd := int(taken.get(room, 0))
		if room < 0 or crowd >= 2:
			continue
		var spots := _get_posts(i, room)
		if spots.is_empty():
			continue
		var spot := spots[(crowd + int(e.get_instance_id() % 2)) % spots.size()]
		var gate := _arena.to_global(_arena.door_at[i])
		var cost := _measure(e.global_position, spot) * 0.55 + 20.0 * float(crowd) - 9.0 * (gate - _player.global_position).normalized().dot(run)
		if _get_room(e.global_position) == room:
			cost -= 7.0
		if gate.distance_to(_player.global_position) < 5.0:
			cost += 8.0
		if cost < best:
			best = cost
			goal = spot
			pick = i
			pick_room = room
	if pick < 0:
		return false
	e.role = KineticEnemy.Role.FLANK
	e.post = goal
	e.has_post = true
	e.post_face = _arena.to_global(_arena.door_at[pick])
	note["door"] = pick
	note["room"] = pick_room
	note["since"] = _clock
	note["until"] = _clock + randf_range(PATIENCE.x, PATIENCE.y) + _measure(e.global_position, goal) * 0.08
	return true


func _get_node_near(at: Vector3) -> int:
	var room := _get_room(at)
	var best := -1
	var near := INF
	if room >= 0:
		for id in _in_room[room]:
			var gap := _side_net.get_point_position(id).distance_squared_to(at)
			if gap < near:
				near = gap
				best = id
	return best if best >= 0 else _side_net.get_closest_point(at)


func get_walk(to: Vector3) -> float:
	return _measure(_player.global_position, to)


func _measure(from: Vector3, to: Vector3) -> float:
	var ids := _side_net.get_id_path(_get_node_near(from), _get_node_near(to))
	if ids.is_empty():
		return 90.0
	var long := from.distance_to(_side_net.get_point_position(ids[0]))
	for i in range(1, ids.size()):
		long += _side_net.get_point_position(ids[i - 1]).distance_to(_side_net.get_point_position(ids[i])) * _side_net.get_point_weight_scale(ids[i])
	return long


func _get_posts(door: int, room: int) -> PackedVector3Array:
	var key := door * 100 + room
	if _posts.has(key):
		return _posts[key]
	var out := PackedVector3Array()
	var at := _arena.door_at[door]
	var box := _rooms[room]
	var mid := box.get_center()
	var axis := _arena.door_axis[door]
	var into := Vector3.ZERO
	into[axis] = signf(mid[axis] - at[axis])
	var side := Vector3(into.z, 0.0, -into.x)
	var space := _arena.get_world_3d().direct_space_state
	for q: Vector2 in [Vector2(1.9, 3.1), Vector2(1.9, -3.1), Vector2(3.6, 3.8), Vector2(3.6, -3.8), Vector2(2.2, 2.3), Vector2(2.2, -2.3), Vector2(6.0, 2.5), Vector2(6.0, -2.5)]:
		var spot := at + into * q.x + side * q.y
		if spot.x < box.position.x + 1.0 or spot.x > box.end.x - 1.0 or spot.z < box.position.z + 1.0 or spot.z > box.end.z - 1.0:
			continue
		var foot := _arena.to_global(spot)
		var inner := _arena.to_global(at + into * 1.6) + Vector3(0.0, 0.9, 0.0)
		var ray := PhysicsRayQueryParameters3D.create(inner, foot + Vector3(0.0, 0.9, 0.0), 1)
		ray.collide_with_areas = false
		if not space.intersect_ray(ray).is_empty():
			continue
		var down := PhysicsRayQueryParameters3D.create(foot + Vector3(0.0, 0.9, 0.0), foot - Vector3(0.0, 1.2, 0.0), 1)
		down.collide_with_areas = false
		if space.intersect_ray(down).is_empty():
			continue
		var ball := PhysicsShapeQueryParameters3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 0.6
		ball.shape = shape
		ball.transform = Transform3D(Basis.IDENTITY, foot + Vector3(0.0, 1.0, 0.0))
		ball.collision_mask = 1
		if not space.intersect_shape(ball, 1).is_empty():
			continue
		out.append(foot)
		if out.size() >= 4:
			break
	_posts[key] = out
	return out


func _watch_stuck(e: KineticEnemy, note: Dictionary) -> void:
	if e.global_position.distance_to(note["at"]) > 0.9 or e.is_at_post() or note["sees"] or e.is_frozen():
		note["at"] = e.global_position
		note["still"] = 0.0
		return
	if e.is_busy():
		return
	note["still"] = float(note["still"]) + THINK
	if float(note["still"]) < STUCK_SEC:
		return
	note["still"] = 0.0
	var spot := _side_net.get_point_position(_get_node_near(e.global_position))
	if e.global_position.distance_to(_player.global_position) > 7.0 and spot.distance_to(_player.global_position) > 7.0 and spot.distance_to(e.global_position) < 8.0:
		e.slip_to(spot)
	if e.role == KineticEnemy.Role.FLANK:
		_send_round(e)
