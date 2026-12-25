@tool
class_name WaveArena
extends Area3D


const PERK_PICKUP_SCRIPT: Script = preload("res://scripts/perk_pickup.gd")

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
@export var seals_arena: bool = true
@export var arsenal_types: PackedInt32Array = PackedInt32Array()
@export var arsenal_offsets: PackedVector3Array = PackedVector3Array()
@export var arsenal_from_wave: PackedInt32Array = PackedInt32Array()
@export var arsenal_restock_sec: float = 5.0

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


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_rebuild_shape()
	if not Engine.is_editor_hint():
		add_to_group(&"arena_triggers")
		add_to_group(&"wave_arenas")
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
	p.replace_existing_perks = true
	p.draw_on_pickup = true
	p.pickup_scale = 1.15
	p.position = pickup_pedestal_offset
	add_child(p)
	_weapon_pedestal = p
	return _weapon_pedestal


func _show_pedestal_for_weapon(w_type: int) -> void:
	var ped := _ensure_weapon_pedestal()
	if ped.perk_type != w_type:
		ped.perk_type = w_type
	ped.reset_pickup()


func _player_needs_weapon_rearm() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	if _player.perks.is_empty():
		return true
	for slot in _player.perks:
		if int(slot.get("ammo", 0)) > 0 or int(slot.get("reloads_left", 0)) > 0:
			return false
	return true


func _player_has_loaded_gun(w_type: int) -> bool:
	for slot in _player.perks:
		if int(slot["type"]) == w_type and (int(slot.get("ammo", 0)) > 0 or int(slot.get("reloads_left", 0)) > 0):
			return true
	return false


func _try_offer_weapon(w_type: int) -> void:
	if _player_has_loaded_gun(w_type):
		return
	var on_pedestal := _player.global_position.distance_to(_ensure_weapon_pedestal().global_position) < 4.5
	if on_pedestal and not _player_needs_weapon_rearm():
		return
	_show_pedestal_for_weapon(w_type)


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
		if _player_has_loaded_gun(p.perk_type):
			_arsenal_cd[i] = arsenal_restock_sec
			continue
		_arsenal_cd[i] -= delta
		if _arsenal_cd[i] <= 0.0:
			p.reset_pickup()


func _equip_wave_weapon(pos_idx: int) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if pos_idx < 0 or pos_idx >= wave_weapon_types.size():
		return
	var w_type := int(wave_weapon_types[pos_idx])
	if w_type < 0 or w_type > 8:
		return
	if use_pickup_pedestal:
		_ensure_weapon_pedestal().set_arena_locked_out(true)
		_try_offer_weapon(w_type)
		_rearm_timer = 0.0
		return
	_player.equip_arena_weapon(w_type)
	_rearm_timer = 0.0


func _spawn_wave_at(pos_idx: int) -> void:
	if pos_idx < 0 or pos_idx >= _wave_indices.size():
		return
	_current_wave_pos = pos_idx
	var w_val := _wave_indices[pos_idx]
	get_tree().call_group(&"kinetic_enemies", &"activate_arena_wave", arena_id, w_val)
	_equip_wave_weapon(pos_idx)
	var total_w := _wave_indices.size()
	if seals_arena and _player != null and is_instance_valid(_player):
		var label_txt := ("%s - WAVE %d/%d" % [arena_title, pos_idx + 1, total_w]) if total_w > 1 else ("ARENA SEALED - " + arena_title)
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
	_active = true
	if seals_arena:
		get_tree().call_group(&"wave_arenas", &"stand_down_ambush")
		get_tree().call_group(&"arena_barriers", &"activate_arena_containment", arena_id)
	if _wave_indices.is_empty():
		_completed = true
		_active = false
		get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)
		return
	_spawn_wave_at(0)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _active or _completed:
		return
	if _player != null and is_instance_valid(_player):
		_update_arsenal(delta)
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
				if _weapon_pedestal == null or not is_instance_valid(_weapon_pedestal) or not _weapon_pedestal._available:
					_try_offer_weapon(w_type)
			elif _player.perks.is_empty():
				_rearm_timer += delta
				if _rearm_timer >= 1.5:
					_equip_wave_weapon(_current_wave_pos)
			else:
				_rearm_timer = 0.0
	_check_accum += delta
	if _check_accum < 0.18:
		return
	_check_accum = 0.0
	if _current_wave_pos < 0 or _current_wave_pos >= _wave_indices.size():
		return
	var cur_w := _wave_indices[_current_wave_pos]
	if _count_alive_in_wave(cur_w) > 0:
		return
	_pop_arena_mites()
	if _current_wave_pos + 1 < _wave_indices.size():
		_waiting_next_wave = true
		_between_wave_timer = maxf(wave_delay, 0.35)
		KineticAudio.play_world_3d("enemy_charge", global_position + Vector3(0.0, 2.5, 0.0), -2.5, 0.72, 0.05, 32.0, 180.0, KineticAudio.BUS_WORLD)
		if _player != null and is_instance_valid(_player):
			_player.kinetic_event.emit("WAVE %d CLEARED - NEXT WAVE INCOMING" % (_current_wave_pos + 1), 0.0, 0.65, _player.global_position)
	else:
		_completed = true
		_active = false
		if _weapon_pedestal != null and is_instance_valid(_weapon_pedestal):
			_weapon_pedestal.set_arena_locked_out(true)
		_lock_arsenal()
		get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)
