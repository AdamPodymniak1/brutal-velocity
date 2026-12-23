class_name KineticPostFX
extends CanvasLayer


@export var player_path: NodePath

@onready var fx_rect: ColorRect = $PostFXRect

var _player: PlayerController
var _mat: ShaderMaterial
var _shock_progress: float = 1.0
var _shock_strength: float = 0.0
var _aberration_spike: float = 0.0
var _low_hp_smooth: float = 0.0
var _death_burst: float = 0.0
var _motion_bias: Vector2 = Vector2.ZERO


func _ready() -> void:
	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController

	_mat = fx_rect.material as ShaderMaterial
	if _player != null:
		_player.shockwave_triggered.connect(_on_shockwave_triggered)
		_player.player_damaged.connect(_on_player_damaged)
		_player.player_died.connect(_on_player_died)


func _on_player_died(_cause: String, _dmg: float) -> void:
	_death_burst = 1.0
	_shock_progress = 0.0
	_shock_strength = 1.0
	_aberration_spike = 1.2


func _on_player_damaged(amount: float, _from_pos: Vector3) -> void:
	_aberration_spike = clampf(_aberration_spike + clampf(amount / 36.0, 0.35, 0.85), 0.0, 1.2)


func _on_shockwave_triggered(intensity: float, _world_pos: Vector3) -> void:
	_shock_progress = 0.0
	_shock_strength = clamp(intensity, 0.2, 1.0)
	_aberration_spike = clamp(_aberration_spike + intensity * 0.85, 0.0, 1.2)


func _process(delta: float) -> void:
	if _player == null or _mat == null:
		return

	if _shock_progress < 1.0:
		_shock_progress = min(1.0, _shock_progress + delta / 0.38)
	_aberration_spike = max(0.0, _aberration_spike - delta * 2.8)
	if _death_burst > 0.0:
		_death_burst = maxf(0.0, _death_burst - delta * 1.45)
	if not _player.is_dead and _player.player_hp >= _player.player_max_hp - 0.5:
		_death_burst = 0.0

	var ref_basis := _player.camera.global_basis if _player.camera != null else _player.global_basis
	var local_v := ref_basis.inverse() * _player.velocity
	var target_bias := Vector2(
		clampf(-local_v.x / 22.0, -1.0, 1.0),
		clampf(local_v.y / 22.0, -1.0, 1.0)
	)
	_motion_bias = _motion_bias.lerp(target_bias, clampf(10.0 * delta, 0.0, 1.0))

	var target_low_hp := smoothstep(68.0, 12.0, _player.player_hp)
	_low_hp_smooth = lerpf(_low_hp_smooth, target_low_hp, clampf(8.5 * delta, 0.0, 1.0))

	var sfx_scale := GameSettings.speed_fx_scale
	if GameSettings.graphics_mode == GameSettings.GraphicsMode.ULTRA_PERF:
		var any_fx := (
			(sfx_scale > 0.01 and (
				_player.speed_norm > 0.27
				or _player.slide_factor > 0.02
				or _player.slam_factor > 0.02
				or _player.accel_burst > 0.01
			))
			or _player.heavy_factor > 0.02
			or absf(_player.wall_side) > 0.05
			or _aberration_spike > 0.005
			or _player.damage_flash > 0.005
			or _player.heal_flash > 0.005
			or _low_hp_smooth > 0.005
			or _death_burst > 0.005
		)
		fx_rect.visible = any_fx
		if not any_fx:
			return
	else:
		fx_rect.visible = true

	_mat.set_shader_parameter(&"speed_fx_scale", sfx_scale)

	_mat.set_shader_parameter(&"speed_norm", _player.speed_norm)
	_mat.set_shader_parameter(&"heavy_factor", _player.heavy_factor)
	_mat.set_shader_parameter(&"flow_factor", _player.flow_factor)
	_mat.set_shader_parameter(&"slide_factor", _player.slide_factor)
	_mat.set_shader_parameter(&"slam_factor", _player.slam_factor)
	_mat.set_shader_parameter(&"wall_side", _player.wall_side)
	_mat.set_shader_parameter(&"wall_cap_drag", _player.wall_cap_drag)
	_mat.set_shader_parameter(&"motion_bias", _motion_bias)
	_mat.set_shader_parameter(&"shockwave_progress", _shock_progress)
	_mat.set_shader_parameter(&"shockwave_strength", _shock_strength)
	_mat.set_shader_parameter(&"aberration_spike", _aberration_spike)
	_mat.set_shader_parameter(&"accel_burst", _player.accel_burst)
	_mat.set_shader_parameter(&"damage_flash", _player.damage_flash)
	_mat.set_shader_parameter(&"heal_flash", _player.heal_flash)
	_mat.set_shader_parameter(&"low_hp_factor", _low_hp_smooth)
	_mat.set_shader_parameter(&"death_burst", _death_burst)
