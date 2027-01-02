class_name FrostBite
extends CanvasLayer


const LENS: Shader = preload("res://shaders/frost_lens.gdshader")
const FERNS: Texture2D = preload("res://assets/sprites/fx/frost_ferns.png")
const CAUSE := "THE COLD"
const STAND_SEC := 13.0
const RUN_SEC := 23.0
const RUN_SPEED := 15.0
const THAW_SEC := 2.6
const FIRE_SEC := 1.1
const KILL_WARMTH := 0.34
const CREAK_STEP := 0.16

var cold: float = 0.0
var exposed: bool = false

var _player: PlayerController
var _mat: ShaderMaterial
var _pane: ColorRect
var _beat: float = 0.0
var _beat_t: float = 0.0
var _shiver_t: float = 2.0
var _last_creak: float = 0.0
var _shut: float = 0.0
var _creaks: int = 0


func _ready() -> void:
	layer = 1
	process_physics_priority = 13
	add_to_group(&"resettable_set_pieces")
	_mat = ShaderMaterial.new()
	_mat.shader = LENS
	_mat.set_shader_parameter(&"ferns", FERNS)
	_pane = ColorRect.new()
	_pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.material = _mat
	_pane.visible = false
	add_child(_pane)


func setup(player: PlayerController) -> void:
	_player = player


func reset_set_piece() -> void:
	cold = 0.0
	_shut = 0.0
	_beat = 0.0
	_last_creak = 0.0
	_show()


func warm(amount: float) -> void:
	cold = maxf(0.0, cold - amount)
	_last_creak = minf(_last_creak, cold)


func chill(delta: float, bite: float) -> void:
	var hurry := clampf(_player.horiz_speed / RUN_SPEED, 0.0, 1.0)
	cold = minf(1.0, cold + delta * bite / lerpf(STAND_SEC, RUN_SEC, hurry * hurry))
	if cold > _last_creak + CREAK_STEP:
		_last_creak = cold
		_creaks += 1
		KineticAudio.play_flat("frost_creep_0%d" % (1 + _creaks % 4), lerpf(-25.0, -15.0, cold), randf_range(0.92, 1.08))
	if cold >= 1.0 and not _player.is_dead and not _player.god_mode:
		KineticAudio.play_flat("frozen_end", -9.0, 1.0)
		_player.freeze_to_death()


func step(delta: float, outside: bool, bite: float, fire: float) -> void:
	exposed = outside
	if _player.is_dead:
		return
	if fire > 0.0 or not outside:
		warm(delta * maxf(fire / FIRE_SEC, 0.0 if outside else 1.0 / THAW_SEC))
	else:
		chill(delta, bite)


func _process(delta: float) -> void:
	if _player == null or get_tree().paused:
		return
	var dying := _player.is_dead and cold >= 0.99
	_shut = move_toward(_shut, 1.0 if dying else 0.0, delta * 1.6)
	_beat = move_toward(_beat, 0.0, delta * 2.8)
	if not _player.is_dead and cold > 0.52 and exposed:
		_beat_t -= delta
		if _beat_t <= 0.0:
			_beat_t = lerpf(1.15, 0.50, (cold - 0.52) / 0.48)
			_beat = 1.0
			KineticAudio.play_flat("lung_beat", lerpf(-24.0, -13.0, (cold - 0.52) / 0.48), 1.0)
		_shiver_t -= delta
		if _shiver_t <= 0.0:
			_shiver_t = randf_range(1.7, 2.6)
			KineticAudio.play_flat("shiver_0%d" % randi_range(1, 3), lerpf(-26.0, -17.0, cold), randf_range(0.94, 1.06))
	_show()


func _show() -> void:
	_pane.visible = cold > 0.02 or _shut > 0.0
	if _pane.visible:
		_mat.set_shader_parameter(&"cold", cold)
		_mat.set_shader_parameter(&"beat", _beat)
		_mat.set_shader_parameter(&"shut", _shut)
