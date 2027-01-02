@tool
class_name SpikeGift
extends HookGift


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		add_to_group(&"spike_gifts")


func _get_art() -> String:
	return "res://assets/sprites/items/spikes/"


func _add_box(_size: Vector3, _pos: Vector3, _mat: Material) -> void:
	pass


func _sfx(key: String, vol: float, pitch: float) -> void:
	if not key.begins_with("mech_latch"):
		super(key, vol, pitch)
		return
	super("grip_on", -3.0, pitch)
	_player._cam_land_vel -= 1.2


func _give() -> void:
	_player.set_ability_unlocked(GameSettings.UPGRADE_SPIKES, true)
	_player.spikes_unlocked = true
