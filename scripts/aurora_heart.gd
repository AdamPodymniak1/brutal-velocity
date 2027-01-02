class_name AuroraHeart
extends KineticEnemy


var boss: AuroraBoss = null
var share: float = 0.7


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	top_level = true
	is_alive = true
	is_spawned = false
	add_to_group(&"kinetic_enemies")


func _physics_process(_delta: float) -> void:
	pass


func is_minor_enemy() -> bool:
	return true


func wants_marker() -> bool:
	return false


func get_aim_target_pos() -> Vector3:
	return global_position


func can_be_towed() -> bool:
	return false


func holds_ground() -> bool:
	return true


func is_walker() -> bool:
	return false


func get_bulk() -> float:
	return 5.0


func reset_enemy() -> void:
	is_spawned = false


func stow() -> void:
	pass


func unstow(_delay_sec: float = 0.0) -> void:
	pass


func relocate(_pos: Vector3, _delay_sec: float) -> void:
	pass


func activate_arena_wave(_aid: String, _target_wave: int) -> void:
	pass


func trigger_spawn_effect(_delay_sec: float = 0.0) -> void:
	pass


func drown() -> void:
	pass


func drag_by(_step: Vector3) -> void:
	pass


func shove(_push: Vector3, _top: float = 34.0, _moves_shielded: bool = false) -> void:
	pass


func kick_away(throw: Vector3, _force: float) -> void:
	take_damage(AuroraBoss.KICK, global_position, throw * 0.4)


func take_damage(amount: float, hit_pos: Vector3, knockback: Vector3 = Vector3.ZERO, _heft: float = 1.0) -> bool:
	if boss == null or not is_spawned:
		return false
	return boss.take_part(get_instance_id(), amount * share, hit_pos, knockback)
