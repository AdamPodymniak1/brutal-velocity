@tool
class_name MimicTease
extends Node3D


enum Step { WAIT, WAKE, RUN, GONE }

const WAKE_SEC := 0.75
const PACE := 12.5

@export var look: String = "fridge"
@export var path: PackedVector3Array = PackedVector3Array()
@export var wake_at: float = 13.0

var _body: MimicBody
var _player: PlayerController
var _step: Step = Step.WAIT
var _t: float = 0.0
var _leg: int = 0
var _rattle: float = 1.4
var _rattle_t: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_body = MimicBody.new()
	add_child(_body)
	_body.setup(look)
	_body.hidden = true


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _step == Step.GONE:
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	var eye := _player.camera.global_position
	var off := eye - _body.global_position
	_t += delta
	_body.shake = 0.0
	match _step:
		Step.WAIT:
			_wait(delta, off)
		Step.WAKE:
			_body.hidden = false
			_body.open = 1.0 if _t > 0.12 else 0.0
			_body.shake = 1.0
			_body.hop = sin(minf(_t / 0.4, 1.0) * PI) * 0.6
			if _t > WAKE_SEC:
				_step = Step.RUN
				_t = 0.0
		Step.RUN:
			_run(delta)
	if _step == Step.GONE:
		return
	_body.update(delta, atan2(-off.x, -off.z), _get_way() * PACE if _step == Step.RUN else Vector3.ZERO)


func _wait(delta: float, off: Vector3) -> void:
	_rattle -= delta
	_rattle_t = maxf(0.0, _rattle_t - delta)
	if off.length() < 32.0 and _rattle <= 0.0:
		_rattle = 1.5
		_rattle_t = 0.25
		KineticAudio.play_world_3d("mimic_rattle_01", _body.global_position + Vector3.UP, -5.0, 1.0, 0.05, 6.0, 40.0, KineticAudio.BUS_WORLD)
	_body.shake = 1.0 if _rattle_t > 0.0 else 0.0
	if off.length() < wake_at and absf(off.y) < 4.0:
		_step = Step.WAKE
		_t = 0.0
		KineticAudio.play_world_3d("mimic_wake", _body.global_position + Vector3.UP, 1.0, 1.0, 0.03, 9.0, 80.0, KineticAudio.BUS_WORLD)
		_player._shake_trauma = minf(1.0, _player._shake_trauma + 0.28)


func _get_way() -> Vector3:
	return (to_global(path[_leg]) - _body.global_position).normalized() if _leg < path.size() else Vector3.ZERO


func _run(delta: float) -> void:
	_body.open = 0.2 + 0.15 * absf(sin(_t * 8.0))
	_body.hop = 0.12 * absf(sin(_t * 15.0))
	_body.tilt = 0.16
	if _leg >= path.size():
		_step = Step.GONE
		_body.legs.rest()
		_body.queue_free()
		return
	_body.global_position = _body.global_position.move_toward(to_global(path[_leg]), PACE * delta)
	if _body.global_position.distance_to(to_global(path[_leg])) < 0.1:
		_leg += 1
