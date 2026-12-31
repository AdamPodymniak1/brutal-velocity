class_name SinewFeelers
extends Node3D


enum Grip { HOME, REACH, HOLD, SNAP }

const COUNT := 20
const JOINTS := 8
const FAR := 34.0
const STRETCH := 1.42

var tense: float = 0.0

var _at: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _grip: PackedInt32Array = PackedInt32Array()
var _t: PackedFloat32Array = PackedFloat32Array()
var _hold: PackedFloat32Array = PackedFloat32Array()
var _rest: PackedFloat32Array = PackedFloat32Array()
var _girth: PackedFloat32Array = PackedFloat32Array()
var _spot: PackedVector3Array = PackedVector3Array()
var _tip: PackedVector3Array = PackedVector3Array()
var _data: PackedFloat32Array = PackedFloat32Array()
var _image: Image
var _tex: ImageTexture
var _origin: Vector3 = Vector3.ZERO
var _clock: float = 0.0
var _turn: int = 0
var _tick_cd: float = 0.0


func build(origin: Vector3) -> void:
	_origin = origin
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, origin)
	_at.resize(COUNT * JOINTS)
	_vel.resize(COUNT * JOINTS)
	_grip.resize(COUNT)
	_t.resize(COUNT)
	_hold.resize(COUNT)
	_rest.resize(COUNT)
	_girth.resize(COUNT)
	_spot.resize(COUNT)
	_tip.resize(COUNT)
	_data.resize(COUNT * JOINTS * 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in COUNT:
		_girth[i] = rng.randf_range(0.075, 0.135)
	_image = Image.create_empty(JOINTS, COUNT, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_image)
	var mat := SinewBody.make_material()
	mat.set_shader_parameter(&"joints", _tex)
	mat.set_shader_parameter(&"clear_near", 0.9)
	mat.set_shader_parameter(&"glow", 0.07)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = SinewBody.make_batch(COUNT, COUNT - 3, 60.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	forget(origin)


func forget(at: Vector3) -> void:
	for i in COUNT:
		_grip[i] = Grip.HOME
		_t[i] = 0.05 * float(i)
		_tip[i] = at
	for n in _at.size():
		_at[n] = at
		_vel[n] = Vector3.ZERO
	visible = false


func let_go(count: int) -> void:
	for i in COUNT:
		if count > 0 and _grip[i] == Grip.HOLD:
			_snap(i)
			count -= 1


func _snap(i: int) -> void:
	_grip[i] = Grip.SNAP
	_t[i] = 0.0
	for k in range(1, JOINTS):
		var n := i * JOINTS + k
		_vel[n] += Vector3(randf_range(-9.0, 9.0), randf_range(-4.0, 9.0), randf_range(-9.0, 9.0))


func _seek(i: int, core: Vector3, lead: Vector3) -> bool:
	_turn += 1
	var yaw := TAU * (float(i) / float(COUNT) + 0.618 * float(_turn % 7) * 0.12) + randf_range(-0.25, 0.25)
	var pitch: float = [randf_range(0.85, 1.35), randf_range(0.22, 0.62), randf_range(0.55, 1.0), randf_range(0.10, 0.45), randf_range(-0.75, -0.40)][i % 5]
	var way := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var q := PhysicsRayQueryParameters3D.create(core, core + (way + lead * 0.035).normalized() * FAR, 1)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["position"] as Vector3).distance_to(core) < 2.6 or hit["collider"] is PlayerController:
		return false
	_spot[i] = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.02
	_rest[i] = core.distance_to(_spot[i]) * randf_range(1.02, 1.16)
	_hold[i] = randf_range(0.9, 2.6)
	return true


func update(delta: float, core: Vector3, lead: Vector3, wants: bool) -> void:
	_clock += delta
	_tick_cd = maxf(0.0, _tick_cd - delta)
	var step := minf(delta, 0.034)
	var any := false
	for i in COUNT:
		_t[i] += delta
		var root := core + (_tip[i] - core).limit_length(0.75)
		var gap := core.distance_to(_tip[i])
		match _grip[i]:
			Grip.HOME:
				_tip[i] = core
				if wants and _t[i] > 0.12 and _seek(i, core, lead):
					_grip[i] = Grip.REACH
					_t[i] = 0.0
			Grip.REACH:
				var sec := 0.10 + _rest[i] * 0.009
				var f := clampf(_t[i] / sec, 0.0, 1.0)
				_tip[i] = core.lerp(_spot[i], f * f * (3.0 - 2.0 * f))
				if f >= 1.0:
					_grip[i] = Grip.HOLD
					_t[i] = 0.0
					for k in range(1, JOINTS - 1):
						_vel[i * JOINTS + k] += Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
					if _tick_cd <= 0.0:
						_tick_cd = 0.22
						KineticAudio.play_world_3d("sinew_step_0%d" % (randi() % 3 + 1), _spot[i], -17.0, 1.45, 0.2, 16.0, 70.0, KineticAudio.BUS_WORLD)
			Grip.HOLD:
				_tip[i] = _spot[i]
				if not wants or gap > _rest[i] * STRETCH or _t[i] > _hold[i] and tense < 0.5:
					_snap(i)
			Grip.SNAP:
				_tip[i] = _tip[i].lerp(core, minf(1.0, delta * (9.0 + 40.0 * _t[i])))
				if _t[i] > 0.34:
					_grip[i] = Grip.HOME
					_t[i] = randf_range(-0.25, 0.05)
		var live := _grip[i] != Grip.HOME
		any = any or live
		var tight := clampf(gap / maxf(_rest[i], 0.1), 0.0, STRETCH) if _grip[i] == Grip.HOLD else 0.8
		var sag := maxf(0.0, _rest[i] - gap) * 0.55 * (1.0 - 0.9 * tense)
		var thin := _girth[i] * clampf(1.25 - 0.55 * (tight - 0.8) / 0.62, 0.55, 1.25)
		var side := (_tip[i] - core).cross(Vector3.UP)
		side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
		for k in JOINTS:
			var n := i * JOINTS + k
			var f := float(k) / float(JOINTS - 1)
			var goal := root.lerp(_tip[i], f)
			var belly := sin(f * PI)
			goal += Vector3.DOWN * sag * belly + side * sin(_clock * (4.0 + 30.0 * tense) + float(i) * 1.9 - f * 7.0) * belly * (0.30 - 0.24 * tense)
			if k == 0 or k == JOINTS - 1:
				_at[n] = goal
				_vel[n] = Vector3.ZERO
			else:
				_vel[n] = (_vel[n] + (goal - _at[n]) * (130.0 + 190.0 * tense) * step) * maxf(0.0, 1.0 - 4.2 * step)
				_at[n] += _vel[n] * step
			var d := n * 4
			_data[d] = _at[n].x - _origin.x
			_data[d + 1] = _at[n].y - _origin.y
			_data[d + 2] = _at[n].z - _origin.z
			_data[d + 3] = (thin * (1.5 if k == 0 else (1.7 if k == JOINTS - 1 and _grip[i] == Grip.HOLD else 1.0))) if live else 0.0
	visible = any
	if any:
		_image.set_data(JOINTS, COUNT, false, Image.FORMAT_RGBAF, _data.to_byte_array())
		_tex.update(_image)
