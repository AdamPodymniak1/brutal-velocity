@tool
class_name RocketHunt
extends WaveArena


const CALL_SEC := 0.7
const SCARED_AT := 21.0
const KEPT := 3
const GONE_AFTER := 26.0

@export var block_at: PackedFloat32Array = PackedFloat32Array()
@export var trail: PackedVector3Array = PackedVector3Array()
@export var trail_step: PackedInt32Array = PackedInt32Array()
@export var trail_bug: PackedInt32Array = PackedInt32Array()
@export var resume_z: float = -99999.0
@export var end_z: float = -99999.0

var _stage: int = -1
var _stage_t: float = 0.0
var _called: bool = true
var _bugs: Array[KineticEnemy] = []
var _scared: Array[bool] = [false, false]
var _at: Array[int] = [0, 0]
var _last: int = 0


func has_inside(point: Vector3) -> bool:
	return is_running() or super(point)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _active or _completed or resume_z < -90000.0:
		return
	var p := get_tree().root.find_child("Player", true, false) as PlayerController if _player == null else _player
	if p == null or p.is_dead or p.console_open:
		return
	var at := to_local(p.global_position)
	if at.z < resume_z and at.z > end_z and absf(at.x) < 30.0 and absf(at.y) < 40.0:
		_on_body_entered(p)


func get_progress() -> float:
	return clampf(float(_stage) / maxf(block_at.size() - 1, 1.0), 0.0, 1.0)


func _get_mind(k: int) -> FugitiveMind:
	return _bugs[k]._mind as FugitiveMind if k < _bugs.size() and is_instance_valid(_bugs[k]) and _bugs[k].is_alive else null


func _get_leg(bug: int, step: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in trail.size():
		if trail_bug[i] == bug and trail_step[i] == step:
			out.append(to_global(trail[i]))
	return out


func _stage_of(z: float) -> int:
	var k := 0
	for i in range(1, block_at.size()):
		if z < block_at[i]:
			k = i
	return k


func reset_trigger() -> void:
	super()
	_stage = -1
	_stage_t = 0.0
	_called = true
	_bugs.clear()
	_scared = [false, false]
	_at = [0, 0]


func spook(e: KineticEnemy) -> void:
	var k := _bugs.find(e)
	if k >= 0:
		_scared[k] = true


func _start() -> void:
	_last = 0
	for step in trail_step:
		_last = maxi(_last, step)
	for e in _foes:
		if e.enemy_type == KineticEnemy.EnemyType.RUNNER:
			_bugs.append(e)
			e.unstow(0.05 + 0.2 * _bugs.size())
		elif e.enemy_type == KineticEnemy.EnemyType.AEGIS_PYLON:
			e.unstow(0.05)
	for k in _bugs.size():
		var mind := _get_mind(k)
		mind.hunt = self
		mind.stand(_bugs[k]._home_pos - Vector3(0.0, 1.0, 0.0))
		_move_up(k, mind)
		mind.need_body()
	_enter(0)


func _move_up(k: int, mind: FugitiveMind) -> void:
	var here := to_local(_player.global_position).z
	if here > resume_z:
		return
	while _at[k] < _last:
		_at[k] += 1
		var leg := _get_leg(k, _at[k])
		if leg.is_empty():
			continue
		var spot := leg[leg.size() - 1]
		_bugs[k].global_position = spot + Vector3.UP
		mind.stand(spot)
		if to_local(spot).z < here - 30.0:
			return


func _guard() -> void:
	for p in _foes:
		if not is_instance_valid(p) or p.enemy_type != KineticEnemy.EnemyType.AEGIS_PYLON or not p.is_alive or not p._links_made:
			continue
		for bug in _bugs:
			if not is_instance_valid(bug) or not bug.is_alive or bug.is_shielded() and p._shielded_allies.has(bug):
				continue
			p._shielded_allies.erase(bug)
			if p._shielded_allies.size() >= KineticEnemy.SHIELD_LINKS:
				var spare: KineticEnemy = p._shielded_allies.pop_back()
				if is_instance_valid(spare):
					spare.clear_shield_from(p)
			p._shielded_allies.push_front(bug)
			bug.set_shielded_by(p)
		return


func _enter(stage: int) -> void:
	_stage = stage
	_stage_t = 0.0
	_called = false
	if stage == block_at.size() - 1:
		_bring_back()


func _run_away() -> void:
	var here := _player.global_position
	for k in _bugs.size():
		var mind := _get_mind(k)
		if mind == null or mind.is_fleeing() or _at[k] >= _last:
			continue
		var at := _bugs[k].global_position
		if not _scared[k] and here.distance_to(at) > SCARED_AT and here.z > at.z + 6.0:
			continue
		_scared[k] = false
		_at[k] += 1
		var leg := _get_leg(k, _at[k])
		if not leg.is_empty():
			mind.flee(leg)


func _call_wave() -> void:
	_called = true
	for k in _bugs.size():
		var mind := _get_mind(k)
		if mind != null:
			mind.call_out()
	var order := 0
	for e in _foes:
		if is_instance_valid(e) and e.is_alive and not _bugs.has(e) and _stage_of(to_local(e._start_pos).z) == _stage:
			e.unstow(0.1 + 0.16 * order)
			order += 1
	_player.kinetic_event.emit("THEY CALLED FOR HELP" if _stage < block_at.size() - 1 else "NOWHERE LEFT TO RUN", 0.0, 0.7, _player.global_position)


func _bring_back() -> void:
	var count := 0
	for e in _foes:
		if not is_instance_valid(e) or not e.is_alive or _bugs.has(e) or _stage_of(to_local(e._start_pos).z) >= _stage:
			continue
		if count < mini(KEPT, catch_up_spots.size()) and not e.holds_ground() and e.enemy_type != KineticEnemy.EnemyType.MIMIC:
			e.relocate(to_global(catch_up_spots[count]), 4.0 + 1.2 * count)
			count += 1
		else:
			_lose(e)


func _lose(e: KineticEnemy) -> void:
	e.stow()
	e.is_alive = false
	e.collision_layer = 0


func _update_run(delta: float) -> void:
	if _stage < 0:
		_start()
	var z := to_local(_player.global_position).z
	while _stage + 1 < block_at.size() and z < block_at[_stage + 1]:
		_enter(_stage + 1)
	_stage_t += delta
	if not _called and _stage_t > CALL_SEC:
		_call_wave()
	_guard()
	_run_away()
	if _stage >= block_at.size() - 1:
		for k in _bugs.size():
			var mind := _get_mind(k)
			if mind != null and _at[k] >= _last and not mind.is_fleeing():
				mind.cornered = true
		return
	for e in _foes:
		if is_instance_valid(e) and e.is_alive and e.is_spawned and not _bugs.has(e) and _stage_of(to_local(e._start_pos).z) < _stage and e.global_position.distance_to(_player.global_position) > GONE_AFTER:
			e.stow()
