@tool
class_name WaveArena
extends Area3D


const LEVER_SEC := 1.4
const PERK_PICKUP_SCRIPT: Script = preload("res://scripts/perk_pickup.gd")
const PEDESTAL_RESTOCK_SEC := 1.2
const HUNT_COUNT := 4
const HUNT_SEC := 7.0
const HUNT_STEP := 0.5
const EXPOSE_STEP := 0.3

@export var arena_id: String = "wave_arena_1"
@export var arena_title: String = "WAVE ARENA"
@export var trigger_size: Vector3 = Vector3(24.0, 18.0, 8.0):
	set(v):
		trigger_size = v
		if is_inside_tree():
			_rebuild_shape()
@export var wave_delay: float = 1.65
@export var wave_weapon_types: PackedInt32Array = PackedInt32Array()
@export var wave_hint_titles: PackedStringArray = PackedStringArray()
@export var wave_hint_bodies: PackedStringArray = PackedStringArray()
@export var wave_hint_actions: PackedStringArray = PackedStringArray()
@export var wave_hint_slowmo_sec: float = 14.0
@export var use_pickup_pedestal: bool = false
@export var pickup_pedestal_offset: Vector3 = Vector3(0.0, 2.0, -5.0)
@export var pickup_pedestal_catch: Vector3 = Vector3.ZERO
@export var seals_arena: bool = true
@export var arsenal_types: PackedInt32Array = PackedInt32Array()
@export var arsenal_offsets: PackedVector3Array = PackedVector3Array()
@export var arsenal_from_wave: PackedInt32Array = PackedInt32Array()
@export var arsenal_restock_sec: float = 5.0
@export var run_mode: bool = false
@export var run_spawn_ahead: float = 96.0
@export var run_leave_behind: float = 46.0
@export var run_axis: Vector3 = Vector3(0.0, 0.0, -1.0)
@export var run_end: float = 200.0
@export var catch_up_delay: float = 1.0
@export var catch_up_spots: PackedVector3Array = PackedVector3Array()
@export var hunt_spots: PackedVector3Array = PackedVector3Array()
@export var den_from: PackedVector3Array = PackedVector3Array()
@export var den_to: PackedVector3Array = PackedVector3Array()
@export var ways: PackedVector3Array = PackedVector3Array()
@export var way_links: PackedInt32Array = PackedInt32Array()
@export var door_at: PackedVector3Array = PackedVector3Array()
@export var door_rooms: PackedInt32Array = PackedInt32Array()
@export var door_kind: PackedInt32Array = PackedInt32Array()
@export var door_axis: PackedInt32Array = PackedInt32Array()
@export var door_node: PackedInt32Array = PackedInt32Array()
@export var hunters: int = 2
@export var is_boss: bool = false
@export var advance_on: PackedStringArray = PackedStringArray()

var _active: bool = false
var _completed: bool = false
var _wave_indices: Array[int] = []
var _current_wave_pos: int = -1
var _between_wave_timer: float = 0.0
var _waiting_next_wave: bool = false
var _check_accum: float = 0.0
var _rearm_timer: float = 0.0
var _player: PlayerController = null
var _weapon_pedestal: PerkPickup = null
var _arsenal: Array[PerkPickup] = []
var _arsenal_cd: PackedFloat32Array = PackedFloat32Array()
var _foes: Array[KineticEnemy] = []
var _caught_up: bool = false
var _catch_up_t: float = 0.0
var _pedestal_type: int = -1
var _gate: ArenaBarrier = null
var _pedestal_cd: float = 0.0
var _hunt_wait: float = 0.0
var _hunt_last: int = -1
var _expose_wait: float = 0.0
var _lone: Dictionary = {}
var _pack: PackHunt = null
var _levers: Array[BunkerSwitch] = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_rebuild_shape()
	if not Engine.is_editor_hint():
		add_to_group(&"arena_triggers")
		add_to_group(&"wave_arenas")
		_map_ways()
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)
		_build_arsenal()
		if use_pickup_pedestal:
			for w in wave_weapon_types:
				if w >= 0 and w <= 8:
					_ensure_weapon_pedestal().perk_type = w
					break
			_ensure_weapon_pedestal().set_arena_locked_out(true)


func _rebuild_shape() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = trigger_size
	col.shape = bs
	col.position = Vector3(0.0, trigger_size.y * 0.5, 0.0)
	add_child(col)


func is_completed() -> bool:
	return _completed


func is_running() -> bool:
	return _active and not _completed


