class_name BunkerLamp
extends Node3D


const REACH := 116.0
const WIDE := 57.0
const POWER := 17.0
const TONE := Color(1.0, 0.89, 0.70)
const LAG := 15.0
const SIDE := Vector3(0.30, -0.24, -0.1)
const WARM_SEC := 0.55

var on: bool = false

var _spot: SpotLight3D
var _spill: OmniLight3D
var _aim: Quaternion = Quaternion.IDENTITY
var _warm: float = 0.0
var _clock: float = 0.0
var _cuts: Array[Vector2] = []
var _cut_t: float = 0.0
var _hum: float = 1.0

static var _lens: Texture2D = null


func _ready() -> void:
	top_level = true
	process_priority = 60
	_spot = SpotLight3D.new()
	_spot.spot_range = REACH
	_spot.spot_angle = WIDE
	_spot.spot_attenuation = 0.45
	_spot.spot_angle_attenuation = 0.35
	_spot.light_color = TONE
	_spot.light_specular = 0.7
	_spot.shadow_enabled = true
	_spot.shadow_bias = 0.08
	_spot.shadow_normal_bias = 2.0
	_spot.light_projector = _get_lens()
	add_child(_spot)
	_spill = OmniLight3D.new()
	_spill.omni_range = 9.0
	_spill.omni_attenuation = 1.3
	_spill.light_color = TONE
	_spill.light_specular = 0.0
	add_child(_spill)
	_apply(0.0)


static func _get_lens() -> Texture2D:
	if _lens != null:
		return _lens
	var side := 256
	var img := Image.create(side, side, false, Image.FORMAT_RGB8)
	for y in side:
		for x in side:
			var p := Vector2(x + 0.5, y + 0.5) / float(side) * 2.0 - Vector2.ONE
			var r := p.length()
			var a := p.angle()
			var body := 0.22 + 0.78 * exp(-r * r * 2.6)
			var rings := 1.0 - 0.10 * smoothstep(0.10, 0.0, absf(r - 0.46)) + 0.10 * smoothstep(0.12, 0.0, absf(r - 0.74))
			var ribs := 1.0 + 0.03 * sin(a * 9.0 + 0.7) * smoothstep(0.15, 0.7, r)
			var dirt := 1.0 - 0.32 * smoothstep(0.17, 0.05, p.distance_to(Vector2(0.34, -0.26))) - 0.22 * smoothstep(0.12, 0.02, p.distance_to(Vector2(-0.46, 0.18)))
			var edge := 1.0 - smoothstep(0.66, 1.0, r)
			var v := clampf(body * rings * ribs * dirt * edge, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v * lerpf(1.0, 0.93, r), v * lerpf(1.0, 0.82, r)))
	_lens = ImageTexture.create_from_image(img)
	return _lens


func light(loud: bool = false) -> void:
	if on:
		return
	on = true
	_warm = 0.0
	_aim = _get_goal()
	if loud:
		KineticAudio.play_world_3d("lamp_click", global_position, 2.0, 1.0, 0.02, 14.0, 60.0, KineticAudio.BUS_WORLD)


func put_out() -> void:
	on = false
	_warm = 0.0
	_cuts.clear()
	_apply(0.0)


func stutter(cuts: Array[Vector2]) -> void:
	if not on:
		return
	_cuts = cuts.duplicate()
	_cut_t = 0.0
	KineticAudio.play_world_3d("lamp_fizz", global_position, 1.0, randf_range(0.9, 1.1), 0.0, 14.0, 60.0, KineticAudio.BUS_WORLD)


func is_dark() -> bool:
	return not on or _get_cut() < 0.2


func _get_cut() -> float:
	for cut in _cuts:
		if _cut_t >= cut.x and _cut_t < cut.x + cut.y:
			return 0.04
	return 1.0


func _get_goal() -> Quaternion:
	return (get_parent() as Node3D).global_basis.orthonormalized().get_rotation_quaternion()


func _process(delta: float) -> void:
	var cam := get_parent() as Camera3D
	if cam == null:
		return
	var goal := _get_goal()
	_aim = goal if _aim.angle_to(goal) > 1.2 else _aim.slerp(goal, 1.0 - exp(-LAG * delta))
	global_transform = Transform3D(Basis(_aim), cam.global_transform * SIDE)
	if not on:
		return
	_clock += delta
	_warm = minf(_warm + delta, WARM_SEC)
	_cut_t += delta
	if not _cuts.is_empty() and _cut_t > _cuts[-1].x + _cuts[-1].y:
		_cuts.clear()
	_hum = 0.95 + 0.03 * sin(_clock * 7.3) + 0.02 * sin(_clock * 23.0)
	var start := smoothstep(0.0, WARM_SEC, _warm)
	if _warm < WARM_SEC and fmod(_clock, 0.09) < 0.025:
		start *= 0.35
	_apply(start * _hum * _get_cut())


func _apply(k: float) -> void:
	_spot.visible = k > 0.001
	_spill.visible = k > 0.001
	_spot.light_energy = POWER * k
	_spill.light_energy = 0.6 * k
