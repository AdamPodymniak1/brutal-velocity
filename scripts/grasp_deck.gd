@tool
class_name GraspDeck
extends GraspPiece


enum State { WHOLE, HELD, FALLING, GONE }

const FALL := 34.0
const TRIM: Material = preload("res://materials/slide_hazard.tres")

@export var size: Vector3 = Vector3(6.0, 0.8, 10.0)
@export var skin: Material
@export var row: int = -1
@export var hold_sec: float = 0.62
@export var flush: bool = false
@export var only_struck: bool = false
@export var pit: float = 26.0

var _state: int = State.WHOLE
var _deck: StaticBody3D
var _arms: GraspArms
var _rubble: GraspRubble
var _drop: float = 0.0
var _fast: float = 0.0


func _build() -> void:
	_deck = _add_wall(size, Vector3(0.0, -size.y * 0.5, 0.0), skin)
	_deck.remove_from_group(&"hollow")
	if not flush:
		for s: float in [-1.0, 1.0]:
			_add_box(Vector3(size.x + 0.1, 0.42, 0.2), Vector3(0.0, size.y * 0.5 - 0.25, s * (size.z * 0.5 - 0.05)), TRIM, _deck)
	if Engine.is_editor_hint():
		return
	add_to_group(&"grasp_decks")
	_arms = GraspArms.new()
	add_child(_arms)
	_arms.setup(4, 0)
	_arms.set_clear(0.8)
	_arms.visible = false
	_rubble = GraspRubble.new()
	add_child(_rubble)
	_rubble.setup(22, CHUNK, 0.8)


func reset_set_piece() -> void:
	super.reset_set_piece()
	_state = State.WHOLE
	_deck.position = Vector3(0.0, -size.y * 0.5, 0.0)
	_deck.rotation = Vector3.ZERO
	_show_wall(_deck, true)
	_arms.visible = false
	_rubble.hush()


func is_whole() -> bool:
	return _state == State.WHOLE


func _is_mine(at: Vector3) -> bool:
	if row < 0:
		return true
	for n in get_tree().get_nodes_in_group(&"grasp_decks"):
		var deck := n as GraspDeck
		if deck == self or deck.row != row:
			continue
		if deck._state != State.WHOLE or absf(deck._get_offset().x) < absf(at.x):
			return false
	return true


func take_down(quick: bool = false) -> void:
	if _state != State.WHOLE:
		return
	_state = State.HELD
	_t = hold_sec if quick else 0.0
	_arms.visible = not quick
	for i in 4:
		_arms.girth[i] = 0.19
		_arms.palm[i] = 2.3
		_arms.pose[i] = i % 2
	if not quick:
		_sound("grasp_lunge", Vector3.ZERO, 1.0, 0.94)
		_sound("struct_screech_01", Vector3.ZERO, -7.0, 1.25)


func _pose_arms() -> void:
	var f := smoothstep(0.0, 0.17, _t)
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var z := (0.5 if i < 2 else -0.28) * size.z * 0.8
		var tip := Vector3(s * (size.x * 0.5 - 0.7), size.y * 0.5 + 0.08, z * 0.9)
		var root := Vector3(s * (size.x * 0.5 + 1.6), -13.0, z)
		var hold := _deck.global_transform * tip
		_arms.root[i] = to_global(root) + Vector3.DOWN * _drop * 0.9
		_arms.tip[i] = (_deck.global_transform * Vector3(s * (size.x * 0.5 + 1.5), -4.0, z)).lerp(hold, f)
		_arms.length[i] = 14.6
		_arms.pole[i] = global_basis * Vector3(s, 0.6, 0.0)
		_arms.lay[i] = global_basis * Vector3(-s, 0.0, 0.0) if f >= 1.0 else Vector3.ZERO
	_arms.refresh(global_position)


func _physics_process(delta: float) -> void:
	if not _find_player():
		return
	match _state:
		State.WHOLE:
			if only_struck:
				return
			var at := _get_offset()
			var front := at - Vector3(0.0, 0.0, size.z * 0.5)
			if _is_due(front, lead_sec, 19.0, 16.0) and _is_mine(at):
				take_down()
		State.HELD:
			_t += delta
			_deck.position = Vector3(sin(_t * 70.0) * 0.05, -size.y * 0.5 - 0.10 * smoothstep(0.17, hold_sec, _t), 0.0)
			_deck.rotation.x = sin(_t * 47.0) * 0.006
			_pose_arms()
			if _t >= hold_sec:
				_state = State.FALLING
				_drop = 0.0
				_fast = 3.0
				(_deck.get_child(0) as CollisionShape3D).set_deferred(&"disabled", true)
				_rubble.burst(global_position, Vector3(size.x, 0.4, size.z), Vector3(0.0, 2.0, 0.0), global_position.y - pit)
				_break_noise(Vector3.ZERO, true)
				_shake(Vector3.ZERO, 0.5)
		State.FALLING:
			_fast += FALL * delta
			_drop += _fast * delta
			_deck.position.y = -size.y * 0.5 - _drop
			_deck.rotation += Vector3(0.35, 0.0, 0.18) * delta
			if _arms.visible:
				_pose_arms()
			if _drop > pit:
				_state = State.GONE
				_deck.visible = false
				_arms.visible = false
