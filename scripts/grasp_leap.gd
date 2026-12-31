@tool
class_name GraspLeap
extends GraspPiece


@export var hops: PackedVector3Array = PackedVector3Array()
@export var hop_sec: float = 0.62
@export var rest_sec: float = 0.16
@export var arc: float = 5.0
@export var smash: float = 6.5

var _done: bool = false
var _was: int = -1
var _start: Vector3 = Vector3.ZERO


func reset_set_piece() -> void:
	super.reset_set_piece()
	_done = false
	_was = -1


func _physics_process(delta: float) -> void:
	if _done or not _find_player():
		return
	var at := _get_offset()
	var chase := GraspChase.of(self)
	if _t < 0.0:
		if not (_is_due(at, lead_sec, 16.0, 16.0) or at.z <= 0.0 and at.z > -4.0 and absf(at.x) < 16.0 and absf(at.y) < 16.0):
			return
		_t = 0.0
		_was = -1
		if chase == null or not chase.awake or not chase.lend(self):
			_smash_all()
			_done = true
			return
		_start = to_local(chase.body.center) if chase.body.visible else hops[0]
		chase.body.visible = true
		chase.body.ahead = Callable()
		chase.body.grip_far = 9.0
		chase.body.wide = 1.12
		chase.body.squash = 1.0
		_sound("grasp_open", _start, 0.0, 1.3)
	_t += delta
	var whole := hop_sec + rest_sec
	var n := int(_t / whole)
	if n >= hops.size() - 1:
		_done = true
		if chase != null and chase.has_lent(self):
			chase.body.grip_far = 16.0
			chase.give_back(15.0)
		return
	var f := clampf((_t - float(n) * whole) / hop_sec, 0.0, 1.0)
	var spot := (_start if n == 0 else hops[n]).lerp(hops[n + 1], f) + Vector3.UP * sin(f * PI) * arc
	if chase != null and chase.has_lent(self):
		var was := chase.body.center
		chase.body.center = to_global(spot)
		var way := chase.body.center - was
		if way.length_squared() > 0.0004:
			chase.body.forward = way.normalized()
		chase.hush_to(chase.body.center)
	if f >= 1.0 and _was < n:
		_was = n
		_land(n + 1)


func _land(k: int) -> void:
	_break_noise(hops[k], true)
	_shake(hops[k], 0.8)
	_player._spawn_dust_burst(to_global(hops[k]), Vector3.UP, 16, 1.8)
	_smash_near(to_global(hops[k]))


func _smash_near(at: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"grasp_decks"):
		var deck := n as GraspDeck
		if deck.only_struck and deck.global_position.distance_to(at) < smash:
			deck.take_down(true)


func _smash_all() -> void:
	for p in hops:
		_smash_near(to_global(p))
