class_name WoundPlug
extends FleshWall


const PULSE_SEC := 1.05
const SEEN_FROM := 330.0
const CARRY := Vector3(-23.0, -1.5, -11.0)
const CARRY_REACH := 16.0
const BLAST_NEEDED := 60.0

var _visitor: PlayerController
var _t: float = 0.0


func take_hit(amount: float, at: Vector3, dir: Vector3) -> bool:
	if not _solid or amount < BLAST_NEEDED or _is_near():
		return false
	shatter(at, dir)
	return true


func shatter(from: Vector3, dir: Vector3, spd: float = 24.0) -> Vector3:
	var hit := super(from, dir, spd)
	var out := global_basis.z
	for k in 4:
		GoreFx.of(self).burst(global_position + Vector3(0.0, randf_range(-7.0, 7.0), randf_range(-8.0, 8.0)), (out + Vector3(0.0, randf_range(-0.4, 0.5), randf_range(-0.5, 0.5))).normalized(), 1.6)
	if _is_near():
		_swallow.call_deferred()
	return hit


func _is_near() -> bool:
	return _visitor != null and is_instance_valid(_visitor) and _visitor.global_position.distance_to(global_position) < CARRY_REACH


func _swallow() -> void:
	if _visitor.is_dead:
		return
	_visitor.velocity = CARRY
	_visitor._recent_horiz_vel = Vector3(CARRY.x, 0.0, CARRY.z)
	_visitor._recent_horiz_timer = 0.2


func _process(delta: float) -> void:
	super(delta)
	if _visitor == null or not is_instance_valid(_visitor):
		_visitor = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	_t += delta
	if not _solid or _t < PULSE_SEC:
		return
	_t = 0.0
	if _visitor.is_dead or _visitor.global_position.distance_to(global_position) > SEEN_FROM:
		return
	var out := global_basis.z
	GoreFx.of(self).burst(global_position + out * 1.5 + Vector3(0.0, randf_range(-5.0, 4.0), randf_range(-6.0, 6.0)), (out + Vector3(0.0, randf_range(0.0, 0.5), randf_range(-0.3, 0.3))).normalized(), 1.8)