func has_inside(point: Vector3) -> bool:
	if not seals_arena or point.distance_to(global_position) > 280.0:
		return false
	if is_running():
		return true
	if not _completed:
		return false
	var gate := _find_gate()
	if gate == null:
		return false
	var way := gate.global_position - global_position
	way.y = 0.0
	way = way.normalized()
	return (point - global_position).dot(way) > -trigger_size.z and (point - gate.global_position).dot(way) < 1.0


func _find_gate() -> ArenaBarrier:
	if is_instance_valid(_gate):
		return _gate
	for n in get_tree().get_nodes_in_group(&"arena_barriers"):
		var b := n as ArenaBarrier
		if b != null and b.arena_id == arena_id:
			_gate = b
			return b
	return null


func get_tally() -> Vector2i:
	var left := 0
	for e in _foes:
		if is_instance_valid(e) and e.is_alive:
			left += 1
	return Vector2i(left, _foes.size())


func get_wave_now() -> int:
	return maxi(_current_wave_pos, 0) if _active else 0


func has_single_wave() -> bool:
	return _wave_indices.size() == 1


func _collect_foes() -> void:
	_foes.clear()
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.arena_id == arena_id and e.spawn_on_arena_enter and not e.is_minor_enemy():
			_foes.append(e)


func _update_run(delta: float) -> void:
	if _caught_up:
		return
	var here := to_local(_player.global_position).dot(run_axis)
	_catch_up_t = _catch_up_t + delta if here > run_end else maxf(0.0, _catch_up_t - delta)
	if _catch_up_t > catch_up_delay:
		_bring_stragglers()
		return
	for e in _foes:
		if not is_instance_valid(e) or not e.is_alive:
			continue
		var ahead := to_local(e._home_pos).dot(run_axis) - here
		if not e.is_spawned:
			if ahead < run_spawn_ahead and ahead > 8.0 - run_leave_behind:
				e.unstow(randf() * 0.25)
		elif ahead < -run_leave_behind:
			e.stow()


func _map_ways() -> void:
	if ways.is_empty():
		return
	var net := AStar3D.new()
	for i in ways.size():
		net.add_point(i, to_global(ways[i]))
	for i in range(0, way_links.size() - 1, 2):
		net.connect_points(way_links[i], way_links[i + 1])
	AlteredMind.nets[arena_id] = net


func get_pack() -> Array[KineticEnemy]:
	var out: Array[KineticEnemy] = []
	var wave := _wave_indices[_current_wave_pos] if _current_wave_pos >= 0 and _current_wave_pos < _wave_indices.size() else -1
	for e in _foes:
		if is_instance_valid(e) and e.is_alive and e.is_spawned and e.wave_index == wave:
			out.append(e)
	return out


func get_wave_size() -> int:
	var wave := _wave_indices[_current_wave_pos] if _current_wave_pos >= 0 and _current_wave_pos < _wave_indices.size() else -1
	return _foes.filter(func(e: KineticEnemy) -> bool: return is_instance_valid(e) and e.wave_index == wave).size()


func _expose_mimics(delta: float) -> bool:
	_expose_wait -= delta
	var foes := get_pack()
	if foes.is_empty() or not foes.all(func(e: KineticEnemy) -> bool: return e.enemy_type == KineticEnemy.EnemyType.MIMIC):
		return false
	if _expose_wait <= 0.0:
		_expose_wait = EXPOSE_STEP
		for e in foes:
			e.expose_mimic()
	return true


func _update_pack(delta: float) -> void:
	if _pack == null:
		_pack = PackHunt.new()
		_pack.setup(self, _player, AlteredMind.nets.get(arena_id) as AStar3D)
	_pack.tick(delta)


