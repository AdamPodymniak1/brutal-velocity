@tool
class_name GuideLamps
extends Node3D


enum Lead { OFF, TO_BUTTON, TO_GATE }

const STEEL: Material = preload("res://materials/bunker_steel.tres")
const WAITING := Color(1.0, 0.42, 0.16)
const DONE := Color(0.56, 1.0, 0.50)
const PACE := 7.0
const REST := 3.0
const TAIL := 2.4
const CLICK_NEAR := 13.0

@export var arena_id: String = ""
@export var channel: String = ""
@export var wave: int = 0
@export var spots: PackedVector3Array = PackedVector3Array()

var _arena: WaveArena
var _lock: FoeLock
var _switch: BunkerSwitch
var _player: PlayerController
var _bulbs: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _lead: Lead = Lead.OFF
var _t: float = 0.0
var _last: int = -1


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bulbs.clear()
	_lights.clear()
	for at in spots:
		var bulb := StandardMaterial3D.new()
		bulb.emission_enabled = true
		_bulbs.append(bulb)
		_add_box(Vector3(0.09, 0.56, 0.09), at + Vector3(0.0, 0.42, 0.0), STEEL)
		_add_box(Vector3(0.62, 0.12, 0.62), at + Vector3(0.0, 0.16, 0.0), STEEL)
		_add_box(Vector3(0.40, 0.24, 0.40), at, bulb)
		for s: float in [-1.0, 1.0]:
			_add_box(Vector3(0.05, 0.28, 0.50), at + Vector3(s * 0.24, -0.02, 0.0), STEEL)
			_add_box(Vector3(0.50, 0.28, 0.05), at + Vector3(0.0, -0.02, s * 0.24), STEEL)
		var light := OmniLight3D.new()
		light.omni_range = 9.0
		light.light_energy = 0.0
		light.position = at - Vector3(0.0, 0.5, 0.0)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_length = 12.0
		light.visible = false
		add_child(light)
		_lights.append(light)
	_show()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")
		_find.call_deferred()


func _add_box(size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _find() -> void:
	_player = get_tree().root.find_child("Player", true, false) as PlayerController
	for n in get_tree().get_nodes_in_group(&"wave_arenas"):
		if (n as WaveArena).arena_id == arena_id:
			_arena = n as WaveArena
	for n in get_tree().get_nodes_in_group(&"resettable_set_pieces"):
		if n is FoeLock and (n as FoeLock).channel == channel:
			_lock = n as FoeLock
	for s in BunkerSwitch.find(get_tree(), channel):
		_switch = s


func reset_set_piece() -> void:
	_lead = Lead.OFF
	_t = 0.0
	_last = -1
	_show()


func _get_lead() -> Lead:
	if _arena == null or _lock == null or _switch == null:
		return Lead.OFF
	if _arena.is_completed():
		return Lead.TO_GATE if _switch.is_on() and _lead == Lead.TO_GATE else Lead.OFF
	if not _arena.is_running() or _arena.get_wave_now() > wave + 1:
		return Lead.OFF
	if _switch.is_on():
		return Lead.TO_GATE
	return Lead.TO_BUTTON if _lock.is_open() and _arena.get_wave_now() == wave else Lead.OFF


func _show() -> void:
	var col := DONE if _lead == Lead.TO_GATE else WAITING
	var head := fmod(_t * PACE, float(spots.size()) + REST)
	for i in _bulbs.size():
		var turn := i if _lead == Lead.TO_GATE else _bulbs.size() - 1 - i
		var gap := head - float(turn)
		var lit := 0.0 if _lead == Lead.OFF else 0.22 + 0.78 * (clampf(1.0 - gap / TAIL, 0.0, 1.0) if gap >= 0.0 else 0.0)
		_bulbs[i].albedo_color = col * (0.12 + 0.5 * lit)
		_bulbs[i].emission = col
		_bulbs[i].emission_energy_multiplier = 3.4 * lit
		_lights[i].visible = lit > 0.0
		_lights[i].light_color = col
		_lights[i].light_energy = 2.2 * lit


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _player == null or not is_instance_valid(_player):
		return
	var now := _get_lead()
	if now != _lead:
		_lead = now
		_t = 0.0
		_last = -1
		_show()
	if _lead == Lead.OFF:
		return
	_t += delta
	_show()
	var step := int(fmod(_t * PACE, float(spots.size()) + REST))
	if step == _last or step >= spots.size():
		return
	_last = step
	var at := to_global(spots[step if _lead == Lead.TO_GATE else spots.size() - 1 - step])
	if at.distance_to(_player.global_position) < CLICK_NEAR:
		KineticAudio.play_world_3d("lamp_click", at, -16.0, 1.25 if _lead == Lead.TO_GATE else 0.95, 0.0, 6.0, 30.0, KineticAudio.BUS_WORLD)
