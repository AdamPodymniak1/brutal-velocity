class_name BugPart
extends SinewKnot


var bug: KineticEnemy = null
var mind: AlteredMind = null


func take_damage(amount: float, hit_pos: Vector3, knockback: Vector3 = Vector3.ZERO, heft: float = 1.0) -> bool:
	if bug == null or not is_spawned or not bug.is_alive:
		return false
	return bug.take_damage(amount * share, hit_pos, knockback * 0.5, heft)


func kick_away(throw: Vector3, force: float) -> void:
	if bug != null:
		bug.kick_away(throw, force)


func get_archetype_color() -> Color:
	return bug.get_archetype_color() if bug != null else Color.WHITE


func get_short_danger_name() -> String:
	return bug.get_short_danger_name() if bug != null else ""