func _update_hunt(delta: float) -> void:
	_hunt_wait -= delta
	if _hunt_wait > 0.0 or _current_wave_pos < 0 or _current_wave_pos >= _wave_indices.size():
		return
	_hunt_wait = HUNT_STEP
	var left := _count_alive_in_wave(_wave_indices[_current_wave_pos])
	if left > HUNT_COUNT:
		_lone.clear()
		return
	var eye := _player.global_position + Vector3(0.0, 1.5, 0.0)
	var up := _foes.any(func(f: KineticEnemy) -> bool: return is_instance_valid(f) and f.is_alive and f.is_spawned and not f.is_asleep())
	for e in _foes:
		if not is_instance_valid(e) or not e.is_alive or not e.is_spawned or e.holds_ground() or e.wave_index != _wave_indices[_current_wave_pos]:
			continue
		var spot := e.get_aim_target_pos()
		var q := PhysicsRayQueryParameters3D.create(eye, spot, 1)
		var near := eye.distance_to(spot) < 48.0 and get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		var id := e.get_instance_id()
		if e.is_asleep() and up:
			_lone[id] = -HUNT_SEC
			continue
		_lone[id] = 0.0 if near else float(_lone.get(id, 0.0)) + HUNT_STEP
		if float(_lone[id]) < (HUNT_SEC if left > 2 else HUNT_SEC * 0.5) * (2.4 if _pack != null and e.is_walker() else 1.0):
			continue
		var goal := _get_hunt_spot()
		if goal < 0:
			continue
		_lone[id] = 0.0 if _pack == null else -HUNT_SEC * 2.5
		var lift := e._home_pos.y
		var to := to_global(hunt_spots[goal]) + Vector3(0.0, 1.0 if e._stands_on_ground() else _get_perch(e, to_global(hunt_spots[goal])), 0.0)
		if e._move_speed <= 0.0 and absf(lift - to.y) < 2.0 and e._home_pos.distance_to(to) < 12.0:
			continue
		e.relocate(to, 0.2)
		return


func _get_perch(e: KineticEnemy, at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.8, 0.0), at + Vector3(0.0, 5.0 + e._sprite_height_m, 0.0), 1)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 4.0
	return clampf((hit["position"] as Vector3).y - at.y - e._sprite_height_m - 0.5, 0.4, 4.0)


func _get_hunt_spot() -> int:
	var best := -1
	var score := INF
	var look := -_player.global_basis.z
	for i in hunt_spots.size():
		var way := to_global(hunt_spots[i]) - _player.global_position
		var gap := way.length()
		if gap < 15.0 or gap > 58.0 or i == _hunt_last:
			continue
		var s := absf(gap - 26.0) + absf(way.y) * 1.6 - way.normalized().dot(look) * 12.0
		if _pack != null:
			s = absf(_pack.get_walk(to_global(hunt_spots[i])) - 24.0) + absf(way.y) * 1.6
		if s < score:
			score = s
			best = i
	_hunt_last = best
	return best


func _bring_stragglers() -> void:
	_caught_up = true
	var count := 0
	for e in _foes:
		if not is_instance_valid(e) or not e.is_alive:
			continue
		if to_local(e._home_pos).dot(run_axis) > run_end or catch_up_spots.is_empty():
			e.unstow(0.1)
			continue
		var spot := catch_up_spots[count % catch_up_spots.size()] + Vector3(0.0, 0.0, 3.0 * float(count / catch_up_spots.size()))
		e.relocate(to_global(spot), 0.15 + 0.12 * float(count))
		count += 1
	if count > 0:
		_player.kinetic_event.emit("%d CAUGHT UP WITH YOU" % count, 0.0, 0.70, _player.global_position)
		KineticAudio.play_world_3d("enemy_charge", _player.global_position, -1.0, 0.66, 0.05, 32.0, 180.0, KineticAudio.BUS_WORLD)


func is_final_wave() -> bool:
	if not is_running() or _waiting_next_wave or _current_wave_pos != _wave_indices.size() - 1:
		return false
	return _wave_indices.size() > 1 or _count_alive_in_wave(_wave_indices[0]) * 2 <= _foes.size()


func stand_down_ambush() -> void:
	if seals_arena or not _active:
		return
	_active = false
	_completed = true
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.arena_id == arena_id:
			e.reset_enemy()


func reset_trigger() -> void:
	_active = false
	_completed = false
	_wave_indices.clear()
	_foes.clear()
	if _pack != null:
		_pack.forget()
	_caught_up = false
	_catch_up_t = 0.0
	_pedestal_type = -1
	_current_wave_pos = -1
	_between_wave_timer = 0.0
	_waiting_next_wave = false
	_check_accum = 0.0
	_rearm_timer = 0.0
	if _weapon_pedestal != null and is_instance_valid(_weapon_pedestal):
		_weapon_pedestal.set_arena_locked_out(true)
	_lock_arsenal()


func _collect_waves() -> Array[int]:
	var found: Array[int] = []
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or e.arena_id != arena_id or not e.spawn_on_arena_enter:
			continue
		if not found.has(e.wave_index):
			found.append(e.wave_index)
	found.sort()
	return found


func _count_alive_in_wave(wave_val: int) -> int:
	var rem := 0
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or e.arena_id != arena_id or not e.is_alive or e.is_minor_enemy():
			continue
		if e.wave_index == wave_val:
			rem += 1
	return rem


func _pop_arena_mites() -> void:
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.arena_id == arena_id and e.is_alive and e.is_minor_enemy():
			e._die_mite_pop()


func _ensure_weapon_pedestal() -> PerkPickup:
	if _weapon_pedestal != null and is_instance_valid(_weapon_pedestal):
		return _weapon_pedestal
	var p := PERK_PICKUP_SCRIPT.new() as PerkPickup
	p.name = "%s_WeaponPedestal" % arena_id
	p.respawn_time = 9999.0
	p.draw_on_pickup = true
	p.pickup_scale = 1.15
	p.catch_size = pickup_pedestal_catch
	p.position = pickup_pedestal_offset
	add_child(p)
	_weapon_pedestal = p
	return _weapon_pedestal


func _show_pedestal_for_weapon(w_type: int) -> void:
	var ped := _ensure_weapon_pedestal()
	if ped.perk_type != w_type:
		ped.perk_type = w_type
	ped.reset_pickup()
	_pedestal_cd = PEDESTAL_RESTOCK_SEC


func _player_has_loaded_gun(w_type: int) -> bool:
	for slot in _player.perks:
		if int(slot["type"]) == w_type and (int(slot.get("ammo", 0)) > 0 or int(slot.get("reloads_left", 0)) > 0):
			return true
	return false


func _lock_arsenal() -> void:
	for p in _arsenal:
		if is_instance_valid(p):
			p.set_arena_locked_out(true)
	_arsenal_cd.fill(0.0)


func _build_arsenal() -> void:
	if not _arsenal.is_empty():
		return
	for i in mini(arsenal_types.size(), arsenal_offsets.size()):
		var p := PERK_PICKUP_SCRIPT.new() as PerkPickup
		p.name = "%s_Arsenal%d" % [arena_id, i]
		p.perk_type = arsenal_types[i]
		p.respawn_time = 9999.0
		p.draw_on_pickup = true
		p.pickup_scale = 1.15
		p.position = arsenal_offsets[i]
		add_child(p)
		p.set_arena_locked_out(true)
		_arsenal.append(p)
		_arsenal_cd.append(0.0)


func _update_arsenal(delta: float) -> void:
	for i in _arsenal.size():
		var p := _arsenal[i]
		var due := i >= arsenal_from_wave.size() or arsenal_from_wave[i] <= _current_wave_pos
		if not due or p._available:
			continue
		if p._locked_out:
			p.reset_pickup()
			_arsenal_cd[i] = arsenal_restock_sec
			continue
		_arsenal_cd[i] = arsenal_restock_sec if _player_has_loaded_gun(p.perk_type) else _arsenal_cd[i] - delta
		p.show_restock(1.0 - _arsenal_cd[i] / maxf(arsenal_restock_sec, 0.1))
		if _arsenal_cd[i] <= 0.0:
			p.reset_pickup()
			_arsenal_cd[i] = arsenal_restock_sec


func _update_pedestal(delta: float) -> void:
	if _pedestal_type < 0:
		return
	var ped := _ensure_weapon_pedestal()
	if ped._available:
		return
	if _player_has_loaded_gun(_pedestal_type):
		_pedestal_cd = PEDESTAL_RESTOCK_SEC
	elif _player.global_position.distance_to(ped.global_position) > 4.5:
		_pedestal_cd = 0.0
	else:
		_pedestal_cd -= delta
	ped.show_restock(1.0 - _pedestal_cd / PEDESTAL_RESTOCK_SEC)
	if _pedestal_cd <= 0.0:
		_show_pedestal_for_weapon(_pedestal_type)


func _equip_wave_weapon(pos_idx: int) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if pos_idx < 0 or pos_idx >= wave_weapon_types.size():
		return
	var w_type := int(wave_weapon_types[pos_idx])
	if w_type < 0 or w_type > 8:
		return
	_rearm_timer = 0.0
	if use_pickup_pedestal:
		_pedestal_type = w_type
		_show_pedestal_for_weapon(w_type)
		return
	if not _player_has_loaded_gun(w_type):
		_player.equip_arena_weapon(w_type)


func _spawn_wave_at(pos_idx: int) -> void:
	if pos_idx < 0 or pos_idx >= _wave_indices.size():
		return
	_current_wave_pos = pos_idx
	if _pack != null:
		_pack.forget()
	var w_val := _wave_indices[pos_idx]
	if not run_mode:
		get_tree().call_group(&"kinetic_enemies", &"activate_arena_wave", arena_id, w_val)
	_equip_wave_weapon(pos_idx)
	var total_w := _wave_indices.size()
	if seals_arena and not is_boss and _player != null and is_instance_valid(_player):
		var label_txt := ("%s - WAVE %d/%d" % [arena_title, pos_idx + 1, total_w]) if total_w > 1 else (arena_title + (" - CLEAR IT ON THE RUN" if run_mode else " - ONE WAVE"))
		_player.kinetic_event.emit(label_txt, 0.0, 0.85, global_position)
	_try_fire_wave_hint(pos_idx)


func _try_fire_wave_hint(pos_idx: int) -> void:
	if pos_idx < 0 or pos_idx >= wave_hint_titles.size():
		return
	var title := wave_hint_titles[pos_idx].strip_edges()
	if title.is_empty():
		return
	var body := wave_hint_bodies[pos_idx] if pos_idx < wave_hint_bodies.size() else ""
	var act := wave_hint_actions[pos_idx] if pos_idx < wave_hint_actions.size() else ""
	var directors := get_tree().get_nodes_in_group(&"tutorial_director")
	for d in directors:
		if d != null and d.has_method(&"show_slowmo_prompt"):
			d.call(&"show_slowmo_prompt", "%s_wave_%d" % [arena_id, pos_idx], title, body, act, "", wave_hint_slowmo_sec, 0.08, false)
			break


func _on_body_entered(body: Node3D) -> void:
	if _active or _completed:
		return
	var player := body as PlayerController
	if player == null:
		return
	_player = player
	_wave_indices = _collect_waves()
	_collect_foes()
	_active = true
	if seals_arena:
		get_tree().call_group(&"wave_arenas", &"stand_down_ambush")
	if _wave_indices.is_empty():
		_completed = true
		_active = false
		get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)
		return
	_spawn_wave_at(0)


func _is_lever_on() -> bool:
	if _levers.is_empty():
		for channel in advance_on:
			_levers.append(BunkerSwitch.find(get_tree(), channel)[0])
	return _levers[mini(_current_wave_pos, _levers.size() - 1)].is_on()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _active or _completed:
		return
	if _player != null and is_instance_valid(_player):
		_update_arsenal(delta)
		if run_mode and not _player.is_dead:
			_update_run(delta)
	if _waiting_next_wave:
		_between_wave_timer -= delta
		if _between_wave_timer <= 0.0:
			_waiting_next_wave = false
			_spawn_wave_at(_current_wave_pos + 1)
		return
	if _player != null and is_instance_valid(_player) and _current_wave_pos >= 0 and _current_wave_pos < wave_weapon_types.size():
		var w_type := int(wave_weapon_types[_current_wave_pos])
		if w_type >= 0:
			if use_pickup_pedestal:
				_update_pedestal(delta)
			elif _player.perks.is_empty():
				_rearm_timer += delta
				if _rearm_timer >= 1.5:
					_equip_wave_weapon(_current_wave_pos)
			else:
				_rearm_timer = 0.0
	var bare := _player != null and is_instance_valid(_player) and not _player.is_dead and _expose_mimics(delta)
	if not bare and not den_from.is_empty() and _player != null and is_instance_valid(_player) and not _player.is_dead:
		_update_pack(delta)
	if not hunt_spots.is_empty() and _player != null and is_instance_valid(_player) and not _player.is_dead:
		_update_hunt(delta)
	_check_accum += delta
	if _check_accum < 0.18:
		return
	_check_accum = 0.0
	if _current_wave_pos < 0 or _current_wave_pos >= _wave_indices.size():
		return
	var cur_w := _wave_indices[_current_wave_pos]
	if not advance_on.is_empty():
		if not _is_lever_on():
			return
	elif _count_alive_in_wave(cur_w) > 0:
		return
	_pop_arena_mites()
	if _current_wave_pos + 1 < _wave_indices.size():
		_waiting_next_wave = true
		_between_wave_timer = maxf(wave_delay, 0.35) if advance_on.is_empty() else LEVER_SEC
		KineticAudio.play_world_3d("enemy_charge", global_position + Vector3(0.0, 2.5, 0.0), -2.5, 0.72, 0.05, 32.0, 180.0, KineticAudio.BUS_WORLD)
		if advance_on.is_empty() and _player != null and is_instance_valid(_player):
			_player.kinetic_event.emit("WAVE %d CLEARED - NEXT WAVE INCOMING" % (_current_wave_pos + 1), 0.0, 0.65, _player.global_position)
	else:
		_completed = true
		_active = false
		if _weapon_pedestal != null and is_instance_valid(_weapon_pedestal):
			_weapon_pedestal.set_arena_locked_out(true)
		_lock_arsenal()
		get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)
